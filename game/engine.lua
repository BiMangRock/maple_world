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
function E:CostOf(h, p)
  if p and p.infinity and self.Cards[h.id].type == "skill" then return 0 end      -- 인피니티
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
  p.undying = nil
  p.limit = p.limitNext; p.limitNext = nil; p.played = 0
  for _, m in ipairs(p.board) do m.fresh = false; m.attacks = 0 end
  self:Emit(ev, { t = "turn", seat = seat, no = s.turnNo, mp = p.mp })
  self:Draw(s, seat, 1, ev)
  self:ComeBack(s, seat, ev)
  self:FireAll(s, seat, "turn_start", ev)
  self:Sweep(s, ev)
  self:CheckEnd(s, ev)
end

function E:EndTurn(s, ev)
  local seat = s.turn
  self:FireAll(s, seat, "turn_end", ev)
  for _, m in ipairs(self:BoardList(s, seat)) do
    if m.poison and m.hp > 0 then self:Damage(s, { seat = seat, id = m.uid }, m.poison, ev) end
  end
  self:Sweep(s, ev)
  local me = s.seats[seat]
  if me.infinity then me.infinity = me.infinity - 1; if me.infinity <= 0 then me.infinity = nil end end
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
  local up = s.seats[seat].bless         -- 메이플월드 여신의 축복
  if up then m.atk = m.atk + up; m.hp = m.hp + up; m.maxHp = m.hp end
  if at and at <= #b then table.insert(b, at, m) else b[#b + 1] = m end
  self:Emit(ev, { t = "summon", seat = seat, uid = m.uid, card = id, atk = m.atk, hp = m.hp })
  return m
end

