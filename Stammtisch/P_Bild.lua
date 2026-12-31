-- Stammtisch – Gruppenspiele – Bilder: Funken und Rauch, laufende Gobbos, Rennautos. Texturen: Textures/Runde/gr_*
local _, main = ...
local ns, M = main.P, main.UI
local UI = ns.UI
local DIR = "Runde\\gr_"
local function on() return main.db.opts.fx end
UI.FxOn = on
-- Bild in eigenen Farben
function UI.Gr(f, file, layer, sub, r, g, b, a) return M.Tex(f, DIR .. file, layer, sub, r, g, b, a) end
-- Leuchten, das sich zum Untergrund addiert
function UI.Shine(f, size, layer, sub, r, g, b, a) local t = M.Tex(f, "glow", layer, sub, r, g, b, a) t:SetBlendMode("ADD") t:SetSize(size, size) return t end
function UI.Bump() if on() then M.Shake() end end

---------------------------------------------------------------- Funken, Rauch, Münzen
-- Burst(x, y, Anzahl, Art): Punkt von oben links im Rahmen, y nach unten negativ, wie bei SetPoint
UI.FX = {
	ember = { tex = "p_ember", add = true, size = 8, speed = 12, up = 34, life = 2.4 },
	splash = { tex = "p_ember", add = true, size = 13, speed = 90, up = 90, grav = 300, life = 0.8, wide = 30 },
	fume = { tex = DIR .. "rauch", size = 34, grow = 1.2, speed = 14, up = 30, life = 1.1, spin = 1, col = { 0.4, 0.3, 0.28 }, alpha = 0.5, wide = 20 },
	dust = { tex = DIR .. "rauch", size = 15, grow = 0.9, speed = 26, up = 12, life = 0.6, spin = 2, col = { 0.75, 0.66, 0.52 }, alpha = 0.55, wide = 12 },
	star = { tex = DIR .. "funke", add = true, size = 14, speed = 170, up = 30, grav = 120, life = 0.9, spin = 8 },
	blast = { tex = DIR .. "funke", add = true, size = 18, speed = 210, up = 40, grav = 220, life = 1, spin = 12, col = { 1, 0.7, 0.35 } },
	smoke = { tex = DIR .. "rauch", size = 34, grow = 1.3, speed = 46, up = 26, life = 1.3, spin = 1.5, col = { 0.35, 0.32, 0.34 }, alpha = 0.7 },
	coin = { tex = DIR .. "muenze", size = 18, grow = 0, speed = 130, up = 190, grav = 460, life = 1.6, spin = 14 },
}
function UI.Flying(parent, level)
	local f = UI.Frame(parent, 10, 10) f:SetPoint("TOPLEFT") f:SetFrameLevel(level) f:EnableMouse(false)
	local free, fly = {}, {}
	local function drop(i) local b = table.remove(fly, i) b.t:Hide() table.insert(free[b.o.tex], b) end
	function f:Burst(x, y, n, o)
		if not on() or not f:IsVisible() then return end
		for _ = 1, n do
			local l = free[o.tex] or {}
			free[o.tex] = l
			local b = table.remove(l)
			if not b then
				if #fly > 90 then return end
				b = { t = M.Tex(f, o.tex, "OVERLAY", 1) }
				if o.add then b.t:SetBlendMode("ADD") end
			end
			local a, v = math.random() * 2 * math.pi, (o.speed or 0) * (0.3 + 0.7 * math.random())
			b.o, b.x, b.y = o, x + (math.random() - 0.5) * (o.wide or 0), y
			b.vx, b.vy = math.cos(a) * v, math.sin(a) * v + (o.up or 0)
			b.age, b.life, b.s = 0, o.life * (0.6 + 0.4 * math.random()), o.size * (0.6 + 0.6 * math.random())
			b.r, b.vr = math.random() * 2 * math.pi, (math.random() - 0.5) * (o.spin or 0)
			local c = o.col
			b.t:SetVertexColor(c and c[1] or 1, c and c[2] or 1, c and c[3] or 1, 1) b.t:Hide()
			fly[#fly + 1] = b
		end
	end
	f:SetScript("OnUpdate", function(_, dt)
		dt = math.min(dt, 0.05)
		for i = #fly, 1, -1 do
			local b = fly[i]
			local o = b.o
			b.age = b.age + dt
			local p = b.age / b.life
			if p >= 1 then drop(i) else
				b.vy = b.vy - (o.grav or 0) * dt
				b.x, b.y, b.r = b.x + b.vx * dt, b.y + b.vy * dt, b.r + b.vr * dt
				local s = b.s * (1 + (o.grow or -0.6) * p)
				b.t:SetSize(s, s) b.t:SetRotation(b.r) b.t:SetAlpha((o.alpha or 1) * math.min(1, (1 - p) * 2, p * 12))
				b.t:SetPoint("CENTER", parent, "TOPLEFT", b.x, b.y) b.t:Show()
			end
		end
	end)
	function f:Clear() for i = #fly, 1, -1 do drop(i) end end
	return f
end

---------------------------------------------------------------- Namensschild unter oder über einer Figur
function UI.Plate(parent, level)
	local p = UI.Frame(parent, 24, 11) p:SetFrameLevel(level) p:EnableMouse(false)
	UI.Box(p, 5, { 0, 0, 0, 0.62 })
	p.t = UI.Text(p, 8.5, "", "weiss") p.t:SetPoint("CENTER")
	-- wide: so viel Platz ist da. Unter 30 stehen nur die zwei Buchstaben
	function p:Set(r, i, wide)
		UI.Fit(p.t, i == r.me and "Du" or wide >= 30 and ns.First(r.names[i]) or UI.Letters(r, i), math.max(14, wide - 6), 7)
		p:SetWidth(math.min(math.max(16, wide), p.t:GetStringWidth() + 8))
		UI.Ink(p.t, i == r.me and "gold" or "weiss")
	end
	return p
end

---------------------------------------------------------------- Gobbo: läuft, jubelt, fällt. Der Ring am Boden trägt die Farbe des Platzes
function UI.Gobbo(parent, plates)
	local f = UI.Frame(parent, 40, 40) f:EnableMouse(false)
	f.glow = UI.Shine(f, 60, "BACKGROUND", 0, 1, 0.92, 0.6, 0.8) f.glow:SetPoint("CENTER", 0, -2)
	f.ring = UI.Gr(f, "bodenring", "BACKGROUND", 1)
	f.pic = UI.Gr(f, "gobbos", "ARTWORK", 0) f.pic:SetAllPoints()
	f.guard = UI.Gr(f, "schild", "OVERLAY", 1) f.guard:SetPoint("CENTER", 0, -4) f.guard:Hide()
	f.tag = UI.Plate(f, plates) f.tag:SetPoint("BOTTOM", f, "TOP", 0, -5)
	function f:Pose(col, row)
		if f.col == col and f.row == row and f.was == f.left then return end
		f.col, f.row, f.was = col, row, f.left
		f.pic:SetTexCoord((f.left and col + 1 or col) / 8, (f.left and col or col + 1) / 8, row / 8, (row + 1) / 8)
	end
	function f:Stand() f:Pose(0, f.look) end
	function f:Run(t) f:Pose(math.floor(t * 14 + f.beat) % 8, f.look) end
	function f:Cheer(t) f:Pose(f.look, 6) f.pic:SetPoint("TOPLEFT", 0, math.abs(math.sin(t * 7 + f.beat)) * 5) f.pic:SetPoint("BOTTOMRIGHT", 0, math.abs(math.sin(t * 7 + f.beat)) * 5) end
	function f:Fall() f:Pose(f.look, 7) f.tag:Hide() f.glow:Hide() f.ring:Hide() f.guard:Hide() end
	function f:Scale(z)
		f:SetSize(z, z) f.glow:SetSize(z * 1.5, z * 1.5) f.guard:SetSize(z * 0.46, z * 0.46)
		f.ring:SetSize(z * 0.78, z * 0.36) f.ring:SetPoint("CENTER", f, "CENTER", 0, -z * 0.37)
	end
	function f:Set(r, i, z)
		f.look, f.beat = (i - 1) % 6, i * 0.7
		local c = UI.SEAT[i]
		f.ring:SetVertexColor(c[1], c[2], c[3], 1) f.ring:Show() f.glow:SetShown(i == r.me) f.guard:Hide()
		f:Scale(z) f.pic:SetAllPoints()
		f.tag:Set(r, i, z * 0.92) f.tag:Show()
		f:Stand()
	end
	return f
end

---------------------------------------------------------------- Rennauto mit Gobbo am Steuer, lackiert in der Farbe des Platzes
function UI.Kart(parent)
	local f = UI.Frame(parent, 40, 40) f:EnableMouse(false)
	f.glow = UI.Shine(f, 60, "BACKGROUND", 0, 1, 0.92, 0.6, 0.9) f.glow:SetPoint("CENTER")
	f.fire = UI.Gr(f, "funke", "BACKGROUND", 1, 1, 0.6, 0.2, 1) f.fire:SetBlendMode("ADD") f.fire:Hide()
	f.body, f.crew = UI.Gr(f, "kart", "ARTWORK", 0), UI.Gr(f, "fahrer", "ARTWORK", 1)
	f.body:SetAllPoints() f.crew:SetAllPoints()
	function f:Tilt(a) f.body:SetRotation(a) f.crew:SetRotation(a) end
	function f:Set(r, i, z)
		local c = UI.SEAT[i]
		f.z, f.beat = z, i * 0.8
		f:SetSize(z, z) f.body:SetVertexColor(c[1], c[2], c[3], 1) f:Tilt(0)
		f.glow:SetShown(i == r.me) f.glow:SetSize(z * 1.7, z * 1.1)
		f.fire:SetSize(z * 0.5, z * 0.5) f.fire:SetPoint("CENTER", f, "LEFT", 0, -z * 0.05)
	end
	return f
end
-- Karte der Rallye: 1 bis 6 Tempo, 7 Rempler, 8 Ölfass, 9 Turbo
function UI.RaceCard(f, layer, sub)
	local t = UI.Gr(f, "rallyekarten", layer, sub)
	function f:Card(c) local k = c - 1 t:SetTexCoord(k % 5 * 204 / 1024, (k % 5 * 204 + 204) / 1024, math.floor(k / 5) / 2, (math.floor(k / 5) + 1) / 2) end
	return t
end
