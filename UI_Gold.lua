-- Stammtisch – UI_Gold: Einsatzzeile, Einladung um Gold, Deckel-Seite, Leiste unter dem Handelsfenster
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local SAND, DIM = UI.hex("e8d8b8"), UI.hex("c9b48c")
local GOLD = 10000
local PLUS, MINUS = { 0.45, 0.88, 0.52 }, { 1, 0.50, 0.44 }
local function tint(t, c) t:SetTextColor(c[1], c[2], c[3], 1) end

---------------------------------------------------------------- Zwei Zahlenfelder nebeneinander: Gold und Silber
local START = 10 -- Silber
local COIN = { gold = { "G", C.gold, 6 }, silver = { "S", UI.hex("cfd6de"), 2 } }
-- wg, ws: Breite der Felder, gap: Platz dazwischen. Get: Betrag in Silber, nil = nicht lesbar. typed: der Betrag hat sich geändert
function UI.MoneyEdit(parent, wg, ws, h, gap)
	gap = gap or 4
	local f = UI.Frame(parent, wg + gap + ws, h)
	local function field(k, w, x)
		local c = COIN[k]
		local b = UI.Frame(f, w, h) b:SetPoint("LEFT", x, 0)
		UI.Slice(b, 8, C.black, 0.42)
		local u = UI.Text(b, 11, c[1], c[2], UI.TEXT, "RIGHT") u:SetPoint("RIGHT", -6, 0)
		local e = UI.Edit(b, w - 19, h - 4, 13, "", c[3] + 1)
		e:SetPoint("LEFT", 2, 0)
		e:SetNumeric(true)
		e:SetMaxLetters(c[3])
		e:SetJustifyH("RIGHT")
		e:SetScript("OnEnterPressed", function() e:ClearFocus() end)
		e:HookScript("OnEditFocusGained", function() e:HighlightText() end)
		e.done = function() e:HighlightText(0, 0) e:SetText(string.format("%.0f", tonumber(e:GetText()) or 0)) end
		e.typed = function() if f.typed then f.typed() end end
		f[k] = e
		return b
	end
	f.gb, f.sb = field("gold", wg, 0), field("silver", ws, wg + gap)
	f.gold:SetScript("OnTabPressed", function() f.silver:SetFocus() end)
	f.silver:SetScript("OnTabPressed", function() f.gold:SetFocus() end)
	function f:Get()
		local function num(e) local t = e:GetText() return t == "" and 0 or t:match("^%d+$") and tonumber(t) end
		local g, s = num(f.gold), num(f.silver)
		return g and s and g * 100 + s or nil
	end
	function f:Put(v, quiet)
		f.gold:SetText(string.format("%.0f", math.floor(v / 100))) f.silver:SetText(string.format("%.0f", v % 100))
		if f.typed and not quiet then f.typed() end
	end
	function f:Leave() f.gold:ClearFocus() f.silver:ClearFocus() end
	return f
end

-- Einsatzzeile. Ist bei jedem Öffnen zuerst aus und steht auf 10 Silber, damit niemand aus Versehen um viel einlädt.
-- Get: Einsatz in Silber, nil = ohne Gold, false = angehakt, aber der Betrag ist nicht lesbar
function UI.StakeRow(parent, w)
	local r = UI.Frame(parent, w, 30, "Button")
	UI.Slice(r, 9, C.black, 0.3)
	local box = UI.Check(r, 22) box:SetPoint("LEFT", 7, 0)
	local l = UI.Text(r, 12, "Um Gold spielen", C.white, UI.TEXT, "LEFT") l:SetPoint("LEFT", 37, 0)
	local B, on = 22, false
	local room = w - 39 - 6 - 4 * (B + 2) -- was für die beiden Felder bleibt
	local wg = room - 42
	local f = UI.MoneyEdit(r, wg, room - wg, 24, 6 + 2 * (B + 2)) f:SetPoint("LEFT", 34 + B + 2, 0)
	r.gold, r.silver, r.step = f.gold, f.silver, { gold = {}, silver = {} }
	for k, b in pairs({ gold = f.gb, silver = f.sb }) do
		for d, icon in pairs({ [-1] = "minus", [1] = "plus" }) do
			local x = UI.Button(f, B, B, nil, "glass", icon, function() f:Leave() f:Put(ns.StakeStep(f:Get() or 0, k, d)) end)
			if d < 0 then x:SetPoint("RIGHT", b, "LEFT", -2, 0) else x:SetPoint("LEFT", b, "RIGHT", 2, 0) end
			r.step[k][d] = x
		end
	end
	local function paint()
		box:Set(on)
		l:SetShown(not on) f:SetShown(on)
		r:SetHitRectInsets(0, on and w - 33 or 0, 0, 0) -- neben einen Knopf geklickt soll nicht ausschalten
		local v = f:Get()
		local bad = on and not ns.ParseStake(v)
		for _, e in ipairs({ f.gold, f.silver }) do e:SetTextColor(1, bad and 0.38 or 1, bad and 0.32 or 1, 1) end
		for k, s in pairs(r.step) do for d, x in pairs(s) do x:Enable2(ns.StakeStep(v or 0, k, d) ~= (v or 0)) end end
		if r.changed then r.changed() end
	end
	function r:Get() if not on then return nil end return ns.ParseStake(f:Get()) or false end
	function r:Set(v) on = v and true or false paint() end
	function r:Put(v) f:Put(v) end
	function r:Off() on = false f:Leave() f:Put(START) end
	-- Get, dazu ein Hinweis, wenn der Betrag nicht lesbar ist
	function r:Ask()
		f:Leave()
		local v = r:Get()
		if v == false then ns.Fire("NOTICE", "Stell zuerst einen Einsatz ein, mindestens 1 Silber.") end
		return v
	end
	f.typed = paint
	r:SetScript("OnShow", function() r:Off() end)
	r:SetScript("OnClick", function() ns.Sound("tap") f:Leave() r:Set(not on) end)
	r:Off()
	return r
