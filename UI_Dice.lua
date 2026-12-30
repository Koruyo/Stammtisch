-- Stammtisch – Würfeltisch: vorgerechnete 3D-Würfel, die schweben, fallen und liegen bleiben
local _, ns = ...
local UI = ns.UI
local C = UI.C
local CELL, EDGE = 1.92, 1 -- ein Bild ist so viele Würfelkanten breit
local SY, CZ = math.sin(math.rad(56)), math.cos(math.rad(56)) -- Blick schräg von oben
local HOVER, COMMON, FRAMES = 24, 16, 36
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
	d.who = who
	local bright = who == 1 and ns.Style().flat or false
	if bright ~= (d.bright or false) then d.bright = bright d.body:SetTexture(ns.PATH .. "Textures\\" .. (bright and "nd_dice_b" or "dice_b")) end
	if bright then d.body:SetVertexColor(0.95, 0.95, 0.98) d.pip:SetVertexColor(0.10, 0.11, 0.14) return end
	local c = UI.DieColor(who)
	-- warme Farben kräftiger rot, damit sie sich vom Holz abheben
	local warm = c[1] > c[2] and c[1] > c[3]
	d.body:SetVertexColor(0.10 + c[1] * 0.90, 0.06 + c[2] * (warm and 0.38 or 0.80), 0.08 + c[3] * (warm and 0.5 or 0.92))
	d.pip:SetVertexColor(1, 0.86, 0.52)
end

