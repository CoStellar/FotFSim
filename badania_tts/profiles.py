"""Validate declarative rules before passing them to the simulator."""

import json
from math import isfinite
from pathlib import Path
import re


ROUTE_DEFAULTS = {"danger": .35, "payment": .45, "shortage": 2.5, "lookahead": 1}
SEARCH_LIMITS = {"loss_probability": (.05, 0, 1), "low_hope": (4, 1, 8),
                 "low_hope_loss": (1, 0, 7), "spend_from_dice": (3, 1, 7), "expected_loss": (.65, 0, 7)}
ACTIONS = {"travel", "attack", "capture", "muster", "prepare", "fellowship", "ability"}
IDENTIFIER = re.compile(r"[a-z][a-z0-9_]*")


def number(value, lower, upper):
    return type(value) in (float, int) and lower <= value <= upper and isfinite(value)


def normalize(profile):
    if not isinstance(profile, dict) or profile.keys() - {"route", "actions", "search", "defence"}:
        raise ValueError("Profil może zawierać wyłącznie route, actions, search i defence.")
    route = profile.get("route", {})
    rules = profile.get("actions", [])
    if not isinstance(route, dict) or route.keys() - ROUTE_DEFAULTS.keys() or not all(
        number(value, 0, 20) for value in route.values()
    ):
        raise ValueError("Wagi tras muszą być liczbami od 0 do 20.")
    lookahead = route.get("lookahead", 1)
    if type(lookahead) is not int or not 1 <= lookahead <= 3:
        raise ValueError("lookahead musi być liczbą całkowitą od 1 do 3.")
    if not isinstance(rules, list):
        raise ValueError("actions musi być listą reguł.")
    for rule in rules:
        if not isinstance(rule, dict) or rule.keys() - {"action", "hero", "bias", "max_hope", "before_ring"}:
            raise ValueError("Nieznane pole w regule akcji.")
        if not isinstance(rule.get("action"), str) or rule["action"] not in ACTIONS or not number(rule.get("bias"), -30, 30):
            raise ValueError("Reguła wymaga typu akcji i przesunięcia oceny od −30 do 30.")
        hero = rule.get("hero", "")
        if "hero" in rule and (not isinstance(hero, str) or not IDENTIFIER.fullmatch(hero)):
            raise ValueError("hero musi być identyfikatorem postaci, np. frodo_sam.")
        if "max_hope" in rule and (type(rule["max_hope"]) is not int or not 1 <= rule["max_hope"] <= 8):
            raise ValueError("max_hope musi być liczbą całkowitą od 1 do 8.")
        if "before_ring" in rule and type(rule["before_ring"]) is not bool:
            raise ValueError("before_ring musi być wartością logiczną.")
    result = {"route": {**ROUTE_DEFAULTS, **route}, "actions": rules}
    if "defence" in profile:
        defence = profile["defence"]
        if (not isinstance(defence, dict)
                or defence.keys() - {"reserve_target", "reserve_weight", "approach", "forecast", "march_frequency",
                                     "turn_limit", "convoy_only"}
                or not {"reserve_target", "reserve_weight"} <= defence.keys()):
            raise ValueError("defence wymaga reserve_target i reserve_weight.")
        target, weight = defence["reserve_target"], defence["reserve_weight"]
        if type(target) is not int or not 0 <= target <= 8 or not number(weight, 0, 40):
            raise ValueError("Rezerwa musi być liczbą całkowitą od 0 do 8, a jej waga od 0 do 40.")
        if "approach" in defence and type(defence["approach"]) is not bool:
            raise ValueError("approach musi być wartością logiczną.")
        if "march_frequency" in defence and type(defence["march_frequency"]) is not bool:
            raise ValueError("march_frequency musi być wartością logiczną.")
        if "convoy_only" in defence and type(defence["convoy_only"]) is not bool:
            raise ValueError("convoy_only musi być wartością logiczną.")
        forecast = defence.get("forecast", 0)
        if type(forecast) is not int or not 0 <= forecast <= 6:
            raise ValueError("forecast musi być liczbą całkowitą od 0 do 6.")
        limit = defence.get("turn_limit", 0)
        if type(limit) is not int or not 0 <= limit <= 5:
            raise ValueError("turn_limit musi być liczbą całkowitą od 0 do 5.")
        result["defence"] = defence
    if "search" in profile:
        search = profile["search"]
        if not isinstance(search, dict) or search.keys() - {*SEARCH_LIMITS, "block_unprotected"}:
            raise ValueError("Nieznane ustawienie poszukiwania.")
        values = {key: search.get(key, default) for key, (default, _, _) in SEARCH_LIMITS.items()}
        values["block_unprotected"] = search.get("block_unprotected", False)
        if (not all(number(values[key], lower, upper) for key, (_, lower, upper) in SEARCH_LIMITS.items())
                or type(values["block_unprotected"]) is not bool):
            raise ValueError("Nieprawidłowy próg poszukiwania.")
        result["search"] = values
    return result


def load(path: Path):
    return normalize(json.loads(path.read_text(encoding="utf-8")))


def write_wire(path: Path, profile):
    route, rules = profile["route"], profile["actions"]
    lines = ["\t".join(str(route[key]) for key in ROUTE_DEFAULTS)]
    if defence := profile.get("defence"):
        lines.append(f"defence\t{defence['reserve_target']}\t{defence['reserve_weight']}\t{int(defence.get('approach', False))}"
                     f"\t{defence.get('forecast', 0)}\t{int(defence.get('march_frequency', False))}"
                     f"\t{defence.get('turn_limit', 0)}\t{int(defence.get('convoy_only', False))}")
    if search := profile.get("search"):
        lines.append("\t".join(("search", *(str(search[key]) for key in SEARCH_LIMITS),
                               str(int(search["block_unprotected"])))))
    for rule in rules:
        flags = str(int(rule["before_ring"])) if "before_ring" in rule else ""
        lines.append("\t".join((rule["action"], rule.get("hero", ""), str(rule["bias"]),
                                str(rule.get("max_hope", "")), flags)))
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
