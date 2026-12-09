"""Measure the study over all listed scenarios, levels and player counts."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from itertools import product
import json
from pathlib import Path
import subprocess
from time import perf_counter

from study import POLICIES, SCENARIOS, run_series, summarize


def configurations():
    for scenario, levels in SCENARIOS.items():
        for level, players in product(levels, range(1, 6)):
            yield scenario, level, players


def measure(package, seed, count, policy, configuration):
    scenario, level, players = configuration
    label = {"scenario": scenario, "difficulty": level, "players": players, "policy": policy}
    start = perf_counter()
    try:
        rows = run_series(package, seed, count, policy, False, scenario=scenario, difficulty=level, players=players)
    except (OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as exc:
        return {**label, "error": str(exc)}
    return {**label, **summarize(rows), "seconds": perf_counter() - start}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workshop", type=Path, required=True)
    parser.add_argument("--policy", choices=POLICIES, nargs="+", default=["adaptive"])
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--count", type=int, default=3)
    parser.add_argument("--workers", type=int, default=3)
    args = parser.parse_args()
    failed = 0
    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        jobs = [pool.submit(measure, args.workshop, args.seed, args.count, policy, config)
                for config, policy in product(configurations(), args.policy)]
        for job in jobs:
            record = job.result()
            failed += "error" in record
            print(json.dumps({"seed": args.seed, "count": args.count, **record}, ensure_ascii=False), flush=True)
    return int(bool(failed))


if __name__ == "__main__":
    raise SystemExit(main())
