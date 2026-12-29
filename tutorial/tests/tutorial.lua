-- 튜토리얼을 사람 대신 눌러 본다. maker/tests/fake_world.lua 위에서 돈다
local B, W = {}, nil
local T, U, S      -- 화면 쪽 CardTutorial, CardBattleUI 와 서버의 판
local function E(p) return assert(W.byPath["/ui/" .. p], p) end
local function on(p) return W.visible(E(p)) end
local function tut(p) return on("CardGame/Tutorial/" .. p) end
local function text(p) return E(p).comps.TextGUIRendererComponent.Text end
local function rect(p)      -- 화면 조각의 네모
	local x, y, k, e = 0, 0, 1, E(p)
	local size, chain = e.comps.UITransformComponent.RectSize, {}
	while e.up do table.insert(chain, 1, e); e = e.up end
	for _, c in ipairs(chain) do local t = c.comps.UITransformComponent; x, y, k = x + t.anchoredPosition.x * k, y + t.anchoredPosition.y * k, k * t.UIScale.x end
	return { x = x, y = y, w = size.x * k, h = size.y * k }
end
local function hit(a, b) return math.abs(a.x - b.x) * 2 < a.w + b.w and math.abs(a.y - b.y) * 2 < a.h + b.h end
local function tap(p)
	assert(tut(p), "보이지 않는 " .. p)
	W.fire("Tutorial/" .. p, "click")
	W.run(W.now + 0.2)
end

function B.setup(w)
	W = w
	function log_warning(t) error("log_warning: " .. t, 0) end
	local store = {}
	if SEEN then store.Tutorial = "1" end
	B.store = store
	_UserService.GetUserEntityByUserId = function(_, id) assert(id == "u1"); return W.now > 0.4 and { PlayerComponent = { ProfileCode = "p1" } } or nil end
	local shared = _DataStorageService or {}
	_DataStorageService = { GetUserDataStorage = function(_, id)
		assert(id == "p1")
		return { GetAndWait = function(_, k) wait(0.1); return 0, store[k] end, SetAndWait = function(_, k, v) assert(type(v) == "string"); wait(0.1); store[k] = v; return 0 end }
	end , GetGlobalDataStorage = shared.GetGlobalDataStorage, GetSortableDataStorage = shared.GetSortableDataStorage }
end
function B.begin()
	local L = W.logic
	local C = L.CardBattleUI.C
	local old = C.OnUpdate
	C.OnUpdate = function(self, d) old(self, d); _CardTutorial:OnUpdate(d) end
	W.start(); W.started = true
	local co = coroutine.create(function() W.side(function() L.CardTutorial.client:OnBeginPlay() end) end)
	assert(coroutine.resume(co))
	T, U = L.CardTutorial.client, L.CardBattleUI.client
	W.run(W.now + 1); B.tick()
end
function B.tick(sec)      -- 화면이 계속 갱신되는 것을 흉내 낸다
	local stop = W.now + (sec or 0.3)
	repeat W.run(math.min(stop, W.now + 0.1)); W.side(function() U:OnUpdate(0.1) end) until W.now >= stop
end
local function open()      -- 설정의 규칙 연습하기
	W.side(function() local co = coroutine.create(function() T:Start() end); assert(coroutine.resume(co)) end); B.tick()
	assert(tut("Ask") and text("CardGame/Tutorial/Ask/Title"):find("왔구나")); tap("Ask/Yes")
