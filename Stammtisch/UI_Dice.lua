-- Stammtisch – Würfeltisch: vorgerechnete 3D-Würfel, die schweben, fallen und liegen bleiben
local _, ns = ...
local UI = ns.UI
local C = UI.C
local CELL, EDGE = 1.92, 1 -- ein Bild ist so viele Würfelkanten breit
local SY, CZ = math.sin(math.rad(56)), math.cos(math.rad(56)) -- Blick schräg von oben
local HOVER, COMMON, FRAMES = 24, 16, 36
-- Weg des Würfels aus der Physik-Berechnung, 30 Bilder je Sekunde: x, y, Höhe in Kanten
ns.DICEPATH = { { -1.419, 0.125, 3.000 }, { -1.443, 0.100, 2.867 }, { -1.466, 0.075, 2.714 }, { -1.489, 0.050, 2.524 }, { -1.513, 0.026, 2.296 }, { -1.536, 0.001, 2.030 }, { -1.559, -0.024, 1.727 }, { -1.582, -0.049, 1.386 }, { -1.606, -0.074, 1.008 }, { -1.614, -0.112, 0.643 }, { -1.538, -0.126, 0.849 }, { -1.463, -0.137, 1.028 }, { -1.387, -0.148, 1.170 }, { -1.312, -0.160, 1.273 }, { -1.236, -0.171, 1.338 }, { -1.161, -0.182, 1.366 }, { -1.085, -0.194, 1.356 }, { -1.010, -0.205, 1.308 }, { -0.935, -0.216, 1.223 }, { -0.859, -0.228, 1.099 }, { -0.784, -0.239, 0.938 }, { -0.709, -0.250, 0.740 }, { -0.662, -0.234, 0.681 }, { -0.606, -0.207, 0.638 }, { -0.538, -0.183, 0.603 }, { -0.459, -0.168, 0.614 }, { -0.380, -0.153, 0.587 }, { -0.301, -0.141, 0.538 }, { -0.222, -0.123, 0.519 }, { -0.153, -0.089, 0.518 }, { -0.098, -0.061, 0.516 }, { -0.055, -0.043, 0.516 }, { -0.022, -0.028, 0.503 }, { -0.007, -0.011, 0.505 }, { -0.000, -0.001, 0.500 }, { 0.000, 0.000, 0.500 } }
ns.DICEHITS = { 9, 21 } -- Bilder, in denen er aufschlägt
local FOE = { { 0.30, 0.52, 1 }, { 1, 0.22, 0.12 } }

local function cell(t, i, rows, flip)
	local x, y = i % 8 / 8, math.floor(i / 8) / rows
	local e, f = 0.0006, 0.0006 * 8 / rows
	if flip then t:SetTexCoord(x + 0.125 - e, x + e, y + f, y + 1 / rows - f) else t:SetTexCoord(x + e, x + 0.125 - e, y + f, y + 1 / rows - f) end
end
-- Bild setzen. frame 0 bis 23: schweben, 24 bis 59: Wurf
local function show(d, frame, v)
	if d.frame == frame and d.shown == v and d.flipped == d.flip then return end
	d.frame, d.shown, d.flipped = frame, v, d.flip
	cell(d.body, frame, 8, d.flip)
	local p = frame
	if frame >= HOVER + COMMON then p = HOVER + COMMON + (v - 1) * (FRAMES - COMMON) + frame - HOVER - COMMON end
	local second = p >= 128
	if d.second ~= second then d.second = second d.pip:SetTexture(ns.PATH .. "Textures\\" .. (second and "dice_p2" or "dice_p1")) end
	cell(d.pip, second and p - 128 or p, second and 4 or 16, d.flip)
end
-- Farbe: eigene Würfel wie der Style, die des Gegners in einer Gegenfarbe
function UI.DieColor(who)
	local g = ns.Style().glow
	if who == 1 then return g end
	return g[3] > g[1] and FOE[2] or FOE[1]