-- 전장 목록의 복사본. 효과가 도는 동안 전장이 바뀌어도 안전하다
function E:BoardList(s, seat)
  local l = {}
  for _, m in ipairs(s.seats[seat].board) do l[#l + 1] = m end
  return l
end

-- 카드의 guard(카드 id)가 내 전장에 남아 있으면 피해를 받지 않는다 (자쿰과 팔)
function E:Guarded(s, seat, m)
  local g = self.Cards[m.id].guard
  if g == nil or m.silenced then return false end
  for _, o in ipairs(s.seats[seat].board) do
    if o.id == g and o.hp > 0 then return true end
  end
  return false
end

-- 드롭을 몇 번 발동할지. aura="double_death" 인 같은 종족 몬스터(리치)가 있으면 두 번
function E:DropTimes(s, seat, id)
  for _, o in ipairs(s.seats[seat].board) do
    if o.hp > 0 and not o.silenced and self.Cards[o.id].aura == "double_death" and self:SharesTribe(o.id, id) then return 2 end
  end
  return 1
end

-- 실제로 들어간 피해량을 돌려준다
function E:Damage(s, target, n, ev)
  if n <= 0 then return 0 end
  if target.id == 0 then
    local p = s.seats[target.seat]
    if p.undying then n = math.max(0, math.min(n, p.hp - 1)) end      -- 리인카네이션: HP 1 에서 버틴다
    p.hp = p.hp - n
    self:Emit(ev, { t = "damage", seat = target.seat, uid = 0, value = n, hp = p.hp })
    return n
  end
  local m = self:Find(s, target.seat, target.id)
  if m == nil then return 0 end
  if self:Guarded(s, target.seat, m) then
    self:Emit(ev, { t = "immune", seat = target.seat, uid = m.uid })
    return 0
  end
  if m.kw.shield then
    m.kw.shield = nil
    self:Emit(ev, { t = "shield_break", seat = target.seat, uid = m.uid })
    for _, o in ipairs(self:BoardList(s, target.seat)) do
      if o.hp > 0 and self:SharesTribe(o.id, m.id) then self:Fire(s, target.seat, o, "kin_shield", nil, ev) end
    end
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
      for _ = 1, self:DropTimes(s, d.seat, d.m.id) do self:Fire(s, d.seat, d.m, "death", nil, ev) end
      for _, o in ipairs(self:BoardList(s, d.seat)) do
        if o.hp > 0 and self.Cards[o.id].guard == d.m.id then self:Fire(s, d.seat, o, "guard_death", nil, ev) end
      end
      if d.m.infect then self:Summon(s, d.m.infect.seat, d.m.infect.card, ev) end
      self:FireAll(s, d.seat, "kin_death", ev, function(m) return self:SharesTribe(m.id, d.m.id) end)
      local r = nil
      if d.m.kw.revive then
        r = self:Summon(s, d.seat, d.m.id, ev, d.at)
        if r then
          r.hp = 1; r.kw.revive = nil
          self:Emit(ev, { t = "revive", seat = d.seat, uid = r.uid })
        end
      end
      if r == nil and not d.m.part and not self.Cards[d.m.id].token then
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
--           그 밖의 on: "kin_shield"(같은 종족의 내 몬스터 보호막이 깨짐, 자신 포함)
--                      "kill"(공격으로 몬스터를 쓰러뜨리고 살아남음) "guard_death"(카드의 guard 몬스터가 쓰러짐)
--           times={카드 id}: 내 전장의 그 카드 수만큼 반복
--   카드 칸 guard=카드 id: 그 몬스터가 내 전장에 있으면 피해를 받지 않음.  aura="double_death": 같은 종족의 드롭이 두 번 발동
--   새 op   devour(가장 약한 적 삼키기) spit(merge 로 삼킨 것을 다시 소환) split(절반 크기 둘로) steal(상대 손패 1장 복사)
--           slow(상대 다음 턴에 카드 value 장까지) again(한 번 더 공격) rage(공격력을 HP 만큼) infect(쓰러지면 내 전장에 card)
--           transform(card 로 바꿈) mix(고른 몬스터를 더함).  raise 의 echo=되살린 몬스터의 드롭을 바로 발동
--           storm(무작위 적에게 피해 value 를 count 번, 쓰러뜨릴 때마다 extra 번 더) meso(남은 MP 를 모두 써서 그 수만큼 storm)
--           shadow(내 몬스터마다 그림자) dice(럭키 다이스)
--           infinity(내 턴 value 번이 끝날 때까지 스킬 MP 0) undying(다음 내 턴까지 캐릭터 HP 가 1 아래로 안 내려감)
--           shatter(피해 value 와 빙결, 이미 빙결이면 처치) hp_one(HP 를 1 로) poison(주인의 턴 끝마다 피해 value) control(빼앗기)
--           그 밖에 한두 장만 쓰는 큰 효과는 아래 E.BIG 에 모여 있다 (recycle burn rewind bless chain gift train nap cube star evolve park recruit rps)
--           모든 효과에 chance=n 을 붙이면 n% 확률로만 발동
--           raise 의 best=true: MP 가 높은 것부터
--           damage 의 back=n: 피해가 n 이면 card 를 손패로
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
  elseif t == "random_enemy_any" then
    all(foe); out[#out + 1] = { seat = foe, id = 0 }
    out = { out[self:Rand(s, #out)] }
  elseif t == "random_enemy" or t == "random_ally" then
    if t == "random_enemy" then all(foe) else all(seat, skipSelf) end
    if #out > 0 then out = { out[self:Rand(s, #out)] } end
  end
  return out
end

function E:Fire(s, seat, m, when, picked, ev)
  if m.silenced then return end
  local n = ev and #ev or 0
  for _, e in ipairs(self.Cards[m.id].effects or {}) do
    if e.on == when and (e.need ~= "party" or self:HasParty(s, seat, m.id, m.uid)) then
      self:Run(s, seat, m, e, picked, ev)
    end
  end
  -- 무언가 일어났으면 그 앞에 누가 했는지 적어 둔다. 등장은 "summon" 으로 알 수 있다
  if ev and #ev > n and when ~= "enter" then
    table.insert(ev, n + 1, { t = "act", seat = seat, uid = m.uid, card = m.id, on = when })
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
  if e.chance and self:Rand(s, 100) > e.chance then self:Emit(ev, { t = "fail", seat = seat }); return end
  if self.BIG[op] then self.BIG[op](self, s, seat, src, e, picked, ev); return end
  if e.times then      -- times: 내 전장에 있는 이 카드들의 수만큼 반복 (대상을 매번 새로 고른다)
    local n = 0
    for _, m in ipairs(s.seats[seat].board) do
      for _, id in ipairs(e.times) do if m.id == id and m.hp > 0 then n = n + 1 end end
    end
    local one = self:Copy(e); one.times = nil
    for _ = 1, n do self:Run(s, seat, src, one, picked, ev) end
    return
  end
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
  if op == "devour" then self:Devour(s, seat, src, ev); return end
  if op == "spit" then
    for _, id in ipairs(src.eaten or {}) do self:Summon(s, seat, id, ev) end
    return
  end
  if op == "split" then self:Split(s, seat, src, ev); return end
  if op == "steal" then self:StealCopy(s, seat, ev); return end
  if op == "slow" then
    s.seats[self:Other(seat)].limitNext = v
    self:Emit(ev, { t = "slow", seat = self:Other(seat), value = v })
    return
  end
  if op == "storm" then self:Storm(s, seat, v, e.count, e.extra or 0, ev); return end
  if op == "meso" then
    local n = s.seats[seat].mp
    s.seats[seat].mp = 0
    self:Storm(s, seat, v, n, 0, ev)
    return
  end
  if op == "shadow" then self:Shadow(s, seat, ev); return end
  if op == "dice" then self:Dice(s, seat, ev); return end
  if op == "infinity" or op == "undying" then
    if op == "infinity" then s.seats[seat].infinity = v else s.seats[seat].undying = true end
    self:Emit(ev, { t = op, seat = seat, value = v })
    return
  end
  if op == "again" then
    src.attacks = math.max(0, src.attacks - 1)
    self:Emit(ev, { t = "again", seat = seat, uid = src.uid })
    return
  end
  if op == "raise" then
    for _ = 1, v do
      local m = self:Raise(s, seat, e.tribe, ev, e.full, e.best)
      if m == nil then return end
      if e.echo then self:Fire(s, seat, m, "death", nil, ev) end
    end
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
      if e.back and n == e.back then self:ReturnCard(s, seat, e.card, ev) end
    elseif op == "heal" then self:Heal(s, t, v, ev)
    else
      local m = nil
      if t.id ~= 0 then m = self:Find(s, t.seat, t.id) end
      if m then
        if op == "buff" then
          m.atk = m.atk + (e.atk or v); m.hp = m.hp + (e.hp or v); m.maxHp = m.maxHp + (e.hp or v)
          self:Emit(ev, { t = "buff", seat = t.seat, uid = m.uid, atk = m.atk, hp = m.hp })
        elseif op == "shatter" then   -- 이미 빙결이면 쓰러뜨리고, 아니면 피해를 주고 빙결
          if m.frozen then
            m.hp = 0
            self:Emit(ev, { t = "destroy", seat = t.seat, uid = m.uid })
          else
            m.frozen = true
            self:Emit(ev, { t = "freeze", seat = t.seat, uid = m.uid })
            self:Damage(s, t, v, ev)
          end
        elseif op == "hp_one" then    -- 보호막과 상관없이 HP 를 1 로
          m.hp = 1
          self:Emit(ev, { t = "buff", seat = t.seat, uid = m.uid, atk = m.atk, hp = 1 })
        elseif op == "poison" then
          m.poison = (m.poison or 0) + v
          self:Emit(ev, { t = "poison", seat = t.seat, uid = m.uid, value = m.poison })
        elseif op == "control" then
          self:Control(s, seat, t.seat, m, ev)
        elseif op == "rage" then      -- 공격력을 HP 만큼으로 올린다
          if m.hp > m.atk then m.atk = m.hp end
          self:Emit(ev, { t = "buff", seat = t.seat, uid = m.uid, atk = m.atk, hp = m.hp })
        elseif op == "infect" then    -- 쓰러지면 건 사람의 전장에 card 를 소환
          m.infect = { seat = seat, card = e.card }
          self:Emit(ev, { t = "infect", seat = t.seat, uid = m.uid })
        elseif op == "transform" then
          self:Transform(s, t.seat, m, e.card, ev)
        elseif op == "mix" then       -- 고른 몬스터의 공격력, HP, 키워드를 자신에게 더한다
          src.atk = src.atk + m.atk; src.hp = src.hp + m.hp; src.maxHp = src.maxHp + m.hp
          for k in pairs(m.kw) do src.kw[k] = true end
          self:Emit(ev, { t = "buff", seat = seat, uid = src.uid, atk = src.atk, hp = src.hp })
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
          m.kw = {}; m.silenced = true; m.infect = nil; m.poison = nil; m.frozen = nil; m.tempRush = nil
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
      src.eaten = src.eaten or {}
      src.eaten[#src.eaten + 1] = o.id
      self:Emit(ev, { t = "merge", seat = seat, uid = src.uid, from = o.uid, atk = src.atk, hp = src.hp })
    else
      i = i + 1
    end
  end
end

-- 이번 판에 쓰러진 내 몬스터 하나를 무작위로 HP 1 로 되살린다.
-- 토큰은 되살리지 않고, 되살린 몬스터는 등장 효과와 부활이 없다
function E:Raise(s, seat, tribe, ev, full, best)
  local p, pick = s.seats[seat], {}
  if #p.board >= self.RULES.maxBoard then return nil end
  for i, id in ipairs(p.grave) do
    if tribe == nil or self:HasTribe(id, tribe) then pick[#pick + 1] = i end
  end
  if #pick == 0 then return nil end
  local k = nil
  if best then
    k = pick[1]
    for _, i in ipairs(pick) do if self.Cards[p.grave[i]].cost > self.Cards[p.grave[k]].cost then k = i end end
  else k = pick[self:Rand(s, #pick)] end
  local id = table.remove(p.grave, k)
  local m = self:Summon(s, seat, id, ev)
  if not full then m.hp = 1 end
  m.kw.revive = nil
  self:Emit(ev, { t = "revive", seat = seat, uid = m.uid })
  return m
end

-- 무작위 적(캐릭터 포함)에게 피해 v 를 count 번. 몬스터를 쓰러뜨릴 때마다 extra 번 더 (모두 40번까지)
function E:Storm(s, seat, v, count, extra, ev)
  local foe, i = self:Other(seat), 0
  while i < count and i < 40 do
    i = i + 1
    local ts = self:FixedTargets(s, seat, nil, "random_enemy_any")
    local m = nil
    if ts[1].id ~= 0 then m = self:Find(s, foe, ts[1].id) end
    self:Damage(s, ts[1], v, ev)
    if m and m.hp <= 0 then count = count + extra; self:Sweep(s, ev) end
    if s.seats[foe].hp <= 0 then return end
  end
end

-- 내 몬스터마다 그림자(공격력 절반 올림, HP 1)를 하나씩 소환한다
function E:Shadow(s, seat, ev)
  for _, m in ipairs(self:BoardList(s, seat)) do
    local c = self:Summon(s, seat, m.id, ev)
    if c == nil then return end
    c.part = true; c.atk = math.ceil(m.atk / 2); c.hp = 1; c.maxHp = 1; c.kw = {}
    self:Emit(ev, { t = "buff", seat = seat, uid = c.uid, atk = c.atk, hp = 1 })
  end
end

-- 럭키 다이스: 1 꽝, 2 카드 2장, 3 HP 8 회복, 4 적 몬스터 모두 피해 3, 5 내 몬스터 모두 +2/+2, 6 은 2~5 를 전부
function E:Dice(s, seat, ev)
  local n = self:Rand(s, 6)
  self:Emit(ev, { t = "dice", seat = seat, value = n })
  local function on(k) return n == k or n == 6 end
  if on(2) then self:Draw(s, seat, 2, ev) end
  if on(3) then self:Heal(s, { seat = seat, id = 0 }, 8, ev) end
  if on(4) then self:Run(s, seat, nil, { op = "damage", value = 3, target = "all_enemies" }, nil, ev) end
  if on(5) then self:Run(s, seat, nil, { op = "buff", value = 2, target = "all_allies" }, nil, ev) end
end

-- 적 몬스터를 내 전장으로 데려온다. 전장이 가득 차 있으면 쓰러뜨린다
function E:Control(s, seat, from, m, ev)
  local b = s.seats[seat].board
  if #b >= self.RULES.maxBoard then m.hp = 0; return end
  local _, i = self:Find(s, from, m.uid)
  table.remove(s.seats[from].board, i)
  m.fresh = true; m.attacks = 0; m.infect = nil; m.poison = nil
  b[#b + 1] = m
  self:Emit(ev, { t = "control", seat = seat, uid = m.uid, from = from })
end

-- 카드 한두 장만 쓰는 큰 효과들. 이름이 곧 op 다
E.BIG = {}

-- 지금 쓴 카드를 덱의 무작위 자리에 되돌리고 MP 를 value 줄인다
function E.BIG.recycle(self, s, seat, src, e, picked, ev)
  local d, c = s.seats[seat].deck, s.cast
  if c == nil then return end
  table.insert(d, self:Rand(s, #d + 1), { uid = self:NewUid(s), id = c.id, cut = c.cut + e.value })
  self:Emit(ev, { t = "recycle", seat = seat, card = c.id })
end

-- 상대 손패와 덱에서 MP 가 가장 높은 카드 value 장을 없앤다
function E.BIG.burn(self, s, seat, src, e, picked, ev)
  local foe = self:Other(seat)
  local p = s.seats[foe]
  for _ = 1, e.value do
    local from, at, top = nil, nil, -1
    for _, l in ipairs { p.hand, p.deck } do
      for i, h in ipairs(l) do
        local n = self.Cards[h.id].cost
        if n > top then from, at, top = l, i, n end
      end
    end
    if from == nil then return end
    self:Emit(ev, { t = "burn", seat = foe, card = table.remove(from, at).id })
  end
end

-- 이번 판에 쓴 서로 다른 스킬을 최근 것부터 value 장 다시 쓴다. 대상은 무작위 (피해와 방해는 적, 도움은 내 편)
function E.BIG.rewind(self, s, seat, src, e, picked, ev)
  local used, seen, list = s.seats[seat].used or {}, {}, {}
  for i = #used, 1, -1 do
    local id = used[i]
    if not seen[id] and id ~= s.cast.id and #list < e.value then seen[id] = true; list[#list + 1] = id end
  end
  for _, id in ipairs(list) do
    local c = self.Cards[id]
    local pe, t = self:PickEffect(s, seat, c), nil
    if pe then
      local ts, side = {}, self:Other(seat)
      if pe.op == "heal" or pe.op == "holyheal" then side = seat end
      for _, x in ipairs(self:PickTargets(s, seat, pe)) do
        if x.seat == side or pe.target == "ally_monster" then ts[#ts + 1] = x end
      end
      if #ts > 0 then t = ts[self:Rand(s, #ts)] end
    end
    if pe == nil or t then
      self:Emit(ev, { t = "recast", seat = seat, card = id, target = t })
      local keep = s.cast
      s.cast = { id = id, cut = 0 }
      for _, x in ipairs(c.effects) do if x.op ~= "recycle" then self:Run(s, seat, nil, x, t, ev) end end
      s.cast = keep
      self:Sweep(s, ev)
    end
    if s.seats[1].hp <= 0 or s.seats[2].hp <= 0 then return end
  end
end

-- 남은 판 내내 내 몬스터 모두 +value/+value (지금 전장과 앞으로 나올 몬스터)
function E.BIG.bless(self, s, seat, src, e, picked, ev)
  s.seats[seat].bless = (s.seats[seat].bless or 0) + e.value
  self:Emit(ev, { t = "bless", seat = seat, value = s.seats[seat].bless })
  self:Run(s, seat, nil, { op = "buff", value = e.value, target = "all_allies" }, nil, ev)
end

-- 피해 value. 쓰러지면 다른 적 몬스터로 옮겨붙고, 다 쓰러지면 상대 캐릭터가 맞는다
function E.BIG.chain(self, s, seat, src, e, picked, ev)
  local foe, t = self:Other(seat), picked
  for _ = 1, 30 do
    if t == nil then return end
    local m = self:Find(s, foe, t.id)
    self:Damage(s, t, e.value, ev)
    if m == nil or m.hp > 0 then return end
    self:Sweep(s, ev)
    t = self:FixedTargets(s, seat, nil, "random_enemy")[1] or { seat = foe, id = 0 }
  end
end

-- 조건에 맞는 카드 번호를 번호 순서로 모은다
function E:Pool(ok)
  local out = {}
  for id, c in pairs(self.Cards) do if not c.token and ok(c) then out[#out + 1] = id end end
  table.sort(out)
  return out
end

-- 손패에 무작위 카드를 넣는다. kind 로 종류를, rarity 로 등급을 고르고 MP 를 cut 줄인다. value 가 없으면 가득 찰 때까지
function E.BIG.gift(self, s, seat, src, e, picked, ev)
  local pool = self:Pool(function(c)
    return (e.kind == nil or c.type == e.kind) and (e.rarity == nil or c.rarity == e.rarity) and (s.cast == nil or c.id ~= s.cast.id)
  end)
  local p, n = s.seats[seat], e.value or self.RULES.maxHand
  while n > 0 and #p.hand < self.RULES.maxHand do
    n = n - 1
    self:ReturnCard(s, seat, pool[self:Rand(s, #pool)], ev)
    p.hand[#p.hand].cut = e.cut
  end
end

-- 내 몬스터가 value 턴 동안 자리를 비웠다가 능력치 mul 배로 돌아온다
function E.BIG.train(self, s, seat, src, e, picked, ev)
  local p = s.seats[seat]
  local m, i = self:Find(s, seat, picked.id)
  table.remove(p.board, i)
  p.away = p.away or {}
  p.away[#p.away + 1] = { m = m, left = e.value, mul = e.mul }
  self:Emit(ev, { t = "away", seat = seat, uid = m.uid, value = e.value })
end

-- 자리를 비운 몬스터가 돌아올 때가 됐는지 본다. 전장이 가득 차 있으면 다음 턴까지 기다린다
function E:ComeBack(s, seat, ev)
  local p, rest = s.seats[seat], {}
  for _, a in ipairs(p.away or {}) do
    a.left = a.left - 1
    if a.left <= 0 and #p.board < self.RULES.maxBoard then
      local m = a.m
      m.atk = m.atk * a.mul; m.hp = m.hp * a.mul; m.maxHp = m.maxHp * a.mul; m.fresh = false; m.attacks = 0; m.frozen = nil
      p.board[#p.board + 1] = m
      self:Emit(ev, { t = "comeback", seat = seat, uid = m.uid, card = m.id, atk = m.atk, hp = m.hp })
    else rest[#rest + 1] = a end
  end
  if p.away then p.away = #rest > 0 and rest or nil end
end

-- 이번 턴에 공격하지 않았으면 능력치가 두 배 (공격력과 HP 는 99 까지)
function E.BIG.nap(self, s, seat, src, e, picked, ev)
  if src.attacks > 0 then return end
  src.atk = math.min(99, src.atk * 2); src.hp = math.min(99, src.hp * 2); src.maxHp = math.min(99, src.maxHp * 2)
  self:Emit(ev, { t = "buff", seat = seat, uid = src.uid, atk = src.atk, hp = src.hp })
end

-- 큐브: 서로 다른 무작위 키워드 value 개
E.CUBE = { "taunt", "charge", "shield", "stealth", "double", "drain", "revive" }
function E.BIG.cube(self, s, seat, src, e, picked, ev)
  local m, pool = self:Find(s, seat, picked.id), self:Copy(self.CUBE)
  for _ = 1, e.value do
    local k = table.remove(pool, self:Rand(s, #pool))
    m.kw[k] = true
    self:Emit(ev, { t = "keyword", seat = seat, uid = m.uid, kw = k })
  end
end

-- 강화: 성공할 때마다 +value/+value. 확률은 100% 에서 시작해 10%p 씩 내려가고, boom 번 이상 성공한 뒤 실패하면 터진다
function E.BIG.star(self, s, seat, src, e, picked, ev)
  local m, n = self:Find(s, seat, picked.id), 0
  while self:Rand(s, 100) <= 100 - n * 10 do
    n = n + 1
    m.atk = m.atk + e.value; m.hp = m.hp + e.value; m.maxHp = m.maxHp + e.value
    self:Emit(ev, { t = "star", seat = seat, uid = m.uid, value = n, atk = m.atk, hp = m.hp })
  end
  self:Emit(ev, { t = "fail", seat = seat, uid = m.uid })
  if n >= e.boom then m.hp = 0; self:Emit(ev, { t = "destroy", seat = seat, uid = m.uid }) end
end

-- 내 몬스터를 MP 가 value 높은 무작위 몬스터로 바꾼다 (없으면 그 아래에서 가장 높은 것). 공격 기회는 그대로
function E.BIG.evolve(self, s, seat, src, e, picked, ev)
  local m, i = self:Find(s, seat, picked.id)
  local pool, n = {}, self.Cards[m.id].cost + e.value
  while #pool == 0 and n >= 0 do
    pool = self:Pool(function(c) return c.type == "monster" and c.cost == n end)
    n = n - 1
  end
  self:Transform(s, seat, m, pool[self:Rand(s, #pool)], ev)
  local x = s.seats[seat].board[i]
  x.fresh = m.fresh; x.attacks = m.attacks
end

-- MP 가 value 이하인 무작위 몬스터로 전장을 채운다
function E.BIG.park(self, s, seat, src, e, picked, ev)
  local pool = self:Pool(function(c) return c.type == "monster" and c.cost <= e.value end)
  while self:Summon(s, seat, pool[self:Rand(s, #pool)], ev) do end
end

-- 덱에서 무작위 몬스터 value 마리를 바로 소환하고 이번 턴 신속을 준다
function E.BIG.recruit(self, s, seat, src, e, picked, ev)
  local p = s.seats[seat]
  for _ = 1, e.value do
    local at = {}
    for i, h in ipairs(p.deck) do if self.Cards[h.id].type == "monster" then at[#at + 1] = i end end
    if #at == 0 or #p.board >= self.RULES.maxBoard then return end
    local m = self:Summon(s, seat, table.remove(p.deck, at[self:Rand(s, #at)]).id, ev)
    m.tempRush = true
    self:Emit(ev, { t = "keyword", seat = seat, uid = m.uid, kw = "rush" })
  end
end

-- 가위바위보: 이기면 상대 캐릭터에 피해 value, 지면 내 캐릭터에 피해 hurt, 비기면 다시
function E.BIG.rps(self, s, seat, src, e, picked, ev)
  local n = 3
  while n == 3 do
    n = self:Rand(s, 3)
    self:Emit(ev, { t = "rps", seat = seat, value = n })       -- 1 이김, 2 짐, 3 비김
  end
  if n == 1 then self:Damage(s, { seat = self:Other(seat), id = 0 }, e.value, ev)
  else self:Damage(s, { seat = seat, id = 0 }, e.hurt, ev) end
end

-- 가장 약한(공격력+HP) 적 몬스터 하나를 삼켜 공격력과 HP 를 얻는다. 드롭은 없고 주인의 쓰러진 목록에도 안 들어간다
function E:Devour(s, seat, src, ev)
  local b, best = s.seats[self:Other(seat)].board, nil
  for i, o in ipairs(b) do
    if o.hp > 0 and (best == nil or o.atk + o.hp < b[best].atk + b[best].hp) then best = i end
  end
  if best == nil then return end
  local o = table.remove(b, best)
  src.atk = src.atk + o.atk; src.hp = src.hp + o.hp; src.maxHp = src.maxHp + o.hp
  self:Emit(ev, { t = "merge", seat = seat, uid = src.uid, from = o.uid, atk = src.atk, hp = src.hp })
end

-- 쓰러진 자리에서 절반 크기(올림) 둘로 갈라진다. 1/1 은 더 갈라지지 않는다
function E:Split(s, seat, src, ev)
  if src.atk <= 1 and src.maxHp <= 1 then return end
  for _ = 1, 2 do
    local m = self:Summon(s, seat, src.id, ev)
    if m == nil then return end
    m.part = true
    m.atk = math.ceil(src.atk / 2); m.hp = math.ceil(src.maxHp / 2); m.maxHp = m.hp
    self:Emit(ev, { t = "buff", seat = seat, uid = m.uid, atk = m.atk, hp = m.hp })
  end
end

function E:Transform(s, seat, m, card, ev)
  local _, i = self:Find(s, seat, m.uid)
  table.remove(s.seats[seat].board, i)
  self:Emit(ev, { t = "transform", seat = seat, uid = m.uid, card = card })
  self:Summon(s, seat, card, ev, i)
end

function E:ReturnCard(s, seat, id, ev)
  local p = s.seats[seat]
  if #p.hand >= self.RULES.maxHand then return end
  local h = { uid = self:NewUid(s), id = id }
  p.hand[#p.hand + 1] = h
  self:Emit(ev, { t = "draw", seat = seat, uid = h.uid, card = id })
end

-- 상대 손패의 무작위 카드 1장을 복사해 온다. 상대 카드는 그대로 있다
function E:StealCopy(s, seat, ev)
  local f = s.seats[self:Other(seat)].hand
  if #f == 0 then return end
  self:ReturnCard(s, seat, f[self:Rand(s, #f)].id, ev)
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
    if not (p.limit and p.played >= p.limit) and self:CostOf(h, p) <= p.mp and (c.type ~= "monster" or #p.board < self.RULES.maxBoard) then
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
    p.mp = p.mp - self:CostOf(h, p)
    p.played = (p.played or 0) + 1
    self:Emit(ev, { t = "play", seat = seat, uid = h.uid, card = h.id, target = a.target })
    if c.type == "monster" then
      local m = self:Summon(s, seat, h.id, ev, a.pos)     -- pos 는 전장에서 몇째 자리에 설지. 없으면 맨 끝
      self:Fire(s, seat, m, "enter", a.target, ev)
    else
      s.cast = { id = h.id, cut = h.cut or 0 }
      for _, e in ipairs(c.effects or {}) do self:Run(s, seat, nil, e, a.target, ev) end
      s.cast = nil
      if not c.token then p.used = p.used or {}; p.used[#p.used + 1] = h.id end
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
    self:Sweep(s, ev)
    if a.target.id ~= 0 and self:Find(s, seat, m.uid) and not self:Find(s, a.target.seat, a.target.id) then
      self:Fire(s, seat, m, "kill", nil, ev)
    end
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
                   board = self:Copy(p.board), infinity = p.infinity, bless = p.bless, undying = p.undying,
                   limited = p.limit ~= nil and p.played >= p.limit }   -- 시간이 멈춰 카드를 더 낼 수 없는지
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
