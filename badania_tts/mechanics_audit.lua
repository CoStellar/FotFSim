-- Directed checks against the pinned Workshop implementation.
-- The result rows explicitly distinguish expected conformance from observed deviations.
local function output(id, result, detail)
  print(table.concat({ "mechanic", id, result, detail }, "\t"))
end

local function check(id, passed)
  assert(passed, "Mechanics fixture failed: " .. id)
  output(id, "pass", "matches printed rule")
end

local function fresh()
  return Setup.newGame({colours = {"Red", "White", "Blue"}, seed = 1,
    difficulty = "introductory", preset = "your_first_game"})
end

local state = fresh()
local special = 0
for _, card in ipairs(state.decks.shadowDiscard) do
  if Data.card(card).data.special then special = special + 1 end
end
check("setup_shadow_and_nazgul", #state.decks.shadow == 39 and #state.decks.shadowDiscard == 11
  and special == 2 and U.sum(state.nazgul) == 9 and state.supply.shadow == 19)
local stack_size = { 13, 12, 12, 12 }
local top, proper = #state.decks.player, true
for _, size in ipairs(stack_size) do
  local skies = 0
  for i = top, top - size + 1, -1 do
    if Data.isSkies(state.decks.player[i]) then skies = skies + 1 end
  end
  if skies ~= 1 then proper = false end
  top = top - size
end
check("setup_one_skies_per_stack", proper and top == 0)

local first, second = "frodo_sam", "legolas"
Turn.spendAction(state, first)
for _ = 1, 4 do Turn.spendAction(state, second) end
check("turn_one_then_four", Turn.actionsLeft(state, first) == 0 and Turn.actionsLeft(state, second) == 0
  and state.turn.spent[first] == 1 and state.turn.spent[second] == 4)
Turn.begin(state, "Red")
for _ = 1, 4 do Turn.spendAction(state, first) end
Turn.spendAction(state, second)
check("turn_four_then_one", state.turn.spent[first] == 4 and state.turn.spent[second] == 1
  and Turn.actionsLeft(state, first) == 0 and Turn.actionsLeft(state, second) == 0)
state = fresh()
local red_before = Pay.count(state, "Red", "stealth")
Turn.begin(state, "White")
State.gainToken(state, "White", "stealth", 1)
local plan = { char = "merry_pippin", to = "bree", companions = { "frodo_sam" },
  troops = {}, frodo = "stealth", payer = "White" }
local combined = Travel.cost({char = plan.char, companions = plan.companions,
  frodo = plan.frodo, pathCost = {stealth = 1}})
local white_before = Pay.count(state, "White", "stealth")
plan.payment = Pay.default(state, "White", Travel.cost(plan))
local travel = Travel.apply(state, plan)
check("travel_frodo_companion_payer", combined.stealth == 2 and not travel.search
  and State.charLoc(state, first) == "bree" and Pay.count(state, "White", "stealth") == white_before - 1
  and Pay.count(state, "Red", "stealth") == red_before and state.turn.spent.merry_pippin == 1)

state = fresh()
local named = {}
for _, card in ipairs(state.decks.shadow) do
  local detail = Data.card(card).data
  named[detail.back] = card
end
state.decks.shadow = {named.flag, named.banner}
local revealed, back = Shadow.flip(state)
check("shadow_read_next_back", revealed == named.banner and back == "flag"
  and Shadow.mode(revealed, back) == "advance")
