-- Strategy for the objective cards actually in play. These targets rank actions;
-- Workshop remains responsible for all tests, payments and effects.
return function(planning, tactics, goals, campaign, horizon, route_guard, mordor_final, crossing_guard, haven_defence, rider_focus, final_preparation)
local Adaptive = {}
local prepare_meetings, prepare_staging = final_preparation.meetings, final_preparation.staging
local frodo, merry = "frodo_sam", "merry_pippin"
local ring = "destroy_the_one_ring"
local blessing, challenge = "blessing_of_the_elves", "challenge_sauron"
local captures = {
  saruman_staff_broken = "isengard", lay_bare_the_pits = "dol_guldur",
  avenge_balin = "moria", freca_heirs = "dunland", subdue_umbar = "umbar",
  infiltrate_minas_morgul = "minas_morgul", crossing_of_the_anduin = "osgiliath",
}
local deliveries = {
  lay_bare_the_pits = { elf = 3 }, avenge_balin = { dwarf = 2 },
  freca_heirs = { rohirrim = 2 }, dwarven_lands = { dwarf = 4 },
  arwen_unfurls_banner = { elf = 1, dwarf = 1, gondor = 1, rohirrim = 1 },
  challenge_sauron = { elf = 2, gondor = 3, rohirrim = 2 },
}
local clearance = {
  saruman_staff_broken = "rohan", shieldmaiden_no_longer = "rohan",
  oathbreakers = "gondor", dwarven_lands = "dale", rangers_secure_eriador = "eriador",
  light_to_mirkwood = "mirkwood",
}
local pair = { [blessing] = true, free_theodens_mind = true, unseat_denethor = true }
local eored = { rohan = true, misty_mountains = true, mirkwood = true,
  rhovanion = true, enedwaith = true, gondor = true, ithilien = true }
local pledge = { grey_havens = "elf", rivendell = "elf", lorien = "elf", woodland_realm = "elf",
  erebor = "dwarf", helms_deep = "rohirrim", minas_tirith = "gondor", dol_amroth = "gondor" }
local ordered_armies = { "elf", "dwarf", "gondor", "rohirrim" }

local function choose(id)
  return { button = "commit", selected = { id } }
end

local function paid(resources, cost)
  for symbol, amount in pairs(cost) do
    if resources[symbol] < amount then return false end
  end
  return true
end

local function matching_card(view, hero, donor, site, symbol)
  if symbol == "resistance" and view.owners.boromir == donor then return 0 end
  local haven_counsel = hero == "arwen" and view.map[site].status == "haven"
  local matches = 0
  for _, card in ipairs(view.inventories[donor].cards) do
    if card.symbol == symbol and (haven_counsel or card.region == view.map[site].region) then
      matches = matches + 1
    end
  end
  return matches
end

