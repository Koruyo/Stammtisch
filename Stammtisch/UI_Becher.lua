-- Stammtisch – Würfelbecher: nehmen, schwingen, loslassen. Dazu die Lavawürfel, die herausrollen.
-- Der Becher ist nur Anzeige, die Zahlen kommen immer aus den Regeln.
local _, ns = ...
local UI = ns.UI
local DIR = ns.PATH .. "Textures\\Runde\\"

---------------------------------------------------------------- Lavawürfel
-- art "z": Ziffer 0 bis 9, "p": Augen 1 bis 6
function UI.LavaDie(parent, size)
	local d = UI.Frame(parent, size, size)
	d.shade = UI.Tex(d, "glow", "BACKGROUND", 0, 0, 0, 0, 0.75) d.shade:SetSize(size * 1.45, size * 0.75)
	d.heat = UI.Tex(d, "glow", "BACKGROUND", 1, 1, 0.38, 0.06, 0.5) d.heat:SetBlendMode("ADD") d.heat:SetSize(size * 1.7, size * 1.5) d.heat:SetPoint("CENTER")
	d.b = d:CreateTexture(nil, "ARTWORK", nil, 1) d.b:SetTexture(DIR .. "lw") d.b:SetAllPoints()
	d.o = d:CreateTexture(nil, "ARTWORK", nil, 2) d.o:SetAllPoints()
	function d:Set(art, v) self.art, self.v = art, v self.o:SetTexture(DIR .. art .. v) end
	local fly
	local function put(x, y, z, a)
		d:SetPoint("CENTER", parent, "CENTER", x, y + z)
		d.shade:SetPoint("CENTER", 0, -size * 0.30 - z)
		d.shade:SetAlpha(0.75 / (1 + z / size))
		d.b:SetRotation(a) d.o:SetRotation(a)
	end
	function d:Put(x, y) fly = nil d:SetAlpha(1) d:Show() put(x, y, 0, 0) end
	-- von fx, fy nach x, y: Bogen, zwei Hüpfer, dabei drehen und die Zahl wechseln
	function d:Fly(fx, fy, x, y, delay, done)
		fly = { fx, fy, x, y, t = -(delay or 0), done = done, spin = (x < fx and 1 or -1) * (5 + math.random() * 3), v = self.v, last = 0 }
		d:SetAlpha(0) d:Show() put(fx, fy, 0, 0)
	end
	d:SetScript("OnUpdate", function(_, dt)
		if not fly then return end
		local f = fly
		f.t = f.t + dt
		if f.t < 0 then return end
		d:SetAlpha(math.min(1, f.t * 14))
		local k = math.min(1, f.t / 0.85)
		local e = 1 - (1 - k) ^ 2
		local z = k < 0.45 and math.sin(k / 0.45 * math.pi * 0.72 + 0.28 * math.pi) * size * 0.75 or k < 0.78 and math.sin((k - 0.45) / 0.33 * math.pi) * size * 0.42 or math.sin((k - 0.78) / 0.22 * math.pi) * size * 0.12
		put(f[1] + (f[3] - f[1]) * e, f[2] + (f[4] - f[2]) * e, math.max(0, z), f.spin * (1 - k) ^ 1.6)
		local step = k < 0.8 and math.floor(f.t * 16) or 999
		if step ~= f.last then
			f.last = step
			if step == 999 then d.o:SetTexture(DIR .. d.art .. f.v) else d.o:SetTexture(DIR .. d.art .. (d.art == "z" and math.random(0, 9) or math.random(6))) end
		end
		local hop = k >= 0.78 and 3 or k >= 0.45 and 2 or 1
		if hop ~= (f.hop or 1) then f.hop = hop if d:IsVisible() then ns.Sound(hop == 2 and "clack" or "count") end end
		if k >= 1 then fly = nil put(f[3], f[4], 0, 0) if f.done then f.done() end end
	end)
	function d:Off() fly = nil d:Hide() end
	d:Set("p", 1) d:Hide()
	return d
end

