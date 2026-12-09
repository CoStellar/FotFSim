-- Optional reactions use public cards and offered answers.
local Tactics = {}
local blessing, saruman = "blessing_of_the_elves", "saruman_staff_broken"

local function choose(id)
  return { button = "commit", selected = { id } }
end

function Tactics.haven_pressure(view, site)
  local incoming = 0
  for _, origin in ipairs(view.march_from[site] or {}) do
    incoming = math.max(incoming, view.map[origin].shadow)
  end
  return incoming
end

local function reserve(view, player, symbol)
  local promised = view.reservations and view.reservations[player]
  if promised and promised[symbol] then return promised[symbol] end
  if symbol == "resistance" then
    return player == view.frodo_owner and 5 or 2
  elseif symbol == "valor" then
    return view.done[saruman] == false and view.map.isengard.status ~= "haven" and player ~= view.frodo_owner and 3 or 1
  elseif symbol == "friendship" then
    return view.done[blessing] == false and 3 or 1
  end
  return player == view.frodo_owner and 3 or 1
end

local event_value = {
  lembas = 2, the_council_of_elrond = 2.4, entmoot = 2.2, gifts_from_the_elves = 2,
  tom_bombadil = 1.8, orc_infighting = 1.6, elven_cloaks_and_rope = 1.7,
  the_red_arrow = 1, gwaihir_brings_news = 1, eagles = .7, conflicting_orders = 1,
}

local function item_cost(view, player, item, remaining)
  if item.event then return event_value[item.event] or .25 end
  local symbol = item.symbol
  if not symbol then return .2 end
  local keep = reserve(view, player, symbol)
  if remaining[symbol] <= keep then
    if symbol == "resistance" then return player == view.frodo_owner and 4 or 1.35 end
    if symbol == "valor" and keep == 3 then return 2 end
    if symbol == "friendship" and keep == 3 then return 2 end
    return 1.1
  end
  return symbol == "resistance" and .85 or .45
end