local function approach(view, hero, by_site, goals_by_site)
  local source = view.positions[hero]
  local distance = planning.costs(view, source, hero, view.resources)
  local friends_here = {}
  for _, other in ipairs(view.active_heroes) do
    local site = view.positions[other]
    friends_here[site] = (friends_here[site] or 0) + 1
  end
  local aims = {}
  local function aim(site, score, verb, task, extra)
    local entry = extra or {}
    local ring_bearer = hero == frodo and task ~= ring and task ~= blessing and task ~= "shelobs_lair"
    entry.site, entry.score, entry.verb, entry.task = site, score - (ring_bearer and 14 or 0), verb, task
    aims[#aims + 1] = entry
  end
  local function mobilize(site, score, task, capture)
    local place = view.map[site]
    if place.shadow == 0 and not capture then return end
    if place.friendly > 0 then
      local verb = place.shadow > 0 and "attack" or "capture"
      aim(site, score, verb, task, { escort = source ~= site and place.friendly < 2 })
    else
      if place.muster then aim(site, score - 5, "muster", task) end
      for _, origin in ipairs(view.locations) do
        if origin ~= site and view.map[origin].friendly > 0 then
          local garrison = view.map[origin]
          local reserve = math.max(goals_by_site[origin] or 0, garrison.status == "haven" and 1 or 0)
          local available = garrison.friendly - reserve
          if available > 0 then
            local to_site = by_site(site)
            local at_source = origin == source
            local final_score = score + (at_source and 4 or -2.5 * to_site[origin])
              - math.max(0, 3 - available)
            aim(at_source and site or origin, final_score, at_source and "attack" or "collect", task,
              { escort = at_source, troop_limit = available })
          end
        end
      end
    end
  end
  local function cover(site, army, quantity, score, task)
    local place = view.map[site]
    local free_muster = ({ arwen = "elf", gimli = "dwarf", boromir = "gondor", eowyn = "rohirrim" })[hero]
    local can_muster = place.muster and view.troop_supply[place.muster] > 0
      and (view.resources.friendship > 0 or free_muster == place.muster)
    if army == "any" then
      if place.friendly > 0 then return end
      if can_muster then aim(site, score, "muster", task) end
      local to_site = by_site(site)
      for _, origin in ipairs(view.locations) do
        if origin ~= site and view.map[origin].friendly > 0 then
          local garrison = view.map[origin]
          local reserve = math.max(goals_by_site[origin] or 0, garrison.status == "haven" and 1 or 0)
          if garrison.friendly > reserve then
            local at_source = origin == source
            aim(at_source and site or origin, score + (at_source and 4 or -2.5 * to_site[origin]), "collect", task,
              { escort = at_source, troop_limit = 1 })
          end
        end
      end
      return
    end
    local missing = {}
    for _, kind in ipairs(ordered_armies) do
      missing[kind] = kind == army and math.max(0, quantity - place[kind]) or 0
    end
    if missing[army] == 0 then return end
    if can_muster and place.muster == army then aim(site, score + 2, "muster", task) end
    local shipment = planning.shipment(view, hero, missing, site, true, goals_by_site)
    if shipment then
      aim(shipment.goal, score + 3 - 1.8 * shipment.cost, shipment.muster and "muster" or "collect",
        task, { army = shipment.army, need = shipment.count })
    end
  end

  local threat = view.haven_forecast and view.haven_forecast[1]
  if threat and not view.defence_settings.convoy_only and hero ~= frodo and hero ~= "gollum" then
    local site = threat.haven
    local muster = view.map[site].muster
    local urgency = 82 + 38 * (view.march_weights and math.sqrt(threat.severity) or threat.severity)
    local spare_friendship = view.resources.friendship - (view.done[blessing] == false and 3 or 0)
    local free_muster = ({ arwen = "elf", gimli = "dwarf", boromir = "gondor", eowyn = "rohirrim" })[hero]
    if muster and view.troop_supply[muster] > 0 and (muster == free_muster or spare_friendship > 0) then
      aim(site, urgency, "muster", nil, { haven = site })
    end

    local needed = {}
    for _, army in ipairs(ordered_armies) do needed[army] = threat.needed end
    local shipment = planning.shipment(view, hero, needed, site, false, view.haven_garrisons)
    if shipment then
      local deploy = shipment.goal == site
      aim(shipment.goal, urgency + 4 - 3 * shipment.cost, shipment.muster and "muster" or "collect", nil,
        { haven = site, army = deploy and shipment.army or nil, need = deploy and shipment.count or nil })
    end
  end

  local ring_resources = view.inventories[view.frodo_owner].resources
  local stealth_gap = (planning.stealth_to_mordor(view, view.positions[frodo]) or 3) - ring_resources.stealth
  local missing_resource = ring_resources.resistance < 5 and "resistance" or (stealth_gap > 0 and "stealth" or nil)
  if not view.solo and missing_resource and (view.all_before_ring or #view.missions <= 3 and ring_resources.resistance >= 2) then
    for _, other in ipairs(view.active_heroes) do
      local owner, other_owner = view.owners[hero], view.owners[other]
      if owner ~= other_owner and (owner == view.frodo_owner or other_owner == view.frodo_owner) then
        local listener = view.positions[other]
        local donor = owner == view.frodo_owner and other_owner or owner
        local matches = matching_card(view, hero, donor, listener, missing_resource)
        local range = view.all_before_ring and 3.5 or 2.5
        if matches > 0 and source ~= listener and distance[listener] <= range then
          local priority = view.all_before_ring and 108 or 84
          local missing = missing_resource == "resistance" and 5 - ring_resources.resistance or stealth_gap
          aim(listener, priority + 3 * math.min(matches, missing), "fellowship", ring)
        end
      end
    end
  end

  if campaign then
    local bearer_site = view.positions[frodo]
    if hero == merry and source ~= bearer_site and distance[bearer_site] <= 4.5
        and view.resources.friendship >= 2 and view.hope <= 6 then
      aim(bearer_site, view.hope <= 3 and 112 or 95, "heal", nil)
    end
    if hero ~= frodo and hero ~= "gollum" and view.hope <= 5 then
      for _, loc in ipairs(view.locations) do
        local costs = view.capture_costs[loc]
        if costs and loc ~= source and distance[loc] <= (view.hope <= 3 and 3.5 or 2.5) then
          for _, option in ipairs(costs[hero] or {}) do
            if paid(view.resources, option.cost) then
              aim(loc, view.hope <= 3 and 108 or 93, "capture", nil)
              break
            end
          end
        end
      end
    end
  end

  for _, mission in ipairs(view.missions) do
    local task, site = mission.id, mission.where.loc
    local exclusive = not mission.who or hero == mission.who
    local capture = captures[task]
    if capture and view.map[capture].status ~= "haven" and (capture ~= "osgiliath" or hero == "faramir") then
      local worth = 84 + (view.resources.valor >= 3 and 6 or 0)
      mobilize(capture, worth, task, true)
    end
    local region = clearance[task]
    if region and (task ~= "saruman_staff_broken" or view.map.isengard.status == "haven") then
      for _, loc in ipairs(view.locations) do
        local place = view.map[loc]
        if place.region == region and (place.shadow > 0 or place.status == "stronghold") then
          mobilize(loc, 81, task, place.status == "stronghold")
        end
      end
    end
    if deliveries[task] then
      local destination = task == "dwarven_lands" and "ered_luin" or site
      for _, army in ipairs(ordered_armies) do
        local quantity = deliveries[task][army]
        if quantity then cover(destination, army, quantity, 79, task) end
      end
    end

    if pair[task] then
      local enough = paid(view.resources, mission.cost)
      local needed = mission.cost.friendship
      if source ~= site and (enough or not friends_here[site] or friends_here[site] < 2) then
        local worth = task == blessing and 91 or 81
        if needed and view.resources.friendship + 1 == needed and hero == merry then worth = worth + 4 end
        aim(site, worth + (enough and 5 or 0), "objective", task)
      end
    elseif task == ring then
      if hero == frodo then
        if view.all_before_ring then
          aim(site, 121, "objective", task)
        elseif campaign and #view.missions <= 4 and view.hope >= 4
            and (view.resources.resistance >= 2 or view.resources.stealth >= 3) then
          aim("minas_tirith", #view.missions <= 2 and 91 or 81, "objective", task)
        elseif #view.missions <= 3 and view.hope >= 4 and view.resources.resistance >= 2 then
          aim("minas_tirith", #view.missions <= 2 and 89 or 79, "objective", task)
        end
      elseif horizon and hero == "gollum" and view.all_before_ring and distance[site] <= 4
          and view.positions[frodo] ~= source and ring_resources.resistance >= 5 then
        aim(site, 94, "guide", task)
      end
    elseif task == "shelobs_lair" then
      if hero == frodo or hero == "gollum" then
        local owner = view.owners.gollum
        local cost = owner and view.inventories[owner].resources.resistance or 0
        if view.solo and owner then
          cost = 0
          for _, card in ipairs(view.inventories[owner].cards) do
            if card.symbol == "resistance" then cost = cost + 1 end
          end
        end
        local frodo_pay = view.inventories[view.frodo_owner].resources
        if view.hope + frodo_pay.friendship > cost + 1 then
          local other = hero == frodo and "gollum" or frodo
          local together = view.positions[other] == source and other ~= frodo
          aim(site, 98, "objective", task, { companion = together and other or nil })
        end
      end
    elseif task == "confront_the_balrog" and exclusive then
      aim(site, 95, "objective", task)
    elseif task == "challenge_sauron" then
      local missing = goals.missing_troops(view.map[site])
      if missing.elf + missing.rohirrim + missing.gondor == 0 then aim(site, 95, "objective", task) end
    elseif task == "arwen_unfurls_banner" and exclusive then
      local ready = true
      for army in pairs(deliveries[task]) do ready = ready and view.map[site][army] > 0 end
      if ready then aim(site, 94, "objective", task) end
    elseif task == "oathbreakers" and not mission.traveled and hero == "aragorn" then
      local at_edoras = source == "edoras"
      aim(at_edoras and "erech" or "edoras", 105, "objective", task)
    elseif task == "rangers_secure_eriador" or task == "light_to_mirkwood" then
      local army = task == "rangers_secure_eriador" and "any" or "elf"
      for _, loc in ipairs(view.locations) do
        if view.map[loc].region == region then cover(loc, army, 1, 76, task) end
      end
    elseif task == "dwarven_lands" then
      mobilize("ered_luin", 87, task)
    elseif task == "ride_with_the_eored" and hero == "eomer" then
      for _, loc in ipairs(view.locations) do
        local place = view.map[loc]
        if place.shadow > 0 and eored[place.region] and not mission.spots[place.region] then
          if place.rohirrim > 0 then aim(loc, 92, "attack", task)
          else cover(loc, "rohirrim", 1, 90, task) end
        end
      end
    elseif task == "shieldmaiden_no_longer" and hero == "eowyn" and mission.nazgul < 2 then
      for _, loc in ipairs(view.locations) do
        local place = view.map[loc]
        if (view.nazgul[place.region] or 0) > 0 and place.shadow > 0 then mobilize(loc, 94, task) end
      end
    elseif task == "that_makes_six" and hero == "legolas" then
      for _, loc in ipairs(view.locations) do
        local place = view.map[loc]
        for _, link in ipairs(place.paths) do
          if view.map[link.to].shadow > 0 and view.resources.stealth >= 1 then
            aim(loc, 83, "shoot", task, { shoot = link.to })
            break
          end
        end
      end
    elseif task == "hobbits_pledge_loyalty" and hero == merry then
      for _, card in ipairs(view.inventories[view.player].cards) do
        if card.symbol == "friendship" then
          for _, loc in ipairs(view.locations) do
            local place, army = view.map[loc], pledge[loc]
            if army and not mission.slots[army] and place.status == "haven" and place.region == card.region then
              aim(loc, 95, "objective", task)
            end
          end
        end
      end
    elseif task == "boromir_reclaims_honor" and hero == "boromir" then
      for _, loc in ipairs(view.locations) do
        local place = view.map[loc]
        if place.friendly == 1 and place.shadow > 0 and place.status ~= "haven" then
          if loc == source and friends_here[loc] >= 2 then aim(loc, 104, "attack", task)
          elseif friends_here[loc] and loc ~= source then aim(loc, 93, "attack", task)
          else
            for _, other in ipairs(view.active_heroes) do
              if other ~= hero and other ~= frodo and view.positions[other] == source then
                aim(loc, 89, "attack", task, { companion = other })
                break
              end
            end
          end
        end
      end
    end
  end
  return aims, distance
end

local function send_aid(view)
  local source = view.positions.arwen
  if not source or view.map[source].elf < 1 then return nil end
  local place = view.map[source]
  if place.status == "haven" and place.friendly <= math.max(1, tactics.haven_pressure(view, source)) then
    return nil
  end
  for _, mission in ipairs(view.missions) do
    for _, hero in ipairs(view.active_heroes) do
      local dest = view.positions[hero]
      local requirements = deliveries[mission.id]
      local destination = mission.where.loc
      local elves = requirements and destination == dest and requirements.elf or 0
      if mission.id == "light_to_mirkwood" and view.map[dest].region == "mirkwood" then elves = 1 end
      if source ~= dest and view.map[dest].elf < elves then
        for _, card in ipairs(view.inventories[view.player].cards) do
          if card.region == view.map[dest].region and view.troop_supply[card.symbol] > 0 then
            return { card = card.id, hero = hero, task = mission.id }
          end
        end
      end
    end
  end
end

local function resistance_meeting(view, early, coordinate)
  if view.solo or not (view.all_before_ring or early) then return nil end
  local missing = 5 - view.inventories[view.frodo_owner].resources.resistance
  if missing <= 0 then return nil end
  local paths, best, hops = {}, nil, coordinate and planning.final_hops(view)
  for _, hero in ipairs(view.active_heroes) do
    local owner = view.owners[hero]
    paths[hero] = planning.costs(view, view.positions[hero], hero, view.inventories[owner].resources)
  end
  for _, from in ipairs(view.active_heroes) do
    local owner = view.owners[from]
    local spare = coordinate and tactics.resistance_spare(view, owner) or missing
    if owner ~= view.frodo_owner and owner ~= view.owners.boromir and spare > 0 then
      local by_region, total = {}, 0
      for _, card in ipairs(view.inventories[owner].cards) do
        if card.symbol == "resistance" then
          by_region[card.region] = (by_region[card.region] or 0) + 1
          total = total + 1
        end
      end
      for _, to in ipairs(total > 0 and view.active_heroes or {}) do
        if view.owners[to] == view.frodo_owner then
          for _, site in ipairs(view.locations) do
            local place = view.map[site]
            local counsel = coordinate and place.status == "haven" and (from == "arwen" or to == "arwen")
            local match = math.min(missing, spare, counsel and total or by_region[place.region] or 0)
            local safe = to ~= frodo or (place.search <= 2 and view.map[view.positions[frodo]].region ~= "mordor")
            local cost = paths[from][site] + paths[to][site]
            local forward = not early or to ~= frodo or hops[site] <= hops[view.positions[frodo]]
            if match > 0 and safe and forward and cost <= (early and 3.75 or 5) then
              local value = (early and 87 or 96) + 5 * match - 2 * cost - (to == frodo and 5 or 0)
              if not best or value > best.score then
                best = { from = from, to = to, site = site, score = value, amount = match }
                if coordinate then best.donor_distance = paths[from][site] end
              end
            end
          end
        end
      end
    end
  end
  return best
end

local function planning_crossing(view)
  if not crossing_guard or view.done[blessing] == false then return false end
  local purse = view.inventories[view.frodo_owner].resources
  return view.all_before_ring or #view.missions <= 4 and (purse.resistance >= 2 or purse.stealth >= 3)
end

local function safe_company(view, hero, dest)
  local origin = view.positions[frodo]
  if view.positions[hero] ~= origin or view.all_before_ring or #view.missions > 4
      or view.done[blessing] == false or view.done.shelobs_lair == false then return false end
  local place = view.map[dest]
  if place.region == "mordor" or place.search ~= 0 then return false end
  for _, mission in ipairs(view.missions) do
    if pair[mission.id] and mission.where.loc == origin then return false end
  end
  local hops = planning.final_hops(view)
  if hops[dest] >= hops[origin] then return false end
  for _, path in ipairs(view.map[origin].paths) do
    if path.to == dest and path.cost == 0 then return true end
  end
  return false
end

local function needs_stealth(view, risk)
  local rules = final_preparation.search_rules
  return risk.loss > 0 and (risk.death >= (rules and rules.loss_probability or .05)
    or view.hope <= (rules and rules.low_hope or 4) and risk.loss >= (rules and rules.low_hope_loss or 1))
end

local function compare_staging(view, prompt, context, best, staging)
  local deferred = context.deferred_travel
  if deferred then
    if view.positions[frodo] == deferred.arrival and best.score < 130 then
      for _, dest in ipairs(prompt.travel_to[deferred.hero] or {}) do
        if dest == deferred.action.dest then
          deferred.action.reason = "Bohater wykonuje podróż zachowaną po wcześniejszym ruchu Froda"
          return deferred.action
        end
      end
    end
    context.deferred_travel = nil
  end
  if not staging or best.id == "end" or context.reordered_travel or best.dest == staging.dest then return best end

  local toll = (prompt.travel_cost[frodo] or {})[staging.dest] or {}
  local assessment = { baseline = best.id, baseline_dest = best.dest, baseline_reason = best.reason,
    destination = staging.dest, from_hops = staging.from_hops, to_hops = staging.to_hops, dice = staging.dice }
  if next(toll) or staging.dice ~= 0 then
    assessment.outcome = "travel_cost"
    return best, assessment
  end
  local hero = best.id:match("^travel:(.+)$")
  if not hero or best.companion then
    assessment.outcome = "protect_action"
    return best, assessment
  end
  if hero == frodo then
    if best.task and best.task ~= ring or planning.final_hops(view)[best.dest] <= staging.to_hops then
      assessment.outcome = "protect_destination"
      return best, assessment
    end
    if final_preparation.protect_waypoint and best.waypoint then
      local resources = view.inventories[view.frodo_owner].resources
      local costs = planning.costs(view, best.waypoint, frodo, resources, true)
      assessment.waypoint = best.waypoint
      if costs[staging.dest] > costs[best.dest] + 1e-10 then
        assessment.outcome = "protect_waypoint"
        return best, assessment
      end
    end
  else
    assessment.baseline_actions = view.actions_left[hero] or 0
    assessment.remaining_actions = (view.after_frodo_travel or {})[hero] or 0
    if assessment.remaining_actions == 0 or assessment.remaining_actions < assessment.baseline_actions then
      assessment.outcome = "protect_block"
      return best, assessment
    end
    local resources = view.inventories[view.frodo_owner].resources
    if #view.missions > 2 or resources.resistance < 4 or best.task == ring then
      assessment.outcome = "protect_timing"
      return best, assessment
    end
    context.deferred_travel = { action = best, hero = hero, arrival = staging.dest }
  end

  context.reordered_travel = true
  assessment.outcome = hero == frodo and "shorter_travel" or "preserved_travel"
  local reason = hero == frodo and "Frodo wybiera krótszą drogę bez poszukiwania i wydatków"
    or "Frodo robi krok do przodu, zachowując możliwość zaplanowanej podróży drugiego bohatera"
  return { id = "travel:" .. frodo, dest = staging.dest, score = best.score, reason = reason, task = ring }, assessment
end

local function rank_action_order(view, first, waiting, allocation)
  local function workload(candidate, hero)
    if not candidate.dest then return 1, true end
    if not candidate.waypoint then return 3, false end
    local legs = planning.turn_legs(view, hero, candidate.dest, candidate.waypoint, 4)
    if not legs then return 5, false end
    local needed = candidate.followup == "collect" and 0 or 1
    return #legs + needed, true
  end
  local second_hero = first.id:match("^%w+:([%w_]+)")
  local first_need, first_reached = workload(first, second_hero)
  local waiting_need, waiting_reached = workload(waiting, allocation.active)
  local function value(candidate, count, need, reached)
    local progress = math.min(count, need) / need
    local completion = reached and count >= need and 1 or 0
    return candidate.score * (.65 * progress + .35 * completion)
  end
  local immediate = value(first, allocation.switch_now, first_need, first_reached)
  local delayed, uses = -math.huge, 0
  for count, budget in ipairs(allocation.after) do
    if count > waiting_need then break end
    local score = value(waiting, count, waiting_need, waiting_reached)
      + value(first, budget, first_need, first_reached)
    if score > delayed then delayed, uses = score, count end
  end
  local switch_finishes = first_reached and allocation.switch_now >= first_need and 1 or 0
  local stay_finishes = waiting_reached and uses >= waiting_need and 1 or 0
  if first_reached and allocation.after[uses] >= first_need then stay_finishes = stay_finishes + 1 end
  return { switch_now = immediate, stay_then_switch = delayed, actions_before_switch = uses,
    switch_action = first.id, stay_action = waiting.id, switch_needed = first_need, stay_needed = waiting_need,
    next_budget = allocation.after[uses], immediate_budget = allocation.switch_now,
    confirmed_routes = first_reached and waiting_reached,
    switch_finishes = switch_finishes, stay_finishes = stay_finishes }
end

local function turn(view, prompt, context, trace)
  local best = { id = "end", score = 0, reason = "Zakończenie zwykłych akcji" }
  if context.turn ~= view.turn then
    context.turn, context.last_leg = view.turn, {}
    context.reordered_travel, context.deferred_travel = nil, nil
    context.haven_actions = 0
  end
  local site_costs, aims, ranking, protected_places, routes = {}, {}, {}, {}, {}
  local frodo_choices, rejected, best_by_hero = {}, {}, {}
  local preserved_block, final_routes, staging, spare_plan, turn_plan, hero_order
  local origin = view.positions[frodo]
  local purse = view.inventories[view.frodo_owner].resources
  local parallel = not view.all_before_ring and #view.missions <= 3
    and view.done[blessing] ~= false and view.hope >= 4
  local early_meetings = prepare_meetings and parallel
  local spare_only = final_preparation.spare_only
  local coordinate = prepare_meetings and (not spare_only or early_meetings)
  local meeting = route_guard and resistance_meeting(view, early_meetings, coordinate)
  local consider_crossing = planning_crossing(view)
  local departure = consider_crossing and planning.forward_haven_crossing(view, origin)
  local crossing_entries = {}
  local crossing
  if route_guard and view.map[origin].status == "haven" and view.map[origin].search >= 4 then
    local source = view.map[origin]
    local onward = planning.costs(view, "mount_doom", frodo,
      { friendship = 8, stealth = 8, resistance = 8, valor = 8 }, true)
    for _, link in ipairs(source.paths) do
      local dest = view.map[link.to]
      if dest.region ~= source.region and dest.search + 3 <= source.search
          and (link.symbols.friendship or 0) > 0 and onward[link.to] < onward[origin] then
        if not crossing or onward[link.to] < onward[crossing] then crossing = link.to end
      end
    end
  end
  local function acceptable(dest, task, costs)
    if not route_guard then return true end
    local risk = frodo_choices[dest]
    if not risk then
      risk = planning.travel_risk(view, dest, costs[dest] or {})
      frodo_choices[dest] = risk
    end
    local from, to = view.map[origin], view.map[dest]
    local optional = task and task ~= ring and task ~= blessing and task ~= "shelobs_lair"
    local stays_exposed = from.status == "haven" and from.region == to.region
      and ((to.status ~= "haven" and risk.dice >= 3) or crossing)
    local exposed = risk.death >= .20 or final_preparation.caution and not view.all_before_ring
      and needs_stealth(view, risk)
    if optional and stays_exposed or not risk.can_avoid and exposed and dest ~= "mount_doom" then
      rejected[dest] = true
      return false
    end
    if consider_crossing and task == ring then
      local onward = planning.forward_haven_crossing(view, dest)
      if onward then
        local assessment = planning.crossing_entry(view, dest, onward, costs[dest] or {})
        assessment.dest, assessment.toll = onward.dest, onward.toll
        assessment.rejected = assessment.odds < .75 and to.search + 2 >= from.search
        crossing_entries[dest] = assessment
        if assessment.rejected then
          rejected[dest] = true
          return false
        end
      end
    end
    return true
  end
  for _, mission in ipairs(view.missions) do
    if deliveries[mission.id] then protected_places[mission.where.loc or "ered_luin"] = math.huge end
    if mission.id == "rangers_secure_eriador" or mission.id == "light_to_mirkwood" then
      for _, site in ipairs(view.locations) do
        if view.map[site].region == mission.where.region then
          protected_places[site] = math.max(1, protected_places[site] or 0)
        end
      end
    end
  end
  local defence_profile = view.defence_settings
  if defence_profile and defence_profile.forecast > 0
      and (defence_profile.turn_limit == 0 or context.haven_actions < defence_profile.turn_limit) then
    view.haven_forecast = haven_defence.forecast(view, defence_profile.forecast, trace or defence_profile.convoy_only)
    view.haven_garrisons = {}
    for _, site in ipairs(view.locations) do
      view.haven_garrisons[site] = math.max(protected_places[site] or 0, view.map[site].status == "haven" and 1 or 0)
    end
    for _, threat in ipairs(view.haven_forecast) do
      view.haven_garrisons[threat.haven] = math.huge
    end
  end
  local function offer(option, score, reason, task, data)
    if view.skies and score < 130 then
      local action, hero = option.id:match("^(%w+):([%w_]+)")
      local bearer = view.map[view.positions[frodo]]
      local eyes_frodo = view.eye == bearer.region
      local new_region = data and data.dest and view.map[data.dest].region
      local acting_region = hero and view.map[view.positions[hero]].region
      local moves_frodo = action == "travel" and (hero == frodo or data and data.companion == frodo)
      local safe = moves_frodo and new_region and new_region ~= view.eye
        or (action == "attack" or action == "capture") and acting_region ~= bearer.region
      local exposed = moves_frodo and new_region == view.eye
        or (action == "attack" or action == "capture") and acting_region == bearer.region
      local risk = view.skies.any * (view.hope <= 3 and 32 or 20)
      if eyes_frodo and safe then score = score + risk
      elseif not eyes_frodo and exposed then score = score - risk end
    end
    if view.action_rules and score < 130 then
      local action, hero = option.id:match("^([%w_]+):([%w_]+)")
      local rules = view.action_rules[action]
      if rules then
        for _, rule in ipairs(rules) do
          if (rule.hero == "" or rule.hero == hero) and (not rule.max_hope or view.hope <= rule.max_hope)
              and (not rule.before_ring or (rule.before_ring == 1) == not view.all_before_ring) then
            score = score + rule.bias
          end
        end
        score = math.min(score, 129)
      end
    end
    local current = data and {
      dest = data.dest, army = data.army, need = data.need, escort = data.escort,
      troop_limit = data.troop_limit, companion = data.companion, shoot = data.shoot,
      exchange = data.exchange, aid = data.aid, search = data.search, odds = data.odds, waypoint = data.waypoint,
      haven = data.haven, followup = data.followup,
    } or {}
    current.id, current.score, current.reason, current.task = option.id, score, reason, task
    if score > best.score then best = current end
    if route_guard then
      local hero = option.id:match("^%w+:([%w_]+)")
      if hero and (not best_by_hero[hero] or score > best_by_hero[hero].score) then
        best_by_hero[hero] = current
      end
    end
    if trace and (not ranking[option.id] or ranking[option.id].score < score) then
      ranking[option.id] = { id = option.id, score = score, rationale = reason,
        destination = current.dest, task = task, win_in_turn = current.odds }
    end
  end
  local function offer_preparation(option, score, reason, data)
    if not spare_only then
      offer(option, score, reason, ring, data)
    elseif not spare_plan or score > spare_plan[2] then
      spare_plan = { option, score, reason, ring, data }
    end
  end
  local terminal, terminal_odds
  if horizon and view.all_before_ring and view.positions[frodo] == "mount_doom"
      and (view.actions_left[frodo] or 0) > 0 and view.resources.resistance >= 5 then
    terminal = "mount_doom"
    terminal_odds = planning.final_search_odds(view, terminal, view.hope, view.resources.friendship)
  end
  for _, option in ipairs(prompt.options) do
    local action, hero = option.id:match("^(%w+):([%w_]+)")
    if hero then
      local source = view.positions[hero]
      local place = view.map[source]
      if haven_defence and (action == "attack" or action == "muster") then
        local score, haven, saved, recovery
        if action == "attack" then
          score, haven, saved, recovery = haven_defence.attack(view, source)
        else
          local added = math.min(hero == "gandalf" and 2 or 1, view.troop_supply[place.muster] or 0)
          score, haven, saved = haven_defence.muster(view, source, added)
        end
        if score then
          local urgency = view.hope <= 3 and saved >= .15 and 12 or 0
          local reason = action == "attack" and "Atak zmniejsza ryzyko utraty przystani"
            or "Wezwanie sojuszników zmniejsza ryzyko utraty przystani"
          if recovery and recovery > 0 then
            reason = ("Atak zmniejsza niedobór w puli Cienia średnio o %.1f oddziału"):format(recovery)
            if haven and saved > 0 then reason = reason .. (" i zmniejsza ryzyko w %s o %.0f pp"):format(haven, saved * 100) end
          else
            reason = ("%s (%s, %.0f pp w modelu)"):format(reason, haven, saved * 100)
          end
          offer(option, view.defence_settings and math.min(129, score + urgency) or score + urgency, reason)
        end
      elseif action == "travel" and hero ~= frodo and view.defence_settings and view.defence_settings.approach
          and view.troop_supply.shadow < view.defence_settings.reserve_target and (view.actions_left[hero] or 0) >= 2 then
        local costs = prompt.travel_cost[hero] or {}
        for _, dest in ipairs(prompt.travel_to[hero] or {}) do
          if not next(costs[dest] or {}) then
            local score, _, _, recovery = haven_defence.attack(view, dest)
            if recovery and recovery > 0 then
              offer(option, math.min(129, score - 12), "Podróż pozwala wykonać atak przy niskiej rezerwie Cienia",
                nil, { dest = dest })
            end
          end
        end
      end
      if not aims[hero] then
        local function to_site(site)
          site_costs[hero] = site_costs[hero] or {}
          local cache = site_costs[hero]
          cache[site] = cache[site] or planning.costs(view, site, hero, view.resources, true)
          return cache[site]
        end
        local targets, distance = approach(view, hero, to_site, protected_places)
        aims[hero] = { targets, distance }
      end
      local targets, distance = table.unpack(aims[hero])
      routes[hero] = routes[hero] or {}
      local shipments = routes[hero]
      if view.skies and action == "attack" and place.friendly >= 2 and view.troop_supply.shadow >= 4
          and view.positions.gandalf == source and view.positions.eowyn == source
          and view.inventories[view.owners.gandalf].resources.valor > 0
          and (view.nazgul[place.region] or 0) >= 2 then
        offer(option, view.gandalf_white and 93 or 76, "Gandalf i Éowyn mogą usunąć Nazgûle")
      end
      if view.skies and action == "attack" and place.friendly >= 2 and view.troop_supply.shadow < 4 then
        local pressure = (4 - view.troop_supply.shadow) * 5 + 13 * view.skies.any
        offer(option, 62 + pressure + math.min(place.shadow, 3) * 3, "Atak uzupełnia zagrożone zasoby Cienia")
      end
      if action == "objective" then
        local task = option.id:match("^[^:]+:[^:]+:(.+)$")
        offer(option, task == ring and 200 or 130, "Silnik udostępnia ukończenie zadania", task)
      elseif action == "capture" then
        offer(option, view.hope <= 3 and 116 or 89, "Zdobycie twierdzy daje nadzieję")
        local valor_required = hero == "boromir" and 2 or 3
        if terminal and hero ~= frodo and terminal_odds < .95 and view.resources.valor >= valor_required then
          local after = planning.final_search_odds(view, terminal, math.min(view.hope_max, view.hope + 2),
            view.resources.friendship)
          if after - terminal_odds >= .04 then
            offer(option, 228, "Zdobycie przed finałem poprawia szansę przeżycia poszukiwania", ring)
          end
        end
      elseif action == "attack" and place.friendly >= 2 then
        offer(option, place.status == "haven" and 78 or 43, "Bitwa z wystarczającą liczbą oddziałów")
        if horizon and hero ~= frodo and view.eye == view.map[view.positions[frodo]].region
            and place.region ~= view.eye then
          offer(option, view.hope <= 3 and 88 or 65, "Bitwa odciąga Oko przed dobieraniem kart")
        end
      elseif action == "muster" and place.status == "haven" and place.friendly < 3 then
        local incoming = tactics.haven_pressure(view, source)
        if incoming + place.shadow >= 2 and view.hope <= 5 then
          offer(option, place.friendly == 0 and 101 or 86, "Uzupełnienie garnizonu zagrożonej przystani")
        end
      elseif campaign and action == "attack" and hero ~= frodo
          and view.eye == view.map[view.positions[frodo]].region and place.region ~= view.eye then
        local urgency = view.hope <= 3 and 88 or 65
        if place.friendly >= 2 or (place.status ~= "haven" and place.shadow == 1) then
          if view.skies then urgency = urgency - (view.skies.any == 0 and 12 or 0) end
          offer(option, urgency, "Bitwa odciąga Oko przed dobieraniem kart")
        end
      elseif action == "fellowship" then
        local exchange = tactics.exchange(view, prompt.exchanges[hero], prepare_meetings and not spare_only)
        if exchange then
          local value = exchange.score
          if exchange.task == ring then value = value + (view.all_before_ring and 50 or #view.missions <= 3 and 19 or 5) end
          offer(option, value, exchange.reason, exchange.task, { exchange = exchange })
        end
      elseif option.label == "Give Us a Song!" and view.hope <= view.hope_max - 2 then
        offer(option, campaign and (view.hope <= 4 and 145 or 110) or (view.hope <= 3 and 128 or 92),
          "Pieśń odzyskuje nadzieję")
        if terminal and hero ~= frodo and terminal_odds < .95 then
          local after = planning.final_search_odds(view, terminal, math.min(view.hope_max, view.hope + 2),
            math.max(0, view.resources.friendship - 3))
          if after - terminal_odds >= .04 then
            offer(option, 225, "Pieśń przed finałem poprawia szansę przeżycia poszukiwania", ring)
          end
        end
      elseif option.label == "Loyal Friend" and view.resources.friendship < 4 then
        offer(option, view.done[blessing] == false and 98 or 72, "Żeton Przyjaźni dla celów i Pomocy Sama")
      elseif option.label == "Walk Silently" and view.resources.stealth < 5 then
        local red = view.player == view.frodo_owner
        local needed = planning.stealth_to_mordor(view, view.positions[frodo]) or 3
        local priority = red and view.resources.stealth < needed and 96 or 67
        if priority == 96 or view.resources.stealth < 3 then
          offer(option, priority, "Żeton Ostrożności dla podróży i zdolności",
            red and ring or nil)
        end
      elseif option.label == "Dwarven Craft" and view.resources.valor < 4 then
        offer(option, 80, "Żeton Waleczności na zdobycie twierdzy")
      elseif option.label == "Wisdom of the Eldar" and view.resources.resistance < 6 then
        offer(option, 83, "Odzyskanie karty Odporności")
      elseif option.label == "Slinker" and view.resources.stealth < 3 then
        offer(option, 66, "Odzyskanie karty Ostrożności")
      elseif action == "prepare" and hero == "arwen" then
        local aid = send_aid(view)
        if aid then offer(option, 91, "Arwena może wysłać potrzebny oddział bez podróży", aid.task, { aid = aid }) end
      elseif action == "prepare" and hero == frodo and view.resources.friendship < 5
          and (not campaign and view.resources.friendship < 4 and view.support_cards[place.region]
            or campaign and view.elronds_support and view.support_cards[place.region]) then
        for _, card in ipairs(view.inventories[view.player].cards) do
          if not campaign or card.region == place.region and card.symbol ~= "resistance"
              and view.troop_supply[card.symbol] > 0 then
            local priority = campaign and (view.hope <= 3 and 105 or 84) or 80
            offer(option, priority, "Przygotowania Froda uruchamiają Wsparcie Elronda")
            break
          end
        end
      elseif action == "travel" and hero == frodo and not view.all_before_ring then
        local risk = place.shadow + (view.nazgul[place.region] or 0) + (view.eye == place.region and 2 or 0)
        if risk >= 2 then
          for _, dest in ipairs(prompt.travel_to[hero] or {}) do
            local target = view.map[dest]
            local next_risk = target.shadow + (view.nazgul[target.region] or 0) + (view.eye == target.region and 2 or 0)
            local costs = prompt.travel_cost[hero] or {}
            if next_risk + 1 < risk and acceptable(dest, nil, costs) then
              offer(option, 71 + 2 * (risk - next_risk), "Frodo opuszcza obszar poszukiwań", nil, { dest = dest })
            end
          end
        end
      end

      if meeting and action == "travel" and (hero == meeting.from or hero == meeting.to)
          and source ~= meeting.site then
        local dests, costs = prompt.travel_to[hero] or {}, prompt.travel_cost[hero] or {}
        local function allowed(dest) return hero ~= frodo or acceptable(dest, ring, costs) end
        local dest = planning.travel(view, hero, meeting.site, dests, costs, allowed)
        local previous = context.last_leg[hero]
        local returns = coordinate and previous and previous.from == dest and previous.to == source
        local other = hero == meeting.from and meeting.to or meeting.from
        if dest and (not returns or view.positions[other] == dest) then
          local reason = early_meetings and "Drużyna umawia przekazanie Odporności przed ukończeniem zadań"
            or "Spotkanie Drużyny po Odporność do finału"
          if early_meetings then offer_preparation(option, meeting.score, reason, { dest = dest })
          else offer(option, meeting.score, reason, ring, { dest = dest }) end
        end
      end

      if prepare_staging and parallel and hero == frodo and action == "travel"
          and view.done.shelobs_lair ~= false and (purse.resistance >= 2 or purse.stealth >= 3) then
        local dests, costs = prompt.travel_to[hero] or {}, prompt.travel_cost[hero] or {}
        staging = planning.stage_frodo(view, dests, costs, function(dest) return acceptable(dest, ring, costs) end)
        if staging then
          offer_preparation(option, #view.missions == 2 and 104 or 93,
            "Frodo skraca drogę do finału, gdy Drużyna kończy pozostałe zadania", staging)
        end
      end

      if crossing and action == "travel" and hero == frodo then
        for _, dest in ipairs(prompt.travel_to[hero] or {}) do
          if dest == crossing and acceptable(dest, ring, prompt.travel_cost[hero] or {}) then
            offer(option, 93, "Frodo opuszcza krainę z Nazgûlami dostępnym szlakiem", ring, { dest = dest })
          end
        end
      end
      if departure and action == "travel" and hero == frodo and view.hope >= departure.min_hope then
        for _, dest in ipairs(prompt.travel_to[hero] or {}) do
          if dest == departure.dest and acceptable(dest, ring, prompt.travel_cost[hero] or {}) then
            offer(option, view.all_before_ring and 118 or 98, "Przeprawa przybliża Froda do Mordoru", ring, { dest = dest })
          end
        end
      end

      if horizon and action == "travel" and hero ~= frodo and hero ~= "gollum" then
        local bearer = view.positions[frodo]
        local purse = view.inventories[view.frodo_owner].resources
        local finish = view.all_before_ring and purse.resistance >= 5
        local accompany = (#view.missions <= 3 and view.hope >= 4 and purse.resistance >= 3)
          or finish
        if accompany and source == bearer then
          local dests, costs = prompt.travel_to[hero] or {}, prompt.travel_cost[hero] or {}
          local target = finish and "mount_doom" or "minas_tirith"
          local projected
          if finish and view.frodo_owner == view.player and (view.actions_left[frodo] or 0) > 0 then
            local prior = view.actions_left[frodo]
            view.actions_left[frodo] = (view.actions_left[hero] or 0) + prior
            projected = planning.same_turn_final(view, dests, costs)
            view.actions_left[frodo] = prior
          end
          local dest = projected and projected.dest or planning.travel(view, frodo, target, dests, costs)
          if dest and (not finish or view.hope >= 2 or view.map[dest].search <= purse.friendship) then
            local risk = view.map[dest].search
            local score = finish and 112 or 83
            if projected then score = 125 + 20 * projected.odds end
            offer(option, score - 2 * risk, "Wspólna podróż przyspiesza dojście Froda do finału", ring,
              { dest = dest, companion = frodo, search = projected and projected.search, odds = projected and projected.odds })
          end
        elseif finish and (hero == merry or hero == "aragorn") and distance[bearer] <= 2.5
            and view.map[bearer].region ~= "mordor" then
          local dest = planning.travel(view, hero, bearer, prompt.travel_to[hero] or {}, prompt.travel_cost[hero] or {})
          if dest then offer(option, 91 - distance[bearer], "Bohater zbliża się, żeby pomóc Frodowi", ring, { dest = dest }) end
        end
      end

      for _, aim in ipairs(targets) do
        if source == aim.site and (action == aim.verb or aim.verb == "shoot" and option.label == "Sure Shot"
            or aim.verb == "attack" and option.label == "Andúril") then
          local reason = aim.haven and ("Uzupełnienie garnizonu przed marszem Cienia do " .. aim.haven)
            or "Akcja realizuje warunek zadania"
          offer(option, aim.score + 10, reason, aim.task, aim)
        elseif action == "travel" and source ~= aim.site then
          local variant = aim
          local value = aim.score - 2.5 * (distance[aim.site] or math.huge)
          -- The action-block check uses the best candidate for each hero,
          -- including candidates already below the overall best action.
          if value > best.score or route_guard or trace then
            local plan_key = route_guard and hero == frodo and aim.site .. ":" .. (aim.task or "") or aim.site
            if shipments[plan_key] == nil then
              local destinations, payment = prompt.travel_to[hero] or {}, prompt.travel_cost[hero] or {}
              local final = hero == frodo and aim.site == "mount_doom"
              local allowed
              if route_guard and hero == frodo then
                allowed = function(dest) return acceptable(dest, aim.task, payment) end
              end
              local win = horizon and final and planning.same_turn_final(view, destinations, payment)
              if mordor_final and final then
                win, final_routes = planning.same_turn_final(view, destinations, payment, true)
              end
              local affordable = not win and final and planning.affordable_final_route(view, destinations, payment)
              if affordable and allowed and not allowed(affordable) then affordable = nil end
              local cached_costs = site_costs[hero] and site_costs[hero][aim.site]
              local dest = affordable or not win and planning.travel(view, hero, aim.site, destinations, payment, allowed, cached_costs)
              shipments[plan_key] = win or (dest and { dest = dest }) or false
            end
            local route = shipments[plan_key]
            local dest = route and route.dest
            if dest then
              local companion = aim.companion
              if horizon and hero == frodo and aim.task == ring and not companion
                  and view.owners.gollum and view.positions.gollum == source and view.all_before_ring
                  and view.map[dest].friendly == 0 then
                companion = "gollum"
              elseif campaign and hero == frodo and aim.task == ring and not companion
                  and view.owners[merry] and view.positions[merry] == source and view.done[blessing] ~= false then
                companion = merry
              end
              variant = { dest = dest, waypoint = aim.site, army = aim.army, need = aim.need, escort = aim.escort,
                troop_limit = aim.troop_limit, companion = companion, haven = aim.haven, followup = aim.verb }
              if mordor_final and route.odds then
                variant.search, variant.odds = route.search, route.odds
              end
              if campaign and hero == frodo and aim.task == ring then
                local entered = view.map[dest]
                if entered.region == "mordor" and not view.all_before_ring then value = value - 32 end
                if view.resources.resistance < 5 and view.all_before_ring then value = value - 20 end
                if coordinate and not spare_only and meeting and meeting.to == frodo and meeting.site == source
                    and meeting.donor_distance <= 2 and entered.region ~= view.map[source].region then
                  value = value - 75
                end
              end
              local previous = context.last_leg[hero]
              if previous and previous.from == dest and previous.to == source then value = value - 24 end
              local reason = route.odds and ("Trasa daje około %.0f%% szans na finał w tej turze"):format(route.odds * 100)
                or ("Trasa do " .. aim.site)
              if aim.haven then reason = "Przygotowanie obrony przystani " .. aim.haven end
              offer(option, value, reason, aim.task, variant)
            end
          end
        end
      end
    end
  end

  if best.id == "end" and spare_plan then
    offer(table.unpack(spare_plan))
  end

  if route_guard then
    local next_hero = best.id:match("^%w+:([%w_]+)")
    local initial = best
    local ends = next_hero and view.actions_closed_by[next_hero]
    local continuation = ends and best_by_hero[ends.hero]
    if continuation and continuation.task and continuation.score >= 70 and best.score < 130
        and continuation.score > best.score - 12 * ends.count then
      preserved_block = { planned = best.id, kept = continuation.id, actions = ends.count }
      best = continuation
    end
    local allocation = view.hero_orders and next_hero and view.hero_orders[next_hero]
    local waiting = allocation and best_by_hero[allocation.active]
    if waiting and waiting.score >= 70 and initial.score < 130 and view.hope >= 3
        and (waiting.task or waiting.haven) and (initial.task or initial.haven)
        and #allocation.after > 0 then
      hero_order = rank_action_order(view, initial, waiting, allocation)
      local margin = hero_order.stay_then_switch - hero_order.switch_now
      local finish_gain = hero_order.stay_finishes - hero_order.switch_finishes
      local justified = hero_order.confirmed_routes and margin * finish_gain > 0
      if math.abs(margin) >= 8 and (justified or not final_preparation.require_confirmed_order) then
        best = margin > 0 and waiting or initial
      end
      hero_order.chosen = best.id
      local counts = context.hero_order_counts or {}
      context.hero_order_counts = counts
      local key = best == initial and "switch" or "stay"
      counts[key] = (counts[key] or 0) + 1
      if (best == initial and preserved_block) or (best ~= initial and not preserved_block) then
        counts.changed = (counts.changed or 0) + 1
      end
    end
  end
  local tradeoff
  if final_preparation.tradeoff then
    best, tradeoff = compare_staging(view, prompt, context, best, staging)
    if tradeoff then
      context.tradeoff_counts = context.tradeoff_counts or {}
      local counts = context.tradeoff_counts
      counts[tradeoff.outcome] = (counts[tradeoff.outcome] or 0) + 1
    end
  end
  if final_preparation.turn_plan and view.turn_slots and best.waypoint and best.dest and best.task ~= ring
      and view.hope >= 4 and not view.all_before_ring and not best.haven and not best.companion and best.score < 110 then
    local hero = best.id:match("^travel:(.+)$")
    local slots = hero and view.turn_slots[hero]
    local exchange = slots and hero ~= frodo and tactics.exchange(view, prompt.exchanges[hero], true, true)
    if exchange then
      local bonus = slots.bonus and 1 or 0
      local legs = planning.turn_legs(view, hero, best.dest, best.waypoint, math.min(5, slots.direct + bonus))
      local counts = context.turn_plan_counts or {}
      context.turn_plan_counts = counts
      if legs then
        local travel_cost = #legs - bonus
        -- Allow for a second attack when several Shadow troops are present. A spent action is
        -- still reserved if the first battle reaches its goal faster than expected.
        local followup = best.followup
        if followup == "collect" and best.task == "ride_with_the_eored"
            and view.map[best.waypoint].shadow > 0 then
          followup = "attack"
        end
        local needed = followup == "collect" and 0 or 1
        if followup == "attack" and view.map[best.waypoint].shadow > 1 then needed = 2 end
        local direct_left, exchange_left = slots.direct - travel_cost, slots.after_exchange - travel_cost
        local other = slots.other and best_by_hero[slots.other]
        local blocked = other and other.score >= 90 and slots.other_actions == 0
        local enough = exchange_left >= needed and not blocked
        turn_plan = { hero = hero, legs = legs, finish = followup, reserved_actions = needed,
          direct_left = direct_left, exchange_left = exchange_left, free_travel = slots.bonus,
          selected = enough and "exchange_then_travel" or "travel", blocked_other = blocked and slots.other or nil }
        local result = turn_plan.selected
        counts[result] = (counts[result] or 0) + 1
        if enough then
          best = { id = "fellowship:" .. hero, score = best.score, task = ring, exchange = exchange,
            reason = "Więź po Odporność mieści się w planie podróży i akcji na miejscu" }
        end
      else
        counts.route_unconfirmed = (counts.route_unconfirmed or 0) + 1
      end
    end
  end
  if final_preparation.ring_en_route and best.dest and view.hope >= 4
      and not view.all_before_ring and not best.haven and best.score < 110 then
    local traveler = best.id:match("^travel:(.+)$")
    if traveler and view.actions_left[traveler] >= 2 then
      local exchange = tactics.exchange(view, prompt.exchanges[traveler], true, true)
      local crossing_region = view.map[best.dest].region ~= view.map[view.positions[traveler]].region
      if exchange and (crossing_region or not final_preparation.ring_cross_region_only) then
        local id = "fellowship:" .. traveler
        local reason = crossing_region and "Więź po Odporność przed opuszczeniem krainy"
          or "Więź po Odporność przed dalszą podróżą"
        best = { id = id, score = best.score, reason = reason, task = ring, exchange = exchange }
        context.ring_en_route_choices = (context.ring_en_route_choices or 0) + 1
      end
    end
  end
  if rider_focus and best.id == "travel:eomer" then
    for _, option in ipairs(prompt.options) do
      if option.label == "Rider of Rohan" and option.detail == "off: Travel costs an action" then
        return choose(option.id), "Jeździec Rohanu pozwala wykonać zaplanowany ruch bez wydawania akcji", nil, false, best.task
      end
    end
  end
  local hero = best.id:match("^travel:(.+)$")
  if hero and best.dest then
    if defence_profile and defence_profile.convoy_only and view.haven_forecast and hero ~= frodo
        and best.task and best.task ~= ring and not best.army and not best.escort
        and view.map[best.dest].shadow == 0 then
      local here = view.positions[hero]
      local spare = view.map[here].friendly - view.haven_garrisons[here]
      for _, threat in ipairs(view.haven_forecast) do
        local approach = threat.path[#threat.path - 1]
        if spare > 0 and (best.dest == threat.haven or best.dest == approach and view.map[approach].friendly == 0) then
          best.escort, best.troop_limit = true, math.min(spare, threat.needed, 2)
          best.reason = best.reason .. (". Po drodze wzmacnia obronę przystani " .. threat.haven)
          break
        end
      end
    end
    if context.deferred_travel and best == context.deferred_travel.action then
      context.deferred_travel = nil
      context.tradeoff_counts.resumed_travel = (context.tradeoff_counts.resumed_travel or 0) + 1
    end
    context.last_leg[hero] = { from = view.positions[hero], to = best.dest }
    if (final_preparation.companions or view.skies and hero == "faramir") and hero ~= frodo and not best.companion
        and best.task and best.task ~= ring and safe_company(view, hero, best.dest) then
      best.companion, best.escort_frodo = frodo, true
    end
  end
  context.travel, context.exchange, context.shoot = best.dest and best or nil, best.exchange, best.shoot
  if route_guard and best.id == "end" and next(rejected) then
    best.reason = "Frodo czeka na bezpieczniejszą trasę"
  end
  context.preparing_frodo = best.id == "prepare:" .. frodo
  context.send_aid = best.aid
  if best.haven then context.haven_actions = context.haven_actions + 1 end
  local answer, evaluation = choose(best.id)
  answer.dest = best.dest
  if trace then
    local ordered = {}
    for _, candidate in pairs(ranking) do ordered[#ordered + 1] = candidate end
    table.sort(ordered, function(a, b) return a.score == b.score and a.id < b.id or a.score > b.score end)
    evaluation = { chosen_score = best.score, candidates = ordered, task = best.task,
      frodo_search_risk = route_guard and frodo_choices or nil,
      rejected_travel = route_guard and rejected or nil, preserved_block = preserved_block,
      resistance_meeting = meeting or nil, final_routes = final_routes,
      crossing_entries = next(crossing_entries) and crossing_entries or nil, staging = staging, tradeoff = tradeoff,
      haven_forecast = view.haven_forecast, turn_plan = turn_plan, hero_order = hero_order,
      skies_forecast = view.skies, shadow_outlook = view.shadow_outlook }
  end
  return answer, best.reason, evaluation, false, best.task
end

local function friendly_deficit(view, mission, site)
  if mission.id == "arwen_unfurls_banner" and site ~= "minas_tirith" then return nil end
  if deliveries[mission.id] and (mission.where.loc or "ered_luin") == site then
    local lack = {}
    for army, quantity in pairs(deliveries[mission.id]) do
      lack[army] = math.max(0, quantity - view.map[site][army])
    end
    return lack
  end
  if mission.id == "light_to_mirkwood" and view.map[site].region == "mirkwood" then
    return { elf = math.max(0, 1 - view.map[site].elf) }
  end
end

local function airlift(view, event)
  local best
  local function evaluate(site, lack, origins)
    local counts, moved, first_source, budget = {}, 0, nil, event == "the_red_arrow" and 3 or math.huge
    for _, army in ipairs(ordered_armies) do
      local missing = lack[army] or 0
      for _, origin in ipairs(origins) do
        local place = view.map[origin]
        local incoming = place.shadow + tactics.haven_pressure(view, origin)
        local reserve = place.status == "haven" and math.min(3, math.max(1, incoming)) or 0
        local total_here = place.friendly
        for _, other in ipairs(ordered_armies) do total_here = total_here - (counts[origin .. "|" .. other] or 0) end
        local add = math.max(0, math.min(missing, budget, place[army], total_here - reserve))
        if add > 0 then
          counts[origin .. "|" .. army] = add
          missing, budget, moved = missing - add, budget - add, moved + add
          first_source = first_source or origin
        end
      end
    end
    local target = view.map[site]
    local score = 14 * moved - ((target.shadow > 0 and target.friendly == 0) and 4 or 0)
    if moved > 0 and (not best or score > best.score) then
      best = { where = site, counts = counts, from = first_source, score = score }
    end
  end
  for _, mission in ipairs(view.missions) do
    for _, site in ipairs(view.locations) do
      local lack = friendly_deficit(view, mission, site)
      if lack and event == "the_red_arrow" and view.map[site].status == "haven" then
        for _, origin in ipairs(view.locations) do
          if origin ~= site and view.map[origin].status == "haven" then evaluate(site, lack, { origin }) end
        end
      elseif lack and event == "gwaihir_brings_news" then
        local origins = {}
        for _, link in ipairs(view.map[site].paths) do
          if link.cost == 0 then origins[#origins + 1] = link.to end
        end
        evaluate(site, lack, origins)
      end
    end
  end
  return best
end

local function shadow_target(view, nearby)
  local target, score
  for _, site in ipairs(nearby or view.locations) do
    local place = view.map[site]
    if place.shadow > 0 then
      local value = 0
      if place.status == "haven" then value = place.friendly <= 1 and 44 or 12 end
      for _, dest in ipairs(view.march_next[site] or {}) do
        local haven = view.map[dest]
        if haven.status == "haven" then value = math.max(value, 16 + 4 * (place.shadow - haven.friendly)) end
      end
      for _, mission in ipairs(view.missions) do
        if site == captures[mission.id] then
          value = math.max(value, place.friendly > 0 and 41 or 23)
        elseif clearance[mission.id] == place.region then
          value = math.max(value, 25)
        end
      end
      if not target or value > score then target, score = site, value end
    end
  end
  return target, score or 0
end

local function shooting(view)
  local where = view.positions.legolas
  if not where or not view.owners.legolas then return nil end
  local owner = view.owners.legolas
  if owner == view.frodo_owner and view.done.that_makes_six ~= false then
    local needed = planning.stealth_to_mordor(view, view.positions[frodo]) or 3
    if view.inventories[owner].resources.stealth <= needed then return nil end
  end
  local nearby = { where }
  for _, link in ipairs(view.map[where].paths) do nearby[#nearby + 1] = link.to end
  local dest, benefit = shadow_target(view, nearby)
  if dest and (benefit >= 30 or view.done.that_makes_six == false) then return dest end
end

local function flight(view, at_actions)
  local source = view.positions[frodo]
  local bearer = view.inventories[view.frodo_owner].resources
  if view.eagles_timing and view.all_before_ring and source ~= "mount_doom" and bearer.resistance >= 5 then
    local site = view.map.mount_doom
    local total = 0
    for _, count in pairs(view.nazgul) do total = total + count end
    local nazgul = math.max(view.nazgul[site.region] or 0, math.min(7, total))
    local guide = view.positions.gollum == "mount_doom" and 3 or 0
    local raw = math.max(0, site.shadow + nazgul - guide)
    local dice = math.min(7, raw)
    local odds = planning.eagles_odds(dice, view.hope, bearer.friendship, raw, view.hope_max - view.hope)
    local urgent = view.player_deck_remaining <= view.cards_until_frodo
    if at_actions and view.can_finish_after_flight and odds >= (urgent and .38 or .60) then
      return { char = frodo, where = "mount_doom", odds = odds }
    end
    local clear_window = view.shadow_remaining == 0 or view.hope >= 7
      and view.shadow_outlook.known_cards == view.shadow_remaining and view.shadow_outlook.eye_orders == 0
    if not at_actions and view.next_player == view.frodo_owner and clear_window and odds >= .65 then
      return { char = frodo, where = "mount_doom", odds = odds }
    end
    return nil
  end
  if view.all_before_ring and source ~= "mount_doom" and bearer.resistance >= 5
      and view.hope + bearer.friendship >= 8 then
    local needed = planning.stealth_to_mordor(view, source)
    local distances = planning.costs(view, source, frodo, bearer)
    if distances.mount_doom > 4 and (bearer.stealth < needed or view.hope >= 6) then
      return { char = frodo, where = "mount_doom" }
    end
  end
  local best
  for _, hero in ipairs(view.active_heroes) do
    if hero ~= frodo then
      local where = view.positions[hero]
      local old = view.resources
      view.resources = view.inventories[view.owners[hero]].resources
      local aims, distance = approach(view, hero, function(site)
        return planning.costs(view, site, hero, view.resources, true)
      end, {})
      view.resources = old
      for _, aim in ipairs(aims) do
        local hops = distance[aim.site] or 0
        local useful = aim.verb ~= "collect" and not aim.escort and aim.task ~= "oathbreakers"
        local close_final = view.eagles_timing and #view.missions == 2 and bearer.resistance >= 5
          and aim.task and aim.task ~= ring and aim.verb ~= "collect"
        if useful and hops >= (close_final and 2.5 or 4) and aim.score >= 82 then
          local priority = aim.score + math.min(9, hops) * 2
          if not best or priority > best.score then
            best = { char = hero, where = aim.site, score = priority }
          end
        end
      end
    end
  end
  return best
end

local function palantir_target(view)
  local source = view.positions[frodo]
  local region = view.map[source].region
  local terminal = view.all_before_ring and view.positions[frodo] == "mount_doom"
  if not terminal and view.eye ~= region and (view.nazgul[region] or 0) < 2 then return nil end
  local distances = planning.costs(view, source, frodo, view.inventories[view.frodo_owner].resources)
  local best, score
  for _, hero in ipairs(view.active_heroes) do
    local site = view.positions[hero]
    local target = view.map[site]
    if target.region ~= region and (not terminal or target.region ~= "mordor") then
      local value = distances[site] - (view.nazgul[target.region] or 0) - 0.25 * target.friendly
      if not best or value > score then best, score = hero, value end
    end
  end
  return best
end

local function chance_of_loss(dice, probability, safe)
  local chances = { [0] = 1 }
  for n = 1, dice do
    for i = n, 0, -1 do
      chances[i] = (chances[i] or 0) * (1 - probability) + (chances[i-1] or 0) * probability
    end
  end
  local loss = 0
  for i = math.max(0, safe), dice do loss = loss + chances[i] end
  return loss
end

local function shadow_relocation(view)
  local best
  local threatened, required = {}, {}
  for _, mission in ipairs(view.missions) do
    local site = captures[mission.id]
    if site then required[site] = true end
    if clearance[mission.id] then threatened[clearance[mission.id]] = true end
  end
  local bearer = view.positions[frodo]
  for _, site in ipairs(view.locations) do
    local place = view.map[site]
    if place.shadow >= 1 then
      local _, sources_value = shadow_target(view, { site })
      for _, link in ipairs(place.paths) do
        local to = view.map[link.to]
        if to.status ~= "haven" and not required[link.to] and link.to ~= bearer and to.friendly == 0 then
          local penalty = threatened[to.region] and 35 or 0
          for _, next in ipairs(view.march_next[link.to] or {}) do
            if view.map[next].status == "haven" then penalty = penalty + 8 end
          end
          local benefit = (required[site] and place.friendly > 0) and 27 or 0
          if required[site] and place.friendly > 0 then
            for _, hero in ipairs(view.active_heroes) do
              if view.positions[hero] == site and view.inventories[view.owners[hero]].resources.valor >= 3 then
                benefit = benefit + 19
                break
              end
            end
          end
          local score = sources_value + benefit + math.min(8, place.shadow * 2) - penalty
          if not best or score > best.score then
            best = { from = site, to = link.to, count = place.shadow, score = score }
          end
        end
      end
    end
  end
  return best
end

local function foresight_card(view, options)
  local best, score
  for _, option in ipairs(options) do
    local value = 0
    if option.skies then value = -100
    elseif option.symbol == "resistance" and view.player == view.frodo_owner then
      value = view.resources.resistance < 5 and 10 or 5
    elseif option.symbol == "stealth" and view.player == view.frodo_owner then
      value = view.resources.stealth < view.stealth_needed and 7 or 3
    elseif option.symbol == "valor" then value = view.resources.valor < 3 and 6 or 3
    elseif option.symbol == "friendship" then value = view.resources.friendship < 4 and 6 or 4
    elseif option.event then value = 7
    else value = option.id == "none" and -1 or 2 end
    if not best or value > score then best, score = option.id, value end
  end
  return best
end

local function horse_route(view)
  local best
  for _, hero in ipairs(view.active_heroes) do
    local source = view.positions[hero]
    local resources = view.resources
    view.resources = view.inventories[view.owners[hero]].resources
    local aims, distances = approach(view, hero, function(site)
      return planning.costs(view, site, hero, view.resources, true)
    end, {})
    local goals = {}
    local function route(site, steps, visited)
      if #steps > 0 then
        local base = goals[site]
        if base and (not best or base > best.value) then
          best = { from = source, char = hero, path = { table.unpack(steps) }, value = base }
        end
      end
      if #steps == 3 then return end
      for _, link in ipairs(view.map[site].paths) do
        local dest = link.to
        local place = view.map[dest]
        local safe = hero ~= frodo or (place.shadow == 0 and (view.nazgul[place.region] or 0) == 0)
        if not visited[dest] and link.cost == 0 and safe then
          steps[#steps + 1], visited[dest] = dest, true
          route(dest, steps, visited)
          steps[#steps], visited[dest] = nil, nil
        end
      end
    end
    for _, aim in ipairs(aims) do
      if aim.site ~= source and aim.score >= 76 and aim.verb ~= "collect" and not aim.escort then
        local useful = hero ~= frodo or aim.task == ring or aim.task == blessing
        if useful then
          local to_goal = planning.costs(view, aim.site, hero, view.resources, true)
          for _, loc in ipairs(view.locations) do
            local progress = distances[aim.site] - to_goal[loc]
            if progress >= 1.8 then
              local value = aim.score + 6 * math.min(3, progress) - 2 * to_goal[loc]
              goals[loc] = math.max(goals[loc] or 0, value)
            end
          end
        end
      end
    end
    local alone = true
    for _, other in ipairs(view.active_heroes) do
      if other ~= hero and view.positions[other] == source then alone = false; break end
    end
    if alone and next(goals) then route(source, {}, { [source] = true }) end
    view.resources = resources
  end
  return best
end

local function opening_event(view, prompt, attempted_horses)
  local at_doom = view.all_before_ring and view.positions[frodo] == "mount_doom"
  if at_doom and view.hope >= 6 and not view.eagles_timing then return nil end
  local best, score
  for _, event in ipairs(prompt.turn_events or {}) do
    local value, eagle_plan = 0, nil
    if view.eagles_timing and event.id == "eagles" and view.all_before_ring and view.can_finish_after_flight then
      eagle_plan = flight(view, true)
      if eagle_plan then value = 124 end
    elseif view.eagles_timing and event.id == "gaze_into_a_palantir" and at_doom
        and (view.nazgul[view.map.mount_doom.region] or 0) > 0 and palantir_target(view) then
      value = 126
    elseif at_doom and view.hope >= 6 then
      value = 0
    elseif event.id == "conflicting_orders" then
      local plan = shadow_relocation(view)
      if plan and plan.score >= 40 then value = plan.score end
    elseif event.id == "elronds_foresight" and view.player_deck_remaining >= 4
        and (view.active == view.frodo_owner or view.hope <= 3) then value = 52
    elseif event.id == "tom_bombadil" and view.active == view.frodo_owner and view.all_before_ring
        and view.hope <= 5 and view.hope > 1 then
      local target = view.map.mount_doom
      local dice = target.shadow + (view.nazgul[target.region] or 0) + view.hope_max - view.hope
      if dice <= 7 then value = 82 end
    elseif event.id == "rohan_lends_horses" and event.card ~= attempted_horses then
      local plan = horse_route(view)
      if plan then value = 60 end
    elseif event.id == "elven_cloaks_and_rope" and view.all_before_ring and view.active == view.frodo_owner
        and view.positions[frodo] ~= "mount_doom" then
      local has_path = false
      for _, dest in ipairs(prompt.travel_to[frodo] or {}) do
        if dest ~= view.positions[frodo] then has_path = true; break end
      end
      if has_path then value = 78 end
    elseif event.id == "the_council_of_elrond" and view.done[blessing] == false then value = 70
    elseif event.id == "gifts_from_the_elves" and view.all_before_ring then value = 61
    end
    if value > 0 and (not best or value > score) then
      best, score = { player = event.player, card = event.card, id = event.id, flight = eagle_plan }, value
    end
  end
  return best
end

local function support(view, prompt, context)
  local title = prompt.title or ""
  if prompt.window then
    for i, id in ipairs(prompt.items) do
      local useful
      if id == "gwaihir_brings_news" or id == "the_red_arrow" then
        local plan = airlift(view, id)
        useful = plan and plan.score >= 13
      elseif id == "orc_infighting" then
        local _, value = shadow_target(view)
        useful = value >= 30
      elseif id == "Sure Shot" then
        useful = shooting(view)
      elseif horizon and id == "Distract" and view.owners[merry] == view.player then
        local frodo_region = view.map[view.positions[frodo]].region
        local merry_region = view.map[view.positions[merry]].region
        local nazgul = view.nazgul[frodo_region] or 0
        useful = frodo_region ~= merry_region and nazgul >= (view.hope <= 3 and 1 or 2)
          and (view.player ~= view.frodo_owner or view.resources.friendship >= 3)
      elseif horizon and id == "Lady of Light" then
        useful = view.player ~= view.frodo_owner or view.resources.stealth > (view.stealth_needed or 3)
      elseif id == "eagles" then
        useful = flight(view)
        if view.eagles_timing and useful then context.flight = useful end
      elseif campaign and id == "conflicting_orders" then
        local plan = shadow_relocation(view)
        useful = plan and plan.score >= 42
      elseif campaign and id == "elronds_foresight" then
        useful = view.player_deck_remaining >= 3 and (view.active == view.frodo_owner or view.hope <= 3)
      elseif id == "gaze_into_a_palantir" then
        useful = palantir_target(view)
      elseif id == "elven_cloaks_and_rope" then
        useful = view.all_before_ring and view.positions[frodo] ~= "mount_doom"
      end
      if useful then return choose("play" .. i), "Wsparcie z karty lub zdolności dla bieżącego zadania" end
    end
  elseif horizon and title:find("^Distract: move up to") then
    local region = view.map[view.positions[frodo]].region
    for _, option in ipairs(prompt.options) do
      if option.id == region then
        return { button = "commit", counts = { [region] = math.min(2, option.max) } },
          "Merry i Pippin odciągają Nazgûle z krainy Froda"
      end
    end
    if prompt.buttons.cancel then return { button = "cancel" }, "Zachowano Przyjaźń na ochronę nadziei" end
  elseif campaign and title == "Rohan Lends Horses: which location?" then
    context.ride = horse_route(view)
    context.ride_step = 0
    if context.ride then return choose(context.ride.from), "Jazda oszczędza akcje potrzebne na dojście do zadania" end
    if prompt.buttons.cancel then return { button = "cancel" }, "Zachowano jazdę do potrzebnej podróży" end
  elseif campaign and title == "Rohan Lends Horses: who rides?" and context.ride then
    return choose(context.ride.char), "Jazda wybranego bohatera do jego zadania"
  elseif campaign and title:find("^Rohan Lends Horses: travel") and context.ride then
    context.ride_step = context.ride_step + 1
    local dest = context.ride.path[context.ride_step]
    for _, option in ipairs(prompt.options) do
      if option.id == dest then return choose(dest), "Etap podróży po zwykłych szlakach" end
    end
    return { button = "cancel" }, "Bohater jest na dogodnym miejscu"
  elseif campaign and title == "Conflicting Orders: which location?" then
    context.shadow_move = shadow_relocation(view)
    if context.shadow_move then return choose(context.shadow_move.from), "Rozkaz odsuwa Cień od twierdzy lub przystani" end
    if prompt.buttons.cancel then return { button = "cancel" }, "Zachowano kartę na zagrożone miejsce" end
  elseif campaign and title:find("^Conflicting Orders: send the") and context.shadow_move then
    return { button = "commit", counts = { [context.shadow_move.to] = context.shadow_move.count } },
      "Przeniesiono Cień z miejsca potrzebnego Drużynie"
  elseif campaign and title:find("^Elrond's Foresight:") then
    local pick = foresight_card(view, prompt.options)
    if pick then return choose(pick), "Wybrano potrzebną kartę spośród ujawnionych" end
  elseif title == "Gwaihir Brings News: where to?" or title == "The Red Arrow: from which haven?" then
    local red = title:find("^The Red Arrow")
    local plan = airlift(view, red and "the_red_arrow" or "gwaihir_brings_news")
    if plan then
      context.airlift = plan
      return choose(red and plan.from or plan.where), "Transport omija podróże z oddziałami"
    end
    if prompt.buttons.cancel then return { button = "cancel" }, "Zachowano kartę do kolejnego transportu" end
  elseif context.airlift and title:find("^Gwaihir Brings News: move which troops") then
    return { button = "commit", counts = context.airlift.counts }, "Uzupełniono potrzebny skład oddziałów"
  elseif context.airlift and title:find("^The Red Arrow: which troops") then
    local counts = {}
    for _, option in ipairs(prompt.options) do
      counts[option.id] = context.airlift.counts[context.airlift.from .. "|" .. option.id] or 0
    end
    return { button = "commit", counts = counts }, "Oddziały do wykonania zadania"
  elseif context.airlift and title == "The Red Arrow: to which haven?" then
    return choose(context.airlift.where), "Przystań, w której brakuje oddziałów"
  elseif title == "Orc Infighting: where?" then
    local places = {}
    for _, option in ipairs(prompt.options) do places[#places + 1] = option.id end
    local site = shadow_target(view, places)
    if site then return choose(site), "Zdarzenie usuwa zagrożenie albo otwiera drogę do zdobycia" end
  elseif title == "Eagles: move which character?" then
    context.flight = view.eagles_timing and context.flight or flight(view)
    if context.flight then return choose(context.flight.char), "Transport bohatera do zadania" end
    if prompt.buttons.cancel then return { button = "cancel" }, "Zachowano kartę do potrzebnego transportu" end
  elseif context.flight and title:find("^Eagles: move .+ where") then
    local destination = context.flight.where
    if view.eagles_timing then context.flight = nil end
    return choose(destination), "Ominięcie wieloetapowej podróży"
  elseif title == "Gaze into a Palantír: which character?" then
    local hero = palantir_target(view)
    if hero then return choose(hero), "Oko zostaje odciągnięte od Froda" end
    if prompt.buttons.cancel then return { button = "cancel" }, "Zachowano kartę na zagrożenie Froda" end
  elseif title:find("^Gaze into a Palantír: move") then
    local source = view.map[view.positions[frodo]].region
    local counts, remaining = {}, 3
    for _, option in ipairs(prompt.options) do
      if option.id == source then
        counts[source] = math.min(remaining, option.max)
        remaining = remaining - counts[source]
      end
    end
    for _, option in ipairs(prompt.options) do
      if option.id ~= source then
        counts[option.id] = math.min(remaining, option.max)
        remaining = remaining - counts[option.id]
      end
    end
    return { button = "commit", counts = counts }, "Ściągnięto Nazgûle z krainy Froda"
  elseif title == "Elven Cloaks and Rope: which character?" then
    return choose(frodo), "Podróż Froda bez poszukiwań"
  elseif title:find("^Elven Cloaks and Rope: .+ travels where") then
    local options = {}
    for _, option in ipairs(prompt.options) do options[#options + 1] = option.id end
    local dest = planning.travel(view, frodo, "mount_doom", options, {})
    if dest then return choose(dest), "Bezpłatna akcja podróży w stronę Góry Przeznaczenia" end
    if prompt.buttons.cancel then return { button = "cancel" }, "Zakończenie podróży na Górę Przeznaczenia" end
  end
end

local function capture_reserves(view)
  local reservations = {}
  for _, mission in ipairs(view.missions) do
    local site = captures[mission.id]
    if site and view.map[site].status ~= "haven" then
      local nearest, best
      for _, hero in ipairs(view.active_heroes) do
        if hero ~= frodo and hero ~= "gollum" and (site ~= "osgiliath" or hero == "faramir") then
          local owner = view.owners[hero]
          local distance = planning.costs(view, view.positions[hero], hero, view.inventories[owner].resources)[site]
          local need = hero == "boromir" and 2 or 3
          local short = math.max(0, need - view.inventories[owner].resources.valor)
          local cost = distance + 2 * short
          if not nearest or cost < best then nearest, best = { owner = owner, need = need }, cost end
        end
      end
      if nearest then
        local owner, need = nearest.owner, nearest.need
        reservations[owner] = reservations[owner] or {}
        reservations[owner].valor = math.max(reservations[owner].valor or 0, need)
      end
    end
  end
  return reservations
end

function Adaptive.answer(view, prompt, context, trace)
  view.stealth_needed = planning.stealth_to_mordor(view, view.positions[frodo])
  if route_guard and prompt.kind ~= "turn" then
    local title = prompt.title or ""
    if title:find("^Hand limit: discard") or title:find("^Doubt:") or title == "Show Valor?"
        or title == "The Wheels of Saruman: vote" or title:find("^Tied vote:") then
      view.reservations = capture_reserves(view)
    end
  end
  if prompt.kind == "turn" then
    if campaign then
      local event = opening_event(view, prompt, context.attempted_horses)
      if event then
        if event.id == "rohan_lends_horses" then context.attempted_horses = event.card end
        if event.flight then context.flight = event.flight end
        return { button = "interrupt", player = event.player, card = event.card },
          "Drużyna gra zdarzenie przed wyborem akcji"
      end
    end
    -- A cancelled Horses prompt can resume the same action panel with the card
    -- still in hand. Reconsider after an ordinary decision changes the state.
    context.attempted_horses = nil
    return turn(view, prompt, context, trace)
  end
  local answer, reason = support(view, prompt, context)
  if answer then return answer, reason end
  local title = prompt.title or ""
  if context.travel and (final_preparation.companions and context.travel.companion == frodo
      or view.skies and context.travel.escort_frodo)
      and prompt.buttons.commit == "Go along" and title:find(" asks to bring Frodo", 1, true) then
    return { button = "commit" }, "Frodo dołącza do bezpiecznej podróży innego bohatera"
  end
  if view.skies and prompt.ability == "Light and Flame" and view.positions.eowyn == view.battle_location
      and view.troop_supply.shadow >= 4 and (view.gandalf_white or view.done.shieldmaiden_no_longer == false) then
    local place = view.map[view.battle_location]
    local need = view.nazgul[place.region] or 0
    for _, face in ipairs(prompt.battle_dice or {}) do
      if face == "nazgul" then need = need - 1 end
    end
    local selected = {}
    for i, face in ipairs(prompt.battle_dice or {}) do
      if face ~= "nazgul" and #selected < math.min(need, prompt.max or 0) then
        selected[#selected + 1] = "die" .. i
      end
    end
    if #selected > 0 then
      return { button = "commit", selected = selected, counts = { nazgul = #selected } },
        "Gandalf ustawia wyniki, które Éowyn może zamienić w usunięcie Nazgûli"
    end
  elseif view.skies and prompt.ability == "No Living Man Am I!" then
    return { button = "commit", counts = { nazgul = prompt.options[1].max } }, "Éowyn usuwa Nazgûle zamiast tracić oddziały"
  elseif campaign and title == "Top of the shadow deck: remove any from the game?" then
    local selected = {}
    for _, option in ipairs(prompt.options) do selected[#selected + 1] = option.id end
    return { button = "commit", selected = selected }, "Użyto nagrody za Minas Morgul do usunięcia kart Cienia"
  elseif title:find("^Ignore dice%?") then
    local symbol = title:find("Resistance", 1, true) and "resistance" or "valor"
    local ranked = {}
    local hope_value = { Rout = 0, Overrun = 1, Exchange = 2 }
    for _, option in ipairs(prompt.options) do
      local face = (option.label or ""):match(": (.+)$")
      if face ~= "Rout" then ranked[#ranked + 1] = { id = option.id, value = hope_value[face] or 3 } end
    end
    table.sort(ranked, function(a, b) return a.value == b.value and a.id < b.id or a.value > b.value end)
    local limit = view.resources[symbol]
    if symbol == "resistance" and view.player == view.frodo_owner and view.hope >= 4 then
      limit = math.max(0, limit - 5)
    end
    local selected = {}
    for i = 1, math.min(limit, #ranked) do selected[i] = ranked[i].id end
    return { button = "commit", selected = selected }, "Opłacono pominięcie najgroźniejszych kości zadania"
  elseif title:find("^Prevent hope loss%?") then
    return { button = "commit", counts = { p = prompt.options[1].max } }, "Zapobieżono utracie nadziei przy zadaniu"
  elseif prompt.ability == "Sam's Aid" and prompt.search_losses and planning_crossing(view) then
    local departure = planning.forward_haven_crossing(view, view.positions[frodo])
    if departure and view.resources.friendship >= departure.toll then
      local available = (prompt.options[1] or {}).max or 0
      local spend = math.min(available, view.resources.friendship - departure.toll)
      if spend < available and view.hope - (prompt.search_losses - spend) >= departure.min_hope then
        return { button = "commit", counts = { friendship = spend } }, "Zachowano Przyjaźń na dalszą przeprawę"
      end
    end
  elseif prompt.ability == "Put on the Ring" and prompt.buttons.cancel then
    if (horizon or mordor_final) and not prompt.final_search and context.travel and context.travel.search then
      local use = context.travel.search == "ring"
      return { button = use and "commit" or "cancel" }, "Wybór wynikający z planu poszukiwań do końca tury"
    end
    local without = tonumber(prompt.buttons.commit:match("%d+"))
    local with = tonumber(prompt.buttons.cancel:match("%d+"))
    local site = view.map[view.positions[frodo]]
    if without and with and view.hope > 1 then
      if mordor_final and prompt.final_search then
        local use = planning.prefer_final_ring(site, with, without, view.hope, view.resources.friendship)
        return { button = use and "commit" or "cancel" }, "Porównano oba rzuty finałowe i pozostałą nadzieję"
      end
      local p = site.status == "haven" and 1 / 3 or 1 / 2
      local threshold = view.hope + view.resources.friendship
      local eye_cost = view.eye == site.region and 0 or .6
      local before = chance_of_loss(with, p, threshold)
      local after = chance_of_loss(without, p, threshold - 1)
      if before - after > .01 or after <= before and (with - without) * p > 1 + eye_cost then
        return { button = "commit" }, "Oszacowano mniejsze ryzyko po założeniu Pierścienia"
      end
    end
    return { button = "cancel" }, "Zachowano nadzieję przed poszukiwaniami"
  elseif title:find("^Ranger of the North: reroll") then
    local exposed = view.map[view.positions[frodo]].status ~= "haven"
    for _, option in ipairs(prompt.options) do
      if option.label:find(": Weary", 1, true) or exposed and option.label:find(": Exposed", 1, true) then
        return choose(option.id), "Darmowy przerzut kości odbierającej nadzieję"
      end
    end
  elseif title == "Frodo is travelling" then
    local dice, stealth
    for _, option in ipairs(prompt.options) do
      if option.id == "search" then dice = tonumber((option.detail or ""):match("^%d+")) end
      if option.id == "stealth" then stealth = true end
    end
    if dice ~= nil then
      if final_preparation.early_stealth and dice == 0 then
        return choose("search"), "Na polu docelowym wypada zero kości poszukiwania. Zachowano Ostrożność"
      end
      if (horizon or mordor_final) and context.travel and context.travel.search then
        local use = stealth and context.travel.search == "stealth"
        return choose(use and "stealth" or "search"), "Ostrożność przydzielona w planie dojścia do finału"
      end
      local dest = context.travel and context.travel.dest or view.positions[frodo]
      local shield = view.map[dest].status == "haven"
      local payment = {}
      for _, link in ipairs(view.map[view.positions[frodo]].paths) do
        if dest == link.to then payment = link.symbols end
      end
      local cost = payment.stealth or 0
      if stealth and dice > 0 and planning_crossing(view) then
        local onward = planning.forward_haven_crossing(view, dest)
        if onward then
          local assessment = planning.crossing_entry(view, dest, onward, { stealth = cost })
          if assessment.use_stealth then
            return choose("stealth"), "Ostrożność przy wejściu chroni Przyjaźń potrzebną na przeprawę"
          end
        end
      end
      local kept = math.max(0, view.inventories[view.frodo_owner].resources.stealth - cost)
      local needed = planning.stealth_to_mordor(view, dest) or 3
      local danger = route_guard and context.travel and planning.travel_risk(view, dest, { stealth = cost })
      if final_preparation.early_stealth and context.travel and stealth and dice > 0 and not view.all_before_ring then
        local risk = planning.travel_risk(view, dest, payment, dice)
        local rules = final_preparation.search_rules
        if needs_stealth(view, risk) or dice >= (rules and rules.spend_from_dice or 3) and kept >= needed
            and risk.loss >= (rules and rules.expected_loss or .65) then
          return choose("stealth"), "Wydano Ostrożność przed finałem, aby uniknąć ryzykownego poszukiwania"
        end
      end
      if stealth and dice > 0 and (view.hope <= 2 or kept > needed and dice >= (shield and 2 or 1)
          or dice >= 5 and view.hope <= 4 or danger and danger.death >= .20) then
        return choose("stealth"), "Ostrożność oszczędza większe ryzyko poszukiwań"
      end
      return choose("search"), "Zachowano Ostrożność na groźniejsze poszukiwania"
    end
  elseif title == "Lembas: which character gets 2 more actions?" then
    local best, score
    for _, option in ipairs(prompt.options) do
      local choices, distance = approach(view, option.id, function(site)
        return planning.costs(view, site, option.id, view.resources, true)
      end, {})
      for _, aim in ipairs(choices) do
        local priority = aim.score - 8 * (distance[aim.site] or math.huge)
        if not best or priority > score then best, score = option.id, priority end
      end
    end
    if best then return choose(best), "Dodatkowe akcje dla bohatera blisko celu" end
  elseif title == "Sure Shot: pick a target" then
    local dest = shooting(view) or context.shoot
    for _, option in ipairs(prompt.options) do
      if option.id == dest then return choose(option.id), "Cel wspiera zadanie Legolasa lub obronę przystani" end
    end
  end
  if title:find("^Prepare at") and prompt.kind == "choose" and context.preparing_frodo then
    local region = view.map[view.positions[frodo]].region
    for _, option in ipairs(prompt.options) do
      if option.region == region and option.symbol ~= "resistance" and not option.detail then
        return choose(option.id), "Lokalna karta uruchamia Wsparcie Elronda"
      end
    end
  end
end

return Adaptive
end
