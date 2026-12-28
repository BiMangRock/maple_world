-- AI 끼리 붙인다. 매 행동 뒤 판이 규칙에 맞는지 확인한다
local E, A, D = dofile(ROOT .. "engine.lua"), dofile(ROOT .. "ai.lua"), dofile(ROOT .. "cards.lua")
E:Load(D)
local normal = {}
for _, c in ipairs(D.cards) do if not c.token then normal[#normal + 1] = c end end
local function gen(seed)
  local x = seed * 7919 % 2147483647 + 1
  return function(n) x = x * 16807 % 2147483647; return x % n + 1 end
end
local function randomDeck(rnd)
  local d, n = {}, {}
  while #d < 30 do
    local c = normal[rnd(#normal)]
    if (n[c.id] or 0) < D.rarity[c.rarity].copies then n[c.id] = (n[c.id] or 0) + 1; d[#d + 1] = c.id end
  end
  return d
end
local function play(seed, d1, d2, l1, l2, first, used)
  local s = E:NewGame { decks = { d1, d2 }, seed = seed, first = first }
  local rnd = gen(seed)
  for i = 1, 2 do E:Mulligan(s, i, A:MulliganPick(E, s, i)) end
  local lv, sig, acts = { l1, l2 }, 0, 0
  while s.phase == "play" do
    local me = s.turn
    local a = A:Decide(E, s, me, lv[me], rnd)
    if a.type == "play" and used then for _, h in ipairs(s.seats[me].hand) do if h.uid == a.uid then used[h.id .. ":" .. me] = true end end end
    local ok, ev = E:Apply(s, me, a)
    if not ok then error("불법 행동: " .. ev) end
    acts = acts + 1; if acts > 5000 then error("끝나지 않음") end
    for i = 1, 2 do
      local p = s.seats[i]
      if #p.board > 7 or #p.hand > 10 or p.mp < 0 or p.maxMp > 10 or p.hp > p.maxHp then error("범위를 벗어남") end
      for _, m in ipairs(p.board) do
        if m.hp <= 0 or m.hp > m.maxHp or m.atk < 0 then error("몬스터 수치 오류 " .. m.id) end
        if m.tempAtk and i ~= s.turn then error("이번 턴 효과가 남음") end
        sig = (sig * 31 + m.uid * 7 + m.hp) % 1000000007
      end
      sig = (sig * 31 + p.hp + 100) % 1000000007
    end
  end
  return s, sig, acts
end
-- mode: "theme" 테마 덱끼리 / "random" 무작위 덱끼리. "키=값,..." 을 돌려준다
function RUN(from, to, l1, l2, mode)
  local r = { games=0, first=0, draw=0, turns=0, acts=0, seat1=0 }
  local function add(k, v) r[k] = (r[k] or 0) + v end
  local N = #D.decks
  for g = from, to do
    local rnd, i, j, d1, d2 = gen(g * 31 + 5), 0, 0, nil, nil
    if mode == "random" then d1, d2 = randomDeck(rnd), randomDeck(rnd)
    else i, j = g % N + 1, math.floor(g / N) % N + 1; d1, d2 = D.decks[i].cards, D.decks[j].cards end
    local first = math.floor(g / (N * N)) % 2 + 1
    local used = {}
    local s, sig, acts = play(g, d1, d2, l1, l2, first, used)
    if g % 50 == 0 then local _, again = play(g, d1, d2, l1, l2, first); if again ~= sig then error("같은 seed 인데 결과가 다름") end end
    add("games", 1); add("turns", s.turnNo); add("acts", acts)
    if s.winner == 0 then add("draw", 1) else
      if s.winner == s.first then add("first", 1) end
      if s.winner == 1 then add("seat1", 1) end
      if i ~= j then
        local w = s.winner == 1 and i or j
        add("dn" .. i, 1); add("dn" .. j, 1); add("dw" .. w, 1)
        add("m" .. i .. "_" .. j, 1); add("m" .. j .. "_" .. i, 1); add("w" .. w .. "_" .. (i + j - w), 1)
      end
      for k in pairs(used) do
        local c, seat = k:match("(%d+):(%d)")
        add("cn" .. c, 1); if tonumber(seat) == s.winner then add("cw" .. c, 1) end
      end
    end
  end
  local out = {}
  for k, v in pairs(r) do out[#out + 1] = k .. "=" .. v end
  return table.concat(out, ",")
end