-- Ein liegender Würfel ohne Tisch, zum Beispiel für die Würfelreihe
function UI.Die(parent, size)
	local d = UI.Frame(parent, size * CELL, size * CELL)
	d.body = UI.Tex(d, "dice_b", "ARTWORK", 1) d.body:SetAllPoints()
	d.pip = UI.Tex(d, nil, "ARTWORK", 2) d.pip:SetAllPoints()
	d.flip = false
	function d:Set(v) show(d, HOVER + FRAMES - 1, v) end
	function d:Tint(who) tint(d, who) end
	d:Set(1) d.who = 1
	UI.OnStyle(function() tint(d, d.who) end)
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
	t.ground = "dark"
	UI.Back(t, -8, false, { -5, -5, -5, -5 })
	UI.Slice(t, 11, C.white, 1, "BACKGROUND", -6, -5, -5, -5, -5, "panel2")
	local inner = UI.Frame(t, w - 10, h - 10)
	inner:SetPoint("CENTER")
	inner:SetClipsChildren(true)
	local top = UI.Frame(inner, w - 10, h - 10)
	top:SetPoint("CENTER")
	local wood = top:CreateTexture(nil, "BACKGROUND", nil, 0)
	wood:SetPoint("TOPLEFT", -8, 8) wood:SetPoint("BOTTOMRIGHT", 8, -8)
	UI.OnStyle(function(s)
		if s.flat then wood:SetTexture(ns.PATH .. "Textures\\gr_filz") wood:SetTexCoord(0, 1, 0, math.min(1, h / w)) wood:SetVertexColor(1, 1, 1) return end -- grüner Filz
		if not GetFileIDFromPath or (GetFileIDFromPath(WOOD) or 0) ~= 0 then
			wood:SetTexture(WOOD)
			wood:SetTexCoord(0.004, 0.496, 0.004, 0.004 + 0.492 * math.min(1, h / w))
			wood:SetVertexColor(1, 0.93, 0.80)
		else
			wood:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock")
			wood:SetTexCoord(0.02, 0.5, 0.02, 0.5)
			wood:SetVertexColor(0.8, 0.55, 0.4)
		end
	end)
	-- Kerzenlicht: dunkler Rand, warme Mitte
	for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, -1 }, { "TOPLEFT", "BOTTOMLEFT", -1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 } }) do
		local s = UI.Tex(top, "glow", "BACKGROUND", 1, 0, 0, 0, 0.6)
		local long = i <= 2 and w * 1.7 or h * 1.7
		s:SetSize(i <= 2 and long or 190, i <= 2 and 190 or long)
		s:SetPoint("CENTER", top, "CENTER", side[3] * w / 2, side[4] * h / 2)
	end
	local light = UI.Tex(top, "glow", "BACKGROUND", 2) light:SetBlendMode("ADD") light:SetSize(w * 1.25, h * 1.1) light:SetPoint("CENTER", 0, -h * 0.08)
	UI.OnStyle(function(s) light:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], s.flat and 0.10 or 0.14) end)

	t.dice, t.top = {}, top
	t.bits = UI.Flying(top, top:GetFrameLevel() + 40) t.bits:SetPoint("CENTER")
	t.drift = 1 -- wie weit Würfel beim Fallen zur Seite wandern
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
		if d.ox then x, y, z = x + d.ox, y + d.oy, z + d.oz end -- Rest vom Aufnehmen, klingt ab
		d.sx, d.sy, d.sz, d.sk = x, y, z, k
		d:SetSize(px * CELL * k, px * CELL * k)
		d:SetPoint("CENTER", top, "CENTER", x, y + z * CZ * px * k)
		local up = math.max(0, z - 0.5)
		local s = px * k * (1.75 + up * 0.30)
		d.shade:SetSize(s * 1.1, s * 0.92)
		d.shade:SetPoint("CENTER", top, "CENTER", x + px * (0.10 + up * 0.14), y - px * k * 0.16 - up * px * 0.05)
		d.shade:SetAlpha((d.alpha or 1) * math.max(0.45, 0.95 - up * 0.2))
	end
	local function vis(d, on) d:SetShown(on) d.shade:SetShown(on) if not on then d.flash:Hide() d.halo:Hide() for _, s in ipairs(d.sparks) do s.t:Hide() end end end
	local function knock(first)
		if t:Heard() and (t.lastHit or 0) < GetTime() - 0.07 then t.lastHit = GetTime() ns.Sound(first and "clack" or "count") end
	end
	local function hit(d, x, y, first)
		knock(first)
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

	---------------- Hand und Flug: gerechnet wird in Physik.lua, in Würfelkanten
	local Y = SY * px -- Punkte je Kante in die Tiefe
	local phys, grip
	-- topY: darüber fliegt nichts hin. lowY: darunter bleibt nichts liegen, side: Abstand zum Rand in Kanten
	function t:Bounds(topY, lowY, side) phys = ns.Phys.New({ w = (w - 10) / px, h = (h - 10) / Y, top = topY and topY / Y, low = lowY and lowY / Y, edge = side }) end
	t:Bounds()
	-- Maus von der Tischmitte aus, in Punkten des Tisches
	local function mouse()
		local s = t:GetEffectiveScale()
		local x, y = GetCursorPosition()
		local cx, cy = t:GetCenter()
		return x / s - (cx or 0), y / s - (cy or 0)
	end
	local function hand() local l = {} for _, d in ipairs(t.dice) do if d.mode == "hand" then l[#l + 1] = d.b end end return l end
	-- Wer liegt wo: fliegende Würfel, liegende und die Plätze derer, die noch werfen
	local function sync()
		phys:Clear()
		for _, d in ipairs(t.dice) do
			if d.mode == "fly" then phys:Add(d.b)
			elseif d.mode == "rest" or d.mode == "hover" or d.mode == "roll" or d.mode == "hand" then
				phys:Add({ x = d.x / px, y = d.y / Y, z = 0.5, vx = 0, vy = 0, vz = 0, state = d.mode == "rest" and "rest" or "spot" })
			end
		end
	end
	-- vordere Würfel über hintere, die in der Hand über alle
	local function sortDice()
		local l = {}
		for i, d in ipairs(t.dice) do l[i] = { d = d, y = d.mode == "fly" and d.b.y * Y or d.mode == "hand" and d.b.y * Y - 1000 or d.y or 0, i = i } end
		table.sort(l, function(a, b) if a.y ~= b.y then return a.y > b.y end return a.i < b.i end)
		for n, e in ipairs(l) do if e.d.level ~= n then e.d.level = n e.d:SetFrameLevel(top:GetFrameLevel() + 1 + n) end end
	end
	local function lift(list)
		local mx, my = mouse()
		mx, my = mx / px, my / Y - ns.Phys.HAND * CZ / SY -- die Würfel schweben, die Maus soll sie trotzdem treffen
		for n, i in ipairs(list) do
			local d = t.dice[i]
			local a = n / #list * 6.283
			local r = #list > 1 and 0.7 or 0
			local x, y, z = d.sx or d.x, d.sy or d.y, d.sz or 0.5
			d.b = { x = mx + math.cos(a) * r, y = my + math.sin(a) * r, z = ns.Phys.HAND, vx = 0, vy = 0, vz = 0 }
			d.mode, d.t, d.spin, d.done = "hand", 0, d.frame and d.frame < HOVER and d.frame or 0, nil
			phys:Hold({ d.b }, mx, my, 0)
			d.ox, d.oy, d.oz = x - d.b.x * px, y - d.b.y * Y, z - d.b.z
			d.halo:Hide()
		end
		t.held = true
	end
	-- zurück in die Luft über den eigenen Platz
	local function back()
		for i, d in ipairs(t.dice) do
			if d.mode == "hand" then
				local x, y, z = d.sx, d.sy, d.sz
				t:Hover(i, d.who, d.x, d.y, d.k)
				d.ox, d.oy, d.oz = x - d.sx, y - d.sy, z - d.sz
			end
		end
	end
	local taken
	t.held = false
	grip = ns.Phys.Grip({ ux = px, uy = Y,
		can = function() return t.can and t.can() ~= nil end,
		lift = function() local l = taken or t.can and t.can() taken = nil if l then lift(l) end end,
		toss = function(aim)
			t.held = false
			-- "wait": die Zahl kommt gleich vom Server, bis dahin bleiben die Würfel in der Hand
			if (t.onThrow and t.onThrow(aim)) ~= "wait" then back() end -- was niemand geworfen hat
		end,
		drop = function()
			t.held = false
			back()
			if t.onDrop then t.onDrop() end
		end })
	t.Back = back
	-- Hand leeren, ohne dass etwas geworfen wird
	local function letgo()
		if not t.held and not grip.at then return end
		grip.at, grip.way, grip.held, t.held = nil, nil, false, false
	end
	local function feel()
		if not grip.at then return end
		local x, y = mouse()
		grip:Move(x, y, GetTime())
	end
	t:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then return end
		local x, y = mouse()
		grip:Down(x, y, GetTime())
	end)
	t:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then feel() grip:Up(GetTime()) end end)
	t:HookScript("OnHide", function() grip:Cancel() end)
	function t:Aim() if t.held then return grip:Aim(GetTime()) end end

	local clock = 0
	function t:Step(dt)
		clock = clock + dt
		local busy = false
		if grip.at and dt > 0 then
			feel()
			if not IsMouseButtonDown("LeftButton") then grip:Up(GetTime()) end
		end
		local held = hand()
		if #held > 0 then
			local mx, my = mouse()
			if phys:Hold(held, mx / px, my / Y - ns.Phys.HAND * CZ / SY, dt) > 0 then knock() end
		end
		local flying = false
		for _, d in ipairs(t.dice) do flying = flying or d.mode == "fly" end
		if flying then
			for _, e in ipairs(phys:Step(dt)) do
				if e.b.d then if e.kind == "floor" then hit(e.b.d, e.b.x * px, e.b.y * Y, e.first) else knock() end end
			end
		end
		if flying or #held > 0 then sortDice() end
		for i, d in ipairs(t.dice) do
			if d.mode ~= "off" then
				busy = true
				d.t = d.t + dt
				local P = ns.DICEPATH
				if d.ox then
					local e = math.exp(-dt * 14)
					d.ox, d.oy, d.oz = d.ox * e, d.oy * e, d.oz * e
					if math.abs(d.ox) + math.abs(d.oy) < 0.3 and math.abs(d.oz) < 0.01 then d.ox = nil end
				end
				if d.mode == "hand" or d.mode == "fly" then
					local b = d.b
					local size = math.min(1, (d.sk or 1) + dt * 2)
					if b.frame then
						d.flip = b.side == -1
						show(d, HOVER + math.min(FRAMES - 1, math.floor(b.frame)), d.v or 1)
					else
						d.spin = (d.spin + dt * (20 + math.min(60, 5 * math.sqrt(b.vx * b.vx + b.vy * b.vy)))) % HOVER
						show(d, math.floor(d.spin), d.v or 1)
					end
					put(d, b.x * px, b.y * Y, b.z, size)
					if d.mode == "fly" and b.state == "rest" then
						d.x, d.y, d.mode, d.t, d.ox = b.x * px, b.y * Y, "rest", 0, nil
						if d.done then local fn = d.done d.done = nil fn() end
					end
				elseif d.mode == "hover" then
					local p = P[1]
					local rise = d.lift and math.min(1, d.t / 0.32) or 1
					local e = 1 - (1 - rise) ^ 3
					local bob = math.sin(clock * 2.3 + i * 1.9) * 0.13
					show(d, math.floor(clock * 20 + i * 7) % HOVER, d.v or 1)
					local x, y = d.x + p[1] * px * d.k * d.side * t.drift, d.y + p[2] * SY * px * d.k
					local z = p[3] + bob
					if e < 1 then x, y, z = d.fx + (x - d.fx) * e, d.fy + (y - d.fy) * e, 0.5 + (z - 0.5) * e end
					put(d, x, y, z, e < 1 and d.fs + (1 - d.fs) * e or 1)
					d.bob = bob
				elseif d.mode == "roll" and d.t < 0 then
					show(d, math.floor(clock * 20 + i * 7) % HOVER, d.v)
					put(d, d.x + P[1][1] * px * d.k * d.side * t.drift, d.y + P[1][2] * SY * px * d.k, P[1][3] + (d.bob or 0))
				elseif d.mode == "roll" then
					local f = d.t * 30
					local n = math.min(FRAMES - 1, math.floor(f))
					local a, b = P[n + 1], P[math.min(FRAMES, n + 2)]
					local q = math.min(1, f - n)
					local fade = math.max(0, 1 - d.t / 0.12) * (d.bob or 0)
					local x, y = d.x + (a[1] + (b[1] - a[1]) * q) * px * d.k * d.side * t.drift, d.y + (a[2] + (b[2] - a[2]) * q) * SY * px * d.k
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
		d.who, d.x, d.y, d.k, d.t, d.mode, d.hits, d.done, d.alpha = who, x, y, k or 1, 0, "hover", 0, nil, 1
		d.side, d.lift, d.ox = d.flip and -1 or 1, from ~= nil, nil
		if d.level ~= i then d.level = i d:SetFrameLevel(top:GetFrameLevel() + 1 + i) end
		if from then d.fx, d.fy, d.fs = from[1], from[2], from[3] end
		tint(d, who) d.halo:Hide() d.flash:Hide()
		vis(d, true) wake() t:Step(0)
	end
	function t:Throw(i, v, delay, done)
		local d = t.dice[i]
		if d.mode == "hand" then letgo() end
		d.v, d.t, d.hits, d.mode, d.done, d.ox = v, -(delay or 0), 0, "roll", done, nil
		wake()
	end
	-- Wurf mit Flug. aim: Richtung aus Phys.Aim, ohne sie fällt der Würfel, wo er ist
	function t:Toss(i, v, aim, done)
		local d = t.dice[i]
		if d.mode == "off" or d.mode == "fly" then return end
		if d.mode == "hand" then letgo() else d.b = { x = d.sx / px, y = d.sy / Y, z = math.max(0.5, d.sz), vx = 0, vy = 0, vz = 0 } d.spin, d.ox = 0, nil end
		d.v, d.t, d.hits, d.mode, d.done, d.b.d = v, 0, 0, "fly", done, d
		local vx, vy = ns.Phys.ParseAim(aim)
		sync()
		phys:Toss({ d.b }, vx or 0, vy or 0)
		wake()
	end
	-- diese Würfel sofort in die Hand nehmen, die Maustaste ist schon gedrückt
	function t:Grab(list)
		local x, y = mouse()
		taken = list
		grip:Take(x, y, GetTime())
		wake()
	end
	-- liegt schon da
	function t:Park(i, who, v, x, y, size)
		local d = t.dice[i]
		d.who, d.v, d.x, d.y, d.gs, d.t, d.mode, d.done, d.alpha, d.ox = who, v, x, y, size, 0, "park", nil, 1, nil
		if d.level ~= i then d.level = i d:SetFrameLevel(top:GetFrameLevel() + 1 + i) end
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
		if on and d.x then t.bits:Burst(d.x, d.y, 9, UI.FX.star) end
	end
	function t:Hide1(i) local d = t.dice[i] d.mode, d.done = "off", nil vis(d, false) end
	function t:Clear()
		letgo()
		for _, d in ipairs(t.dice) do d.mode, d.done = "off", nil vis(d, false) end
		live[t], t.shake = nil, nil
		top:SetPoint("CENTER", 0, 0)
	end
	t:Clear()
	return t
