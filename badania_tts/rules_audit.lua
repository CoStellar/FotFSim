-- Deterministic fixtures for cross-engine comparison using the Workshop rules.
local source = assert(io.open(arg[1], "rb"))
local script = source:read("*a")
source:close()
local boundary = assert(script:find("\n----#include table/host\n", 1, true))
assert(load(script:sub(1, boundary), "@workshop-engine"))()
Graph.build()

local function battle(attackers, defenders, nazgul)
  local fallen, wiped, both, total = 0, 0, 0, 0
  local location = "rivendell"
  local region = Data.regionOf(location)
  local results = {}
  local function roll(n)
    if n > 0 then
      for face = 1, 6 do
        results[n] = Data.diceResult("battle", face)
        roll(n - 1)
      end
      return
    end
    local game = { troops = { [location] = { elf = defenders, shadow = attackers } },
      status = {}, nazgul = { [region] = nazgul and 1 or 0 }, supply = {}, hope = 8 }
    local tally = Battle.tally(game, location, results)
    Battle.apply(game, location, tally, { elf = tally.friendlyLoss })
    local no_defenders = State.friendlyAt(game, location) == 0
    local no_attackers = State.troops(game, location, "shadow") == 0
    if no_defenders then wiped = wiped + 1 end
    if no_defenders and no_attackers then both = both + 1 end
    fallen = fallen + #Havens.check(game)
    total = total + 1
  end
  roll(math.min(attackers, 3))
  return fallen, total, wiped, both
end

for nazgul = 0, 1 do
  for defenders = 1, 4 do
    for attackers = 1, 4 do
      local fallen, total, wiped, both = battle(attackers, defenders, nazgul == 1)
      print(table.concat({"battle", nazgul, defenders, attackers, fallen, total, wiped, both}, "\t"))
    end
  end
end

local function dominates(a, b)
  for i = 1, #a do if a[i] > b[i] then return false end end
  return true
end

local function keep(frontier, candidate)
  for _, current in ipairs(frontier) do
    if dominates(current, candidate) then return false end
  end
  for i = #frontier, 1, -1 do
    if dominates(candidate, frontier[i]) then table.remove(frontier, i) end
  end
  frontier[#frontier + 1] = candidate
  return true
end

local symbols = { "stealth", "friendship", "resistance", "valor" }
local function paths(origin, destination, only_stealth)
  local initial = { 0, 0, 0, 0, 0, site = origin }
  local fronts, queue = { [origin] = { initial } }, { initial }
  local index = 1
  while queue[index] do
    local prev = queue[index]
    index = index + 1
    if U.contains(fronts[prev.site], prev) and prev.site ~= destination then
      for _, site in ipairs(Graph.neighbours(prev.site)) do
        local cost = Graph.edge(prev.site, site).cost or {}
        if not only_stealth or ((cost.friendship or 0) + (cost.resistance or 0) + (cost.valor or 0) == 0) then
          local candidate = { prev[1] + 1, site = site }
          for i, symbol in ipairs(symbols) do candidate[i + 1] = prev[i + 1] + (cost[symbol] or 0) end
          fronts[site] = fronts[site] or {}
          if keep(fronts[site], candidate) then queue[#queue + 1] = candidate end
        end
      end
    end
  end
  local result = fronts[destination]
  table.sort(result, function(a, b)
    for i = 1, #a do if a[i] ~= b[i] then return a[i] < b[i] end end
    return false
  end)
  return result
end

for _, kind in ipairs({"stealth_only", "any_symbol"}) do
  for _, route in ipairs(paths("rivendell", "mount_doom", kind == "stealth_only")) do
    print(table.concat({"route", kind, table.unpack(route)}, "\t"))
  end
end

local game = Setup.newGame({colours = {"Red", "White", "Blue"}, seed = 1,
  difficulty = "introductory", preset = "your_first_game"})
local counts = {event = 0, skies = 0}
local function count(card)
  local key = Data.symbolOfCard(card) or (Data.isSkies(card) and "skies" or "event")
  counts[key] = (counts[key] or 0) + 1
end
for _, card in ipairs(game.decks.player) do count(card) end
for _, colour in ipairs(game.players.order) do
  for _, card in ipairs(game.players[colour].hand) do count(card) end
end
for _, key in ipairs({"friendship", "valor", "stealth", "resistance", "event", "skies"}) do
  print(table.concat({"deck", key, counts[key]}, "\t"))
end
print(table.concat({"deck", "after_dealing", #game.decks.player}, "\t"))

if arg[2] then dofile(arg[2]) end
