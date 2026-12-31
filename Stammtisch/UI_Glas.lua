-- Stammtisch – UI_Glas: Leben im iPhone-Look: wanderndes Licht, Insel oben, Glanz unter der Maus
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W, H = UI.W, UI.H
local TEX = ns.PATH .. "Textures\\"

---------------------------------------------------------------- Licht hinter dem Glas
-- Jede Seite hat ihre zwei Farben. Beim Wischen wandern sie ineinander.
local function pair(a, b) return { UI.hex(a), UI.hex(b) } end
local MOOD = {
	chat = pair("2E7BFF", "1FB5C9"), apps = pair("4B5BFF", "B23BD6"), rank = pair("F2A21C", "E2553D"), hub = pair("8A4DFF", "E23D8B"), party = pair("E23D8B", "FF7A2E"),
	group = pair("1FAF6B", "1F8FD0"), week = pair("E0A21C", "3AA35C"), ttt = pair("E2553D", "2E7BFF"), ssp = pair("1FAF6B", "E0A21C"), vier = pair("E23D4B", "2E7BFF"),
	dame = pair("D94A2E", "7A3BE0"), murmel = pair("F2701F", "1FB5C9"), schub = pair("E23D8B", "8A4DFF"), schach = pair("7A3BE0", "D94A2E"), raub = pair("A83BE0", "E0A21C"),
	schiff = pair("1F7FD0", "1FC0B0"), kniffel = pair("1FAF6B", "2E7BFF"), flug = pair("2EA8FF", "F28A3B"),
	death = pair("8A5CF6", "3A3FD0"), meier = pair("F29A1F", "B8502A"), arena = pair("F2542D", "F2A21C"), spur = pair("12A5A0", "F2701F"), rallye = pair("2F9E44", "D0C020"), roul = pair("D6336C", "18A148"),
}
UI.scroll = 0
function UI.BuildSky(screen)
	local sky = UI.Frame(screen, W, H)
	sky:SetPoint("CENTER")
	sky:SetFrameLevel(screen:GetFrameLevel())
	-- x, y: Ruhelage. z: Größe. d: Tiefe beim Wischen. k: welche der beiden Farben
	local L = { { -90, 210, 430, 26, 1 }, { 120, 60, 400, 46, 2 }, { -80, -110, 380, 34, 2 }, { 110, -250, 430, 20, 1 }, { 0, 20, 240, 64, 1 } }
	for i, b in ipairs(L) do
		b.t = UI.Tex(sky, "wolke", "BACKGROUND", i)
		b.t:SetSize(b[3], b[3])
		b.c = { 0.3, 0.4, 1 }
	end
	local time, at = 0, 0
	local function draw(k)
		local m = MOOD[UI.room or UI.CurrentKey and UI.phoneReady and UI.CurrentKey() or "apps"] or MOOD.apps
		local light = ns.Style().light
		at = at + (UI.scroll - at) * k
		for i, b in ipairs(L) do
			local to = m[b[5]]
			for q = 1, 3 do b.c[q] = b.c[q] + (to[q] - b.c[q]) * k * 0.6 end
			local r, g, z = b.c[1], b.c[2], b.c[3]
			if light then r, g, z = r * 0.62 + 0.38, g * 0.62 + 0.38, z * 0.62 + 0.38 end
			b.t:SetVertexColor(r, g, z, (light and 0.62 or 0.50) * (i == 5 and 0.55 or 1))
			b.t:SetPoint("CENTER", b[1] + math.sin(time * 0.21 + i * 1.9) * 34 - (at % 6 - 2) * b[4] * 0.5, b[2] + math.cos(time * 0.17 + i * 2.7) * 30)
		end
	end
	sky:SetScript("OnUpdate", function(_, dt)
		dt = math.min(dt, 0.1)
		if ns.db.opts.fx then time = time + dt end
		draw(math.min(1, dt * 4))
	end)
	function UI.ApplySky() sky:SetShown(ns.Style().glass and ns.db.opts.bg == "style" or false) if sky:IsShown() then draw(1) end end
	UI.OnStyle(UI.ApplySky)
end

