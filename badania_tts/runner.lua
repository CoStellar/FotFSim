-- Headless host for the existing Workshop engine. No board rules live here.
local source, seed_arg, count_arg, policy, trace_arg = arg[1], arg[2], arg[3], arg[4], arg[5]
local seed, count = assert(tonumber(seed_arg)), assert(tonumber(count_arg))
local trace = trace_arg == "trace"
local function read_interventions(path)
  local changes = {}
  if not path or path == "-" then return changes end
  for line in io.lines(path) do
    local fields = {}
    for value in (line .. "\t"):gmatch("(.-)\t") do fields[#fields + 1] = value end
    local choice = { button = fields[4], dest = fields[5] ~= "" and fields[5] or nil, selected = {}, counts = {} }
    for i = 6, #fields do
      local item = fields[i]
      if item:sub(1, 1) == "+" then
        choice.selected[#choice.selected + 1] = item:sub(2)
      else
        local id, amount = item:match("^#(.+)=(%d+)$")
        choice.counts[assert(id, "Invalid counter in intervention")] = tonumber(amount)
      end
    end
    if next(choice.counts) == nil then choice.counts = nil end
    changes[#changes + 1] = { id = assert(tonumber(fields[1])), step = assert(tonumber(fields[2])),
      player = fields[3], answer = choice }
  end
  return changes
end

local interventions = read_interventions(arg[19])

local function read_profile(path)
  if not path then return nil end
  local file = assert(io.open(path, "r"))
  local danger, payment, shortage, lookahead = file:read("*l"):match("([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)")
  local profile = { route = { danger = tonumber(danger), payment = tonumber(payment), shortage = tonumber(shortage),
      lookahead = tonumber(lookahead) },
    actions = {} }
  for line in file:lines() do
    if line:sub(1, 8) == "defence\t" then
      local target, weight, approach, forecast, frequency, limit, convoy = line:match(
        "^defence\t([^\t]+)\t([^\t]+)\t?([01]?)\t?(%d*)\t?([01]?)\t?(%d*)\t?([01]?)$")
      assert(target and weight, "Malformed defence profile")
      profile.defence = { reserve_target = tonumber(target), reserve_weight = tonumber(weight), approach = approach == "1",
        forecast = tonumber(forecast) or 0, march_frequency = frequency == "1", turn_limit = tonumber(limit) or 0,
        convoy_only = convoy == "1" }
    elseif line:sub(1, 7) == "search\t" then
      local probability, low, loss, dice, expected, block = line:match("search\t([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t([01])")
      profile.search = { loss_probability = tonumber(probability), low_hope = tonumber(low), low_hope_loss = tonumber(loss),
        spend_from_dice = tonumber(dice), expected_loss = tonumber(expected), block_unprotected = block == "1" }
    else
      local action, hero, bias, hope, timing = line:match("([^\t]+)\t([^\t]*)\t([^\t]+)\t([^\t]*)\t([^\t]*)")
      local rules = profile.actions[action] or {}
      profile.actions[action] = rules
      rules[#rules + 1] = { hero = hero, bias = tonumber(bias), max_hope = tonumber(hope), before_ring = tonumber(timing) }
    end
  end
  file:close()
  return profile
end

local profile = read_profile(arg[20])

local file = assert(io.open(source, "rb"))
local script = file:read("*a")
file:close()
local boundary = assert(script:find("\n----#include table/host\n", 1, true),
                        "Workshop engine/host boundary not found")
assert(load(script:sub(1, boundary), "@workshop-engine"))()

local function stringify(value)
  local kind = type(value)
  if kind == "string" then
    return '"' .. value:gsub('[%z\1-\31\\"]', function(c)
      if c == '\\' or c == '"' then return '\\' .. c end
      return string.format("\\u%04x", c:byte())
    end) .. '"'
  end
  if kind == "number" or kind == "boolean" then return tostring(value) end
  if kind == "nil" then return "null" end
  local keys, array = {}, #value > 0
  for key in pairs(value) do
    keys[#keys + 1] = key
    if type(key) ~= "number" or key < 1 or key > #value or key % 1 ~= 0 then array = false end
  end
  if array then
    local items = {}
    for i, item in ipairs(value) do items[i] = stringify(item) end
    return "[" .. table.concat(items, ",") .. "]"
  end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local items = {}
  for _, key in ipairs(keys) do
    items[#items + 1] = stringify(tostring(key)) .. ":" .. stringify(value[key])
  end
  return "{" .. table.concat(items, ",") .. "}"
end

local function emit(kind, payload)
  payload.type = kind
  io.write(stringify(payload), "\n")
end

local jobs = {}
Host = { after = function(_, callback) jobs[#jobs + 1] = callback end }
Graph.build()
local goals = dofile(assert(arg[7]))
local defence = policy == "guarded" and dofile(assert(arg[11])) or nil
local horizon = policy == "horizon"
local defence_settings = profile and profile.defence
local haven_defence = (policy == "haven_guard" or defence_settings) and dofile(assert(arg[11])) or nil
local march_weights = defence_settings and defence_settings.march_frequency
  and haven_defence.march_weights(BOARD.battleLines, CARDS.shadow) or nil
local compare_preparation = policy == "final_tradeoff" or policy == "final_waypoint"
local search_rules = profile and profile.search
local turn_plan = policy == "turn_plan"
local public_forecast = policy == "public_forecast"
local eagles_timing = policy == "eagles_timing" or public_forecast
local hero_order = policy == "hero_order" or policy == "hero_order_confirmed" or eagles_timing
local ring_en_route = policy == "ring_en_route" or policy == "ring_with_travel"
local early_stealth = search_rules ~= nil or policy == "frodo_stealth" or policy == "frodo_caution"
  or ring_en_route or turn_plan or hero_order
local spare_preparation = policy == "final_spare" or compare_preparation or early_stealth
local final_preparation = {
  meetings = policy == "final_sync" or policy == "final_meeting" or spare_preparation,
  staging = policy == "final_sync" or policy == "final_staging" or spare_preparation,
  spare_only = spare_preparation,
  companions = policy == "final_escort",
  tradeoff = compare_preparation,
  protect_waypoint = policy == "final_waypoint",
  early_stealth = early_stealth,
  ring_en_route = ring_en_route,
  ring_cross_region_only = policy == "ring_en_route",
  turn_plan = turn_plan,
  hero_order = hero_order,
  require_confirmed_order = policy == "hero_order_confirmed",
  caution = policy == "frodo_caution" or search_rules and search_rules.block_unprotected,
  search_rules = search_rules,
}
local rider_focus = policy == "rider_focus" or final_preparation.meetings or final_preparation.staging
  or final_preparation.companions
local crossing_guard = policy == "crossing_guard" or haven_defence ~= nil or rider_focus
local mordor_final = policy == "mordor_final" or crossing_guard
local route_guard = policy == "route_guard" or mordor_final
local campaign = policy == "campaign" or horizon or route_guard
local adaptive = policy == "adaptive" or campaign
local cooperative = adaptive or policy == "cooperative" or policy == "planner"
local tactics = (policy == "tactical" or cooperative) and dofile(assert(arg[13])) or nil
local planning = cooperative and dofile(assert(arg[14])) or nil
local general = adaptive and dofile(assert(arg[15]))(planning, tactics, goals, campaign, horizon, route_guard,
  mordor_final, crossing_guard, haven_defence, rider_focus, final_preparation) or nil
local preset, difficulty = arg[16] or "your_first_game", arg[17] or "introductory"
local colours = { "Red", "White", "Blue", "Green", "Yellow" }
while #colours > (tonumber(arg[18]) or 3) do table.remove(colours) end
local experiment = {
  logistics = policy == "planner",
  split_roles = policy == "parallel" or policy == "split_roles",
  early_frodo = policy == "parallel" or policy == "early_frodo",
  eowyn_capture = policy == "eowyn_capture",
}
local guided = policy == "guided" or experiment.split_roles or experiment.early_frodo or experiment.eowyn_capture or defence or tactics
local strategy = guided and dofile(assert(arg[6]))(goals, defence, experiment, tactics, planning) or nil
local skies_counter, shadow_bands

local function known_shadow_orders(count)
  local expected, covered = 0, 0
  for _, band in ipairs(shadow_bands) do
    local taken, eye = math.min(count - covered, #band), 0
    if taken <= 0 then break end
    for _, card in ipairs(band) do
      if Data.card(card).data.order == "eye_to_frodo" then eye = eye + 1 end
    end
    expected, covered = expected + taken * eye / #band, covered + taken
  end
  return { eye_orders = expected, known_cards = covered }
end

-- Build a copy of the active prompt, with no reference to G or to engine callbacks.
-- Private notices and face-down card data are excluded from baseline observations.
local function observe(prompt, who)
  if prompt.private then return { kind = prompt.kind, private = true } end
  local options = {}
  for i, option in ipairs(prompt.options) do
    local card = tactics and option.card and Data.card(option.card)
    options[i] = { id = option.id, label = option.label, value = option.value,
                   max = option.max, detail = option.detail, card = card and option.card or nil,
                   event = card and EventCards.idOf(option.card) or nil,
                   symbol = (card and Data.symbolOfCard(option.card)) or option.id:match("^t([a-z]+)%d+$"),
                   region = (card and card.kind == "region") and card.data.region or nil,
                   skies = campaign and option.card and Data.isSkies(option.card) or nil,
                   cost = campaign and U.copy(option.cost or {}) or nil }
  end
  local exchanges = {}
  if cooperative and prompt.kind == "turn" then
    for _, option in ipairs(options) do
      local character = option.id:match("^fellowship:(.+)$")
      if character then
        exchanges[character] = Actions.fellowshipOptions(G, character)
        for _, exchange in ipairs(exchanges[character]) do
          local cards = {}
          for _, id in ipairs(exchange.cards) do
            cards[#cards + 1] = { id = "c" .. id, symbol = Data.symbolOfCard(id) }
          end
          exchange.cards = cards
        end
      end
    end
  end
  local turn_events = {}
  if campaign and prompt.kind == "turn" then
    for _, player in ipairs(G.players.order) do
      for _, item in ipairs(Steps.playables(player)) do
        if item.kind == "event" then
          turn_events[#turn_events + 1] = { player = player, card = item.card, id = EventCards.idOf(item.card) }
        end
      end
    end
  end
  local items = {}
  for i, item in ipairs((prompt.items or {})[who] or {}) do
    local id = item.card and EventCards.idOf(item.card) or item.label
    if horizon and item.kind == "ability" then id = Data.character(item.char).abilities[item.idx].name end
    items[i] = id
  end
  local search_losses
  if crossing_guard and prompt.ability == "Sam's Aid" and prompt.battle and prompt.battle.results then
    search_losses = 0
    for _, face in ipairs(prompt.battle.results) do
      search_losses = search_losses + Search.effect(G, prompt.battle.loc, face).hope
    end
  end
  return {
    items = items, exchanges = exchanges, ability = prompt.ability, turn_events = turn_events,
    travel_to = U.copy(prompt.travelTo or {}), travel_cost = U.copy(prompt.travelCost or {}),
    id = prompt.id, kind = prompt.kind, title = prompt.title, private = prompt.private == true,
    search = prompt.battle and prompt.battle.search, search_losses = search_losses, max = prompt.max,
    final_search = campaign and prompt.battle and prompt.battle.final or nil,
    options = options, buttons = U.copy(prompt.buttons), min = prompt.min,
    window = prompt.window, defaults = U.copy(prompt.defaults or {}),
    battle_dice = public_forecast and prompt.battle and U.copy(prompt.battle.results or {}) or nil,
  }
end

local function baseline(observation, random)
  if observation.kind == "turn" then
    local options = observation.options
    if policy == "random" then
      local actions = {}
      for _, option in ipairs(options) do
        if option.id:match("^(%w+):") and not option.id:match("^ability:") then
          actions[#actions + 1] = option.id
        end
      end
      if #actions > 0 then return { button = "commit", selected = { actions[random(#actions)] } } end
    end
    return { button = "commit", selected = { "end" } }
  end
  if observation.kind == "vote" then
    if observation.window then return { button = "commit", selected = { "pass" } } end
    return { button = "commit", selected = { observation.options[1].id } }
  end
  return nil -- Engine's own default for secondary dialogs.
end

local function objective_status()
  local status = {}
  for _, id in ipairs(G.objectiveOrder) do status[id] = G.objectives[id].done end
  return status
end

local map_paths, location_ids = {}, {}
for loc in pairs(BOARD.locations) do
  location_ids[#location_ids + 1] = loc
  local paths = {}
  for _, to in ipairs(Graph.neighbours(loc)) do
    local symbols = Graph.edge(loc, to).cost or {}
    paths[#paths + 1] = { to = to, cost = U.costTotal(symbols), symbols = U.copy(symbols) }
  end
  map_paths[loc] = paths
end
table.sort(location_ids)

local march_next, march_from = {}, {}
for _, id in ipairs(BOARD.battleLineOrder) do
  local route = BOARD.battleLines[id].route
  for index = 1, #route - 1 do
    local site = route[index]
    march_next[site] = march_next[site] or {}
    if not U.contains(march_next[site], route[index + 1]) then
      local dest = route[index + 1]
      table.insert(march_next[site], dest)
      march_from[dest] = march_from[dest] or {}
      table.insert(march_from[dest], site)
    end
  end
end

-- Use the engine's turn bookkeeping on a public projection without decks or RNG.
local function projected_turn()
  local colour = G.turn.player
  local projection = { turn = U.copy(G.turn), phase = G.phase, characters = {},
    players = { [colour] = { characters = U.copy(G.players[colour].characters) } },
    solo = G.solo and { order = U.copy(G.solo.order), token = G.solo.token } or nil }
  for _, id in ipairs(Turn.characters(G, colour)) do projection.characters[id] = { active = true } end
  return projection
end

local function after_frodo_travel()
  local projection = projected_turn()
  Turn.spendAction(projection, "frodo_sam")
  local remaining = {}
  for _, id in ipairs(Turn.characters(projection, projection.turn.player)) do remaining[id] = Turn.actionsLeft(projection, id) end
  return remaining
end

local function turn_slots(view)
  local slots = {}
  for _, hero in ipairs(view.active_heroes) do
    if (view.actions_left[hero] or 0) > 0 then
      local ordinary, with_exchange = projected_turn(), projected_turn()
      local bonus = Abilities.bonusTravel(G, hero)
      Turn.enter(ordinary, hero)
      Turn.spendAction(with_exchange, hero)
      local other
      for _, id in ipairs(Turn.characters(ordinary, G.turn.player)) do
        if id ~= hero then other = id end
      end
      slots[hero] = { direct = Turn.actionsLeft(ordinary, hero), after_exchange = Turn.actionsLeft(with_exchange, hero),
        bonus = bonus, other = other, other_actions = other and Turn.actionsLeft(with_exchange, other) or 0 }
    end
  end
  return slots
end

local function hero_orders()
  local order = {}
  for _, hero in ipairs(Turn.characters(G, G.turn.player)) do
    local other = Turn.wouldEnd(G, hero)
    if other and Turn.actionsLeft(G, hero) > 0 then
      local first = projected_turn()
      Turn.enter(first, hero)
      local switched = Turn.actionsLeft(first, hero)
      local before_switch, staying = {}, projected_turn()
      for count = 1, math.min(5, Turn.actionsLeft(staying, other)) do
        Turn.spendAction(staying, other)
        local projection = { turn = U.copy(staying.turn), phase = staying.phase,
          characters = staying.characters, players = staying.players }
        Turn.enter(projection, hero)
        before_switch[count] = Turn.actionsLeft(projection, hero)
      end
      order[hero] = { active = other, switch_now = switched, after = before_switch }
    end
  end
  return order
end

local ignore_troops = { ignoreTroops = true }
local function board_view(include_search)
  local view = { active = G.turn.player, hope = G.hope, eye = G.eye,
    nazgul = U.copy(G.nazgul), done = objective_status(), positions = {}, locations = location_ids, map = {} }
  for _, player in ipairs(G.players.order) do
    for _, id in ipairs(G.players[player].characters) do view.positions[id] = State.charLoc(G, id) end
  end
  for _, loc in ipairs(location_ids) do
    local site = BOARD.locations[loc]
    local place = { region = site.region, muster = site.muster, base_haven = site.type == "haven",
      status = State.status(G, loc), paths = map_paths[loc] }
    for _, army in ipairs(State.ARMIES) do place[army] = State.troops(G, loc, army) end
    place.friendly = place.dwarf + place.elf + place.rohirrim + place.gondor
    if include_search then
      place.search = Search.diceCount(G, loc)
      place.search_without_troops = place.shadow == 0 and place.search or Search.diceCount(G, loc, ignore_troops)
    end
    view.map[loc] = place
  end
  return view
end

local function public_view(who, prompt)
  local view = board_view(horizon or route_guard)
  view.player, view.resources, view.support_cards = who, {}, {}
  view.battle_location = prompt and prompt.battle and prompt.battle.loc
  if eagles_timing then
    local remaining = G.shadowStep and G.shadowStep.n - G.shadowStep.done or State.shadowCardsPerTurn(G)
    if G.phase == "end_turn" or prompt and prompt.window == "end_turn" then remaining = 0 end
    if public_forecast then view.skies = skies_counter.forecast(2) end
    view.eagles_timing = true
    view.shadow_outlook = known_shadow_orders(remaining)
    view.shadow_remaining, view.next_player = remaining, Turn.nextPlayer(G)
    view.gandalf_white = G.gandalfWhite == true
    local actions = G.turn.player == State.ownerOf(G, "frodo_sam") and Turn.actionsLeft(G, "frodo_sam") or 0
    view.can_finish_after_flight = G.phase == "actions" and actions > 0
    view.cards_until_frodo = 0
    if G.turn.player ~= State.ownerOf(G, "frodo_sam") then
      local order = G.players.order
      local current, bearer
      for i, colour in ipairs(order) do
        if colour == G.turn.player then current = i end
        if colour == State.ownerOf(G, "frodo_sam") then bearer = i end
      end
      view.cards_until_frodo = G.phase == "actions" and 2 or 0
      view.cards_until_frodo = view.cards_until_frodo + 2 * ((bearer - current - 1) % #order)
    end
  end
  view.march_next = march_next
  view.march_weights = march_weights
  if profile then view.route_weights, view.action_rules = profile.route, profile.actions end
  view.defence_settings = defence_settings
  for _, card in ipairs(G.players[who].hand) do
    local entry = Data.card(card)
    if entry.kind == "region" then
      view.support_cards[entry.data.region] = true
    end
  end
  if tactics then
    view.march_from, view.symbols = march_from, U.SYMBOLS
    if cooperative then view.troop_supply = U.copy(G.supply) end
    view.frodo_owner = State.ownerOf(G, "frodo_sam")
    view.inventories = {}
    for _, player in ipairs(G.players.order) do
      local hand, tokens = G.players[player].hand, G.players[player].tokens
      local cards, resources = {}, {}
      for _, symbol in ipairs(U.SYMBOLS) do resources[symbol] = tokens[symbol] or 0 end
      for _, id in ipairs(hand) do
        local symbol = Data.symbolOfCard(id)
        if symbol then resources[symbol] = resources[symbol] + 1 end
        cards[#cards + 1] = { id = "c" .. id, card = id, symbol = symbol,
          event = EventCards.idOf(id), region = symbol and Data.card(id).data.region or nil }
      end
      view.inventories[player] = { cards = cards, resources = resources, tokens = U.copy(tokens) }
    end
    view.resources = view.inventories[who].resources
  else
    for _, symbol in ipairs(U.SYMBOLS) do view.resources[symbol] = Pay.count(G, who, symbol) end
  end
  if adaptive then
    view.owners, view.active_heroes, view.missions = {}, {}, {}
    view.all_before_ring, view.solo = Obj.othersDone(G), G.solo ~= nil
    view.turn = G.turn.n
    if campaign then
      view.elronds_support = not Abilities.used(G, "elronds_support") and G.supply.friendship > 0
      view.player_deck_remaining = #G.decks.player
      view.actions_left, view.capture_costs = {}, {}
      if route_guard then view.actions_closed_by = {} end
    end
    view.hope_max = BOARD.setup.hopeMax
    for _, player in ipairs(G.players.order) do
      for _, id in ipairs(G.players[player].characters) do
        if G.characters[id].active then
          view.owners[id] = player
          view.active_heroes[#view.active_heroes + 1] = id
          if campaign and player == G.turn.player then
            view.actions_left[id] = Turn.actionsLeft(G, id)
            if route_guard then
              local ends = Turn.wouldEnd(G, id)
              if ends and (G.solo or G.turn.four == ends) then
                view.actions_closed_by[id] = {
                  hero = ends, count = Turn.actionsLeft(G, ends) - ((G.turn.extra or {})[ends] or 0),
                }
              end
            end
          end
        end
      end
    end
    table.sort(view.active_heroes)
    if turn_plan and not view.solo and prompt and prompt.kind == "turn" then view.turn_slots = turn_slots(view) end
    if hero_order and not view.solo and prompt and prompt.kind == "turn" then view.hero_orders = hero_orders() end
    if compare_preparation and prompt and prompt.kind == "turn" and (view.actions_left.frodo_sam or 0) > 0 then
      view.after_frodo_travel = after_frodo_travel()
    end
    if campaign and view.hope <= 5 then
      for _, site in ipairs(view.locations) do
        if view.map[site].status == "stronghold" and view.map[site].friendly > 0 and view.map[site].shadow == 0 then
          view.capture_costs[site] = {}
          for _, id in ipairs(view.active_heroes) do
            local costs = Abilities.captureCosts(G, id, Obj.captureCosts(G, id, site))
            view.capture_costs[site][id] = U.copy(costs)
          end
        end
      end
    end
    for _, id in ipairs(G.objectiveOrder) do
      if not view.done[id] then
        local def, progress = Obj.DEF[id], G.objectives[id]
        view.missions[#view.missions + 1] = {
          id = id, where = U.copy(Obj.where(id) or {}), who = def.who, cost = U.copy(def.cost or {}),
          kind = def.kind, traveled = progress.traveled, slots = U.copy(progress.slots or {}),
          spots = U.copy(progress.spots or {}), on_card = U.copy(progress.onCard or {}),
          nazgul = progress.nazgul or 0,
        }
      end
    end
  end
  return view
end

local function snapshot(state)
  local view = board_view(false)
  local players, location_status, owners, actions_left = {}, {}, {}, {}
  local by_player, board = {}, {}
  for _, player in ipairs(state.players.order) do
    local source, hand, symbols = state.players[player], {}, {}
    for _, card in ipairs(source.hand) do
      hand[#hand + 1] = { id = card, name = Data.cardLabel(card), symbol = Data.symbolOfCard(card) }
    end
    for _, symbol in ipairs(U.SYMBOLS) do symbols[symbol] = Pay.count(state, player, symbol) end
    for _, character in ipairs(source.characters) do
      owners[character] = player
      if player == state.turn.player then actions_left[character] = Turn.actionsLeft(state, character) end
    end
    players[player] = { hand = hand, symbols = symbols, tokens = U.copy(source.tokens),
                        characters = U.copy(source.characters) }
    by_player[player] = symbols
  end
  for _, loc in ipairs(view.locations) do
    local place, troops = view.map[loc], {}
    for _, army in ipairs(State.ARMIES) do
      if place[army] > 0 then troops[army] = place[army] end
    end
    if next(troops) then board[loc] = troops end
    if place.status then location_status[loc] = place.status end
  end
  view.resources_by_player, view.owners, view.hope_max = by_player, owners, BOARD.setup.hopeMax
  view.all_before_ring = Obj.othersDone(state)
  local goal_rows = goals.report(view)
  for _, id in ipairs(state.objectiveOrder) do
    if not goal_rows[id] then
      local where = Obj.where(id) or {}
      goal_rows[id] = { done = view.done[id], location = where.loc, region = where.region }
    end
  end
  for _, goal in pairs(goal_rows) do goal.offered_now = {} end
  if state.phase == "actions" then
    for _, character in ipairs(state.players[state.turn.player].characters) do
      for _, option in ipairs(Obj.actionOptions(state, character)) do
        if goal_rows[option.id] then
          local offered = goal_rows[option.id].offered_now
          offered[#offered + 1] = character
        end
      end
      if view.positions[character] == "isengard" and actions_left[character] > 0
          and Actions.canCapture(state, character) then
        local offered = goal_rows.saruman_staff_broken.offered_now
        offered[#offered + 1] = character
      end
    end
  end
  local top = state.decks.shadow[#state.decks.shadow]
  return { hope = state.hope, threat_index = state.threat,
    shadow_draw_count = BOARD.setup.threatTrack[state.threat], eye = state.eye,
    positions = view.positions, nazgul = view.nazgul, supply = U.copy(state.supply),
    players = players, troops = board, location_status = location_status,
    goals = goal_rows,
    decks = { player_size = #state.decks.player, shadow_size = #state.decks.shadow,
      player_discard = U.copy(state.decks.playerDiscard), shadow_discard = U.copy(state.decks.shadowDiscard),
      shadow_resolving = U.copy(state.decks.shadowResolve),
      shadow_visible_back = top and Data.card(top).data.back },
    turn_budget = { first = state.turn.first, four = state.turn.four,
      spent = U.copy(state.turn.spent), locked = U.copy(state.turn.locked),
      extra = U.copy(state.turn.extra or {}), remaining = actions_left } }
end

local telemetry = trace and dofile(assert(arg[8])).attach(emit, snapshot) or nil
local budget
if arg[10] == "budget" then
  local isengard = dofile(assert(arg[12])).attach()
  budget = dofile(assert(arg[9])).attach(emit, snapshot, isengard, not trace)
end

if eagles_timing then
  local draw, reveal, return_cards = Draw.cards, Draw.takeTop, Draw.putTop
  local recycle, flip = Skies.dangerIntensifies, Shadow.flip
  function Draw.cards(state, colour, count)
    local cards, skies, missing = draw(state, colour, count)
    if state == G then skies_counter.observe(#cards + #skies, #skies) end
    return cards, skies, missing
  end
  function Draw.takeTop(state, deck, count)
    local shown = reveal(state, deck, count)
    if state == G and deck == "player" then
      for _, card in ipairs(shown) do skies_counter.observe(1, Data.isSkies(card) and 1 or 0) end
    end
    return shown
  end
  function Draw.putTop(state, deck, order)
    return_cards(state, deck, order)
    if state ~= G then return end
    if deck == "player" then
      local shown = {}
      for i, card in ipairs(order) do shown[i] = not not Data.isSkies(card) end
      skies_counter.return_order(shown)
    elseif deck == "shadow" then
      -- A public reorder may straddle a recycled segment and an unknown one.
      -- Drop the segment estimate until the next public reshuffle.
      shadow_bands = {}
    end
  end
  function Skies.dangerIntensifies(state)
    if state == G and #state.decks.shadowDiscard > 0 then
      table.insert(shadow_bands, 1, U.copy(state.decks.shadowDiscard))
    end
    return recycle(state)
  end
  function Shadow.flip(state)
    local card, back, reshuffled = flip(state)
    if state == G and shadow_bands[1] then
      local band = shadow_bands[1]
      if reshuffled or not U.removeValue(band, card) then shadow_bands = {}
      elseif #band == 0 then table.remove(shadow_bands, 1) end
    end
    return card, back, reshuffled
  end
end

local function run(game_seed)
  jobs = {}
  Prompt.nextId = 0
  local rng = { rng = RNG.seed(game_seed + 10007) }
  local function random(n) return RNG.int(rng, n) end
  G = Setup.newGame({
    colours = colours, seed = game_seed,
    difficulty = difficulty, preset = preset ~= "random" and preset or nil,
  })
  G.host, G.hostColour = "Red", "Red"
  if eagles_timing then
    skies_counter = planning.skies_counter(#G.decks.player, SCENARIOS.difficulties[difficulty].skiesDarken)
    shadow_bands = {}
  end
  G.studySeed = game_seed
  if telemetry then telemetry.start(G) end
  if budget then budget.start(G) end
  if trace then
    local hands, characters = {}, {}
    for _, player in ipairs(G.players.order) do
      hands[player] = U.copy(G.players[player].hand)
      characters[player] = U.copy(G.players[player].characters)
    end
    emit("setup", { seed = game_seed, hope = G.hope, threat_index = G.threat,
      shadow_draw_count = BOARD.setup.threatTrack[G.threat], first_player = G.turn.player,
      eye = G.eye, hands = hands, characters = characters, objectives = objective_status(),
      scenario = preset, difficulty = difficulty, player_count = #colours,
      player_deck_size = #G.decks.player, shadow_deck_size = #G.decks.shadow,
      shadow_discard_size = #G.decks.shadowDiscard })
  end
  Director.checkpoint()
  local decisions, ticks, overrides, started = 0, 0, 0, os.clock()
  local travel_search = budget and not trace and (policy == "final_spare" or early_stealth)
    and { free = 0, spent_stealth = 0, rolled = 0, dice_avoided = 0, dice_offered = 0, early_stealth = 0 } or nil
  local validation_fallbacks, final_offered, final_selected = 0, nil, nil
  local intervention_index = 1
  local last_turn, last_prompt, replies = 0, nil, {}
  local context = {}
  local function record_turn()
    if trace and G.turn.n ~= last_turn then
      last_turn = G.turn.n
      telemetry.turn_start()
      emit("turn", { seed = game_seed, turn = last_turn, player = G.turn.player,
                     hope = G.hope, threat = G.threat, eye = G.eye,
                     objectives = objective_status() })
    end
  end
  record_turn()
  Director.start(Game.main)
  while Director.running() do
    ticks = ticks + 1
    assert(ticks < 20000, "Tick limit: possible stalled policy")
    record_turn()
    if budget then budget.observe() end
    local prompt = Prompt.current
    if #jobs > 0 then
      local job = table.remove(jobs, 1)
      job()
    elseif prompt then
      if prompt ~= last_prompt then
        last_prompt, replies = prompt, {}
      end
      local who = assert(Prompt.waitingOn(prompt)[1], "No player waiting on prompt")
      local observation = observe(prompt, who)
      local answer, rationale, evaluation, changed_priority, task
      local change = interventions[intervention_index]
      local applies = change and (change.step == decisions + 1
        or change.step == 0 and change.id == prompt.id)
      local previous_legs = applies and prompt.kind == "turn"
        and U.copy(context.turn == G.turn.n and context.last_leg or {}) or nil
      if strategy and not observation.private then
        local view = public_view(who, prompt)
        if general then
          answer, rationale, evaluation, changed_priority, task = general.answer(view, observation, context, trace)
        end
        if not answer then
          answer, rationale, evaluation, changed_priority, task = strategy.answer(view, observation, context, trace)
        end
      end
      local answer_source = "strategy"
      if not answer then
        answer = baseline(observation, random)
        answer_source = "baseline"
      end
      if not answer then
        answer = Prompt.startAnswer(prompt)
        answer_source = "workshop_default"
      end
      local original
      if applies then
        assert(change.id == prompt.id and (change.player == "" or change.player == who),
          "The question at this step differs from the archived one")
        assert(not observation.private, "Cannot change a private response")
        original = { button = answer.button, selected = answer.selected, counts = answer.counts, destination = answer.dest }
        answer = U.copy(change.answer)
        if prompt.kind == "turn" then
          assert(answer.button == "commit" and #answer.selected == 1 and not answer.counts,
            "Pick one offered action at the turn panel")
          local id = answer.selected[1]
          local hero = id:match("^travel:(.+)$")
          assert(not answer.dest or hero, "A destination requires a Travel action")
          assert(not hero or answer.dest, "A Travel action requires an offered destination")
          local planned = original.selected and original.selected[1]
          if planned ~= id or original.destination ~= answer.dest then
            context.travel = hero and { id = id, dest = answer.dest } or nil
            context.exchange, context.shoot, context.send_aid, context.deferred_travel = nil, nil, nil, nil
            context.preparing_frodo = id == "prepare:frodo_sam"
            if context.last_leg then
              context.last_leg = previous_legs
              if hero then
                local location = G.characters[hero] and State.charLoc(G, hero)
                if location then context.last_leg[hero] = { from = location, to = answer.dest } end
              end
            end
            task, changed_priority = nil, nil
          end
        elseif prompt.kind == "vote" then
          assert(answer.button == "commit" and #answer.selected == 1 and not answer.counts and not answer.dest,
            "Pick one offered option at the vote")
        else
          assert(not answer.dest, "A destination can only be supplied at the turn panel")
          for _, id in ipairs(answer.selected) do
            local listed = false
            for _, option in ipairs(observation.options) do if option.id == id then listed = true; break end end
            assert(listed, "Counterfactual response selected a choice outside the offered list")
          end
        end
        answer_source, rationale = "counterfactual", "Zmieniono jedną decyzję w odtworzeniu"
        intervention_index = intervention_index + 1
      end
      local interrupt = campaign and prompt.kind == "turn" and answer.button == "interrupt"
      if interrupt then
        local offered = false
        for _, event in ipairs(observation.turn_events) do
          if event.player == answer.player and event.card == answer.card then offered = true; break end
        end
        assert(offered, "Policy tried to play a card outside the offered list")
      elseif prompt.kind == "turn" then
        local id = answer.selected and answer.selected[1]
        local offered = false
        for _, option in ipairs(observation.options) do
          if option.id == id then offered = true end
          if option.id == "objective:frodo_sam:destroy_the_one_ring" then
            final_offered = final_offered or G.turn.n
          end
        end
        if id == "objective:frodo_sam:destroy_the_one_ring" then final_selected = G.turn.n end
        assert(offered, "Policy chose an action outside the offered list")
        if budget then budget.decision(id, task, prompt) end
        if answer.dest then
          local character = id:match("^travel:(.+)$")
          assert(U.contains(observation.travel_to[character] or {}, answer.dest),
                 "Policy chose a destination outside the offered list")
        end
      elseif prompt.kind ~= "vote" then
        local valid = Prompt.check(prompt, answer)
        if not valid then
          assert(answer_source ~= "counterfactual", "Counterfactual response failed Workshop validation")
          local buttons = prompt.buttons or {}
          if buttons.pass then answer = { button = "pass" }
          elseif buttons.cancel then answer = { button = "cancel" } end
          if answer_source == "strategy" then validation_fallbacks = validation_fallbacks + 1 end
          answer_source = "validation_fallback"
          rationale = nil
        end
      end
      if travel_search and observation.title == "Frodo is travelling" then
        for _, option in ipairs(observation.options) do
          if option.id == "search" then
            local dice = assert(tonumber(option.detail:match("^%d+")))
            if answer.selected[1] == "stealth" then
              travel_search.spent_stealth = travel_search.spent_stealth + 1
              travel_search.dice_avoided = travel_search.dice_avoided + dice
              if not Obj.othersDone(G) then travel_search.early_stealth = travel_search.early_stealth + 1 end
            elseif dice == 0 then
              travel_search.free = travel_search.free + 1
            else
              travel_search.rolled = travel_search.rolled + 1
              travel_search.dice_offered = travel_search.dice_offered + dice
            end
            break
          end
        end
      end
      local key = who .. ":" .. stringify(answer)
      assert(not replies[key], ("Stalled prompt %s: %s"):format(prompt.kind, prompt.title or ""))
      replies[key] = true
      local before = { turn = G.turn.n, phase = G.phase, hope = G.hope }
      if trace then
        if prompt.kind == "turn" and not interrupt then telemetry.decision(prompt.id, answer.selected[1]) end
        local legal_ids
        if not observation.private then
          legal_ids = {}
          for i, option in ipairs(observation.options) do legal_ids[i] = option.id end
        end
        emit("decision", { seed = game_seed, turn = before.turn, phase = before.phase,
          hope = before.hope, player = who, prompt = observation.kind,
          title = observation.private and "[private]" or observation.title,
          selected = not observation.private and answer.selected or nil,
          counts = not observation.private and answer.counts or nil, button = answer.button,
          destination = answer.dest, rationale = rationale, task = task, decision_id = prompt.id,
          replay_step = decisions + 1,
          offered_details = not observation.private and observation.options or nil,
          offered_buttons = not observation.private and observation.buttons or nil,
          offered_window = not observation.private and observation.items or nil,
          offered_limits = not observation.private and { min = observation.min, max = observation.max } or nil,
          offered_travel_cost = prompt.kind == "turn" and observation.travel_cost or nil,
          played_event = interrupt and EventCards.idOf(answer.card) or nil,
          original_answer = original,
          evaluation = evaluation, offered_options = legal_ids, answer_source = answer_source,
          offered_travel = prompt.kind == "turn" and observation.travel_to or nil })
      end
      local ok, reason
      if interrupt then
        ok = Steps.requestPlay(answer.player, answer.card)
      else
        ok, reason = Prompt.answer(prompt.id, answer, who)
      end
      assert(ok, ("Rejected prompt %s (%s): %s"):format(
        observation.private and "[private]" or tostring(prompt.title), prompt.kind, tostring(reason)))
      decisions = decisions + 1
      if changed_priority then overrides = overrides + 1 end
    else
      error("Game suspended without a prompt or scheduled callback")
    end
  end
  assert(not Director.failed, Director.failed)
  assert(intervention_index == #interventions + 1, "The specified question did not occur")
  assert(G.result == "won" or G.result == "lost", "Game ended without a result")
  if budget then budget.finish() end
  emit("result", { seed = game_seed, policy = policy, outcome = G.result, turns = G.turn.n,
                  hope = G.hope, threat = G.threat, objectives = objective_status(),
                  decisions = decisions, cpu_seconds = os.clock() - started,
                  defence_overrides = defence and overrides or nil,
                  validation_fallbacks = adaptive and validation_fallbacks or nil,
                  preparation_tradeoffs = compare_preparation and (context.tradeoff_counts or {}) or nil,
                  ring_en_route_choices = ring_en_route and (context.ring_en_route_choices or 0) or nil,
                  turn_plan_counts = turn_plan and (context.turn_plan_counts or {}) or nil,
                  hero_order_counts = hero_order and (context.hero_order_counts or {}) or nil,
                  frodo_travel_searches = travel_search,
                  final_offered_turn = final_offered, final_selected_turn = final_selected,
                  isengard = State.status(G, "isengard"),
                  north_ithilien = { elf = State.troops(G, "north_ithilien", "elf"),
                    gondor = State.troops(G, "north_ithilien", "gondor"),
                    rohirrim = State.troops(G, "north_ithilien", "rohirrim") } })
end

for game_seed = seed, seed + count - 1 do run(game_seed) end