end

---------------------------------------------------------------- Einmal erklären, dass nur mitgezählt wird
local function needPhone() if not UI.PhoneShown() then ns.OpenPhone() end end
local told
function UI.GoldFirst(fn)
	if ns.db.opts.goldTold then fn() return end
	if not told then
		told = UI.Sheet(236, "Spielen um Gold")
		local t = UI.Text(told.p, 13, "Das Addon zählt nur mit. Gold wechselt erst, wenn ihr handelt.\n\nWas offen ist, steht auf dem Deckel und unter dem Handelsfenster.", C.white)
		t:SetWordWrap(true) t:SetWidth(W - 48) t:SetPoint("TOP", 0, -58)
		UI.Button(told.p, W - 36, 44, "Verstanden", "gold", nil, function()
			ns.db.opts.goldTold = true
			told:Close()
			told.fn()
		end, 16):SetPoint("BOTTOM", 0, 22)
	end
	told.fn = fn
	needPhone()
	told:Open()
end

---------------------------------------------------------------- Worte zum Deckel
-- „Thorgal schuldet dir 150 Gold", now: „jetzt" dazwischen
function UI.DebtText(name, v, now)
	now = now and " jetzt " or " "
	if v == 0 then return "Zwischen euch ist nichts offen." end
	if v > 0 then return ns.Short(name) .. " schuldet dir" .. now .. ns.GoldText(v) end
	return "Du schuldest " .. ns.Short(name) .. now .. ns.GoldText(v)
end
function UI.VoidText(n) return n == 1 and "1 Goldspiel ohne Ergebnis" or n .. " Goldspiele ohne Ergebnis" end
local function short(v) return v % GOLD == 0 and string.format("%.0f", math.abs(v) / GOLD) or ns.GoldText(v) end
-- für enge Stellen: ganze Beträge ausgeschrieben, krumme als „89 G 49 S 70 K"
local function brief(v)
	if v % GOLD == 0 then return ns.GoldText(v) end
	return (ns.GoldText(v):gsub("Gold", "G"):gsub("Silber", "S"):gsub("Kupfer", "K"))
end
-- beide Zahlen, wenn sie auseinandergehen
local function differText(name, b, o)
	if b * o < 0 then return b > 0 and "Ihr meint beide, ihr bekommt Gold" or "Ihr meint beide, ihr schuldet Gold" end
	return "Du: " .. short(b) .. ", " .. ns.Short(name) .. ": " .. short(o)
end
local function label(name) return ns.Short(name) .. (ns.IsTest(name) and " (Test)" or "") end
local function classOf(name, e)
	local p, r = ns.players[name], ns.roster[name]
	return p and p.class ~= "?" and p.class or e and e.c or r and r.class
end