---------------------------------------------------------------- Glanz folgt der Maus, das Symbol weicht ein Stück aus
-- b: Knopf, face: seine Fläche, move(x, y): verschiebt das Symbol
function UI.Glint(b, face, move)
	local clip = UI.Frame(face, 10, 10)
	clip:SetPoint("TOPLEFT", 3, -3) clip:SetPoint("BOTTOMRIGHT", -3, 3)
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(face:GetFrameLevel())
	clip:Hide()
	local spot = UI.Frame(clip, 150, 150)
	local t = UI.Tex(spot, "wolke", "BORDER", 1) t:SetAllPoints()
	local x, y = 0, 0
	local function to(cx, cy) x, y = cx, cy spot:SetPoint("CENTER", face, "CENTER", cx, cy) if move then move(-cx * 0.055, -cy * 0.055) end end
	clip:SetScript("OnUpdate", function(_, dt)
		local s = face:GetEffectiveScale()
		local mx, my = GetCursorPosition()
		local fx, fy = face:GetCenter()
		if not fx then return end
		local k = math.min(1, dt * 14)
		to(x + (mx / s - fx - x) * k, y + (my / s - fy - y) * k)
	end)
	b:HookScript("OnEnter", function()
		local st = ns.Style()
		if not st.glass then return end
		t:SetVertexColor(1, 1, 1, st.light and 0.85 or 0.30)
		clip:Show()
	end)
	b:HookScript("OnLeave", function() if clip:IsShown() then clip:Hide() if move then move(0, 0) end end end)
end
-- Kacheln federn nacheinander herein
function UI.PopIn(key, list)
	if not (ns.Style().glass and ns.db.opts.fx) then return end
	for i, f in ipairs(list) do
		f:SetScale(0.8)
		UI.Tween("pop" .. key .. i, 0.38, 0.8, 1, function(v) f:SetScale(v) end, "back", nil, (i - 1) * 0.028)
	end
end

---------------------------------------------------------------- Die Insel: klein in Ruhe, wächst für alles, was gerade läuft
local isl, live = nil, nil
local function paintLive() end
function UI.BuildIsland(screen)
	isl = UI.Frame(screen, 74, 18, "Button")
	isl:SetPoint("TOP", 0, -5)
	isl:SetFrameLevel(screen:GetFrameLevel() + 152)
	local aura = UI.Tex(isl, "wolke", "BACKGROUND", -2)
	aura:SetPoint("CENTER")
	local c, bars = {}, {}
	for i, q in ipairs({ { "TOPLEFT", 0, 0.5, 0, 0.5 }, { "TOPRIGHT", 0.5, 1, 0, 0.5 }, { "BOTTOMLEFT", 0, 0.5, 0.5, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 } }) do
		c[i] = UI.Tex(isl, "round", "BACKGROUND", 0, 0, 0, 0, 1)
		c[i]:SetPoint(q[1]) c[i]:SetTexCoord(q[2], q[3], q[4], q[5])
	end
	for i, q in ipairs({ { 1, "TOPRIGHT", 2, "BOTTOMLEFT" }, { 1, "BOTTOMLEFT", 4, "TOPRIGHT" }, { 3, "TOPRIGHT", 4, "BOTTOMLEFT" } }) do
		bars[i] = UI.Tex(isl, nil, "BACKGROUND", 0, 0, 0, 0, 1)
		bars[i]:SetPoint("TOPLEFT", c[q[1]], q[2]) bars[i]:SetPoint("BOTTOMRIGHT", c[q[3]], q[4])
	end
	local lens = UI.Tex(isl, "round", "ARTWORK", 0, 0.10, 0.12, 0.20, 1) lens:SetSize(8, 8) lens:SetPoint("RIGHT", -6, 0)
	local eye = UI.Tex(isl, "round", "ARTWORK", 1, 0.20, 0.30, 0.62, 1) eye:SetSize(3.4, 3.4) eye:SetPoint("CENTER", lens, "CENTER", -1, 1)
	local ic = UI.Icon(isl, 14, "dragon") ic:SetPoint("LEFT", 5, 0)
	local t = UI.Text(isl, 11, "", C.white) UI.OnFill(t, true)
	local pulse = UI.Tex(isl, "round", "ARTWORK", 1) pulse:SetSize(6, 6) pulse:SetPoint("RIGHT", -8, 0)
	local note = UI.Text(isl, 12, "", C.white) note:SetWordWrap(true) note:SetPoint("CENTER", 0, 0) UI.OnFill(note, true)
	local bar = UI.Tex(isl, "round", "ARTWORK", 1) bar:SetHeight(2.4) bar:SetPoint("BOTTOMLEFT", 24, 1.5) bar:SetTexCoord(0.49, 0.51, 0.49, 0.51)
	local w, h, says = 74, 18, false
	local function size(a, b)
		w, h = a, b
		isl:SetSize(a, b)
		local r = math.min(b / 2, 21)
		for i = 1, 4 do c[i]:SetSize(r, r) end
		aura:SetSize(a * 1.5, b * 3.4)
	end
	size(74, 18)
	local tw, th = 74, 18
	local function grow(a, b, ease)
		if a == tw and b == th then return end
		tw, th = a, b
		local fw, fh = w, h
		UI.Tween("insel", 0.42, 0, 1, function(v) size(math.max(20, fw + (a - fw) * v), math.max(12, fh + (b - fh) * v)) end, ease or "back")
	end
	local shown
	function paintLive()
		if says then return end
		local l = live
		ic:SetShown(l ~= nil) t:SetShown(l ~= nil) lens:SetShown(l == nil) eye:SetShown(l == nil)
		pulse:SetShown(l ~= nil and not l.part) bar:SetShown(l ~= nil and l.part ~= nil) aura:SetShown(l ~= nil)
		if not l then shown = nil grow(74, 18) return end
		if ic.name ~= l.icon then ic:Set(l.icon) end
		UI.Fit(t, 120, 11)
		t:SetText(l.text)
		UI.Fit(t, 112, 11)
		t:SetPoint("LEFT", 24, 0)
		-- Breite nur ändern, wenn sich der Inhalt ändert, nicht mit jeder Sekunde
		local wide = math.floor((24 + t:GetStringWidth() + (l.part and 12 or 20)) / 6 + 1) * 6
		if shown ~= l.id or wide > tw or wide < tw - 12 then
			shown = l.id
			grow(math.min(158, wide), 20)
			t:SetAlpha(0)
			UI.Tween("inselwort", 0.2, 0, 1, function(v) t:SetAlpha(v) end, "out", nil, 0.16)
		end
		local k = l.color or ns.Style().glow
		pulse:SetVertexColor(k[1], k[2], k[3], 1) bar:SetVertexColor(k[1], k[2], k[3], 1) aura:SetVertexColor(k[1], k[2], k[3], 0.5)
		if l.part then bar:SetWidth(math.max(3, (tw - 36) * math.max(0, math.min(1, l.part)))) end
	end
	local acc, time = 9, 0
	isl:SetScript("OnUpdate", function(_, dt)
		acc, time = acc + dt, time + dt
		if live then
			local v = 0.5 + 0.5 * math.sin(time * 3.4)
			pulse:SetAlpha(0.35 + 0.65 * v) aura:SetAlpha(0.28 + 0.26 * v)
		end
		if acc < 0.25 then return end
		acc = 0
		live = UI.LiveNow()
		paintLive()
	end)
	isl:SetScript("OnClick", function() if live and live.go then ns.Sound("tap") live.go() end end)
	-- kurze Hinweise kommen aus der Insel statt als eigenes Schild
	function UI.IslandSay(text)
		says = true
		for _, x in ipairs({ ic, t, lens, eye, pulse, bar }) do x:Hide() end
		aura:Show() local g = ns.Style().glow aura:SetVertexColor(g[1], g[2], g[3], 0.35)
		note:SetWidth(222) note:SetText(text)
		note:SetAlpha(0)
		grow(256, math.max(40, note:GetStringHeight() + 20))
		UI.Tween("inseltext", 0.22, 0, 1, function(v) note:SetAlpha(v) end, "out", function()
			UI.Tween("inseltext", 0.18, 1, 0, function(v) note:SetAlpha(v) end, "out", function() says = false tw = 0 live = UI.LiveNow() paintLive() end, 2.8)
		end, 0.12)
	end
	UI.OnStyle(function(s)
		isl:SetShown(s.glass or false)
		if not s.glass then UI.Stop("insel") UI.Stop("inseltext") says = false note:SetAlpha(0) size(74, 18) tw, th = 74, 18 end
	end)
