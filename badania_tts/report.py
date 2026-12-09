"""Convert a local study trace into a turn-by-turn Markdown report."""

import argparse
import csv
from collections import Counter, defaultdict
import json
from pathlib import Path
import sys

NAMES = {
    "Red": "Czerwony", "White": "Biały", "Blue": "Niebieski",
    "frodo_sam": "Frodo i Sam", "legolas": "Legolas", "merry_pippin": "Merry i Pippin",
    "eowyn": "Éowina", "arwen": "Arwena", "aragorn": "Aragorn",
    "rivendell": "Rivendell", "north_ithilien": "Północne Ithilien",
    "mount_doom": "Góra Przeznaczenia", "isengard": "Isengard", "safe": "bezpieczniejsze pole",
    "the_shire": "Shire", "lorien": "Lórien", "minas_tirith": "Minas Tirith",
    "fangorn_forest": "Las Fangorn", "fords_of_isen": "Brody Isenu",
    "friendship": "Przyjaźń", "valor": "Waleczność", "stealth": "Ostrożność",
    "resistance": "Odporność", "elf": "elfy", "gondor": "Gondorczycy", "rohirrim": "Rohirrimowie",
    "blessing_of_the_elves": "Błogosławieństwo elfów",
    "saruman_staff_broken": "Zadanie Sarumana", "challenge_sauron": "Rzućcie wyzwanie Sauronowi",
    "destroy_the_one_ring": "Zniszcz Jedyny Pierścień",
    "shadow_supply": "brak oddziałów cienia w zasobach", "haven_fallen": "utrata przystani",
    "player_deck_shortage": "brak kart gry", "eye_on_frodo": "Mroczne Niebo i Oko w krainie Froda",
    "search_roll": "wynik poszukiwania", "saruman_card": "Machinacje Sarumana",
    "put_on_ring": "założenie Pierścienia", "advance": "marsz", "reinforce": "posiłki",
    "actions": "akcje", "draw": "dobranie kart gry", "shadow": "dobranie kart cienia",
    "drums_of_war": "Bębny wojny", "wheels_of_saruman": "Machinacje Sarumana",
}
ACTIONS = {"travel": "Podróż", "attack": "Atak", "muster": "Wezwanie sojuszników",
           "prepare": "Przygotowania", "capture": "Zdobycie twierdzy",
           "fellowship": "Więź Drużyny", "objective": "Zadanie", "ability": "Zdolność",
           "end": "Zakończenie akcji"}
SYMBOLS = ("friendship", "valor", "stealth", "resistance")


def name(key: str) -> str:
    return NAMES.get(key, key.replace("_", " "))


def items(values: dict) -> str:
    return ", ".join(f"{name(k)} {v}" for k, v in values.items()) or "—"


def action_label(identifier: str, destination: str | None = None) -> str:
    parts = identifier.split(":")
    label = " · ".join([ACTIONS.get(parts[0], parts[0]), *(name(part) for part in parts[1:])])
    return f"{label} → {name(destination)}" if destination else label


