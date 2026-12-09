"""Odtwarzaj partie z dziennika Workshop i zapisuj alternatywne decyzje."""

import argparse
from dataclasses import asdict
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys

from study import ANALYSIS_FILES, PORTABLE_LUA, SCRIPT_SHA, DecisionOverride, run_series

TRACE_FIELDS = {
    "replay_step", "offered_details", "offered_buttons", "offered_window",
    "offered_limits", "offered_travel_cost",
}
QUESTION_FIELDS = (
    "type", "seed", "turn", "phase", "hope", "player", "prompt", "title",
    "decision_id", "offered_options", "offered_travel",
)


def load_trace(path: Path) -> tuple[dict, list[dict]]:
    with path.open(encoding="utf-8") as file:
        rows = [json.loads(line) for line in file if line.strip()]
    if not rows or rows[0].get("type") != "series":
        raise ValueError("Potrzebny jest pełny dziennik JSONL z metadanymi serii.")
    header = rows[0]
    game = [row for row in rows[1:] if row["type"] != "summary"]
    if (header.get("count") != 1 or not header.get("trace_schema") or not game
            or game[-1].get("type") != "result" or not any(row["type"] == "decision" for row in game)):
        raise ValueError("Dziennik musi zawierać jedną zakończoną partię z opcją --trace.")
    if header.get("script_sha256") != SCRIPT_SHA:
        raise ValueError("Dziennik dotyczy innej wersji skryptu Workshop.")
    return header, game


def questions(rows: list[dict]):
    step = 0
    for index, row in enumerate(rows):
        if row["type"] == "decision":
            step += 1
            yield step, index, row


def locate(rows: list[dict], prompt_id: int, player: str | None):
    found = [(step, index, row) for step, index, row in questions(rows)
             if row["decision_id"] == prompt_id and (player is None or row["player"] == player)]
    if not found:
        raise ValueError(f"W dzienniku nie ma pytania {prompt_id} dla wskazanego gracza.")
    if len(found) != 1:
        raise ValueError(f"Pytanie {prompt_id} powtarza się. Wybierz odpowiadającego przez --player.")
    return found[0]


def archived_choices(header: dict, rows: list[dict]) -> tuple[DecisionOverride, ...]:
    if "interventions" in header:
        return tuple(DecisionOverride(**entry) for entry in header["interventions"])
    if header.get("override"):
        first = next((entry for entry in questions(rows)
                      if entry[2].get("answer_source") == "counterfactual"), None)
        if first is None:
            raise ValueError("W dzienniku brakuje zapisanej zmiany decyzji.")
        step, _, row = first
        prompt_id, button, option = header["override"]
        return (DecisionOverride(prompt_id, button, (option,) if option else (), step=step, player=row["player"]),)
    return ()


def rerun(package: Path, header: dict, decisions: tuple[DecisionOverride, ...]) -> list[dict]:
    return run_series(package, header["first_seed"], 1, header["policy"], True,
                      budget=bool(header.get("budget_schema")),
                      scenario=header["scenario"], difficulty=header["difficulty"],
                      players=header["players"], decisions=decisions, profile=header.get("profile"))


def compare(expected: list[dict], actual: list[dict]) -> None:
    for index, (old, new) in enumerate(zip(expected, actual), 1):
        keys = set(old) | set(new)
        keys -= TRACE_FIELDS - (set(old) & set(new))
        keys.discard("cpu_seconds")
        if any(old.get(key) != new.get(key) for key in keys):
            location = old.get("decision_id") or old.get("boundary") or old["type"]
            raise ValueError(f"Odtworzenie rozeszło się w rekordzie {index}, tura {old.get('turn', '—')}, {location}.")
    if len(expected) != len(actual):
        raise ValueError("Odtworzony przebieg zawiera inną liczbę rekordów.")


def result(row: dict) -> dict:
    return {key: row.get(key) for key in ("seed", "outcome", "turns", "hope", "objectives", "final_selected_turn")}


def inspect(rows: list[dict], index: int, row: dict) -> dict:
    prev = rows[:index]
    snapshot_index = next((i for i in range(len(prev) - 1, -1, -1)
                           if prev[i]["type"] == "snapshot"), None)
    if snapshot_index is None:
        return {"question": row}
    snapshot = prev[snapshot_index]
    recent = [item for item in prev[snapshot_index + 1:]
              if item["type"] in {"dice", "payment", "notice", "hope_loss", "hope_gain", "player_draw", "shadow_draw"}]
    return {"question": row, "last_snapshot": snapshot, "revealed_since_snapshot": recent}


def save_trace(output: Path, header: dict, rows: list[dict]) -> None:
    archive_header = {**header, "trace_schema": 4,
                      "analysis_sha256": {
                          name: sha256(PORTABLE_LUA.with_name(name).read_bytes()).hexdigest()
                          for name in ANALYSIS_FILES
                      }}
    with output.open("x", encoding="utf-8") as file:
        file.write(json.dumps(archive_header, ensure_ascii=False) + "\n")
        for record in rows:
            file.write(json.dumps(record, ensure_ascii=False) + "\n")


