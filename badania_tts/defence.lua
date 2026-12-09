-- Compare attacks using only visible troops, characters and printed march paths.
-- This is a tactical estimate for one battle, before optional reactions.
local Defence = {}

local function present(view, id, site)
  return view.positions[id] == site
end

local function outcomes(view, site, dice, callback)
  local place = view.map[site]
  local nazgul = view.nazgul[place.region] or 0
  local aragorn = present(view, "aragorn", site)
  local eowyn = present(view, "eowyn", site)
  local haven = place.status == "haven"
  local function roll(left, shadow_losses, friendly_losses, recalled, weight)
    if left == 0 then return callback(shadow_losses, friendly_losses, weight) end
    roll(left - 1, shadow_losses + (aragorn and 2 or 1), friendly_losses, recalled, weight / 3)
    roll(left - 1, shadow_losses + 1, friendly_losses + 1, recalled, weight / 3)
    roll(left - 1, shadow_losses, friendly_losses + (haven and 0 or 1), recalled, weight / 6)
    local loss = nazgul > recalled and not eowyn and 2 or 0
    local next_recalled = nazgul > recalled and eowyn and recalled + 1 or recalled
    roll(left - 1, shadow_losses, friendly_losses + loss, next_recalled, weight / 6)
  end
  roll(dice, 0, 0, 0, 1)
end

local function risk(view, site, enemies, defenders)
  if enemies <= 0 then return 0 end
  if defenders <= 0 then return 1 end
  local chance = 0
  outcomes(view, site, math.min(3, enemies), function(enemy_loss, friendly_loss, weight)
    if enemy_loss < enemies and friendly_loss >= defenders then chance = chance + weight end
  end)
  return chance
end

-- A wave is one visible group following a directed march path. Groups on
-- alternative routes are evaluated separately, and another haven can stop a wave.
function Defence.march_weights(lines, cards)
  local weights = {}
  for _, card in ipairs(cards) do
    local line = card.advance and lines[card.advance]
    for i = 2, line and #line.route or 1 do
      local from, to = line.route[i-1], line.route[i]
      weights[to] = weights[to] or {}
      weights[to][from] = (weights[to][from] or 0) + 1
    end
  end
  return weights
end

function Defence.forecast(view, range, include_route)
  local threats = {}
  local frequencies = view.march_weights
  for _, haven in ipairs(view.locations) do
    local place = view.map[haven]
    if place.status == "haven" then
      local queue, steps, arrivals = { haven }, { [haven] = 0 }, { [haven] = 0 }
      local onward = include_route and {}
      local worst
      while #queue > 0 do
        local best = 1
        if frequencies then
          for i = 2, #queue do
            if arrivals[queue[i]] < arrivals[queue[best]] then best = i end
          end
        end
        local site = table.remove(queue, best)
        local field = view.map[site]
        local distance = steps[site]
        local enemies = place.shadow + (site == haven and 0 or field.shadow)
        if field.shadow > 0 then
          local danger = risk(view, haven, enemies, place.friendly)
          local discount = frequencies and (1 + arrivals[site] * .55)^2 or (1 + distance * .55)
          local severity = danger / discount
          if severity >= (frequencies and .012 or .05) and (not worst or severity > worst.severity) then
            local count = place.friendly
            while count < 4 and risk(view, haven, enemies, count) > .12 do count = count + 1 end
            if count > place.friendly then
              worst = { haven = haven, source = site, steps = distance, enemies = enemies, risk = danger,
                severity = severity, needed = count - place.friendly, arrival_cost = arrivals[site] }
            end
          end
        end
        if distance < range and (site == haven or field.status ~= "haven" or field.friendly == 0) then
          for _, origin in ipairs(view.march_from[site] or {}) do
            local edge = frequencies and (frequencies[site] or {})[origin]
            local arrival = arrivals[site] + (edge and 4 / edge or 1)
            if not arrivals[origin] or arrival < arrivals[origin] - 1e-10 then
              if not arrivals[origin] then queue[#queue + 1] = origin end
              steps[origin] = distance + 1
              arrivals[origin] = arrival
              if onward then onward[origin] = site end
            end
          end
        end
      end
      if worst then
        if onward then
          worst.path = { worst.source }
          while onward[worst.path[#worst.path]] do
            worst.path[#worst.path + 1] = onward[worst.path[#worst.path]]
          end
        end
        threats[#threats + 1] = worst
      end
    end
  end
  table.sort(threats, function(a, b)
    return a.severity == b.severity and a.haven < b.haven or a.severity > b.severity
  end)
  return threats
end

function Defence.attack(view, site)
  local field = view.map[site]
  if field.shadow == 0 or field.friendly == 0 then return nil end
  local havens = {}
  if field.status == "haven" then havens[site] = true end
  for _, dest in ipairs(view.march_next[site] or {}) do
    if view.map[dest].status == "haven" then havens[dest] = true end
  end

  local settings = view.defence_settings
  local losses, recovery, local_harm = 0, 0, 0
  if settings then
    local missing = math.max(0, settings.reserve_target - view.troop_supply.shadow)
    outcomes(view, site, math.min(3, field.friendly), function(enemy_loss, friendly_loss, weight)
      if settings.reserve_weight > 0 then recovery = recovery + math.min(missing, field.shadow, enemy_loss) * weight end
      losses = losses + math.min(field.friendly, friendly_loss) * weight
    end)
  end

  local target, best, benefit
  for _, dest in ipairs(view.locations) do
    if havens[dest] then
      local haven = view.map[dest]
      local incoming = site ~= dest
      local before = risk(view, dest, haven.shadow + (incoming and field.shadow or 0), haven.friendly)
      if before >= 1 / 12 or settings and not incoming then
        local after = 0
        outcomes(view, site, math.min(3, field.friendly), function(enemy_loss, friendly_loss, weight)
          local survivors = math.max(0, field.shadow - enemy_loss)
          local enemies = incoming and (haven.shadow + survivors) or survivors
          local defenders = incoming and haven.friendly or math.max(0, haven.friendly - friendly_loss)
          after = after + weight * risk(view, dest, enemies, defenders)
        end)
        local saved = before - after
        if site == dest then local_harm = math.max(0, -saved) end
        if before >= 1 / 12 and saved >= 1 / 20 then
          local score = 80 + 45 * saved
          if not best or score > best then target, best, benefit = dest, score, saved end
        end
      end
    end
  end
  if settings and (benefit or recovery > 0) then
    local saved = (benefit or 0) - local_harm
    return 74 + 45 * saved + settings.reserve_weight * recovery - 8 * losses, target, saved, recovery
  end
  return best, target, benefit
end

function Defence.muster(view, site, added)
  local haven = view.map[site]
  if haven.status ~= "haven" or added <= 0 then return nil end
  local incoming = 0
  for _, origin in ipairs(view.march_from[site] or {}) do
    incoming = math.max(incoming, view.map[origin].shadow)
  end
  local enemies = haven.shadow + incoming
  local before = risk(view, site, enemies, haven.friendly)
  local saved = before - risk(view, site, enemies, haven.friendly + added)
  if before >= 1 / 12 and saved >= 1 / 20 then
    return 80 + 45 * saved, site, saved
  end
end

return Defence