def task_lines(state: dict) -> list[str]:
    g = state["goals"]
    blessing = g["blessing_of_the_elves"]
    staff = g["saruman_staff_broken"]
    challenge = g["challenge_sauron"]
    ring = g["destroy_the_one_ring"]
    lines = []
    if not blessing["done"]:
        lines.append(f"- **Błogosławieństwo elfów** — brakuje {blessing['characters_missing']} bohaterów "
                     f"w Rivendell. Przyjaźń do uzupełnienia według gracza "
                     f"({items(blessing['friendship_missing'])}). Akcja zadania po spełnieniu warunków: 1.")
    if not staff["done"]:
        obstacles = ", ".join(f"{name(loc)} ({obstacle['shadow']} cienia"
                              f"{', twierdza' if obstacle['stronghold'] else ''})"
                              for loc, obstacle in staff["rohan_obstacles"].items()) or "brak"
        lines.append(f"- **Zadanie Sarumana** — Isengard: {staff['isengard_allies']} sojuszników, "
                     f"{staff['isengard_shadow']} cienia. Koszt zdobycia: {staff['capture_valor']} Waleczności "
                     f"i {staff['capture_actions']} akcji. Przeszkody w Rohanie: {obstacles}.")
    if not challenge["done"]:
        lines.append(f"- **Wyzwanie Sauronowi** — brakujące oddziały w Północnym Ithilien "
                     f"({items(challenge['missing_troops'])}). Obecni bohaterowie: "
                     f"{', '.join(map(name, challenge['characters'])) or 'brak'}. Akcja zadania: 1.")
    if not ring["done"]:
        hops = ring["travel_hops"]["frodo_sam"]
        route = ring["nominal_shortest_route"]
        lines.append(f"- **Jedyny Pierścień** — Frodo w {name(ring['frodo_location'])}, "
                     f"{hops} odc. Jedna z najkrótszych tras ma opłaty ({items(route['symbols'])}), "
                     f"przed ewentualnym wydaniem Ostrożności za podróże Froda. Odporność u gracza Froda: {ring['resistance_owned']}/5. "
                     f"Pozostałe zadania ukończone: {'tak' if ring['preconditions_met'] else 'jeszcze nie'}. "
                     f"Akcja finału: 1. Przy obecnym stanie na Górze wypadłoby "
                     f"{ring['search_dice_if_at_mount_doom']} kości poszukiwania.")
    for army, sources in challenge["sources"].items():
        if challenge["done"] or not sources:
            continue
        ready = [source for source in sources if source["shortfall"] == 0]
        source = (ready or sources)[0]
        detail = f", brakuje tam jeszcze {source['shortfall']}" if source["shortfall"] else ""
        lines.append(f"  - {name(army)}: {name(source['location'])} ma {source['troops']} oddz., "
                     f"{source['transport_hops']} odc. do celu{detail}.")
    return lines


def player_lines(start: dict, end: dict) -> list[str]:
    lines = ["| Gracz | Ręka na początku tury | Żetony na początku | Symbole z ręki i żetonów, początek → koniec |",
             "|---|---|---|---|"]
    for player in ("Red", "White", "Blue"):
        before, after = start["players"][player], end["players"][player]
        hand = ", ".join(card["name"].replace("|", "∣") for card in before["hand"]) or "—"
        inventory = ", ".join(f"{name(symbol)} {before['symbols'][symbol]} → {after['symbols'][symbol]}"
                              for symbol in SYMBOLS)
        lines.append(f"| {name(player)} | {hand} | {items(before['tokens'])} | {inventory} |")
    return lines


def games(trace: list[dict]) -> list[list[dict]]:
    groups = {}
    series_policy = ""
    for row in trace:
        if row["type"] == "series":
            series_policy = row["policy"]
        if "seed" in row:
            groups.setdefault((series_policy, row["seed"]), []).append(row)
    return list(groups.values())


