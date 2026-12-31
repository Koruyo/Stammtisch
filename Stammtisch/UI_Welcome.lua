-- Stammtisch – UI_Welcome: Begrüßung beim ersten Start, kurze Erklärung und Auswahl des Styles
local _, ns = ...
local UI = ns.UI
local C = UI.C
local TEX = ns.PATH .. "Textures\\"
local K = 900 / 1536 -- Fenstergröße zu Bildgröße

local INFO = {
	{ "hub", "Spielen", "Elf Spiele zu zweit, zum Beispiel Drachenschach, dazu sechs Spiele für die ganze Gruppe." },
	{ "chat", "Chatten", "Eigener Gildenchat, private Nachrichten und Anrufe. Freunde fügst du mit ihrer Nummer hinzu." },
	{ "group", "Gruppensuche", "Sag Gilde und Freunden, wohin du willst und wer noch fehlt. Mit einem Klick lädst du ein." },
	{ "week", "Wochenliste", "Sieh, wer die Wochenquest aus Booty Bay schon hat und welcher Dungeon noch fehlt." },
	{ "rank", "Bestenliste", "Siege bringen Punkte. Sieh nach, wer in der Gilde vorne liegt und wen du schlägst." },
	{ "gear", "Bedienung", "Öffnen mit dem Minimap-Knopf oder /handy. Verschieben: am Rahmen anfassen und ziehen." },
}
local MOTTO = {
	on = "Sturm auf Schwarzfels!", al = "Für das Leben!", ys = "Träumt weiter ...",
	de = "Die Welt brennt.", ma = "Wissen ist Macht.", no = "Die Zeit fließt ...",
}

