"""Run a local study using the existing Tabletop Simulator Workshop engine."""

import argparse
from dataclasses import dataclass, field
from hashlib import sha256
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
from time import perf_counter

from profiles import load as load_profile, normalize, write_wire

WORKSHOP_SHA = "07e9b846a552745587cb0a83ee968de8b7cdce0f69d0749bdc8793fc19dd55b6"
SCRIPT_SHA = "d4e583c6f25e1994ef06ab28716699ffb9cc79cc93684d6e1d6fa7ba8d20ac97"
PORTABLE_LUA = Path(__file__).with_name("runner.lua")
POLICIES = ("pass", "random", "guided", "guarded", "parallel", "split_roles", "early_frodo", "eowyn_capture", "tactical", "cooperative", "planner", "adaptive", "campaign", "horizon", "route_guard", "mordor_final", "crossing_guard", "haven_guard", "rider_focus", "final_sync", "final_meeting", "final_staging", "final_spare", "final_escort", "final_tradeoff", "final_waypoint", "frodo_stealth", "frodo_caution", "ring_en_route", "ring_with_travel")


POLICIES += ("turn_plan", "hero_order", "hero_order_confirmed", "public_forecast", "eagles_timing")

LEVELS = ("introductory", "standard", "heroic", "epic", "legendary")
SCENARIOS = {
    "your_first_game": LEVELS[:2],
    "keep_the_darkness_at_bay": LEVELS[:2],
    "riders_of_rohan": LEVELS[2:4],
    "fate_of_the_elves": LEVELS[2:4],
    "sons_of_the_steward": LEVELS[2:4],
    "no_hero_too_small": LEVELS[4:],
    "random": LEVELS,
}
ANALYSIS_FILES = (
    "runner.lua", "strategy.lua", "goals.lua", "telemetry.lua", "budget.lua",
    "defence.lua", "isengard_audit.lua", "tactics.lua", "planning.lua", "adaptive.lua",
)


@dataclass(frozen=True)
class DecisionOverride:
    prompt_id: int
    button: str = "commit"
    selected: tuple[str, ...] = ()
    counts: dict[str, int] = field(default_factory=dict)
    destination: str | None = None
    step: int | None = None
    player: str | None = None

    def wire(self) -> str:
        if self.prompt_id < 1 or (self.step is not None and self.step < 1) or not self.button:
            raise ValueError("Zmiana wymaga dodatniego identyfikatora pytania i przycisku.")
        if any(type(value) is not int or value < 0 for value in self.counts.values()):
            raise ValueError("Wartości liczników muszą być nieujemnymi liczbami całkowitymi.")
        fields = [str(self.prompt_id), str(self.step or 0), self.player or "", self.button,
                  self.destination or "", *("+" + key for key in self.selected),
                  *("#" + key + "=" + str(value) for key, value in sorted(self.counts.items()))]
        if any(any(c in value for c in "\t\r\n\0") for value in fields):
            raise ValueError("Identyfikatory decyzji nie mogą zawierać znaków sterujących.")
        return "\t".join(fields)


def extract_script(package: bytes) -> bytes:
    if sha256(package).hexdigest() != WORKSHOP_SHA:
        raise ValueError("Oczekiwano sprawdzonej wersji pakietu Steam Workshop 3840490293.")
    marker = b"\x02LuaScript\0"
    start = package.index(marker) + len(marker)
    length = struct.unpack_from("<I", package, start)[0]
    script = package[start + 4 : start + 4 + length - 1]
    if sha256(script).hexdigest() != SCRIPT_SHA:
        raise ValueError("Skrypt Lua w pakiecie nie zgadza się ze sprawdzoną wersją.")
    return script


def run_series(package: Path, seed: int, count: int, policy: str, trace: bool, *,
               budget: bool = False, scenario: str = "your_first_game",
               difficulty: str = "introductory", players: int = 3,
               override: tuple[int, str, str | None] | None = None,
               decisions: tuple[DecisionOverride, ...] = (), profile: dict | None = None) -> list[dict]:
    if not 1 <= count <= 1000 or not 1 <= seed <= 2_147_483_647 - count:
        raise ValueError("Podaj od 1 do 1000 partii i dodatnie ziarna poniżej 2147483647.")
    if trace and count > 20:
        raise ValueError("Pełny dziennik jest dostępny dla serii do 20 partii.")
    if policy not in POLICIES:
        raise ValueError("Nieznana polityka.")
    if profile is not None:
        if policy != "final_spare":
            raise ValueError("Profile JSON rozszerzają politykę final_spare.")
        profile = normalize(profile)
    if override is not None:
        if decisions:
            raise ValueError("Użyj jednej metody zmiany decyzji.")
        prompt_id, button, option = override
        decisions = (DecisionOverride(prompt_id, button, (option,) if option else ()),)
    if decisions and (count != 1 or not trace):
        raise ValueError("Zmiana decyzji wymaga jednej partii i pełnego dziennika.")
    if scenario not in SCENARIOS or difficulty not in SCENARIOS[scenario] or not 1 <= players <= 5:
        raise ValueError("Nieobsługiwana kombinacja scenariusza, poziomu trudności lub liczby graczy.")
    script = extract_script(package.read_bytes())
    with tempfile.TemporaryDirectory(prefix="tts-study-") as directory:
        path = Path(directory) / "engine.lua"
        path.write_bytes(script)
        extra_arguments = ["-"]
        if decisions:
            plan = Path(directory) / "decisions.tsv"
            plan.write_text("\n".join(choice.wire() for choice in decisions), encoding="utf-8")
            extra_arguments[0] = str(plan)
        if profile is not None:
            profile_path = Path(directory) / "profile.tsv"
            write_wire(profile_path, profile)
            extra_arguments.append(str(profile_path))
        process = subprocess.run(
            ["texlua", str(PORTABLE_LUA), str(path), str(seed), str(count),
             policy, "trace" if trace else "summary", str(PORTABLE_LUA.with_name("strategy.lua")),
             str(PORTABLE_LUA.with_name("goals.lua")), str(PORTABLE_LUA.with_name("telemetry.lua")),
             str(PORTABLE_LUA.with_name("budget.lua")), "budget" if budget else "no_budget",
             str(PORTABLE_LUA.with_name("defence.lua")), str(PORTABLE_LUA.with_name("isengard_audit.lua")), str(PORTABLE_LUA.with_name("tactics.lua")),
             str(PORTABLE_LUA.with_name("planning.lua")), str(PORTABLE_LUA.with_name("adaptive.lua")),
             scenario, difficulty, str(players), *extra_arguments],
            capture_output=True, text=True, timeout=max(120, count * 2),
        )
    if process.returncode:
        raise RuntimeError((process.stderr or process.stdout).splitlines()[-1])
    rows = [json.loads(line) for line in process.stdout.splitlines()]
    results = [row for row in rows if row["type"] == "result"]
    if [row["seed"] for row in results] != list(range(seed, seed + count)):
        raise RuntimeError("Seria nie zawiera wyniku dla każdego ziarna.")
    return rows


