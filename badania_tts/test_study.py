import json
import os
from pathlib import Path
import unittest
from collections import Counter
import csv
from io import StringIO
import subprocess
from tempfile import TemporaryDirectory
from unittest.mock import patch

from budget_report import analyze, check, shadow_flow
from isengard_report import analyze as analyze_isengard
from report import render, write_csv
from matrix import configurations
from optimize import load_experiment
from profiles import normalize
from replay import archived_choices, compare, fork, load_trace, locate, rerun, save_trace
from study import SCRIPT_SHA, DecisionOverride, audit_rules, extract_script, run_series, summarize


@unittest.skipUnless(os.environ.get("TTS_WORKSHOP"), "Set TTS_WORKSHOP to the Workshop package")
class WorkshopTest(unittest.TestCase):
    def setUp(self):
        self.package = Path(os.environ["TTS_WORKSHOP"])

    def test_cross_engine_fixture_separates_wipe_from_capture(self):
        rows = [line.split("\t") for line in audit_rules(self.package).splitlines()]
        self.assertIn(["battle", "0", "2", "3", "24", "216", "56", "32"], rows)
        self.assertIn(["battle", "1", "2", "3", "103", "216", "135", "32"], rows)
        self.assertIn(["deck", "after_dealing", "49"], rows)
        frontier = [(int(row[2]), int(row[3])) for row in rows if row[:2] == ["route", "stealth_only"]]
        self.assertEqual(frontier, [(7, 8), (8, 6), (10, 5), (11, 4), (12, 3)])

    def test_printed_mechanics_and_recorded_workshop_divergence(self):
        rows = [line.split("\t") for line in audit_rules(self.package).splitlines()
                if line.startswith("mechanic\t")]
        cases = {case: outcome for _, case, outcome, _ in rows}
        self.assertEqual(len([outcome for outcome in cases.values() if outcome == "pass"]), 14)
        self.assertEqual(cases["ring_can_win_and_spends_five"], "pass")
        self.assertEqual(cases["ring_final_search_can_lose"], "pass")
        self.assertEqual(cases["wheels_majority_overrides_active_on_disagreement"], "documented_difference")

    def test_setup_matches_first_game_for_three_players(self):
        rows = run_series(self.package, 1, 1, "random", True)
        setup = next(row for row in rows if row["type"] == "setup")
        self.assertEqual((setup["hope"], setup["threat_index"], setup["shadow_draw_count"]), (6, 1, 2))
        self.assertEqual((setup["player_deck_size"], setup["shadow_deck_size"], setup["shadow_discard_size"]),
                         (49, 39, 11))
        self.assertEqual([len(hand) for hand in setup["hands"].values()], [3, 3, 3])
        self.assertIn("frodo_sam", setup["characters"][setup["first_player"]])
        self.assertEqual(set(setup["objectives"]), {
            "blessing_of_the_elves", "saruman_staff_broken", "challenge_sauron", "destroy_the_one_ring",
        })
        result = rows[-1]
        self.assertIn(result["outcome"], {"won", "lost"})
        self.assertEqual(result["decisions"], sum(row["type"] == "decision" for row in rows))

    def test_guided_policy_completes_blessing_in_seed_two(self):
        rows = run_series(self.package, 2, 1, "guided", True)
        decisions = [row for row in rows if row["type"] == "decision"]
        self.assertTrue(rows[-1]["objectives"]["blessing_of_the_elves"])
        self.assertTrue(any(row.get("destination") == "rivendell" and row.get("rationale")
                            for row in decisions))
        self.assertFalse(any(row.get("selected") or row.get("counts")
                             for row in decisions if row.get("title") == "[private]"))

    def test_telemetry_contract_and_reports_for_full_game(self):
        rows = run_series(self.package, 35, 1, "guided", True)
        result = rows[-1]
        snapshots = [row for row in rows if row["type"] == "snapshot"]
        boundaries = Counter((row["turn"], row["boundary"]) for row in snapshots)
        for turn in range(1, result["turns"] + 1):
            self.assertEqual(boundaries[turn, "turn_start"], 1)
            self.assertEqual(boundaries[turn, "turn_end"], 1)
            self.assertEqual(boundaries[turn, "before_action"], boundaries[turn, "after_action"])
        first = snapshots[0]["state"]
        last = snapshots[-1]["state"]
        self.assertEqual(last["goals"]["destroy_the_one_ring"]["resistance_missing"], 1)
        self.assertEqual(last["goals"]["challenge_sauron"]["missing_troops"],
                         {"elf": 0, "gondor": 0, "rohirrim": 0})
        losses = sum(row["amount"] for row in rows if row["type"] == "hope_loss")
        gains = sum(row["amount"] for row in rows if row["type"] == "hope_gain")
        self.assertEqual(first["hope"] + gains - losses, last["hope"])
        self.assertTrue(any(row["type"] == "hope_loss" and row.get("reason") == "haven_fallen"
                            for row in rows))
        self.assertFalse(any("player" in row["state"]["decks"] or "shadow" in row["state"]["decks"]
                             for row in snapshots))
        self.assertIn("### Tura 17", render(rows))
        output = StringIO()
        with patch("sys.stdout", output):
            write_csv(rows)
        table = list(csv.DictReader(StringIO(output.getvalue())))
        self.assertEqual(len(table), 3 * result["turns"])
        self.assertEqual(sum(int(row["actions_spent"]) for row in table),
                         sum(row["type"] == "action_spent" for row in rows))
        untraced = run_series(self.package, 35, 1, "guided", False)[-1]
        self.assertEqual({k: v for k, v in result.items() if k != "cpu_seconds"},
                         {k: v for k, v in untraced.items() if k != "cpu_seconds"})

    def test_budget_reconciles_resources_and_keeps_result(self):
        rows = run_series(self.package, 35, 1, "guided", True, budget=True)
        measured = next(row for row in rows if row["type"] == "budget")
        check(measured)
        self.assertEqual(shadow_flow(measured), (34, 30, 4, 11))
        self.assertEqual(measured["shadow"]["start_board"], 29)
        self.assertEqual(measured["shadow"]["end_board"], 48)
        self.assertEqual(measured["ring"]["first_team_five"], 9)
        self.assertEqual(measured["ring"]["first_frodo_five"], 16)
        self.assertEqual(sum(measured["actions"].values()), 62)
        aggregate = analyze([measured])
        self.assertEqual(aggregate["actions"]["spent"], 62)
        challenge = measured["milestones"]["challenge_sauron"]["after_reward"]
        self.assertEqual((challenge["turn"], challenge["hope"], challenge["frodo_resistance"],
                          challenge["frodo_stealth"], challenge["travel_hops"]), (17, 5, 4, 3, 5))
        self.assertEqual(challenge["actions_by_task"]["challenge_sauron"]["other_heroes"], 29)
        kinds = challenge["other_heroes_action_kinds_by_task"]["challenge_sauron"]
        self.assertEqual(sum(kinds.values()), 29)
        self.assertGreater(kinds["travel_loaded"], 0)
        self.assertGreater(kinds["travel_without_troops"], 0)
        self.assertEqual((challenge["actions_other_heroes"], challenge["actions_all"]), (55, 62))
        self.assertEqual(aggregate["actions"]["spent_other_heroes"], 55)
        self.assertTrue(challenge["task_prerequisites_met"])
        self.assertFalse(challenge["ready_on_board"])
        blessing = measured["milestones"]["blessing_of_the_elves"]
        self.assertEqual(blessing["after_reward"]["hope"], blessing["before_reward"]["hope"] + 1)
        self.assertEqual(aggregate["ring"]["task_prerequisites_met_and_frodo_ends_with_five_R"], 0)
        plain = run_series(self.package, 35, 1, "guided", False)[-1]
        self.assertEqual({k: v for k, v in rows[-1].items() if k != "cpu_seconds"},
                         {k: v for k, v in plain.items() if k != "cpu_seconds"})

    def test_guarded_policy_changes_offered_attack_priority(self):
        rows = run_series(self.package, 1, 1, "guarded", True, budget=True)
        changed = [row for row in rows
                   if row.get("evaluation", {}).get("standard_action")
                   and row["selected"][0] != row["evaluation"]["standard_action"]]
        self.assertEqual(len(changed), rows[-1]["defence_overrides"])
        self.assertEqual(len(changed), 1)
        self.assertEqual(changed[0]["selected"], ["attack:aragorn"])
        self.assertIn("attack:aragorn", changed[0]["offered_options"])
        self.assertIn("helms_deep", changed[0]["rationale"])
        check(next(row for row in rows if row["type"] == "budget"))

    def test_isengard_conditions_are_observed_before_payment(self):
        rows = run_series(self.package, 35, 1, "guided", False, budget=True)
        measured = next(row for row in rows if row["type"] == "budget")
        audit = measured["isengard_audit"]
        self.assertEqual(audit["first"]["board_ready"]["turn"], 3)
        self.assertEqual(audit["first"]["coincide"]["turn"], 5)
        self.assertEqual(audit["first"]["capture_offered"]["turn"], 8)
        capture, = audit["captures"]
        self.assertEqual((capture["hero"], capture["valor_before"], capture["shadow_before"]),
                         ("eowyn", 3, 0))
        self.assertGreaterEqual(capture["serial"], audit["first"]["coincide"]["serial"])
        summary = analyze_isengard([measured])
        self.assertEqual(summary["captures_first_hero"], {"eowyn": 1})
        self.assertEqual(summary["lags"]["coincidence_to_capture"]["mean"], 3)
        self.assertEqual(summary["valor_transfers"], {})

    def test_adaptive_objectives_in_another_scenario(self):
        rows = run_series(self.package, 1000, 1, "adaptive", True, budget=True,
                          scenario="keep_the_darkness_at_bay", difficulty="introductory", players=3)
        setup = next(row for row in rows if row["type"] == "setup")
        self.assertEqual(set(setup["objectives"]), {
            "confront_the_balrog", "oathbreakers", "subdue_umbar", "destroy_the_one_ring",
        })
        result = rows[-1]
        decisions = [row for row in rows if row["type"] == "decision"]
        chosen = [row for row in decisions if row["prompt"] == "turn"]
        self.assertTrue(any(row.get("task") in set(setup["objectives"]) for row in chosen))
        self.assertTrue(all(row["selected"][0] in row["offered_options"] for row in chosen))
        self.assertEqual(result["validation_fallbacks"], 0)
        self.assertFalse(any(row.get("selected") or row.get("counts") for row in decisions
                             if row.get("title") == "[private]"))
        check(next(row for row in rows if row["type"] == "budget"))

    def test_adaptive_reaches_final_action_in_the_steward_scenario(self):
        rows = run_series(self.package, 4305, 1, "adaptive", True, scenario="sons_of_the_steward",
                          difficulty="heroic", players=2)
        result = rows[-1]
        self.assertEqual(result["final_offered_turn"], result["final_selected_turn"])
        self.assertTrue(all(done for task, done in result["objectives"].items()
                            if task != "destroy_the_one_ring"))
        final_roll = next(row for row in rows if row["type"] == "dice"
                          and (row.get("action") or {}).get("selected") == "objective:frodo_sam:destroy_the_one_ring")
        self.assertEqual(final_roll["kind"], "search")

    def test_solo_random_setup_and_legal_results(self):
        rows = run_series(self.package, 27, 2, "adaptive", True, scenario="random",
                          difficulty="heroic", players=1)
        setups = [row for row in rows if row["type"] == "setup"]
        for setup in setups:
            player, = setup["characters"]
            self.assertEqual(len(setup["characters"][player]), 5)
            self.assertEqual(len(setup["objectives"]), 5)
        self.assertNotEqual(set(setups[0]["objectives"]), set(setups[1]["objectives"]))
        self.assertEqual(summarize(rows)["validation_fallbacks"], 0)

    def test_replay_can_fork_twice_and_verify_the_complete_branch(self):
        header = {"type": "series", "script_sha256": SCRIPT_SHA, "trace_schema": 4,
                  "count": 1, "first_seed": 12000, "players": 1,
                  "scenario": "keep_the_darkness_at_bay", "difficulty": "introductory", "policy": "campaign"}
        original = rerun(self.package, header, ())
        with TemporaryDirectory() as directory:
            home = Path(directory)
            source, first, second = (home / f"{name}.jsonl" for name in ("source", "first", "second"))
            save_trace(source, header, original)
            step, index, row = locate(original, 57, None)
            travel = DecisionOverride(57, selected=("travel:frodo_sam",), destination="the_shire",
                                      step=step, player=row["player"])
            fork(self.package, header, original, travel, index, first, source)
            first_header, first_rows = load_trace(first)
            step, index, row = locate(first_rows, 199, None)
            self.assertTrue(row["title"].startswith("Sam's Aid"))
            aid = DecisionOverride(199, counts={"friendship": 0}, step=step, player=row["player"])
            fork(self.package, first_header, first_rows, aid, index, second, first)
            second_header, second_rows = load_trace(second)
            rebuilt = rerun(self.package, second_header, archived_choices(second_header, second_rows))
            compare(second_rows, rebuilt)
            self.assertEqual(len(second_header["interventions"]), 2)
            self.assertEqual((rebuilt[-1]["outcome"], rebuilt[-1]["hope"]), ("won", 1))
            impossible = DecisionOverride(57, selected=("travel:frodo_sam",), destination="mount_doom", step=57)
            with self.assertRaisesRegex(RuntimeError, "destination outside the offered list"):
                rerun(self.package, header, (impossible,))

    def test_replay_can_change_the_action_type_without_changing_its_prior_state(self):
        header = {"type": "series", "script_sha256": SCRIPT_SHA, "trace_schema": 4,
                  "count": 1, "first_seed": 24201, "players": 2,
                  "scenario": "keep_the_darkness_at_bay", "difficulty": "introductory", "policy": "route_guard"}
        original = rerun(self.package, header, ())
        step, index, row = locate(original, 153, None)
        self.assertEqual(row["selected"], ["fellowship:merry_pippin"])
        change = DecisionOverride(153, selected=("travel:frodo_sam",), destination="minas_morgul",
                                  step=step, player=row["player"])
        with TemporaryDirectory() as directory:
            home = Path(directory)
            source = home / "source.jsonl"
            save_trace(source, header, original)
            result = fork(self.package, header, original, change, index, home / "branch.jsonl", source)
        self.assertEqual(result["verified_prefix_records"], index)
        self.assertEqual((result["branch"]["outcome"], result["branch"]["hope"]), ("won", 8))

    def test_same_seed_repeats_between_processes(self):
        def measured():
            return [{key: value for key, value in row.items() if key != "cpu_seconds"}
                    for row in run_series(self.package, 1, 5, "random", True)]

        self.assertEqual(measured(), measured())

    def test_final_route_keeps_stealth_for_barad_dur(self):
        setup = {"scenario": "keep_the_darkness_at_bay", "players": 2}
        original = run_series(self.package, 24201, 1, "route_guard", True, **setup)
        planned = run_series(self.package, 24201, 1, "mordor_final", True, **setup)
        _, before, old = locate(original, 184, None)
        _, after, new = locate(planned, 184, None)
        compare(original[:before - 1], planned[:after - 1])
        self.assertEqual(original[before - 1]["state"], planned[after - 1]["state"])
        self.assertEqual((old["destination"], new["destination"]), ("plateau_of_gorgoroth", "udun"))
        projected = {route["dest"]: route for route in new["evaluation"]["final_routes"]}
        self.assertEqual(projected["udun"]["odds"], projected["plateau_of_gorgoroth"]["odds"])
        self.assertGreater(projected["udun"]["hope_on_win"], projected["plateau_of_gorgoroth"]["hope_on_win"])
        _, _, search = locate(planned, 188, None)
        self.assertEqual(search["selected"], ["stealth"])
        self.assertEqual((planned[-1]["outcome"], planned[-1]["hope"]), ("won", 8))

    def test_action_block_selection_is_independent_of_logging(self):
        setup = {"scenario": "keep_the_darkness_at_bay", "players": 2}
        for policy in ("route_guard", "mordor_final"):
            for seed in (24060, 24179):
                with self.subTest(policy=policy, seed=seed):
                    verbose = run_series(self.package, seed, 1, policy, True, **setup)[-1]
                    quick = run_series(self.package, seed, 1, policy, False, **setup)[-1]
                    self.assertEqual({k: v for k, v in verbose.items() if k != "cpu_seconds"},
                                     {k: v for k, v in quick.items() if k != "cpu_seconds"})

    def test_crossing_guard_keeps_friendship_when_frodo_can_survive_without_sam(self):
        setup = {"scenario": "keep_the_darkness_at_bay", "players": 2}
        original = run_series(self.package, 24004, 1, "mordor_final", True, **setup)
        planned = run_series(self.package, 24004, 1, "crossing_guard", True, **setup)
        _, _, original_aid = locate(original, 75, None)
        _, _, planned_aid = locate(planned, 75, None)
        self.assertEqual(original_aid["counts"]["friendship"], 2)
        self.assertEqual(planned_aid["counts"]["friendship"], 0)
        _, _, departure = locate(planned, 96, None)
        self.assertEqual(departure["destination"], "dol_amroth")
        self.assertEqual(planned[-1]["validation_fallbacks"], 0)

    def test_haven_guard_can_attack_upstream_in_riders_of_rohan(self):
        setup = {"scenario": "riders_of_rohan", "difficulty": "heroic", "players": 2}
        original = run_series(self.package, 42203, 1, "crossing_guard", True, **setup)
        planned = run_series(self.package, 42203, 1, "haven_guard", True, **setup)
        _, before, trip = locate(original, 122, None)
        _, after, attack = locate(planned, 122, None)
        self.assertEqual(original[before - 1]["state"], planned[after - 1]["state"])
        self.assertEqual(trip["destination"], "carrock")
        self.assertIn("attack:eomer", attack["offered_options"])
        self.assertEqual(attack["selected"], ["attack:eomer"])
        self.assertIn("lorien", attack["rationale"])
        self.assertEqual(planned[-1]["validation_fallbacks"], 0)

    def test_rider_focus_preserves_an_action_on_the_planned_move(self):
        rows = run_series(self.package, 42203, 1, "rider_focus", True,
                          scenario="riders_of_rohan", difficulty="heroic", players=2)
        _, _, toggle = locate(rows, 28, None)
        _, index, move = locate(rows, 29, None)
        self.assertEqual(toggle["selected"], ["ability:eomer:1"])
        self.assertEqual(move["selected"], ["travel:eomer"])
        before = rows[index - 1]["state"]
        after = next(row["state"] for row in rows[index + 1:]
                     if row.get("boundary") == "after_action" and row["action"]["decision_id"] == 29)
        self.assertNotEqual(before["positions"]["eomer"], after["positions"]["eomer"])
        self.assertEqual(before["turn_budget"]["spent"], after["turn_budget"]["spent"])

    def test_final_spare_does_not_replace_elronds_support_with_staging(self):
        setup = {"scenario": "keep_the_darkness_at_bay", "players": 2}
        combined = run_series(self.package, 45513, 1, "final_sync", True, **setup)
        spare = run_series(self.package, 45513, 1, "final_spare", True, **setup)
        _, before, moved = locate(combined, 64, None)
        _, after, prepared = locate(spare, 64, None)
        self.assertEqual(combined[before - 1]["state"], spare[after - 1]["state"])
        self.assertEqual(moved["destination"], "pelargir")
        self.assertEqual(prepared["selected"], ["prepare:frodo_sam"])

    def test_tradeoff_protects_elronds_support_when_travel_has_no_search(self):
        rows = run_series(self.package, 45513, 1, "final_tradeoff", True,
                          scenario="keep_the_darkness_at_bay", players=2)
        _, _, choice = locate(rows, 64, None)
        assessment = choice["evaluation"]["tradeoff"]
        self.assertEqual((assessment["destination"], assessment["dice"]), ("pelargir", 0))
        self.assertEqual(assessment["outcome"], "protect_action")
        self.assertEqual(choice["selected"], ["prepare:frodo_sam"])

    def test_tradeoff_reorders_travel_without_consuming_the_other_heros_block(self):
        rows = run_series(self.package, 47130, 1, "final_tradeoff", True,
                          scenario="keep_the_darkness_at_bay", players=2)
        _, _, first = locate(rows, 209, None)
        _, _, second = locate(rows, 211, None)
        assessment = first["evaluation"]["tradeoff"]
        self.assertEqual((assessment["baseline_actions"], assessment["remaining_actions"]), (4, 4))
        self.assertEqual(first["selected"], ["travel:frodo_sam"])
        self.assertEqual(second["selected"], [assessment["baseline"]])
        self.assertEqual((second["turn"], second["destination"]), (first["turn"], assessment["baseline_dest"]))
        self.assertEqual(rows[-1]["preparation_tradeoffs"]["resumed_travel"], 1)

    def test_waypoint_protects_the_route_to_minas_tirith_against_a_detour(self):
        rows = run_series(self.package, 47122, 1, "final_waypoint", True,
                          scenario="keep_the_darkness_at_bay", players=2)
        _, _, choice = locate(rows, 140, None)
        assessment = choice["evaluation"]["tradeoff"]
        self.assertEqual((assessment["destination"], choice["destination"]), ("eastemnet", "edoras"))
        self.assertEqual((assessment["outcome"], assessment["waypoint"]), ("protect_waypoint", "minas_tirith"))

    def test_frodo_uses_stealth_for_six_dice_and_keeps_it_for_zero_dice(self):
        rows = run_series(self.package, 47130, 1, "frodo_caution", True,
                          scenario="keep_the_darkness_at_bay", players=2)
        _, _, bree = locate(rows, 88, None)
        _, _, dunland = locate(rows, 160, None)
        for choice, dice, selected in ((bree, "6 dice", "stealth"), (dunland, "0 dice", "search")):
            details = {option["id"]: option["detail"] for option in choice["offered_details"]}
            self.assertEqual(details, {"stealth": "no search", "search": dice})
            self.assertEqual(choice["selected"], [selected])
        self.assertEqual(rows[-1]["validation_fallbacks"], 0)

    def test_turn_plan_preserves_two_attacks_after_eomers_transport(self):
        setup = {"scenario": "random", "difficulty": "standard", "players": 3}
        rows = run_series(self.package, 62004, 1, "turn_plan", True, **setup)
        choice = next(row for row in rows
                      if row["type"] == "decision" and (row.get("evaluation") or {}).get("turn_plan"))
        plan = choice["evaluation"]["turn_plan"]
        self.assertEqual(choice["selected"], ["travel:eomer"])
        self.assertEqual(plan["legs"], ["fords_of_isen", "isengard"])
        self.assertEqual((plan["direct_left"], plan["exchange_left"], plan["reserved_actions"]), (2, 1, 2))
        attacks = [row for row in rows if row["type"] == "decision" and row["turn"] == 3
                   and row.get("selected") == ["attack:eomer"]]
        self.assertEqual(len(attacks), 2)

    def test_cancelled_horses_prompt_resumes_ordinary_actions(self):
        rows = run_series(self.package, 126102, 1, "frodo_stealth", True,
                          scenario="random", difficulty="standard", players=3)
        decisions = [row for row in rows if row["type"] == "decision"]
        cancels = [i for i, row in enumerate(decisions)
                   if row.get("title") == "Rohan Lends Horses: which location?" and row["button"] == "cancel"]
        self.assertTrue(cancels)
        for index in cancels:
            following = decisions[index + 1]
            self.assertEqual((following["prompt"], following["button"]), ("turn", "commit"))
        self.assertEqual(rows[-1]["validation_fallbacks"], 0)

    def test_public_forecast_tracks_draws_and_preserves_eagles_until_frodos_actions(self):
        rows = run_series(self.package, 126343, 1, "public_forecast", True,
                          scenario="keep_the_darkness_at_bay", difficulty="introductory", players=2)
        odds = {}
        for row in rows:
            forecast = (row.get("evaluation") or {}).get("skies_forecast")
            if row["type"] == "decision" and forecast:
                odds.setdefault(row["turn"], forecast["any"])
        for turn, chance in ((1, 2/13), (6, 2/3), (7, 1/13), (11, 0), (14, 0), (15, 1/8)):
            self.assertAlmostEqual(odds[turn], chance)
        flight = next(row for row in rows if row["type"] == "decision"
                      and row.get("title") == "Eagles: move Frodo & Sam where?")
        self.assertEqual((flight["phase"], flight["turn"], flight["selected"]), ("actions", 15, ["mount_doom"]))
        self.assertEqual((rows[-1]["outcome"], rows[-1]["final_selected_turn"]), ("won", 15))

    def test_profile_enables_earlier_stealth_and_survives_replay(self):
        header = {"first_seed": 47885, "scenario": "keep_the_darkness_at_bay", "difficulty": "introductory",
                  "players": 2, "policy": "final_spare", "profile": {"search": {}}}
        original = rerun(self.package, {key: value for key, value in header.items() if key != "profile"}, ())
        configured = rerun(self.package, header, ())
        _, before, base = locate(original, 30, "Red")
        _, after, tuned = locate(configured, 30, "Red")
        compare(original[:before], configured[:after])
        self.assertEqual((base["selected"], tuned["selected"]), (["search"], ["stealth"]))
        self.assertEqual(configured[-1]["validation_fallbacks"], 0)

    def test_move_lookahead_checks_payment_before_committing_to_a_route(self):
        # A is one edge closer to the goal, but its next edge requires Friendship.
        source = """local planning = dofile(arg[1])
local function link(to, symbols) return {to = to, symbols = symbols or {}} end
local function place(...) return {paths = {...}} end
local view = {positions = {aragorn = "start"}, actions_left = {aragorn = 2},
  resources = {friendship = 0, stealth = 0, resistance = 0, valor = 0},
  route_weights = {lookahead = 1, shortage = 0, payment = .45, danger = .35},
  map = {start = place(link("a"), link("b")), a = place(link("start"), link("goal", {friendship = 1})),
    b = place(link("start"), link("c")), c = place(link("b"), link("goal")),
    goal = place(link("a", {friendship = 1}), link("c"))}}
assert(planning.travel(view, "aragorn", "goal", {"a", "b"}, {}) == "a")
view.route_weights.lookahead = 2
assert(planning.travel(view, "aragorn", "goal", {"a", "b"}, {}) == "b")
assert(planning.travel(view, "aragorn", "goal", {"a"}, {}) == "a")
"""
        with TemporaryDirectory() as directory:
            path = Path(directory) / "route.lua"
            path.write_text(source, encoding="utf-8")
            subprocess.run(["texlua", str(path), str(Path(__file__).with_name("planning.lua"))], check=True)

    def test_defence_caps_expected_recovery_at_both_enemy_count_and_reserve_deficit(self):
        source = """local defence = dofile(arg[1])
local view = {map = {site = {shadow = 1, friendly = 2, region = "rohan"}},
  locations = {"site"}, positions = {}, nazgul = {}, march_next = {}, troop_supply = {shadow = 0},
  defence_settings = {reserve_target = 3, reserve_weight = 23}}
local score, _, _, recovery = defence.attack(view, "site")
assert(score and math.abs(recovery - 8/9) < 1e-10)
view.troop_supply.shadow = 2
local _, _, _, last_missing = defence.attack(view, "site")
assert(recovery == last_missing)
view.troop_supply.shadow = 3
assert(defence.attack(view, "site") == nil)
"""
        with TemporaryDirectory() as directory:
            path = Path(directory) / "defence_reserve.lua"
            path.write_text(source, encoding="utf-8")
            subprocess.run(["texlua", str(path), str(Path(__file__).with_name("defence.lua"))], check=True)

    def test_defence_forecast_can_prioritize_a_longer_but_frequent_march(self):
        source = """local defence = dofile(arg[1])
local function field(status, shadow)
  return {status = status, region = "rohan", shadow = shadow, friendly = 0}
end
local view = {map = {a = field("haven", 0), b = field("haven", 0), road = field(nil, 0), source = field(nil, 3)},
  locations = {"a", "b", "road", "source"}, positions = {}, nazgul = {},
  march_from = {a = {"source"}, b = {"road"}, road = {"source"}}}
assert(defence.forecast(view, 3)[1].haven == "a")
view.march_weights = {a = {source = 1}, b = {road = 8}, road = {source = 8}}
local best = defence.forecast(view, 3, true)[1]
assert(best.haven == "b" and best.steps == 2 and table.concat(best.path, ",") == "source,road,b")
"""
        with TemporaryDirectory() as directory:
            path = Path(directory) / "defence_forecast.lua"
            path.write_text(source, encoding="utf-8")
            subprocess.run(["texlua", str(path), str(Path(__file__).with_name("defence.lua"))], check=True)

    def test_defence_can_approach_a_battle_to_replenish_an_empty_reserve(self):
        profile = {"search": {}, "defence": {"reserve_target": 3, "reserve_weight": 23, "approach": True}}
        rows = run_series(self.package, 62005, 1, "final_spare", True, profile=profile,
                          scenario="random", difficulty="standard", players=3)
        _, index, move = locate(rows, 136, None)
        _, _, attack = locate(rows, 139, None)
        self.assertEqual(rows[index - 1]["state"]["supply"]["shadow"], 0)
        self.assertEqual((move["selected"], move["destination"]), (["travel:gimli"], "gladden_fields"))
        self.assertEqual((attack["selected"], attack["turn"]), (["attack:gimli"], move["turn"]))
        state = next(row["state"] for row in rows if row.get("boundary") == "after_action"
                     and row["action"]["decision_id"] == 139)
        self.assertGreater(state["supply"]["shadow"], 0)

    def test_final_escort_moves_frodo_with_permission_without_an_action(self):
        rows = run_series(self.package, 44940, 1, "final_escort", True,
                          scenario="riders_of_rohan", difficulty="epic", players=2)
        _, index, move = locate(rows, 144, None)
        _, _, consent = locate(rows, 146, None)
        self.assertEqual(move["selected"], ["travel:eomer"])
        self.assertEqual(consent["button"], "commit")
        self.assertEqual(rows[index - 1]["state"]["positions"]["frodo_sam"], "dunland")
        after = next(row["state"] for row in rows[index + 1:]
                     if row.get("boundary") == "after_action" and row["action"]["decision_id"] == 144)
        self.assertEqual(after["positions"]["frodo_sam"], "fords_of_isen")
        self.assertNotIn("frodo_sam", after["turn_budget"]["spent"])


