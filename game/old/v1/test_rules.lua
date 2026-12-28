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
for _, c in ipairs(D.cards) do if c.id <= 97 then
  seen = seen + 1
  local s = game(); s.seats[1].hand = {}; put(s, 1, "이블아이"); put(s, 2, "예티")
  local u = give(s, 1, c.name); local found
  for _, a in ipairs(E:Legal(s)) do if a.uid == u then found = a; break end end
  ok(found, c.name .. " 낼 수 있음"); ok(E:Apply(s, 1, found), c.name)
  local gain = c.name == "크로노스" and 3 or 0
  ok(s.seats[1].mp == 10 - c.cost + gain, c.name .. " MP")
  if c.type == "monster" then local m; for _, x in ipairs(s.seats[1].board) do if m == nil and x.id == c.id then m = x end end; ok(m and m.atk == c.atk and m.hp == c.hp, c.name .. " 능력치") end
end end
ok(seen == 97, "카드 97장")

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
s = game(); a = put(s, 1, "초록버섯"); b = put(s, 1, "슬라임"); play(s, "블루머쉬맘"); ok(a.kw.shield and not b.kw.shield and not s.seats[1].board[3].kw.shield, "블루머쉬맘")
s = game(); a = put(s, 1, "초록버섯"); play(s, "머쉬맘"); b = s.seats[1].board; ok(#b == 4 and pow(a) == "3/4" and pow(b[2]) == "6/6" and pow(b[3]) == "2/2" and pow(b[4]) == "2/2", "머쉬맘")
s = game(); r = give(s, 1, "분노한 뿔버섯"); ok(E:Apply(s, 1, { type="play", uid=r }), "파티가 아니면 대상을 고르지 않음"); r = give(s, 1, "분노한 뿔버섯"); ok(not E:Apply(s, 1, { type="play", uid=r }) and E:Apply(s, 1, { type="play", uid=r, target=T(2) }) and s.seats[2].hp == 27, "파티면 대상을 고름")
s = game(); put(s, 1, "버블링"); put(s, 1, "예티"); a = put(s, 1, "슬라임"); a.kw.shield = true; play(s, "킹슬라임"); b = s.seats[1].board; ok(#b == 2 and pow(b[2]) == "8/9" and #s.seats[1].grave == 0, "킹슬라임 합체"); b[2].hp = 1; play(s, "플레임 오브", T(1, b[2])); ok(names(s, 1) == "예티,슬라임,슬라임,슬라임", "킹슬라임 분열")
s = game(); a = put(s, 1, "예티"); play(s, "가디언 엔젤 슬라임"); b = s.seats[1].board; ok(#b == 7 and b[7].kw.shield and not b[2].kw.shield and not a.kw.shield, "가디언 엔젤 슬라임")
s = game(); a = put(s, 1, "스켈레톤 사병"); a.hp = 1; play(s, "플레임 오브", T(1, a)); play(s, "소울 테니"); b = s.seats[1].board; ok(names(s, 1) == "소울 테니,스켈레톤 사병" and pow(b[2]) == "3/1" and b[2].maxHp == 4 and #s.seats[1].grave == 0, "소울 테니")
s = game(); s.seats[1].grave = { id["이블아이"] }; put(s, 1, "리치"); E:Apply(s, 1, { type="end" }); ok(#s.seats[1].board == 1, "리치는 언데드만"); s = game(); s.seats[1].grave = { id["스켈독"] }; put(s, 1, "리치"); E:Apply(s, 1, { type="end" }); b = s.seats[1].board[2]; ok(b.id == id["스켈독"] and b.hp == 1 and not b.kw.revive, "리치")
s = game(); s.seats[1].grave = { id["예티"], id["스텀프"], id["예티"] }; play(s, "리저렉션"); ok(#s.seats[1].board == 2 and #s.seats[1].grave == 1, "리저렉션")
s = game(); a = put(s, 1, "작은 슬라임"); play(s, "플레임 오브", T(1, a)); ok(#s.seats[1].grave == 0, "토큰은 되살리지 않음")
s = game(); a = put(s, 1, "레이스"); play(s, "스켈레톤 지휘관"); ok(pow(a) == "6/2" and pow(s.seats[1].board[2]) == "4/4", "스켈레톤 지휘관")
s = game(); a = put(s, 1, "스텀프"); b = put(s, 1, "스톤볼"); play(s, "스텀피"); ok(pow(a) == "3/4" and pow(b) == "1/4", "스텀피"); E:Apply(s, 1, { type="end" }); ok(pow(b) == "2/4", "스톤볼")
s = game(); a = put(s, 1, "스톤볼"); play(s, "믹스골렘"); b = s.seats[1].board[2]; ok(pow(b) == "7/7" and b.kw.rush, "믹스골렘")
s = game(); a = put(s, 1, "킹 블록골렘"); play(s, "스나이핑", T(1, a)); ok(#s.seats[1].board == 1, "스나이핑은 적만"); a.hp = 1; s.seats[1].hand = {}; play(s, "플레임 오브", T(1, a)); ok(names(s, 1) == "블록골렘,블록골렘", "킹 블록골렘")
s = game(); put(s, 1, "예티"); put(s, 2, "예티"); put(s, 2, "좀비버섯"); play(s, "핑크빈"); ok(names(s, 1) == "핑크빈" and names(s, 2) == "좀비버섯" and s.seats[2].board[1].hp == 1, "핑크빈")
s = game(); a = put(s, 2, "예티"); play(s, "혼테일"); ok(a.hp == 4 and s.seats[2].hp == 27, "혼테일")
s = game(); play(s, "자쿰"); a = put(s, 2, "예티", true); s.turn = 2; r = E:AttackTargets(s, 2, a); ok(#r == 4 and #s.seats[1].board == 5, "자쿰은 팔부터")
s = game(); a = put(s, 2, "예티"); play(s, "파풀라투스"); ok(a.frozen and #s.seats[1].hand == 1, "파풀라투스")
s = game(); play(s, "주니어 발록"); ok(s.seats[1].hp == 26 and hit(s, s.seats[1].board[1], T(2)), "주니어 발록")
s = game(); play(s, "마노"); ok(names(s, 1) == "마노,빨간 달팽이,달팽이", "마노")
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
return n
