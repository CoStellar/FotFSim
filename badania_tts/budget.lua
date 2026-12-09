-- Measure parts and player inventories at the existing engine's mutation points.
local Budget = {}

local function add(t, key, amount)
  if amount > 0 then t[key] = (t[key] or 0) + amount end
end

local function group(t, key)
  if not t[key] then t[key] = {} end
  return t[key]
end

local function card_counts(cards)
  local counts = {}
  for _, card in ipairs(cards) do add(counts, Data.symbolOfCard(card) or "event", 1) end
  return counts
end

local function inventory(state, player)
  local hand = card_counts(state.players[player].hand)
  local tokens = U.copy(state.players[player].tokens)
  local total = {}
  for _, sym in ipairs(U.SYMBOLS) do total[sym] = (hand[sym] or 0) + (tokens[sym] or 0) end
  return { cards = hand, tokens = tokens, symbols = total }
end

function Budget.attach(emit, snapshot, isengard, record_terminal_loss)
  local game, ledger, action, placement, loss_reason, discarding
  local terminal_loss
  local decision_hero, decision_task, trip
  local frodo = "frodo_sam"

  local function event_turn()
    return group(ledger.turns, tostring(game.turn.n))
  end

  local function scope(module, name, set)
    local original = assert(module[name], name)
    module[name] = function(...)
      local restore = set(...)
      local values = table.pack(original(...))
      restore()
      return table.unpack(values, 1, values.n)
    end
  end

  local function action_scope(name)
    return function()
      local previous = action
      action = name
      return function() action = previous end
    end
  end

  for key, label in pairs({
    travel = "travel", attack = "attack", capture = "capture", muster = "muster",
    prepare = "prepare", fellowship = "fellowship", objectiveAction = "objective",
    ability = "ability", playEvent = "event", battle = "battle", fate = "reroll",
    samsAid = "sams_aid", handLimit = "hand_limit",
  }) do scope(Steps, key, action_scope(label)) end
  -- Travel may finish its action inside the attack or an event's script.
  -- Scopes restore the outer classification after the nested effect resolves.

  local function placement_scope(name)
    return function()
      local previous = placement
      placement = name
      return function() placement = previous end
    end
  end

  scope(Steps, "reinforce", placement_scope("reinforcements"))
  scope(Steps, "skiesDarken", placement_scope("skies"))
  scope(Steps, "drumsOfWar", placement_scope("drums"))

  local function reason_scope(name)
    return function()
      local previous = loss_reason
      loss_reason = name
      return function() loss_reason = previous end
    end
  end

  scope(State, "placeShadow", reason_scope("shadow_supply"))
  scope(Havens, "check", reason_scope("haven_fallen"))
  scope(Draw, "cards", reason_scope("player_deck_shortage"))
  scope(Skies, "iSeeYou", reason_scope("eye_on_frodo"))
  scope(Search, "apply", reason_scope("search_roll"))
  scope(Steps, "wheelsOfSaruman", reason_scope("saruman_card"))
  scope(Steps, "putOnTheRing", reason_scope("put_on_ring"))

  local function update_reserve()
    local reserve = game.supply.shadow
    ledger.shadow.min_reserve = math.min(reserve, ledger.shadow.min_reserve)
    if reserve == 0 then
      ledger.shadow.first_empty_turn = ledger.shadow.first_empty_turn or game.turn.n
      event_turn().empty_at_some_point = true
    end
  end

  local place = State.addTroops
  function State.addTroops(state, site, army, amount)
    local missing = place(state, site, army, amount)
    if state == game then
      if army == "shadow" then
        local count = group(ledger.shadow.placement, placement or "other")
        add(count, "attempted", amount)
        add(count, "placed", amount - missing)
        add(count, "denied", missing)
        local turn = event_turn()
        turn.shadow_added = (turn.shadow_added or 0) + amount - missing
        turn.shadow_denied = (turn.shadow_denied or 0) + missing
        update_reserve()
      else
        add(group(ledger.allies.added, action or "other"), army, amount - missing)
      end
    end
    return missing
  end

  local remove = State.removeTroops
  function State.removeTroops(state, site, army, amount)
    local removed = remove(state, site, army, amount)
    if state == game and removed > 0 then
      if army == "shadow" then
        local method = (action or "other") .. ":" .. state.phase
        add(ledger.shadow.removed, method, removed)
        local turn = event_turn()
        turn.shadow_removed = (turn.shadow_removed or 0) + removed
      else
        add(group(ledger.allies.removed, action or "other"), army, removed)
      end
    end
    return removed
  end

  local reinforce = Shadow.reinforce
  function Shadow.reinforce(state, site)
    local result = reinforce(state, site)
    if state == game and result == "captured" then
      add(ledger.shadow.reinforcement_blocked, site, 1)
    end
    return result
  end

  local move = State.moveTroops
  function State.moveTroops(state, from, to, army, amount)
    local moved = move(state, from, to, army, amount)
    if state == game and trip and army ~= "shadow" then trip.allies = trip.allies + moved end
    return moved
  end

  local travel = Travel.apply
  function Travel.apply(state, plan)
    local previous = trip
    trip = { allies = 0 }
    local result = travel(state, plan)
    trip = previous
    return result
  end

  local spend = Turn.spendAction
  function Turn.spendAction(state, character)
    spend(state, character)
    if state == game then
      add(ledger.actions, action or "other", 1)
      add(group(event_turn(), "actions"), action or "other", 1)
      add(ledger.actions_by_hero, character, 1)
      local credited = state.phase == "actions" and decision_hero == character and decision_task or "unassigned"
      isengard.spend(character, credited)
      add(group(ledger.actions_by_task, credited), character == frodo and "frodo" or "other_heroes", 1)
      if character ~= frodo then
        local kind = action or "other"
        if trip then kind = trip.allies > 0 and "travel_loaded" or "travel_without_troops" end
        add(group(ledger.other_heroes_action_kinds_by_task, credited), kind, 1)
      end
    end
  end

  local extras = Turn.addActions
  if extras then
    function Turn.addActions(state, character, amount)
      local result = extras(state, character, amount)
      if state == game then ledger.extra_actions = ledger.extra_actions + amount end
      return result
    end
  end

  local lose = State.loseHope
  function State.loseHope(state, amount, why)
    local lost = lose(state, amount, why)
    if state == game then
      local reason = loss_reason or why or "other"
      if lost > 0 and state.hope == 0 then terminal_loss = reason end
      add(ledger.hope_lost, reason, lost)
      add(group(event_turn(), "hope_lost"), reason, lost)
    end
    return lost
  end

  local gain = State.gainHope
  function State.gainHope(state, amount)
    local added = gain(state, amount)
    if state == game then ledger.hope_gained = ledger.hope_gained + added end
    return added
  end

  local payment = Pay.apply
  function Pay.apply(state, player, items)
    local previous = discarding
    discarding = "paid"
    payment(state, player, items)
    discarding = previous
    if state == game then
      local purpose = action or "other"
      for _, item in ipairs(items) do
        add(group(group(ledger.players[player].spend, purpose), item.kind), item.symbol, 1)
      end
    end
  end

  local discard = State.discard
  function State.discard(state, player, card)
    discard(state, player, card)
    if state == game and not discarding then
      add(group(ledger.players[player].discard, action or "other"), Data.symbolOfCard(card) or "event", 1)
    end
  end

  local token = State.gainToken
  function State.gainToken(state, player, symbol, amount)
    local received = token(state, player, symbol, amount)
    if state == game then
      add(group(ledger.players[player].tokens_gained, action or "other"), symbol, received)
    end
    return received
  end

  local return_token = State.returnToken
  function State.returnToken(state, player, symbol)
    return_token(state, player, symbol)
    if state == game and not discarding then
      add(group(ledger.players[player].tokens_lost, action or "other"), symbol, 1)
    end
  end

  local pass_token = State.passToken
  function State.passToken(state, from, to, symbol)
    pass_token(state, from, to, symbol)
    if state == game then
      add(ledger.players[from].tokens_passed, symbol, 1)
      add(ledger.players[to].tokens_received, symbol, 1)
    end
  end

  local draw = Draw.cards
  function Draw.cards(state, player, count)
    local cards, skies, missing = draw(state, player, count)
    if state == game then
      for sym, n in pairs(card_counts(cards)) do add(ledger.players[player].draw, sym, n) end
      add(ledger.player_deck, "cards_taken", #cards + #skies)
      add(ledger.player_deck, "skies_drawn", #skies)
      add(ledger.player_deck, "draw_shortage", missing)
    end
    return cards, skies, missing
  end

  local take = Steps.toHand
  function Steps.toHand(player, card, ...)
    local result = take(player, card, ...)
    if G == game then add(ledger.players[player].extra_draw, Data.symbolOfCard(card) or "event", 1) end
    return result
  end

  local fellowship = Actions.fellowship
  function Actions.fellowship(state, char, option, card)
    local to = fellowship(state, char, option, card)
    if state == game then
      local from = option.mode == "take" and option.colour or State.ownerOf(state, char)
      local symbol = Data.symbolOfCard(card) or "event"
      add(ledger.players[from].passed, symbol, 1)
      add(ledger.players[to].received, symbol, 1)
    end
    return to
  end

  Events.on("dice.roll", function(roll)
    if game then add(ledger.dice, roll.kind .. ":" .. game.phase, #roll.rolled) end
  end)

  local function observe_resources()
    local party_r, frodo_r = 0, Pay.count(game, ledger.frodo_owner, "resistance")
    for _, player in ipairs(game.players.order) do party_r = party_r + Pay.count(game, player, "resistance") end
    local ready = ledger.ring
    ready.frodo_resistance_peak = math.max(ready.frodo_resistance_peak, frodo_r)
    ready.team_resistance_peak = math.max(ready.team_resistance_peak, party_r)
    if frodo_r >= 5 then ready.first_frodo_five = ready.first_frodo_five or game.turn.n end
    if party_r >= 5 then ready.first_team_five = ready.first_team_five or game.turn.n end
    if Obj.othersDone(game) then ready.first_preconditions = ready.first_preconditions or game.turn.n end
    isengard.sample("observed_state")
  end

  local function readiness()
    local state = snapshot(game)
    local ring = state.goals.destroy_the_one_ring
    local challenge = state.goals.challenge_sauron
    local frodo_inventory = state.players[ring.frodo_owner].symbols
    local hops = ring.travel_hops.frodo_sam
    local total_actions = U.sum(ledger.actions_by_hero)
    local frodo_actions = ledger.actions_by_hero[frodo] or 0
    return {
      actions_all = total_actions, actions_other_heroes = total_actions - frodo_actions,
      actions_by_task = U.copy(ledger.actions_by_task),
      other_heroes_action_kinds_by_task = U.copy(ledger.other_heroes_action_kinds_by_task),
      turn = game.turn.n, phase = game.phase, active_player = game.turn.player,
      hope = game.hope, player_deck_size = state.decks.player_size,
      frodo_location = ring.frodo_location, frodo_resistance = ring.resistance_owned,
      frodo_stealth = frodo_inventory.stealth, travel_hops = hops,
      shortest_route_symbols = ring.nominal_shortest_route.symbols,
      challenge_missing = challenge.missing_troops,
      task_prerequisites_met = ring.preconditions_met,
      ready_on_board = ring.preconditions_met and hops == 0 and ring.resistance_owned >= 5 and game.hope > 0,
    }
  end

  local complete = Steps.completeObjective
  function Steps.completeObjective(id, ...)
    local report = G == game and game.objectives[id] and not game.objectives[id].done
    local before_reward = report and readiness() or nil
    complete(id, ...)
    if report and game.objectives[id].done then
      ledger.milestones[id] = { before_reward = before_reward, after_reward = readiness() }
    end
  end

  local function board_shadow(state)
    local total = 0
    for _, place in ipairs(BOARD.locationOrder) do total = total + State.troops(state, place, "shadow") end
    return total
  end

  local function register_turn()
    observe_resources()
    local turn = event_turn()
    turn.player = game.turn.player
    turn.reserve_start = game.supply.shadow
  end

  local begin = Turn.begin
  function Turn.begin(state, colour)
    if state == game then event_turn().reserve_end = state.supply.shadow end
    begin(state, colour)
    if state == game then
      decision_hero, decision_task = nil, nil
      register_turn()
    end
  end

  return {
    start = function(state)
      terminal_loss = nil
      game, action, placement, loss_reason, discarding = state, nil, nil, nil, nil
      decision_hero, decision_task, trip = nil, nil, nil
      ledger = {
        seed = state.studySeed, frodo_owner = State.ownerOf(state, "frodo_sam"),
        shadow = { start_board = board_shadow(state), start_reserve = state.supply.shadow,
          min_reserve = state.supply.shadow, placement = {}, removed = {}, reinforcement_blocked = {} },
        allies = { added = {}, removed = {} },
        players = {}, actions = {}, actions_by_hero = {}, actions_by_task = {}, other_heroes_action_kinds_by_task = {}, extra_actions = 0, turns = {},
        hope_lost = {}, hope_gained = 0, player_deck = {}, dice = {}, milestones = {},
        ring = { frodo_resistance_peak = 0, team_resistance_peak = 0 },
      }
      for _, player in ipairs(state.players.order) do
        ledger.players[player] = { start = inventory(state, player), draw = {}, extra_draw = {},
          tokens_gained = {}, spend = {}, discard = {}, passed = {}, received = {},
          tokens_passed = {}, tokens_received = {}, tokens_lost = {} }
      end
      ledger.isengard_audit = isengard.start(state)
      register_turn()
    end,
    observe = observe_resources,
    decision = function(id, task, prompt)
      isengard.decision(prompt)
      decision_hero = id and id:match("^%w+:([%w_]+)") or nil
      decision_task = task
    end,
    finish = function()
      observe_resources()
      event_turn().reserve_end = game.supply.shadow
      ledger.shadow.end_board = board_shadow(game)
      ledger.shadow.end_reserve = game.supply.shadow
      ledger.player_deck.remaining = #game.decks.player
      for player, detail in pairs(ledger.players) do detail.finish = inventory(game, player) end
      ledger.finish_readiness = readiness()
      ledger.turn_count = game.turn.n
      ledger.initial_hope = BOARD.setup.hope
      ledger.final_hope = game.hope
      if record_terminal_loss then ledger.terminal_hope_loss = terminal_loss end
      emit("budget", ledger)
    end,
  }
end

return Budget