class InputTest(unittest.TestCase):
    def test_profile_rejects_an_invalid_weight_and_action(self):
        for profile in ({"route": {"danger": -1}}, {"actions": [{"action": "objective", "bias": 8}]},
                        {"search": {"block_unprotected": 1}},
                        {"defence": {"reserve_target": -1, "reserve_weight": 20}}):
            with self.assertRaises(ValueError):
                normalize(profile)

    def test_experiment_rejects_overlap_between_training_and_check(self):
        setup = {"scenario": "your_first_game", "difficulty": "introductory", "players": 2,
                 "train_seed": 20, "train_count": 5, "check_seed": 24, "check_count": 5}
        with TemporaryDirectory() as directory:
            path = Path(directory) / "experiment.json"
            path.write_text(json.dumps({"setups": [setup], "profiles": {"test": {}}}), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "rozłączne"):
                load_experiment(path)

    def test_matrix_has_every_scenario_level_and_player_count(self):
        cases = set(configurations())
        self.assertEqual(len(cases), 80)
        for scenario, level in {(scenario, level) for scenario, level, _ in cases}:
            self.assertEqual({players for name, difficulty, players in cases
                              if (name, difficulty) == (scenario, level)}, {1, 2, 3, 4, 5})

    def test_summary_handles_different_tasks_in_a_random_series(self):
        rows = [
            {"type": "result", "outcome": "lost", "turns": 2, "decisions": 3,
             "objectives": {"task_a": True, "destroy_the_one_ring": False}},
            {"type": "result", "outcome": "lost", "turns": 2, "decisions": 4,
             "objectives": {"task_b": False, "destroy_the_one_ring": False}},
        ]
        summary = summarize(rows)
        self.assertEqual(summary["objectives_available"], {"task_a": 1, "task_b": 1, "destroy_the_one_ring": 2})
        self.assertEqual(summary["objectives_completed"]["task_b"], 0)
        self.assertEqual(summary["all_before_ring"], 1)

    def test_unknown_package_cannot_execute(self):
        with self.assertRaises(ValueError):
            extract_script(b"unrecognized")