---------------------------------------------------------------- Einladung um Gold: nie ohne Nachfrage annehmen
local ask
function UI.AskGold(inv)
	if not ask then
		ask = UI.Sheet(322, "Spielen um Gold")
		local p = ask.p
		ask.av = UI.Avatar(p, 54) ask.av:SetPoint("TOP", 0, -52)
		ask.who = UI.Text(p, 14, "", C.white) ask.who:SetPoint("TOP", 0, -114)
		ask.what = UI.Text(p, 21, "", C.gold, UI.DISPLAY) ask.what:SetPoint("TOP", 0, -135)
		ask.mode = UI.Text(p, 11.5, "", SAND) ask.mode:SetPoint("TOP", 0, -162)
		ask.debt = UI.Text(p, 11.5, "", C.white) ask.debt:SetPoint("TOP", 0, -181)
		ask.void = UI.Text(p, 11, "", DIM) ask.void:SetPoint("TOP", 0, -197)
		UI.Button(p, W - 36, 44, "Annehmen", "green", nil, function()
			local i = ask.inv
			UI.GoldFirst(function()
				if not ns.Accept(i.id, true) then return end
				ask:Close()
				if i.round then ns.OpenPhone("runde") elseif not ns.db.opts.bigGames then ns.OpenPhone(i.game) end
			end)
		end, 17):SetPoint("TOP", 0, -218)
		UI.Button(p, W - 36, 38, "Ablehnen", "red", nil, function() ask:Close() ns.Decline(ask.inv.id) end, 14):SetPoint("TOP", 0, -268)
		ns.On("INVITES", function() if ask:IsShown() and not ns.incoming[ask.inv.id] then ask:Close() end end)
	end
	local e = ns.Deckel.Get(inv.from)
	ask.inv = inv
	ask.av:Set(inv.from, inv.class)
	ask.who:SetText(ns.Short(inv.from) .. (inv.round and " lädt dich zur Runde ein" or inv.open and " sucht einen Gegner" or " fordert dich")) UI.Fit(ask.who, W - 40, 14)
	ask.what:SetText(ns.GameTitle(inv.game, inv.stake, inv.srv)) UI.Fit(ask.what, W - 30, 21, UI.DISPLAY)
	ask.mode:SetText(ns.ModeName(inv.game, inv.mode) .. (inv.risk and inv.risk > inv.stake and ", du verlierst höchstens " .. ns.StakeText(inv.risk) or "")) UI.Fit(ask.mode, W - 30, 11.5)
	ask.debt:SetText(e and e.b ~= 0 and UI.DebtText(inv.from, e.b) or "") UI.Fit(ask.debt, W - 40, 11.5)
	ask.void:SetText(e and e.void > 0 and UI.VoidText(e.void) or "")
	needPhone()
	ask:Open()
end
ns.On("ASKGOLD", function(inv) UI.AskGold(inv) end)