end
-- Was läuft gerade? { id, icon, text, part = Rest von 0 bis 1, color, go }
function UI.LiveNow()
	local P = ns.P
	local r = P and P.round
	if r and UI.PartyLive then local l = UI.PartyLive(r) if l then return l end end
	for _, g in ipairs(ns.GAMES) do
		local m = ns.matches[g]
		if m and m.state == "play" and ns.MyTurn(m) and not UI.Visible(g) then return { id = g, icon = g, text = "Du bist dran", go = function() UI.GoKey(g) end } end
	end
	for _, g in ipairs(ns.GAMES) do
		local p = ns.pending[g]
		if p then return { id = "p" .. g, icon = g, text = "Sucht " .. math.max(0, math.ceil(ns.INVITE_TIME - (GetTime() - p.t))), part = 1 - (GetTime() - p.t) / ns.INVITE_TIME, go = function() UI.GoKey(g) end } end
	end
	if ns.search then return { id = "such", icon = "group", text = "Gruppensuche", go = function() UI.GoKey("group") end } end
	local n = ns.Unread()
	if n > 0 and UI.CurrentKey() ~= "chat" then return { id = "chat", icon = "chat", text = n == 1 and "1 Nachricht" or n .. " Nachrichten", go = function() UI.GoKey("chat") end } end
	if ns.db.opts.status == "dnd" then return { id = "dnd", icon = "bell", text = "Nicht stören", color = { 0.6, 0.5, 1 }, go = function() UI.OpenSettings() end } end
end