end
local function tint(d, who)
	local c = UI.DieColor(who)
	-- warme Farben kräftiger rot, damit sie sich vom Holz abheben
	local warm = c[1] > c[2] and c[1] > c[3]
	d.body:SetVertexColor(0.20 + c[1] * 0.42, 0.13 + c[2] * (warm and 0.12 or 0.34), 0.12 + c[3] * (warm and 0.10 or 0.40))
	if warm then d.pip:SetVertexColor(1, 0.72, 0.25) else d.pip:SetVertexColor(0.55 + c[1] * 0.45, 0.55 + c[2] * 0.45, 0.55 + c[3] * 0.45) end
end

-- Ein liegender Würfel ohne Tisch, zum Beispiel für die Würfelreihe
function UI.Die(parent, size)
	local d = UI.Frame(parent, size * CELL, size * CELL)
	d.body = UI.Tex(d, "dice_b", "ARTWORK", 1) d.body:SetAllPoints()
	d.pip = UI.Tex(d, nil, "ARTWORK", 2) d.pip:SetAllPoints()
	d.flip = false
	function d:Set(v) show(d, HOVER + FRAMES - 1, v) end
	function d:Tint(who) tint(d, who) end
	d:Set(1) d:Tint(1)
	return d
end

---------------------------------------------------------------- Tisch
local live = {} -- Tische mit Bewegung
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(_, dt)
	local any
	for t in pairs(live) do any = true t:Step(math.min(dt, 0.1)) end
	if not any then driver:Hide() end
end)

