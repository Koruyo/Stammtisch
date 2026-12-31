-- Stammtisch – UI_Case: Gehäuse, Flammen, Wetter und andere Effekte
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W, H = UI.W, UI.H
local TEX = ns.PATH .. "Textures\\"

function UI.BuildCase(phone, screen)
	local lv = screen:GetFrameLevel()
	-- Der Rahmen ragt weit über den Bildschirm hinaus: oben der Drache, unten die Spitze
	local case = UI.Frame(phone, 385.6, 794.3)
	case:SetPoint("TOP", screen, "TOP", 0, 83.2)
	case:SetFrameLevel(lv + 160)
	local art = UI.STex(case, "frame", "ARTWORK") art:SetAllPoints()
	-- schlichter Rahmen ohne Drachen: nur die Kante aus dem Style
	local slim = UI.Frame(phone, 10, 10)
	slim:SetPoint("TOPLEFT", screen, "TOPLEFT", -10, 10)
	slim:SetPoint("BOTTOMRIGHT", screen, "BOTTOMRIGHT", 10, -10)
	slim:SetFrameLevel(lv + 160)
	local edge = UI.Slice(slim, 12, C.white, 1, "ARTWORK", 0, 0, 0, 0, 0, "panel2"):Window()
	edge[9]:Hide()

	-- Griffe: der ganze sichtbare Rahmen lässt sich anfassen
	local grips = {}
	local function grip(...) local g = UI.Grip(case, lv + 165) for _, p in ipairs({ ... }) do g:SetPoint(unpack(p)) end grips[#grips + 1] = g end
	grip({ "TOPLEFT", 22, -4 }, { "BOTTOMRIGHT", case, "TOPRIGHT", -22, -98 })
	grip({ "TOPLEFT", 2, -98 }, { "BOTTOMRIGHT", case, "BOTTOMLEFT", 48, 112 })
	grip({ "TOPRIGHT", -2, -98 }, { "BOTTOMLEFT", case, "BOTTOMRIGHT", -48, 112 })
	grip({ "BOTTOMLEFT", 40, 40 }, { "TOPRIGHT", case, "BOTTOMRIGHT", -40, 110 })
	local sg = { UI.Grip(slim, lv + 165), UI.Grip(slim, lv + 165), UI.Grip(slim, lv + 165), UI.Grip(slim, lv + 165) }
	sg[1]:SetPoint("TOPLEFT", -6, 6) sg[1]:SetPoint("BOTTOMRIGHT", slim, "TOPRIGHT", 6, -36)
	sg[2]:SetPoint("TOPLEFT", -6, 0) sg[2]:SetPoint("BOTTOMRIGHT", slim, "BOTTOMLEFT", 14, 0)
	sg[3]:SetPoint("TOPRIGHT", 6, 0) sg[3]:SetPoint("BOTTOMLEFT", slim, "BOTTOMRIGHT", -14, 0)
	sg[4]:SetPoint("BOTTOMLEFT", -6, -6) sg[4]:SetPoint("TOPRIGHT", slim, "BOTTOMRIGHT", 6, 13)
	-- Griffe für die Rahmen mit eigener Form: Streifen rund um den Bildschirm
	local ag = {}
	for i = 1, 4 do ag[i] = UI.Grip(case, lv + 165) end
	ag[1]:SetPoint("TOPLEFT", case) ag[1]:SetPoint("BOTTOMRIGHT", screen, "TOPRIGHT", 16, 0)
	ag[2]:SetPoint("TOPLEFT", case) ag[2]:SetPoint("BOTTOMRIGHT", screen, "BOTTOMLEFT", 0, -10)
	ag[3]:SetPoint("TOPLEFT", screen, "TOPRIGHT", 0, 0) ag[3]:SetPoint("BOTTOMRIGHT", case)
	ag[4]:SetPoint("TOPLEFT", screen, "BOTTOMLEFT", -20, 0) ag[4]:SetPoint("BOTTOMRIGHT", case)
	function UI.ApplyFrame()
		local plain = ns.Style().plain
		local on = ns.db.opts.dragonFrame and not plain
		local q = plain and 13 or 10
		slim:SetPoint("TOPLEFT", screen, "TOPLEFT", -q, q) slim:SetPoint("BOTTOMRIGHT", screen, "BOTTOMRIGHT", q, -q)
		local art = ns.Style().art
		if art then on = ns.db.opts.dragonFrame or ns.Style().glass or false end
		case:ClearAllPoints()
		if art then case:SetSize(art[1], art[2]) case:SetPoint("TOPLEFT", screen, "TOPLEFT", -art[3], art[4])
		else case:SetSize(385.6, 794.3) case:SetPoint("TOP", screen, "TOP", 0, 83.2) end
		for _, g in ipairs(grips) do g:SetShown(not art) end
		for _, g in ipairs(ag) do g:SetShown(art ~= nil) end
		if UI.WindowCrown then UI.WindowCrown() end
		case:SetShown(on) slim:SetShown(not on) screen.under:SetShown(on and not art)
		if ns.Style().glass then phone:SetClampRectInsets(0, 0, 0, 0)
		elseif on and art then phone:SetClampRectInsets(-art[3] + 24, art[1] - art[3] - 288 - 24, art[4] - 24, 24)
		elseif on then phone:SetClampRectInsets(-36, 36, 70, -70) else phone:SetClampRectInsets(0, 0, 0, 0) end
	end
	UI.OnStyle(function() UI.ApplyFrame() end)

	-- die Augen und Flammen glimmen
	local glow = UI.Tex(case, "glow", "ARTWORK", 1, 1, 0.45, 0.08, 0.5)
	glow:SetBlendMode("ADD")
	glow:SetSize(46, 34)
	glow:SetPoint("CENTER", case, "TOPLEFT", 134.5, -59)

	-- Der Drache spuckt Feuer in der Farbe des Styles
	local MX, MY = 113, -86 -- Maul im Rahmenbild
	local jet = UI.Frame(case, 10, 10)
	jet:SetPoint("CENTER", case, "TOPLEFT", MX, MY)
	jet:SetFrameLevel(lv + 170)
	jet:Hide()
	local aim = 196
	local flames, jt, left, due = {}, 0, 0, 0
	for i = 1, 90 do
		local t = UI.Tex(jet, "flamme", "ARTWORK", i % 5)
		t:SetBlendMode("ADD")
		t:Hide()
		flames[i] = { t = t, life = 0 }
	end
	local flash = UI.Tex(jet, "glow", "ARTWORK", 6, 1, 1, 1, 1) flash:SetBlendMode("ADD") flash:SetPoint("CENTER")
	jet:SetScript("OnUpdate", function(_, dt)
		dt = math.min(dt, 0.05)
		if due > 0 then due = due - dt if due <= 0 then ns.Sound("breath") end return end
		jt, left = jt + dt, left - dt
		local g = ns.Style().glow
		local power = math.max(0, math.min(1, jt / 0.15, left / 0.25))
		local spawn, alive = left > 0 and math.max(1, math.floor(dt * 130 + 0.5)) or 0, false
		for i, f in ipairs(flames) do
			if f.life <= 0 and spawn > 0 then
				spawn = spawn - 1
				local a = math.rad(aim + math.sin(jt * 8) * 7 + (math.random() - 0.5) * 20)
				local v = 330 + math.random() * 230
				f.x, f.y, f.vx, f.vy = 0, 0, math.cos(a) * v, math.sin(a) * v
				f.max = 0.55 + math.random() * 0.4
				f.life, f.r, f.vr = f.max, math.random() * 6, (math.random() - 0.5) * 5
				local n = math.random(0, 3)
				f.t:SetTexCoord(n % 2 * 0.5, n % 2 * 0.5 + 0.5, math.floor(n / 2) * 0.5, math.floor(n / 2) * 0.5 + 0.5)
				f.t:Show()
			end
			if f.life > 0 then
				alive = true
				f.life = f.life - dt
				local q = 1 - math.max(0, f.life) / f.max
				f.vx, f.vy = f.vx * (1 - 1.5 * dt), f.vy * (1 - 1.5 * dt) + 90 * dt -- Hitze steigt auf
				f.x, f.y, f.r = f.x + f.vx * dt, f.y + f.vy * dt, f.r + f.vr * dt
				f.t:ClearAllPoints()
				f.t:SetPoint("CENTER", jet, "CENTER", f.x, f.y)
				local z = 22 + q * 100
				f.t:SetSize(z, z)
				f.t:SetRotation(f.r)
				local hot = 0.7 * math.max(0, 1 - q * 3) -- im Maul fast weiß, dann Style-Farbe
				f.t:SetVertexColor(g[1] + (1 - g[1]) * hot, g[2] + (0.95 - g[2]) * hot, g[3] + (0.75 - g[3]) * hot, 1)
				f.t:SetAlpha(math.max(0, math.min(1, q * 8, (1 - q) * 1.5)) * 0.5)
				if f.life <= 0 then f.t:Hide() end
			end
		end
		flash:SetVertexColor(g[1], g[2], g[3], 1)
		flash:SetSize(70 + 60 * power + math.random() * 16, 60 + 50 * power + math.random() * 16)
		flash:SetAlpha(power * 0.9)
		if not alive and left <= 0 then jet:Hide() end
	end)
	function UI.Breathe(delay)
		local st = ns.Style()
		if st.glass or st.plain and not st.mouth or not (ns.db.opts.fx and ns.db.opts.dragonFrame) then return end
		aim = st.mouth and st.mouth[3] or 196
		jet:ClearAllPoints()
		jet:SetPoint("CENTER", case, "TOPLEFT", st.mouth and st.mouth[1] or MX, st.mouth and -st.mouth[2] or MY)
		for _, f in ipairs(flames) do f.life = 0 f.t:Hide() end
		jt, left, due = 0, 1.35, delay or 0.01
		flash:SetAlpha(0)
		jet:Show()
	end

	-- Teilchen auf dem Bildschirm
	local bits = {}
	local layer = UI.Frame(screen, W, H)
	layer:SetPoint("CENTER")
	layer:SetFrameLevel(lv + 1)
	for i = 1, 30 do
		local t = UI.Tex(layer, "p_ember", "BACKGROUND", 3)
		t:Hide()
		bits[i] = { t = t }
	end
	local function spawn(b, s, any)
		b.x = math.random() * W
		b.y = any and math.random() * H or (s.dir > 0 and -12 or H + 12)
		b.v = (s.fast and 210 or 24) * (0.6 + math.random() * 0.8) * s.dir
		b.z = (s.fast and 9 or s.fx == "p_ember" and 7 or s.fx == "p_spark" and 9 or 13) * (0.6 + math.random() * 0.8)
		b.ph, b.r = math.random() * 6, math.random() * 6
		b.a = s.fx == "p_ember" and 0.9 or s.fast and 0.45 or 0.6
		b.t:SetSize(b.z, s.fast and b.z * 1.7 or b.z)
	end
	UI.OnStyle(function(s)
		jet:Hide()
		glow:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], 0.5)
		glow:SetShown(not s.plain and not s.glass or s.eye ~= nil)
		glow:SetPoint("CENTER", case, "TOPLEFT", s.eye and s.eye[1] or 134.5, s.eye and -s.eye[2] or -59)
	end)
	local cur, time = nil, 0
	function UI.ApplyEffects()
		cur = ns.Style()
		for i, b in ipairs(bits) do
			local on = ns.db.opts.fx and i <= cur.n
			b.t:SetShown(on)
			b.t:SetVertexColor(cur.glow[1], cur.glow[2], cur.glow[3], 1)
			if on then
				b.t:SetTexture(TEX .. cur.fx)
				b.t:SetBlendMode((cur.fx == "p_ember" or cur.fx == "p_spark") and "ADD" or "BLEND")
				spawn(b, cur, true)
			end
		end
	end
	UI.OnStyle(UI.ApplyEffects)
	-- Bei einem Sieg glüht der Drache auf
	local boost = 0
	function UI.Blaze() boost = 1 UI.Breathe(0.3) end

	layer:SetScript("OnUpdate", function(_, dt)
		if not ns.db.opts.fx then return end
		dt = math.min(dt, 0.1)
		time = time + dt
		for i = 1, cur.n do
			local b = bits[i]
			b.y = b.y + b.v * dt
			if b.y < -14 or b.y > H + 14 then spawn(b, cur) end
			local sway = cur.fast and 0 or math.sin(time * 1.3 + b.ph) * 14
			b.t:ClearAllPoints()
			b.t:SetPoint("CENTER", layer, "BOTTOMLEFT", b.x + sway, b.y)
			if not cur.fast then b.t:SetRotation(b.r + time * 0.7 * (i % 2 == 0 and 1 or -1)) else b.t:SetRotation(0) end
			local edge = math.min(1, b.y / 60, (H - b.y) / 60)
			b.t:SetAlpha(math.max(0, edge) * b.a * (cur.fx == "p_ember" and 0.7 + 0.3 * math.sin(time * 7 + b.ph) or 1))
		end
		boost = math.max(0, boost - dt * 0.3)
		glow:SetAlpha(math.min(1, 0.55 + 0.3 * math.sin(time * 2.1) + boost))
		glow:SetSize(46 + boost * 90, 34 + boost * 80)
	end)
end
