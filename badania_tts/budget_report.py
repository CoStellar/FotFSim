"""Check the conservation of pieces and symbols and summarize a budget study."""

import argparse
from collections import Counter
import json
from pathlib import Path
from statistics import mean, median

SYMBOLS = ("friendship", "valor", "stealth", "resistance")


def flatten(groups: dict) -> Counter:
    result = Counter()
    for values in groups.values():
        result.update(values)
    return result


def payments(detail: dict) -> Counter:
    result = Counter()
    for purpose in detail["spend"].values():
        result.update(flatten(purpose))
    return result


def shadow_flow(row: dict) -> tuple[int, int, int, int]:
    state = row["shadow"]
    flows = flatten(state["placement"])
    return (flows["attempted"], flows["placed"], flows["denied"], sum(state["removed"].values()))


def check(row: dict) -> None:
    seed = row["seed"]
    state = row["shadow"]
    attempted, placed, denied, removed = shadow_flow(row)
    if attempted != placed + denied or state["start_board"] + placed - removed != state["end_board"]:
        raise ValueError(f"{seed}: bilans oddziałów cienia nie zamyka się")
    if state["end_board"] + state["end_reserve"] != state["start_board"] + state["start_reserve"]:
        raise ValueError(f"{seed}: bilans zasobów cienia nie zamyka się")
    if row["initial_hope"] + row["hope_gained"] - sum(row["hope_lost"].values()) != row["final_hope"]:
        raise ValueError(f"{seed}: bilans nadziei nie zamyka się")
    if sum(row["actions"].values()) != sum(row["actions_by_hero"].values()):
        raise ValueError(f"{seed}: rozliczenia akcji są niespójne")
    if "actions_by_task" in row:
        frodo = row["actions_by_hero"].get("frodo_sam", 0)
        attributed = flatten(row["actions_by_task"])
        if attributed["frodo"] != frodo or attributed["other_heroes"] != sum(row["actions"].values()) - frodo:
            raise ValueError(f"{seed}: akcje przypisane do celów nie zamykają bilansu")
        if "other_heroes_action_kinds_by_task" in row:
            for task, kinds in row["other_heroes_action_kinds_by_task"].items():
                if sum(kinds.values()) != row["actions_by_task"][task].get("other_heroes", 0):
                    raise ValueError(f"{seed}, {task}: typy akcji nie zamykają bilansu")
        for task, event in row["milestones"].items():
            for stage in event.values():
                counts = flatten(stage["actions_by_task"])
                if counts["other_heroes"] != stage["actions_other_heroes"]:
                    raise ValueError(f"{seed}, {task}: licznik przy ukończeniu zadania jest niespójny")
                if sum(counts.values()) != stage["actions_all"]:
                    raise ValueError(f"{seed}, {task}: liczba wszystkich akcji przy ukończeniu jest niespójna")
    for player, detail in row["players"].items():
        expected = Counter(detail["start"]["symbols"])
        for inflow in ("draw", "extra_draw", "received", "tokens_received"):
            expected.update(detail[inflow])
        expected.update(flatten(detail["tokens_gained"]))
        for outflow in ("passed", "tokens_passed"):
            expected.subtract(detail[outflow])
        for outflow in (payments(detail), flatten(detail["discard"]), flatten(detail["tokens_lost"])):
            expected.subtract(outflow)
        for symbol in SYMBOLS:
            if expected[symbol] != detail["finish"]["symbols"][symbol]:
                raise ValueError(f"{seed}, {player}, {symbol}: {expected[symbol]} != "
                                 f"{detail['finish']['symbols'][symbol]}")