local WOOD = "Interface\\Gamepad\\WoodTile"
function UI.DiceTable(parent, w, h, edge, count)
	local t = UI.Frame(parent, w, h, "Button")
	UI.Back(t, -8)
	UI.Slice(t, 11, C.white, 1, "BACKGROUND", -6, -5, -5, -5, -5, "panel2")
	local inner = UI.Frame(t, w - 10, h - 10)
	inner:SetPoint("CENTER")
	inner:SetClipsChildren(true)
	local top = UI.Frame(inner, w - 10, h - 10)
	top:SetPoint("CENTER")
	local wood = top:CreateTexture(nil, "BACKGROUND", nil, 0)
	wood:SetPoint("TOPLEFT", -8, 8) wood:SetPoint("BOTTOMRIGHT", 8, -8)
	if not GetFileIDFromPath or (GetFileIDFromPath(WOOD) or 0) ~= 0 then
		wood:SetTexture(WOOD)
		wood:SetTexCoord(0.004, 0.496, 0.004, 0.004 + 0.492 * math.min(1, h / w))
		wood:SetVertexColor(1, 0.93, 0.80)
	else
		wood:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock")
		wood:SetTexCoord(0.02, 0.5, 0.02, 0.5)
		wood:SetVertexColor(0.8, 0.55, 0.4)
	end
	-- Kerzenlicht: dunkler Rand, warme Mitte
	for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, -1 }, { "TOPLEFT", "BOTTOMLEFT", -1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 } }) do
		local s = UI.Tex(top, "glow", "BACKGROUND", 1, 0, 0, 0, 0.6)
		local long = i <= 2 and w * 1.7 or h * 1.7
		s:SetSize(i <= 2 and long or 190, i <= 2 and 190 or long)
		s:SetPoint("CENTER", top, "CENTER", side[3] * w / 2, side[4] * h / 2)
	end
	local light = UI.Tex(top, "glow", "BACKGROUND", 2) light:SetBlendMode("ADD") light:SetSize(w * 1.25, h * 1.1) light:SetPoint("CENTER", 0, -h * 0.08)
	UI.OnStyle(function(s) light:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], 0.14) end)

	t.dice, t.top, t.wood = {}, top, wood
	local px = edge
	for i = 1, count do
		local d = UI.Frame(top, px * CELL, px * CELL)
		d:SetFrameLevel(top:GetFrameLevel() + 1 + i)
		d.shade = UI.Tex(top, "glow", "BORDER", 0, 0, 0, 0, 1)
		d.flash = UI.Tex(top, "glow", "BORDER", 1) d.flash:SetBlendMode("ADD") d.flash:Hide()
		d.halo = UI.Tex(top, "glow", "BORDER", 2) d.halo:SetBlendMode("ADD") d.halo:Hide()
		d.body = UI.Tex(d, "dice_b", "ARTWORK", 1) d.body:SetAllPoints()
		d.pip = UI.Tex(d, nil, "ARTWORK", 2) d.pip:SetAllPoints()
		d.sparks = {}
		for k = 1, 7 do local s = UI.Tex(top, "p_ember", "ARTWORK", 1) s:SetBlendMode("ADD") s:Hide() d.sparks[k] = { t = s } end
		d.mode = "off"
		t.dice[i] = d
	end

	-- x, y: Punkt auf dem Tisch (von der Mitte aus), z: Höhe in Kanten
	local function put(d, x, y, z, size)
		local k = size or 1
		d:SetSize(px * CELL * k, px * CELL * k)
		d:SetPoint("CENTER", top, "CENTER", x, y + z * CZ * px * k)
		local up = math.max(0, z - 0.5)
		local s = px * k * (1.75 + up * 0.30)
		d.shade:SetSize(s * 1.1, s * 0.92)
		d.shade:SetPoint("CENTER", top, "CENTER", x + px * (0.10 + up * 0.14), y - px * k * 0.16 - up * px * 0.05)
		d.shade:SetAlpha((d.alpha or 1) * math.max(0.45, 0.95 - up * 0.2))
	end
	local function vis(d, on) d:SetShown(on) d.shade:SetShown(on) if not on then d.flash:Hide() d.halo:Hide() for _, s in ipairs(d.sparks) do s.t:Hide() end end end
	local function start(d) return ns.DICEPATH[1], d.side end
	local function hit(d, x, y, first)
		if t:Heard() and (t.lastHit or 0) < GetTime() - 0.07 then t.lastHit = GetTime() ns.Sound(first and "clack" or "count") end
		if not first then return end
		local c = UI.DieColor(d.who)
		d.flash:SetVertexColor(c[1], c[2], c[3], 1)
		d.flash:SetPoint("CENTER", top, "CENTER", x, y)
		d.flash:Show() d.flashT = 0
		for k, s in ipairs(d.sparks) do
			local a = (k + math.random()) / #d.sparks * 6.283
			s.x, s.y, s.vx, s.vy, s.life = x, y, math.cos(a) * px * (1.6 + math.random()), math.sin(a) * px * 1.1 + px * 1.6, 0.35 + math.random() * 0.3
			s.max = s.life
			s.t:Show()
		end
		t.shake = 1
	end
	function t:Heard() return t:IsVisible() end

	local clock = 0
	function t:Step(dt)
		clock = clock + dt
		local busy = false
		for i, d in ipairs(t.dice) do
			if d.mode ~= "off" then
				busy = true
				d.t = d.t + dt
				local P = ns.DICEPATH
				if d.mode == "hover" and d.inside then -- steckt noch im Becher
				elseif d.mode == "hover" then
					local p = P[1]
					local rise = d.lift and math.min(1, d.t / 0.32) or 1
					local e = 1 - (1 - rise) ^ 3
					local bob = math.sin(clock * 2.3 + i * 1.9) * 0.13
					show(d, math.floor(clock * 20 + i * 7) % HOVER, d.v or 1)
					local x, y = d.x + p[1] * px * d.k * d.side, d.y + p[2] * SY * px * d.k
					local z = p[3] + bob
					if e < 1 then x, y, z = d.fx + (x - d.fx) * e, d.fy + (y - d.fy) * e, 0.5 + (z - 0.5) * e end
					put(d, x, y, z, e < 1 and d.fs + (1 - d.fs) * e or 1)
					d.bob = bob
				elseif d.mode == "roll" and d.t < 0 and d.inside then
				elseif d.mode == "roll" and d.t < 0 then
					show(d, math.floor(clock * 20 + i * 7) % HOVER, d.v)
					put(d, d.x + P[1][1] * px * d.k * d.side, d.y + P[1][2] * SY * px * d.k, P[1][3] + (d.bob or 0))
				elseif d.mode == "roll" then
					if d.inside then d.inside = nil vis(d, true) end
					local f = d.t * 30
					local n = math.min(FRAMES - 1, math.floor(f))
					local a, b = P[n + 1], P[math.min(FRAMES, n + 2)]
					local q = math.min(1, f - n)
					local fade = math.max(0, 1 - d.t / 0.12) * (d.bob or 0)
					local x, y = d.x + (a[1] + (b[1] - a[1]) * q) * px * d.k * d.side, d.y + (a[2] + (b[2] - a[2]) * q) * SY * px * d.k
					show(d, HOVER + n, d.v)
					put(d, x, y, a[3] + (b[3] - a[3]) * q + fade)
					for k, h in ipairs(ns.DICEHITS) do if n >= h and d.hits < k then d.hits = k hit(d, x, y, k == 1) end end
					if f >= FRAMES then
						d.mode, d.t = "rest", 0
						if d.done then local fn = d.done d.done = nil fn() end
					end
				elseif d.mode == "rest" then
					put(d, d.x, d.y, 0.5)
				elseif d.mode == "glide" then
					local e = math.min(1, d.t / 0.34)
					e = e < 0.5 and 2 * e * e or 1 - (2 - 2 * e) ^ 2 / 2
					put(d, d.x + (d.gx - d.x) * e, d.y + (d.gy - d.y) * e, 0.5 + math.sin(e * 3.14) * 0.5, 1 + (d.gs - 1) * e)
					if d.t >= 0.34 then
						d.x, d.y, d.mode, d.t = d.gx, d.gy, "park", 0
						if d.done then local fn = d.done d.done = nil fn() end
					end
				elseif d.mode == "park" then put(d, d.x, d.y, 0.5, d.gs) end
				if d.flash:IsShown() then
					d.flashT = d.flashT + dt / 0.3
					if d.flashT >= 1 then d.flash:Hide() else
						local s = px * (1.4 + d.flashT * 2.4)
						d.flash:SetSize(s, s * 0.8) d.flash:SetAlpha(0.9 * (1 - d.flashT))
					end
				end
				if d.halo:IsShown() then
					local s = px * (2.9 + math.sin(clock * 5) * 0.18)
					d.halo:SetSize(s, s) d.halo:SetPoint("CENTER", top, "CENTER", d.x, d.y + 0.5 * CZ * px)
				end
				for _, s in ipairs(d.sparks) do
					if s.t:IsShown() then
						s.life = s.life - dt
						if s.life <= 0 then s.t:Hide() else
							s.vy = s.vy - px * 7 * dt
							s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
							local z = 3 + 6 * s.life / s.max
							s.t:SetSize(z, z) s.t:SetPoint("CENTER", top, "CENTER", s.x, s.y) s.t:SetAlpha(s.life / s.max)
						end
					end
				end
			end
		end
		if t.shake then
			t.shake = t.shake - dt / 0.22
			if t.shake <= 0 then t.shake = nil top:SetPoint("CENTER", 0, 0) else top:SetPoint("CENTER", math.sin(clock * 70) * 1.6 * t.shake, math.cos(clock * 57) * 2.2 * t.shake) end
		end
		if not busy then live[t] = nil end
	end
	local function wake() live[t] = true driver:Show() end
	-- Würfel i schwebt über dem Punkt x, y. from = { x, y, Größe }: steigt vom Liegeplatz auf
	function t:Hover(i, who, x, y, k, from)
		local d = t.dice[i]
		d.who, d.x, d.y, d.k, d.t, d.mode, d.hits, d.done, d.alpha, d.inside = who, x, y, k or 1, 0, "hover", 0, nil, 1, nil
		d.side, d.lift = d.flip and -1 or 1, from ~= nil
		if from then d.fx, d.fy, d.fs = from[1], from[2], from[3] end
		tint(d, who) d.halo:Hide() d.flash:Hide()
		vis(d, true) wake() t:Step(0)
	end
	-- in den Becher damit
	function t:Load(i, who, x, y, k)
		t:Hover(i, who, x, y, k)
		t.dice[i].inside = true
		vis(t.dice[i], false)
	end
	function t:Throw(i, v, delay, done)
		local d = t.dice[i]
		d.v, d.t, d.hits, d.mode, d.done = v, -(delay or 0), 0, "roll", done
		wake()
	end
	-- liegt schon da
	function t:Park(i, who, v, x, y, size)
		local d = t.dice[i]
		d.inside = nil
		d.who, d.v, d.x, d.y, d.gs, d.t, d.mode, d.done, d.alpha = who, v, x, y, size, 0, "park", nil, 1
		tint(d, who) d.halo:Hide() d.flash:Hide()
		show(d, HOVER + FRAMES - 1, v) vis(d, true) wake() t:Step(0)
	end
	function t:Glide(i, x, y, size, done)
		local d = t.dice[i]
		d.gx, d.gy, d.gs, d.t, d.mode, d.done = x, y, size, 0, "glide", done
		wake()
	end
	function t:Halo(i, on)
		local d = t.dice[i]
		d.halo:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.9) d.halo:SetShown(on)
	end
	function t:Clear()
		for _, d in ipairs(t.dice) do d.mode, d.done, d.inside = "off", nil, nil vis(d, false) end
		live[t], t.shake = nil, nil
		top:SetPoint("CENTER", 0, 0)
	end
	t:Clear()
	return t
