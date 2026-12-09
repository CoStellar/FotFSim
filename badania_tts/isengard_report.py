"""Summarize Isengard readiness, captures and hero turns from a budget run."""

import argparse
from collections import Counter
import json
from pathlib import Path
from statistics import mean, median

MILESTONES = ("any_valor", "eowyn_player_valor", "aragorn_player_valor", "board_ready",
              "occupant_valor", "coincide", "capture_offered")
PLAYERS = {"eowyn": "White", "aragorn": "Blue"}


def stats(values: list[int]) -> dict:
    if not values:
        return {"count": 0}
    return {"count": len(values), "mean": mean(values), "median": median(values)}


def analyze(rows: list[dict]) -> dict:
    if not rows:
        raise ValueError("Brak zapisów audytu Isengardu.")
    stages = {name: [] for name in MILESTONES}
    stages["capture"] = []
    first_capture_heroes = Counter()
    capture_heroes = Counter()
    capture_players = Counter()
    group_order = Counter()
    turn_order = Counter()
    lags = {name: [] for name in ("board_to_local_valor", "board_to_coincidence",
                                "local_valor_to_coincidence", "coincidence_to_capture",
                                "offer_to_capture", "capture_to_saruman")}
    transfers = Counter()
    final_capturer_supplied = 0
    transfers_to_first_capturer = 0
    action_histograms = {name: {segment: Counter() for segment in ("all", "after_blessing", "saruman_turn")}
                         for name in PLAYERS}
    four_histograms = {name: {segment: Counter() for segment in ("all", "after_blessing", "saruman_turn")}
                       for name in PLAYERS}
    preparation_actions = Counter()
    saruman = 0
    for row in rows:
        report = row["isengard_audit"]
        first = report["first"]
        captures = report["captures"]
        for name in MILESTONES:
            if name in first:
                stages[name].append(first[name]["turn"])
        if captures:
            capture = captures[0]
            if ("coincide" not in first or first["coincide"]["serial"] > capture["serial"]
                    or capture["shadow_before"] != 0 or capture["allies_before"] < 1
                    or capture["valor_before"] < 3):
                raise ValueError(f"{row['seed']}: zdobycie bez zarejestrowanych warunków")
            first_capture_heroes[capture["hero"]] += 1
            stages["capture"].append(capture["turn"])
            for captured in captures:
                capture_heroes[captured["hero"]] += 1
                capture_players[captured["player"]] += 1
            lags["coincidence_to_capture"].append(capture["turn"] - first["coincide"]["turn"])
            if "capture_offered" in first:
                lags["offer_to_capture"].append(capture["turn"] - first["capture_offered"]["turn"])
            prior = sum(t["to"] == capture["player"] and t["before_first_capture"] for t in report["transfers"])
            final_capturer_supplied += prior > 0
            transfers_to_first_capturer += prior
        if task := row["milestones"].get("saruman_staff_broken"):
            if not captures:
                raise ValueError(f"{row['seed']}: zadanie Sarumana bez zarejestrowanego zdobycia")
            saruman += 1
            lags["capture_to_saruman"].append(task["after_reward"]["turn"] - captures[0]["turn"])

        if "board_ready" in first and "occupant_valor" in first:
            ready, local_valor = first["board_ready"], first["occupant_valor"]
            delta = local_valor["turn"] - ready["turn"]
            order = local_valor["serial"] - ready["serial"]
            lags["board_to_local_valor"].append(delta)
            group_order["board_first" if order > 0 else "valor_first" if order < 0 else "same_snapshot"] += 1
            turn_order["board_first" if delta > 0 else "valor_first" if delta < 0 else "same_turn"] += 1
        if "coincide" in first:
            joint = first["coincide"]["turn"]
            lags["board_to_coincidence"].append(joint - first["board_ready"]["turn"])
            lags["local_valor_to_coincidence"].append(joint - first["occupant_valor"]["turn"])
        for transfer in report["transfers"]:
            transfers[transfer["kind"]] += 1

        for turn in report["turns"].values():
            for hero, player in PLAYERS.items():
                if player != turn["player"]:
                    continue
                actions = turn["acts"].get(hero, 0)
                four = ("hero_four" if turn.get("four") == hero else
                        "partner_four" if turn.get("four") else "unresolved")
                segments = ["all", "after_blessing"] if turn["after_blessing_at_start"] else ["all"]
                if turn["saruman_actions"].get(hero, 0) > 0:
                    segments.append("saruman_turn")
                for segment in segments:
                    action_histograms[hero][segment][actions] += 1
                    four_histograms[hero][segment][four] += 1
                preparation_actions[hero] += turn["saruman_actions"].get(hero, 0)

    return {
        "games": len(rows),
        "stages": {name: stats(values) for name, values in stages.items()},
        "saruman_completed": saruman,
        "captures_first_hero": first_capture_heroes,
        "captures_all_heroes": capture_heroes,
        "captures_all_players": capture_players,
        "board_vs_local_by_snapshot": group_order,
        "board_vs_local_by_turn": turn_order,
        "lags": {name: stats(values) for name, values in lags.items()},
        "valor_transfers": transfers,
        "captures_with_prior_valor_transfer_to_player": final_capturer_supplied,
        "prior_valor_transfers_to_first_capturer": transfers_to_first_capturer,
        "other_hero_actions_per_turn_before_first_capture_or_end": action_histograms,
        "four_actions_before_first_capture_or_end": four_histograms,
        "saruman_actions_per_game_before_first_capture_or_end": {
            hero: preparation_actions[hero] / len(rows) for hero in PLAYERS
        },
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("study", type=Path)
    args = parser.parse_args()
    with args.study.open(encoding="utf-8") as file:
        rows = [row for line in file if (row := json.loads(line))["type"] == "budget"
                and "isengard_audit" in row]
    print(json.dumps(analyze(rows), indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