def summarize(rows: list[dict]) -> dict:
    results = [row for row in rows if row["type"] == "result"]
    count = len(results)
    tasks = sorted({task for row in results for task in row["objectives"]})
    return {
        "games": count,
        "wins": sum(row["outcome"] == "won" for row in results),
        "mean_turns": sum(row["turns"] for row in results) / count,
        "decisions": sum(row["decisions"] for row in results),
        "validation_fallbacks": sum(row.get("validation_fallbacks", 0) for row in results),
        "final_offered": sum("final_offered_turn" in row for row in results),
        "final_selected": sum("final_selected_turn" in row for row in results),
        "objectives_completed": {
            task: sum(row["objectives"].get(task, False) for row in results)
            for task in tasks
        },
        "objectives_available": {
            task: sum(task in row["objectives"] for row in results) for task in tasks
        },
        "all_before_ring": sum(all(done for task, done in row["objectives"].items()
                                    if task != "destroy_the_one_ring") for row in results),
    }


def audit_rules(package: Path) -> str:
    script = extract_script(package.read_bytes())
    with tempfile.TemporaryDirectory(prefix="tts-audit-") as directory:
        path = Path(directory) / "engine.lua"
        path.write_bytes(script)
        process = subprocess.run(
            ["texlua", str(PORTABLE_LUA.with_name("rules_audit.lua")), str(path),
             str(PORTABLE_LUA.with_name("mechanics_audit.lua"))],
            capture_output=True, text=True, timeout=30,
        )
    if process.returncode:
        raise RuntimeError((process.stderr or process.stdout).strip())
    return process.stdout


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workshop", type=Path, required=True)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--count", type=int, default=1)
    parser.add_argument("--policy", choices=(*POLICIES, "both"), default="adaptive")
    parser.add_argument("--scenario", choices=SCENARIOS, default="your_first_game")
    parser.add_argument("--difficulty", choices=LEVELS)
    parser.add_argument("--players", choices=range(1, 6), type=int, default=3)
    parser.add_argument("--trace", action="store_true")
    parser.add_argument("--budget", action="store_true")
    parser.add_argument("--rules-audit", action="store_true")
    parser.add_argument("--profile", type=Path, help="Wagi i reguły akcji w JSON dla final_spare.")
    parser.add_argument("--override", nargs="+", metavar="VALUE",
                        help="Odtwórz jedną partię ze zmienioną odpowiedzią: ID przycisk [opcja].")
    args = parser.parse_args()
    difficulty = args.difficulty or ("standard" if args.scenario == "random" else SCENARIOS[args.scenario][0])
    policies = ("pass", "random") if args.policy == "both" else (args.policy,)
    try:
        if args.rules_audit:
            print(audit_rules(args.workshop), end="")
            return 0
        override = None
        if args.override:
            if len(args.override) not in (2, 3) or int(args.override[0]) < 1:
                raise ValueError("Podaj ID pytania, przycisk i opcjonalnie jedną opcję.")
            override = (int(args.override[0]), args.override[1], args.override[2] if len(args.override) == 3 else None)
        profile = load_profile(args.profile) if args.profile else None
        for policy in policies:
            started = perf_counter()
            rows = run_series(args.workshop, args.seed, args.count, policy, args.trace,
                              budget=args.budget, scenario=args.scenario, difficulty=difficulty, players=args.players,
                              override=override, profile=profile)
            print(json.dumps({"type": "series", "workshop": "3840490293",
                              "script_sha256": SCRIPT_SHA, "policy": policy,
                              "difficulty": difficulty, "scenario": args.scenario,
                              "players": args.players, "first_seed": args.seed, "count": args.count,
                              "override": override,
                              **({"profile": profile} if profile is not None else {}),
                              "trace_schema": 4 if args.trace else None,
                              "budget_schema": 5 if args.budget else None,
                              "analysis_sha256": {
                                  name: sha256(PORTABLE_LUA.with_name(name).read_bytes()).hexdigest()
                                  for name in ANALYSIS_FILES
                              }}))
            for row in rows:
                print(json.dumps(row, ensure_ascii=False))
            summary = summarize(rows)
            print(json.dumps({"type": "summary", "policy": policy,
                              "wall_seconds": perf_counter() - started, **summary}))
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as exc:
        print(f"Błąd badania: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
