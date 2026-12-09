-- Hooks are mounted only for detailed traces and call the original rules once.
local Telemetry = {}

function Telemetry.attach(emit, snapshot)
  local game, action, cause, revealed_shadow = nil, nil, nil, nil

  local function event(kind, fields)
    if not game then return end
    fields.seed = game.studySeed
    fields.turn = game.turn.n
    fields.phase = game.phase
    fields.active_player = game.turn.player
    if action then fields.action = action end
    if revealed_shadow then fields.shadow_card = revealed_shadow end
    emit(kind, fields)
  end

  local function finish_action()
    if action then
      event("snapshot", { boundary = "after_action", state = snapshot(game) })
      action = nil
    end
  end

  local begin = Turn.begin
  function Turn.begin(state, colour)
    if state == game then
      event("snapshot", { boundary = "turn_end", state = snapshot(state) })
      action, revealed_shadow = nil, nil
    end
    return begin(state, colour)
  end

  local draw = Steps.drawPhase
  function Steps.drawPhase()
    finish_action()
    event("snapshot", { boundary = "after_actions", state = snapshot(game) })
    return draw()
  end

  local shadow = Steps.shadowPhase
  function Steps.shadowPhase()
    event("snapshot", { boundary = "after_player_draw", state = snapshot(game) })
    return shadow()
  end

  local spend = Turn.spendAction
  function Turn.spendAction(state, character)
    spend(state, character)
    if state == game then event("action_spent", { character = character }) end
  end

  local pay = Pay.apply
  function Pay.apply(state, colour, items)
    pay(state, colour, items)
    if state == game and #items > 0 then
      local paid = {}
      for i, item in ipairs(items) do
        paid[i] = { kind = item.kind, symbol = item.symbol, card = item.cardId }
      end
      event("payment", { player = colour, items = paid })
    end
  end

  local flip = Shadow.flip
  function Shadow.flip(state)
    local card, back, reshuffled = flip(state)
    if state == game and card then
      revealed_shadow = card
      event("shadow_draw", { card = card, label = Data.cardLabel(card),
        next_visible_back = back, mode = Shadow.mode(card, back), reshuffled = reshuffled })
    end
    return card, back, reshuffled
  end

  local lose = State.loseHope
  function State.loseHope(state, amount, reason)
    local phase = state.phase
    local lost = lose(state, amount, reason)
    if state == game and lost > 0 then
      event("hope_loss", { amount = lost, nominal_amount = amount, hope = state.hope, reason = reason or cause, source_phase = phase })
    end
    return lost
  end

  local function tag(module, name, label)
    local original = module[name]
    module[name] = function(...)
      local previous = cause
      cause = label
      local results = table.pack(original(...))
      cause = previous
      return table.unpack(results, 1, results.n)
    end
  end

  tag(State, "placeShadow", "shadow_supply")
  tag(Havens, "check", "haven_fallen")
  tag(Draw, "cards", "player_deck_shortage")
  tag(Skies, "iSeeYou", "eye_on_frodo")
  tag(Search, "apply", "search_roll")
  tag(Steps, "wheelsOfSaruman", "saruman_card")
  tag(Steps, "putOnTheRing", "put_on_ring")

  local gain = State.gainHope
  function State.gainHope(state, amount)
    local added = gain(state, amount)
    if state == game and added > 0 then event("hope_gain", { amount = added, hope = state.hope }) end
    return added
  end

  Events.on("dice.roll", function(roll)
    event("dice", { kind = roll.kind, values = roll.values, rolled = roll.rolled })
  end)
  Events.on("cards.drawn", function(draw)
    event("player_draw", { player = draw.colour, cards = draw.cards, skies = draw.skies })
  end)
  Events.on("notice", function(notice)
    if not notice.to then event("notice", { text = notice.text }) end
  end)
  Events.on("gameover", function(result)
    finish_action()
    event("snapshot", { boundary = "turn_end", result = result, state = snapshot(game) })
  end)

  return {
    start = function(state) game, action, cause, revealed_shadow = state, nil, nil, nil end,
    turn_start = function() event("snapshot", { boundary = "turn_start", state = snapshot(game) }) end,
    decision = function(id, selected)
      finish_action()
      action = { decision_id = id, selected = selected }
      event("snapshot", { boundary = "before_action", state = snapshot(game) })
    end,
  }
end

return Telemetry
