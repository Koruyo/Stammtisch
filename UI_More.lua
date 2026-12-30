-- Stammtisch – UI_More: Einstellungen, Profilbilder, Freunde hinzufügen, Kontaktkarte, Minimap-Knopf
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W, H = UI.W, UI.H

-- Fenster, das von unten über den Bildschirm fährt
local all = {}
function UI.CloseSheets(instant)
	UI.CloseDrop()
	for _, o in ipairs(all) do if instant then o:Hide() else o:Close() end end
end
local function sheet(height, title)
	local s = UI.Frame(UI.screen, W, H, "Button")
	s:SetPoint("TOPLEFT")
	s:SetFrameLevel(UI.screen:GetFrameLevel() + 118)
	local dim = UI.Tex(s, nil, "BACKGROUND", 0, C.black, 0.6)
	dim:SetAllPoints()
	s:Hide()
	local p = UI.Frame(s, W, height)
	p:EnableMouse(true)
	-- deckender Grund, damit die Seite dahinter nicht durchscheint
	local base = UI.Ground(UI.Tex(p, nil, "BACKGROUND", -1), 1, 0.97) base:SetPoint("TOPLEFT", 4, -6) base:SetPoint("BOTTOMRIGHT", -4, 0)
	UI.Slice(p, 10, UI.hex("1b1d2a"), 1, "BACKGROUND", 1, 1, 0, 1, -14)
	s.p = p
	local t = UI.Text(p, 16, title, C.gold, UI.DISPLAY, "LEFT")
	t:SetPoint("TOPLEFT", 18, -18)
	t:SetWidth(W - 70)
	s.title = t
	local key = "sheet" .. #all
	local function slide(v) p:ClearAllPoints() p:SetPoint("BOTTOM", s, "BOTTOM", 0, (v - 1) * height) dim:SetAlpha(math.max(0, math.min(1, v)) * 0.72) end
	function s:Open()
		for _, o in ipairs(all) do if o ~= s and o:IsShown() then o:Hide() end end
		s:Show()
		UI.Tween(key, 0.28, 0, 1, slide, "out")
	end
	function s:Close() if s:IsShown() then UI.Tween(key, 0.18, 1, 0, slide, "out", function() s:Hide() end) end end
	s:SetScript("OnClick", function() s:Close() end)
	local x = UI.Button(p, 32, 32, nil, "glass", "close", function() s:Close() end)
	x:SetPoint("TOPRIGHT", -12, -10)
	all[#all + 1] = s
	return s
end

---------------------------------------------------------------- Bausteine für Einstellungen
local function switch(p, y, key, text, sub, fn)
	local b = UI.Frame(p, W - 28, sub and 42 or 36, "Button")
	b:SetPoint("TOP", 0, y)
	UI.Slice(b, 10, C.black, 0.3)
	local l = UI.Text(b, 12.5, text, C.white, UI.TEXT, "LEFT") l:SetPoint("LEFT", 12, sub and 7 or 0)
	if sub then local s = UI.Text(b, 10, sub, UI.hex("c9b48c"), UI.TEXT, "LEFT") s:SetPoint("LEFT", 12, -8) end
	local box = UI.Check(b, 25)
	box:SetPoint("RIGHT", -8, 0)
	box:Set(ns.db.opts[key])
	b.label = l
	b:SetScript("OnShow", function() box:Set(ns.db.opts[key]) end)
	b:SetScript("OnClick", function()
		ns.db.opts[key] = not ns.db.opts[key]
		box:Set(ns.db.opts[key])
		ns.Sound("tap")
		if fn then fn(ns.db.opts[key]) end
	end)
	return b
end
---------------------------------------------------------------- Einstellungen
local function buildSettings()
	local s = sheet(536, "Einstellungen")
	local p = s.p
	local o = ns.db.opts
	local tabs = {}
	for i = 1, 5 do
		tabs[i] = UI.Frame(p, W, 430)
		tabs[i]:SetPoint("TOP", 0, -92)
		tabs[i]:Hide()
	end
	local seg = UI.Segment(p, W - 28, 32, { "Look", "Töne", "Kontakt", "Gold", "Mehr" }, function(i) for k, t in ipairs(tabs) do t:SetShown(k == i) end end)
	seg:SetPoint("TOP", 0, -52)
	seg:Select(1, true)
	tabs[1]:Show()

	local gap = 44
	local function drop(p, i, label, items, get, set, keep)
		local d = UI.Dropdown(p, W - 28, 40, label, items, get, set, keep)
		d:SetPoint("TOP", 0, -2 - (i - 1) * gap)
		return d
	end
	local function percent(from, to, step)
		local l = {}
		for v = from, to, step do l[#l + 1] = { id = v, text = v .. "%" } end
		return l
	end

	-- Look
	local t = tabs[1]
	local styles, bgs = {}, {}
	for i, st in ipairs(ns.STYLES) do styles[i] = { id = st.id, text = st.name, draw = function(x) ns.SetHead(x, st) x:SetSize(28, 28) end } end
	for i, b in ipairs(ns.BGS) do bgs[i] = { id = b[1], text = b[2], draw = function(x) x:SetSize(14, 28) ns.SetBackground(x, b[1]) end } end
	local sd = drop(t, 1, "Style", styles, function() return o.style end, function(id)
		o.style = id
		UI.Restyle()
		ns.Sound("notify")
	end)
	UI.MarkStyle = function() sd:Refresh() end
	drop(t, 2, "Hintergrund", bgs, function() return o.bg end, function(id) o.bg = id UI.ApplyBackground() end)
	drop(t, 3, "Hintergrund abdunkeln", percent(0, 85, 5), function() return math.floor(o.dim * 20 + 0.5) * 5 end, function(v) o.dim = v / 100 UI.ApplyBackground() end)
	drop(t, 4, "Handygröße", percent(60, 130, 5), function() return math.floor(o.scale * 20 + 0.5) * 5 end, function(v) UI.SetScale(v / 100) end)
	local d1 = switch(t, -2 - 4 * gap, "dragonFrame", "Gemalter Rahmen", "Aus: schlichte schmale Kante", function() UI.ApplyFrame() end)
	local d2 = switch(t, -2 - 4 * gap - 46, "fx", "Funken und Feuer", "Drachen spucken Feuer beim Öffnen", function() UI.ApplyEffects() end)
	switch(t, -2 - 4 * gap - 92, "dragons", "Drachenschach", "Drachen und Welpen als Schachfiguren", function() ns.Fire("PIECES") end)
	-- nicht jeder Style hat einen gemalten Rahmen und Funken
	UI.OnStyle(function(st)
		for b, can in pairs({ [d1] = not st.flat and (not st.plain or st.art ~= nil), [d2] = st.n > 0 }) do
			if can then b:Enable() else b:Disable() end
			b:SetAlpha(can and 1 or 0.4)
		end
	end)
	local note = UI.Text(t, 11, "Abdunkeln wirkt nur bei anderen Hintergründen,\nnicht beim Bild vom Style.", UI.hex("c9b48c")) note:SetPoint("TOP", 0, -2 - 4 * gap - 146)

	-- Töne
	t = tabs[2]
	gap = 42
	drop(t, 1, "Lautstärke", { { id = 0, text = "Stumm" }, { id = 1, text = "Leise" }, { id = 2, text = "Normal" }, { id = 3, text = "Laut" } }, function() return o.vol end, function(v) o.vol = v ns.Sound("msg") end)
	local tones = {}
	for i, x in ipairs(ns.SOUNDS) do tones[i] = { id = x[1], text = x[2] } end
	for i, e in ipairs(ns.EVENTS) do
		drop(t, i + 1, e[2], tones, function() return o.snd[e[1]] or "style" end, function(id)
			o.snd[e[1]] = id
			ns.Sound(({ move = "place", ui = "tap" })[e[1]] or e[1])
		end, true)
	end

	-- Kontakt: Anrufe, Gruppensuche, Wochenliste
	t = tabs[3]
	gap = 44
	local WHO = { { id = "both", text = "Gilde und Freunde" }, { id = "guild", text = "Nur Gilde" }, { id = "friends", text = "Nur Freunde" }, { id = "none", text = "Niemand" } }
	local rest = { { id = -1, text = "Aus" } }
	for i, q in ipairs(ns.QUIET) do rest[i + 1] = { id = q[1], text = q[1] == 0 and "An, bis ich es ausschalte" or q[2] } end
	local qd
	local page = t
	qd = drop(t, 1, "Nicht stören", function()
		-- läuft gerade eine Zeit, steht das Ende dabei
		local l = { unpack(rest) }
		if o.status == "dnd" and o.dndUntil then l[#l + 1] = { id = -2, text = "Bis " .. date("%H:%M", o.dndUntil) .. " Uhr" } end
		return l
	end, function() return o.status ~= "dnd" and -1 or o.dndUntil and -2 or 0 end, function(v) if v == -1 then if o.status == "dnd" then ns.SetStatus("on") end elseif v >= 0 then ns.Quiet(v) end end)
	ns.On("PLAYERS", function() if page:IsVisible() then qd:Refresh() end end)
	drop(t, 2, "Anrufe von", { { id = "all", text = "Gilde und Freunden" }, { id = "friends", text = "Nur Freunden" }, { id = "none", text = "Niemandem" } }, function() return o.calls end, function(v) o.calls = v end)
	drop(t, 3, "Gruppensuchen von", { { id = "both", text = "Gilde und Freunden" }, { id = "guild", text = "Nur Gilde" }, { id = "friends", text = "Nur Freunden" }, { id = "none", text = "Niemandem" } },
		function() return o.lfgShow end, function(v) o.lfgShow = v ns.Fire("SEARCH") end)
	drop(t, 4, "Dein Wochenstand", WHO, function() return o.weekShare end, function(v) if o.weekShare ~= v then o.weekShare = v ns.WeekPrivacy() end end)
	switch(t, -2 - 4 * gap, "weekRemind", "An die Wochenquest erinnern", "Am Abend vor dem Reset, wenn sie offen ist", function() ns.Fire("WEEK") end)
	switch(t, -2 - 4 * gap - 46, "strangers", "Anfragen von Fremden", "Freundschaftsanfragen von außerhalb der Gilde")
	switch(t, -2 - 4 * gap - 92, "askQuiet", "Nach dem Ablehnen fragen", "Ob du eine Weile Ruhe haben möchtest")
	switch(t, -2 - 4 * gap - 138, "guildRounds", "Einladungen zu Gildenrunden", "Spiele mit der Gilde ohne Gruppe, nur zum Spaß")
	local info = UI.Text(t, 11, "Wer eine Absage bekommt, ist 5 Minuten gesperrt,\nbeim zweiten Mal 30. Bei Anrufen ist es ähnlich.\nStumm schalten oder blockieren:\nim Chat oben auf das Bild tippen.", UI.hex("e8d8b8"))
	info:SetWordWrap(true)
	info:SetPoint("TOP", 0, -376)

	-- Gold
	t = tabs[4]
	switch(t, -2, "goldOn", "Goldspiele erlauben", "Aus: niemand kann dich um Gold fordern")
	local caps = {}
	for i, v in ipairs({ 10, 25, 50, 100, 250, 500, 1000, 5000 }) do caps[i] = { id = v, text = v .. " Gold" } end
	drop(t, 2, "Höchsteinsatz", caps, function() return o.goldMax end, function(v) o.goldMax = v end):SetPoint("TOP", 0, -48)
	local tab = UI.Button(t, W - 28, 38, "Deckel ansehen", "gold", nil, function() UI.GoKey("deckel") end, 13)
	tab:SetPoint("TOP", 0, -96)
	local gt = UI.Text(t, 11, "Einladungen über dem Höchsteinsatz werden von\nselbst abgelehnt.\n\nDas Addon zählt nur mit, wer wem wie viel schuldet.\nGold wechselt erst, wenn ihr handelt.\n\nAllein ausprobieren: /handy goldtest", UI.hex("e8d8b8"))
	gt:SetWordWrap(true)
	gt:SetPoint("TOP", 0, -148)

	-- Mehr
	t = tabs[5]
	switch(t, -2, "minimap", "Knopf an der Minimap", nil, function(on) UI.mini:SetShown(on) end)
	switch(t, -42, "bubble", "Schwebeknopf", "Frei verschiebbar auf dem Bildschirm", function(on) UI.Bubble(on) end)
	switch(t, -88, "combatHide", "Im Kampf einklappen", "Aus: Handy bleibt im Kampf offen")
	local ad = UI.Button(t, W - 28, 38, "In der Gilde empfehlen", "glass", nil, function() ns.InviteGuildChat() ns.Fire("NOTICE", "Deine Gilde weiß jetzt Bescheid.") end, 13)
	ad:SetPoint("TOP", 0, -142)
	local intro = UI.Button(t, W - 28, 38, "Einführung ansehen", "gold", nil, function() ns.OpenWelcome() end, 13)
	intro:SetPoint("TOP", 0, -186)
	local help = UI.Text(t, 11, "Eigene Hintergrundbilder kommen in den Ordner\nInterface \\ AddOns \\ Stammtisch_Bilder\n\nbild1.jpg bis bild10.jpg, 512 x 1024 Punkte\n\nZum Zuschneiden liegt dort die Seite\nZuschneiden.html. Danach WoW neu starten.", UI.hex("e8d8b8"))
	help:SetWordWrap(true)
	help:SetPoint("TOP", 0, -240)
	local ver = UI.Text(t, 10, "Stammtisch " .. ns.VERSION, UI.hex("a08a60")) ver:SetPoint("BOTTOM", 0, 14)
	function UI.OpenSettings() s:Open() end
end

---------------------------------------------------------------- Profilbilder
local function buildPics()
	local s = sheet(500, "Dein Profilbild")
	local list = ns.PicList()
	local rows = {}
	for i = 1, math.ceil((#list + 1) / 5) do
		rows[i] = {}
		for k = 1, 5 do rows[i][k] = (i == 1 and k == 1) and 0 or list[(i - 1) * 5 + k - 1] end
	end
	local sc
	local function pick(n) ns.db.opts.pic = n ns.SetStatus() sc:Data(rows) end
	sc = UI.Scroller(s.p, 60, 7 * 53, 53, function(parent)
		local r = UI.Frame(parent, W - 28, 50)
		r.c = {}
		for k = 1, 5 do
			local b = UI.Frame(r, 46, 46, "Button")
			b:SetPoint("LEFT", (k - 1) * 52, 0)
			b.ground = "dark"
			b.glow = UI.Tex(b, "glow", "BACKGROUND", 0, C.gold, 1) b.glow:SetSize(76, 76) b.glow:SetPoint("CENTER")
			b.fill = UI.Tex(b, nil, "BORDER", 0, 0.12, 0.09, 0.07) b.fill:SetPoint("TOPLEFT", 4, -4) b.fill:SetPoint("BOTTOMRIGHT", -4, 4)
			b.t = UI.Tex(b, "on_kopf", "ARTWORK") b.t:SetPoint("TOPLEFT", 4, -4) b.t:SetPoint("BOTTOMRIGHT", -4, 4)
			b.edge = UI.STex(b, "iconframe", "OVERLAY") b.edge:SetAllPoints()
			UI.Round(b, b.fill, "nd_maske") UI.Round(b, b.t, "nd_maske")
			b.l = UI.Text(b, 20, "", C.white, UI.DISPLAY) b.l:SetPoint("CENTER")
			b:SetScript("OnClick", function() ns.Sound("tap") pick(b.n) end)
			r.c[k] = b
		end
		return r
	end, function(r, d)
		for k = 1, 5 do
			local b, n = r.c[k], d[k]
			b:SetShown(n ~= nil)
			if n then
				b.n = n
				local path, game = ns.PicPath(n)
				b.t:SetShown(path ~= nil)
				if path then b.t:SetTexture(path) if game then b.t:SetTexCoord(0.07, 0.93, 0.07, 0.93) else b.t:SetTexCoord(0, 1, 0, 1) end end
				b.l:SetText(n == 0 and ns.me:match("^[%z\1-\127\194-\244][\128-\191]*") or "")
				b.glow:SetShown(ns.db.opts.pic == n)
			end
		end
	end)
	sc:Data(rows)
	local hint = UI.Text(s.p, 10.5, "Gilde und Freunde sehen dein Bild. Mausrad zum Blättern.", UI.hex("c9b48c"))
	hint:SetPoint("BOTTOM", 0, 16)
	function UI.OpenPics() sc:Data(rows) s:Open() end
end

---------------------------------------------------------------- Freund hinzufügen
local function buildAdd()
	local s = sheet(330, "Freund hinzufügen")
	local p = s.p
	local mine = UI.Text(p, 12, "Deine Nummer: " .. ns.Number(ns.me), C.gold) mine:SetPoint("TOP", 0, -54)
	local function field(y, label, hint)
		local l = UI.Text(p, 11, label, UI.hex("e8d8b8"), UI.TEXT, "LEFT") l:SetPoint("TOPLEFT", 22, y)
		local f = UI.Frame(p, W - 40, 34) f:SetPoint("TOP", 0, y - 16)
		UI.Slice(f, 9, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2", 0.36)
		local e = UI.Edit(f, W - 64, 26, 14, hint, 60) e:SetPoint("LEFT", 12, 0)
		return e
	end
	local nr = field(-80, "Nummer deines Freundes", "123-456-789")
	local name = field(-138, "Charaktername (nur bei anderer Gilde nötig)", "Vorname Nachname")
	local msg = UI.Text(p, 11, "", UI.hex("ffb08a")) msg:SetWordWrap(true) msg:SetWidth(W - 44) msg:SetPoint("TOP", 0, -196)
	local function send()
		local ok = ns.AddFriend(nr:GetText(), name:GetText())
		if ok == true then
			nr:SetText("") name:SetText("") msg:SetText("")
			nr:ClearFocus() name:ClearFocus()
			s:Close()
			ns.Fire("NOTICE", "Anfrage verschickt.")
		else msg:SetText(ok) end
	end
	nr:SetScript("OnEnterPressed", send) name:SetScript("OnEnterPressed", send)
	local go = UI.Button(p, W - 40, 40, "Anfrage schicken", "gold", nil, send, 14) go:SetPoint("TOP", 0, -230)
	local tar = UI.Button(p, W - 40, 34, "Ausgewähltes Ziel übernehmen", "glass", nil, function()
		if not UnitExists("target") or not UnitIsPlayer("target") then msg:SetText("Klick zuerst im Spiel einen Spieler an.") return end
		local a, b = UnitName("target")
		if ns.Secret(a, b) then msg:SetText("Gerade nicht lesbar, versuch es außerhalb des Kampfes.") return end
		if ns.forever and b and b ~= "" and not a:find("[%s%-]") then a = a .. " " .. b elseif b and b ~= "" then a = a .. "-" .. b end
		a = ns.Full(a)
		name:SetText(a) nr:SetText(ns.Number(a)) msg:SetText("")
	end, 12)
	tar:SetPoint("TOP", 0, -278)
	function UI.OpenAdd() msg:SetText("") s:Open() end
end

---------------------------------------------------------------- Kontaktkarte
local function buildCard()
	local s = sheet(330, "")
	local p = s.p
	local av = UI.Avatar(p, 64) av:SetPoint("TOPLEFT", 20, -52)
	local num = UI.Text(p, 14, "", C.gold, UI.TEXT, "LEFT") num:SetPoint("TOPLEFT", 98, -58)
	local st = UI.Text(p, 11.5, "", C.white, UI.TEXT, "LEFT") st:SetPoint("TOPLEFT", 98, -80) st:SetWidth(170)
	local tot = UI.Text(p, 11.5, "", UI.hex("e8d8b8"), UI.TEXT, "LEFT") tot:SetPoint("TOPLEFT", 98, -98)
	local who
	local refresh
	local fr = UI.Button(p, W - 36, 38, "", "gold", nil, function()
		if ns.IsFriend(who) then ns.RemoveFriend(who) s:Close() return end
		local ok = ns.AddFriend(ns.Number(who), who)
		ns.Fire("NOTICE", ok == true and "Anfrage verschickt." or ok)
		refresh()
	end, 13)
	fr:SetPoint("TOP", 0, -132)
	local call = UI.Button(p, W - 36, 38, "Anrufen und einladen", "green", "phone", function() s:Close() UI.OpenReasons(who) end, 13)
	call:SetPoint("TOP", 0, -176)
	local mute = UI.Button(p, (W - 44) / 2, 38, "", "glass", nil, function() ns.Toggle("mute", who) refresh() end, 12)
	mute:SetPoint("TOPLEFT", 18, -220)
	local block = UI.Button(p, (W - 44) / 2, 38, "", "red", nil, function()
		if ns.Toggle("block", who) then ns.Fire("NOTICE", ns.Short(who) .. " kann dich nicht mehr erreichen.") end
		refresh()
	end, 12)
	block:SetPoint("TOPRIGHT", -18, -220)
	refresh = function()
		s.title:SetText(ns.Long(who)) UI.Fit(s.title, W - 76, 16, UI.DISPLAY)
		local pl, f = ns.players[who], ns.Mine().friends[who]
		av:Set(who, pl and pl.class or f and f.c or ns.roster[who] and ns.roster[who].class)
		num:SetText("Nr. " .. ns.Number(who))
		local z = ns.StatusOf(who)
		st:SetText((z and ns.StatusInfo(z).name or "Offline") .. (ns.IsMember(who) and ", deine Gilde" or ", andere Gilde"))
		local e = ns.Deckel.Get(who)
		tot:SetText((ns.IsMember(who) and ns.Total(who) .. " Punkte" or "") .. (e and e.void > 0 and (ns.IsMember(who) and ", " or "") .. UI.VoidText(e.void) or "")) UI.Fit(tot, W - 112, 11.5)
		fr:Text(ns.IsFriend(who) and "Freund entfernen" or f and f.state == "out" and "Anfrage läuft ..." or "Als Freund hinzufügen")
		mute:Text(ns.Mine().mute[who] and "Ton an" or "Stumm")
		block:Text(ns.Mine().block[who] and "Freigeben" or "Blockieren")
		call:Enable2(z ~= nil and ns.CanTalk(who))
	end
	function UI.OpenCard(name) who = name refresh() s:Open() end
	ns.On("FRIENDS", function() if s:IsShown() then refresh() end end)
end

---------------------------------------------------------------- Minimap-Knopf
function UI.BuildMinimap()
	local b = CreateFrame("Button", "StammtischMinimapButton", Minimap)
	b:SetSize(33, 33)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(Minimap:GetFrameLevel() + 8)
	local t = UI.Icon(b, 33) t:SetPoint("CENTER")
	UI.OnStyle(function(s) ns.SetHead(t.t, s) end)
	b.badge = UI.Dot(b, 17, 10) b.badge:SetPoint("TOPRIGHT", 4, 4)
	local count = b.badge.count
	b.badge:Hide()
	b.count = count
	local function place()
		local a = math.rad(ns.db.opts.mmAngle)
		local r = Minimap:GetWidth() / 2 + 6
		b:ClearAllPoints()
		b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
	end
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function()
		b:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local x, y = GetCursorPosition()
			local s = Minimap:GetEffectiveScale()
			ns.db.opts.mmAngle = math.deg(math.atan2(y / s - my, x / s - mx))
			place()
		end)
	end)
	b:SetScript("OnDragStop", function() b:SetScript("OnUpdate", nil) end)
	b:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then ns.OpenPhone() UI.OpenSettings() else ns.TogglePhone() end
	end)
	b:SetScript("OnEnter", function()
		GameTooltip:SetOwner(b, "ANCHOR_LEFT")
		GameTooltip:AddLine("Stammtisch")
		GameTooltip:AddLine("Linksklick: Handy auf und zu", 1, 1, 1)
		GameTooltip:AddLine("Rechtsklick: Einstellungen", 1, 1, 1)
		GameTooltip:AddLine("Ziehen: verschieben", 1, 1, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	place()
	b:SetShown(ns.db.opts.minimap)
	UI.mini = b
end

function UI.BuildMore()
	buildSettings()
	buildPics()
	buildAdd()
	buildCard()
	ns.On("FRIENDS", function() UI.Badges() end)
	UI.Sheet = sheet
end