end
function B.book(from)      -- 키워드 책을 펴서 갈래를 모두 넘겨 본다
	if from == "menu" then W.side(function() T:Start() end); B.tick(); from = "Ask" end
	-- 무기를 숨겼을 때와 열었을 때를 번갈아 본다
	local gun = W.logic.CardCore.client:Engine().Cards[201]; local was = gun.hidden
	B.guns = not B.guns; gun.hidden = not B.guns
	tap(from .. "/Book"); assert(tut("Book"))
	local pages; W.side(function() pages = T:Pages() end)
	for i = #pages, 1, -1 do
		if not tut("Book/On" .. i) then tap("Book/T" .. i) end
		for k = 1, #pages do assert(tut("Book/On" .. k) == (k == i)) end
		assert(#pages[i].rows <= 8)
		for k = 1, 8 do
			local r = pages[i].rows[k]; assert(tut("Book/L" .. k) == (r ~= nil))
			if r then assert(text("CardGame/Tutorial/Book/L" .. k .. "/Name") == r[1] and text("CardGame/Tutorial/Book/L" .. k .. "/Text") == r[2]) end
		end
	end
	assert(text("CardGame/Tutorial/Book/T4/Label") == (B.guns and "주문서·무기" or "주문서") and #pages[4].rows == (B.guns and 6 or 3))
	gun.hidden = was
	tap("Book/Close"); B.tick(); assert(not tut("Book") and tut(from))
end
local steps
local function list() if steps == nil then W.side(function() steps = T:Steps() end) end return steps end
function B.steps() return #list() end
local function settle()      -- 내 차례가 오거나 판이 끝날 때까지 기다린다
	for _ = 1, 400 do B.tick(0.1); if tut("Bubble") or tut("Finish") then return end end
	error("말풍선이 나오지 않음")
end
local function look(name) local p, r; W.side(function() r = T:Spot(name); if name ~= "row" then p = T:Path(name) end end); return r, p end
local function check(i)
	local s = list()[i]
	assert(T.index == i, "단계 " .. T.index .. " 이어야 할 것 " .. i)
	assert(text("CardGame/Tutorial/Bubble/Title") == s.title)
	assert(tut("Veil") == (s.allow == nil) and tut("Dim") == (s.allow == nil))
	local b = rect("CardGame/Tutorial/Bubble")
	assert(math.abs(b.x) + b.w / 2 <= 960 and math.abs(b.y) + b.h / 2 <= 540, "말풍선이 화면 밖")
	assert(W.byPath["/ui/CardGame/Mull/Ok"].on == not s.mull, "확인 단추")
	if s.mull then for g = 1, 3 do assert(on("CardGame/Mull/G" .. g) and not hit(b, rect("CardGame/Mull/G" .. g)), "말풍선이 손패를 가림") end end
	for f, name in pairs({ F1 = s.at, F2 = s.to }) do
		local r = assert(look(name), "강조할 곳이 없음 " .. name)
		assert(tut(f)); assert(not hit(b, r), i .. " 단계 말풍선이 " .. name .. " 을 가림")
	end
	if s.allow and s.allow.type ~= "free" then      -- 고를 수 있는 것은 배울 것 하나뿐이다
		local n = 0
		for h = 1, 10 do if on("CardGame/Battle/H" .. h .. "/Ring") then n = n + 1 end end
		for m = 1, 7 do if on("CardGame/Battle/M" .. m .. "/Ring") then n = n + 1 end end
		assert(n == (s.allow.type == "end" and 0 or 1), i .. " 단계에 빛나는 것 " .. n)
	end
end
local function strip(p) return (p:gsub("^CardGame/", "")) end
local function wrong(s)      -- 안내와 다른 것을 이것저것 눌러 본다. 아무 일도 없어야 한다
	local seq = U.view.seq
	local function press(p, kind) if on("CardGame/" .. p) then W.fire(p, kind or "click"); B.tick(0.1) end end
	local _, want = look(s.at)
	for i = 1, 10 do
		if "Battle/H" .. i ~= want then press("Battle/H" .. i)
			if on("CardGame/Battle/H" .. i) then W.drag("Battle/H" .. i, 100, -100); B.tick(0.1) end end
	end
	for i = 1, 7 do if "Battle/M" .. i ~= want then press("Battle/M" .. i); press("Battle/F" .. i) end end
	press("Battle/HeroF"); press("Battle/HeroM"); press("Battle/Field")
	if s.allow.type ~= "end" then press("Battle/End") end
	assert(U.view.seq == seq and not U.waiting and U.selKind == "", "안내와 다른 행동이 됨: " .. s.title)
	B.tick()
end
local function act(s, how, r)
	local _, from = look(s.at)
	if s.allow.type == "end" then W.fire(from, "click"); return end
	if s.allow.type == "free" then return end
	local spot = look(s.to)
	if how == "click" then
		W.fire(from, "click"); B.tick()
		local at, path = look(s.pick.at)
		assert(text("CardGame/Tutorial/Bubble/Text") == s.pick.text and tut("F1") and not tut("F2"))
		assert(not hit(rect("CardGame/Tutorial/Bubble"), at), "고른 다음 말풍선이 가림")
		W.fire(path or "Battle/Field", "click")
	else
		W.drag(from, spot.x + (s.to == "row" and r(-300, 300) or 0), spot.y); B.tick()
		if not U.waiting and s.allow.type == "play" and s.allow.target and s.to == "row" then
			assert(text("CardGame/Tutorial/Bubble/Text") == s.pick.text)
			local _, path = look(s.pick.at); W.fire(path, "click")
		end
	end
	assert(U.waiting, "하라는 대로 했는데 안 됨: " .. s.title)
end
local function finishing(how)
	local v = U.view
	assert(tut("Bubble") and tut("F1") and not hit(rect("CardGame/Tutorial/Bubble"), rect("CardGame/Tutorial/F1")))
	if how == "lazy" and v.turnNo < 11 then W.fire("Battle/End", "click"); B.tick(0.5); return end
	for i, m in ipairs(v.seats[1].board) do
		local n; W.side(function() n = #U:Acts("attack", m.uid) end)
		if n > 0 then local h = look("hero"); W.drag("Battle/M" .. i, h.x, h.y); B.tick(0.5); return end
	end
	W.fire("Battle/End", "click"); B.tick(0.5)
end
local function to(n, how)      -- n 단계가 보일 때까지 한다
	local r = math.random
	settle()
	while T.index < n or (how == nil and false) do
		local i, s = T.index, list()[T.index]
		check(i); if not s.mull then W.check() end
		if how == "wrong" and s.allow then wrong(s) end
		if s.allow == nil then tap("Veil") else act(s, how, r) end
		B.tick(0.5); settle()
		assert(tut("Finish") or T.index == i + 1, i .. " 다음 단계가 " .. T.index)
	end
	check(n)
end
local began = 0
function B.seconds() return W.now - began end
local function run(how)
	to(#list(), how)
	for _ = 1, 40 do if tut("Finish") then break end finishing(how); settle() end
	assert(tut("Finish") and not tut("Bubble") and U.view.winner == 1, "이기지 못함")
end
function B.play(how, seed)
	math.randomseed(seed)
	assert(on("CardGame/Lobby") and tut("Ask")); tap("Ask/Yes"); began = W.now
	run(how); began = began + 0
	local n, sec = T.index, W.now
	B.book("Finish"); tap("Finish/Again"); assert(not tut("Finish")); run("drag")      -- 다시 보기
	tap("Finish/Go"); B.tick()
	assert(on("CardGame/Lobby") and not tut("Ask") and not tut("Finish"))
	assert(next(W.logic.CardBattle.server.games) == nil and B.store.Tutorial == "1")
	W.now, began = W.now, W.now - (sec - began)
	return n
end
function B.quit(i, how)
	math.randomseed(i)
	if tut("Ask") then tap("Ask/Yes") else open() end
	to(i, "drag")
	if how == "skip" then tap("Bubble/Skip") else W.fire("Battle/Quit", "click") end
	B.tick(3)
	assert(on("CardGame/Lobby") and not T.active)
	assert(W.byPath["/ui/CardGame/Mull/Ok"].on and W.byPath["/ui/CardGame/Mull/Title"].on, "확인 단추가 돌아오지 않음")
	for _, p in ipairs({ "Bubble", "Veil", "Dim", "F1", "F2", "Hand", "Grab", "Finish", "Ask", "Book" }) do assert(not tut(p), p) end
	assert(next(W.logic.CardBattle.server.games) == nil and B.store.Tutorial == "1")
end
function B.hello(seen)
	assert(tut("Ask") == not seen)
	B.book(seen and "menu" or "Ask")
	B.book("Ask")
	if not seen then tap("Ask/No"); B.tick(); assert(not tut("Ask") and B.store.Tutorial == "1") else tap("Ask/No"); B.tick(); assert(not tut("Ask")) end
end
function B.normal(seed)
	if seed % 3 == 0 then B.quit(5, "skip") end      -- 연습 판을 하다 나온 뒤에도
	W.game(seed, (seed - 1) % 5 + 1, seed % 2 + 1)
	assert(not tut("Bubble") and not tut("Finish"))
end
function B.fin() run("drag") end
B.to, B.tap, B.at = to, tap, function() return T.index end
return B