def fork(package: Path, header: dict, parent: list[dict], choice: DecisionOverride,
         pivot: int, output: Path, source: Path) -> dict:
    if output.exists():
        raise FileExistsError(f"Plik już istnieje: {output}")
    changes = tuple(item for item in archived_choices(header, parent) if item.step < choice.step) + (choice,)
    child = rerun(package, header, changes)
    matches = [(index, row) for step, index, row in questions(child) if step == choice.step]
    if not matches or matches[0][1].get("answer_source") != "counterfactual":
        raise ValueError("Alternatywna odpowiedź nie została użyta w odtworzeniu.")
    actual_index, actual = matches[0]

    def through_current_question(rows: list[dict], index: int) -> list[dict]:
        prefix = rows[:index]
        if prefix:
            preceding = prefix[-1]
            action = preceding.get("action") or {}
            if preceding.get("boundary") == "before_action" and action.get("decision_id") == choice.prompt_id:
                # The snapshot's state is prior to the answer, but its label
                # already identifies the action about to be performed.
                prefix[-1] = {**preceding, "action": {key: value for key, value in action.items() if key != "selected"}}
        return prefix

    compare(through_current_question(parent, pivot), through_current_question(child, actual_index))
    before = parent[pivot]
    if any(before.get(key) != actual.get(key) for key in QUESTION_FIELDS + tuple(TRACE_FIELDS)
           if key not in TRACE_FIELDS or key in before):
        raise ValueError("Stan pytania w odtworzeniu różni się od zapisu.")
    archive_header = {**header, "interventions": [asdict(item) for item in changes],
                      "parent": str(source.resolve()), "verified_prefix_records": pivot}
    archive_header.pop("override", None)
    save_trace(output, archive_header, child)
    previous = {key: before[key] for key in ("button", "selected", "counts", "destination", "played_event")
                if key in before}
    return {"source": result(parent[-1]), "branch": result(child[-1]),
            "turn": actual["turn"], "question": actual["title"], "decision_id": choice.prompt_id,
            "previous_answer": previous, "new_answer": asdict(choice),
            "verified_prefix_records": pivot, "file": str(output)}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workshop", type=Path)
    commands = parser.add_subparsers(dest="command", required=True)
    for name in ("verify", "list", "inspect", "branch"):
        command = commands.add_parser(name)
        command.add_argument("trace", type=Path)
        if name == "verify":
            command.add_argument("--output", type=Path, help="Zapisz sprawdzoną kopię z pełną listą opcji.")
        if name == "list":
            command.add_argument("--turn", type=int)
        if name in {"inspect", "branch"}:
            command.add_argument("--at", type=int, required=True, help="Identyfikator pytania w dzienniku.")
            command.add_argument("--player", help="Odpowiadający gracz, jeśli pytanie się powtarza.")
        if name == "branch":
            command.add_argument("--button", default="commit", help="Przycisk oferowany przez silnik, np. commit, pass, cancel.")
            command.add_argument("--select", action="append", default=[], help="Identyfikator opcji. Można powtórzyć.")
            command.add_argument("--count", action="append", default=[], metavar="OPCJA=LICZBA")
            command.add_argument("--destination", help="Cel podróży przy wyborze akcji podróży.")
            command.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.command in {"verify", "branch"} and args.workshop is None:
        parser.error("Polecenie wymaga --workshop przed nazwą polecenia.")
    try:
        header, rows = load_trace(args.trace)
        if args.command == "verify":
            rebuilt = rerun(args.workshop, header, archived_choices(header, rows))
            compare(rows, rebuilt)
            answer = {"verified": True, "records": len(rows), "result": result(rebuilt[-1])}
            if args.output:
                save_trace(args.output, header, rebuilt)
                answer["file"] = str(args.output)
        elif args.command == "list":
            fields = ("decision_id", "turn", "player", "title", "selected", "counts", "destination", "button")
            answer = [{key: row[key] for key in fields if key in row} for _, _, row in questions(rows)
                      if row.get("title") != "[private]" and (args.turn is None or row["turn"] == args.turn)]
        else:
            step, index, row = locate(rows, args.at, args.player)
            if row.get("title") == "[private]":
                raise ValueError("To pytanie jest prywatne.")
            if args.command == "inspect":
                answer = inspect(rows, index, row)
            else:
                counts = {}
                for item in args.count:
                    key, separator, value = item.rpartition("=")
                    if not separator or not key or key in counts:
                        raise ValueError("Podaj każdą wartość licznika raz w formacie OPCJA=LICZBA.")
                    counts[key] = int(value)
                choice = DecisionOverride(args.at, args.button, tuple(args.select), counts,
                                          args.destination, step, row["player"])
                answer = fork(args.workshop, header, rows, choice, index, args.output, args.trace)
        print(json.dumps(answer, ensure_ascii=False, indent=2))
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as exc:
        print(f"Błąd odtworzenia: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
