-- Compare complete routes over the public map. The mod supplies the graph,
-- affordable first moves and legal action prompts.
local Planning = {}
local target = "north_ithilien"
local ring = "destroy_the_one_ring"
local challenge = "challenge_sauron"
local frodo = "frodo_sam"

-- A hypothesis describes the remaining sizes and Skies counts of public piles.
-- Unknown cards within each pile are exchangeable. Revealed cards returned in
-- a chosen order become a prefix of one-card piles.
function Planning.skies_counter(total, piles)
  local initial = { weight = 1, piles = {} }
  for i = 1, piles do
    initial.piles[i] = { size = total // piles + (i <= total % piles and 1 or 0), skies = 1 }
  end
  local states = { initial }
  local counter = {}

  local function advance(source, count, filter)
    local next_states = {}
    for _, state in ipairs(source) do
      local function visit(index, left, skies, weight)
        local pile = state.piles[index]
        if left == 0 or not pile then
          if filter == nil or skies == filter then
            local tail = {}
            for i = index, #state.piles do tail[#tail + 1] = state.piles[i] end
            next_states[#next_states + 1] = { weight = weight, piles = tail, drawn = skies }
          end
        elseif left >= pile.size then
          visit(index + 1, left - pile.size, skies + pile.skies, weight)
        else
          -- Initial piles contain one Skies at most. A partial draw can leave
          -- it in the pile or take it, in proportion to the number of slots.
          for hit = 0, pile.skies do
            local probability = pile.skies == 0 and 1 or (hit == 1 and left or pile.size - left) / pile.size
            if filter == nil or skies + hit == filter then
              local tail = { { size = pile.size - left, skies = pile.skies - hit } }
              for i = index + 1, #state.piles do tail[#tail + 1] = state.piles[i] end
              next_states[#next_states + 1] = { weight = weight * probability, piles = tail, drawn = skies + hit }
            end
          end
        end
      end
      visit(1, count, 0, state.weight)
    end
    return next_states
  end

  function counter.observe(count, skies)
    local seen = advance(states, count, skies)
    local total_weight = 0
    for _, state in ipairs(seen) do total_weight = total_weight + state.weight end
    assert(total_weight > 0, "Public Skies observation is inconsistent")
    for _, state in ipairs(seen) do state.weight = state.weight / total_weight end
    states = seen
  end

  function counter.return_order(order)
    for _, state in ipairs(states) do
      for i = #order, 1, -1 do
        table.insert(state.piles, 1, { size = 1, skies = order[i] and 1 or 0 })
      end
    end
  end

  function counter.forecast(count)
    local odds = { any = 0, two = 0, expected = 0 }
    for _, state in ipairs(advance(states, count)) do
      if state.drawn > 0 then odds.any = odds.any + state.weight end
      if state.drawn > 1 then odds.two = odds.two + state.weight end
      odds.expected = odds.expected + state.weight * state.drawn
    end
    return odds
  end
  return counter
end

-- A route starts with the offered movement. Later edges use the same public purse.
function Planning.turn_legs(view, hero, first, goal, limit)
  local start = view.positions[hero]
  local function extend(site, link, purse, legs, visited)
    if visited[link.to] then return end
    local remaining, route, seen = {}, {}, {}
    for symbol, amount in pairs(purse) do
      remaining[symbol] = amount - (link.symbols[symbol] or 0)
      if remaining[symbol] < 0 then return end
    end
    for i, leg in ipairs(legs) do route[i] = leg end
    route[#route + 1] = link.to
    for id in pairs(visited) do seen[id] = true end
    seen[site] = true
    return { site = link.to, purse = remaining, legs = route, visited = seen }
  end
  local queue = {}
  for _, link in ipairs(view.map[start].paths) do
    if link.to == first then
      local entry = extend(start, link, view.resources, {}, {})
      if entry then queue[#queue + 1] = entry end
    end
  end
  local i = 1
  while i <= #queue do
    local entry = queue[i]
    if entry.site == goal then return entry.legs end
    if #entry.legs < limit then
      for _, link in ipairs(view.map[entry.site].paths) do
        local next_step = extend(entry.site, link, entry.purse, entry.legs, entry.visited)
        if next_step then queue[#queue + 1] = next_step end
      end
    end
    i = i + 1
  end
end

local function threat(view, site)
  local place = view.map[site]
  return math.min(7, place.shadow + (view.nazgul[place.region] or 0)) + (view.eye == place.region and 2 or 0)
end

local function edge_weight(view, link, entered, id, resources)
  local weights = view.route_weights
  local weight = 1
  if link.cost ~= 0 then
    for symbol, amount in pairs(link.symbols) do
      local keeps = id == frodo and symbol == "resistance" and 5 or 0
      weight = weight + (weights and weights.payment or .45) * amount
        + (weights and weights.shortage or 2.5) * math.max(0, amount + keeps - resources[symbol])
    end
  end
  if id == frodo then weight = weight + (weights and weights.danger or .35) * threat(view, entered) end
  return weight
end

local function path_costs(view, start, id, resources, reverse)
  local queue, visited, costs = { start }, {}, { [start] = 0 }
  while #queue > 0 do
    local best = 1
    for i = 2, #queue do
      if costs[queue[i]] < costs[queue[best]] then best = i end
    end
    local here = table.remove(queue, best)
    if not visited[here] then
      visited[here] = true
      for _, link in ipairs(view.map[here].paths) do
        local dest = reverse and here or link.to
        local score = costs[here] + edge_weight(view, link, dest, id, resources)
        if score < (costs[link.to] or math.huge) then
          costs[link.to] = score
          queue[#queue + 1] = link.to
        end
      end
    end
  end
  return costs
end

local function spare(view, site, army)
  local place = view.map[site]
  if place.status ~= "haven" or place.friendly > place[army] then return place[army] end
  local incoming = place.shadow
  for _, origin in ipairs(view.march_from[site] or {}) do
    incoming = math.max(incoming, view.map[origin].shadow)
  end
  return math.max(0, place[army] - math.min(2, incoming))
end

local function logistics(view, id, missing, target, allow_reserve, protected)
  local site = view.positions[id]
  local outer = path_costs(view, site, id, view.resources)
  local inner = path_costs(view, target, id, view.resources, true)
  local best
  for _, army in ipairs({ "rohirrim", "elf", "gondor", "dwarf" }) do
    if (missing[army] or 0) > 0 then
      for _, source in ipairs(view.locations) do
        if source ~= target then
          local place = view.map[source]
          local hold = protected and (protected[source] or 0) or 0
          local stocked = math.min(spare(view, source, army), math.max(0, place[army] - hold))
          local available_friendship = math.max(0, view.resources.friendship
            - (allow_reserve and 0 or (view.done.blessing_of_the_elves and 0 or 3)))
          local free = (id == "arwen" and army == "elf") or (id == "eowyn" and army == "rohirrim")
            or (id == "gimli" and army == "dwarf") or (id == "boromir" and army == "gondor")
          local recruits = place.muster == army and math.min(view.troop_supply[army],
            free and missing[army] or available_friendship) or 0
          local count = math.min(missing[army], stocked + recruits)
          if count > 0 then
            local added = math.max(0, count - stocked)
            local length = outer[source] + inner[source] + added
            local cost = (length + .5 * place.shadow + (free and 0 or .8 * added)) / (count ^ .8)
            if source == site and stocked >= count then cost = cost - .45 end
            if not best or cost < best.cost then
              best = { goal = source == site and added == 0 and target or source,
                army = army, count = count, cost = cost, source = source,
                length = length, muster = source == site and added > 0 }
            end
          end
        end
      end
    end
  end
  return best
end

function Planning.plan(view, id, goals, logistics_enabled)
  local site = view.positions[id]
  if id == frodo then
    if not view.done.blessing_of_the_elves then return nil end
    if goals.final_unlocked(view.done) then
      return { goal = "mount_doom", score = 84, task = ring }
    end
    if not logistics_enabled then return nil end
    local missing = goals.missing_troops(view.map[target])
    local left = missing.elf + missing.rohirrim + missing.gondor
    if view.hope >= 4 and view.resources.resistance >= 3 and left <= 4 and view.done.saruman_staff_broken then
      return { goal = "minas_tirith", score = 69, task = ring }
    end
    return nil
  end
  if not logistics_enabled or not view.done.blessing_of_the_elves or view.done[challenge] then return nil end
  if not view.done.saruman_staff_broken and (id == "eowyn" or id == "aragorn") then return nil end
  local shipment = logistics(view, id, goals.missing_troops(view.map[target]), target, false)
  if not shipment then return nil end
  shipment.task = challenge
  shipment.score = math.max(57, 72 - shipment.cost)
  return shipment
end

local function after_payment(resources, payment)
  local remaining = {}
  for symbol, count in pairs(resources) do
    remaining[symbol] = count - (payment[symbol] or 0)
    if remaining[symbol] < 0 then return nil end
  end
  return remaining
end

local function onward_cost(view, site, goal, id, resources, costs, steps)
  if steps <= 0 or site == goal then return costs[site] end
  local best = math.huge
  for _, link in ipairs(view.map[site].paths) do
    local dest = link.to
    if costs[dest] < costs[site] and (id ~= frodo or view.all_before_ring or view.map[dest].region ~= "mordor") then
      local after = after_payment(resources, link.symbols)
      if after and (id ~= frodo or after.resistance >= math.min(5, resources.resistance)) then
        local score = edge_weight(view, link, dest, id, resources) + onward_cost(view, dest, goal, id, after, costs, steps - 1)
        best = math.min(best, score)
      end
    end
  end
  return best < math.huge and best or costs[site] + steps
end

function Planning.travel(view, id, goal, destinations, travel_costs, allowed, costs)
  costs = costs or path_costs(view, goal, id, view.resources, true)
  local here = view.positions[id]
  local lookahead = view.route_weights and view.route_weights.lookahead or 1
  local remaining = lookahead > 1 and math.min(lookahead, (view.actions_left or {})[id] or 1) - 1 or 0
  local best, score
  for _, dest in ipairs(destinations) do
    if costs[dest] < costs[here] and (not allowed or allowed(dest)) then
      local option = travel_costs[dest] or {}
      local link = { to = dest, symbols = option }
      local reserved = id == frodo and (option.resistance or 0) > math.max(0, view.resources.resistance - 5)
      local onward = costs[dest]
      if remaining > 0 then
        local after = after_payment(view.resources, option)
        if after then
          local revised = next(option) and path_costs(view, goal, id, after, true) or costs
          onward = onward_cost(view, dest, goal, id, after, revised, remaining)
        end
      end
      local value = onward + edge_weight(view, link, dest, id, view.resources)
        + (reserved and 5 or 0)
      if not best or value < score then best, score = dest, value end
    end
  end
  return best
end

-- Find a route whose total payments fit the current hand and tokens, keeping
-- five Resistance for the objective. Pareto dominance discards costlier
-- states with fewer remaining symbols at the same location.
function Planning.affordable_final_route(view, destinations, travel_costs)
  local symbols = { "stealth", "friendship", "resistance", "valor" }
  local site = view.positions[frodo]
  local budget = {}
  for _, symbol in ipairs(symbols) do budget[symbol] = view.resources[symbol] end
  budget.resistance = math.max(0, budget.resistance - 5)
  local queue, by_site = {}, {}
  local function dominates(left, right)
    if left.score > right.score then return false end
    for _, symbol in ipairs(symbols) do
      if left.budget[symbol] < right.budget[symbol] then return false end
    end
    return true
  end
  local function extend(previous, dest, cost)
    local remaining, score = {}, previous.score + 1 + .3 * threat(view, dest)
    for _, symbol in ipairs(symbols) do
      local paid = cost[symbol] or 0
      remaining[symbol] = previous.budget[symbol] - paid
      if remaining[symbol] < 0 then return end
      score = score + .35 * paid
    end
    local entry = { site = dest, first = previous.first or dest, budget = remaining, score = score }
    local known = by_site[dest] or {}
    for _, option in ipairs(known) do
      if not option.dominated and dominates(option, entry) then return end
    end
    for _, option in ipairs(known) do
      if dominates(entry, option) then option.dominated = true end
    end
    known[#known + 1], queue[#queue + 1] = entry, entry
    by_site[dest] = known
  end

  local initial = { site = site, score = 0, budget = budget }
  by_site[site] = { initial }
  for _, dest in ipairs(destinations) do extend(initial, dest, travel_costs[dest] or {}) end
  while #queue > 0 do
    local pick = 1
    for i = 2, #queue do
      if queue[i].score < queue[pick].score then pick = i end
    end
    local step = table.remove(queue, pick)
    if not step.dominated then
      if step.site == "mount_doom" then return step.first end
      for _, link in ipairs(view.map[step.site].paths) do extend(step, link.to, link.symbols) end
    end
  end
end

local loss_patterns = {}
local function loss_patterns_for(dice, shield)
  local key = dice .. ":" .. tostring(shield)
  if not loss_patterns[key] then
    local outcome = { [0] = 1 }
    local p = shield and 1 / 3 or 1 / 2
    for n = 1, dice do
      for i = n, 0, -1 do
        outcome[i] = (outcome[i] or 0) * (1 - p) + (outcome[i - 1] or 0) * p
      end
    end
    loss_patterns[key] = outcome
  end
  return loss_patterns[key]
end

local final_hops
function Planning.final_hops(view)
  if not final_hops then
    final_hops = { mount_doom = 0 }
    local queue = { "mount_doom" }
    local cursor = 1
    while cursor <= #queue do
      local from = queue[cursor]
      for _, path in ipairs(view.map[from].paths) do
        if final_hops[path.to] == nil then
          final_hops[path.to] = final_hops[from] + 1
          queue[#queue + 1] = path.to
        end
      end
      cursor = cursor + 1
    end
  end
  return final_hops
end

function Planning.forward_haven_crossing(view, site)
  local here = view.map[site]
  if here.status ~= "haven" then return nil end
  local hops = Planning.final_hops(view)
  for _, path in ipairs(here.paths) do
    local landing = view.map[path.to]
    local toll = path.symbols.friendship or 0
    if toll > 0 and landing.status == "haven" and landing.region ~= here.region
        and hops[path.to] < hops[site] then
      return { dest = path.to, toll = toll, min_hope = math.max(3, 1 + math.ceil(landing.search / 2)) }
    end
  end
end

-- Pay for entry first, then keep the onward toll separate from Sam's Aid.
function Planning.crossing_entry(view, site, crossing, payment)
  local purse = view.inventories[view.frodo_owner].resources
  local spare = purse.friendship - (payment.friendship or 0) - crossing.toll
  local hope = view.hope
  if spare < 0 or hope < crossing.min_hope then return { odds = 0 } end
  local dice = view.map[site].search
  if dice == 0 then return { odds = 1 } end
  local outcome = loss_patterns_for(dice, true)
  local odds = 0
  for losses = 0, math.min(dice, hope - crossing.min_hope + spare) do
    odds = odds + outcome[losses]
  end
  if purse.stealth > (payment.stealth or 0) and odds < 1 - 1e-10 then
    return { odds = 1, use_stealth = true }
  end
  return { odds = odds }
end

-- Estimate what the next search costs using only the currently visible board.
-- Staying on a site is compared separately by the caller.
function Planning.travel_risk(view, dest, payment, search_dice)
  local place = view.map[dest]
  local friendship = view.inventories[view.frodo_owner].resources.friendship
  if view.player == view.frodo_owner then friendship = friendship - (payment.friendship or 0) end
  local shield = place.status == "haven"
  local function loss(dice, hope, up_front)
    local death, expected = 0, up_front
    local outcomes = loss_patterns_for(dice, shield)
    for count = 0, dice do
      local losses = math.max(0, count - friendship)
      if losses >= hope then death = death + outcomes[count] end
      expected = expected + losses * outcomes[count]
    end
    return { dice = dice, loss = expected, death = death, search = up_front > 0 and "ring" or "search" }
  end

  local dice = search_dice or place.search
  local best = loss(dice, view.hope, 0)
  if view.hope > 1 and dice == place.search and place.search_without_troops < dice then
    local with_ring = loss(place.search_without_troops, view.hope - 1, 1)
    if with_ring.death < best.death or with_ring.death == best.death and with_ring.loss < best.loss then
      best = with_ring
    end
  end
  best.can_avoid = (view.resources.stealth - (payment.stealth or 0)) > 0
  return best
end

-- A turn staging outside Mordor should leave the party a viable onward
-- route without spending the Resistance set aside for the objective.
function Planning.stage_frodo(view, destinations, travel_costs, allowed)
  local hops = Planning.final_hops(view)
  local origin = view.positions[frodo]
  local from = view.map[origin]
  if from.region == "mordor" or (hops[origin] <= 3 and from.search <= 1) then return nil end
  local best, value
  for _, dest in ipairs(destinations) do
    local site = view.map[dest]
    local toll = travel_costs[dest] or {}
    if site.region ~= "mordor" and hops[dest] < hops[origin]
        and (toll.resistance or 0) <= math.max(0, view.resources.resistance - 5)
        and allowed(dest) then
      local risk = Planning.travel_risk(view, dest, toll)
      local rescue = site.search >= 3 and risk.can_avoid and view.resources.stealth - (toll.stealth or 0) >= 2
      if site.search <= 2 or rescue then
        local score = 4 * (hops[origin] - hops[dest]) - 2 * site.search - 2 * risk.loss
          + (site.status == "haven" and 2 or 0) - (view.eye == site.region and 1 or 0)
          - (toll.friendship or 0) - (toll.stealth or 0)
        if not best or score > value then
          best, value = { dest = dest, search = rescue and "stealth" or nil, from_hops = hops[origin],
            to_hops = hops[dest], dice = site.search }, score
        end
      end
    end
  end
  return best
end

function Planning.final_search_odds(view, site, hope, friendship)
  local place = view.map[site]
  local extra = view.hope_max - hope
  local shield = place.status == "haven"
  local function survival(dice, health)
    local odds = 0
    local outcomes = loss_patterns_for(dice, shield)
    for losses = 0, math.min(dice, health + friendship - 1) do odds = odds + outcomes[losses] end
    return odds
  end
  local dice = math.min(7, place.search + extra)
  local plain = survival(dice, hope)
  local without = math.min(7, place.search_without_troops + extra + 1)
  if hope > 1 and without < dice then return math.max(plain, survival(without, hope - 1)) end
  return plain
end

function Planning.eagles_odds(dice, hope, friendship, final_dice, missing)
  local chances = loss_patterns_for(dice, false)
  local survival = 0
  for losses = 0, dice do
    local help = math.min(friendship, losses)
    local paid = losses - help
    if paid < hope then
      local final = math.min(7, final_dice + missing + paid)
      local finish = loss_patterns_for(final, false)
      local alive = 0
      for k = 0, math.min(final, hope - paid + friendship - help - 1) do alive = alive + finish[k] end
      survival = survival + chances[losses] * alive
    end
  end
  return survival
end

-- Compare actions by the probability of surviving the remaining searches and
-- finishing the objective in this activation. The board in this short horizon
-- is held fixed and future dice are integrated out rather than inspected.
local function better_final(odds, hope, best_odds, best_hope)
  return odds > best_odds + 1e-10 or math.abs(odds - best_odds) <= 1e-10 and hope > best_hope + 1e-10
end

local function final_roll(place, dice, hope, friendship)
  local odds, remaining = 0, 0
  local outcomes = loss_patterns_for(dice, place.status == "haven")
  for losses = 0, dice do
    local after = hope - math.max(0, losses - friendship)
    if after > 0 then
      local probability = outcomes[losses]
      odds, remaining = odds + probability, remaining + probability * after
    end
  end
  return odds, remaining
end

function Planning.prefer_final_ring(place, plain_dice, ring_dice, hope, friendship)
  if hope <= 1 or ring_dice >= plain_dice then return false end
  local plain_odds, plain_hope = final_roll(place, plain_dice, hope, friendship)
  local ring_odds, ring_hope = final_roll(place, ring_dice, hope - 1, friendship)
  return better_final(ring_odds, ring_hope, plain_odds, plain_hope)
end

function Planning.same_turn_final(view, destinations, travel_costs, mordor_only)
  local frodo_site = view.positions[frodo]
  local available = view.actions_left[frodo] or 0
  if available < 2 or view.resources.resistance < 5 then return nil end
  if mordor_only and (not view.all_before_ring or view.map[frodo_site].region ~= "mordor") then return nil end
  local resources = view.resources
  local memo = {}
  local function better(odds, hope, best_odds, best_hope)
    if not mordor_only then return odds > best_odds end
    return better_final(odds, hope, best_odds, best_hope)
  end
  local function finish(site, hope, friendship)
    if not mordor_only then return Planning.final_search_odds(view, site, hope, friendship), 0 end
    local place = view.map[site]
    local nazgul = view.nazgul[place.region] or 0
    local guide = view.positions.gollum == site and 3 or 0
    local missing = view.hope_max - hope
    local plain = math.min(7, math.max(0, nazgul + place.shadow + missing - guide))
    local ring_dice = math.min(7, math.max(0, nazgul + missing + 1 - guide))
    if Planning.prefer_final_ring(place, plain, ring_dice, hope, friendship) then
      return final_roll(place, ring_dice, hope - 1, friendship)
    end
    return final_roll(place, plain, hope, friendship)
  end
  local function arrivals(site, hope, friendship, dice, advance)
    local odds, remaining = 0, 0
    local outcomes = loss_patterns_for(dice, view.map[site].status == "haven")
    for losses = 0, dice do
      local paid = math.min(friendship, losses)
      if hope > losses - paid then
        local sub_odds, sub_hope = advance(hope - losses + paid, friendship - paid)
        odds = odds + outcomes[losses] * sub_odds
        remaining = remaining + outcomes[losses] * sub_hope
      end
    end
    return odds, remaining
  end
  local search
  local function step(site, hope, friendship, stealth, resistance, valor, left, cost)
    if mordor_only and view.map[site].region ~= "mordor" then return 0, 0 end
    friendship, stealth = friendship - (cost.friendship or 0), stealth - (cost.stealth or 0)
    resistance, valor = resistance - (cost.resistance or 0), valor - (cost.valor or 0)
    if math.min(friendship, stealth, resistance, valor) < 0 then return 0, 0 end
    local function advance(h, f) return search(site, h, f, stealth, resistance, valor, left - 1) end
    local place = view.map[site]
    local best, remaining = arrivals(site, hope, friendship, place.search, advance)
    local mode = "search"
    if hope > 1 and place.search_without_troops < place.search then
      local odds, after = arrivals(site, hope - 1, friendship, place.search_without_troops, advance)
      if better(odds, after, best, remaining) then best, remaining, mode = odds, after, "ring" end
    end
    if stealth > 0 and place.search > 0 then
      local odds, after = search(site, hope, friendship, stealth - 1, resistance, valor, left - 1)
      if better(odds, after, best, remaining) then best, remaining, mode = odds, after, "stealth" end
    end
    return best, remaining, mode
  end
  function search(site, hope, friendship, stealth, resistance, valor, left)
    if left < 1 then return 0, 0 end
    if site == "mount_doom" then return finish(site, hope, friendship) end
    if left == 1 then return 0, 0 end
    local key = table.concat({ site, hope, friendship, stealth, resistance, valor, left }, ":")
    local known = memo[key]
    if known then return known.odds, known.hope end
    local best, remaining = 0, 0
    for _, link in ipairs(view.map[site].paths) do
      local odds, after = step(link.to, hope, friendship, stealth, resistance, valor, left, link.symbols)
      if better(odds, after, best, remaining) then best, remaining = odds, after end
    end
    memo[key] = { odds = best, hope = remaining }
    return best, remaining
  end

  local best, ranked = nil, {}
  for _, dest in ipairs(destinations) do
    if not mordor_only or view.map[dest].region == "mordor" then
      local odds, remaining, mode = step(dest, view.hope, resources.friendship, resources.stealth,
        resources.resistance - 5, resources.valor, mordor_only and available or math.min(available, 5), travel_costs[dest] or {})
      local option = { dest = dest, odds = odds, search = mode, weighted_hope = remaining,
        hope_on_win = odds > 0 and remaining / odds or nil }
      ranked[#ranked + 1] = option
      if odds > 0 and (not best or better(odds, remaining, best.odds, best.weighted_hope)) then best = option end
    end
  end
  return best, ranked
end

local final_stealth
function Planning.stealth_to_mordor(view, site)
  if not final_stealth then
    local remaining = {}
    local costs = { mount_doom = 0 }
    for _, loc in ipairs(view.locations) do remaining[loc] = true end
    while next(remaining) do
      local nearest
      for loc in pairs(remaining) do
        if costs[loc] and (not nearest or costs[loc] < costs[nearest]) then nearest = loc end
      end
      if not nearest then break end
      remaining[nearest] = nil
      for _, link in ipairs(view.map[nearest].paths) do
        local score = costs[nearest] + (link.symbols.stealth or 0)
        if score < (costs[link.to] or math.huge) then costs[link.to] = score end
      end
    end
    final_stealth = costs
  end
  return final_stealth[site]
end

Planning.shipment = logistics
Planning.costs = path_costs

return Planning
