-- 규칙 AI: 둘 수 있는 수를 하나씩 미리 둬 보고, 판의 점수가 가장 좋아지는 수를 고른다.
-- 카드 이름을 보지 않으므로 카드가 바뀌어도 그대로 쓸 수 있다.
local A = {}

A.LEVEL = { easy = { miss = 45, noise = 6 }, normal = { miss = 0, noise = 0 } }
A.KW = { taunt = 1.2, shield = 1.6, rush = 0, charge = 0.3, revive = 1.5, stealth = 1.0, double = 2.0, drain = 1.5 }

-- 드롭과 턴 끝 효과의 어림값. 디스펠을 언제 쓸지도 이 값으로 정해진다
A.ON = { death = 1.5, turn_end = 2.5, turn_start = 2.0, attack = 1.5, hurt = 1.2, kin_death = 1.5, skill = 1.5, kin_shield = 1.0, kill = 1.0, guard_death = 1.0 }

function A:MonsterScore(E, m)
  local temp = m.tempAtk or 0
  local v = (m.atk - temp) * 1.2 + m.hp * 0.9 + 0.6
  -- 이번 턴만 가는 효과는 아직 공격할 수 있는 몬스터에게만 값이 있다
  if m.attacks == 0 and not m.frozen then
    if not m.fresh or m.kw.rush or m.kw.charge or m.tempRush then v = v + temp * 0.8 end
    if m.tempRush and m.fresh and not (m.kw.rush or m.kw.charge) then v = v + m.atk * 0.5 end
  end
  if not m.silenced then
    for _, e in ipairs(E.Cards[m.id].effects or {}) do 
      v = v + (self.ON[e.on] or 0)
      if e.on == "death" and e.op == "summon" then v = v + 2.5 * (e.value or 1) - 1.5 end
      if e.op == "split" then v = v + (m.atk + m.maxHp) * 0.6 end
      if e.op == "spit" then v = v + #(m.eaten or {}) * 2.5 end
      if e.op == "nap" and m.attacks == 0 then v = v + m.atk + m.hp end
    end
    if E.Cards[m.id].aura then v = v + 2.5 end
  end
  for k in pairs(m.kw) do
    v = v + (self.KW[k] or 0.5)
    if k == "shield" or k == "stealth" then v = v + (m.atk - temp) * 0.4 end
  end
  if m.frozen then v = v - m.atk * 0.6 end
  if m.infect then v = v - 3 end
  if m.poison then v = v - math.min(m.poison * 1.5, v) end
  return v
end

function A:HeroScore(hp)
  if hp <= 0 then return -1000 end
  local v = hp * 0.45
  if hp < 15 then v = v - (15 - hp) * 0.5 end
  if hp < 7 then v = v - (7 - hp) * 1.2 end
  return v
end

function A:Score(E, s, me)
  local foe = 3 - me
  local a, b = s.seats[me], s.seats[foe]
  if b.hp <= 0 and a.hp > 0 then return 1000 end
  local v = self:HeroScore(a.hp) - self:HeroScore(b.hp)
  for _, m in ipairs(a.board) do v = v + self:MonsterScore(E, m) end
  for _, m in ipairs(b.board) do v = v - self:MonsterScore(E, m) end
  for _, h in ipairs(a.hand) do
    if E.Cards[h.id].token then v = v + 0.8 else v = v + 1.4 + (E.Cards[h.id].cost + (h.cut or 0)) * 0.25 end
  end
  if #a.deck == 0 then v = v - 3 end
  if b.limitNext then v = v + 3 end
  if a.infinity then v = v + 3 + a.infinity end
  if a.bless then v = v + a.bless * 5 end
  if b.bless then v = v - b.bless * 5 end
  for _, x in ipairs(a.away or {}) do v = v + (x.m.atk + x.m.hp) * 2 / x.left ^ 0.5 end
  if a.undying and a.hp < 15 then v = v + 6 end
  return v
end

-- 수를 미리 둬 본다. 무작위가 섞인 수는 실제 결과를 훔쳐보지 않도록 다른 난수로 여러 번 두고 평균을 낸다
function A:Try(E, s, me, a)
  local c = E:Copy(s)
  E:Do(c, me, a, nil)
  if c.seed == s.seed then return c, self:Score(E, c, me) end
  local sum = 0
  for i = 1, self.SAMPLES do
    c = E:Copy(s)
    c.seed = (s.nextUid * 7919 + i * 104729) % 2147483646 + 1
    E:Do(c, me, a, nil)
    sum = sum + self:Score(E, c, me)
  end
  return c, sum / self.SAMPLES
end
A.SAMPLES = 5

-- 이번 턴 MP 를 늘리는 카드인지 (늘린 MP 로 다음 수까지 봐야 가치를 알 수 있다)
function A:GivesMp(E, s, me, a)
  if a.type ~= "play" then return false end
  for _, h in ipairs(s.seats[me].hand) do
    if h.uid == a.uid then
      for _, e in ipairs(E.Cards[h.id].effects or {}) do
        if e.op == "mp" then return true end
      end
    end
  end
  return false
end

function A:Best(E, s, me, legal, base, deep)
  local best, score = { type = "end" }, 0.05
  for _, a in ipairs(legal) do
    if a.type ~= "end" then
      local c, v = self:Try(E, s, me, a)
      v = v - base
      if deep and v > -20 and c.phase == "play" and self:GivesMp(E, s, me, a) then
        local _, more = self:Best(E, c, me, E:Legal(c), base + v, false)
        v = v + more - 0.8
      end
      if v > score then best, score = a, v end
    end
  end
  return best, score
end

-- 상대를 이번 턴에 쓰러뜨릴 수 있으면 그 공격을 돌려준다
function A:Lethal(E, s, me, legal)
  local foe, sum, first = 3 - me, 0, nil
  for _, a in ipairs(legal) do
    if a.type == "attack" and a.target.id == 0 then
      local m = E:Find(s, me, a.uid)
      local n = 1
      if m.kw.double then n = 2 - m.attacks end
      sum = sum + m.atk * n
      first = first or a
    end
  end
  if first and sum >= s.seats[foe].hp then return first end
  return nil
end

-- rnd(n): 1..n 난수 함수. 판의 난수와 따로 써야 같은 판을 다시 재현할 수 있다
function A:Decide(E, s, me, level, rnd)
  local legal = E:Legal(s)
  local L = self.LEVEL[level or "normal"]
  if L.miss > 0 and rnd(100) <= L.miss then return legal[rnd(#legal)] end
  local kill = self:Lethal(E, s, me, legal)
  if kill then return kill end
  return (self:Best(E, s, me, legal, self:Score(E, s, me), true))
end

-- 손패 교체: 비싼 카드를 바꾼다
function A:MulliganPick(E, s, me)
  local out = {}
  for _, h in ipairs(s.seats[me].hand) do
    if E.Cards[h.id].cost >= 4 then out[#out + 1] = h.uid end
  end
  return out
end

return A
