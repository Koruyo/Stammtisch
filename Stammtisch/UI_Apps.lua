-- Stammtisch – UI_Apps: Startseite mit den Apps, Gruppensuche, Wochenliste
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W, H = UI.W, UI.H
local SAND, DIM = UI.hex("e8d8b8"), UI.hex("c9b48c")

local function span(s) -- Dauer in kurzen Worten
	if s >= 86400 then local d = math.floor(s / 86400) return d .. (d == 1 and " Tag " or " Tage ") .. math.floor(s % 86400 / 3600) .. " Std" end
	if s >= 3600 then return math.floor(s / 3600) .. " Std " .. math.floor(s % 3600 / 60) .. " Min" end
	return math.max(1, math.ceil(s / 60)) .. " Min"
end

---------------------------------------------------------------- Startseite
local function buildHome()
	local page = UI.NewPage("apps", "Apps")
	local TW, TH = 124, 101
	local tiles = {}
	local APPS = {
		{ "hub", "Spiele", function() UI.GoKey("hub") end }, { "party", "Gruppenspiele", function() UI.GoKey("party") end }, { "group", "Gruppensuche", function() UI.GoKey("group") end },
		{ "week", "Wochenliste", function() UI.GoKey("week") end }, { "guild", "Gildenchat", function() UI.GoKey("chat") UI.OpenChat(ns.ROOM) end },
		{ "rank", "Bestenliste", function() UI.GoKey("rank") end }, { "gear", "Einstellungen", function() UI.OpenSettings() end }, { "style", "Style", function() ns.OpenWelcome(2) end },
	}
	local faces = {}
	for i, a in ipairs(APPS) do
		local b = UI.Frame(page, TW, TH, "Button")
		b:SetPoint("TOPLEFT", 16 + ((i - 1) % 2) * (TW + 8), -61 - math.floor((i - 1) / 2) * (TH + 6))
		local face = UI.Frame(b, TW, TH)
		face:SetPoint("TOP")
		UI.Slice(face, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
		local glow = UI.Tex(face, "glow", "BORDER", 0, C.white, 0.35)
		glow:SetBlendMode("ADD")
		glow:SetSize(98, 94)
		glow:SetPoint("CENTER", 0, 17)
		UI.OnStyle(function(s) glow:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], 0.42) end)
		local ic = UI.Icon(face, 44, a[1] ~= "style" and a[1] or nil)
		ic:SetPoint("CENTER", 0, 17)
		if a[1] == "style" then UI.OnStyle(function(s) ns.SetHead(ic.t, s) end) end
		faces[i] = face
		local n = UI.Text(face, 13, a[2], C.white, UI.DISPLAY)
		UI.Fit(n, TW - 14, 13, UI.DISPLAY)
		n:SetPoint("CENTER", face, "BOTTOM", 0, 27)
		b.sub = UI.Text(face, 11, "", DIM)
		b.sub:SetPoint("CENTER", face, "BOTTOM", 0, 12)
		b.dot = UI.Dot(face, 17)
		b.dot:SetPoint("CENTER", ic, "TOPRIGHT", -2, -2)
		b.dot:Hide()
		-- Rahmen und Bild wachsen gemeinsam, die Bildkante hängt an der Größe des Rahmens
		local function zoom(v) ic:SetSize(44 * v, 44 * v) end
		b:SetScript("OnEnter", function() UI.Tween("app" .. i, 0.2, 1, 1.1, zoom, "back") end)
		b:SetScript("OnLeave", function() UI.Tween("app" .. i, 0.2, 1.1, 1, zoom) face:SetPoint("TOP", 0, 0) end)
		b:SetScript("OnMouseDown", function() face:SetPoint("TOP", 0, -3) end)
		b:SetScript("OnMouseUp", function() face:SetPoint("TOP", 0, 0) end)
		b:SetScript("OnClick", function() ns.Sound("tap") a[3]() end)
		UI.Glint(b, face, function(x, y) ic:SetPoint("CENTER", x, 17 + y) end)
		function b:Info(text, hot, dot)
			b.sub:SetText(text)
			UI.Fit(b.sub, TW - 14, 11)
			local c = hot and C.gold or DIM
			b.sub:SetTextColor(c[1], c[2], c[3], 1)
			b.dot:SetShown(dot and true or false)
		end
		tiles[a[1]] = b
	end
	local function refresh()
		local turn, run = 0, 0
		for _, g in ipairs(ns.GAMES) do
			if ns.matches[g] then run = run + 1 end
			if UI.NeedsMe(g) then turn = turn + 1 end
		end
		tiles.hub:Info(turn > 0 and "Du bist dran" or run == 1 and "1 Spiel läuft" or run > 0 and run .. " Spiele laufen" or #ns.GAMES .. " Spiele", turn > 0, turn > 0)
		local wait, n = 0, #ns.SearchList()
		for _, a in ipairs(ns.Applicants()) do if a.st == "wait" then wait = wait + 1 end end
		tiles.group:Info(wait > 0 and (wait == 1 and "1 möchte mit" or wait .. " möchten mit") or ns.search and "Deine Suche läuft" or n == 1 and "1 Gruppe sucht" or n > 0 and n .. " Gruppen suchen" or "Gerade keine Suche",
			wait > 0 or n > 0 or ns.search, wait > 0 or ns.NewSearches() > 0)
		local w, got = ns.week, 0
		for i = 1, 3 do if w.b[i] then got = got + 1 end end
		local low = w.lvl and w.lvl < ns.WEEK_LEVEL
		tiles.week:Info(low and "Ab Stufe 60" or w.st == 2 and "Geschafft!" or w.st == 1 and (got == 3 and "Jetzt abgeben" or got .. " von 3") or "Noch offen", w.st > 0, ns.WeekDue())
		local room = ns.guildKey and ns.Chat(ns.ROOM).unread or 0
		tiles.guild:Info(not ns.guildKey and "Keine Gilde" or room > 0 and room .. " neu" or "Nichts Neues", room > 0, room > 0)
		local rank
		for _, e in ipairs(ns.Ranking("all")) do if ns.IsMe(e.name) then rank = e.rank end end
		tiles.rank:Info(rank and "Du bist Platz " .. rank or "Noch ohne Platz", rank == 1)
		local P = ns.P
		local r, inv = P.round, P.OpenInvites()
		tiles.party:Info(inv > 0 and not r and "Einladung!" or r and (P.NeedsMe() and "Du bist dran" or r.state == "over" and "Ergebnis" or r.state == "play" and "Runde läuft" or "Lobby offen") or "2 bis 20 Spieler", r ~= nil or inv > 0, inv > 0 and not r or P.NeedsMe())
		tiles.gear:Info("Look, Töne, Kontakt")
		tiles.style:Info(ns.Style().name)
	end
	UI.OnStyle(function(s) tiles.style:Info(s.name) end)
	function page:OnOpen() refresh() UI.PopIn("apps", faces) end
	ns.P.On("ROUND", function() if page:IsVisible() then refresh() end end)
	local function maybe() if page:IsVisible() then refresh() end end
	for _, s in ipairs({ "MATCH", "SEARCH", "WEEK", "UNREAD", "RECORDS", "GUILD" }) do ns.On(s, maybe) end
	page:SetScript("OnShow", function() refresh() end)
end

---------------------------------------------------------------- Gruppensuche
-- Rolle als kleines Symbol mit Anzahl
local function roleTag(parent, role, size)
	local f = UI.Frame(parent, size + 18, size)
	f.ic = UI.Icon(f, size, role.icon) f.ic:SetPoint("LEFT")
	f.n = UI.Text(f, 13, "", C.white, UI.TEXT, "LEFT") f.n:SetPoint("LEFT", size + 4, 0)
	function f:Count(n) f.n:SetText(n) f:SetAlpha(n > 0 and 1 or 0.3) end
	return f
end

local askRole
local function openRoles(s)
	if not askRole then
		local sh = UI.Sheet(262, "")
		askRole = { sheet = sh, b = {} }
		askRole.t = UI.Text(sh.p, 12, "", SAND) askRole.t:SetPoint("TOP", 0, -52)
		for i, r in ipairs(ns.ROLES) do
			local b = UI.Button(sh.p, W - 36, 44, r.name, "gold", nil, function()
				sh:Close()
				ns.JoinSearch(askRole.who, r.id)
				ns.Fire("NOTICE", ns.Short(askRole.who) .. " weiß jetzt, dass du mitkommst.")
			end, 14)
			b:SetPoint("TOP", 0, -78 - (i - 1) * 52)
			local ic = UI.Icon(b, 28, r.icon) ic:SetPoint("LEFT", 16, 0)
			askRole.b[i] = b
		end
	end
	askRole.who = s.from
	askRole.sheet.title:SetText("Als was kommst du mit?") UI.Fit(askRole.sheet.title, W - 76, 16, UI.DISPLAY)
	askRole.t:SetText(ns.Short(s.from) .. ": " .. ns.SearchTitle(s)) UI.Fit(askRole.t, W - 40, 12)
	for i, b in ipairs(askRole.b) do b:Enable2(s.need[i] > 0) end
	askRole.sheet:Open()
end

local function classOf(name)
	local p, f, r = ns.players[name], ns.Mine().friends[name], ns.roster[name]
	return p and p.class ~= "?" and p.class or f and f.c or r and r.class
end

local function buildGroup()
	local page = UI.NewPage("group", "Gruppensuche")
	local tab = {}
	local seg
	for i = 1, 2 do
		tab[i] = UI.Frame(page, W, 410)
		tab[i]:SetPoint("TOP", 0, -92)
		tab[i]:SetShown(i == 1)
	end
	local refresh
	seg = UI.Segment(page, W - 32, 32, { "Mitgehen", "Selbst suchen" }, function(i) tab[1]:SetShown(i == 1) tab[2]:SetShown(i == 2) refresh() end)
	seg:SetPoint("TOP", 0, -56)
	seg:Select(1, true)
	local function pick(i) seg:Select(i, true) tab[1]:SetShown(i == 1) tab[2]:SetShown(i == 2) end

	-- Seite 1: wer sucht gerade?
	local list = UI.Scroller(tab[1], 4, 4 * 98, 98, function(parent)
		local r = UI.Frame(parent, W - 32, 92)
		UI.Slice(r, 11, C.black, 0.24)
		r.av = UI.Avatar(r, 34) r.av:SetPoint("TOPLEFT", 9, -9)
		r.title = UI.Text(r, 13, "", C.gold, UI.DISPLAY, "LEFT") r.title:SetPoint("TOPLEFT", 52, -8)
		r.sub = UI.Text(r, 11, "", DIM, UI.TEXT, "LEFT") r.sub:SetPoint("TOPLEFT", 52, -27)
		r.note = UI.Text(r, 12, "", C.white, UI.TEXT, "LEFT") r.note:SetPoint("LEFT", r, "TOPLEFT", 11, -52)
		r.role = {}
		for i, d in ipairs(ns.ROLES) do r.role[i] = roleTag(r, d, 20) r.role[i]:SetPoint("BOTTOMLEFT", 10 + (i - 1) * 42, 7) end
		r.state = UI.Text(r, 11, "", C.green, UI.TEXT, "RIGHT") r.state:SetPoint("RIGHT", r, "BOTTOMRIGHT", -94, 18)
		r.go = UI.Button(r, 116, 30, "", "gold", nil, function()
			local s = ns.searches[r.from]
			if not s then return end
			if s.role then ns.LeaveSearch(r.from) else openRoles(s) end
		end, 11)
		r.go:SetPoint("BOTTOMRIGHT", -6, 3)
		return r
	end, function(r, s)
		r.from = s.from
		r.av:Set(s.from, classOf(s.from))
		r.title:SetText(ns.SearchTitle(s)) UI.Fit(r.title, 192, 13, UI.DISPLAY)
		r.sub:SetText(ns.Short(s.from) .. ", " .. (ns.IsFriend(s.from) and "dein Freund" or "deine Gilde") .. ", vor " .. span(math.max(60, ns.Now() - s.t))) UI.Fit(r.sub, 192, 11)
		r.note:SetText(s.note ~= "" and s.note or ns.KINDS[s.kind].name) UI.Fit(r.note, W - 56, 12, nil, 10)
		for i = 1, 3 do r.role[i]:Count(s.need[i]) end
		r.go:Text(s.answer == "ok" and "Eingeladen" or s.role and "Doch nicht" or "Ich komme mit")
		r.state:SetText("")
	end)
	local none = UI.Text(tab[1], 13, "Gerade sucht niemand eine Gruppe.\n\nTipp oben auf „Selbst suchen“,\ndann sehen es Gilde und Freunde.", C.white)
	none:SetWordWrap(true)
	none:SetPoint("TOP", 0, -130)
	local ornament = UI.STex(tab[1], "div", "ARTWORK") ornament:SetSize(222, 37) ornament:SetPoint("TOP", 0, -78)

	-- Seite 2a: neue Suche
	local form = UI.Frame(tab[2], W, 410) form:SetPoint("TOP")
	local pickd = { kind = 1, place = 2, need = { 1, 1, 2 } }
	local kinds = {}
	for i, k in ipairs(ns.KINDS) do kinds[i] = { id = i, text = k.name } end
	local dKind, dPlace, dTo
	local counters = {}
	local function showNeed() for i, c in ipairs(counters) do c:Show2() end end
	local function setKind(k, place)
		pickd.kind = k
		local l = ns.PlacesOf(k)
		pickd.place = place or l[1] or 0
		for i = 1, 3 do pickd.need[i] = ns.KINDS[k].need[i] end
		dKind:Refresh() dPlace:Refresh()
		dPlace:SetShown(#l > 0)
		showNeed()
	end
	dKind = UI.Dropdown(form, W - 32, 40, "Was?", kinds, function() return pickd.kind end, function(v) setKind(v) end)
	dKind:SetPoint("TOP", 0, -4)
	dPlace = UI.Dropdown(form, W - 32, 40, "Wo?", function()
		local l = {}
		for i, p in ipairs(ns.PlacesOf(pickd.kind)) do l[i] = { id = p, text = ns.PLACES[p] } end
		return l
	end, function() return pickd.place end, function(v) pickd.place = v end)
	dPlace:SetPoint("TOP", 0, -48)
	local want = UI.Text(form, 12, "Wer fehlt noch?", DIM) want:SetPoint("TOP", 0, -98)
	for i, d in ipairs(ns.ROLES) do
		local c = UI.Frame(form, 82, 96)
		c:SetPoint("TOP", (i - 2) * 87, -116)
		UI.Slice(c, 11, C.black, 0.3)
		local ic = UI.Icon(c, 34, d.icon) ic:SetPoint("TOP", 0, -8)
		local n = UI.Text(c, 11, d.name, C.white) n:SetPoint("CENTER", c, "TOP", 0, -51)
		local v = UI.Text(c, 17, "", C.gold, UI.DISPLAY) v:SetPoint("CENTER", c, "BOTTOM", 0, 20)
		local function step(q) pickd.need[i] = math.max(0, math.min(ns.KINDS[pickd.kind].max[i], pickd.need[i] + q)) c:Show2() end
		function c:Show2() v:SetText(pickd.need[i]) ic:SetAlpha(pickd.need[i] > 0 and 1 or 0.4) end
		local a = UI.Button(c, 25, 25, nil, "glass", "minus", function() step(-1) end) a:SetPoint("BOTTOMLEFT", 5, 8)
		local z = UI.Button(c, 25, 25, nil, "glass", "plus", function() step(1) end) z:SetPoint("BOTTOMRIGHT", -5, 8)
		counters[i] = c
	end
	local nf = UI.Frame(form, W - 32, 38) nf:SetPoint("TOP", 0, -220)
	UI.Slice(nf, 11, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
	local note = UI.Edit(nf, W - 60, 26, 13, "Notiz, zum Beispiel: ab 20 Uhr", 54) note:SetPoint("LEFT", 14, 0)
	note:SetScript("OnEnterPressed", function() note:ClearFocus() end)
	dTo = UI.Dropdown(form, W - 32, 40, "Wer soll es sehen?", { { id = "both", text = "Gilde und Freunde" }, { id = "guild", text = "Nur Gilde" }, { id = "friends", text = "Nur Freunde" } },
		function() return ns.db.opts.lfgTo end, function(v) ns.db.opts.lfgTo = v end)
	dTo:SetPoint("TOP", 0, -262)
	local start = UI.Button(form, W - 32, 48, "Suche starten", "gold", nil, function()
		note:ClearFocus()
		local why = ns.StartSearch(pickd.kind, pickd.place, pickd.need, note:GetText(), ns.db.opts.lfgTo)
		if why then ns.Fire("NOTICE", why) end
	end, 16)
	start:SetPoint("TOP", 0, -310)
	local hint = UI.Text(form, 11, "Bei den anderen klingelt nichts. Die Suche\nendet von selbst nach 30 Minuten.", DIM) hint:SetWordWrap(true) hint:SetPoint("TOP", 0, -366)

	-- Seite 2b: laufende eigene Suche mit allen, die mitmöchten
	local run = UI.Frame(tab[2], W, 410) run:SetPoint("TOP")
	local card = UI.Frame(run, W - 32, 96) card:SetPoint("TOP", 0, -4)
	UI.Slice(card, 11, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
	local ct = UI.Text(card, 15, "", C.gold, UI.DISPLAY) ct:SetPoint("TOP", 0, -11)
	local cs = UI.Text(card, 11, "", DIM) cs:SetPoint("TOP", 0, -33)
	local cr = {}
	for i, d in ipairs(ns.ROLES) do cr[i] = roleTag(card, d, 28) cr[i]:SetPoint("BOTTOM", (i - 2) * 66, 12) end
	local head = UI.Text(run, 12, "Möchten mit", DIM) head:SetPoint("TOP", 0, -108)
	local apps = UI.Scroller(run, 126, 4 * 54, 54, function(parent)
		local r = UI.Frame(parent, W - 32, 50)
		UI.Slice(r, 11, C.black, 0.24)
		r.av = UI.Avatar(r, 34) r.av:SetPoint("LEFT", 9, 0)
		r.name = UI.Text(r, 13, "", C.white, UI.TEXT, "LEFT") r.name:SetPoint("LEFT", 52, 8)
		r.role = UI.Text(r, 11, "", DIM, UI.TEXT, "LEFT") r.role:SetPoint("LEFT", 52, -9)
		r.yes = UI.Button(r, 36, 34, nil, "green", "check", function() ns.AcceptApplicant(r.who) end) r.yes:SetPoint("RIGHT", -48, 0)
		r.no = UI.Button(r, 36, 34, nil, "red", "close", function() ns.RefuseApplicant(r.who) end) r.no:SetPoint("RIGHT", -8, 0)
		return r
	end, function(r, a)
		r.who = a.name
		r.av:Set(a.name, a.class or classOf(a.name))
		r.name:SetText(ns.Long(a.name)) UI.Fit(r.name, 116, 13)
		local n = "?"
		for _, d in ipairs(ns.ROLES) do if d.id == a.role then n = d.name end end
		r.role:SetText(a.st == "asked" and n .. ", eingeladen" or n)
	end)
	local wait = UI.Text(run, 13, "Noch niemand. Sobald sich\njemand meldet, steht er hier.", C.white) wait:SetWordWrap(true) wait:SetPoint("TOP", 0, -190)
	local stop = UI.Button(run, W - 32, 44, "Suche beenden", "red", nil, function() ns.StopSearch() end, 15) stop:SetPoint("TOP", 0, -350)

	refresh = function()
		local l = ns.SearchList()
		list:Data(l)
		none:SetShown(#l == 0) ornament:SetShown(#l == 0)
		local s = ns.search
		form:SetShown(s == nil) run:SetShown(s ~= nil)
		if s then
			ct:SetText(ns.SearchTitle(s)) UI.Fit(ct, W - 60, 15, UI.DISPLAY)
			cs:SetText(({ both = "Gilde und Freunde", guild = "Nur Gilde", friends = "Nur Freunde" })[s.to] .. ", noch " .. span(ns.SEARCH_TIME - (ns.Now() - s.t)))
			for i = 1, 3 do cr[i]:Count(s.need[i]) end
			local a = ns.Applicants()
			apps:Data(a)
			wait:SetShown(#a == 0)
		end
		if tab[1]:IsVisible() and ns.NewSearches() > 0 then ns.SearchesSeen() end
	end
	setKind(1)
	function page:OnOpen()
		local waiting = #ns.Applicants() > 0
		if ns.search and (waiting or #ns.SearchList() == 0) then pick(2) elseif ns.NewSearches() > 0 then pick(1) end
		refresh()
	end
	local acc = 0
	page:SetScript("OnUpdate", function(_, dt) acc = acc + dt if acc > 20 then acc = 0 refresh() end end)
	ns.On("SEARCH", function() if page:IsVisible() then refresh() end end)
	-- Aus der Wochenliste: Formular fertig ausgefüllt öffnen
	function UI.PlanSearch(place)
		UI.GoKey("group")
		pick(2)
		if ns.search then ns.Fire("NOTICE", "Du suchst schon eine Gruppe.") else setKind(2, place) note:SetText("Wochenquest") end
		refresh()
	end
end

---------------------------------------------------------------- Wochenliste
local STATE = { [0] = "Noch offen", "Dabei", "Fertig" }
local function buildWeek()
	local page = UI.NewPage("week", "Wochenliste")
	local card = UI.Frame(page, W - 32, 144)
	card:SetPoint("TOP", 0, -58)
	UI.Slice(card, 11, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
	local ic = UI.Icon(card, 36, "gold") ic:SetPoint("TOPLEFT", 11, -10)
	local title = UI.Text(card, 13, "", C.gold, UI.DISPLAY, "LEFT") title:SetPoint("TOPLEFT", 55, -10)
	local sub = UI.Text(card, 11, "", DIM, UI.TEXT, "LEFT") sub:SetPoint("TOPLEFT", 55, -30)
	local goals = {}
	for i = 1, 3 do
		local g = UI.Frame(card, W - 54, 26)
		g:SetPoint("TOP", 0, -54 - (i - 1) * 28)
		g.box = UI.Check(g, 22) g.box:SetPoint("LEFT")
		g.t = UI.Text(g, 12, "", C.white, UI.TEXT, "LEFT") g.t:SetPoint("LEFT", 29, 6)
		g.b = UI.Text(g, 10, "", DIM, UI.TEXT, "LEFT") g.b:SetPoint("LEFT", 29, -7)
		goals[i] = g
	end
	local unknown = UI.Text(card, 12, "Welche Quest diese Woche läuft, weiß dein\nHandy, sobald du oder jemand anderes\nsie bei Pix Xizzix angenommen hat.", C.white)
	unknown:SetWordWrap(true)
	unknown:SetPoint("TOP", 0, -66)

	local kind = "guild"
	local refresh
	local seg = UI.Segment(page, W - 32, 32, { "Gilde", "Freunde" }, function(i) kind = i == 1 and "guild" or "friends" refresh() end)
	seg:SetPoint("TOP", 0, -207)
	seg:Select(1, true)
	local sum = UI.Text(page, 11.5, "", SAND) sum:SetPoint("TOP", 0, -245)

	local list = UI.Scroller(page, 264, 4 * 45, 45, function(parent)
		local r = UI.Frame(parent, W - 32, 41, "Button")
		local bg = UI.Slice(r, 11, C.black, 0.24)
		r.av = UI.Avatar(r, 29) r.av:SetPoint("LEFT", 8, 0)
		r.name = UI.Text(r, 13, "", C.white, UI.TEXT, "LEFT") r.name:SetPoint("LEFT", 45, 0)
		r.st = UI.Text(r, 11.5, "", C.white, UI.TEXT, "RIGHT") r.st:SetPoint("RIGHT", -12, 0)
		r.dots = {}
		for i = 1, 3 do
			local d = UI.Frame(r, 13, 13) d:SetPoint("RIGHT", -12 - (3 - i) * 17, 0)
			local a = UI.Tex(d, "round", "ARTWORK", 0, 0.05, 0.03, 0.02, 1) a:SetAllPoints()
			d.c = UI.Tex(d, "round", "ARTWORK", 1) d.c:SetPoint("TOPLEFT", 2, -2) d.c:SetPoint("BOTTOMRIGHT", -2, 2)
			r.dots[i] = d
		end
		r:SetScript("OnEnter", function() bg:Color(C.gold, 1) end)
		r:SetScript("OnLeave", function() bg:Color(C.black, 0.24) end)
		r:SetScript("OnClick", function() if r.who and not ns.IsMe(r.who) and ns.CanTalk(r.who) then ns.Sound("tap") UI.OpenChat(r.who) end end)
		return r
	end, function(r, e)
		r.who = e.name
		r.av:Set(e.name, e.class)
		r.av:Status((e.me and "on") or ns.StatusOf(e.name) or "off")
		local dots = not e.low and e.st == 1 and e.b ~= "111"
		for i = 1, 3 do
			r.dots[i]:SetShown(dots)
			local c = e.b:sub(i, i) == "1" and C.green or { 0.42, 0.36, 0.3 }
			r.dots[i].c:SetVertexColor(c[1], c[2], c[3], 1)
		end
		local c = e.low and DIM or e.st == 2 and C.green or e.st == 1 and C.gold or UI.hex("ff9d8f")
		r.st:SetText(dots and "" or e.low and "Stufe " .. e.lvl or e.st == 1 and "Nur noch abgeben" or STATE[e.st])
		r.st:SetTextColor(c[1], c[2], c[3], 1)
		r.name:SetText(e.me and "Du" or ns.Long(e.name))
		UI.Fit(r.name, (dots and 142 or 196 - r.st:GetStringWidth()), 13)
		r:SetAlpha(e.low and 0.65 or 1)
	end)
	local empty = UI.Text(page, 13, "", C.white) empty:SetWordWrap(true) empty:SetPoint("TOP", 0, -300)
	local find = UI.Button(page, W - 20, 44, "Gruppe suchen", "gold", nil, function()
		local cur, best = ns.WeekQuest(), ns.WeekNeed()
		UI.PlanSearch(cur > 0 and ns.WEEKLY[cur].goals[best or 1].place or nil)
	end, 13)
	find:SetPoint("TOP", 0, -452)

	refresh = function()
		local cur = ns.WeekQuest()
		local q, me = ns.WEEKLY[cur], ns.week
		title:SetText(q and q.name or "Wochenquest") UI.Fit(title, 188, 13, UI.DISPLAY)
		sub:SetText("Booty Bay, noch " .. span(ns.ResetIn())) UI.Fit(sub, 188, 11)
		unknown:SetShown(q == nil)
		for i, g in ipairs(goals) do
			g:SetShown(q ~= nil)
			if q then
				g.t:SetText(ns.PLACES[q.goals[i].place]) g.b:SetText(q.goals[i].boss)
				g.box:Set(me.q == cur and me.b[i])
			end
		end
		local l, n = ns.WeekList(kind)
		list:Data(l)
		sum:SetText(#l > 0 and n[2] .. " fertig, " .. n[1] .. " dabei, " .. n[0] .. " noch offen" or "")
		empty:SetText(kind == "guild" and (ns.guildKey and "Noch hat niemand etwas gemeldet." or "Du bist in keiner Gilde.") or "Hier stehen deine Freunde mit Addon,\nsobald sie diese Woche online waren.")
		empty:SetShown(#l == 0)
		local best, c = ns.WeekNeed()
		find:Text(best and c > 0 and (c == 1 and "1 braucht noch " or c .. " brauchen ") .. ns.PLACES[q.goals[best].place] or "Gruppe suchen")
		find:Enable2((me.lvl or 60) >= ns.WEEK_LEVEL)
	end
	function page:OnOpen() ns.CheckWeek() refresh() end
	local acc = 0
	page:SetScript("OnUpdate", function(_, dt) acc = acc + dt if acc > 30 then acc = 0 refresh() end end)
	ns.On("WEEK", function() if page:IsVisible() then refresh() end end)
	ns.On("PLAYERS", function() if page:IsVisible() then refresh() end end)
end

function UI.BuildApps()
	buildHome()
	buildGroup()
	buildWeek()
end
