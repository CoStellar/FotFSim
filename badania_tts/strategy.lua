-- Strategy consumes offered moves and a public view. Rule adjudication stays in the mod.
return function(goals, defence, experiment, tactics, planning)
local Strategy = {}
local blessing, saruman, challenge = "blessing_of_the_elves", "saruman_staff_broken", "challenge_sauron"
local frodo, merry, rivendell, ithilien = "frodo_sam", "merry_pippin", "rivendell", "north_ithilien"

local function choose(id)
  return { button = "commit", selected = { id } }
end

local distances = {}
local function distance(view, goal)
  if distances[goal] then return distances[goal] end
  local visited, frontier, result = {}, { goal }, { [goal] = 0 }
  while #frontier > 0 do
    local pick = 1
    for i = 2, #frontier do
      if result[frontier[i]] < result[frontier[pick]] then pick = i end
    end
    local here = table.remove(frontier, pick)
    if not visited[here] then
      visited[here] = true
      for _, path in ipairs(view.map[here].paths) do
        local d = result[here] + 1 + .35 * path.cost
        if d < (result[path.to] or math.huge) then
          result[path.to] = d
          frontier[#frontier + 1] = path.to
        end
      end
    end
  end
  distances[goal] = result
  return result
end

local function risk(view, site)
  local place = view.map[site]
  return math.min(7, place.shadow + (view.nazgul[place.region] or 0))
end

local function supply_goal(view, from, army, need)
  local delivery = distance(view, ithilien)
  local nearest, best = nil, math.huge
  local outward = distance(view, from)
  for _, loc in ipairs(view.locations) do
    local place = view.map[loc]
    if loc ~= ithilien and (place[army] > 0 or place.muster == army) then
      local score = outward[loc] + delivery[loc] * .6 + math.max(0, need - place[army]) * .8
        + place.shadow * 1.5
      if score < best then nearest, best = loc, score end
    end
  end
  return nearest
end

local function plan(view, id)
  local site = view.positions[id]
  if not view.done[blessing] and (id == frodo or id == merry or id == "arwen") and site ~= rivendell then
    return rivendell, 85, nil, nil, blessing
  end
  if id == frodo then
    if not view.done[blessing] then return nil end
    if goals.final_unlocked(view.done) then return "mount_doom", 80, nil, nil, "destroy_the_one_ring" end
    if view.eye == view.map[site].region or risk(view, site) >= 2 then
      return "safe", 64
    end
    if experiment.early_frodo and view.hope >= 4 and view.resources.resistance >= 2 then
      return "minas_tirith", 58, nil, nil, "destroy_the_one_ring"
    end
    return nil
  end

  if not view.done[saruman] and (id == "eowyn"
      or (id == "aragorn" and (not experiment.split_roles or view.done[challenge]))) then
    local isengard = view.map.isengard
    if isengard.status ~= "haven" then
      if site ~= "isengard" and view.map[site].friendly == 0 and isengard.friendly == 0 then
        local near = distance(view, site)
        local goal, best = nil, math.huge
        for _, loc in ipairs(view.locations) do
          local place = view.map[loc]
          if place.region == "rohan" and place.friendly > 0 and near[loc] < best then
            goal, best = loc, near[loc]
          end
        end
        if goal then return goal, 76, nil, nil, saruman end
      end
      return "isengard", 74, nil, nil, saruman
    end
    local near = distance(view, site)
    local goal, best = nil, math.huge
    for _, loc in ipairs(view.locations) do
      local place = view.map[loc]
      if place.region == "rohan" and (place.shadow > 0 or place.status == "stronghold")
          and near[loc] < best then
        goal, best = loc, near[loc]
      end
    end
    if goal then return goal, 75, nil, nil, saruman end
  end

  if not view.done[challenge] then
    local army = ({ arwen = "elf", eowyn = "rohirrim", aragorn = "gondor", legolas = "elf" })[id]
    if id == "legolas" and view.map[ithilien].elf >= 2 then army = "gondor" end
    if army then
      local need = goals.missing_troops(view.map[ithilien])[army]
      if need > 0 then
        if view.map[site][army] >= need or (site ~= ithilien and view.map[site][army] > 0
            and view.map[site].muster ~= army) then
          return ithilien, 56, army, need, challenge
        end
        local goal = supply_goal(view, site, army, need)
        if goal then return goal, 54, army, need, challenge end
      end
    end
  end
end

local function turn(view, prompt, context, trace)
  local best = { score = 0, id = "end" }
  local standard = best
  local plans, routes, scores = {}, {}, {}
  local function offer(option, score, reason, dest, army, need, defensive, task)
    local candidate = { id = option.id, score = score, reason = reason, dest = dest, army = army, need = need, task = task }
    if score > best.score then best = candidate end
    if not defensive and score > standard.score then standard = candidate end
    if trace and (not scores[option.id] or score > scores[option.id].score) then
      scores[option.id] = { id = option.id, score = score, rationale = reason, destination = dest, task = task }
    end
  end
  for _, option in ipairs(prompt.options) do
    local action, id = option.id:match("^(%w+):([%w_]+)")
    if action then
      local site = view.positions[id]
      local place = view.map[site]
      if not plans[id] then
        routes[id] = planning and planning.plan(view, id, goals, experiment.logistics) or nil
        local route = routes[id]
        plans[id] = route and {route.goal, route.score, route.army, route.count, route.task} or {plan(view, id)}
      end
      local goal, score, army, need, task = table.unpack(plans[id], 1, 5)
      if action == "objective" then
        offer(option, 120, "Dostępna akcja zadania", nil, nil, nil, false, option.id:match("^[^:]+:[^:]+:(.+)$"))
      elseif action == "fellowship" and planning then
        local exchange = tactics.exchange(view, prompt.exchanges[id])
        if exchange then
          offer(option, exchange.score, exchange.reason, nil, nil, nil, false, exchange.task)
          if best.id == option.id then best.exchange = exchange end
        end
      elseif action == "capture" and (site == "isengard" or place.region == "rohan" or place.base_haven) then
        if not (experiment.eowyn_capture and site == "isengard" and id ~= "eowyn") then
          offer(option, 99, "Zdobycie twierdzy i odzyskanie nadziei", nil, nil, nil, false,
                not view.done[saruman] and (site == "isengard" or place.region == "rohan") and saruman or nil)
        end
      elseif action == "attack" then
        if site == goal or place.region == "rohan" or place.base_haven or place.friendly >= 2 then
          offer(option, site == goal and 95 or 67, "Usunięcie oddziałów cienia", nil, nil, nil, false,
                task == saruman and (site == goal or place.region == "rohan") and saruman or nil)
        end
        if defence then
          local score, haven, benefit = defence.attack(view, site)
          if score then
            offer(option, score, ("Obrona przystani %s: oszacowane ryzyko w tej bitwie mniejsze o %.0f pkt proc.")
              :format(haven, benefit * 100), nil, nil, nil, true)
          end
        end
      elseif option.label == "Give Us a Song!" and view.hope <= 6 then
        offer(option, view.hope <= 3 and 112 or (view.done[blessing] and 79 or 15), "Pieśń przy Frodzie przywraca nadzieję")
      elseif option.label == "Loyal Friend" then
        local for_blessing = not view.done[blessing] and site == rivendell and view.resources.friendship < 3
        offer(option, for_blessing and 98 or 65, "Żeton Przyjaźni dla zadań i ochrony Froda",
              nil, nil, nil, false, for_blessing and blessing or nil)
      elseif option.label == "Walk Silently" and view.resources.stealth < 3 then
        local opening = not view.done[blessing] and view.positions[frodo] == "the_shire"
          and view.resources.stealth < 2
        offer(option, opening and 103 or 51, "Żeton Ostrożności na podróże Froda",
              nil, nil, nil, false, opening and blessing or nil)
      elseif action == "prepare" and id == frodo and not view.done[blessing] and site == rivendell
          and view.resources.friendship < 3 and view.support_cards[place.region] then
        offer(option, 97, "Przygotowania Froda w Rivendell dla Wsparcia Elronda",
              nil, nil, nil, false, blessing)
      elseif action == "muster" and routes[id] and routes[id].muster then
        offer(option, score + 2, "Uzupełnienie zaplanowanego transportu", nil, nil, nil, false, task)
      elseif action == "muster" and place.friendly < 3 and (site == goal or place.region == "rohan") then
        local strength = (army and place[army] < need and place.muster == army) and 89 or 61
        if place.region == "rohan" and id == "eowyn" and not view.done[saruman] then strength = 88 end
        if view.resources.friendship <= 3 and not view.done[blessing] and not option.label:find("free", 1, true) then strength = 0 end
        local muster_task
        if task == saruman and place.region == "rohan" then muster_task = saruman end
        if task == challenge and army == place.muster and place[army] < need then muster_task = challenge end
        offer(option, strength, "Wezwanie oddziałów potrzebnych w zadaniu", nil, nil, nil, false, muster_task)
      elseif action == "travel" and routes[id] and site ~= goal then
        local dest = planning.travel(view, id, goal, prompt.travel_to[id] or {}, prompt.travel_cost[id] or {})
        if dest then
          offer(option, score, "Pierwszy krok trasy do " .. goal, dest, army, need, false, task)
        end
      elseif action == "travel" and goal and site ~= goal then
        local dist = goal ~= "safe" and distance(view, goal) or nil
        local safe = risk(view, site) + (view.eye == place.region and 2 or 0)
        for _, dest in ipairs(prompt.travel_to[id] or {}) do
          local target = view.map[dest]
          local cost = (prompt.travel_cost[id] or {})[dest] or {}
          local cost_total = 0
          for _, amount in pairs(cost) do cost_total = cost_total + amount end
          local threat = risk(view, dest) + (view.eye == target.region and 2 or 0)
          if goal == "safe" and threat < safe then
            offer(option, score + (safe - threat) * 2 - cost_total, "Odsunięcie Froda od Oka i Nazgûli", dest)
          elseif dist and dist[dest] < dist[site] then
            local penalty = (id == frodo and threat * 2 or 0) + cost_total * 2
            if experiment.early_frodo and id == frodo and goal == "minas_tirith" and threat >= 3 then
              penalty = penalty + 55
            end
            offer(option, score + (dist[site] - dist[dest]) * 2 - penalty,
                  "Podróż w kierunku " .. goal, dest, army, need, false, task)
          end
        end
      end
    end
  end
  context.travel = best.dest and best or nil
  context.exchange = best.exchange
  context.preparing_frodo = best.id == "prepare:frodo_sam"
  local answer = choose(best.id)
  answer.dest = best.dest
  local evaluation
  if trace then
    local ranked = {}
    for _, candidate in pairs(scores) do ranked[#ranked + 1] = candidate end
    table.sort(ranked, function(a, b)
      return a.score == b.score and a.id < b.id or a.score > b.score
    end)
    local targets = {}
    for character, plan in pairs(plans) do
      if plan[1] then targets[character] = { location = plan[1], army = plan[3], troop_need = plan[4] } end
    end
    evaluation = { chosen_score = best.score, candidates = ranked, targets = targets,
      standard_action = defence and standard.id or nil, task = best.task }
  end
  return answer, best.reason or "Zakończenie zwykłych akcji", evaluation, best.id ~= standard.id, best.task
end

function Strategy.answer(view, prompt, context, trace)
  if prompt.private then return nil end
  if prompt.kind == "turn" then return turn(view, prompt, context, trace) end
  local title = prompt.title or ""
  if tactics then
    local answer, reason = tactics.answer(view, prompt, context)
    if answer then return answer, reason end
  end
  if prompt.window then
    for i, item in ipairs(prompt.items or {}) do
      if (item == "the_council_of_elrond" and not view.done[blessing])
          or (item == "entmoot" and not view.done[saruman])
          or (item == "orc_infighting" and view.map.isengard.shadow > 0)
          or (item == "tom_bombadil" and view.hope < 8)
          or (item == "lembas" and prompt.window == "end_actions" and view.active == view.player) then
        return choose("play" .. i), "Zdarzenie wspierające bieżący cel"
      end
    end
  elseif title == "The Council of Elrond: who goes to Rivendell?" then
    local answer = { button = "commit", selected = {} }
    for _, option in ipairs(prompt.options) do
      if option.id == frodo or option.id == merry then
        answer.selected[#answer.selected + 1] = option.id
      end
    end
    return answer, "Narada gromadzi bohaterów do Błogosławieństwa"
  elseif title == "Entmoot: move them?" then
    for _, option in ipairs(prompt.options) do
      if option.id == "isengard" then return choose("isengard"), "Oddziały do zdobycia Isengardu" end
    end
  elseif title == "Orc Infighting: where?" then
    for _, option in ipairs(prompt.options) do
      if option.id == "isengard" then return choose("isengard"), "Usunięcie oddziałów cienia z Isengardu" end
    end
  elseif title == "Show Valor?" and view.battle_location == "isengard" and not view.done[saruman] then
    local amount = math.max(0, math.min((prompt.options[1] or {}).max or 0, view.resources.valor - 3))
    return { button = "commit", counts = { valor = amount } }, "Rezerwa trzech Waleczności na zdobycie Isengardu"
  elseif title:find("^Bring anyone along") and context.travel then
    local move, counts = context.travel, {}
    local mover = move.id:match("^travel:(.+)")
    local source = view.map[view.positions[mover]]
    local reserve = source.status == "haven" and (not move.army or source.shadow > 0) and 1 or 0
    local remaining = math.min(math.max(0, source.friendly - reserve), move.troop_limit or math.huge)
    for _, option in ipairs(prompt.options) do
      local kind, id = option.id:match("^(%w+):(.+)")
      if kind == "troop" then
        local available = math.min(option.max, remaining)
        if move.army == id then
          counts[option.id] = math.min(move.need, available)
        elseif not move.army and (move.escort or (not view.missions and (view.map[move.dest].region == "rohan" or move.dest == "isengard"))) then
          counts[option.id] = available
        end
        remaining = remaining - (counts[option.id] or 0)
      end
      if kind == "char" and id == move.companion then counts[option.id] = 1 end
      if kind == "char" and view.done[blessing] == false and (mover == frodo or mover == merry)
          and (id == frodo or id == merry) then counts[option.id] = 1 end
    end
    local reason = move.escort_frodo and counts["char:" .. frodo] == 1
      and "Frodo dołącza do bezpiecznej podróży innego bohatera"
      or "Wspólna podróż lub przewóz oddziałów"
    return { button = "commit", counts = counts }, reason
  elseif title == "Frodo is travelling" then
    for _, option in ipairs(prompt.options) do
      if option.id == "search" and option.detail == "0 dice" then
        return choose("search"), "Bez kości poszukiwania. Oszczędzono Ostrożność"
      end
    end
  elseif prompt.ability == "Sam's Aid" then
    local available = (prompt.options[1] or {}).max or 0
    local keep = (view.done[blessing] == false and view.hope >= 4) and 3 or 0
    local use = math.max(0, math.min(available, view.resources.friendship - keep))
    return { button = "commit", counts = { friendship = use } }, "Pomoc Sama chroni nadzieję"
  elseif prompt.ability == "Put on the Ring" and prompt.buttons.cancel then
    if view.hope <= 2 or view.eye ~= view.map[view.positions[frodo]].region then
      return { button = "cancel" }, "Zachowanie nadziei i unikanie Oka przy Frodzie"
    end
  end
end

return Strategy
end
