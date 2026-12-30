-- Stammtisch – UI_Round2: Tische der großen Runden. Gobbo-Bombe, Lavaboden, Roulette, jeweils für bis zu zwanzig Leute.
-- Jeder Tisch hat Reset, Idle, Strip, Line, Play, Stop, Hand, Held wie die in UI_Round.lua. Play zeigt ein Ereignis: Es liefert, wie lange es
-- steht, oder nil und ruft später done.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local V = UI.RoundView
local SAND = UI.hex("e8d8b8")
local PI2 = math.pi * 2
V.big = {}

local function nameOf(r, i) return i == r.me and "Du" or ns.Short(r.seats[i].name) end
local function says(r, i, me, he) return i == r.me and "Du " .. me or ns.Short(r.seats[i].name) .. " " .. he end
local function show() return UI.Visible("runde") end
local function has(l, i) for _, k in ipairs(l) do if k == i then return true end end return false end
local function alive(s) local n = 0 for _, on in pairs(s.live) do if on then n = n + 1 end end return n end
-- „Cora", „Cora und Emil", „Cora, Emil und Fred", „5 Leute"
local function list(r, l)
	if #l > 3 then return #l .. " Leute" end
	local t = {} for k, i in ipairs(l) do t[k] = nameOf(r, i) end
	return #t == 1 and t[1] or table.concat(t, ", ", 1, #t - 1) .. " und " .. t[#t]