---------------------------------------------------------------- Becher
-- c.OnThrow(side): losgelassen, side -1 links, 1 rechts. Ergebnis: Wurf angenommen?
function UI.Cup(parent, size)
	local c = UI.Frame(parent, size, size, "Button")
	local shade = UI.Tex(c, "glow", "BACKGROUND", 0, 0, 0, 0, 0.8) shade:SetSize(size * 0.95, size * 0.36)
	local aura = UI.Tex(c, "wolke", "BACKGROUND", 1) aura:SetBlendMode("ADD") aura:SetPoint("CENTER", 0, 0) aura:SetSize(size * 1.5, size * 1.5)
	local t = c:CreateTexture(nil, "ARTWORK") t:SetPoint("CENTER") t:SetSize(size, size)
	UI.OnStyle(function(s) aura:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], 0.5) end)
	local hx, hy, x, y, ang, av, lift, time = 0, 0, 0, 0, 0, 0, 0, 0
	local mode, held, act, pose, flipped = "rest", nil, nil, nil, nil
	c.bx, c.by = 70, 50 -- so weit darf er von der Mitte weg
	local function look(n, flip)
		flip = flip or false
		if pose == n and flipped == flip then return end
		pose, flipped = n, flip
		t:SetTexture(DIR .. "cup" .. n)
		t:SetRotation(0)
		if flip then t:SetTexCoord(1, 0, 0, 1) else t:SetTexCoord(0, 1, 0, 1) end
	end
	local function put()
		c:SetPoint("CENTER", parent, "CENTER", x, y + lift)
		if not flipped then t:SetRotation(ang) end
		shade:SetPoint("CENTER", 0, -size * (pose == 0 and 0.42 or 0.27) - lift * 0.8)
		shade:SetAlpha(0.8 / (1 + lift / 14))
	end
	local function heard() return c:IsVisible() end
	local function to(nx, ny, dur, done) -- hinübergleiten
		act = { fx = x, fy = y, x = nx, y = ny, t = 0, dur = dur, fa = ang, fl = lift, done = done }
	end
	function c:Home(nx, ny) hx, hy = nx, ny end
	function c:Arm(on) self.armed = on and true or false end
	function c:Busy() return mode ~= "rest" end
	function c:Rest(instant) -- steht aufrecht auf seinem Platz
		mode, held, act = "rest", nil, nil
		look(0) c:SetAlpha(1) c:Show()
		if instant then x, y, ang, av, lift = hx, hy, 0, 0, 0 put() else to(hx, hy, 0.25) end
	end
	-- umgestülpt auf den Tisch, für verdeckte Würfel
	function c:Down(instant)
		mode, held = "down", nil
		c:SetAlpha(1) c:Show() ang, av = 0, 0
		if instant then act = nil look(4) x, y, lift = hx, hy, 0 put() return end
		look(2)
		to(hx, hy, 0.16, function() look(4) if heard() then ns.Sound("place") end end)
	end
	-- zur Seite gekippt: der Besitzer schaut drunter
	function c:Peek(instant)
		mode, held = "down", nil
		look(1) ang = 0 c:SetAlpha(1) c:Show()
		if instant then act = nil look(3) x, y = hx + size * 0.36, hy + size * 0.12 put() return end
		to(hx + size * 0.36, hy + size * 0.12, 0.3) act.pose = { 1, 2, 3 }
	end
	-- hochgehoben und weg
	function c:Lift(instant)
		mode, held, ang = "down", nil, 0
		if instant then act = nil c:Hide() return end
		look(1) c:Show()
		to(hx + size * 0.2, hy + size * 0.62, 0.42, function() c:Hide() end) act.fade, act.pose = true, { 1, 2, 3 }
	end
	function c:Shake(dur, done) -- für Mitspieler und den kurzen Klick
		mode, held, act = "shake", nil, { t = 0, dur = dur, x = x, y = y, done = done, n = 0 }
		look(0) c:SetAlpha(1) c:Show()
	end
	-- auskippen. out(x, y): jetzt fallen die Würfel, ab hier. leave: danach verschwindet der Becher
	function c:Pour(side, out, leave, px, py)
		mode, held = "pour", nil
		c:SetAlpha(1) c:Show()
		act = { t = 0, side = side, out = out, leave = leave, fx = x, fy = y, x = px or x, y = py or y, fa = ang, fl = lift }
		if heard() then ns.Sound("count") end
	end
	function c:Off() mode, held, act = "rest", nil, nil c:Hide() end
	local function fire(side)
		mode = "wait" act = { t = 0 }
		if not (c.OnThrow and c.OnThrow(side)) and mode == "wait" then c:Rest() end
	end
	local function cursor()
		local s = parent:GetEffectiveScale()
		local mx, my = GetCursorPosition()
		local px, py = parent:GetCenter()
		if not px then return x, y end
		return mx / s - px, my / s - py
	end
	c:SetScript("OnMouseDown", function(_, btn)
		if btn and btn ~= "LeftButton" or not c.armed or mode ~= "rest" then return end
		local mx, my = cursor()
		mode, act = "held", nil
		held = { ox = x - mx, oy = y - my, way = 0, rattle = 0, vx = 0, vy = 0, side = nil }
		look(0) ns.Sound("tap")
	end)
	local function drop()
		if mode ~= "held" then return end
		local h = held
		held = nil
		local side = h.vx > 60 and 1 or h.vx < -60 and -1 or h.side or (x > hx and 1 or -1)
		if h.way < 30 then c:Shake(0.5, function() fire(side) end) else fire(side) end
	end
	c:SetScript("OnMouseUp", drop)
	c:SetScript("OnHide", function() if mode == "held" then mode, held = "rest", nil end end)
	c:SetScript("OnUpdate", function(_, dt)
		dt = math.min(dt, 0.05)
		time = time + dt
		aura:SetShown(c.armed and mode == "rest" or false)
		if c.armed and mode == "rest" then aura:SetAlpha(0.34 + 0.20 * math.sin(time * 4)) end
		if mode == "held" then
			local mx, my = cursor()
			local h = held
			mx, my = math.max(-c.bx, math.min(c.bx, mx + h.ox)), math.max(-c.by, math.min(c.by, my + h.oy))
			local k = math.min(1, dt * 22)
			local nx, ny = x + (mx - x) * k, y + (my - y) * k
			local vx, vy = (nx - x) / dt, (ny - y) / dt
			local step = math.sqrt((nx - x) ^ 2 + (ny - y) ^ 2)
			h.way, h.rattle = h.way + step, h.rattle + step
			-- hin und her: die Würfel schlagen an die Wand
			if math.abs(vx) > 90 and vx * (h.lvx or 0) < 0 or h.rattle > 95 then h.rattle = 0 ns.Sound("clack") end
			if math.abs(vx) > 90 then h.lvx = vx h.side = vx > 0 and 1 or -1 end
			h.vx, h.vy = h.vx * 0.7 + vx * 0.3, h.vy * 0.7 + vy * 0.3
			x, y = nx, ny
			-- er hängt am Griff und pendelt nach
			local want = math.max(-0.75, math.min(0.75, -vx * 0.0019))
			av = av + ((want - ang) * 130 - av * 9) * dt
			ang = ang + av * dt
			lift = lift + (8 - lift) * k
			put()
			if not IsMouseButtonDown("LeftButton") then drop() end
		elseif mode == "shake" then
			local a = act
			a.t = a.t + dt
			local q = math.min(1, a.t / a.dur)
			ang = math.sin(a.t * 30) * 0.24 * (1 - q * 0.4)
			x, y, lift = a.x + math.sin(a.t * 30) * size * 0.11, a.y, math.abs(math.sin(a.t * 24)) * size * 0.08
			put()
			local n = math.floor(a.t * 9)
			if n ~= a.n then a.n = n if heard() then ns.Sound("clack") end end
			if q >= 1 then mode, act, x, ang, lift = "rest", nil, a.x, 0, 0 put() if a.done then a.done() end end
		elseif mode == "wait" then -- geworfen, die Zahl ist noch unterwegs
			act.t = act.t + dt
			ang, lift = math.sin(time * 38) * 0.10, 6
			put()
			if act.t > 5 then c:Rest() end
		elseif mode == "pour" then
			local a = act
			a.t = a.t + dt
			local q = math.min(1, a.t / 0.2)
			q = 1 - (1 - q) ^ 2
			x, y, lift = a.fx + (a.x - a.fx) * q, a.fy + (a.y - a.fy) * q, a.fl * (1 - q) + 6 * q
			ang = 0
			look(a.t < 0.07 and 1 or a.t < 0.15 and 2 or a.t < 0.62 and 3 or a.t < 0.70 and 2 or a.t < 0.78 and 1 or 0, a.side == 1 and a.t < 0.78)
			if a.t >= 0.15 and a.out then local fn = a.out a.out = nil fn(x + a.side * size * 0.20, y - size * 0.10) end
			if a.leave and a.t > 0.62 then
				local z = math.min(1, (a.t - 0.62) / 0.3)
				c:SetAlpha(1 - z) y = y + z * size * 0.4
				look(3, a.side == 1)
				if z >= 1 then c:Off() return end
			elseif a.t > 0.80 then c:Rest() return end
			put()
		elseif act then
			local a = act
			a.t = a.t + dt
			local q = math.min(1, a.t / a.dur)
			local e = 1 - (1 - q) ^ 3
			x, y = a.fx + (a.x - a.fx) * e, a.fy + (a.y - a.fy) * e
			ang, lift = a.fa * (1 - e), a.fl * (1 - e)
			if a.pose then look(a.pose[math.min(#a.pose, 1 + math.floor(q * #a.pose))]) end
			if a.fade then c:SetAlpha(1 - q) end
			put()
			if q >= 1 then act = nil if a.done then a.done() end end
		end
	end)
	look(0) put()
	return c
end