end

---------------------------------------------------------------- Wer fängt an?
local SPOT = { { -66, -52 }, { 66, -52 } }
local function build(tab)
	local t = UI.DiceTable(tab, 268, 288, 62, 2)
	t:SetPoint("TOP", 0, -148)
	t:SetFrameLevel(tab:GetFrameLevel() + 6)
	t.dice[1].flip = true
	local over = UI.Frame(t, 268, 288)
	over:SetPoint("CENTER")
	over:SetFrameLevel(t:GetFrameLevel() + 9)
	local shade = UI.Tex(over, "glow", "BACKGROUND", 0, 0, 0, 0, 0.8) shade:SetSize(330, 84) shade:SetPoint("CENTER", over, "TOP", 0, -30)
	t.title = UI.Text(over, 20, "", C.gold, UI.DISPLAY) t.title:SetPoint("CENTER", over, "TOP", 0, -30)
	t.names = {}
	for i = 1, 2 do
		local s = UI.Tex(over, "glow", "BACKGROUND", 0, 0, 0, 0, 0.8) s:SetSize(150, 44) s:SetPoint("CENTER", over, "CENTER", SPOT[i][1], -104)
		local n = UI.Text(over, 12.5, "", C.white, UI.DISPLAY) n:SetPoint("CENTER", over, "CENTER", SPOT[i][1], -104) UI.OnFill(n, true)
		t.names[i] = n
	end
	-- je ein Becher, den eigenen nimmt man mit der Maus
	t.cup = {}
	for i = 1, 2 do
		local c = UI.Cup(t.top, 124)
		c:SetFrameLevel(t:GetFrameLevel() + 7)
		c.bx, c.by = 84, 50
		c:Home(SPOT[i][1], -20)
		t.cup[i] = c
	end
	t.tip = UI.Text(over, 12, "Becher nehmen, schwingen, loslassen", C.white) UI.OnFill(t.tip, true) UI.OnFill(t.title, true) t.tip:SetPoint("CENTER", over, "BOTTOM", 0, 17)
	local time = 0
	over:SetScript("OnUpdate", function(_, dt) time = time + dt t.tip:SetAlpha(0.7 + 0.3 * math.sin(time * 4)) end)
	t:Hide()
	return t