def analyze(rows: list[dict]) -> dict:
    if not rows:
        raise ValueError("Brak rekordów budżetu. Uruchom badanie z opcją --budget.")
    for row in rows:
        check(row)

    count = len(rows)
    def average_map(groups):
        total = Counter()
        for values in groups:
            total.update(values)
        return {key: value / count for key, value in total.items()}

    totals = [shadow_flow(row) for row in rows]
    actions = [sum(row["actions"].values()) for row in rows]
    rings = [row["ring"] for row in rows]
    empty = [row["shadow"]["first_empty_turn"] for row in rows if "first_empty_turn" in row["shadow"]]
    players = [detail for row in rows for detail in row["players"].values()]
    frodo = [row["players"][row["frodo_owner"]] for row in rows]

    def by_symbol(details: list[dict]) -> dict:
        return {
            "initial_cards": average_map(detail["start"]["cards"] for detail in details),
            "drawn": average_map(detail["draw"] for detail in details),
            "extra_drawn": average_map(detail["extra_draw"] for detail in details),
            "tokens_received_from_supply": average_map(flatten(detail["tokens_gained"]) for detail in details),
            "spent": average_map(payments(detail) for detail in details),
            "discarded_at_hand_limit": average_map(detail["discard"].get("hand_limit", {}) for detail in details),
            "remaining": average_map(detail["finish"]["symbols"] for detail in details),
            "spent_by_purpose": {
                purpose: average_map(flatten(detail["spend"].get(purpose, {})) for detail in details)
                for purpose in sorted({key for detail in details for key in detail["spend"]})
            },
        }

    milestones = {}
    for task in ("blessing_of_the_elves", "saruman_staff_broken", "challenge_sauron"):
        complete = [row["milestones"][task]["after_reward"] for row in rows
                    if task in row.get("milestones", {})]
        task_stats = {"count": len(complete)}
        if complete:
            keys = ("turn", "hope", "frodo_resistance", "frodo_stealth", "travel_hops", "player_deck_size")
            task_stats.update({key: mean(stage[key] for stage in complete) for key in keys})
            task_stats["nominal_route_stealth"] = mean(
                stage["shortest_route_symbols"].get("stealth", 0) for stage in complete)
            task_stats["ready_on_board"] = sum(stage["ready_on_board"] for stage in complete)
            task_stats["with_all_prerequisites"] = sum(stage["task_prerequisites_met"] for stage in complete)
            task_stats["frodo_has_five_R"] = sum(stage["frodo_resistance"] >= 5 for stage in complete)
            if "actions_by_task" in complete[0]:
                charged = [stage["actions_by_task"].get(task, {}).get("other_heroes", 0) for stage in complete]
                task_stats["actions_to_task_other_heroes"] = mean(charged)
                task_stats["actions_to_task_other_heroes_median"] = median(charged)
                task_stats["actions_to_task_other_heroes_range"] = [min(charged), max(charged)]
                task_stats["actions_to_completion_other_heroes"] = mean(stage["actions_other_heroes"] for stage in complete)
                task_stats["actions_to_completion_all"] = mean(stage["actions_all"] for stage in complete)
            kinds = Counter()
            for stage in complete:
                kinds.update(stage.get("other_heroes_action_kinds_by_task", {}).get(task, {}))
            task_stats["actions_to_task_by_kind_other_heroes"] = {
                kind: value / len(complete) for kind, value in kinds.items()
            }
        unfinished = [row for row in rows if task not in row.get("milestones", {}) and "actions_by_task" in row]
        if unfinished:
            task_stats["actions_spent_when_unfinished"] = mean(
                row["actions_by_task"].get(task, {}).get("other_heroes", 0) for row in unfinished)
        milestones[task] = task_stats

    return {
        "games": count,
        "mean_turns": mean(row["turn_count"] for row in rows),
        "objectives_after_reward": milestones,
        "shadow": {
            "start_board": mean(row["shadow"]["start_board"] for row in rows),
            "start_reserve": mean(row["shadow"]["start_reserve"] for row in rows),
            **dict(zip(("attempted", "placed", "denied", "removed"), map(mean, zip(*totals)))),
            "end_board": mean(row["shadow"]["end_board"] for row in rows),
            "end_reserve": mean(row["shadow"]["end_reserve"] for row in rows),
            "min_reserve": mean(row["shadow"]["min_reserve"] for row in rows),
            "games_with_empty_reserve": len(empty),
            "first_empty_turn_when_depleted": mean(empty) if empty else None,
            "games_with_denied_reinforcement": sum(t[2] > 0 for t in totals),
            "blocked_after_capture": mean(sum(row["shadow"]["reinforcement_blocked"].values()) for row in rows),
            "attempted_by_source": average_map({source: values["attempted"]
                                                for source, values in row["shadow"]["placement"].items()}
                                               for row in rows),
            "removed_by_source": average_map(row["shadow"]["removed"] for row in rows),
        },
        "hope_lost": average_map(row["hope_lost"] for row in rows),
        "hope_gain": mean(row["hope_gained"] for row in rows),
        "actions": {
            "base_slots_nominal": 5 * mean(row["turn_count"] for row in rows),
            "spent": mean(actions),
            "spent_other_heroes": mean(sum(row["actions"].values()) - row["actions_by_hero"].get("frodo_sam", 0)
                                       for row in rows),
            "spent_by_task_other_heroes": average_map({task: split.get("other_heroes", 0)
                                                      for task, split in row.get("actions_by_task", {}).items()}
                                                     for row in rows),
            "extra_granted": mean(row["extra_actions"] for row in rows),
            "spent_by_type": average_map(row["actions"] for row in rows),
        },
        "deck": average_map(row["player_deck"] for row in rows),
        "team": by_symbol(players),
        "frodo_player": by_symbol(frodo),
        "ring": {
            "team_ever_has_five_R": sum("first_team_five" in ring for ring in rings),
            "frodo_ever_has_five_R": sum("first_frodo_five" in ring for ring in rings),
            "team_but_not_frodo": sum("first_team_five" in ring and "first_frodo_five" not in ring for ring in rings),
            "task_prerequisites_met": sum("first_preconditions" in ring for ring in rings),
            "task_prerequisites_met_and_frodo_ends_with_five_R": sum(
                "first_preconditions" in row["ring"]
                and row["players"][row["frodo_owner"]]["finish"]["symbols"]["resistance"] >= 5
                for row in rows
            ),
        },
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("study", type=Path)
    args = parser.parse_args()
    groups = {}
    with args.study.open(encoding="utf-8") as file:
        for line in file:
            row = json.loads(line)
            if row["type"] == "series":
                policy = row["policy"]
            if row["type"] == "budget":
                groups.setdefault(policy, []).append(row)
    if not groups:
        parser.error("Brak danych budżetu. Uruchom study.py z opcją --budget.")
    print(json.dumps({policy: analyze(rows) for policy, rows in groups.items()}, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
