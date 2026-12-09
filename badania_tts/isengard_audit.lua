-- Observes the same public board conditions at decision boundaries and
-- immediately before payment for a real capture.
local Isengard = {}
local site = "isengard"

function Isengard.attach()
  local game, record, serial

  local function value(player)
    return Pay.count(game, player, "valor")
  end

  local function remember(key, point)
    if not record.first[key] then record.first[key] = point end
  end

  local function sample(boundary)
    if not game then return end
    serial = serial + 1
    local point = { turn = game.turn.n, phase = game.phase, serial = serial, boundary = boundary }
    local watch_turn = record.turns[tostring(point.turn)]
    if not watch_turn and #record.captures == 0 then
      watch_turn = { player = game.turn.player, acts = {}, saruman_actions = {},
        after_blessing_at_start = Obj.isDone(game, "blessing_of_the_elves") }
      record.turns[tostring(point.turn)] = watch_turn
    end
    if watch_turn then watch_turn.four = game.turn.four end
    if #record.captures > 0 then return end

    local has_valor = {}
    for _, player in ipairs(game.players.order) do
      if value(player) >= 3 then has_valor[player] = true end
    end
    if next(has_valor) then remember("any_valor", point) end
    if has_valor[State.ownerOf(game, "eowyn")] then remember("eowyn_player_valor", point) end
    if has_valor[State.ownerOf(game, "aragorn")] then remember("aragorn_player_valor", point) end

    local ready = State.status(game, site) == "stronghold"
      and State.troops(game, site, "shadow") == 0 and State.friendlyAt(game, site) >= 1
    if ready then remember("board_ready", point) end

    local occupants_with_valor = {}
    for _, hero in ipairs(State.charactersAt(game, site)) do
      local player = State.ownerOf(game, hero)
      if has_valor[player] then
        occupants_with_valor[#occupants_with_valor + 1] = { hero = hero, player = player }
      end
    end
    if #occupants_with_valor > 0 then
      point.candidates = occupants_with_valor
      remember("occupant_valor", point)
      if ready then remember("coincide", point) end
    end
  end

  local capture = Actions.capture
  function Actions.capture(state, hero, payment)
    local observed = state == game and State.charLoc(state, hero) == site
    local entry
    if observed then
      sample("before_capture_payment")
      local player = State.ownerOf(state, hero)
      entry = { hero = hero, player = player, turn = state.turn.n, serial = serial,
        valor_before = value(player), allies_before = State.friendlyAt(state, site),
        shadow_before = State.troops(state, site, "shadow"),
        first_on_turn = state.turn.first, four_before = state.turn.four }
    end
    local region, hope = capture(state, hero, payment)
    if observed then
      record.captures[#record.captures + 1] = entry
      entry.four_after = state.turn.four
      sample("after_capture")
    end
    return region, hope
  end

  local function add_transfer(symbol, from, to, kind, hero, loc)
    if symbol ~= "valor" then return end
    local transfers = record.transfers
    transfers[#transfers + 1] = { from = from, to = to, kind = kind,
      turn = game.turn.n, hero = hero, location = loc, before_first_capture = #record.captures == 0 }
  end

  local fellowship = Actions.fellowship
  function Actions.fellowship(state, hero, option, card)
    local to = fellowship(state, hero, option, card)
    if state == game then
      local from = option.mode == "take" and option.colour or State.ownerOf(state, hero)
      local loc = State.charLoc(state, hero)
      local data = Data.card(card)
      local kind = data.data.region == Data.regionOf(loc) and "fellowship" or "give_counsel"
      add_transfer(Data.symbolOfCard(card), from, to, kind, hero, loc)
    end
    return to
  end

  local token = State.passToken
  function State.passToken(state, from, to, symbol)
    token(state, from, to, symbol)
    if state == game then add_transfer(symbol, from, to, "token") end
  end

  return {
    start = function(state)
      game, serial = state, 0
      record = { first = {}, captures = {}, transfers = {}, turns = {} }
      sample("setup")
      return record
    end,
    sample = sample,
    decision = function(prompt)
      if #record.captures > 0 or prompt.kind ~= "turn" or record.first.capture_offered then return end
      for _, option in ipairs(prompt.options) do
        if option.id:match("^capture:") and option.loc == site then
          record.first.capture_offered = { turn = game.turn.n, phase = game.phase,
            hero = option.id:match(":(.+)$"), serial = serial }
          return
        end
      end
    end,
    spend = function(hero, task)
      local turn = record.turns[tostring(game.turn.n)]
      if turn then
        turn.acts[hero] = (turn.acts[hero] or 0) + 1
        if task == "saruman_staff_broken" then
          turn.saruman_actions[hero] = (turn.saruman_actions[hero] or 0) + 1
        end
      end
    end,
  }
end

return Isengard