local function cheapest(view, player, source, count)
  local resources = {}
  for symbol, amount in pairs(view.inventories[player].resources) do resources[symbol] = amount end
  local items = {}
  for i, item in ipairs(source) do items[i] = item end
  local selected, cost = {}, 0
  for _ = 1, count do
    local best, cheapest_cost
    for i, item in ipairs(items) do
      local score = item_cost(view, player, item, resources) - (item.card and .05 or 0)
      if not best or score < cheapest_cost then best, cheapest_cost = i, score end
    end
    if not best then return nil, math.huge end
    local item = table.remove(items, best)
    selected[#selected + 1] = item.id
    cost = cost + cheapest_cost
    if item.symbol then resources[item.symbol] = resources[item.symbol] - 1 end
  end
  return selected, cost
end

local function troops_cost(view, site)
  local place = view.map[site]
  if place.status == "haven" then
    local threats = place.shadow + Tactics.haven_pressure(view, site)
    if place.friendly <= 1 and threats > 0 then return 3 end
    return threats > 0 and 1.1 or .25
  end
  if site == "isengard" or site == "north_ithilien" then return 2.5 end
  return .25 + (place.region == "rohan" and .4 or 0)
end

local function event_priority(view, id)
  if id == "the_council_of_elrond" and view.done[blessing] == false then return 100 end
  if id == "entmoot" and view.done[saruman] == false and view.map.isengard.status ~= "haven" then return 85 end
  if id == "gifts_from_the_elves" then return 90 end
  if id == "orc_infighting" and view.map.isengard.shadow > 0 and view.map.isengard.status ~= "haven" then return 72 end
  if id == "tom_bombadil" and view.hope <= 4 then return 80 end
  if id == "lembas" and view.active == view.player then return 75 end
  return 0
end

local function wheels(view, options)
  local weakest = 1.5
  for _, site in ipairs(view.locations) do
    if view.map[site].friendly > 0 then weakest = math.min(weakest, troops_cost(view, site)) end
  end
  local best, best_score
  for _, option in ipairs(options) do
    local player = option.id:match("^doubt:(.+)$")
    local score = option.id == "despair" and (view.hope <= 2 and 10 or 1.1) or (2 * weakest + .2)
    if player then
      local inv = view.inventories[player]
      local discard = {}
      for _, card in ipairs(inv.cards) do discard[#discard + 1] = card end
      for _, symbol in ipairs(view.symbols) do
        for _ = 1, inv.tokens[symbol] do discard[#discard + 1] = { symbol = symbol } end
      end
      local _, cost = cheapest(view, player, discard, 2)
      score = cost
    end
    if not best or score < best_score then best, best_score = option.id, score end
  end
  return choose(best), "Machinacje: wybrano najmniejszy oszacowany koszt"
end

function Tactics.resistance_spare(view, player)
  local purse = view.inventories[player].resources
  local keep = view.done.free_theodens_mind == false and purse.friendship >= 2 and 1 or 0
  return math.max(0, purse.resistance - keep)
end

function Tactics.exchange(view, exchanges, final_sync, only_resistance)
  local best
  for i, exchange in ipairs(exchanges or {}) do
    local giver, receiver = view.player, exchange.colour
    if exchange.mode == "take" then giver, receiver = receiver, giver end
    local before, after = view.inventories[giver].resources, view.inventories[receiver].resources
    for _, card in ipairs(exchange.cards) do
      local score, reason, task = 0
      if receiver == view.frodo_owner then
        if card.symbol == "resistance" and after.resistance < 5 and view.done[blessing] ~= false
            and (not final_sync or Tactics.resistance_spare(view, giver) > 0) then
          score = after.resistance == 4 and 80 or 68
          reason, task = "Drużyna przekazuje Odporność graczowi Froda", "destroy_the_one_ring"
        elseif card.symbol == "stealth" and view.stealth_needed and #view.missions <= 3
            and after.stealth < view.stealth_needed then
          score = after.stealth + 1 == view.stealth_needed and 78 or 66
          reason, task = "Drużyna przekazuje Ostrożność na ścieżki do Mordoru", "destroy_the_one_ring"
        elseif card.symbol == "friendship" and view.done[blessing] == false and after.friendship < 3 and before.friendship >= 2 then
          score, reason, task = 84, "Drużyna uzupełnia Przyjaźń do Błogosławieństwa", blessing
        end
      elseif card.symbol == "valor" and view.done[saruman] == false and view.map.isengard.status ~= "haven"
          and view.positions[exchange.with] == "isengard" and after.valor == 2 and before.valor ~= 3 then
        score, reason, task = 96, "Drużyna uzupełnia Waleczność do zdobycia Isengardu", saruman
      end
      if score > 0 and (not only_resistance or card.symbol == "resistance") and (not best or score > best.score) then
        best = { pair = "o" .. i, card = card.id, score = score, reason = reason, task = task }
      end
    end
  end
  return best
end

function Tactics.answer(view, prompt, context)
  local title = prompt.title or ""
  if context.exchange then
    local id = title:find("^Fellowship at") and context.exchange.pair
      or (title:find("^Give which card") or title:find("^Take which card")) and context.exchange.card
    if id then
      for _, option in ipairs(prompt.options) do
        if option.id == id then return choose(id), context.exchange.reason end
      end
    end
  end
  if prompt.window or title == "Hand limit: play an event?" then
    local best, score = nil, 0
    local offered = prompt.window and prompt.items or prompt.options
    for i, item in ipairs(offered or {}) do
      local id = prompt.window and item or item.event
      local priority = event_priority(view, id)
      if priority > score then
        best, score = prompt.window and ("play" .. i) or item.id, priority
      end
    end
    if best then return choose(best), "Zdarzenie dobrane do sytuacji Drużyny" end
    if not prompt.window then return { button = "cancel" }, "Zachowano zdarzenie na odpowiedni moment" end
    return choose("pass"), "Brak potrzebnego zdarzenia w tym oknie"
  elseif title == "The Wheels of Saruman: vote" or title:find("^Tied vote:") then
    return wheels(view, prompt.options)
  elseif title:find("^Doubt:") or title:find("^Hand limit: discard") then
    local selected = cheapest(view, view.player, prompt.options, prompt.min)
    if selected then return { button = "commit", selected = selected }, "Odrzucono najmniej potrzebne zasoby" end
  elseif title:find("^Break Oath: remove friendly troop") then
    local best, score
    for _, option in ipairs(prompt.options) do
      local cost = troops_cost(view, option.id)
      if not best or cost < score then best, score = option.id, cost end
    end
    if best then return choose(best), "Zachowano ważniejsze garnizony i transporty" end
  elseif title == "Show Valor?" then
    local place = view.map[view.battle_location]
    local max = prompt.options[1].max
    local spare = math.max(0, view.resources.valor - reserve(view, view.player, "valor"))
    local use = math.min(max, spare, place.status == "haven" and max or 1)
    if place.status == "haven" and place.friendly == 0 and max >= place.shadow then use = place.shadow end
    if view.battle_location == "isengard" and view.done[saruman] == false then
      if view.player == view.frodo_owner then use = math.min(max, view.resources.valor)
      elseif place.shadow <= spare then use = place.shadow end
    end
    return { button = "commit", counts = { valor = use } }, "Waleczność oceniona względem obrony i zdobycia"
  elseif title:find("^Gifts from the Elves: which token") then
    local red = view.inventories[view.frodo_owner].resources
    local desired = red.resistance < 5 and "resistance" or (red.stealth < 3 and "stealth" or "valor")
    if view.stealth_needed and red.stealth < view.stealth_needed and #view.missions <= 3 and red.resistance >= 4 then
      desired = "stealth"
    end
    if view.done[blessing] == false and red.friendship == 2 then desired = "friendship" end
    for _, option in ipairs(prompt.options) do
      if option.id == desired then return choose(desired), "Uzupełniono koszt zadania" end
    end
  elseif title:find("^Gifts from the Elves: give") then
    for _, option in ipairs(prompt.options) do
      if option.id == view.frodo_owner then return choose(option.id), "Zasób dla gracza Froda" end
    end
  elseif title:find("^Prepare at") and prompt.kind == "choose" and context.preparing_frodo then
    local region = view.map[view.positions.frodo_sam].region
    for _, option in ipairs(prompt.options) do
      if option.region == region and option.symbol ~= "resistance" and not option.detail then
        return choose(option.id), "Karta z lokalnej krainy uruchamia Wsparcie Elronda"
      end
    end
  elseif title:find("^Fate: reroll search dice") or title:find("^Tom Bombadil .*reroll") then
    local search = view.battle_location == view.positions.frodo_sam
      and (prompt.search or title:find("search"))
    if search then
      local selected, shield = {}, view.map[view.battle_location].status == "haven"
      for _, option in ipairs(prompt.options) do
        if option.label:find(": Weary", 1, true) or (not shield and option.label:find(": Exposed", 1, true)) then
          selected[#selected + 1] = option.id
        end
      end
      local help = view.inventories[view.frodo_owner].resources.friendship
      if view.done[blessing] == false and view.hope >= 4 then help = math.max(0, help - 3) end
      local critical = #selected - help >= view.hope
      local cap = title:find("^Tom") and math.min(3, prompt.max or 3) or view.resources.resistance
      if critical and cap > 0 then
        local count = math.min(#selected, #selected - help - view.hope + 1, cap)
        for i = #selected, count + 1, -1 do selected[i] = nil end
        return { button = "commit", selected = selected }, "Przerzut może ocalić ostatnią nadzieję"
      end
    end
  end
end

return Tactics