end
local tables = {}
local function headline(t, text, big)
	t.title:SetText(text)
	local z = 20
	t.title:SetWidth(0)
	t.title:SetFont(UI.DISPLAY, z, "")
	while z > 9 and t.title:GetStringWidth() > 240 do z = z - 0.5 t.title:SetFont(UI.DISPLAY, z, "") end
	UI.Stop("rolltitle")
	if big then
		ns.Sound(big)
		UI.Tween("rolltitle", 0.4, 0.4, 1, function(v) t.title:SetFont(UI.DISPLAY, math.max(6, z * v), "") end, "back")
	end
end
local function hoverAll(t)
	for i = 1, 2 do t:Load(i, i, SPOT[i][1], SPOT[i][2] - 8, 0.1) t.cup[i]:Rest(true) t.cup[i]:Arm(i == 1) end
	t.side = nil
	t.tip:SetShown(true)
end
local function hide(t, game)
	local v = UI.GameView[game]
	if v.board then v.board:Show() end
	UI.Tween("rolloff" .. game, 0.3, 1, 0, function(a) t:SetAlpha(a) end, "out", function() t:Hide() t:Clear() end)
end
function UI.BuildDice()
	ns.On("START", function(m)
		local t = tables[m.game]
		if t then UI.Stop("rolloff" .. m.game) t:Clear() t:Hide() end
		local v = UI.GameView[m.game]
		if v.board then v.board:SetShown(not m.roll) end
		if not m.roll then return end
		if not t then
			t = build(v.tab)
			tables[m.game] = t
			t.cup[1].OnThrow = function(side) t.side = side local now = ns.matches[m.game] return now and now.roll and ns.Throw(now) or false end
		end
		t.names[1]:SetText("Du") t.names[2]:SetText(m.oppName) UI.Fit(t.names[2], 118, 12.5, UI.DISPLAY)
		headline(t, "Wer fängt an?")
		t:SetAlpha(1) t:Show()
		hoverAll(t)
	end)
	ns.On("ROLLROUND", function(m)
		local t = tables[m.game]
		if t and m.roll and m.roll.round > 1 then headline(t, "Nochmal!") hoverAll(t) end
	end)
	ns.On("THROW", function(m, who, v)
		local t = tables[m.game]
		if not t then return end
		if who == 1 then t.tip:Hide() end
		local c = t.cup[who]
		local side = who == 1 and (t.side or 1) or -1
		c:Arm(false)
		-- der Wurf ist schon entschieden, gegnerischer Becher schüttelt nur kurz
		if who == 1 and t.side then c:Pour(side, nil, true, SPOT[who][1] - side * 24, 14) t:Throw(who, v, 0.14)
		else c:Shake(0.16, function() c:Pour(side, nil, true, SPOT[who][1] - side * 24, 14) end) t:Throw(who, v, 0.28) end
	end)
	ns.On("ROLLTIE", function(m) if tables[m.game] then headline(tables[m.game], "Gleichstand!", UI.Visible(m.game) and "draw") end end)
	ns.On("ROLLED", function(m)
		local t = tables[m.game]
		if not t then return end
		t.tip:Hide()
		t:Halo(m.beg, true)
		headline(t, m.beg == 1 and "Du fängst an!" or m.oppName .. " fängt an", UI.Visible(m.game) and (m.beg == 1 and "gem" or "place"))
	end)
	ns.On("ROLLEND", function(m) if tables[m.game] and tables[m.game]:IsShown() then hide(tables[m.game], m.game) end end)
	-- Partie vorbei, bevor ausgewürfelt war
	local function gone(game)
		local m, t = ns.matches[game], tables[game]
		if t and t:IsShown() and not (m and m.roll and m.state == "play") and not UI.Animating("rolloff" .. game) then hide(t, game) end
	end
	ns.On("MATCH", gone)
	ns.On("OVER", function(m) gone(m.game) end)
end
