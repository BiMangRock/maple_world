-- 메월드 카드게임 규칙 엔진 (Lua 5.3, 바깥 라이브러리 없음)
-- 카드, 키워드, 종족, 등급은 모두 데이터다(cards.json 을 고치고 tools/build_cards.py 를 돌리면 cards.lua 가 나온다).
-- 이미 있는 효과만 쓰는 카드라면 이 파일은 고치지 않는다.
-- 메월드로 옮기기 쉽게: 모든 함수는 E:이름() 꼴이고, 파일 지역 변수와 메타테이블을 쓰지 않는다.
--
-- 좌석은 1, 2. 대상은 { seat = 1 | 2, id = 0(캐릭터) | 몬스터 uid }
-- 행동: { type="play", uid=, target= } / { type="attack", uid=, target= } / { type="end" }
local E = {}

E.RULES = { heroHp = 30, maxMp = 10, maxHand = 10, maxBoard = 7, startHand = 3, secondExtra = 1,
            secondCard = 100, deckSize = 30, copies = 2, turnLimit = 100 }
E.Cards = {}       -- id -> 카드
E.Rarity = {}      -- 등급 id -> { name=, copies= }

function E:Load(data)
  self.Cards = {}
  for _, c in ipairs(data.cards) do self.Cards[c.id] = c end
  self.Rarity = data.rarity or {}
end

-- ---------- 도우미 ----------
function E:Other(seat) return 3 - seat end

function E:Copy(v)
  if type(v) ~= "table" then return v end
  local r = {}
  for k, x in pairs(v) do
    if type(x) == "table" then r[k] = self:Copy(x) else r[k] = x end
  end
  return r
end

-- 고정 난수: 같은 seed 면 같은 판이 다시 나온다. 1..n
function E:Rand(s, n)
  s.seed = (s.seed * 48271) % 2147483647
  return s.seed % n + 1
end

function E:Shuffle(s, list)
  for i = #list, 2, -1 do
    local j = self:Rand(s, i)
    list[i], list[j] = list[j], list[i]
  end
end

function E:NewUid(s) s.nextUid = s.nextUid + 1; return s.nextUid end

function E:Find(s, seat, uid)
  for i, m in ipairs(s.seats[seat].board) do
    if m.uid == uid then return m, i end
  end
  return nil
end