def write_csv(trace: list[dict]) -> None:
    columns = ["policy", "seed", "turn", "active_player", "player", "hope_start", "hope_end",
               "actions_spent", "hand_start", "hand_end",
               "blessing_done", "saruman_done", "challenge_done", "ring_done",
               "frodo_position", "frodo_path_hops", "frodo_resistance_missing",
               "missing_elf", "missing_gondor", "missing_rohirrim"]
    columns.extend(f"{symbol}_{point}" for symbol in SYMBOLS for point in ("start", "end"))
    writer = csv.DictWriter(sys.stdout, fieldnames=columns)
    writer.writeheader()
    for game in games(trace):
        result = next(row for row in game if row["type"] == "result")
        starts = {}
        actions = Counter()
        for row in game:
            if row["type"] == "action_spent":
                actions[row["turn"], row["character"]] += 1
            if row["type"] != "snapshot":
                continue
            turn = row["turn"]
            if row["boundary"] == "turn_start":
                starts[turn] = row["state"]
            if row["boundary"] != "turn_end":
                continue
            start, end = starts[turn], row["state"]
            goals = end["goals"]
            ring = goals["destroy_the_one_ring"]
            missing = goals["challenge_sauron"]["missing_troops"]
            for player in ("Red", "White", "Blue"):
                before, after = start["players"][player], end["players"][player]
                writer.writerow(dict(
                    policy=result["policy"], seed=result["seed"], turn=turn,
                    active_player=row["active_player"], player=player,
                    hope_start=start["hope"], hope_end=end["hope"],
                    actions_spent=sum(actions[turn, character] for character in before["characters"]),
                    hand_start=len(before["hand"]), hand_end=len(after["hand"]),
                    blessing_done=goals["blessing_of_the_elves"]["done"],
                    saruman_done=goals["saruman_staff_broken"]["done"],
                    challenge_done=goals["challenge_sauron"]["done"], ring_done=ring["done"],
                    frodo_position=ring["frodo_location"], frodo_path_hops=ring["travel_hops"]["frodo_sam"],
                    frodo_resistance_missing=ring["resistance_missing"],
                    **{f"missing_{army}": value for army, value in missing.items()},
                    **{f"{symbol}_{point}": state["symbols"][symbol] for symbol in SYMBOLS
                       for point, state in (("start", before), ("end", after))},
                ))


