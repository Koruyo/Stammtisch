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
-- „Cora ist raus!", „Du und Emil seid raus!", „Cora, Emil und Fred sind raus!", „5 Leute sind raus!"
local function out(r, l)
	local me = has(l, r.me)
	if #l == 1 then return says(r, l[1], "bist raus!", "ist raus!") end
	if #l > 3 then return me and "Du bist raus!" or #l .. " Leute sind raus!" end
	local t = { me and "Du" or nil }
	for _, i in ipairs(l) do if i ~= r.me then t[#t + 1] = ns.Short(r.seats[i].name) end end
	return table.concat(t, ", ", 1, #t - 1) .. " und " .. t[#t] .. (me and " seid raus!" or " sind raus!")
end
-- Funken, Rauch, Münzen: fliegende Bilder aus einem Vorrat. Burst(x, y, Anzahl, o) wirft welche los, Step(dt) bewegt sie.
-- o: tex, add (leuchtet), size, grow, speed, up, grav, life, spin, col, alpha
local function flying(parent, level)
	local f = UI.Frame(parent, 10, 10) f:SetFrameLevel(level) f:EnableMouse(false)
	local free, on = {}, {}
	function f:Burst(x, y, n, o)
		if not show() then return end
		for _ = 1, n do
			local l = free[o.tex] or {} free[o.tex] = l
			local b = table.remove(l)
			if not b then
				if #on > 90 then return end
				b = { t = UI.Tex(f, o.tex, "OVERLAY", 1) } if o.add then b.t:SetBlendMode("ADD") end
			end
			local a, v = math.random() * PI2, (o.speed or 0) * (0.3 + 0.7 * math.random())
			b.o, b.x, b.y, b.vx, b.vy = o, x + (math.random() - 0.5) * (o.wide or 0), y + (math.random() - 0.5) * (o.high or 0), math.cos(a) * v, math.sin(a) * v + (o.up or 0)
			b.age, b.life, b.r, b.vr, b.s = 0, (o.life or 0.8) * (0.6 + 0.4 * math.random()), math.random() * PI2, (math.random() - 0.5) * (o.spin or 0), (o.size or 10) * (0.6 + 0.6 * math.random())
			local c = o.col b.t:SetVertexColor(c and c[1] or 1, c and c[2] or 1, c and c[3] or 1, 1)
			b.t:Hide() on[#on + 1] = b
		end
	end
	function f:Step(dt)
		dt = math.min(dt, 0.05)
		for i = #on, 1, -1 do
			local b = on[i] local o = b.o
			b.age = b.age + dt
			local p = b.age / b.life
			if p >= 1 then b.t:Hide() table.remove(on, i) table.insert(free[o.tex], b)
			else
				b.vy = b.vy - (o.grav or 0) * dt
				b.x, b.y, b.r = b.x + b.vx * dt, b.y + b.vy * dt, b.r + b.vr * dt
				local s = b.s * (1 + (o.grow or -0.6) * p)
				b.t:SetSize(s, s) b.t:SetRotation(b.r) b.t:SetAlpha((o.alpha or 1) * math.min(1, (1 - p) * 2, p * 12))
				b.t:SetPoint("CENTER", f, "CENTER", b.x, b.y) b.t:Show()
			end
		end
	end
	function f:Clear() for i = #on, 1, -1 do on[i].t:Hide() table.insert(free[on[i].o.tex], table.remove(on, i)) end end
	return f
end
local GLINT = { tex = "p_ember", add = true, size = 7, speed = 40, up = 20, grav = 120, life = 0.5 } -- von der Lunte
local BLAST = { tex = "gr_funke", add = true, size = 15, speed = 330, up = 40, grav = 300, life = 1, spin = 12 }
local SMOKE = { tex = "gr_rauch", size = 60, grow = 1.4, speed = 90, up = 26, life = 1.5, spin = 1.5, col = { 0.35, 0.32, 0.34 }, alpha = 0.75 }
local EMBER = { tex = "p_ember", add = true, size = 8, speed = 12, up = 34, life = 2.4, wide = 240, high = 200 }
local SPLASH = { tex = "p_ember", add = true, size = 13, speed = 90, up = 90, grav = 300, life = 0.8, wide = 30 }
local FUME = { tex = "gr_rauch", size = 34, grow = 1.2, speed = 14, up = 30, life = 1.1, spin = 1, col = { 0.4, 0.3, 0.28 }, alpha = 0.5, wide = 20 }
local COIN = { tex = "muenze_k", size = 20, grow = 0, speed = 150, up = 190, grav = 460, life = 1.6, spin = 14 }
local STAR = { tex = "gr_funke", add = true, size = 14, speed = 170, up = 30, grav = 120, life = 0.9, spin = 8 }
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
	local bomb = UI.Frame(bd, 108, 108) bomb:EnableMouse(false)
	local hot = UI.Tex(bomb, "glow", "BACKGROUND", 0, 1, 0.4, 0.05, 1) hot:SetBlendMode("ADD") hot:SetSize(210, 210) hot:SetPoint("CENTER", 0, -9)
	local body = UI.Tex(bomb, "gr_bombe", "ARTWORK", 2) body:SetAllPoints()
	local glut = UI.Tex(bomb, "gr_glut", "ARTWORK", 3) glut:SetBlendMode("ADD") glut:SetAllPoints() -- je kürzer die Lunte, desto heller
	local fuse = {}
	local function link(k) return 15 + k * 4.4 + (k > 5 and (k - 5) * 0.9 or 0), 33 + 5.6 * k - 0.36 * k * k end
	for k = 1, 10 do
		local t = UI.Tex(bomb, "round", "ARTWORK", 1, k % 2 == 0 and 0.62 or 0.88, k % 2 == 0 and 0.46 or 0.72, k % 2 == 0 and 0.24 or 0.44, 1) t:SetSize(7, 7)
		local x, y = link(k) t:SetPoint("CENTER", bomb, "CENTER", x, y)
		fuse[k] = t
	end
	local tip = UI.Tex(bomb, "glow", "ARTWORK", 4, 1, 0.75, 0.3, 0.9) tip:SetBlendMode("ADD") tip:SetSize(46, 46)
	local spark = UI.Tex(bomb, "gr_funke", "ARTWORK", 5) spark:SetSize(26, 26) spark:SetBlendMode("ADD")
	local boom = UI.Frame(bd, 10, 10) boom:SetFrameLevel(bd:GetFrameLevel() + 14)
	local flash = UI.Tex(boom, "glow", "OVERLAY", 0, 1, 0.8, 0.45, 1) flash:SetBlendMode("ADD") flash:SetSize(760, 760) flash:SetPoint("CENTER") flash:Hide()
	local wave = UI.Tex(boom, "gr_welle", "OVERLAY", 1) wave:SetBlendMode("ADD") wave:SetPoint("CENTER") wave:Hide()
	local blast = UI.Tex(boom, "gr_knall", "OVERLAY", 2) blast:SetSize(330, 330) blast:SetPoint("CENTER") blast:Hide() -- 4 x 4 Bilder
	local bits = flying(bd, bd:GetFrameLevel() + 15)
	local fuseX, fuseY, heat = 0, 0, 0
	local function calm() for _, t in ipairs({ flash, wave, blast }) do t:Hide() end bits:Clear() end
	bomb:SetFrameLevel(bd:GetFrameLevel() + 10)
	local over = UI.Frame(bd, 190, 178) over:SetPoint("CENTER") over:SetFrameLevel(bd:GetFrameLevel() + 18)
	local cap = UI.Captions(over, "rundebombe") cap.game, cap.plain = "runde", true
	local say = cap.Say
	function cap:Say(text, sound) say(cap, text, sound) UI.Fit(cap.title, 196, 20, UI.DISPLAY) end
	cap:Tip("")
	bd.cap, bd.over = cap, over
	local odds = UI.Text(over, 12, "", SAND) odds:SetPoint("CENTER", over, "CENTER", 0, -58)
	local grab = UI.Frame(bd, 120, 120) grab:EnableMouse(true) grab:SetPoint("CENTER") grab:SetFrameLevel(bd:GetFrameLevel() + 20)

	local function put(x, y, k) spot = { x, y, k } bomb:SetScale(k) bomb:SetPoint("CENTER", bd, "CENTER", x / k, y / k) end
	-- Platz der Bombe bei i: vor dem Bild, bei mir groß in der Mitte
	local function home(r, i) if i == r.me then return 0, 0, 1.1 end return bd.at[i][1] * 0.56, bd.at[i][2] * 0.6, 0.62 end
	local function rope(n)
		for k, t in ipairs(fuse) do t:SetShown(k <= n) end
		local x, y = link(math.max(1, n)) fuseX, fuseY = x + 2, y + 2 spark:SetPoint("CENTER", bomb, "CENTER", fuseX, fuseY) tip:SetPoint("CENTER", bomb, "CENTER", fuseX, fuseY)
		heat = 1 - (n - 1) / math.max(1, tonumber(ns.round and ns.round.mode) or 10)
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
		calm() bomb:Hide() cap:Say("") odds:SetText("")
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
	function bd:Line(r) return r.S.due[r.me] and "Nimm die Bombe und zieh sie zu jemandem!" or ns.Short(r.seats[r.S.turn].name) .. " hat die Bombe, noch " .. alive(r.S) .. " dabei" end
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
					boom:SetPoint("CENTER", bd, "CENTER", x, y) blast:Show() flash:Show() wave:Show()
					bits:Burst(x, y, 34, BLAST) bits:Burst(x, y, 12, SMOKE)
					if show() then ns.Sound("fall") UI.Shake() end
					UI.Tween("bombeknall", 0.9, 0, 1, function(p)
						local k = math.min(15, math.floor(p * 16)) local u, v = k % 4 / 4, math.floor(k / 4) / 4
						blast:SetTexCoord(u, u + 0.25, v, v + 0.25)
						wave:SetSize(40 + 400 * p, 40 + 400 * p) wave:SetAlpha(math.max(0, 1 - p * 1.5)) flash:SetAlpha(math.max(0, 1 - p * 3))
					end, "linear", function() for _, t in ipairs({ flash, wave, blast }) do t:Hide() end if id == run then done() end end)
				end)
				return
			end
			if show() then ns.Sound("swoosh") end
			local tx, ty, tk = home(r, e.to)
			UI.Tween("bombeflug", 0.45, 0, 1, function(p)
				if id ~= run then return end
				put(x + (tx - x) * p, y + (ty - y) * p + math.sin(p * math.pi) * 26, k + (tk - k) * p) local a = math.sin(p * math.pi) * (e.i % 2 == 0 and 0.8 or -0.8) body:SetRotation(a) glut:SetRotation(a)
			end, "inOut", function() if id ~= run then return end body:SetRotation(0) glut:SetRotation(0) rope(e.max - 1) done() end)
			return
		elseif e.k == "boom" then
			local me = has(e.list, r.me)
			cap:Say(out(r, e.list), me and "lose" or "draw")
			return 1.2
		end
	end
	function bd:Win(r, i) self.seats[i].av:Halo(true) end
	function bd:Stop() run = run + 1 up, held = false, false grip:Cancel() bomb:Hide() calm() end
	function bd:Hand() return grab end
	function bd:Held() return held end
	local time = 0
	function bd.Wiggle(dt)
		time = time + (dt or 0)
		grip:Step()
		bits:Step(dt or 0)
		local k = 30 + math.sin(time * 17) * 7 spark:SetSize(k, k) spark:SetRotation(time * 5)
		local beat = 0.5 + 0.5 * math.sin(time * (3 + 11 * heat)) -- schlägt schneller, je heißer sie ist
		glut:SetAlpha(math.min(1, 0.12 + 0.6 * heat + (0.12 + 0.3 * heat) * beat)) hot:SetAlpha(0.15 + 0.45 * heat + 0.25 * heat * beat)
		if up and spot then
			if math.random() < (dt or 0) * 28 then bits:Burst(spot[1] + fuseX * spot[3], spot[2] + fuseY * spot[3], 1, GLINT) end
			local s = heat > 0.55 and not held and (heat - 0.5) * 3.2 or 0
			body:SetPoint("TOPLEFT", (math.random() - 0.5) * s, (math.random() - 0.5) * s) body:SetPoint("BOTTOMRIGHT", (math.random() - 0.5) * s, (math.random() - 0.5) * s)
		end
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
	local pit = UI.Frame(bd, 264, 264) pit:SetPoint("TOP", 0, -62) pit.ground = "dark"
	local lava = UI.Tex(pit, "gr_lava", "BACKGROUND", 0) lava:SetPoint("TOPLEFT", 1, -1) lava:SetPoint("BOTTOMRIGHT", -1, 1)
	local flow = UI.Tex(pit, "gr_lavaglut", "BACKGROUND", 1) flow:SetBlendMode("ADD") flow:SetAllPoints(lava)
	local heat = UI.Tex(pit, "glow", "BACKGROUND", 2, 1, 0.45, 0.05, 0.3) heat:SetBlendMode("ADD") heat:SetSize(300, 300) heat:SetPoint("CENTER")
	local rim = UI.Frame(pit, 286, 286) rim:SetPoint("CENTER") rim:EnableMouse(false)
	UI.Tex(rim, "gr_grube", "ARTWORK"):SetAllPoints()
	local bits = flying(pit, pit:GetFrameLevel() + 11)
	local function place(f) return ((f - 1) % 4 - 1.5) * 61, (1.5 - math.floor((f - 1) / 4)) * 61 end
	local function stone(f, x, k, a) local t = bd.tiles[f] local px, py = place(f) t:SetScale(k) t:SetPoint("CENTER", pit, "CENTER", (px + x) / k, py / k) t:SetAlpha(a) t.crack:SetAlpha(0) end
	for f = 1, 16 do
		local t = UI.Frame(pit, 62, 62, "Button")
		local u, v = (f * 5 + math.floor((f - 1) / 4)) % 2 / 2, math.floor((f * 7 + 3) / 4) % 2 / 2 -- vier Sorten Stein
		local p = UI.Tex(t, "gr_platten", "ARTWORK", 0) p:SetAllPoints() p:SetTexCoord(u, u + 0.5, v, v + 0.5)
		t.crack = UI.Tex(t, "gr_risse", "ARTWORK", 2) t.crack:SetBlendMode("ADD") t.crack:SetAllPoints() t.crack:SetTexCoord(u, u + 0.5, v, v + 0.5) t.crack:SetAlpha(0)
		t.on = UI.Tex(t, "glow", "ARTWORK", 1, C.gold, 0.8) t.on:SetBlendMode("ADD") t.on:SetSize(84, 84) t.on:SetPoint("CENTER") t.on:Hide()
		t:SetScript("OnClick", function() if V:Ready() and ns.RoundPick(f) then mine = f ns.Sound("place") bd:Mark() end end)
		bd.tiles[f] = t stone(f, 0, 1, 1)
	end
	for i = 1, 20 do local a = UI.Avatar(pit, 24) a:SetFrameLevel(pit:GetFrameLevel() + 8) a:Hide() tokens[i] = a end
	local over = UI.Frame(bd, 264, 40) over:SetPoint("TOP", 0, 39) over:SetFrameLevel(pit:GetFrameLevel() + 14) -- dort steht sonst, wer dran ist
	local cap = UI.Captions(over, "rundelava") cap.game, cap.plain = "runde", true cap:Tip("")
	local say = cap.Say
	function cap:Say(text, sound) say(cap, text, sound) UI.Fit(cap.title, 262, 17, UI.DISPLAY) end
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
			UI.Tween("lava1", 1, 0, 1, function(p) if id == run then for _, f in ipairs(e.sunk) do stone(f, math.sin(p * 50) * 3 * p, 1, 1) bd.tiles[f].crack:SetAlpha(p) end end end, "linear", function()
				if id ~= run then return end
				if show() then ns.Sound("fall") if #e.hit > 0 then UI.Shake() end end
				for _, f in ipairs(e.sunk) do local x, y = place(f) bits:Burst(x, y, 8, SPLASH) bits:Burst(x, y, 1, FUME) end
				UI.Tween("lava2", 0.6, 1, 0, function(p)
					if id ~= run then return end
					for _, f in ipairs(e.sunk) do stone(f, 0, 0.55 + 0.45 * p, p) bd.tiles[f].crack:SetAlpha(1) end
					for _, i in ipairs(e.hit) do tokens[i]:SetAlpha(e.all and 1 or p) end
				end, "linear", function()
					if id ~= run then return end
					for _, f in ipairs(e.sunk) do bd.tiles[f]:Hide() end
					if e.all then cap:Say("Alle erwischt, alle bleiben!", "gem")
					elseif #e.hit == 0 then cap:Say("Keiner erwischt!", "place")
					else cap:Say(out(r, e.hit), has(e.hit, r.me) and "lose" or "draw") end
					C_Timer.After(1, function() if id == run then done() end end)
				end)
			end, 0.7)
		end
	end
	function bd:Win(r, i) heads[i]:Halo(true) end
	function bd:Stop() run = run + 1 for _, a in ipairs(tokens) do a:Hide() end bits:Clear() end
	function bd:Hand() return pit end
	function bd:Held() return false end
	local time = 0
	function bd.Wiggle(dt)
		time = time + (dt or 0)
		local x, y = 0.2 + 0.19 * math.sin(time * 0.13), 0.2 + 0.19 * math.cos(time * 0.1)
		lava:SetTexCoord(x, x + 0.58, y, y + 0.58)
		x, y = 0.2 + 0.19 * math.sin(time * 0.13 + 0.25), 0.2 + 0.19 * math.cos(time * 0.1 + 0.2) -- läuft etwas voraus: Es sieht aus, als flösse sie
		flow:SetTexCoord(x, x + 0.58, y, y + 0.58) flow:SetAlpha(0.35 + 0.3 * math.sin(time * 1.9)) heat:SetAlpha(0.14 + 0.1 * math.sin(time * 1.3))
		bits:Step(dt or 0) if math.random() < (dt or 0) * 9 then bits:Burst(0, 0, 1, EMBER) end
	end
	return bd
end

---------------------------------------------------------------- Roulette: oben der Kessel, darunter der Tisch
local ORDER = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26 }
local POCKET = {} for i, n in ipairs(ORDER) do POCKET[n] = (i - 1) * PI2 / 37 end
local NAME = { [38] = "Rot", [39] = "Schwarz", [40] = "Gerade", [41] = "Ungerade", [42] = "1 bis 18", [43] = "19 bis 36", [44] = "1 bis 12", [45] = "13 bis 24", [46] = "25 bis 36",
	[47] = "die linke Reihe", [48] = "die mittlere Reihe", [49] = "die rechte Reihe" }
local LABEL = { [44] = "1. Dutzend", [45] = "2. Dutzend", [46] = "3. Dutzend", [47] = "2 zu 1", [48] = "2 zu 1", [49] = "2 zu 1", [42] = "1–18", [43] = "19–36" }
local REDC, BLACKC, GREENC = { 0.86, 0.13, 0.12 }, { 0.15, 0.16, 0.20 }, { 0.08, 0.62, 0.30 }
function V.big.roulette(tab)
	local K = ns.RoundRules
	local RED, PASS = K.RED, K.PASS
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -68)
	local run, sel, held, angle, ball = 0, nil, false, 0, nil
	bd.big, bd.main, bd.cells = true, true, {}
	-- Kessel
	local bowl = UI.Frame(bd, 126, 126) bowl:SetPoint("TOPLEFT", 10, 0) bowl:EnableMouse(true)
	local wheel = UI.Tex(bowl, "gr_kessel", "ARTWORK", 0) wheel:SetSize(111, 111) wheel:SetPoint("CENTER")
	UI.Tex(bowl, "gr_glanz", "ARTWORK", 1):SetAllPoints(wheel)
	UI.Tex(bowl, "gr_kranz", "ARTWORK", 2):SetAllPoints()
	local aura = UI.Tex(bowl, "glow", "BACKGROUND", 0, 1, 0.7, 0.25, 0.5) aura:SetBlendMode("ADD") aura:SetSize(230, 230) aura:SetPoint("CENTER")
	local top = UI.Frame(bowl, 126, 126) top:SetPoint("CENTER") top:SetFrameLevel(bowl:GetFrameLevel() + 3) top:EnableMouse(false)
	local lamps, ghosts, party, spins = {}, {}, 0, false -- Lämpchen im Rand: Lauflicht beim Drehen, alle blinken beim Gewinn
	for i = 1, 16 do
		local a = i * PI2 / 16 + PI2 / 32
		local t = UI.Tex(top, "glow", "OVERLAY", 0, 1, 0.82, 0.4, 1) t:SetBlendMode("ADD") t:SetSize(17, 17) t:SetPoint("CENTER", math.sin(a) * 57.5, math.cos(a) * 57.5) lamps[i] = t
	end
	for i = 1, 5 do local t = UI.Tex(top, "round", "OVERLAY", 1, 0.8, 0.9, 1, 1) t:SetBlendMode("ADD") t:SetSize(9 - i, 9 - i) t:Hide() ghosts[i] = t end
	local dot = UI.Tex(top, "gr_kugel", "OVERLAY", 2) dot:SetSize(10, 10)
	local bits = flying(bd, bd:GetFrameLevel() + 30)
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
	UI.Tex(felt, "gr_feld", "BACKGROUND", 0, 0.85, 0.62, 0.25, 1):SetAllPoints() -- goldene Kante
	local cloth = UI.Tex(felt, "gr_filz", "BACKGROUND", 1) cloth:SetPoint("TOPLEFT", 1.5, -1.5) cloth:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
	local EV, DZ, NU = 72, 58, 44
	local function cell(spot, x, y, w, h, text, col, z)
		local b = UI.Frame(felt, w - 1.5, h - 1.5, "Button") b:SetPoint("TOPLEFT", 2 + x, -2 - y)
		local c = col or { 0.12, 0.50, 0.34, 0.5 }
		local t = UI.Tex(b, "gr_feld", "BACKGROUND", 2, c[1], c[2], c[3], c[4] or 1) t:SetAllPoints()
		b.on = UI.Tex(b, nil, "BORDER", 0) b.on:SetAllPoints() b.on:SetColorTexture(1, 0.82, 0.30, 0.62) b.on:Hide()
		b.hit = UI.Tex(b, nil, "BORDER", 1) b.hit:SetAllPoints() b.hit:SetColorTexture(1, 0.74, 0.18, 0.9) b.hit:Hide()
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
	local over = UI.Frame(bd, 268, 40) over:SetPoint("TOP", 0, 37) over:SetFrameLevel(felt:GetFrameLevel() + 12)
	local cap = UI.Captions(over, "runderoulette") cap.game, cap.plain = "runde", true cap:Tip("")
	local say = cap.Say
	function cap:Say(text, sound) say(cap, text, sound) UI.Fit(cap.title, 262, 17, UI.DISPLAY) end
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
		run = run + 1 grip:Cancel() held = false UI.Stop("kessel") party, spins = 0, false bits:Clear()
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
			spins = true
			UI.Tween("kessel", 3.6, 0, 1, function(p)
				if id ~= run then return end
				angle = from + (to - from) * p wheel:SetRotation(angle)
				local q = math.max(0, (p - 0.72) / 0.28)
				for i, t in ipairs(ghosts) do -- Schweif der Kugel
					local a = stop - (1 - p) * PI2 * 6 - i * 0.11 * (1 - p) * 2
					t:SetShown(p < 0.8) t:SetAlpha((0.5 - i * 0.08) * (1 - p)) t:SetPoint("CENTER", bowl, "CENTER", math.sin(a) * 57, math.cos(a) * 57)
				end
				roll(stop - (1 - p) * PI2 * 6, 57 - 17 * math.min(1, q * 1.15) + (q > 0 and q < 0.9 and math.abs(math.sin(q * 14)) * 3 * (1 - q) or 0))
				if GetTime() - tick >= 0.09 + p * 0.25 then tick = GetTime() if show() and p < 0.97 then ns.Sound("count") end end
			end, "out", function()
				if id ~= run then return end
				spins = false angle = to % PI2 plateOf(e.n) bd:Strip(r, e.snap) self.cells[e.n + 1].hit:Show()
				local w, b = e.won[r.me], K.Bank(r.S)
				local mine = r.me == b and 0 or w or 0
				if r.me == b then for i, v in pairs(e.won) do if i ~= b then mine = mine - v end end end
				local color = e.n == 0 and "Null" or e.n .. (RED[e.n] and " rot" or " schwarz")
				cap:Say(mine > 0 and color .. ": du gewinnst " .. amount(r, mine) .. "!" or mine < 0 and color .. ": du verlierst " .. amount(r, mine) or color .. "!", mine > 0 and "gem" or mine < 0 and "draw" or "place")
				bits:Burst(ball[2] * math.sin(ball[1]) - W / 2 + 73, 186 - 63 + ball[2] * math.cos(ball[1]), 8, STAR)
				if mine > 0 then party = 2.2 bits:Burst(62, 144, 10, STAR) bits:Burst(62, 140, mine >= 10 and 34 or 14, COIN) end
				if mine > 0 and w and w >= 35 then UI.Blaze() UI.Shake() end
				C_Timer.After(1.7, function() if id == run then done() end end)
			end)
		end
	end
	function bd:Win() end
	function bd:Stop() run = run + 1 held, spins = false, false grip:Cancel() UI.Stop("kessel") bits:Clear() for _, t in ipairs(ghosts) do t:Hide() end end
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
		bits:Step(dt or 0) party = math.max(0, party - (dt or 0))
		for i, t in ipairs(lamps) do
			local a = party > 0 and (math.floor(time * 7) % 2 == i % 2 and 1 or 0.25) or spins and math.max(0.12, 1 - (time * 16 - i) % 16 / 6) or 0.4 + 0.22 * math.sin(time * 1.7 + i * PI2 / 4)
			t:SetAlpha(a)
		end
		aura:SetAlpha(party > 0 and 0.6 + 0.3 * math.sin(time * 14) or spins and 0.5 or 0.25)
		local on = r and r.S and not held and ns.RoundCanSpin() and V:Ready()
		lure:SetShown(on or false)
		if on then lure:SetPoint("CENTER", dot, "CENTER") lure:SetAlpha(0.55 + 0.35 * math.sin(time * 5)) end
	end
	return bd
end