end
-- wer noch fehlt
local function missing(r, what, skip)
	local l = {} for i in pairs(r.S.due) do if i ~= skip then l[#l + 1] = i end end
	table.sort(l)
	return #l == 0 and "" or #l == 1 and ns.Short(r.seats[l[1]].name) .. " " .. what:format("muss") or #l .. " " .. what:format("müssen")
end
-- Maus im Maß von f, gemessen von seiner Mitte
local function mouse(f)
	local s, x, y = f:GetEffectiveScale(), GetCursorPosition()
	local cx, cy = f:GetCenter()
	return x / s - (cx or 0), y / s - (cy or 0)
end

---------------------------------------------------------------- Gobbo-Bombe: alle im Kreis, ich unten
function V.big.bombe(tab)
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -70)
	bd.big, bd.at, bd.seats = true, {}, {}
	local size, run, held, aim, spot, up = 1, 0, false, nil, nil, false
	for i = 1, 20 do
		local s = UI.Frame(bd, 38, 46, "Button")
		s.av = UI.Avatar(s, 32) s.av:SetPoint("TOP")
		s.n = UI.Text(s, 9, "", C.white) s.n:SetPoint("TOP", 0, -34)
		s:SetScript("OnClick", function() if V:Ready() then ns.RoundPass(i) end end)
		bd.seats[i] = s
	end
	local glow = UI.Tex(bd, "glow", "BACKGROUND", 0, 1, 0.45, 0.1, 0.35) glow:SetBlendMode("ADD") glow:SetSize(230, 230) glow:SetPoint("CENTER")
	-- die Bombe mit Lunte: ein Glied je Zahl, die noch übrig ist
	local bomb = UI.Frame(bd, 92, 92) bomb:EnableMouse(false)
	local body = UI.Tex(bomb, "gr_bombe", "ARTWORK", 2) body:SetAllPoints()
	local fuse = {}
	local function link(k) return 17 + k * 4.4 + (k > 5 and (k - 5) * 0.9 or 0), 37 + 5.6 * k - 0.36 * k * k end
	for k = 1, 10 do
		local t = UI.Tex(bomb, "round", "ARTWORK", 1, 0.83, 0.70, 0.45, 1) t:SetSize(6, 6)
		local x, y = link(k) t:SetPoint("CENTER", bomb, "CENTER", x, y)
		fuse[k] = t
	end
	local spark = UI.Tex(bomb, "gr_funke", "ARTWORK", 3) spark:SetSize(26, 26) spark:SetBlendMode("ADD")
	local boom = UI.Frame(bd, 10, 10) boom:SetFrameLevel(bd:GetFrameLevel() + 14)
	local blast = UI.Tex(boom, "gr_knall", "OVERLAY", 2) blast:SetPoint("CENTER") blast:Hide()
	bomb:SetFrameLevel(bd:GetFrameLevel() + 10)
	local over = UI.Frame(bd, 190, 178) over:SetPoint("CENTER") over:SetFrameLevel(bd:GetFrameLevel() + 18) over.ground = "dark"
	local cap = UI.Captions(over, "rundebombe") cap.game = "runde"
	local say = cap.Say
	function cap:Say(text, sound) say(cap, text, sound) UI.Fit(cap.title, 196, 20, UI.DISPLAY) end
	cap:Tip("Nimm sie und zieh sie zu jemandem") UI.Fit(cap.tip, 200, 11.5)
	bd.cap, bd.over = cap, over
	local odds = UI.Text(over, 12, "", SAND) odds:SetPoint("CENTER", over, "CENTER", 0, -58)
	local grab = UI.Frame(bd, 120, 120) grab:EnableMouse(true) grab:SetPoint("CENTER") grab:SetFrameLevel(bd:GetFrameLevel() + 20)

	local function put(x, y, k) spot = { x, y, k } bomb:SetScale(k) bomb:SetPoint("CENTER", bd, "CENTER", x / k, y / k) end
	-- Platz der Bombe bei i: vor dem Bild, bei mir groß in der Mitte
	local function home(r, i) if i == r.me then return 0, 0, 1.1 end return bd.at[i][1] * 0.56, bd.at[i][2] * 0.6, 0.62 end
	local function rope(n)
		for k, t in ipairs(fuse) do t:SetShown(k <= n) end
		local x, y = link(math.max(1, n)) spark:SetPoint("CENTER", bomb, "CENTER", x + 2, y + 2)
	end
	-- Wem zieht die Hand sie zu? Zu nah an der Mitte: niemandem
	local function target(r)
		local x, y = mouse(bd)
		if x * x + y * y < 50 * 50 then return end
		local best, who
		for i = 1, #r.seats do
			if i ~= r.me and r.S.live[i] then
				local d = (bd.at[i][1] - x) ^ 2 + (bd.at[i][2] - y) ^ 2
				if not best or d < best then best, who = d, i end
			end
		end
		return who
	end
	local function mark(i) if aim == i then return end if aim then bd.seats[aim].av:Halo(false) end aim = i if i then bd.seats[i].av:Halo(true) end end
	local grip = UI.Grab(grab, function() return V:Ready() end, function(on)
		held = on
		if not on then mark(nil) end
	end, function()
		local r = ns.round
		if not V:May() then return end
		local to = target(r)
		if to and ns.RoundPass(to) then return end
		put(home(r, r.me))
		if not to then ns.Fire("NOTICE", "Zieh die Bombe zu jemandem und lass sie dort los.") end
	end)
	function bd:Reset(r)
		run = run + 1 grip:Cancel() held, up = false, false
		local n = #r.seats
		size = n <= 8 and 1.35 or n <= 12 and 1.15 or 0.95
		for i, s in ipairs(self.seats) do
			local p = r.seats[i]
			s:SetShown(p ~= nil)
			if p then
				local a = math.pi + (i - r.me) * PI2 / n
				local x, y = math.sin(a) * 117, math.cos(a) * 152
				self.at[i] = { x, y }
				s:SetScale(size) s:SetPoint("CENTER", bd, "CENTER", x / size, y / size)
				s.av:Set(p.name, p.class, p.bot) s.av:Halo(false)
				s.n:SetText(nameOf(r, i)) UI.Fit(s.n, 40, 9, nil, 6)
			end
		end
		for _, k in ipairs({ "bombeflug", "bombeknall" }) do UI.Stop(k) end
		blast:Hide() bomb:Hide() cap:Say("") odds:SetText("")
		rope(tonumber(r.mode))
	end
	function bd:Strip(r, s) for i, w in ipairs(self.seats) do if r.seats[i] then w:SetAlpha(s.live[i] and 1 or 0.28) if not held then w.av:Halo(s.phase == "play" and s.turn == i) end end end end
	function bd:Idle(r)
		local i = r.S.turn
		if not i or r.S.phase ~= "play" then return end
		if not up then up = true bomb:Show() rope(r.S.cur) put(home(r, i)) end
		if cap.title:GetText() ~= "" then cap:Say("") end
		odds:SetText(r.S.cur == 1 and "Jetzt geht sie hoch!" or "Geht mit 1 zu " .. r.S.cur .. " hoch")
		if not held and not r.asked and i == r.me then put(home(r, i)) end
	end
	function bd:Line(r) return r.S.due[r.me] and "Wirf die Bombe jemandem zu!" or ns.Short(r.seats[r.S.turn].name) .. " hat die Bombe, noch " .. alive(r.S) .. " dabei" end
	function bd:Play(r, e, done)
		local id = run
		if e.k == "throw" then
			odds:SetText("") cap:Say("")
			if not up then up = true bomb:Show() rope(e.max) put(home(r, e.i)) end
			local x, y, k = unpack(spot)
			if e.boom then
				UI.Tween("bombeflug", 0.5, 0, 1, function(p) if id == run then put(x + math.sin(p * 40) * 3 * p, y, k * (1 + 0.35 * p)) end end, "linear", function()
					if id ~= run then return end
					bomb:Hide() up = false
					boom:SetPoint("CENTER", bd, "CENTER", x, y) blast:Show()
					if show() then ns.Sound("fall") UI.Shake() end
					UI.Tween("bombeknall", 0.6, 0, 1, function(p) blast:SetSize(60 + 200 * p, 60 + 200 * p) blast:SetRotation(p * 0.5) blast:SetAlpha(math.min(1, 2.2 * (1 - p))) end, "out", function() blast:Hide() if id == run then done() end end)
				end)
				return
			end
			if show() then ns.Sound("swoosh") end
			local tx, ty, tk = home(r, e.to)
			UI.Tween("bombeflug", 0.45, 0, 1, function(p)
				if id ~= run then return end
				put(x + (tx - x) * p, y + (ty - y) * p + math.sin(p * math.pi) * 26, k + (tk - k) * p) body:SetRotation(math.sin(p * math.pi) * (e.i % 2 == 0 and 0.8 or -0.8))
			end, "inOut", function() if id ~= run then return end body:SetRotation(0) rope(e.max - 1) done() end)
			return
		elseif e.k == "boom" then
			local me = has(e.list, r.me)
			cap:Say(#e.list == 1 and says(r, e.i, "bist raus!", "ist raus!") or list(r, e.list) .. " sind raus!", me and "lose" or "draw")
			return 1.2
		end
	end
	function bd:Win(r, i) self.seats[i].av:Halo(true) end
	function bd:Stop() run = run + 1 up, held = false, false grip:Cancel() bomb:Hide() blast:Hide() end
	function bd:Hand() return grab end
	function bd:Held() return held end
	local time = 0
	function bd.Wiggle(dt)
		time = time + (dt or 0)
		grip:Step()
		local k = 22 + math.sin(time * 17) * 5 spark:SetSize(k, k) spark:SetRotation(time * 5)
		if held then local x, y = mouse(bd) put(x + math.random() * 6 - 3, y + math.random() * 6 - 3, 1.18) mark(target(ns.round)) end
	end
	return bd
end

---------------------------------------------------------------- Lavaboden: oben alle Mitspieler, darunter 16 Platten auf der Lava
function V.big.lava(tab)
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -70)
	local heads, tokens, run, mine = {}, {}, 0, nil
	bd.big, bd.tiles, bd.heads = true, {}, heads
	for i = 1, 20 do
		local a = UI.Avatar(bd, 24) heads[i] = a
	end
	local pit = UI.Frame(bd, 264, 264) pit:SetPoint("TOP", 0, -58) pit.ground = "dark"
	local lava = UI.Tex(pit, "gr_lava", "BACKGROUND", 0) lava:SetAllPoints()
	local heat = UI.Tex(pit, "glow", "BACKGROUND", 1, 1, 0.55, 0.1, 0.3) heat:SetBlendMode("ADD") heat:SetSize(380, 380) heat:SetPoint("CENTER")
	UI.Round(pit, lava, "nd_maske")
	local function place(f) return ((f - 1) % 4 - 1.5) * 64, (1.5 - math.floor((f - 1) / 4)) * 64 end
	local function stone(f, x, k, a) local t = bd.tiles[f] local px, py = place(f) t:SetScale(k) t:SetPoint("CENTER", pit, "CENTER", (px + x) / k, py / k) t:SetAlpha(a) end
	for f = 1, 16 do
		local t = UI.Frame(pit, 60, 60, "Button")
		local p = UI.Tex(t, "gr_platte", "ARTWORK", 0) p:SetAllPoints()
		t.on = UI.Tex(t, "glow", "ARTWORK", 1, C.gold, 0.8) t.on:SetBlendMode("ADD") t.on:SetSize(84, 84) t.on:SetPoint("CENTER") t.on:Hide()
		t:SetScript("OnClick", function() if V:Ready() and ns.RoundPick(f) then mine = f ns.Sound("place") bd:Mark() end end)
		bd.tiles[f] = t stone(f, 0, 1, 1)
	end
	for i = 1, 20 do local a = UI.Avatar(pit, 24) a:SetFrameLevel(pit:GetFrameLevel() + 8) a:Hide() tokens[i] = a end
	local over = UI.Frame(bd, 264, 264) over:SetPoint("TOP", 0, -58) over:SetFrameLevel(pit:GetFrameLevel() + 14) over.ground = "dark"
	local cap = UI.Captions(over, "rundelava") cap.game = "runde" cap:Tip("")
	cap.title:SetPoint("CENTER", over, "CENTER", 0, 0)
	bd.cap, bd.over = cap, over
	function bd:Mark() for f, t in ipairs(self.tiles) do t.on:SetShown(f == mine) end end
	-- wer auf einer Platte steht, teilt sie sich mit den anderen
	local function stand(r, pick)
		local on = {}
		for i = 1, #r.seats do local f = pick[i] if f then on[f] = on[f] or {} table.insert(on[f], i) end end
		for i, a in ipairs(tokens) do if not pick[i] then a:Hide() end end
		for f, l in pairs(on) do
			local cols = math.ceil(math.sqrt(#l))
			local gap = math.min(26, 54 / cols)
			local k = math.min(#l == 1 and 1.5 or 1, gap / 24)
			local rows = math.ceil(#l / cols)
			local x, y = place(f)
			for n, i in ipairs(l) do
				local a = tokens[i]
				local s = r.seats[i] a:Set(s.name, s.class, s.bot)
				a.x, a.y, a.k = x + ((n - 1) % cols - (cols - 1) / 2) * gap, y + ((rows - 1) / 2 - math.floor((n - 1) / cols)) * gap, k
				a:SetScale(k) a:SetPoint("CENTER", pit, "CENTER", a.x / k, a.y / k) a:SetAlpha(1) a:Show()
			end
		end
	end
	local function ground(s) for f in ipairs(bd.tiles) do bd.tiles[f]:SetShown(s.floor and s.floor[f] or false) stone(f, 0, 1, 1) end end
	function bd:Reset(r)
		run, mine = run + 1, nil
		UI.Stop("lava1") UI.Stop("lava2") UI.Stop("lava3")
		local n = #r.seats
		local per = n <= 10 and n or math.ceil(n / 2)
		local k = n <= 7 and 1.4 or n <= 10 and 1.12 or 1
		local gap = math.min(38, 262 / per)
		for i, a in ipairs(heads) do
			local p = r.seats[i]
			a:SetShown(p ~= nil)
			if p then
				local row = math.floor((i - 1) / per)
				local cnt = row == 0 and per or n - per
				local x, y = (((i - 1) % per) - (cnt - 1) / 2) * gap, n <= 10 and -26 or -13 - row * 28
				a:SetScale(k) a:SetPoint("CENTER", bd, "TOP", x / k, y / k)
				a:Set(p.name, p.class, p.bot) a:Halo(false)
			end
		end
		for _, a in ipairs(tokens) do a:Hide() end
		for f in ipairs(self.tiles) do self.tiles[f]:Show() stone(f, 0, 1, 1) end
		self:Mark() cap:Say("")
	end
	function bd:Strip(r, s) for i, a in ipairs(heads) do if r.seats[i] then a:SetAlpha(s.live[i] and 1 or 0.25) a:Halo(s.phase == "play" and s.due[i] == true) end end end
	function bd:Idle(r)
		if r.S.phase ~= "play" then return end
		if cap.title:GetText() ~= "" then cap:Say("") end
		local f = r.S.pick[r.me]
		if f and mine ~= f then mine = f self:Mark() end
		if f and not tokens[r.me]:IsShown() then stand(r, { [r.me] = f }) end
		if not f and mine and not r.asked then mine = nil self:Mark() end
	end
	function bd:Line(r)
		if r.S.wait then return "Alle stehen. Gleich brodelt es ..." end
		if r.S.due[r.me] then return "Such dir eine Platte aus!" end
		return missing(r, "%s noch wählen")
	end
	function bd:Play(r, e, done)
		local id = run
		if e.k == "pick" then return 0
		elseif e.k == "stand" then
			mine = nil self:Mark()
			for _, a in ipairs(tokens) do a:Hide() end
			ground(e.snap)
			return 0
		elseif e.k == "ground" then
			cap:Say("Neuer Boden!", "place") ground(e.snap)
			UI.Tween("lava3", 0.4, 0.3, 1, function(k) for f = 1, 16 do stone(f, 0, k, k) end end, "back")
			return 0.9
		elseif e.k == "lava" then
			mine = nil self:Mark()
			stand(r, e.pick) cap:Say("")
			-- erst sehen, wer wo steht, dann wackelt es, dann versinken sie
			UI.Tween("lava1", 0.7, 0, 1, function(p) if id == run then for _, f in ipairs(e.sunk) do stone(f, math.sin(p * 50) * 2.5 * p, 1, 1) end end end, "linear", function()
				if id ~= run then return end
				if show() then ns.Sound("fall") if has(e.hit, r.me) then UI.Shake() end end
				UI.Tween("lava2", 0.6, 1, 0, function(p)
					if id ~= run then return end
					for _, f in ipairs(e.sunk) do stone(f, 0, 0.55 + 0.45 * p, p) end
					for _, i in ipairs(e.hit) do tokens[i]:SetAlpha(e.all and 1 or p) end
				end, "linear", function()
					if id ~= run then return end
					for _, f in ipairs(e.sunk) do bd.tiles[f]:Hide() end
					if e.all then cap:Say("Alle erwischt, alle bleiben!", "gem")
					elseif #e.hit == 0 then cap:Say("Keiner erwischt!", "place")
					else cap:Say(#e.hit == 1 and says(r, e.hit[1], "bist raus!", "ist raus!") or has(e.hit, r.me) and "Du bist raus!" or list(r, e.hit) .. " sind raus!", has(e.hit, r.me) and "lose" or "draw") end
					C_Timer.After(1, function() if id == run then done() end end)
				end)
			end, 0.7)
		end
	end
	function bd:Win(r, i) heads[i]:Halo(true) end
	function bd:Stop() run = run + 1 for _, a in ipairs(tokens) do a:Hide() end end
	function bd:Hand() return pit end
	function bd:Held() return false end
	local time = 0
	function bd.Wiggle(dt)
		time = time + (dt or 0)
		local x, y = 0.14 + 0.13 * math.sin(time * 0.21), 0.14 + 0.13 * math.cos(time * 0.17)
		lava:SetTexCoord(x, x + 0.72, y, y + 0.72) heat:SetAlpha(0.22 + 0.14 * math.sin(time * 1.6))
	end
	return bd
end

---------------------------------------------------------------- Roulette: oben der Kessel, darunter der Tisch
local ORDER = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26 }
local POCKET = {} for i, n in ipairs(ORDER) do POCKET[n] = (i - 1) * PI2 / 37 end
local NAME = { [38] = "Rot", [39] = "Schwarz", [40] = "Gerade", [41] = "Ungerade", [42] = "1 bis 18", [43] = "19 bis 36", [44] = "1 bis 12", [45] = "13 bis 24", [46] = "25 bis 36",
	[47] = "die linke Reihe", [48] = "die mittlere Reihe", [49] = "die rechte Reihe" }
local LABEL = { [44] = "1. Dutzend", [45] = "2. Dutzend", [46] = "3. Dutzend", [47] = "2 zu 1", [48] = "2 zu 1", [49] = "2 zu 1", [42] = "1–18", [43] = "19–36" }
local REDC, BLACKC, GREENC = { 0.72, 0.13, 0.11 }, { 0.09, 0.10, 0.12 }, { 0.07, 0.48, 0.23 }
function V.big.roulette(tab)
	local K = ns.RoundRules
	local RED, PASS = K.RED, K.PASS
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -68)
	local run, sel, held, angle, ball = 0, nil, false, 0, nil
	bd.big, bd.main, bd.cells = true, true, {}
	-- Kessel
	local bowl = UI.Frame(bd, 126, 126) bowl:SetPoint("TOPLEFT", 10, 0) bowl:EnableMouse(true)
	local wheel = UI.Tex(bowl, "gr_kessel", "ARTWORK", 0) wheel:SetSize(111, 111) wheel:SetPoint("CENTER")
	local rim = UI.Tex(bowl, "gr_kranz", "ARTWORK", 1) rim:SetAllPoints()
	local top = UI.Frame(bowl, 126, 126) top:SetPoint("CENTER") top:SetFrameLevel(bowl:GetFrameLevel() + 3) top:EnableMouse(false)
	local dot = UI.Tex(top, "gr_kugel", "OVERLAY", 2) dot:SetSize(10, 10)
	local lure = UI.Tex(top, "glow", "OVERLAY", 1, 1, 1, 1, 0.8) lure:SetBlendMode("ADD") lure:SetSize(46, 46) lure:Hide()
	local function roll(a, rad) ball = { a, rad } dot:SetPoint("CENTER", bowl, "CENTER", math.sin(a) * rad, math.cos(a) * rad) end
	-- rechts daneben: Drehung, letzte Zahl, mein Stand, die Bank
	local side = UI.Frame(bd, 138, 126) side:SetPoint("TOPRIGHT", -8, 0)
	local nr = UI.Text(side, 11.5, "", SAND) nr:SetPoint("TOP", 0, -4)
	local plate = UI.Tex(side, "round", "ARTWORK", 0) plate:SetSize(44, 44) plate:SetPoint("TOP", 0, -20) plate:Hide()
	local holder = UI.Frame(side, 44, 44) holder:SetPoint("TOP", 0, -20) holder.ground = "dark"
	local num = UI.Text(holder, 22, "", C.white, UI.DISPLAY) num:SetPoint("CENTER")
	local net = UI.Text(side, 15, "", C.gold, UI.DISPLAY) net:SetPoint("TOP", 0, -72)
	local bank = UI.Text(side, 10.5, "", C.white) bank:SetPoint("TOP", 0, -93)
	local limit = UI.Text(side, 10, "", SAND) limit:SetPoint("TOP", 0, -108)
	-- Tisch
	local ROW = 17.2
	local felt = UI.Frame(bd, 268, ROW * 14 + 4) felt:SetPoint("TOP", 0, -130) felt.ground = "dark"
	UI.Slice(felt, 7, { 0.04, 0.25, 0.16 }, 1)
	local EV, DZ, NU = 72, 58, 44
	local function cell(spot, x, y, w, h, text, col, z)
		local b = UI.Frame(felt, w - 1.5, h - 1.5, "Button") b:SetPoint("TOPLEFT", 2 + x, -2 - y)
		local t = UI.Tex(b, nil, "BACKGROUND", 1) t:SetAllPoints() local c = col or { 1, 1, 1, 0.10 } t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
		b.on = UI.Tex(b, nil, "BORDER", 0) b.on:SetAllPoints() b.on:SetColorTexture(1, 0.82, 0.30, 0.62) b.on:Hide()
		b.hit = UI.Tex(b, nil, "BORDER", 1) b.hit:SetAllPoints() b.hit:SetColorTexture(1, 1, 1, 0.75) b.hit:Hide()
		b.l = UI.Text(b, z or 10.5, text, C.white) b.l:SetPoint("CENTER") UI.Fit(b.l, w - 6, z or 10.5)
		b.chip = UI.Tex(b, "gr_chip", "ARTWORK", 1) b.chip:SetSize(15, 15) b.chip:SetPoint("RIGHT", 1, 0) b.chip:Hide()
		b.n = UI.Text(b, 9, "", C.white, UI.DISPLAY) b.n:SetPoint("CENTER", b.chip, "CENTER", 0, 0)
		b:SetScript("OnClick", function() bd:Choose(spot) end)
		bd.cells[spot] = b
	end
	cell(1, EV + DZ, 0, NU * 3, ROW, "0", GREENC)
	for n = 1, 36 do cell(n + 1, EV + DZ + (n - 1) % 3 * NU, ROW * math.ceil(n / 3), NU, ROW, n, RED[n] and REDC or BLACKC) end
	for k, s in ipairs({ 42, 40, 38, 39, 41, 43 }) do cell(s, 0, ROW * (2 * k - 1), EV, ROW * 2, LABEL[s] or NAME[s], s == 38 and REDC or s == 39 and BLACKC or nil, 12) end
	for k = 0, 2 do cell(44 + k, EV, ROW * (1 + 4 * k), DZ, ROW * 4, (k + 1) .. ". Dutzend", nil, 10.5) cell(47 + k, EV + DZ + k * NU, ROW * 13, NU, ROW, "2 zu 1", nil, 9.5) end
	cell(PASS, 0, ROW * 13, EV + DZ, ROW, "Aussetzen", nil, 10.5)
	local role = UI.Text(felt, 10.5, "", SAND) role:SetPoint("CENTER", felt, "TOPLEFT", 2 + (EV + DZ) / 2, -2 - ROW / 2)
	local over = UI.Frame(bd, 268, 110) over:SetPoint("CENTER", felt, "CENTER", 0, 10) over:SetFrameLevel(felt:GetFrameLevel() + 12) over.ground = "dark"
	local cap = UI.Captions(over, "runderoulette") cap.game = "runde" cap:Tip("")
	bd.cap, bd.over = cap, over

	local function dealer(r) return r.me == K.Bank(r.S) end
	local function amount(r, n) return r.stake and ns.StakeText(math.abs(n) * r.stake) or math.abs(n) .. (math.abs(n) == 1 and " Chip" or " Chips") end
	V.Amount = function(r, n) return (n > 0 and "+" or n < 0 and "-" or "") .. amount(r, n) end
	function bd:Choose(spot)
		if not V:Ready() or dealer(ns.round) then return end
		ns.Sound("tap") sel = spot
		for s, b in pairs(self.cells) do b.on:SetShown(s == sel) end
		V:Step()
	end
	local function clear() sel = nil for _, b in pairs(bd.cells) do b.on:Hide() end end
	-- Chips: meiner golden, sonst steht darauf, wie viele hier gesetzt haben
	local function chips(r, bets)
		local n = {}
		for _, s in pairs(bets or {}) do n[s] = (n[s] or 0) + 1 end
		for s, b in pairs(bd.cells) do
			b.chip:SetShown(n[s] ~= nil) b.n:SetText(n[s] and n[s] > 1 and n[s] or "")
			if n[s] then if bets[r.me] == s then b.chip:SetVertexColor(1, 0.78, 0.25, 1) else b.chip:SetVertexColor(0.45, 0.68, 0.95, 1) end end
		end
	end
	local function plateOf(n)
		plate:SetShown(n ~= nil) num:SetText(n or "")
		if n then local c = n == 0 and GREENC or RED[n] and REDC or BLACKC plate:SetVertexColor(c[1], c[2], c[3], 1) end
	end
	local grip = UI.Grab(bowl, function() return V:Ready() and ns.RoundCanSpin() end, function(on) held = on end, function() if V:May() then ns.RoundSpin() end end)
	function bd:Reset(r)
		run = run + 1 grip:Cancel() held = false UI.Stop("kessel")
		clear() chips(r) plateOf(nil) cap:Say("") roll(0.4, 57)
		for _, b in pairs(self.cells) do b.hit:Hide() end
		role:SetText(dealer(r) and "Du bist die Bank" or "") nr:SetText("") net:SetText("") bank:SetText("") limit:SetText("")
	end
	function bd:Strip(r, s)
		if not s.net then return end
		local b = K.Bank(r.S)
		nr:SetText("Drehung " .. math.max(1, s.nr) .. " von " .. r.mode)
		net:SetText(s.net[r.me] == 0 and "Dein Stand: 0" or V.Amount(r, s.net[r.me])) UI.Fit(net, 136, 15, UI.DISPLAY)
		bank:SetText(dealer(r) and "Du bist die Bank" or "Bank: " .. ns.Short(r.seats[b].name)) UI.Fit(bank, 136, 10.5)
		local max = r.S.opt.cap
		limit:SetText(max and "zahlt höchstens noch " .. ns.StakeText(math.max(0, max + s.net[b]) * r.stake) or "") UI.Fit(limit, 136, 10, nil, 7)
	end
	function bd:Idle(r)
		if r.S.phase ~= "play" then return end
		if cap.title:GetText() ~= "" then cap:Say("") end
		if sel and not r.S.due[r.me] and not r.asked then clear() end
	end
	function bd:Line(r)
		local n = 0 for i in pairs(r.S.due) do if i ~= K.Bank(r.S) then n = n + 1 end end
		if dealer(r) then
			if ns.RoundCanSpin() then return n == 0 and "Nimm die Kugel und lass sie los!" or "Du kannst drehen, " .. n .. (n == 1 and " fehlt noch" or " fehlen noch") end
			return "Warte auf die Einsätze ..."
		end
		if r.S.due[r.me] then return sel and "" or "Tipp auf ein Feld" end
		return n == 0 and ns.Short(r.seats[K.Bank(r.S)].name) .. " dreht gleich" or missing(r, "%s noch setzen", K.Bank(r.S))
	end
	-- großer Knopf: der gewählte Einsatz
	function bd:Main(r)
		if dealer(r) or not r.S.due[r.me] or not sel then return end
		local text = sel == PASS and "Diese Drehung aussetzen" or (r.stake and ns.StakeText(r.stake) .. " auf " or "Auf ") .. (NAME[sel] or "die " .. sel - 1) .. " setzen"
		return text, V:Ready() and not r.asked, function() if V:Ready() then ns.RoundBet(sel) end end
	end
	function bd:Play(r, e, done)
		local id = run
		if e.k == "bet" then chips(r, e.snap.bets) if e.i == r.me then clear() if show() then ns.Sound("gem") end end return 0
		elseif e.k == "full" then if e.i == r.me then cap:Say("Das kann die Bank nicht zahlen", "draw") return 1.2 end return 0
		elseif e.k == "bets" then clear() chips(r) for _, b in pairs(self.cells) do b.hit:Hide() end return 0
		elseif e.k == "empty" then cap:Say("Keiner hat gesetzt") return 0.9
		elseif e.k == "broke" then cap:Say("Die Bank ist gesprengt!", e.i == r.me and "lose" or "gem") return 1.6
		elseif e.k == "spin" then
			chips(r, e.bets) cap:Say("") plateOf(nil)
			local from = angle
			local to = from + PI2 * 1.6 + math.random() * PI2
			local stop, tick = POCKET[e.n] - to, 0
			UI.Tween("kessel", 3.6, 0, 1, function(p)
				if id ~= run then return end
				angle = from + (to - from) * p wheel:SetRotation(angle)
				local q = math.max(0, (p - 0.72) / 0.28)
				roll(stop - (1 - p) * PI2 * 6, 57 - 17 * math.min(1, q * 1.15) + (q > 0 and q < 0.9 and math.abs(math.sin(q * 14)) * 3 * (1 - q) or 0))
				if GetTime() - tick >= 0.09 + p * 0.25 then tick = GetTime() if show() and p < 0.97 then ns.Sound("count") end end
			end, "out", function()
				if id ~= run then return end
				angle = to % PI2 plateOf(e.n) self.cells[e.n + 1].hit:Show()
				local w, b = e.won[r.me], K.Bank(r.S)
				local mine = r.me == b and 0 or w or 0
				if r.me == b then for i, v in pairs(e.won) do if i ~= b then mine = mine - v end end end
				local color = e.n == 0 and "Null" or e.n .. (RED[e.n] and " rot" or " schwarz")
				cap:Say(mine > 0 and color .. ": du gewinnst " .. amount(r, mine) .. "!" or mine < 0 and color .. ": du verlierst " .. amount(r, mine) or color .. "!", mine > 0 and "gem" or mine < 0 and "draw" or "place")
				if mine > 0 and w and w >= 35 then UI.Blaze() end
				C_Timer.After(1.7, function() if id == run then done() end end)
			end)
		end
	end
	function bd:Win() end
	function bd:Stop() run = run + 1 held = false grip:Cancel() UI.Stop("kessel") end
	function bd:Hand() return bowl end
	function bd:Held() return held end
	local time = 0
	function bd.Wiggle(dt)
		time = time + (dt or 0)
		grip:Step()
		local r = ns.round
		if held then
			local x, y = mouse(bowl)
			dot:SetPoint("CENTER", bowl, "CENTER", x + math.random() * 3 - 1.5, y + math.random() * 3 - 1.5) dot:SetSize(15, 15)
		elseif ball then dot:SetSize(10, 10) roll(ball[1], ball[2]) end
		local on = r and r.S and not held and ns.RoundCanSpin() and V:Ready()
		lure:SetShown(on or false)
		if on then lure:SetPoint("CENTER", dot, "CENTER") lure:SetAlpha(0.55 + 0.35 * math.sin(time * 5)) end
	end
	return bd
end
