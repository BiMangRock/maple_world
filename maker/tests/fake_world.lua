-- 메월드 기능 가운데 카드게임이 쓰는 것만 흉내 낸다. 없는 기능이나 틀린 자료형을 쓰면 바로 오류를 낸다
local W = { now = 0, timers = {}, tid = 0, byId = {}, byPath = {}, toasts = {} }
local SIDE = "client"
local USER = "u1"
local function kindOf(v) return type(v) == "table" and rawget(v, "__kind") or math.type(v) or type(v) end
function Vector2(x, y) assert(type(x) == "number" and type(y) == "number", "Vector2") return { __kind = "Vector2", x = x, y = y } end
function Vector3(x, y, z) return { __kind = "Vector3", x = x, y = y, z = z } end
Color = setmetatable({ FromHexCode = function(h) assert(h:match("^#%x%x%x%x%x%x$")); local n = tonumber(h:sub(2), 16); return Color((n >> 16) / 255, (n >> 8 & 255) / 255, (n & 255) / 255, 1) end }, { __call = function(_, r, g, b, a) return { __kind = "Color", r = r, g = g, b = b, a = a } end })
function DataRef(s) assert(type(s) == "string" and (#s == 32 or s == ""), "DataRef " .. tostring(s)) return { __kind = "DataRef", DataId = s } end
ButtonClickEvent, UITouchEnterEvent, UITouchExitEvent, UserLeaveEvent = "click", "enter", "exit", "leave"
UITouchBeginDragEvent, UITouchDragEvent, UITouchEndDragEvent = "begin", "drag", "drop"
_InputService = { GetCursorPosition = function() return Vector2(math.random(0, 1920) + 0.0, math.random(0, 1080) + 0.0) end }
_SoundService = { PlaySound = function(_, id, v) assert(type(id) == "string" and #id == 32 and type(v) == "number"); W.sounds = (W.sounds or 0) + 1 end }
_UILogic = { ScreenToUIPosition = function(_, p) return Vector2(p.x - 960, p.y - 540) end }
EaseType = setmetatable({ QuadEaseIn = 1, QuadEaseOut = 2 }, { __index = function(_, k) error("EaseType " .. k) end })
function log_error(t) error("log_error: " .. t, 0) end
function isvalid(e) return e ~= nil end

-- 시간: 모든 일은 코루틴에서 돌고 wait 는 그 코루틴만 멈춘다
local function at(t, fn) W.tid = W.tid + 1; W.timers[W.tid] = { t = t, fn = fn, n = W.tid }; return W.tid end
local function resume(co, side, ...)
	local old = SIDE; SIDE = side
	local ok, sec = coroutine.resume(co, ...)
	SIDE = old
	if not ok then error(debug.traceback(co, sec), 0) end
	if coroutine.status(co) ~= "dead" then at(W.now + sec, function() resume(co, side) end) end
end
local function spawn(side, fn, ...) resume(coroutine.create(fn), side, ...) end
function wait(sec) coroutine.yield(sec) end
function W.run(untilt)
	while true do
		local best
		for _, t in pairs(W.timers) do if t.t <= untilt and (best == nil or t.t < best.t or (t.t == best.t and t.n < best.n)) then best = t end end
		if best == nil then break end
		W.timers[best.n] = nil; W.now = math.max(W.now, best.t); best.fn(); if LOGIC_READY then W.side(function() _CardBattleUI:OnUpdate(0.1) end) end
	end
	W.now = untilt
end
_TimerService = {
	SetTimerOnce = function(_, fn, sec) assert(type(sec) == "number"); local side = SIDE; return at(W.now + sec, function() spawn(side, fn) end) end,
	ClearTimer = function(_, id) W.timers[id] = nil end }
local function tween(a, b, d, e, fn)
	assert(e ~= nil); local T, dead = {}, false
	function T:Play() local side = SIDE
		for i = 1, 10 do at(W.now + d * i / 10, function() if not dead then spawn(side, fn, a + (b - a) * i / 10); if i == 10 and T.cb then spawn(side, T.cb) end end end) end end
	function T:Stop() dead = true end
	function T:SetOnEndCallback(f) T.cb = f end
	return T
end
_TweenLogic = { MakeTween = function(_, ...) return tween(...) end, PlayTween = function(_, ...) local t = tween(...); t:Play(); return t end }
_UtilLogic = setmetatable({ RandomIntegerRange = function(_, a, b) return math.random(a, b) end }, { __index = function(_, k) if k == "ElapsedSeconds" then return W.now end error("UtilLogic " .. k) end })
_UserService = { ConnectEvent = function(_, k, fn) W.leave = fn return 1 end, DisconnectEvent = function() end }

-- 화면 조각
local TYPE = { Text = "string", ImageRUID = "DataRef", FontColor = "Color", Color = "Color", anchoredPosition = "Vector2", RectSize = "Vector2", FlipX = "boolean", GroupAlpha = "number", UIScale = "Vector3", UIRotation = "Vector3", PlayRate = "number", AnimClipPlayType = "integer" }
SpriteAnimClipPlayType = { Onetime = 0, Loop = 1 }
local function comp(d)
	return setmetatable({}, { __index = function(_, k) assert(d[k] ~= nil, "없는 속성 " .. k) return d[k] end,
		__newindex = function(_, k, v)
			assert(d[k] ~= nil, "없는 속성 " .. k)
			local t = assert(TYPE[k], "확인하지 않은 속성 " .. k)
			assert(kindOf(v) == t or (t == "number" and type(v) == "number"), k .. " 에 " .. kindOf(v))
			d[k] = v
		end, data = d })
end
function W.add(id, path, enable, comps)
	local E = { path = path, id = id, on = enable, kids = {}, ev = {}, comps = comps }
	local obj = {}
	E.obj = setmetatable(obj, { __index = function(_, k)
			assert(SIDE == "client", "서버가 화면을 만졌어요")
			if k == "Enable" then return E.on end
			if E[k] ~= nil and type(E[k]) == "function" then return E[k] end
			if comps[k] ~= nil then E.c = E.c or {}; if k == "UITransformComponent" and comps[k].UIRotation == nil then comps[k].UIRotation = Vector3(0, 0, 0) end E.c[k] = E.c[k] or comp(comps[k]); return E.c[k] end
			error(path .. " 에 없는 것: " .. tostring(k))
		end, __newindex = function(_, k, v) assert(k == "Enable" and type(v) == "boolean", path .. " " .. tostring(k) .. " = " .. tostring(v)); E.on = v
			if v and path:sub(-6) == "/Toast" then W.toasts[#W.toasts + 1] = W.byPath[path .. "/Text"].comps.TextGUIRendererComponent.Text end end })
	E.GetChildByName = function(_, n) return E.kids[n] and E.kids[n].obj end
	E.ConnectEvent = function(_, k, fn)
		assert(k == "click" and comps.ButtonComponent or comps.UITouchReceiveComponent, path .. " 이벤트를 받을 수 없음"); E.ev[k] = fn return 1 end
	E.DisconnectEvent = function(_, k) E.ev[k] = nil end
	W.byId[id] = E; W.byPath[path] = E
	local up, name = path:match("^(.*)/([^/]+)$")
	if W.byPath[up] then W.byPath[up].kids[name] = E; E.up = W.byPath[up] end
end
function W.visible(E) while E do if not E.on then return false end E = E.up end return true end
function W.fire(path, kind, event)
	local E = assert(W.byPath["/ui/CardGame/" .. path], path)
	assert(W.visible(E), "보이지 않는 " .. path)
	spawn("client", assert(E.ev[kind], path .. " " .. kind), event)
end

-- 스크립트. 서버와 화면이 따로 자기 값을 갖고, 통신은 값을 복사해서 넘긴다
local function copy(v)
	if type(v) == "table" then
		assert(getmetatable(v) == nil)
		local ints, strs, t = 0, 0, {}
		for k, x in pairs(v) do if type(k) == "string" then strs = strs + 1 else assert(k == math.floor(k)); ints = ints + 1 end t[k] = copy(x) end
		assert(ints == 0 or strs == 0, "숫자와 글자 열쇠가 섞인 표")
		assert(ints == #v, "중간이 빈 표")
		return t
	end
	assert(type(v) ~= "function" and type(v) ~= "userdata", type(v))
	if FLOATS and math.type(v) == "integer" then return v + 0.0 end
	return v
end
local LOGIC = {}
function W.script(name, C)
	LOGIC[name] = { C = C }
	for _, side in ipairs({ "server", "client" }) do
		local val, self = {}, {}
		for k, p in pairs(C.__props) do val[k] = p[2]; if p[1] == "Entity" then val[k] = p[2] ~= "" and side == "client" and W.byId[p[2]] and W.byId[p[2]].obj or nil end end
		setmetatable(self, { __index = function(_, k)
				if C.__props[k] then return val[k] end
				local f = C[k]; assert(type(f) == "function", name .. " 에 없는 것: " .. tostring(k))
				local sp = C.__space[k]
				return function(_, ...)
					local a = { ... }
					for i, t in ipairs(C.__types[k]) do
						if t == "integer" then assert(math.type(a[i]) == "integer", name .. "." .. k .. " " .. i .. " 번째가 정수가 아님: " .. tostring(a[i]))
						elseif t == "string" or t == "table" or t == "boolean" or t == "number" then assert(type(a[i]) == t, name .. "." .. k .. " " .. i .. " 번째: " .. type(a[i])) end
					end
					if sp == "Server" and SIDE == "client" then
						for i = 1, #a do a[i] = copy(a[i]) if math.type(a[i]) == "float" then a[i] = math.tointeger(a[i]) end end
						at(W.now + 0.05, function() spawn("server", function() senderUserId = USER; f(LOGIC[name].server, table.unpack(a)) end) end) return
					elseif sp == "Client" and SIDE == "server" then
						assert(a[#a] == USER); a[#a] = nil
						for i = 1, #a do a[i] = copy(a[i]) end
						at(W.now + 0.05, function() spawn("client", f, LOGIC[name].client, table.unpack(a)) end) return
					end
					assert(not (sp == "ServerOnly" and SIDE == "client") and not (sp == "ClientOnly" and SIDE == "server"), "실행 공간 " .. k)
					return f(LOGIC[name][SIDE], ...)
				end
			end, __newindex = function(_, k, v) assert(C.__props[k], name .. " 에 선언하지 않은 " .. k); val[k] = v end })
		LOGIC[name][side] = self
	end
	_G["_" .. name] = setmetatable({}, { __index = function(_, k) return LOGIC[name][SIDE][k] end })
end
W.logic = LOGIC

function W.start()
	LOGIC_READY = true
	E = LOGIC.CardCore.server:Engine()
	spawn("server", function() _CardBattle:OnBeginPlay() end)
	spawn("client", function() _CardBattleUI:OnBeginPlay() end)
end
local on
local function text(p) return W.byPath["/ui/CardGame/" .. p].comps.TextGUIRendererComponent.Text end
on = function(p) return W.visible(W.byPath["/ui/CardGame/" .. p]) end
W.on = on
function W.side(fn) local old = SIDE; SIDE = "client"; fn(); SIDE = old end      -- 화면 쪽에서 fn 을 돌린다
-- 화면이 서버의 상태와 똑같은지
function W.check()
	local g, v = LOGIC.CardBattle.server.games[USER], LOGIC.CardBattleUI.client.view
	assert(v.seats[2].hand == nil or #v.seats[2].hand == 0 or v.seats[2].hand[1].id == nil, "상대 손패가 보임")
	for seat, side in ipairs({ "M", "F" }) do
		for i = 1, 7 do
			local m, p = g.s.seats[seat].board[i], "Battle/" .. side .. i
			assert(on(p) == (m ~= nil), p)
			if m then assert(text(p .. "/Stat/Atk") == tostring(m.atk) and text(p .. "/Stat/Hp") == tostring(m.hp), p); assert(on(p .. "/Wall") == (m.kw.taunt == true)) end
		end
	end
	for i = 1, 10 do assert(on("Battle/H" .. i) == (g.s.seats[1].hand[i] ~= nil), "손패 " .. i) end
end
function W.ready() local u = LOGIC.CardBattleUI.client; return u.view and u.view.phase == "play" and u.view.turn == 1 and not u.playing and not u.waiting end
local function pos(p) return W.byPath["/ui/CardGame/" .. p].comps.UITransformComponent.anchoredPosition end
-- 끌어다 놓기. 놓을 때 누르기 이벤트가 앞이나 뒤에 섞여 와도 괜찮아야 한다
function W.drag(from, x, y)
	local a = pos(from)
	local function ev(px, py) return { TouchPoint = Vector2(px + 960.0, py + 540.0) } end
	W.fire(from, "begin", ev(a.x, a.y))
	for i = 1, 4 do W.fire(from, "drag", ev(a.x + (x - a.x) * i / 4, a.y + (y - a.y) * i / 4)); W.run(W.now + 0.02) end
	if math.random(2) == 1 then W.fire(from, "click") end
	W.fire(from, "drop", ev(x, y))
	if on(from) and math.random(2) == 1 then W.fire(from, "click") end
end
-- 사람 대신 아무 데나 누르는데, 할 수 있는 행동을 더 자주 고른다
function W.press()
	local u, r = LOGIC.CardBattleUI.client, math.random
	local L = u.view.legal
	local a = L[r(#L)]
	if a.type == "end" and #L > 1 and r(4) > 1 then a = L[r(#L)] end
	if r(12) == 1 then local p = "Battle/F" .. r(7); if on(p) then W.fire(p, "click") end end
	if r(12) == 1 then local p = "Battle/M" .. r(7); if on(p) then W.fire(p, "enter"); W.run(W.now + 0.1); W.fire(p, "exit") end end
	if r(8) == 1 then local p = "Battle/H" .. r(10); if on(p) then W.fire(p, "enter"); W.fire(p, "click"); W.fire(p, "exit") end end
	if not W.ready() then return end
	if u.selKind ~= "" then W.fire("Battle/Field", "click") end
	if not W.ready() then return end
	if a.type == "end" then W.fire("Battle/End", "click"); assert(u.waiting) return end
	if r(6) == 1 then W.fire("Battle/LogUp", "click"); W.fire("Battle/Log/L" .. r(10), "enter"); W.fire("Battle/LogDown", "click") end
	if r(2) == 1 then W.dragAct(a) return end
	local list = a.type == "play" and u.view.seats[1].hand or u.view.seats[1].board
	for i, x in ipairs(list) do if x.uid == a.uid then W.fire((a.type == "play" and "Battle/H" or "Battle/M") .. i, "click") end end
	assert(u.selUid == a.uid)
	local t = a.target
	if t == nil then W.fire("Battle/Field", "click")
	elseif t.id == 0 then W.fire(t.seat == 1 and "Battle/HeroM" or "Battle/HeroF", "click")
	else for i, m in ipairs(u.view.seats[t.seat].board) do if m.uid == t.id then W.fire("Battle/" .. (t.seat == 1 and "M" or "F") .. i, "click") end end end
	assert(u.waiting, "눌렀는데 보내지 않음: " .. a.type)
end
function W.dragAct(a)
	local u, r = LOGIC.CardBattleUI.client, math.random
	local me = u.view.seats[1]
	local function spot(t)
		if t.id == 0 then return pos(t.seat == 1 and "Battle/HeroM" or "Battle/HeroF") end
		for i, m in ipairs(u.view.seats[t.seat].board) do if m.uid == t.id then return pos("Battle/" .. (t.seat == 1 and "M" or "F") .. i) end end
	end
	if a.type == "attack" then
		for i, m in ipairs(me.board) do if m.uid == a.uid then local p = spot(a.target); W.drag("Battle/M" .. i, p.x + r(-60, 60), p.y + r(-60, 60)) end end
		assert(u.waiting) return
	end
	for i, h in ipairs(me.hand) do if h.uid == a.uid then
		if E.Cards[h.id].type ~= "monster" then
			local p = a.target and spot(a.target) or { x = r(-500, 500), y = 0 }
			W.drag("Battle/H" .. i, p.x, p.y); assert(u.waiting) return
		end
		if r(5) == 1 then W.drag("Battle/H" .. i, 0, -400); assert(not u.waiting and u.selKind == "" and not on("Battle/Gap")) W.run(W.now + 0.3) end
		local at, n = r(#me.board + 1), #me.board
		local x = (at - (n + 2) / 2) * 178 * u:Size(n)
		W.drag("Battle/H" .. i, x, -100)
		if a.target then
			assert(not u.waiting and on("Battle/Gap")); W.run(W.now + 0.3)
			if a.target.id == 0 then W.fire(a.target.seat == 1 and "Battle/HeroM" or "Battle/HeroF", "click")
			else for k, m in ipairs(u.view.seats[a.target.seat].board) do if m.uid == a.target.id then W.fire("Battle/" .. (a.target.seat == 1 and "M" or "F") .. k, "click") end end end
		end
		assert(u.waiting)
		if #(E.Cards[h.id].effects or {}) == 0 then      -- 효과가 없는 몬스터는 고른 자리에 그대로 서야 한다
			W.run(W.now + 0.06)
			local b = LOGIC.CardBattle.server.games[USER].s.seats[1].board
			assert(#b ~= n + 1 or b[at].id == h.id, "고른 자리와 다름"); W.placed = (W.placed or 0) + 1
		end
		return
	end end
end
function W.mull(seed, deck, level)
	math.randomseed(seed)
	if not W.started then W.start(); W.started = true end
	W.run(W.now + 1)
	W.fire("Lobby/D" .. deck, "click"); W.fire("Lobby/" .. (level == 1 and "Easy" or "Normal"), "click"); W.fire("Lobby/Start", "click")
	W.run(W.now + 1)
	assert(on("Mull"))
end
function W.go() W.fire("Mull/G1", "click"); W.fire("Mull/G3", "click"); W.fire("Mull/Ok", "click"); W.run(W.now + 1) end
function W.game(seed, deck, level)
	W.mull(seed, deck, level); W.go()
	for _ = 1, 4000 do
		if on("Result") then
			W.check(); local t = text("Result/Title")
			W.fire("Result/Again", "click"); W.run(W.now + 1); assert(on("Mull") and not on("Result")); W.go()
			W.fire("Battle/Quit", "click"); W.run(W.now + 30); assert(on("Lobby") and not on("Battle")); assert(next(LOGIC.CardBattle.server.games) == nil)
			return t
		end
		if W.ready() then W.check(); W.press() end
		W.run(W.now + 0.5)
	end
	error("판이 끝나지 않음")
end
return W