def render(trace: list[dict]) -> str:
    lines = ["# Raport rozgrywki", "",
             "Dane rozgrywki pochodzą z silnika moda. Podane odległości to liczba odcinków "
             "najkrótszej trasy. Nie uwzględniają opłat, akcji pozyskania zasobów ani reakcji Cienia. "
             "Punkty priorytetu pochodzą z heurystyki, więc nie są prawdopodobieństwem wygranej.", ""]
    for game in games(trace):
        result = next(row for row in game if row["type"] == "result")
        losses = Counter()
        for row in game:
            if row["type"] == "hope_loss":
                losses[row.get("reason", "nieprzypisana przyczyna")] += row["amount"]
        outcome = "wygrana" if result["outcome"] == "won" else "przegrana"
        lines.extend([f"## Ziarno {result['seed']} · {result['policy']} · {outcome}", "",
                      f"Liczba tur: {result['turns']}. Straty nadziei: {items(losses)}.", ""])
        turns = defaultdict(list)
        for row in game:
            if "turn" in row:
                turns[row["turn"]].append(row)
        for turn, events in turns.items():
            boundaries = {row["boundary"]: row for row in events if row["type"] == "snapshot"
                          and row["boundary"] in {"turn_start", "turn_end", "after_actions", "after_player_draw"}}
            start = boundaries["turn_start"]
            before, after = start["state"], boundaries["turn_end"]["state"]
            spent = Counter(row["character"] for row in events if row["type"] == "action_spent")
            lines.extend([f"### Tura {turn} · {name(start['active_player'])}", "",
                          f"Nadzieja {before['hope']} → {after['hope']}. Oko: {name(before['eye'])} → {name(after['eye'])}. "
                          f"Akcje zużyte przez bohaterów: {items(spent)}.", ""])
            lines.extend(player_lines(before, after))
            moves = [f"{name(ch)} {name(loc)} → {name(after['positions'][ch])}"
                     for ch, loc in before["positions"].items()
                     if loc != after["positions"][ch]]
            if moves:
                lines.extend(["", "Zmiana pozycji w turze: " + ", ".join(moves) + "."])
            lines.extend(["", "Braki na początku tury", "", *task_lines(before), "",
                          "Wybrane akcje i najlepsza oceniona alternatywa", ""])
            choices = [row for row in events if row["type"] == "decision" and row["prompt"] == "turn"]
            action_states = defaultdict(dict)
            action_spending = Counter()
            for event in events:
                if "action" not in event:
                    continue
                identifier = event["action"]["decision_id"]
                if event["type"] == "snapshot":
                    action_states[identifier][event["boundary"]] = event["state"]
                if event["type"] == "action_spent":
                    action_spending[identifier] += 1
            for row in choices:
                identifier = row["selected"][0]
                evaluation = row.get("evaluation", {})
                # Scores report the highest-rated destination for each action type and hero.
                alternatives = [x for x in evaluation.get("candidates", []) if x["id"] != identifier]
                alternative = alternatives[0] if alternatives else None
                label = action_label(identifier, row.get("destination"))
                rationale = row.get("rationale")
                lines.append(f"- **{label}**" + (f". {rationale}." if rationale else "."))
                decision_id = row["decision_id"]
                states = action_states[decision_id]
                if identifier != "end" and decision_id in action_spending:
                    lines.append(f"  Zużyte akcje: {action_spending[decision_id]}.")
                if "before_action" in states and "after_action" in states:
                    before_budget = states["before_action"]["turn_budget"]
                    after_budget = states["after_action"]["turn_budget"]
                    unused = [f"{name(ch)} {before_budget['remaining'][ch]}"
                              for ch in after_budget["locked"]
                              if not before_budget["locked"].get(ch)
                              and before_budget["remaining"].get(ch, 0) > 0]
                    if unused:
                        lines.append(f"  Przejście do drugiego bohatera zamknęło pierwszy blok. "
                                     f"Licznik przed zmianą: {', '.join(unused)}. "
                                     f"Dłuższy blok po zmianie: {name(after_budget['four']) if after_budget.get('four') else 'jeszcze nieustalony'}.")
                if evaluation.get("targets"):
                    targets = ", ".join(f"{name(ch)} → {name(goal['location'])}"
                                        + (f" ({name(goal['army'])}, brak {goal['troop_need']})"
                                           if goal.get("army") else "")
                                        for ch, goal in evaluation["targets"].items())
                    lines.append(f"  Cele rozważane dla bohaterów: {targets}.")
                if alternative:
                    alternate = action_label(alternative["id"], alternative.get("destination"))
                    lines.append(f"  Wybrana akcja {evaluation['chosen_score']:.1f} pkt. "
                                 f"Alternatywa: {alternate} ({alternative['score']:.1f} pkt).")
            if not choices:
                lines.append("- Brak zwykłych decyzji w tej turze.")
            payments = Counter()
            for row in events:
                if row["type"] == "payment":
                    for item in row["items"]:
                        payments[row["player"], item.get("symbol", "karta")] += 1
            if payments:
                lines.append("- Płatności: " + ", ".join(f"{name(player)} · {name(symbol)} {count}"
                                                         for (player, symbol), count in payments.items()) + ".")
            for row in events:
                if row["type"] == "shadow_draw":
                    lines.append(f"- Karta cienia: **{row['label']}**, {name(row['mode'])}.")
                if row["type"] == "hope_loss":
                    label = name(row.get("reason", "nieprzypisana przyczyna"))
                    lines.append(f"- Utrata nadziei: **−{row['amount']}** ({name(row['source_phase'])}, {label}).")
            complete = [name(key) for key, goal in after["goals"].items()
                        if goal["done"] and not before["goals"][key]["done"]]
            lines.extend(["", f"Zadania ukończone w tej turze: {', '.join(complete) or 'brak'}.", ""])
        lines.extend(["Braki na koniec partii", "", *task_lines(after), ""])
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("--csv", action="store_true", help="Zapisz wiersz dla każdego gracza w każdej turze.")
    args = parser.parse_args()
    with args.trace.open(encoding="utf-8") as file:
        trace = [json.loads(line) for line in file]
    if not any(row["type"] == "snapshot" for row in trace):
        print("Raport wymaga dziennika utworzonego z opcją --trace.", file=sys.stderr)
        return 1
    if args.csv:
        write_csv(trace)
    else:
        print(render(trace))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
