-- 규칙 시험. ROOT 는 run.py 가 넣어 준다
local E, A, D = dofile(ROOT .. "engine.lua"), dofile(ROOT .. "ai.lua"), dofile(ROOT .. "cards.lua")
local function card(t) D.cards[#D.cards + 1] = t end
-- 아직 카드가 없는 기능(드롭, 파티, 은신, 더블 어택, 드레인)을 시험용 카드로 확인한다
card { id=901, name="드롭", type="monster", rarity="normal", cost=1, atk=1, hp=1, effects={ { on="death", op="summon", card=902, value=2 } } }
card { id=902, name="조각", type="monster", token=true, cost=1, atk=1, hp=1, tribes={ "슬라임" } }
card { id=903, name="파티", type="monster", rarity="legendary", cost=1, atk=1, hp=1, tribes={ "슬라임" }, effects={ { on="enter", op="buff", value=2, target="self", need="party" } } }
card { id=904, name="은신", type="monster", rarity="normal", cost=1, atk=2, hp=2, kw={ "stealth" } }
card { id=905, name="더블", type="monster", rarity="normal", cost=1, atk=2, hp=9, kw={ "double", "drain", "charge" } }
card { id=906, name="턴끝", type="monster", rarity="normal", cost=1, atk=0, hp=3, effects={ { on="turn_end", op="damage", value=1, target="enemy_hero" } } }
card { id=907, name="버섯왕", type="monster", rarity="legendary", cost=1, atk=6, hp=6, tribes={ "버섯" }, effects={ { on="enter", op="raise", value=7, tribe="버섯", full=true }, { on="enter", op="buff", value=1, target="all_allies", per="kin" } } }
card { id=908, name="반응", type="monster", rarity="normal", cost=1, atk=1, hp=9, tribes={ "버섯" }, effects={ { on="hurt", op="buff", target="self", atk=1, hp=0 }, { on="kin_death", op="draw", value=1 }, { on="skill", op="heal", value=1, target="my_hero" }, { on="attack", op="damage", value=1, target="enemy_hero" }, { on="turn_start", op="mp", value=1 } } }
E:Load(D)
local id = {}
for _, c in ipairs(D.cards) do id[c.name] = c.id end
local n = 0
local function ok(c, m) n = n + 1; if not c then error("실패: " .. m, 2) end end
local function game()
  local s = E:NewGame { decks = { D.decks[1].cards, D.decks[2].cards }, seed = 7, first = 1 }
  ok(#s.seats[1].hand == 3 and #s.seats[2].hand == 4, "시작 손패")
  E:Mulligan(s, 1, {}); E:Mulligan(s, 2, {})
  ok(s.phase == "play" and s.turn == 1 and s.seats[1].mp == 1 and #s.seats[1].hand == 4, "첫 턴")
  ok(#s.seats[2].hand == 5 and s.seats[2].hand[5].id == 100, "후공 카드")
  s.seats[1].hand = {}; s.seats[2].hand = {}; s.seats[1].mp = 10; s.seats[1].maxMp = 10
  return s
end
local function put(s, seat, name, awake) local m = E:Summon(s, seat, id[name]); m.fresh = not awake; return m end
local function give(s, seat, name) local h = { uid = E:NewUid(s), id = id[name] }; table.insert(s.seats[seat].hand, h); return h.uid end
local function play(s, name, t) local u = give(s, 1, name); return E:Apply(s, 1, { type="play", uid=u, target=t }) end
local function T(seat, m) return { seat = seat, id = m and m.uid or 0 } end
local function hit(s, m, t) return E:Apply(s, 1, { type="attack", uid=m.uid, target=t }) end

local function pow(m) return m.atk .. "/" .. m.hp end
local function names(s, seat) local t = {}; for _, m in ipairs(s.seats[seat].board) do t[#t + 1] = E.Cards[m.id].name end; return table.concat(t, ",") end

-- 카드 97장 모두: 전장에 양쪽 몬스터가 있을 때 낼 수 있고, MP 가 비용만큼 준다
local seen = 0
for _, c in ipairs(D.cards) do if c.id <= 99 or (c.id >= 110 and c.id <= 124) or (c.id >= 127 and c.id <= 144) or (c.id >= 146 and c.id <= 152) then
  seen = seen + 1
  local s = game(); s.seats[1].hand = {}; put(s, 1, "이블아이"); put(s, 2, "예티")
  local u = give(s, 1, c.name); local found
  for _, a in ipairs(E:Legal(s)) do if a.uid == u then found = a; break end end
  ok(found, c.name .. " 낼 수 있음"); ok(E:Apply(s, 1, found), c.name)
  local gain = c.name == "크로노스" and 3 or 0
  ok(s.seats[1].mp == (c.name == "메소 익스플로젼" and 0 or 10 - c.cost + gain), c.name .. " MP")
  if c.type == "monster" then local m; for _, x in ipairs(s.seats[1].board) do if m == nil and x.id == c.id then m = x end end; ok(m and (c.name == "머쉬맘" or c.name == "믹스골렘" or c.name == "킹슬라임" or c.name == "돌의 정령" or (m.atk == c.atk and m.hp == c.hp)), c.name .. " 능력치") end
end end
ok(seen == 139, "카드 139장")

local s, a, b, r = game()
a = put(s, 1, "주황버섯"); ok(not hit(s, a, T(2)), "나온 턴 공격 불가")
ok(play(s, "헤이스트") and #s.seats[1].hand == 1, "헤이스트와 드로우"); ok(not hit(s, a, T(2)), "신속은 캐릭터 공격 불가")
b = put(s, 2, "이블아이"); ok(hit(s, a, T(2, b)) and b.hp == 2 and #s.seats[1].board == 0, "신속으로 몬스터 공격, 서로 피해")
s = game(); a = put(s, 1, "주황버섯", true); b = put(s, 2, "초록버섯"); b.hp = 9; hit(s, a, T(2, b)); ok(not hit(s, a, T(2, b)), "한 번만 공격")
s = game(); a = put(s, 1, "주황버섯"); play(s, "헤이스트"); E:Apply(s, 1, { type="end" }); ok(a.tempRush == nil, "신속은 턴이 끝나면 사라짐")
s = game(); a = put(s, 1, "주황버섯", true); b = put(s, 2, "스텀프"); r = put(s, 2, "예티")
ok(not hit(s, a, T(2)) and not hit(s, a, T(2, r)) and hit(s, a, T(2, b)) and #s.seats[2].board == 1, "길막기"); ok(s.seats[2].hp == 30, "캐릭터 무사")
s = game(); a = put(s, 1, "주황버섯", true); b = put(s, 2, "아이언호그"); hit(s, a, T(2, b)); ok(b.hp == 3 and not b.kw.shield and a.hp == 1, "보호막")
s = game(); play(s, "레드 와이번"); ok(hit(s, s.seats[1].board[1], T(2)) and s.seats[2].hp == 26, "기습")
s = game(); a = put(s, 1, "좀비버섯"); play(s, "플레임 오브", T(1, a)); a = s.seats[1].board[1]; ok(a.hp == 1 and not a.kw.revive and #s.seats[1].grave == 0, "부활"); play(s, "플레임 오브", T(1, a)); ok(#s.seats[1].board == 0 and #s.seats[1].grave == 1, "부활은 한 번")
s = game(); b = put(s, 2, "예티", true); ok(play(s, "콜드 빔", T(2, b)) and b.frozen and b.hp == 6, "빙결"); E:Apply(s, 1, { type="end" }); ok(#E:AttackTargets(s, 2, b) == 0, "빙결이면 공격 불가"); E:Apply(s, 2, { type="end" }); ok(not b.frozen, "빙결 풀림")
s = game(); b = put(s, 2, "다크 스톤골렘"); ok(play(s, "디스펠", T(2, b)) and not b.kw.taunt and not b.kw.drain, "디스펠")
s = game(); a = put(s, 2, "우는 파란버섯"); r = #s.seats[2].hand; play(s, "디스펠", T(2, a)); play(s, "플레임 오브", T(2, a)); ok(#s.seats[2].hand == r, "디스펠은 드롭도 없앰")
s = game(); b = put(s, 2, "슬라임"); ok(not play(s, "암살", T(2, b)), "암살은 공격력 5부터"); b = put(s, 2, "예티"); b.kw.shield = true; s.seats[1].hand = {}; ok(play(s, "암살", T(2, b)) and #s.seats[2].board == 1, "암살은 보호막 무시")
s = game(); a = put(s, 2, "달팽이"); b = put(s, 2, "예티"); play(s, "썬더 볼트"); ok(#s.seats[2].board == 1 and b.hp == 5, "썬더 볼트")
s = game(); s.seats[1].hp = 27; play(s, "힐", T(1)); ok(s.seats[1].hp == 30, "회복은 최대까지")
s = game(); a = put(s, 2, "리치"); play(s, "힐", T(2, a)); ok(a.hp == 4, "힐은 언데드에게 피해 3"); b = put(s, 1, "예티"); b.hp = 1; play(s, "힐", T(1, b)); ok(b.hp == 6, "힐은 다른 몬스터를 회복")
s = game(); a = put(s, 1, "달팽이"); r = give(s, 1, "돼지"); ok(not E:Apply(s, 1, { type="play", uid=r, target=T(2) }), "잘못된 대상 거부"); s.seats[1].hand = {}; play(s, "돼지", T(1, a)); ok(pow(a) == "2/3" and a.maxHp == 3, "강화")
s = game(); for _ = 1, 7 do put(s, 1, "달팽이") end; ok(not play(s, "달팽이"), "전장 7칸")
s = game(); s.seats[1].mp = 0; ok(not play(s, "달팽이"), "MP 부족"); ok(not E:Apply(s, 2, { type="end" }), "상대 턴에는 행동 불가")
s = game(); s.seats[1].deck = {}; play(s, "홀리 심볼"); ok(s.seats[1].hp == 27, "빈 덱에서 뽑으면 1, 2 피해")
s = game(); for _ = 1, 10 do give(s, 1, "예티") end; r = #s.seats[1].deck; E:Draw(s, 1, 1); ok(#s.seats[1].hand == 10 and #s.seats[1].deck == r - 1, "손패 10장")
s = game(); s.seats[2].hp = 6; play(s, "파워 스트라이크", T(2)); ok(s.phase == "over" and s.winner == 1 and #E:Legal(s) == 0, "승리")
s = game(); a = put(s, 1, "드롭"); play(s, "플레임 오브", T(1, a)); ok(#s.seats[1].board == 2, "드롭 소환"); play(s, "파티"); ok(s.seats[1].board[3].atk == 3, "파티 발동")
s = game(); play(s, "파티"); ok(s.seats[1].board[1].atk == 1, "혼자면 파티 없음")
s = game(); a = put(s, 1, "주황버섯", true); b = put(s, 2, "은신"); ok(not hit(s, a, T(2, b)) and not play(s, "플레임 오브", T(2, b)), "은신"); s.seats[1].hand = {}; ok(hit(s, a, T(2)), "은신은 길을 막지 않음")
s = game(); s.seats[1].hp = 20; play(s, "더블"); a = s.seats[1].board[1]; ok(hit(s, a, T(2)) and hit(s, a, T(2)) and not hit(s, a, T(2)) and s.seats[1].hp == 24 and s.seats[2].hp == 26, "더블 어택과 흡수")
s = game(); put(s, 1, "턴끝"); E:Apply(s, 1, { type="end" }); ok(s.seats[2].hp == 29 and s.turn == 2, "턴 끝 효과")

-- 테마 카드
s = game(); a = put(s, 1, "스포아"); b = put(s, 1, "슬라임"); r = put(s, 1, "초록버섯"); play(s, "플레임 오브", T(1, a)); ok(pow(r) == "3/4" and pow(b) == "2/2", "스포아는 버섯만 강화")
s = game(); play(s, "주황버섯"); ok(names(s, 1) == "주황버섯,아기 주황버섯", "주황버섯")
s = game(); s.seats[1].grave = { id["이블아이"] }; put(s, 1, "리치"); E:Apply(s, 1, { type="end" }); ok(#s.seats[1].board == 1, "리치는 언데드만"); s = game(); s.seats[1].grave = { id["스켈독"] }; put(s, 1, "리치"); E:Apply(s, 1, { type="end" }); b = s.seats[1].board[2]; ok(b.id == id["스켈독"] and b.hp == 1 and not b.kw.revive, "리치")
s = game(); a = put(s, 1, "작은 슬라임"); play(s, "플레임 오브", T(1, a)); ok(#s.seats[1].grave == 0, "토큰은 되살리지 않음")
s = game(); play(s, "자쿰"); a = put(s, 2, "예티", true); s.turn = 2; r = E:AttackTargets(s, 2, a); ok(#r == 4 and #s.seats[1].board == 5, "자쿰은 팔부터")
s = game(); play(s, "주니어 발록"); ok(s.seats[1].hp == 26 and hit(s, s.seats[1].board[1], T(2)), "주니어 발록")
s = game(); a = put(s, 2, "아이언호그"); play(s, "더블 샷", T(2, a)); ok(a.hp == 1 and not a.kw.shield, "더블 샷")
s = game(); a = put(s, 1, "타우로스피어"); a.atk = 9; play(s, "미스틱 도어", T(1, a)); r = s.seats[1].hand[1]; ok(#s.seats[1].board == 0 and r.id == id["타우로스피어"] and E:CostOf(r) == 4 and #s.seats[1].grave == 0, "미스틱 도어"); r = s.seats[1].mp; ok(E:Apply(s, 1, { type="play", uid=s.seats[1].hand[1].uid }) and s.seats[1].mp == r - 4 and s.seats[1].board[1].atk == 4, "줄어든 비용")
s = game(); a = put(s, 1, "주황버섯", true); play(s, "샤프 아이즈"); ok(a.atk == 5 and hit(s, a, T(2)) and s.seats[2].hp == 25, "샤프 아이즈"); E:Apply(s, 1, { type="end" }); ok(a.atk == 3 and a.tempAtk == nil, "샤프 아이즈는 이번 턴만")
local got = {}; for i = 1, 200 do s = game(); s.seed = i * 7777; play(s, "럭키 세븐", T(2)); got[30 - s.seats[2].hp] = true end; r = 0; for k in pairs(got) do r = r + 1; ok(k >= 1 and k <= 7, "럭키 세븐 범위") end; ok(r == 7, "럭키 세븐은 1부터 7까지")
s = game(); s.seats[1].grave = { id["초록버섯"], id["예티"], id["뿔버섯"] }; a = put(s, 1, "달팽이"); play(s, "버섯왕"); ok(#s.seats[1].board == 4 and #s.seats[1].grave == 1 and pow(a) == "4/5" and pow(s.seats[1].board[2]) == "9/9", "쓰러진 버섯을 모두 되살리고 버섯 수만큼 강화")
s = game(); a = put(s, 1, "반응", true); s.seats[1].hp = 20; play(s, "플레임 오브", T(1, a)); ok(pow(a) == "2/6" and s.seats[1].hp == 21, "피해를 받을 때, 스킬을 낼 때"); b = put(s, 1, "뿔버섯"); b.hp = 1; r = #s.seats[1].hand; play(s, "플레임 오브", T(1, b)); ok(#s.seats[1].hand == r + 1, "같은 종족이 쓰러질 때"); hit(s, a, T(2)); ok(s.seats[2].hp == 27, "공격한 뒤"); E:Apply(s, 1, { type="end" }); E:Apply(s, 2, { type="end" }); ok(s.seats[1].mp == s.seats[1].maxMp + 1, "턴 시작")
-- 덱 검사
for _, x in ipairs(D.decks) do ok(E:CheckDeck(x.cards) == nil, x.name .. " 덱") end
local d = E:Copy(D.decks[1].cards); d[30] = d[1]; d[29] = d[1]; d[28] = d[1]; ok(E:CheckDeck(d), "3장 거부"); d[30] = 100; ok(E:CheckDeck(d), "토큰 거부"); d = E:Copy(D.decks[1].cards); d[29] = 903; d[30] = 903; ok(E:CheckDeck(d), "등급별 장수"); d[30] = nil; ok(E:CheckDeck(d), "29장 거부")
-- 숨김 정보
s = game(); give(s, 2, "예티"); local v = E:ViewFor(s, 1); ok(v.seats[2].hand == nil and v.seats[2].handCount == 1 and v.seats[1].deck == nil and v.seed == nil, "상대 손패 숨김")
ok(E:EventsFor({ { t="draw", seat=2, card=5, uid=9 } }, 1)[1].card == nil, "상대가 뽑은 카드 숨김")
-- 두 번째 판 카드 (레전드리와 새 효과)
local function kill(s, seat, m) m.hp = 0; E:Sweep(s, nil) end
s = game(); s.seats[1].grave = { id["뿔버섯"], id["예티"], id["파란버섯"] }; a = put(s, 1, "돼지"); play(s, "머쉬맘"); b = s.seats[1].board
ok(#b == 4 and pow(a) == "5/4" and pow(b[2]) == "9/9" and #s.seats[1].grave == 1, "머쉬맘: 버섯 둘 부활, 버섯 셋이라 모두 +3/+3")
s = game(); a = put(s, 1, "초록버섯"); play(s, "블루머쉬맘"); ok(a.kw.shield and s.seats[1].board[2].kw.shield, "블루머쉬맘 보호막"); play(s, "플레임 오브", T(1, a)); ok(a.hp == 3 and names(s, 1) == "초록버섯,블루머쉬맘,아기 주황버섯", "보호막이 깨지면 아기 버섯")
s = game(); a = put(s, 2, "달팽이"); play(s, "좀비머쉬맘"); kill(s, 2, a); ok(#s.seats[2].board == 0 and names(s, 1) == "좀비머쉬맘,좀비버섯", "감염")
s = game(); a = put(s, 2, "달팽이"); put(s, 2, "예티"); put(s, 1, "버블링"); put(s, 1, "예티"); put(s, 1, "슬라임"); play(s, "킹슬라임"); b = s.seats[1].board[2]
ok(#s.seats[1].board == 2 and #s.seats[2].board == 1 and pow(b) == (E.Cards[b.id].atk + 4) .. "/" .. (E.Cards[b.id].hp + 6), "킹슬라임 삼키기"); kill(s, 1, b); ok(names(s, 1) == "예티,버블링,슬라임", "킹슬라임 뱉기")
s = game(); play(s, "가디언 엔젤 슬라임"); ok(#s.seats[1].board == 7, "가디언 채우기"); E:Apply(s, 1, { type="end" }); ok(s.seats[1].board[1].kw.shield and s.seats[1].board[7].kw.shield, "가디언 보호막")
s = game(); put(s, 1, "리치"); a = put(s, 1, "좀비루팡"); kill(s, 1, a); ok(s.seats[2].hp == 26, "리치: 드롭 두 번")
s = game(); a = put(s, 1, "스텀프"); play(s, "스텀피"); ok(pow(a) == "3/3", "스텀피")
s = game(); a = put(s, 1, "킹 블록골렘"); play(s, "플레임 오브", T(1, a)); ok(names(s, 1) == "킹 블록골렘,블록", "킹 블록골렘 조각"); kill(s, 1, a); ok(#s.seats[1].board == 3, "킹 블록골렘 드롭")
s = game(); play(s, "마노"); ok(#s.seats[1].board == 4, "마노"); E:Apply(s, 1, { type="end" }); ok(s.seats[2].hp == 27, "마노 껍질")
s = game(); play(s, "주니어 발록"); a = s.seats[1].board[1]; b = put(s, 2, "달팽이"); ok(s.seats[1].hp == 26 and hit(s, a, T(2, b)) and hit(s, a, T(2)) and not hit(s, a, T(2)), "발록 연속 공격")
s = game(); a = put(s, 2, "예티"); play(s, "파풀라투스"); ok(a.frozen, "파풀라투스 빙결"); for _ = 1, 3 do table.insert(s.seats[2].hand, { uid = E:NewUid(s), id = 1 }) end; s.seats[2].maxMp = 5; E:Apply(s, 1, { type="end" })
r = E:Legal(s)[1]; ok(r.type == "play" and E:Apply(s, 2, r), "한 장은 낼 수 있음"); for _, x in ipairs(E:Legal(s)) do ok(x.type ~= "play", "두 장째는 안 됨") end
s = game(); put(s, 2, "예티"); a = put(s, 1, "예티"); play(s, "핑크빈"); ok(names(s, 2) == "달팽이" and a.hp == 7, "핑크빈")
s = game(); a = put(s, 2, "예티"); play(s, "혼테일"); ok(#s.seats[1].board == 3, "혼테일 머리"); E:Apply(s, 1, { type="end" }); ok(a.hp == 5 and a.frozen and s.seats[2].hp == 28, "혼테일")
s = game(); play(s, "스우"); E:Apply(s, 1, { type="end" }); ok(s.seats[2].hp == 22, "스우"); s = game(); play(s, "루시드"); E:Apply(s, 1, { type="end" }); ok(#s.seats[1].board == 2, "루시드")
s = game(); play(s, "자쿰"); a = s.seats[1].board[1]; E:Damage(s, T(1, a), 5, nil); ok(a.hp == E.Cards[a.id].hp, "자쿰 무적"); for i = 5, 2, -1 do kill(s, 1, s.seats[1].board[i]) end; ok(s.seats[2].hp == 22, "팔이 쓰러지면 피해"); E:Damage(s, T(1, a), 5, nil); ok(a.hp == E.Cards[a.id].hp - 5, "팔이 없으면 피해를 받음")
s = game(); put(s, 1, "스포아"); play(s, "분노한 뿔버섯", T(2)); ok(s.seats[2].hp == 28, "분노한 뿔버섯")
s = game(); a = put(s, 1, "블랙 크레센도 슬라임"); kill(s, 1, a); b = s.seats[1].board; ok(#b == 2 and pow(b[1]) == "2/2", "반으로"); kill(s, 1, b[1]); ok(#b == 3 and pow(b[3]) == "1/1", "또 반으로"); kill(s, 1, b[3]); ok(#b == 2 and #s.seats[1].grave == 1, "1/1 은 끝")
s = game(); s.seats[1].grave = { id["좀비루팡"] }; play(s, "소울 테니"); ok(#s.seats[1].board == 2 and s.seats[2].hp == 28, "소울 테니")
s = game(); a = put(s, 1, "레이스"); play(s, "스켈레톤 지휘관"); ok(pow(a) == "6/2" and a.tempRush, "스켈레톤 지휘관")
s = game(); a = put(s, 1, "머미독"); play(s, "믹스골렘", T(1, a)); b = s.seats[1].board[2]; ok(b.atk == E.Cards[b.id].atk + a.atk and b.kw.drain, "믹스골렘")
s = game(); s.seats[2].hand = { { uid = E:NewUid(s), id = id["예티"] } }; play(s, "루팡"); ok(#s.seats[1].hand == 1 and s.seats[1].hand[1].id == id["예티"] and #s.seats[2].hand == 1, "루팡")
r = 0; for i = 1, 200 do s = game(); s.seed = i * 7777; play(s, "럭키 세븐", T(2)); ok((s.seats[2].hp == 23) == (#s.seats[1].hand == 1), "7이면 돌아옴"); r = r + #s.seats[1].hand end; ok(r > 5, "럭키 세븐 7")

-- 큰 스킬
s = game(); play(s, "메테오"); ok(s.seats[2].hp == 14, "메테오"); s = game(); play(s, "폭풍의 시"); ok(s.seats[2].hp == 20, "폭풍의 시")
s = game(); play(s, "인피니티"); s.seats[1].mp = 0; b = put(s, 2, "예티"); ok(play(s, "플레임 오브", T(2, b)) and b.hp == 4, "인피니티"); E:Apply(s, 1, { type="end" }); E:Apply(s, 2, { type="end" }); s.seats[1].mp = 0; s.seats[1].hand = {}; ok(play(s, "플레임 오브", T(2, b)), "인피니티 다음 턴"); E:Apply(s, 1, { type="end" }); ok(s.seats[1].infinity == nil, "인피니티 끝")
s = game(); b = put(s, 2, "예티"); b.kw.shield = true; play(s, "생츄어리"); ok(b.hp == 1 and s.seats[2].hp == 25, "생츄어리")
s = game(); play(s, "리인카네이션"); E:Damage(s, T(1), 99, nil); ok(s.seats[1].hp == 1, "리인카네이션"); E:Apply(s, 1, { type="end" }); E:Apply(s, 2, { type="end" }); ok(s.seats[1].undying == nil, "리인카네이션 끝")
s = game(); s.seats[1].mp = 6; play(s, "메소 익스플로젼"); ok(s.seats[2].hp == 20 and s.seats[1].mp == 0, "메소 익스플로젼")
s = game(); a = put(s, 1, "예티"); play(s, "쉐도우 파트너"); b = s.seats[1].board; ok(#b == 2 and pow(b[2]) == "3/1", "쉐도우 파트너"); kill(s, 1, b[2]); ok(#s.seats[1].grave == 0, "그림자는 되살리지 않음")
s = game(); b = put(s, 2, "예티", true); play(s, "스틸", T(2, b)); ok(#s.seats[2].board == 0 and s.seats[1].board[1] == b and not hit(s, b, T(2)), "스틸")
s = game(); play(s, "바하뮤트"); play(s, "피닉스"); ok(#s.seats[1].board == 1, "MP 부족으로 피닉스는 안 나옴"); E:Apply(s, 1, { type="end" }); ok(s.seats[2].hp == 27, "바하뮤트")
s = game(); a = put(s, 1, "예티"); play(s, "연막탄"); ok(a.kw.stealth, "연막탄")
s = game(); b = put(s, 2, "예티"); play(s, "포이즌 미스트"); E:Apply(s, 1, { type="end" }); ok(b.hp == 7, "내 턴 끝에는 그대로"); E:Apply(s, 2, { type="end" }); ok(b.hp == 5, "중독")
s = game(); a = put(s, 2, "예티"); b = put(s, 2, "예티"); a.frozen = true; play(s, "블리자드"); ok(#s.seats[2].board == 1 and b.hp == 4 and b.frozen, "블리자드")
s = game(); s.seats[1].grave = { id["스포아"], id["예티"], id["돼지"], id["드레이크"] }; play(s, "리저렉션"); ok(names(s, 1) == "예티,드레이크,돼지" and s.seats[1].board[1].hp == 7, "리저렉션")
r = {}; for i = 1, 200 do s = game(); s.seed = i * 7777; s.seats[1].hp = 10; a = put(s, 1, "예티"); play(s, "럭키 다이스"); r[#s.seats[1].hand .. "/" .. s.seats[1].hp .. "/" .. a.atk] = true end; b = 0; for _ in pairs(r) do b = b + 1 end; ok(b == 5 and r["2/18/8"], "럭키 다이스")

s = game(); s.seats[1].hp = 3; s.seats[1].deck = {}; b = put(s, 2, "예티", true); b.kw.shield = true; play(s, "제네시스"); r = s.seats[1].deck[1]; ok(#s.seats[2].board == 0 and s.seats[1].hp == 13 and r.id == id["제네시스"] and E:CostOf(r) == 9, "제네시스")
s = game(); put(s, 1, "예티"); put(s, 2, "예티"); give(s, 2, "혼테일"); r = #s.seats[2].deck; play(s, "검은 마법사의 창세"); ok(#s.seats[1].board + #s.seats[2].board == 0 and #s.seats[2].hand == 0 and #s.seats[2].deck == r - 2 and s.seats[2].hp == 25, "창세")
s = game(); b = put(s, 2, "예티", true); play(s, "타임 홀딩"); give(s, 2, "달팽이"); E:Apply(s, 1, { type="end" }); ok(#E:Legal(s) == 1, "타임 홀딩"); E:Apply(s, 2, { type="end" }); E:Apply(s, 1, { type="end" }); ok(#E:Legal(s) > 1, "타임 홀딩 끝")
s = game(); s.seats[1].used = { id["플레임 오브"], id["애로우 레인"], id["타임 리와인드"], id["플레임 오브"], id["다크 사이트"] }; b = put(s, 2, "예티"); b.hp = 20; play(s, "타임 리와인드"); ok(b.hp + s.seats[2].hp == 46, "타임 리와인드")
s = game(); a = put(s, 1, "달팽이"); play(s, "메이플월드 여신의 축복"); b = put(s, 1, "예티"); ok(pow(a) == "3/4" and pow(b) == "8/9", "여신의 축복")
s = game(); b = put(s, 2, "달팽이"); put(s, 2, "스포아"); play(s, "메기도 플레임", T(2, b)); ok(#s.seats[2].board == 0 and s.seats[2].hp == 25, "메기도 플레임"); s = game(); a = put(s, 2, "예티"); b = put(s, 2, "달팽이"); play(s, "메기도 플레임", T(2, b)); ok(a.hp == 2 and s.seats[2].hp == 30, "메기도 플레임 멈춤")
s = game(); play(s, "오버로드 마나"); r = true; for _, h in ipairs(s.seats[1].hand) do r = r and E.Cards[h.id].type == "skill" and h.cut == 3 end; ok(r and #s.seats[1].hand == 10, "오버로드 마나")
s = game(); a = put(s, 1, "예티"); play(s, "무릉도장 수련", T(1, a)); ok(#s.seats[1].board == 0, "수련 떠남"); for i = 1, 5 do E:Apply(s, s.turn, { type="end" }) end; ok(#s.seats[1].board == 0, "수련 중"); E:Apply(s, 2, { type="end" }); ok(s.seats[1].board[1] == a and pow(a) == "18/21" and hit(s, a, T(2)), "수련 끝")
s = game(); play(s, "아무것도 안 했는데"); a = s.seats[1].board[1]; E:Apply(s, 1, { type="end" }); ok(pow(a) == "2/8", "아무것도 안 했는데"); E:Apply(s, 2, { type="end" }); hit(s, a, T(2)); E:Apply(s, 1, { type="end" }); ok(pow(a) == "2/8", "공격하면 그대로")
s = game(); a = put(s, 1, "예티"); play(s, "미라클 큐브", T(1, a)); r = 0; for _ in pairs(a.kw) do r = r + 1 end; ok(r == 3, "미라클 큐브")
r = 0; for i = 1, 1000 do s = game(); s.seed = i * 7777; a = put(s, 1, "예티"); play(s, "주문서 10%", T(1, a)); if a.atk == 16 then r = r + 1 end end; ok(r > 60 and r < 140, "주문서 10%")
r = {}; for i = 1, 300 do s = game(); s.seed = i * 7777; a = put(s, 1, "예티"); play(s, "스타포스 강화", T(1, a)); b = a.maxHp - 7; ok(b >= 1 and b == a.atk - 6 and (#s.seats[1].board == 0) == (b >= 7), "스타포스 강화"); r[b] = true end; ok(r[1] and r[4] and r[7], "스타포스 여러 결과")
s = game(); play(s, "골드애플"); a = s.seats[1].hand[1]; ok(E.Cards[a.id].rarity == "legendary" and a.cut == 2, "골드애플")
s = game(); a = put(s, 1, "예티", true); play(s, "로얄스타일 쿠폰", T(1, a)); b = s.seats[1].board[1]; ok(E.Cards[b.id].cost == 8 and not b.fresh, "로얄스타일 쿠폰")
s = game(); a = put(s, 1, "돌의 정령"); E:Apply(s, 1, { type="end" }); ok(pow(a) == "1/7", "돌의 정령")
s = game(); put(s, 1, "전학생"); a = put(s, 1, "달팽이"); play(s, "스켈레톤 사병"); ok(pow(s.seats[1].board[3]) == "4/5", "전학생 파티")
s = game(); play(s, "슈피겔만"); ok(#s.seats[1].board == 7, "슈피겔만")
s = game(); s.seats[1].deck = { { uid = 900, id = id["예티"] }, { uid = 901, id = id["힐"] } }; play(s, "총알택시"); ok(names(s, 1) == "예티" and #s.seats[1].deck == 1 and s.seats[1].board[1].tempRush, "총알택시")
s = game(); a = put(s, 1, "운영자의 벌룬"); kill(s, 1, a); ok(#s.seats[1].hand == 3, "운영자의 벌룬")
s = game(); play(s, "가위바위보 운영자"); ok(s.seats[1].hp + s.seats[2].hp == 55 or s.seats[1].hp + s.seats[2].hp == 58, "가위바위보 운영자")
s = game(); a = put(s, 1, "예티와 페페"); kill(s, 1, a); ok(names(s, 1) == "예티,페페", "예티와 페페")

-- 버섯 드로우
s = game(); put(s, 1, "스포아"); put(s, 1, "주황버섯"); put(s, 1, "돼지"); play(s, "비올레타"); ok(#s.seats[1].hand == 3, "비올레타")
s = game(); play(s, "버섯 잡병"); ok(#s.seats[1].hand == 0, "버섯 잡병 혼자"); play(s, "버섯 잡병"); ok(#s.seats[1].hand == 1, "버섯 잡병 파티")
s = game(); put(s, 1, "머쉬킹"); a = put(s, 1, "주황버섯"); b = put(s, 1, "돼지"); kill(s, 1, b); ok(#s.seats[1].hand == 0, "머쉬킹 다른 종족"); kill(s, 1, a); ok(#s.seats[1].hand == 1, "머쉬킹")

-- 골렘, 언데드 드로우
s = game(); play(s, "우드마스크"); ok(#s.seats[1].hand == 0, "우드마스크 혼자"); play(s, "우드마스크"); ok(#s.seats[1].hand == 1, "우드마스크 파티")
s = game(); a = put(s, 1, "고스텀프"); play(s, "플레임 오브", T(1, a)); ok(#s.seats[1].hand == 1 and a.hp == 3, "고스텀프"); play(s, "플레임 오브", T(1, a)); ok(#s.seats[1].hand == 1 and #s.seats[1].board == 0, "고스텀프 쓰러짐")
s = game(); a = put(s, 1, "마이너 좀비", true); hit(s, a, T(2)); ok(#s.seats[1].hand == 1, "마이너 좀비")
s = game(); a = put(s, 1, "좀비루팡"); play(s, "파우스트", T(1, a)); ok(#s.seats[1].hand == 2 and #s.seats[1].board == 1 and s.seats[2].hp == 28, "파우스트"); s = game(); put(s, 1, "예티"); play(s, "파우스트"); ok(#s.seats[1].hand == 0 and #s.seats[1].board == 2, "파우스트 파티 없음")

return n
