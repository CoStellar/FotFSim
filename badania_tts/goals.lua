-- Public progress measures for the first scenario. Engine-owned rules and
-- offered actions remain the authority for whether an objective may resolve.
local Goals = {}

local needs = { rohirrim = 2, elf = 2, gondor = 3 }
local locations = { blessing_of_the_elves = "rivendell", saruman_staff_broken = "isengard",
  challenge_sauron = "north_ithilien", destroy_the_one_ring = "mount_doom" }

function Goals.missing_troops(place)
  local missing = {}
  for army, quantity in pairs(needs) do missing[army] = math.max(0, quantity - place[army]) end
  return missing
end

function Goals.final_unlocked(done)
  return done.blessing_of_the_elves and done.saruman_staff_broken and done.challenge_sauron
end

local distances = {}
local function distance_from(state, origin)
  if distances[origin] then return distances[origin] end
  local dist, queue = { [origin] = 0 }, { origin }
  local index = 1
  while queue[index] do
    local here = queue[index]
    for _, link in ipairs(state.map[here].paths) do
      if not dist[link.to] then
        dist[link.to] = dist[here] + 1
        queue[#queue + 1] = link.to
      end
    end
    index = index + 1
  end
  distances[origin] = dist
  return dist
end

local function shortest_route(state, origin, destination)
  local distance = distance_from(state, destination)
  local memo = { [destination] = { locations = { destination }, symbols = {}, cost = 0 } }
  local function from(site)
    if memo[site] then return memo[site] end
    local best, next_link
    for _, link in ipairs(state.map[site].paths) do
      if distance[link.to] == distance[site] - 1 then
        local onward = from(link.to)
        if not best or onward.cost + link.cost < best.cost + next_link.cost then
          best, next_link = onward, link
        end
      end
    end
    local route = { locations = { site }, symbols = {}, cost = best.cost + next_link.cost }
    for _, loc in ipairs(best.locations) do route.locations[#route.locations + 1] = loc end
    for symbol, count in pairs(best.symbols) do route.symbols[symbol] = count end
    for symbol, count in pairs(next_link.symbols) do
      route.symbols[symbol] = (route.symbols[symbol] or 0) + count
    end
    memo[site] = route
    return route
  end
  return from(origin)
end

local function people_at(state, site)
  local people = {}
  for id, place in pairs(state.positions) do if place == site then people[#people + 1] = id end end
  table.sort(people)
  return people
end

function Goals.report(state)
  local rows = {}
  for id, loc in pairs(locations) do
    local hero_hops = {}
    for who, site in pairs(state.positions) do hero_hops[who] = distance_from(state, site)[loc] end
    rows[id] = { done = state.done[id], location = loc, travel_hops = hero_hops }
  end

  local blessing = rows.blessing_of_the_elves
  blessing.finish_actions = blessing.done and 0 or 1
  blessing.characters = people_at(state, "rivendell")
  blessing.characters_missing = math.max(0, 2 - #blessing.characters)
  blessing.friendship_cost = 3
  blessing.friendship_missing = {}

  local staff = rows.saruman_staff_broken
  staff.isengard_is_haven = state.map.isengard.status == "haven"
  staff.isengard_shadow = state.map.isengard.shadow
  staff.isengard_allies = state.map.isengard.friendly
  staff.capture_actions = staff.isengard_is_haven and 0 or 1
  staff.capture_valor = staff.capture_actions * 3
  staff.capture_valor_missing = {}
  staff.rohan_obstacles = {}
  for loc, place in pairs(state.map) do
    if place.region == "rohan" and (place.shadow > 0 or place.status == "stronghold") then
      staff.rohan_obstacles[loc] = { shadow = place.shadow, stronghold = place.status == "stronghold" }
    end
  end

  for player, resources in pairs(state.resources_by_player) do
    blessing.friendship_missing[player] = math.max(0, blessing.friendship_cost - resources.friendship)
    staff.capture_valor_missing[player] = math.max(0, staff.capture_valor - resources.valor)
  end

  local challenge = rows.challenge_sauron
  challenge.finish_actions = challenge.done and 0 or 1
  challenge.characters = people_at(state, "north_ithilien")
  challenge.required_troops = needs
  challenge.missing_troops = Goals.missing_troops(state.map.north_ithilien)
  challenge.present_troops = {}
  challenge.sources = {}
  local from_target = distance_from(state, "north_ithilien")
  for army in pairs(needs) do
    challenge.present_troops[army] = state.map.north_ithilien[army]
    local quantity, sources = challenge.missing_troops[army], {}
    challenge.sources[army] = sources
    if quantity > 0 then
      for site, place in pairs(state.map) do
        if site ~= "north_ithilien" and (place[army] > 0 or place.muster == army) then
          sources[#sources + 1] = {
            location = site, troops = place[army], can_muster = place.muster == army,
            transport_hops = from_target[site], shortfall = math.max(0, quantity - place[army]),
          }
        end
      end
      table.sort(sources, function(a, b)
        return a.transport_hops == b.transport_hops and a.location < b.location
          or a.transport_hops < b.transport_hops
      end)
    end
  end

  local ring = rows.destroy_the_one_ring
  ring.finish_actions = ring.done and 0 or 1
  ring.frodo_owner = state.owners.frodo_sam
  ring.frodo_location = state.positions.frodo_sam
  ring.preconditions_met = state.all_before_ring
  local resources = state.resources_by_player[ring.frodo_owner]
  ring.nominal_shortest_route = shortest_route(state, ring.frodo_location, "mount_doom")
  ring.resistance_cost = 5
  ring.resistance_owned = resources.resistance
  ring.resistance_missing = math.max(0, ring.resistance_cost - resources.resistance)
  ring.search_dice_if_at_mount_doom = math.min(7, state.map.mount_doom.shadow
    + (state.nazgul[state.map.mount_doom.region] or 0) + (state.hope_max - state.hope))
  return rows
end

return Goals