---------------------------------------------------------------- Deckel: alle mit offenem Betrag
local function buildPage()
	local page = UI.NewPage("deckel", "Deckel")
	local function sum(x, text, color)
		local f = UI.Frame(page, (W - 40) / 2, 56) f:SetPoint(x, x == "TOPLEFT" and 16 or -16, -62)
		UI.Slice(f, 11, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
		local l = UI.Text(f, 11, text, SAND) l:SetPoint("TOP", 0, -11)
		f.v = UI.Text(f, 18, "", C.white, UI.DISPLAY) f.v:SetPoint("BOTTOM", 0, 10)
		function f:Set(v) f.v:SetText(brief(v)) UI.Fit(f.v, (W - 40) / 2 - 14, 18, UI.DISPLAY) tint(f.v, v > 0 and color or C.white) end
		return f
	end
	local get, owe = sum("TOPLEFT", "Du bekommst", PLUS), sum("TOPRIGHT", "Du schuldest", MINUS)
	local none = UI.Text(page, 15, "Alles bezahlt.", C.white, UI.DISPLAY) none:SetPoint("TOP", 0, -210)
	local how = UI.Text(page, 11.5, "Spielt ihr um Gold, steht hier, wer wem wie viel\nschuldet. Bezahlt wird beim Handeln.", SAND) how:SetPoint("TOP", 0, -236)
	local list = UI.Scroller(page, 128, 7 * 53, 53, function(parent)
		local r = UI.Frame(parent, W - 32, 48, "Button")
		r.bg = UI.Slice(r, 10, C.black, 0.3)
		r.av = UI.Avatar(r, 36) r.av:SetPoint("LEFT", 8, 0)
		r.n = UI.Text(r, 13, "", C.white, UI.TEXT, "LEFT") r.n:SetPoint("TOPLEFT", 53, -9)
		r.s = UI.Text(r, 11, "", SAND, UI.TEXT, "LEFT") r.s:SetPoint("TOPLEFT", 53, -28)
		r.v = UI.Text(r, 14, "", C.white, UI.DISPLAY, "RIGHT") r.v:SetPoint("TOPRIGHT", -12, -9)
		r:SetScript("OnEnter", function() r.bg:Color(C.gold, 0.25) end)
		r:SetScript("OnLeave", function() r.bg:Color(C.black, 0.3) end)
		r:SetScript("OnClick", function() ns.Sound("tap") UI.OpenTab(r.name) end)
		return r
	end, function(r, d)
		r.name = d.name
		r.av:Set(d.name, classOf(d.name, { c = d.class }))
		r.v:SetText(brief(d.b)) UI.Fit(r.v, 104, 14, UI.DISPLAY) tint(r.v, d.b > 0 and PLUS or d.b < 0 and MINUS or C.white)
		r.n:SetText(label(d.name)) UI.Fit(r.n, W - 32 - 53 - 20 - r.v:GetStringWidth(), 13)
		r.s:SetText(d.o and differText(d.name, d.b, d.o) or d.b > 0 and "schuldet dir" or "du schuldest") UI.Fit(r.s, W - 32 - 66, 11)
		tint(r.s, d.o and C.gold or SAND)
	end)
	local function refresh()
		local l, a, b = ns.Deckel.List()
		get:Set(a) owe:Set(b)
		none:SetShown(#l == 0) how:SetShown(#l == 0)
		list:Data(l)
	end
	function page:OnOpen() refresh() ns.Deckel.CompareAll() end
	page:SetScript("OnShow", refresh)
	ns.On("DECKEL", function() if page:IsVisible() then refresh() end UI.Badges() end)
	refresh()
end
-- Wie viele Deckel offen sind und ob irgendwo zwei Zahlen stehen
function UI.TabState()
	local l, bad = ns.Deckel.List(), false
	for _, d in ipairs(l) do if d.o then bad = true end end
	return #l, bad
end

---------------------------------------------------------------- Karte je Person
local WORDS = { b = "als bezahlt markiert", e = "erlassen", a = "Zahl angeglichen" }
local function buildCard()
	local s = UI.Sheet(470, "")
	local p = s.p
	UI.tabCard = s
	local who
	local av = UI.Avatar(p, 46) av:SetPoint("TOPLEFT", 18, -50)
	local big = UI.Text(p, 14.5, "", C.white, UI.DISPLAY, "LEFT") big:SetPoint("TOPLEFT", 74, -53)
	local diff = UI.Text(p, 11, "", C.gold, UI.TEXT, "LEFT") diff:SetPoint("TOPLEFT", 74, -73)
	local void = UI.Text(p, 11, "", DIM, UI.TEXT, "LEFT") void:SetPoint("TOPLEFT", 74, -87)

	local log = UI.Scroller(p, 110, 8 * 25, 25, function(parent)
		local r = UI.Frame(parent, W - 36, 24)
		r.d = UI.Text(r, 10.5, "", DIM, UI.TEXT, "LEFT") r.d:SetPoint("LEFT", 2, 0)
		r.t = UI.Text(r, 11.5, "", C.white, UI.TEXT, "LEFT") r.t:SetPoint("LEFT", 40, 0)
		r.v = UI.Text(r, 11.5, "", C.white, UI.TEXT, "RIGHT") r.v:SetPoint("RIGHT", -4, 0)
		local l = UI.Tex(r, nil, "ARTWORK", 0, C.gold, 0.14) l:SetHeight(1) l:SetPoint("BOTTOMLEFT") l:SetPoint("BOTTOMRIGHT")
		return r
	end, function(r, l)
		r.d:SetText(date("%d.%m.", l.t))
		r.v:SetText(ns.GoldText(l.v)) UI.Fit(r.v, 120, 11.5)
		tint(r.v, l.k == "g" and (l.v > 0 and PLUS or MINUS) or C.text)
		r.t:SetText(l.k == "g" and (ns.GAME_NAME[l.game] or "Spiel") .. (l.v > 0 and " gewonnen" or " verloren")
			or l.k == "p" and (l.v > 0 and "du hast gezahlt" or "hat gezahlt") or WORDS[l.k] or "")
		UI.Fit(r.t, W - 36 - 40 - 12 - r.v:GetStringWidth(), 11.5)
	end)
	local empty = UI.Text(p, 11.5, "Noch keine Einträge.", DIM) empty:SetPoint("TOP", 0, -150)

	-- unten: Knöpfe, oder an ihrer Stelle die Rückfrage
	local act, sure = UI.Frame(p, W, 140), UI.Frame(p, W, 140)
	act:SetPoint("BOTTOM") sure:SetPoint("BOTTOM") sure:Hide()
	local q = UI.Text(sure, 12.5, "", C.white) q:SetWordWrap(true) q:SetWidth(W - 44) q:SetPoint("TOP", 0, -14)
	local function back() sure:Hide() act:Show() end
	UI.Button(sure, (W - 46) / 2, 42, "Ja", "gold", nil, function() back() sure.fn() end, 15):SetPoint("BOTTOMLEFT", 18, 20)
	UI.Button(sure, (W - 46) / 2, 42, "Nein", "glass", nil, back, 15):SetPoint("BOTTOMRIGHT", -18, 20)
	local function confirm(text, fn) q:SetText(text) sure.fn = fn act:Hide() sure:Show() end

	local sumL = UI.Text(act, 12, "Betrag", SAND, UI.TEXT, "LEFT") sumL:SetPoint("BOTTOMLEFT", 20, 77)
	local f = UI.MoneyEdit(act, 88, 48, 28, 6) f:SetPoint("BOTTOMRIGHT", -18, 70)
	s.gold, s.silver = f.gold, f.silver
	-- der volle Betrag kann auch Kupfer enthalten, dann steht im Feld das nächste ganze Silberstück
	local function fill() local e = ns.Deckel.Get(who) f:Put(e and e.b > 0 and math.ceil(e.b / 100) or 0) end
	local function strike(k)
		return function()
			local e, v = ns.Deckel.Get(who), f:Get()
			f:Leave()
			if not e or not v or v < 1 then ns.Fire("NOTICE", "Gib den Betrag in Gold und Silber ein.") return end
			local n, name = math.min(v * 100, e.b), who
			confirm(k == "b" and ns.GoldText(n) .. " von " .. ns.Short(who) .. " als bezahlt streichen?\nDas lässt sich nicht zurücknehmen."
				or ns.Short(who) .. " " .. ns.GoldText(n) .. " erlassen?\nDas lässt sich nicht zurücknehmen.",
				function() ns.Deckel.Settle(name, n, k) fill() end)
		end
	end
	local paid = UI.Button(act, (W - 46) / 2, 42, "Bezahlt", "gold", nil, strike("b"), 15) paid:SetPoint("BOTTOMLEFT", 18, 20)
	local gift = UI.Button(act, (W - 46) / 2, 42, "Erlassen", "glass", nil, strike("e"), 15) gift:SetPoint("BOTTOMRIGHT", -18, 20)
	local info = UI.Text(act, 11.5, "", SAND) info:SetWordWrap(true) info:SetWidth(W - 48) info:SetPoint("BOTTOM", 0, 34)
	local take = UI.Button(act, W - 36, 34, "", "green", nil, function()
		local name, o = who, ns.Deckel.Get(who).o
		confirm("Die Zahl von " .. ns.Short(name) .. " übernehmen? " .. (o == 0 and "Dann ist nichts mehr offen." or "Dann gilt: " .. UI.DebtText(name, o) .. "."),
			function() if ns.Deckel.Get(name).o == o then ns.Deckel.Accept(name) fill() end end)
	end, 13)
	take:SetPoint("BOTTOM", 0, 102)

	local function refresh()
		local e = ns.Deckel.Get(who)
		local b, o = e and e.b or 0, ns.Deckel.Differs(who)
		s.title:SetText(ns.Long(who) .. (ns.IsTest(who) and " (Test)" or "")) UI.Fit(s.title, W - 76, 16, UI.DISPLAY)
		av:Set(who, classOf(who, e))
		big:SetText(b == 0 and "Nichts offen" or (b > 0 and "schuldet dir " or "du schuldest ") .. brief(b)) UI.Fit(big, W - 90, 14.5, UI.DISPLAY)
		tint(big, b > 0 and PLUS or b < 0 and MINUS or C.white)
		diff:SetText(o and differText(who, b, o) or "") UI.Fit(diff, W - 90, 11)
		void:SetText(e and e.void > 0 and UI.VoidText(e.void) or "")
		void:ClearAllPoints() void:SetPoint("TOPLEFT", 74, o and -87 or -73)
		local l = {}
		for i = e and #e.log or 0, 1, -1 do l[#l + 1] = e.log[i] end
		log:Data(l)
		empty:SetShown(#l == 0)
		for _, x in ipairs({ sumL, f, paid, gift }) do x:SetShown(b > 0) end
		info:SetShown(b <= 0)
		info:SetText(b < 0 and "Bezahlen geht beim Handeln: Leg das Gold selbst ins Fenster, der Deckel zählt mit." or "")
		local can = ns.Deckel.CanAccept(who)
		take:SetShown(can)
		if can then take:Text(o == 0 and "Auf null setzen" or ns.GoldText(o) .. " bestätigen") end
	end
	function UI.OpenTab(name)
		who = name
		back() fill() refresh()
		needPhone()
		s:Open()
	end
	ns.On("DECKEL", function(name) if s:IsShown() and name == who then refresh() end end)
end

---------------------------------------------------------------- Leiste zum Handel. test: die im Testfenster
-- Zeigt nur an. Ins Handelsfenster greift sie nie ein.
function UI.TradeBar(parent, test)
	local f = UI.Frame(parent, 300, 112)
	UI.Back(f, -2)
	UI.Slice(f, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	local h = UI.Text(f, 14, "Stammtisch-Deckel", C.gold, UI.DISPLAY, "LEFT") h:SetPoint("TOPLEFT", 14, -10)
	local rows = {}
	for i = 1, 3 do
		local l = UI.Text(f, 12, "", i == 3 and C.white or SAND, UI.TEXT, "LEFT") l:SetPoint("TOPLEFT", 14, -30 - (i - 1) * 16)
		local v = UI.Text(f, 12, "", C.white, UI.TEXT, "RIGHT") v:SetPoint("TOPRIGHT", -14, -30 - (i - 1) * 16)
		rows[i] = { l = l, v = v }
	end
	local b = UI.Frame(f, 272, 22, "Button") b:SetPoint("BOTTOMLEFT", 12, 9)
	local box = UI.Check(b, 19) box:SetPoint("LEFT")
	local t = UI.Text(b, 11.5, "", C.white, UI.TEXT, "LEFT") t:SetPoint("LEFT", 26, 0)
	b:SetScript("OnClick", function()
		local n = ns.Trade.now
		if n and n.iPay then ns.Sound("tap") ns.Trade.Count(not n.counts) end
	end)
	local function row(i, l, v) rows[i].v:SetText(v) UI.Fit(rows[i].v, 130, 12) rows[i].l:SetText(l) UI.Fit(rows[i].l, 266 - rows[i].v:GetStringWidth(), 12) end
	function f:Refresh()
		local n = ns.Trade.now
		local due = n and ns.Deckel.Due(n.who) or 0
		local on = n ~= nil and not n.shut and due ~= 0 and (ns.Trade.api ~= ns.Trade.real) == (test or false)
		f:SetShown(on)
		if not on then return end
		local me, pay = due < 0, due < 0 and n.give or n.get
		due = math.abs(due)
		row(1, me and "Du schuldest " .. ns.Short(n.who) or ns.Short(n.who) .. " schuldet dir", ns.GoldText(due))
		row(2, me and "Du gibst gerade" or "Gibt dir gerade", n.hidden and "gerade nicht lesbar" or ns.GoldText(pay))
		row(3, "Danach noch offen", n.hidden and "?" or ns.GoldText(n.counts and math.max(0, due - pay) or due))
		box:Set(n.counts)
		box:SetAlpha(me and 1 or 0.5)
		t:SetText(n.counts and "zählt für den Deckel" or "zählt nicht für den Deckel")
		if me then b:Enable() else b:Disable() end
	end
	f:Hide()
	ns.On("TRADE", function() f:Refresh() end)
	return f
end
local bar
ns.On("TRADE", function()
	if bar or not TradeFrame or not UI.Sheet or not ns.Trade.now then return end
	bar = UI.TradeBar(UIParent)
	bar:SetFrameStrata("HIGH")
	bar:SetClampedToScreen(true)
	-- das alte Handelsfenster hat unten einen leeren Rand, den gibt es selbst an
	local gap = 0
	if TradeFrame.GetHitRectInsets then local _, _, _, low = TradeFrame:GetHitRectInsets() gap = tonumber(low) or 0 end
	bar:SetPoint("TOP", TradeFrame, "BOTTOM", 0, gap - 4)
	bar:Refresh()
end)

function UI.BuildGold()
	buildPage()
	buildCard()
end