function E:Emit(ev, e) if ev then ev[#ev + 1] = e end end

-- 카드가 같은 종족을 하나라도 공유하는지
function E:SharesTribe(a, b)
  for _, x in ipairs(self.Cards[a].tribes or {}) do
    for _, y in ipairs(self.Cards[b].tribes or {}) do
      if x == y then return true end
    end
  end
  return false
end

function E:HasTribe(id, tribe)
  for _, x in ipairs(self.Cards[id].tribes or {}) do
    if x == tribe then return true end
  end
  return false
end

-- 파티: 내 전장에 같은 종족의 다른 몬스터가 있으면 참. 아직 내지 않은 카드는 uid 를 nil 로 둔다
function E:HasParty(s, seat, id, uid)
  for _, o in ipairs(s.seats[seat].board) do
    if o.uid ~= uid and o.hp > 0 and self:SharesTribe(o.id, id) then return true end
  end
  return false
end

-- 손패 카드의 지금 비용. cut 은 미스틱 도어 같은 효과로 줄어든 만큼
function E:CostOf(h)
  return math.max(0, self.Cards[h.id].cost - (h.cut or 0))
end

-- ---------- 덱 ----------
-- 문제가 없으면 nil, 있으면 이유
function E:CheckDeck(ids)
  if #ids ~= self.RULES.deckSize then return "덱은 " .. self.RULES.deckSize .. "장이어야 해요" end
  local n = {}
  for _, id in ipairs(ids) do
    local c = self.Cards[id]
    if c == nil or c.token then return "덱에 넣을 수 없는 카드가 있어요: " .. tostring(id) end
    n[id] = (n[id] or 0) + 1
    local r = self.Rarity[c.rarity]
    local cap = (r and r.copies) or self.RULES.copies
    if n[id] > cap then return c.name .. " 카드는 " .. cap .. "장까지 넣을 수 있어요" end
  end
  return nil
end

-- ---------- 판 시작 ----------
-- opts: { decks = {덱1, 덱2}, seed =, first = 1|2(없으면 무작위) }
function E:NewGame(opts)
  local s = { seed = math.floor(opts.seed or 1) % 2147483646 + 1, nextUid = 0, turnNo = 0, turn = 0,
              phase = "mulligan", winner = nil, seats = {} }
  for i = 1, 5 do self:Rand(s, 2) end
  s.first = opts.first or self:Rand(s, 2)
  for seat = 1, 2 do
    local p = { hp = self.RULES.heroHp, maxHp = self.RULES.heroHp, mp = 0, maxMp = 0, deck = {}, hand = {},
                board = {}, grave = {}, fatigue = 0, ready = false }
    for i, id in ipairs(opts.decks[seat]) do p.deck[i] = { uid = self:NewUid(s), id = id } end
    self:Shuffle(s, p.deck)
    s.seats[seat] = p
  end
  for seat = 1, 2 do
    local n = self.RULES.startHand
    if seat ~= s.first then n = n + self.RULES.secondExtra end
    self:Draw(s, seat, n, nil)
  end
  return s
end

-- 손패 교체: 고른 카드만 새로 뽑는다. 둘 다 끝나면 첫 턴이 시작된다
function E:Mulligan(s, seat, uids, ev)
  local p = s.seats[seat]
  if s.phase ~= "mulligan" or p.ready then return false, "지금은 카드를 바꿀 수 없어요" end
  local want, keep, back = {}, {}, {}
  for _, u in ipairs(uids or {}) do want[u] = true end
  for _, c in ipairs(p.hand) do
    if want[c.uid] then back[#back + 1] = c else keep[#keep + 1] = c end
  end
  p.hand = keep
  self:Draw(s, seat, #back, ev)
  for _, c in ipairs(back) do p.deck[#p.deck + 1] = c end
  self:Shuffle(s, p.deck)
  p.ready = true
  if s.seats[1].ready and s.seats[2].ready then
    local o = s.seats[self:Other(s.first)]
    if self.Cards[self.RULES.secondCard] then
      o.hand[#o.hand + 1] = { uid = self:NewUid(s), id = self.RULES.secondCard }
    end
    s.phase = "play"
    self:StartTurn(s, s.first, ev)
  end
  return true
end

function E:Draw(s, seat, n, ev)
  local p = s.seats[seat]
  for _ = 1, n do
    local c = table.remove(p.deck)
    if c == nil then
      p.fatigue = p.fatigue + 1
      self:Emit(ev, { t = "fatigue", seat = seat, value = p.fatigue })
      self:Damage(s, { seat = seat, id = 0 }, p.fatigue, ev)
    elseif #p.hand >= self.RULES.maxHand then
      self:Emit(ev, { t = "burn", seat = seat, card = c.id })
    else
      p.hand[#p.hand + 1] = c
      self:Emit(ev, { t = "draw", seat = seat, uid = c.uid, card = c.id })
    end
  end
end

function E:StartTurn(s, seat, ev)
  local p = s.seats[seat]
  s.turn = seat
  s.turnNo = s.turnNo + 1
  if p.maxMp < self.RULES.maxMp then p.maxMp = p.maxMp + 1 end
  p.mp = p.maxMp
  for _, m in ipairs(p.board) do m.fresh = false; m.attacks = 0 end
  self:Emit(ev, { t = "turn", seat = seat, no = s.turnNo, mp = p.mp })
  self:Draw(s, seat, 1, ev)
  self:FireAll(s, seat, "turn_start", ev)
  self:Sweep(s, ev)
  self:CheckEnd(s, ev)
end

function E:EndTurn(s, ev)
  local seat = s.turn
  self:FireAll(s, seat, "turn_end", ev)
  self:Sweep(s, ev)
  for _, m in ipairs(s.seats[seat].board) do
    m.frozen = nil
    m.tempRush = nil
    if m.tempAtk then
      m.atk = math.max(0, m.atk - m.tempAtk); m.tempAtk = nil
      self:Emit(ev, { t = "buff", seat = seat, uid = m.uid, atk = m.atk, hp = m.hp })
    end
  end
  if self:CheckEnd(s, ev) then return end
  if s.turnNo >= self.RULES.turnLimit then
    s.phase = "over"; s.winner = 0
    self:Emit(ev, { t = "over", winner = 0 })
    return
  end
  self:StartTurn(s, self:Other(seat), ev)
end

-- ---------- 전장 ----------
function E:MakeMonster(s, id)
  local c = self.Cards[id]
  local m = { uid = self:NewUid(s), id = id, atk = c.atk, hp = c.hp, maxHp = c.hp, kw = {}, fresh = true, attacks = 0 }
  for _, k in ipairs(c.kw or {}) do m.kw[k] = true end
  return m
end

function E:Summon(s, seat, id, ev, at)
  local b = s.seats[seat].board
  if #b >= self.RULES.maxBoard then return nil end
  local m = self:MakeMonster(s, id)
  if at and at <= #b then table.insert(b, at, m) else b[#b + 1] = m end
  self:Emit(ev, { t = "summon", seat = seat, uid = m.uid, card = id, atk = m.atk, hp = m.hp })
  return m
end

-- 실제로 들어간 피해량을 돌려준다
function E:Damage(s, target, n, ev)
  if n <= 0 then return 0 end
  if target.id == 0 then
    local p = s.seats[target.seat]
    p.hp = p.hp - n
    self:Emit(ev, { t = "damage", seat = target.seat, uid = 0, value = n, hp = p.hp })
    return n
  end
  local m = self:Find(s, target.seat, target.id)
  if m == nil then return 0 end
  if m.kw.shield then
    m.kw.shield = nil
    self:Emit(ev, { t = "shield_break", seat = target.seat, uid = m.uid })
    return 0
  end
  m.hp = m.hp - n
  self:Emit(ev, { t = "damage", seat = target.seat, uid = m.uid, value = n, hp = m.hp })
  if m.hp > 0 then self:Fire(s, target.seat, m, "hurt", nil, ev) end
  return n
end

function E:Heal(s, target, n, ev)
  local o
  if target.id == 0 then o = s.seats[target.seat] else o = self:Find(s, target.seat, target.id) end
  if o == nil then return end
  local before = o.hp
  o.hp = math.min(o.maxHp, o.hp + n)
  self:Emit(ev, { t = "heal", seat = target.seat, uid = target.id, value = o.hp - before, hp = o.hp })
end

-- HP 가 0 이하인 몬스터를 치운다. 드롭(death) 효과가 또 쓰러뜨리면 반복한다
function E:Sweep(s, ev)
  for _ = 1, 50 do
    local dead = {}
    for k = 0, 1 do
      local seat = s.turn
      if k == 1 then seat = self:Other(s.turn) end
      local b, i = s.seats[seat].board, 1
      while i <= #b do
        if b[i].hp <= 0 then
          dead[#dead + 1] = { seat = seat, m = b[i], at = i }
          table.remove(b, i)
        else
          i = i + 1
        end
      end
    end
    if #dead == 0 then return end
    for _, d in ipairs(dead) do self:Emit(ev, { t = "death", seat = d.seat, uid = d.m.uid, card = d.m.id }) end
    for _, d in ipairs(dead) do
      self:Fire(s, d.seat, d.m, "death", nil, ev)
      self:FireAll(s, d.seat, "kin_death", ev, function(m) return self:SharesTribe(m.id, d.m.id) end)
      local r = nil
      if d.m.kw.revive then
        r = self:Summon(s, d.seat, d.m.id, ev, d.at)
        if r then
          r.hp = 1; r.kw.revive = nil
          self:Emit(ev, { t = "revive", seat = d.seat, uid = r.uid })
        end
      end
      if r == nil and not self.Cards[d.m.id].token then
        local g = s.seats[d.seat].grave
        g[#g + 1] = d.m.id
      end
    end
  end
end

function E:CheckEnd(s, ev)
  if s.phase == "over" then return true end
  local a, b = s.seats[1].hp <= 0, s.seats[2].hp <= 0
  if not a and not b then return false end
  s.phase = "over"
  if a and b then s.winner = 0 elseif a then s.winner = 2 else s.winner = 1 end
  self:Emit(ev, { t = "over", winner = s.winner })
  return true
end

-- ---------- 효과 ----------
-- 효과 한 줄: { on=, op=, value=, target=, minAtk=, need="party", card=, kw= }
--   on      use(스킬을 낼 때) enter(등장) death(드롭) turn_start(내 턴 시작) turn_end(내 턴 끝)
--           attack(이 몬스터가 공격한 뒤) hurt(피해를 받고 살아남을 때) kin_death(같은 종족의 다른 내 몬스터가 쓰러질 때)
--           skill(내가 스킬을 낸 뒤).   need="party" 면 파티일 때만 발동
--   per     value, atk, hp 에 곱할 수. "kin"(내 전장의 같은 종족 수, 자신 포함. tribe 를 적으면 그 종족) "allies" "enemies"
--           "hand" "grave"(이번 판에 쓰러진 내 몬스터 수, tribe 로 제한)
--   op      draw, mp, summon(card), fill(card: 빈칸 채우기), merge(같은 종족 삼키기), raise(value 장 되살리기, tribe 로 제한, full=true 면 HP 를 모두 채움)
--           damage(max 가 있으면 value~max 무작위), heal, holyheal(tribe 에게는 대신 피해 hurt), buff(value 또는 atk, hp),
--           tempbuff(이번 턴만 공격력), keyword(kw), haste, freeze, silence, destroy, bounce(손패로, 비용 value 감소)
--   target: 고르는 대상  "any" "ally_monster" "enemy_monster" "any_monster" "enemy_any"
--           정해진 대상  "self" "my_hero" "enemy_hero" "all_enemies" "all_allies" "other_allies" "random_enemy" "random_ally"
--           "kin_allies"(같은 종족의 다른 내 몬스터) "kin_random"(그중 하나) "taunt_allies"(길막기가 있는 다른 내 몬스터) "all_others"(자신을 뺀 모두)
function E:NeedsPick(target)
  return target == "any" or target == "ally_monster" or target == "enemy_monster" or target == "any_monster" or target == "enemy_any"
end

-- 카드를 낼 때 고를 대상이 있는 효과 (없으면 nil)
function E:PickEffect(s, seat, c)
  for _, e in ipairs(c.effects or {}) do
    if (e.on == "use" or e.on == "enter") and self:NeedsPick(e.target)
       and (e.need ~= "party" or self:HasParty(s, seat, c.id, nil)) then return e end
  end
  return nil
end

function E:PickTargets(s, seat, e)
  local out, foe = {}, self:Other(seat)
  local function add(sd, hero, monsters)
    if monsters then
      for _, m in ipairs(s.seats[sd].board) do
        if not (sd ~= seat and m.kw.stealth) and m.atk >= (e.minAtk or 0) then out[#out + 1] = { seat = sd, id = m.uid } end
      end
    end
    if hero then out[#out + 1] = { seat = sd, id = 0 } end
  end
  local t = e.target
  if t == "any" then add(foe, true, true); add(seat, true, true)
  elseif t == "enemy_any" then add(foe, true, true)
  elseif t == "enemy_monster" then add(foe, false, true)
  elseif t == "ally_monster" then add(seat, false, true)
  elseif t == "any_monster" then add(foe, false, true); add(seat, false, true) end
  return out
end

function E:FixedTargets(s, seat, src, t)
  local out, foe = {}, self:Other(seat)
  local skipSelf = src and src.uid
  local function all(sd, skip, only)
    for _, m in ipairs(s.seats[sd].board) do
      if m.hp > 0 and m.uid ~= skip and (only == nil or only(m)) then out[#out + 1] = { seat = sd, id = m.uid } end
    end
  end
  if t == "self" then if src then out[1] = { seat = seat, id = src.uid } end
  elseif t == "my_hero" then out[1] = { seat = seat, id = 0 }
  elseif t == "enemy_hero" then out[1] = { seat = foe, id = 0 }
  elseif t == "all_enemies" then all(foe)
  elseif t == "all_allies" then all(seat)
  elseif t == "other_allies" then all(seat, skipSelf)
  elseif t == "taunt_allies" then all(seat, skipSelf, function(m) return m.kw.taunt end)
  elseif t == "all_others" then all(foe); all(seat, skipSelf)
  elseif t == "kin_allies" or t == "kin_random" then
    if src then all(seat, skipSelf, function(m) return self:SharesTribe(m.id, src.id) end) end
    if t == "kin_random" and #out > 0 then out = { out[self:Rand(s, #out)] } end
  elseif t == "random_enemy" or t == "random_ally" then
    if t == "random_enemy" then all(foe) else all(seat, skipSelf) end
    if #out > 0 then out = { out[self:Rand(s, #out)] } end
  end
  return out
end

function E:Fire(s, seat, m, when, picked, ev)
  if m.silenced then return end
  for _, e in ipairs(self.Cards[m.id].effects or {}) do
    if e.on == when and (e.need ~= "party" or self:HasParty(s, seat, m.id, m.uid)) then
      self:Run(s, seat, m, e, picked, ev)
    end
  end
end

function E:FireAll(s, seat, when, ev, only)
  local list = {}
  for _, m in ipairs(s.seats[seat].board) do
    if only == nil or only(m) then list[#list + 1] = m end
  end
  for _, m in ipairs(list) do
    if m.hp > 0 then self:Fire(s, seat, m, when, nil, ev) end
  end
end

-- per 로 세는 수
function E:CountOf(s, seat, src, e)
  local p, n = s.seats[seat], 0
  if e.per == "hand" then return #p.hand end
  if e.per == "grave" then
    for _, id in ipairs(p.grave) do
      if e.tribe == nil or self:HasTribe(id, e.tribe) then n = n + 1 end
    end
    return n
  end
  local board = p.board
  if e.per == "enemies" then board = s.seats[self:Other(seat)].board end
  for _, m in ipairs(board) do
    local hit = m.hp > 0
    if hit and e.per == "kin" then
      if e.tribe then hit = self:HasTribe(m.id, e.tribe)
      else hit = src ~= nil and (m.uid == src.uid or self:SharesTribe(m.id, src.id)) end
    end
    if hit then n = n + 1 end
  end
  return n
end

function E:Run(s, seat, src, e, picked, ev)
  if e.per then
    local n = self:CountOf(s, seat, src, e)
    if n == 0 then return end
    e = self:Copy(e)
    e.per = nil
    if e.value then e.value = e.value * n end
    if e.atk then e.atk = e.atk * n end
    if e.hp then e.hp = e.hp * n end
  end
  local v, op = e.value or 0, e.op
  if op == "draw" then self:Draw(s, seat, v, ev); return end
  if op == "mp" then
    local p = s.seats[seat]
    p.mp = p.mp + v
    self:Emit(ev, { t = "mp", seat = seat, value = v, mp = p.mp })
    return
  end
  if op == "summon" then
    for _ = 1, math.max(1, v) do self:Summon(s, seat, e.card, ev) end
    return
  end
  if op == "fill" then
    while self:Summon(s, seat, e.card, ev) do end
    return
  end
  if op == "merge" then self:Merge(s, seat, src, ev); return end
  if op == "raise" then
    for _ = 1, v do self:Raise(s, seat, e.tribe, ev, e.full) end
    return
  end
  local list
  if self:NeedsPick(e.target) then
    if picked == nil then return end
    list = { picked }
  else
    list = self:FixedTargets(s, seat, src, e.target)
  end
  for _, t in ipairs(list) do
    if op == "damage" then
      local n = v
      if e.max then n = v + self:Rand(s, e.max - v + 1) - 1 end
      self:Damage(s, t, n, ev)
    elseif op == "heal" then self:Heal(s, t, v, ev)
    else
      local m = nil
      if t.id ~= 0 then m = self:Find(s, t.seat, t.id) end
      if m then
        if op == "buff" then
          m.atk = m.atk + (e.atk or v); m.hp = m.hp + (e.hp or v); m.maxHp = m.maxHp + (e.hp or v)
          self:Emit(ev, { t = "buff", seat = t.seat, uid = m.uid, atk = m.atk, hp = m.hp })
        elseif op == "tempbuff" then
          m.atk = m.atk + v; m.tempAtk = (m.tempAtk or 0) + v
          self:Emit(ev, { t = "buff", seat = t.seat, uid = m.uid, atk = m.atk, hp = m.hp, temp = true })
        elseif op == "holyheal" then
          if self:HasTribe(m.id, e.tribe) then self:Damage(s, t, e.hurt, ev) else self:Heal(s, t, v, ev) end
        elseif op == "bounce" then
          self:Bounce(s, t.seat, m, v, ev)
        elseif op == "keyword" then
          m.kw[e.kw] = true
          self:Emit(ev, { t = "keyword", seat = t.seat, uid = m.uid, kw = e.kw })
        elseif op == "haste" then
          m.tempRush = true
          self:Emit(ev, { t = "keyword", seat = t.seat, uid = m.uid, kw = "rush" })
        elseif op == "freeze" then
          m.frozen = true
          self:Emit(ev, { t = "freeze", seat = t.seat, uid = m.uid })
        elseif op == "silence" then
          m.kw = {}; m.silenced = true; m.frozen = nil; m.tempRush = nil
          self:Emit(ev, { t = "silence", seat = t.seat, uid = m.uid })
        elseif op == "destroy" then
          m.hp = 0
          self:Emit(ev, { t = "destroy", seat = t.seat, uid = m.uid })
        end
      elseif op == "holyheal" then self:Heal(s, t, v, ev)
      end
    end
  end
end

-- 같은 종족의 다른 내 몬스터를 모두 삼켜 공격력과 HP 를 얻는다. 삼켜진 몬스터는 쓰러진 것이 아니라서 드롭이 없다
function E:Merge(s, seat, src, ev)
  local b, i = s.seats[seat].board, 1
  while i <= #b do
    local o = b[i]
    if o.uid ~= src.uid and o.hp > 0 and self:SharesTribe(o.id, src.id) then
      src.atk = src.atk + o.atk - (o.tempAtk or 0); src.hp = src.hp + o.hp; src.maxHp = src.maxHp + o.hp
      table.remove(b, i)
      self:Emit(ev, { t = "merge", seat = seat, uid = src.uid, from = o.uid, atk = src.atk, hp = src.hp })
    else
      i = i + 1
    end
  end
end

-- 이번 판에 쓰러진 내 몬스터 하나를 무작위로 HP 1 로 되살린다.
-- 토큰은 되살리지 않고, 되살린 몬스터는 등장 효과와 부활이 없다
function E:Raise(s, seat, tribe, ev, full)
  local p, pick = s.seats[seat], {}
  if #p.board >= self.RULES.maxBoard then return end
  for i, id in ipairs(p.grave) do
    if tribe == nil or self:HasTribe(id, tribe) then pick[#pick + 1] = i end
  end
  if #pick == 0 then return end
  local id = table.remove(p.grave, pick[self:Rand(s, #pick)])
  local m = self:Summon(s, seat, id, ev)
  if not full then m.hp = 1 end
  m.kw.revive = nil
  self:Emit(ev, { t = "revive", seat = seat, uid = m.uid })
end

-- 몬스터를 주인의 손패로 되돌린다. 전장에서 얻은 변화는 사라진다
function E:Bounce(s, seat, m, cut, ev)
  local p = s.seats[seat]
  local _, i = self:Find(s, seat, m.uid)
  table.remove(p.board, i)
  if #p.hand >= self.RULES.maxHand then
    self:Emit(ev, { t = "burn", seat = seat, card = m.id })
    return
  end
  local h = { uid = self:NewUid(s), id = m.id, cut = cut }
  p.hand[#p.hand + 1] = h
  self:Emit(ev, { t = "bounce", seat = seat, uid = m.uid, card = m.id, hand = h.uid })
end

-- ---------- 할 수 있는 행동 ----------
function E:AttackTargets(s, seat, m)
  local out = {}
  local max = 1
  if m.kw.double then max = 2 end
  if m.atk <= 0 or m.frozen or m.attacks >= max then return out end
  local hero = true
  if m.fresh and not m.kw.charge then
    if not (m.kw.rush or m.tempRush) then return out end
    hero = false
  end
  local foe, wall = self:Other(seat), false
  for _, o in ipairs(s.seats[foe].board) do
    if o.kw.taunt and not o.kw.stealth then wall = true end
  end
  for _, o in ipairs(s.seats[foe].board) do
    if not o.kw.stealth and (not wall or o.kw.taunt) then out[#out + 1] = { seat = foe, id = o.uid } end
  end
  if hero and not wall then out[#out + 1] = { seat = foe, id = 0 } end
  return out
end

function E:Legal(s)
  local out = {}
  if s.phase ~= "play" then return out end
  local seat = s.turn
  local p = s.seats[seat]
  for _, h in ipairs(p.hand) do
    local c = self.Cards[h.id]
    if self:CostOf(h) <= p.mp and (c.type ~= "monster" or #p.board < self.RULES.maxBoard) then
      local e, ts = self:PickEffect(s, seat, c), {}
      if e then ts = self:PickTargets(s, seat, e) end
      if #ts > 0 then
        for _, t in ipairs(ts) do out[#out + 1] = { type = "play", uid = h.uid, target = t } end
      elseif e == nil or c.type == "monster" then
        out[#out + 1] = { type = "play", uid = h.uid }
      end
    end
  end
  for _, m in ipairs(p.board) do
    for _, t in ipairs(self:AttackTargets(s, seat, m)) do out[#out + 1] = { type = "attack", uid = m.uid, target = t } end
  end
  out[#out + 1] = { type = "end" }
  return out
end

function E:SameTarget(a, b)
  if a == nil or b == nil then return a == nil and b == nil end
  return a.seat == b.seat and a.id == b.id
end

-- 화면이나 다른 플레이어가 보낸 행동은 믿지 않고 항상 여기서 검사한다
function E:IsLegal(s, a)
  for _, l in ipairs(self:Legal(s)) do
    if l.type == a.type and l.uid == a.uid and self:SameTarget(l.target, a.target) then return true end
  end
  return false
end

-- 행동을 적용한다. s 를 직접 바꾸고 (성공, 연출 목록 또는 이유) 를 돌려준다
function E:Apply(s, seat, a)
  if s.phase ~= "play" then return false, "진행 중인 판이 아니에요" end
  if seat ~= s.turn then return false, "내 턴이 아니에요" end
  if type(a) ~= "table" or not self:IsLegal(s, a) then return false, "지금은 할 수 없는 행동이에요" end
  local ev = {}
  self:Do(s, seat, a, ev)
  return true, ev
end

-- 검사를 끝낸 행동을 실행한다 (AI 가 수를 미리 둬 볼 때도 쓴다)
function E:Do(s, seat, a, ev)
  if a.type == "end" then self:EndTurn(s, ev); return end
  local p = s.seats[seat]
  if a.type == "play" then
    local h
    for i, x in ipairs(p.hand) do
      if x.uid == a.uid then h = table.remove(p.hand, i); break end
    end
    local c = self.Cards[h.id]
    p.mp = p.mp - self:CostOf(h)
    self:Emit(ev, { t = "play", seat = seat, uid = h.uid, card = h.id, target = a.target })
    if c.type == "monster" then
      local m = self:Summon(s, seat, h.id, ev)
      self:Fire(s, seat, m, "enter", a.target, ev)
    else
      for _, e in ipairs(c.effects or {}) do self:Run(s, seat, nil, e, a.target, ev) end
      self:FireAll(s, seat, "skill", ev)
    end
  else
    local m = self:Find(s, seat, a.uid)
    m.attacks = m.attacks + 1
    m.kw.stealth = nil
    self:Emit(ev, { t = "attack", seat = seat, uid = m.uid, target = a.target })
    local back = 0
    if a.target.id ~= 0 then back = self:Find(s, a.target.seat, a.target.id).atk end
    local dealt = self:Damage(s, a.target, m.atk, ev)
    if back > 0 then self:Damage(s, { seat = seat, id = m.uid }, back, ev) end
    if m.kw.drain and dealt > 0 then self:Heal(s, { seat = seat, id = 0 }, dealt, ev) end
    if m.hp > 0 then self:Fire(s, seat, m, "attack", nil, ev) end
  end
  self:Sweep(s, ev)
  self:CheckEnd(s, ev)
end

-- seat 가 볼 수 있는 것만 담은 화면용 상태. 상대 손패와 양쪽 덱의 내용은 넣지 않는다
function E:ViewFor(s, seat)
  local v = { you = seat, turn = s.turn, turnNo = s.turnNo, phase = s.phase, winner = s.winner, seats = {} }
  for i = 1, 2 do
    local p = s.seats[i]
    v.seats[i] = { hp = p.hp, maxHp = p.maxHp, mp = p.mp, maxMp = p.maxMp, deckCount = #p.deck, handCount = #p.hand,
                   board = self:Copy(p.board) }
    if i == seat then v.seats[i].hand = self:Copy(p.hand) end
  end
  if s.turn == seat then v.legal = self:Legal(s) end
  return v
end

-- 연출 목록에서 seat 가 보면 안 되는 카드(상대가 뽑은 카드)를 가린다
function E:EventsFor(ev, seat)
  local out = {}
  for i, e in ipairs(ev) do
    if e.t == "draw" and e.seat ~= seat then out[i] = { t = "draw", seat = e.seat } else out[i] = e end
  end
  return out
end

return E