local previous = #state.decks.shadow
local in_discard = #state.decks.shadowDiscard
local old_bottom = state.decks.shadow[1]
local recycled = Skies.dangerIntensifies(state)
check("skies_recycle_above_draw_pile", recycled == in_discard and #state.decks.shadow == previous + in_discard
  and state.decks.shadow[1] == old_bottom and #state.decks.shadowDiscard == 0
  and #state.decks.shadowResolve == 1)
state.status.isengard = "haven"
local shadow_supply = state.supply.shadow
check("no_reinforcement_in_captured_isengard", Shadow.reinforce(state, "isengard") == "captured"
  and state.supply.shadow == shadow_supply)

state = fresh()
state.supply.shadow, state.hope = 0, 4
local placed, missing = State.placeShadow(state, "isengard", 3)
check("shadow_supply_shortage_per_piece", placed == 0 and missing == 3 and state.hope == 1)
state = fresh()
state.decks.player = {}
local cards, skies, missing_cards = Draw.cards(state, "Red", 2)
check("empty_player_deck_cost_per_card", #cards == 0 and #skies == 0
  and missing_cards == 2 and state.hope == 4)

state = fresh()
state.nazgul = { misty_mountains = 1 }
local steps = Shadow.closerSteps(state, "misty_mountains")
check("nazgul_tied_steps_toward_frodo", #steps == 2 and U.contains(steps, "enedwaith")
  and U.contains(steps, "rhudaur"))

state = fresh()
state.nazgul = { rhudaur = 2 }
state.troops.rivendell = { shadow = 3, elf = 1 }
state.eye = "gondor"
check("search_dice_count_and_exposed_in_haven", Search.diceCount(state, "rivendell", {}) == 5
  and Search.effect(state, "rivendell", "exposed").hope == 0
  and Search.effect(state, "rivendell", "weary").hope == 1
  and Search.effect(state, "weather_hills", "exposed").hope == 1)

local winner, _, closed = Shadow.tallyVotes({ Red = "despair", White = "oath", Blue = "oath" },
  { "Red", "White", "Blue" })
assert(winner == "oath" and closed, "Pinned implementation no longer matches documented ballot")
output("wheels_majority_overrides_active_on_disagreement", "documented_difference",
       "Workshop chooses majority oath; printed card leaves unresolved disagreement to active Red")

local function ring_fixture(hope, face)
  G = fresh()
  for _, id in ipairs(G.objectiveOrder) do
    G.objectives[id].done = id ~= "destroy_the_one_ring"
  end
  G.hope = hope
  G.characters.frodo_sam.loc = "mount_doom"
  G.troops.mount_doom = {}
  G.nazgul.mordor = 0
  local holder = State.ownerOf(G, "frodo_sam")
  State.gainToken(G, holder, "resistance", 5)
  Turn.begin(G, holder)
  local tasks = {}
  for _, option in ipairs(Obj.actionOptions(G, "frodo_sam")) do tasks[option.id] = true end
  assert(tasks.destroy_the_one_ring)
  local pending = {}
  Host = { after = function(_, callback) pending[#pending + 1] = callback end }
  local actual_dice, scripted = Roll.dice
  if face then
    Roll.dice = function(_, n)
      scripted = n
      local faces = {}
      for i = 1, n do faces[i] = face end
      return faces
    end
  end
  Director.start(function() Steps.objectiveAction("frodo_sam", "destroy_the_one_ring") end)
  local count = 0
  while Director.running() do
    count = count + 1
    assert(count <= 80, "finale did not terminate")
    if #pending > 0 then
      local callback = table.remove(pending, 1)
      callback()
    else
      local prompt = assert(Prompt.current)
      assert(Prompt.answer(prompt.id, Prompt.startAnswer(prompt), Prompt.waitingOn(prompt)[1]))
    end
  end
  Roll.dice = actual_dice
  assert(not Director.failed, Director.failed)
  return G.result, G.hope, G.objectives.destroy_the_one_ring.done, scripted, G.players[holder].tokens.resistance
end

local result, hope, done, dice, resistance = ring_fixture(8)
check("ring_can_win_and_spends_five", result == "won" and hope == 8 and done and not dice and resistance == 0)
result, hope, done, dice = ring_fixture(1, 1)
check("ring_final_search_can_lose", result == "lost" and hope == 0 and not done and dice == 7)
