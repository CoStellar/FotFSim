"""Compare action and route profiles on the same deals, then check on new deals."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from functools import partial
import json
from pathlib import Path
import subprocess

from profiles import normalize
from study import SCENARIOS, run_series, summarize


def load_experiment(path):
    raw = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(raw, dict) or raw.keys() != {"setups", "profiles"}:
        raise ValueError("Eksperyment wymaga pól setups i profiles.")
    if not isinstance(raw["profiles"], dict) or not raw["profiles"] or "bazowy" in raw["profiles"]:
        raise ValueError("Podaj przynajmniej jeden nazwany profil.")
    profiles = {name: normalize(profile) for name, profile in raw["profiles"].items()}
    setups = raw["setups"]
    if not isinstance(setups, list) or not setups:
        raise ValueError("Podaj przynajmniej jedno ustawienie gry.")
    used = set()
    for setup in setups:
        fields = {"scenario", "difficulty", "players", "train_seed", "train_count", "check_seed", "check_count"}
        if not isinstance(setup, dict) or setup.keys() != fields:
            raise ValueError("Ustawienie musi zawierać scenariusz, poziom, graczy i dwie pule rozdań.")
        scenario, difficulty, players = (setup[key] for key in ("scenario", "difficulty", "players"))
        if not isinstance(scenario, str) or difficulty not in SCENARIOS.get(scenario, ()) or type(players) is not int or not 1 <= players <= 5:
            raise ValueError("Nieobsługiwane ustawienie gry.")
        for split in ("train", "check"):
            start, count = setup[f"{split}_seed"], setup[f"{split}_count"]
            if type(start) is not int or type(count) is not int or not 1 <= count <= 1000 or not 1 <= start <= 2_147_483_647 - count:
                raise ValueError("Każda pula wymaga dodatniego ziarna i od 1 do 1000 partii.")
            for seed in range(start, start + count):
                case = (scenario, difficulty, players, seed)
                if case in used:
                    raise ValueError("Rozdania w obrębie jednej konfiguracji muszą być rozłączne.")
                used.add(case)
    return setups, profiles


def score(summary):
    return tuple(summary[key] for key in ("wins", "final_selected", "all_before_ring", "tasks"))


def measure(package, setups, split, candidate):
    name, profile = candidate
    cases = []
    for setup in setups:
        params = {key: setup[key] for key in ("scenario", "difficulty", "players")}
        seed, count = setup[f"{split}_seed"], setup[f"{split}_count"]
        rows = run_series(package, seed, count, "final_spare", False, **params, profile=profile)
        summary = summarize(rows)
        if summary["validation_fallbacks"]:
            raise ValueError(f"Profil {name} wymagał zastępczej odpowiedzi silnika.")
        cases.append({**params, "seed": seed, **summary})
    keys = ("games", "wins", "final_selected", "all_before_ring")
    total = {key: sum(case[key] for case in cases) for key in keys}
    total["tasks"] = sum(sum(case["objectives_completed"].values()) - case["wins"] for case in cases)
    return {"name": name, "total": total, "cases": cases}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workshop", type=Path, required=True)
    parser.add_argument("--config", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--best-profile", type=Path, required=True)
    parser.add_argument("--workers", type=int, default=3)
    args = parser.parse_args()
    if args.workers < 1 or args.output.resolve() == args.best_profile.resolve():
        parser.error("Podaj co najmniej jednego pracownika i dwie odrębne ścieżki wynikowe.")
    try:
        setups, profiles = load_experiment(args.config)
        baseline = ("bazowy", None)
        with ThreadPoolExecutor(max_workers=args.workers) as pool:
            ranked = sorted(pool.map(partial(measure, args.workshop, setups, "train"), (baseline, *profiles.items())),
                            key=lambda entry: score(entry["total"]), reverse=True)
            winner = ranked[0]["name"]
            selected = profiles.get(winner)
            candidates = (baseline, (winner, selected)) if selected is not None else (baseline,)
            check = list(pool.map(partial(measure, args.workshop, setups, "check"), candidates))
        approved = selected is not None and score(check[1]["total"]) > score(check[0]["total"])
        recommended = winner if approved else baseline[0]
        report = {"selected": winner, "recommended": recommended, "candidate_profile": selected, "train": ranked, "check": check}
        for path, data in ((args.output, report), (args.best_profile, selected if approved else normalize({}))):
            path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(json.dumps({"selected": winner, "recommended": recommended,
                          "check": {entry["name"]: entry["total"] for entry in check}}, ensure_ascii=False))
        return 0
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as exc:
        parser.exit(1, f"Błąd optymalizacji. {exc}\n")


if __name__ == "__main__":
    raise SystemExit(main())