end

---------------------------------------------------------------- Wer fängt an?
UI.DICETIP = "Klick zum Würfeln, halten zum Schütteln"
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
		local n = UI.Text(over, 12.5, "", C.white, UI.DISPLAY) n:SetPoint("CENTER", over, "CENTER", SPOT[i][1], -104)
		t.names[i] = n
	end
	t.tip = UI.Text(over, 12, UI.DICETIP, C.white) UI.Fit(t.tip, 240, 12) t.tip:SetPoint("CENTER", over, "BOTTOM", 0, 17)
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
	for i = 1, 2 do t.dice[i].flip = i == 1 t:Hover(i, i, SPOT[i][1], SPOT[i][2], 0.1) end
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
			t.can = function()
				local now = ns.matches[m.game]
				return now and now.state == "play" and now.roll and now.roll[1] < now.roll.round and t.dice[1].mode == "hover" and { 1 } or nil
			end
			t.onThrow = function(aim) local now = ns.matches[m.game] if now and now.roll then ns.Throw(now, aim) end end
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
	-- wer beim automatischen Wurf noch schüttelt, wirft in seine Richtung
	function ns.HandAim(m) local t = tables[m.game] return t and t:Aim() end
	ns.On("THROW", function(m, who, v, aim)
		local t = tables[m.game]
		if not t then return end
		if who == 1 then t.tip:Hide() end
		if aim then t:Toss(who, v, aim, function() ns.Landed(m, who) end) else t:Throw(who, v) end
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