local win
local function create()
	win = CreateFrame("Frame", "StammtischWelcome", UIParent)
	win:SetSize(900, 600)
	win:SetPoint("CENTER", 0, 10)
	win:SetFrameStrata("DIALOG")
	win:SetToplevel(true)
	win:EnableMouse(true)
	win:SetMovable(true)
	win:SetClampedToScreen(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", function() win:StartMoving() end)
	win:SetScript("OnDragStop", function() win:StopMovingOrSizing() win:SetUserPlaced(false) end)
	win:Hide()
	local art = UI.Tex(win, "w_frame", "BACKGROUND") art:SetAllPoints()
	local glass = UI.Frame(win, 860, 470) -- iPhone-Look: Glasscheibe statt gemaltem Rahmen
	glass:SetPoint("TOP", 0, -92) glass:SetFrameLevel(win:GetFrameLevel())
	UI.Back(glass, -4)
	local haze = {}
	for i, h in ipairs({ { -260, 110, 520 }, { 240, -90, 560 } }) do
		local z = UI.Frame(glass, 10, 10) z:SetPoint("TOPLEFT", 8, -8) z:SetPoint("BOTTOMRIGHT", -8, 8) z:SetClipsChildren(true) z:SetFrameLevel(glass:GetFrameLevel())
		local q = UI.Frame(z, h[3], h[3]) q:SetPoint("CENTER", h[1], h[2]) q:SetFrameLevel(glass:GetFrameLevel())
		haze[i] = UI.Tex(q, "wolke", "BACKGROUND", -3) haze[i]:SetAllPoints()
	end
	UI.Slice(glass, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	UI.OnStyle(function(s)
		art:SetShown(not s.glass) glass:SetShown(s.glass or false)
		haze[1]:SetVertexColor(0.25, 0.45, 1, s.light and 0.20 or 0.34) haze[2]:SetVertexColor(0.85, 0.25, 0.70, s.light and 0.16 or 0.26)
	end)
	local eye = UI.Tex(win, "glow", "ARTWORK", 1, 1, 0.45, 0.08, 0.6)
	eye:SetBlendMode("ADD")
	eye:SetPoint("CENTER", win, "TOPLEFT", 705 * K, -88 * K)
	eye:SetSize(50, 38)
	local title = UI.Text(win, 25, "", C.gold, UI.DISPLAY)
	title:SetPoint("CENTER", win, "TOP", 0, -212 * K)

	-- Funken steigen im Fenster auf
	local bits, time = {}, 0
	for i = 1, 22 do
		local t = UI.Tex(win, "p_ember", "ARTWORK", 0, 1, 0.5, 0.12, 1)
		t:SetBlendMode("ADD")
		bits[i] = { t = t, x = math.random() * 740 + 80, y = math.random() * 330, v = 14 + math.random() * 22, z = 4 + math.random() * 6, p = math.random() * 6 }
		t:SetSize(bits[i].z, bits[i].z)
	end
	win:SetScript("OnUpdate", function(_, dt)
		time = time + math.min(dt, 0.1)
		local wow = not ns.Style().glass
		eye:SetAlpha(wow and 0.6 + 0.35 * math.sin(time * 2.1) or 0)
		for _, b in ipairs(bits) do
			b.y = b.y + b.v * math.min(dt, 0.1)
			if b.y > 340 then b.y, b.x = 0, math.random() * 740 + 80 end
			b.t:ClearAllPoints()
			b.t:SetPoint("CENTER", win, "BOTTOMLEFT", b.x + math.sin(time + b.p) * 12, 88 + b.y)
			b.t:SetAlpha(math.max(0, math.min(1, b.y / 50, (340 - b.y) / 80)) * (wow and 0.8 or 0))
		end
	end)

	local function spot(i) return ({ 114, 558, 990 })[(i - 1) % 3 + 1] * K, -(i <= 3 and 278 or 536) * K end
	local step = {}
	for i = 1, 3 do step[i] = UI.Frame(win, 900, 600) step[i]:SetPoint("CENTER") step[i]:Hide() end
	local show

	-- Seite 1: Was kann das Addon?
	for i, d in ipairs(INFO) do
		local c = UI.Frame(step[1], 236, 126)
		local x, y = spot(i)
		c:SetPoint("TOPLEFT", x + 9, y - 14)
		UI.Slice(c, 12, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
		local ic = UI.Icon(c, 46, d[1]) ic:SetPoint("TOPLEFT", 14, -14)
		local h = UI.Text(c, 16, d[2], C.gold, UI.DISPLAY, "LEFT") h:SetPoint("LEFT", ic, "RIGHT", 12, 0)
		local t = UI.Text(c, 12.5, d[3], C.white, UI.TEXT, "LEFT")
		t:SetWordWrap(true)
		t:SetWidth(210)
		t:SetPoint("TOPLEFT", 14, -67)
	end
	local later = UI.Button(step[1], 250, 44, "Schließen", "glass", nil, function() win:Hide() end, 15)
	later:SetPoint("TOPLEFT", 120, -472)
	local go = UI.Button(step[1], 300, 48, "Style wählen", "gold", nil, function() show(2) end, 19)
	go:SetPoint("TOPRIGHT", -100, -470)

	-- Seite 2: Style wählen
	local cards = {}
	local function mark()
		for id, c in pairs(cards) do
			local on = id == ns.Style().id
			local v = (on or c.over) and 1 or 0.62
			c.pic:SetVertexColor(v, v, v, 1)
			c.glow:SetShown(on)
			c.ok:SetShown(on)
			c.state:SetText(on and "Ausgewählt" or "Anklicken")
			local col = c.dark and { 0.15, 0.17, 0.22 } or on and C.green or C.text
			c.state:SetTextColor(col[1], col[2], col[3], on and 1 or 0.7)
		end
	end
	-- drei Seiten: gemalte Drachen, schlichte WoW-Styles, iPhone
	local leaf, used, cur = {}, { 0, 0, 0 }, 1
	for i = 1, 3 do leaf[i] = UI.Frame(step[2], 900, 600) leaf[i]:SetPoint("CENTER") leaf[i]:SetShown(i == 1) end
	for i, st in ipairs(ns.STYLES) do do
		local where = st.glass and 3 or st.plain and 2 or 1
		used[where] = used[where] + 1
		local slot = used[where]
		local c = UI.Frame(leaf[where], 434 * K, 246 * K, "Button")
		c:SetPoint("TOPLEFT", spot(slot))
		c.glow = UI.Tex(c, "glow", "BACKGROUND", 0, st.glow, 0.9)
		c.glow:SetBlendMode("ADD") c.glow:SetSize(400, 260) c.glow:SetPoint("CENTER")
		if st.art then
			-- Vorschau: der obere Teil des Rahmens, dahinter der Bildschirm
			local a = st.art
			local k = 434 * K / a[1]
			local cut = 246 * K / k / a[2]
			c.pic = UI.Tex(c, st.id .. "_frame", "ARTWORK") c.pic:SetAllPoints() c.pic:SetTexCoord(0, 1, 0, cut)
			local wall = UI.Tex(c, nil, "BORDER")
			wall:SetTexture(st.bg[1]) wall:SetTexCoord(0.02, 0.30, 0.02, 0.24) wall:SetVertexColor(st.bg[3][1] * (st.glass and 0.95 or 0.7), st.bg[3][2] * (st.glass and 0.95 or 0.7), st.bg[3][3] * (st.glass and 0.95 or 0.7), 1)
			wall:SetPoint("TOPLEFT", a[3] * k, -a[4] * k) wall:SetPoint("BOTTOMRIGHT", -(a[1] - a[3] - 288) * k, 0)
		else c.pic = UI.Tex(c, "w_" .. st.id, "ARTWORK") c.pic:SetAllPoints() end
		local n = UI.Text(c, 15, st.name, C.gold, UI.DISPLAY) n:SetPoint("CENTER", 62, 32)
		local m = UI.Text(c, 11.5, MOTTO[st.id] or st.motto or "", C.white) m:SetPoint("CENTER", 62, -14)
		c.state = UI.Text(c, 11.5, "", C.white) c.state:SetPoint("CENTER", 62, -42)
		c.ok = UI.Tex(c, "i_check", "OVERLAY", 0, C.green, 1) c.ok:SetSize(15, 15) c.ok:SetPoint("RIGHT", c.state, "LEFT", -5, 0)
		if st.art then -- Text in die Mitte des kleinen Bildschirms
			local k = 434 * K / st.art[1]
			local x, y = (st.art[3] + 144 - st.art[1] / 2) * k, -st.art[4] * k
			n:ClearAllPoints() n:SetPoint("TOP", x, y - 12) UI.Fit(n, 150, 15, UI.DISPLAY)
			m:ClearAllPoints() m:SetPoint("TOP", x, y - 36)
			c.state:ClearAllPoints() c.state:SetPoint("TOP", x + 6, y - 57)
		end
		-- die Karte zeigt immer ihren eigenen Style, nicht den gerade gewählten
		c.dark = st.light
		for _, x in ipairs({ n, m, c.state }) do if st.light then x:SetTextColor(0.11, 0.13, 0.19, 1) x:SetShadowColor(0, 0, 0, 0) else UI.OnFill(x, true) end end
		c:SetScript("OnEnter", function() c.over = true mark() end)
		c:SetScript("OnLeave", function() c.over = nil mark() end)
		c:SetScript("OnClick", function()
			ns.db.opts.style = st.id
			UI.Restyle()
			if UI.MarkStyle then UI.MarkStyle() end
			mark()
			ns.Sound("notify")
		end)
		cards[st.id] = c
	end end
	local flip
	flip = UI.Button(step[2], 230, 46, "Mehr Styles", "glass", nil, function()
		leaf[cur]:Hide()
		cur = cur % 3 + 1
		leaf[cur]:Show()
		flip:Text(({ "Mehr Styles", "iPhone", "Drachen" })[cur])
	end, 16)
	flip:SetPoint("TOPLEFT", 126, -471)
	mark()
	-- Rahmen an oder aus zeigt die dritte Seite nur für die sechs Drachen
	local on = UI.Button(step[2], 300, 48, "Weiter", "gold", nil, function() if ns.Style().plain or ns.Style().glass then win:Hide() ns.OpenPhone("apps") else show(3) end end, 19)
	on:SetPoint("TOPRIGHT", -100, -470)
	local tip = UI.Text(step[3], 12.5, "Ändern kannst du alles später\nunter dem Zahnrad im Handy.", C.white)
	tip:SetWordWrap(true) tip:SetPoint("CENTER", step[3], "TOPLEFT", 250, -494) tip:SetAlpha(0.8)

	-- Seite 3: Rahmen an oder aus, beides als kleines Handy im gewählten Style
	local function mini(parent, dragon)
		local h = UI.Frame(parent, 10, 10)
		h:SetScale(0.36)
		h:SetPoint("CENTER", parent, "LEFT", 100 / 0.36, dragon and 5 / 0.36 or 0)
		local s = UI.Frame(h, 288, 600) s:SetPoint("CENTER")
		local bg = UI.Tex(s, nil, "BACKGROUND", 0) bg:SetAllPoints()
		UI.OnStyle(function() ns.SetBackground(bg, "style") end)
		local t = UI.Text(s, 21, "Spiele", C.white, UI.DISPLAY, "LEFT") t:SetPoint("LEFT", s, "TOPLEFT", 15, -44)
		UI.Line(s, -55)
		for i, id in ipairs({ "x", "disc1", "man2", "marble1", "g1", "cbQ", "treffer", "d6", "welpe2" }) do
			local c = UI.Frame(s, 81, 98)
			c:SetPoint("TOPLEFT", 16 + ((i - 1) % 3) * 87.5, -96 - math.floor((i - 1) / 3) * 106)
			UI.Slice(c, 11, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
			UI.Piece(c, 50, id):SetPoint("CENTER")
		end
		for i, n in ipairs({ "chat", "apps", "rank" }) do UI.Icon(s, 36, n):SetPoint("CENTER", s, "BOTTOM", (i - 2) * 82, 24) end
		if dragon then
			local a = UI.STex(UI.Frame(s, 385.6, 794.3), "frame", "ARTWORK") a:SetAllPoints()
			a:GetParent():SetPoint("TOP", 0, 83.2)
			a:GetParent():SetFrameLevel(s:GetFrameLevel() + 8)
			local u = UI.Tex(h, nil, "BACKGROUND", -1) u:SetPoint("TOPLEFT", s, "TOPLEFT", -8, 0) u:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 8, -12)
			UI.OnStyle(function() ns.SetBackground(u, "style") end)
		else
			local e = UI.Frame(s, 308, 620) e:SetPoint("CENTER") e:SetFrameLevel(s:GetFrameLevel() + 8)
			local k = UI.Slice(e, 12, C.white, 1, "ARTWORK", 0, 0, 0, 0, 0, "panel2")
			k[9]:Hide()
		end
	end
	local picks = {}
	local function markFrame()
		for i, c in ipairs(picks) do
			local sel = ns.db.opts.dragonFrame == (i == 1)
			c.glow:SetShown(sel) c.ok:SetShown(sel)
			c.state:SetText(sel and "Ausgewählt" or "Anklicken")
			local col = sel and C.green or C.text
			c.state:SetTextColor(col[1], col[2], col[3], sel and 1 or 0.7)
			c:SetAlpha((sel or c.over) and 1 or 0.6)
		end
	end
	for i, d in ipairs({ { "Rahmen an", "Mit Drache, Hörnern\nund Flammen. Beim\nÖffnen spuckt er Feuer." }, { "Rahmen aus", "Schlichte Kante in der\nFarbe deines Drachen.\nBraucht weniger Platz." } }) do
		local c = UI.Frame(step[3], 366, 296, "Button")
		c:SetPoint("TOP", (i == 1 and -1 or 1) * 190, -168)
		c.glow = UI.Tex(c, "glow", "BACKGROUND", -2, 1, 0.5, 0.1, 0.8) c.glow:SetBlendMode("ADD") c.glow:SetSize(560, 480) c.glow:SetPoint("CENTER")
		UI.OnStyle(function(s) c.glow:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], 0.7) end)
		UI.Slice(c, 12, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
		mini(c, i == 1)
		local h = UI.Text(c, 17, d[1], C.gold, UI.DISPLAY) h:SetPoint("CENTER", c, "TOPLEFT", 272, -84)
		local t = UI.Text(c, 12.5, d[2], C.white) t:SetWordWrap(true) t:SetPoint("CENTER", c, "TOPLEFT", 272, -140)
		c.state = UI.Text(c, 12.5, "", C.white) c.state:SetPoint("CENTER", c, "TOPLEFT", 272, -204)
		c.ok = UI.Tex(c, "i_check", "OVERLAY", 0, C.green, 1) c.ok:SetSize(16, 16) c.ok:SetPoint("RIGHT", c.state, "LEFT", -5, 0)
		c:SetScript("OnEnter", function() c.over = true markFrame() end)
		c:SetScript("OnLeave", function() c.over = nil markFrame() end)
		c:SetScript("OnClick", function() ns.db.opts.dragonFrame = i == 1 UI.ApplyFrame() markFrame() ns.Sound("notify") end)
		picks[i] = c
	end
	local done = UI.Button(step[3], 300, 48, "Los geht's!", "gold", nil, function() win:Hide() ns.OpenPhone("apps") end, 19)
	done:SetPoint("TOPRIGHT", -100, -470)

	local x = UI.Button(win, 33, 33, nil, "glass", "close", function() win:Hide() end)
	x:SetPoint("CENTER", win, "TOPLEFT", 1372 * K, -218 * K)
	x:SetFrameLevel(win:GetFrameLevel() + 10)
	local back = UI.Button(win, 33, 33, nil, "glass", "back", function() show((win.at or 2) - 1) end)
	back:SetPoint("CENTER", win, "TOPLEFT", 164 * K, -218 * K)
	back:SetFrameLevel(win:GetFrameLevel() + 10)

	show = function(n)
		win.at = n
		title:SetText(({ "Stammtisch", "Wähle deinen Style", "Rahmen an oder aus?" })[n])
		title:SetFont(UI.DISPLAY, n == 1 and 26 or 15, "")
		for i = 1, 3 do step[i]:SetShown(i == n) end
		back:SetShown(n > 1)
		markFrame()
		mark()
		UI.Tween("welcome" .. n, 0.25, 0, 1, function(v) step[n]:SetAlpha(v) end)
	end
	win.Start = show
end

function ns.OpenWelcome(page)
	if not win then create() end
	ns.db.opts.welcomed = true
	ns.ClosePhone()
	win:Show()
	win.Start(tonumber(page) or 1)
	ns.Sound("win")
	UI.Tween("welcome", 0.35, 0, 1, function(v) win:SetAlpha(math.min(1, v)) win:SetPoint("CENTER", 0, 10 - (1 - v) * 40) end, "out")
end

-- Erster Start: kurz nach dem Einloggen, aber nie mitten im Kampf
ns.Event("PLAYER_LOGIN", function()
	local function try()
		if ns.db.opts.welcomed then return end
		if ns.InCombat() then C_Timer.After(10, try) else ns.OpenWelcome() end
	end
	C_Timer.After(4, try)
end)
