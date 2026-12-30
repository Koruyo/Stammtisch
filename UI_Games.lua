-- Stammtisch – UI_Games: die Seiten für Tic Tac Toe und Schere Stein Papier
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W

-- Spielsteine für Startseite und Kacheln
UI.PROPS = {
	ttt = { "x", "o" }, ssp = { "rock", "paper", "scissors" }, vier = { "disc1", "disc2" }, dame = { "man1", "man2" },
	murmel = { "marble1", "marble2" }, schub = { "g1", "g2", "g3" }, raub = { "cwP", "cbN" }, schach = { "cwQ", "cbK" },
	schiff = { "boot", "treffer" }, kniffel = { "d5", "d3", "d6" }, flug = { "welpe", "welpe2" },
	hoch = { "d6", "d3" }, tod = { "tod" }, muenze = { "kopf", "zahl" },
}
UI.HINT = {
	ttt = { c = "Drei in einer Reihe gewinnt.", e = "Jeder hat nur 3 Steine, der älteste verschwindet." },
	ssp = { ["2"] = "Schnelle Runde für zwischendurch.", ["3"] = "Für echte Rivalen." },
	vier = { c = "Vier in einer Reihe gewinnt.", g = "Mehr Platz, mehr Fallen." },
	dame = { c = "Wer schlagen kann, muss schlagen.", f = "Schlagen ist freiwillig." },
	murmel = { c = "Schubse alle Gegner von der Insel.", s = "In der Mitte liegt ein Fels im Weg.", m = "Zwei schräge Mauern lenken deine Murmel ab.", g = "Ein Rand aus Mauern schützt vor dem Absturz.", r = "Fünf Felsen stehen im Weg.", y = "Jede Partie eine andere Insel." },
	schub = { k = "Drei gleiche Schätze geben Punkte.", l = "Lange Partie mit Kettenreaktionen." },
	raub = { c = "Schlagen ist Pflicht. Wer zuerst alles los ist, gewinnt." },
	schiff = { c = "Versenke alle fünf Schiffe.", t = "Wer trifft, darf gleich nochmal schießen." },
	kniffel = { k = "Sieben Felder nach Wahl.", l = "Alle 13 Felder, oben gibt es Bonus." },
	flug = { ["1"] = "Beide fliegen dieselbe Strecke.", ["3"] = "Drei Strecken, alles wird addiert." },
	hoch = { ["1"] = "Die höhere Augenzahl gewinnt.", ["2"] = "Die höhere Summe gewinnt." },
	tod = { ["100"] = "Würfelt euch runter. Wer die 1 wirft, verliert.", ["1000"] = "Langer Weg nach unten. Wer die 1 wirft, verliert." },
	muenze = { ["1"] = "Wer einlädt, hat Kopf, der andere Zahl.", ["3"] = "Wer einlädt, hat Kopf. Zwei Treffer gewinnen." },
	schach = { c = "Setz den König matt.", h = "Matt, oder König auf eins der vier Mittelfelder." },
}

---------------------------------------------------------------- Üben: erst fragen, wie stark Gobbo spielen soll
local ask
function UI.AskLevel(game)
	if ns.matches[game] and ns.matches[game].state == "play" then return end
	if not ask then
		ask = UI.Sheet(300, "Wie stark ist Gobbo?")
		local last = {}
		for i, d in ipairs({ { "e", "Leicht", "Macht Fehler und denkt kaum voraus.", "INV_Misc_Head_Kobold_01", "INV_Gizmo_02" }, { "h", "Schwer", "Plant voraus, ist aber zu schlagen.", "INV_Misc_Head_Dragon_01", "INV_Gizmo_02" } }) do
			local b = UI.Frame(ask.p, W - 32, 92, "Button") b:SetPoint("TOP", 0, -56 - (i - 1) * 100)
			b.bg = UI.Slice(b, 11, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
			local ic = UI.Icon(b, 56, "bot") ic:SetPoint("LEFT", 16, 0) ic:File(d[4])
			local t = UI.Text(b, 19, d[2], C.gold, UI.DISPLAY, "LEFT") t:SetPoint("TOPLEFT", 86, -18)
			local s = UI.Text(b, 11.5, d[3], C.white, UI.TEXT, "LEFT") s:SetWordWrap(true) s:SetWidth(W - 32 - 100) s:SetPoint("TOPLEFT", 86, -44)
			b:SetScript("OnEnter", function() b:SetAlpha(1) end)
			b:SetScript("OnLeave", function() b:SetAlpha(0.92) end)
			b:SetAlpha(0.92)
			b:SetScript("OnClick", function()
				ns.Sound("tap")
				ns.db.opts.level = d[1]
				ask:Close()
				ns.StartBot(ask.game, d[1])
			end)
			b.last = UI.Tag(b, 62, 20, 10.5) b.last.t:SetText("zuletzt") b.last:SetPoint("TOPRIGHT", -10, -10)
			last[d[1]] = b
		end
		function ask:Mark() for k, b in pairs(last) do b.last:SetShown(ns.db.opts.levelUsed and k == ns.db.opts.level or false) end end
	end
	ask.game = game
	ask:Mark()
	ns.db.opts.levelUsed = true
	ask:Open()
end

---------------------------------------------------------------- Startseite eines Spiels
local function buildIdle(page, game)
	local f = UI.Frame(page, W, UI.PAGE_H)
	f:SetPoint("TOPLEFT")
	-- Karte mit dem Drachen des Styles, daneben die Spielsteine
	local card = UI.Frame(f, W - 32, 172)
	card:SetPoint("TOP", 0, -62)
	UI.Slice(card, 11, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
	local art = UI.STex(card, "drache", "ARTWORK")
	art:SetSize(168, 168)
	art:SetPoint("LEFT", 3, 1)
	UI.OnStyle(function(s) -- „Dunkel": statt des Drachen das Symbol des Spiels
		if s.flat then art:SetTexture(ns.PATH .. "Textures\\nd_i_" .. game) end
		art:SetSize(s.flat and 84 or 168, s.flat and 84 or 168) art:SetPoint("LEFT", s.flat and 34 or 3, s.flat and 0 or 1)
	end)
	local gl = UI.Tex(card, "glow", "BORDER") gl:SetSize(170, 170) gl:SetPoint("CENTER", 70, 0) gl:SetBlendMode("ADD")
	UI.OnStyle(function(s) gl:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], s.flat and 0 or 0.3) end)
	local props = {}
	local list = UI.PROPS[game]
	for i, id in ipairs(list) do
		local z = #list > 2 and 44 or 62
		props[i] = UI.Piece(card, z, id)
		props[i]:SetFrameLevel(card:GetFrameLevel() + 2)
		props[i].y = ((#list + 1) / 2 - i) * (z + 8)
	end
	local time = 0
	local function float()
		for i, p in ipairs(props) do
			p:ClearAllPoints()
			p:SetPoint("CENTER", card, "RIGHT", -52 + (i % 2 == 0 and 12 or -10), p.y + math.sin(time * 1.8 + i * 1.7) * 3)
		end
	end
	float()
	f:SetScript("OnUpdate", function(_, dt) time = time + dt float() end)

	-- eigene Werte, bei Glücksspielen der offene Deckel
	local luck = ns.GAMBLE[game]
	local stats = UI.Panel(f, W - 32, 52, 18)
	stats:SetPoint("TOP", 0, -246)
	local vals = {}
	for i, n in ipairs(luck and { "Du bekommst", "Du schuldest" } or { "Punkte", "Siege", "Beste Serie" }) do
		local x = luck and (i - 1.5) * 122 or (i - 2) * 84
		vals[i] = UI.Text(stats, 20, "0", C.white, UI.DISPLAY)
		vals[i]:SetPoint("CENTER", x, 8)
		local l = UI.Text(stats, 11, n, C.white)
		l:SetPoint("CENTER", x, -13)
		l:SetAlpha(0.75)
	end

	local names, items = {}, {}
	for i, m in ipairs(ns.MODES[game]) do names[i] = m.name items[i] = { id = m.id, text = m.name } end
	local many = #names > 2
	local function setMode(id) ns.db.opts.mode[game] = id f.hint() end
	local seg = many and UI.Dropdown(f, W - 32, 34, "Insel", items, function() return ns.db.opts.mode[game] end, setMode)
		or UI.Segment(f, W - 32, 34, names, function(i) setMode(ns.MODES[game][i].id) end)
	seg:SetPoint("TOP", 0, -307)
	local hint = UI.Text(f, 11, "", C.white)
	hint:SetPoint("TOP", 0, -347)
	hint:SetAlpha(0.8)
	f.hint = function() hint:SetText(UI.HINT[game][ns.db.opts.mode[game]]) UI.Fit(hint, W - 44, 11) end
	if not many then for i, m in ipairs(ns.MODES[game]) do if m.id == ns.db.opts.mode[game] then seg:Select(i, true) end end end
	f.hint()

	-- Spiele um Gold haben eine Zeile mehr, dafür rückt alles darunter zusammen
	local row = ns.GOLD[game] and UI.StakeRow(f, W - 32)
	f.row = row or nil
	local go = UI.Button(f, W - 32, row and 42 or 52, "Gegner suchen", "gold", nil, function()
		if ns.pending[game] then ns.CancelInvite(game) return end
		if not row then ns.Invite(game) return end
		local stake = row:Ask()
		if stake then UI.GoldFirst(function() ns.Invite(game, nil, nil, stake) end) elseif stake == nil then ns.Invite(game) end
	end, row and 18 or 20)
	go:SetPoint("TOP", 0, row and -396 or -368)
	local function title() local s = row and row:Get() return s and "Suchen um " .. ns.StakeText(s) or "Gegner suchen" end
	if row then
		row:SetPoint("TOP", 0, -362)
		row.changed = function() if not ns.pending[game] and not ns.accepting[game] then go:Text(title()) end end
	end
	local bw, bh, by = (W - 32 - 10) / 2, row and 34 or 44, row and -443 or -428
	local guild = UI.Button(f, bw, bh, "Kontakte", "glass", "chat", function() UI.GoKey("chat") end)
	guild:SetPoint("TOPLEFT", 16, by)
	local bot = UI.Button(f, bw, bh, "Üben", "glass", "bot", function() if luck then ns.StartBot(game, "e") else UI.AskLevel(game) end end)
	bot:SetPoint("TOPRIGHT", -16, by)

	-- im großen Fenster spielen, gilt für alle Spiele
	local bigb = UI.Frame(f, luck and bw or W - 32, row and 26 or 30, "Button")
	if luck then bigb:SetPoint("TOPLEFT", 16, -481) else bigb:SetPoint("TOP", 0, row and -481 or -477) end
	UI.Slice(bigb, 9, C.black, 0.3)
	local bt = UI.Text(bigb, 12, luck and "Großes Fenster" or "Im großen Fenster spielen", C.white, UI.TEXT, "LEFT") bt:SetPoint("LEFT", 12, 0)
	local box = UI.Check(bigb, row and 20 or 22) box:SetPoint("RIGHT", -7, 0)
	local function showBig() box:Set(ns.db.opts.bigGames) end
	bigb:SetScript("OnShow", showBig)
	bigb:SetScript("OnClick", function() ns.db.opts.bigGames = not ns.db.opts.bigGames showBig() ns.Sound("tap") end)
	showBig()

	if luck then -- der Server würfelt, gilt für alle Glücksspiele
		local r = UI.Frame(f, bw, 26, "Button") r:SetPoint("TOPRIGHT", -16, -481)
		UI.Slice(r, 9, C.black, 0.3)
		UI.Text(r, 12, "Mit /roll", C.white, UI.TEXT, "LEFT"):SetPoint("LEFT", 12, 0)
		local on = UI.Check(r, 20) on:SetPoint("RIGHT", -7, 0)
		local function paint() on:Set(ns.db.opts.srvRoll) end
		r:SetScript("OnShow", paint)
		r:SetScript("OnClick", function()
			ns.db.opts.srvRoll = not ns.db.opts.srvRoll paint() ns.Sound("tap")
			if ns.db.opts.srvRoll then ns.Fire("NOTICE", "Jetzt würfelt der Server, jeder Wurf steht im Chat. Ihr müsst in einer Gruppe sein, ohne Gold reicht nah beieinander.") end
		end)
		paint()
	end

	-- Suche läuft: Text mit Restzeit
	f:HookScript("OnUpdate", function()
		local p = ns.pending[game]
		if p then
			local left = math.max(0, math.ceil(ns.INVITE_TIME - (GetTime() - p.t)))
			if left ~= f.left then
				f.left = left
				go:Text((p.to and "Warte" or "Suche") .. " ... " .. left .. "  Abbrechen")
			end
		end
	end)
	function f:Stats()
		if luck then
			local _, get, owe = ns.Deckel.List()
			for i, v in ipairs({ get, owe }) do vals[i]:SetText(ns.GoldText(v)) UI.Fit(vals[i], 116, 17, UI.DISPLAY) end
			return
		end
		local s = ns.MyRecord()[game]
		vals[1]:SetText(s.r) vals[2]:SetText(s.w) vals[3]:SetText(s.b)
	end
	if luck then ns.On("DECKEL", function() f:Stats() end) end
	function f:Refresh()
		f:Stats()
		local p = ns.pending[game]
		f.left = nil
		go:Enable2(not ns.accepting[game])
		if ns.accepting[game] then go:Text("Verbinde ...")
		elseif p then
			hint:SetText(p.to and ("Einladung an " .. ns.Short(p.to) .. " ist raus.") or p.srv and "Gefragt ist deine Gruppe." or p.stake and "Gefragt sind alle, die um Gold spielen können." or "Deine Gilde sieht jetzt die Herausforderung.") UI.Fit(hint, W - 44, 11)
		else
			go:Text(title())
			f.hint()
		end
	end
	return f
end

---------------------------------------------------------------- Spielerleiste und Knöpfe während der Partie
local function buildTable(page, game)
	local f = UI.Frame(page, W, UI.PAGE_H)
	f:SetPoint("TOPLEFT")
	local bar = UI.Panel(f, W - 32, 62, 22)
	bar:SetPoint("TOP", 0, -54)
	f.a = UI.Avatar(bar, 42):Face() f.a:SetPoint("LEFT", 10, 0)
	f.b = UI.Avatar(bar, 42):Face() f.b:SetPoint("RIGHT", -10, 0)
	local function who(side, av)
		local n = UI.Text(bar, 12, "", C.white, UI.TEXT, side)
		n:SetWidth(66)
		local p = UI.Text(bar, 11, "", C.gold, UI.TEXT, side)
		p:SetWidth(46)
		if side == "LEFT" then n:SetPoint("LEFT", av, "RIGHT", 7, 8) p:SetPoint("LEFT", av, "RIGHT", 7, -9)
		else n:SetPoint("RIGHT", av, "LEFT", -7, 8) p:SetPoint("RIGHT", av, "LEFT", -7, -9) end
		return n, p
	end
	f.an, f.ap = who("LEFT", f.a)
	f.bn, f.bp = who("RIGHT", f.b)
	f.mid = UI.Text(bar, 16, "VS", C.white, UI.DISPLAY)
	f.mid:SetPoint("CENTER", 0, -10)
	f.gold = UI.Text(bar, 10.5, "", C.gold)
	f.gold:SetPoint("CENTER", 0, -20)

	f.status = UI.Text(f, 13.5, "", C.white, UI.DISPLAY)
	f.status:SetPoint("CENTER", f, "TOP", 0, -130)

	-- Sprechblasen
	local bubbles = {}
	for side = 1, 2 do
		local s = UI.Frame(f, 100, 30)
		s:SetFrameLevel(f:GetFrameLevel() + 15)
		if side == 1 then s:SetPoint("TOPLEFT", 26, -88) else s:SetPoint("TOPRIGHT", -26, -88) end
		s.bg = UI.Slice(s, 14, C.cream, 1)
		s.t = UI.Text(s, 13, "", C.ink)
		s.t:SetPoint("CENTER")
		s:Hide()
		bubbles[side] = s
	end
	function f:Say(side, text)
		local s = bubbles[side]
		s.t:SetWidth(0)
		s.t:SetText(text)
		if s.t:GetStringWidth() > 190 then s.t:SetWidth(190) end
		local w = math.min(190, s.t:GetStringWidth()) + 26
		s:Show()
		local key = "say" .. game .. side
		UI.Tween(key, 0.25, 0.4, 1, function(v) s:SetSize(w * v, 30 * v) s:SetAlpha(math.min(1, v)) end, "back", function()
			UI.Tween(key, 0.25, 1, 0, function(v) s:SetAlpha(v) end, "out", function() s:Hide() end, 2.6)
		end)
	end

	-- Aktionen unten
	local bw = 46
	local emo = UI.Button(f, W - 32 - 3 * (bw + 7), 44, "Chat", "glass", "chat", function() f.menu:SetShown(not f.menu:IsShown()) end)
	emo:SetPoint("TOPLEFT", 16, -442)
	f.nudge = UI.Button(f, bw, 44, nil, "glass", "bell", function() ns.Nudge(game) end)
	f.nudge:SetPoint("LEFT", emo, "RIGHT", 7, 0)
	local sure = 0
	f.flag = UI.Button(f, bw, 44, nil, "glass", "flag", function()
		local m = ns.matches[game]
		if not m then return end
		if ns.CanLeave(m) then ns.LeaveIdle(game) return end
		if m.bot or m.moves == 0 and not m.fell or GetTime() - sure < 4 then sure = 0 ns.Forfeit(game)
		else sure = GetTime() ns.Fire("NOTICE", m.fate and "Das Ergebnis steht schon fest. Nochmal tippen zum Beenden." or "Aufgeben zählt als Niederlage. Nochmal tippen zum Bestätigen.") end
	end)
	f.flag:SetPoint("LEFT", f.nudge, "RIGHT", 7, 0)
	f.pop = UI.Button(f, bw, 44, nil, "gold", "big", function() UI.TogglePop(game) end)
	f.pop:SetPoint("LEFT", f.flag, "RIGHT", 7, 0)

	local menu = UI.Frame(f, W - 32, 170)
	menu:SetPoint("BOTTOM", f, "TOP", 0, -438)
	menu:SetFrameLevel(f:GetFrameLevel() + 20)
	menu:EnableMouse(true)
	UI.Back(menu, -2)
	UI.Slice(menu, 20, UI.hex("1b1d2a"), 0.97)
	for i, e in ipairs(ns.EMOTES) do
		local b = UI.Frame(menu, 116, 32, "Button")
		b:SetPoint("TOPLEFT", 8 + ((i - 1) % 2) * 124, -9 - math.floor((i - 1) / 2) * 38)
		UI.Slice(b, 15, C.cream, 1)
		local t = UI.Text(b, 13, e, C.ink)
		t:SetPoint("CENTER")
		b:SetScript("OnClick", function() menu:Hide() ns.Emote(game, i) end)
	end
	local open = UI.Button(menu, W - 48, 40, "Nachricht schreiben", "gold", nil, function()
		menu:Hide()
		local m = ns.matches[game]
		if m and not m.bot then if not UI.PhoneShown() then ns.OpenPhone("chat") end UI.OpenChat(m.opp) else ns.Fire("NOTICE", "Gobbo kann leider nicht schreiben.") end
	end)
	open:SetPoint("BOTTOM", 0, 8)
	menu:Hide()
	f.menu = menu

	function f:Players(m)
		f.a:Set(ns.me, ns.myClass)
		f.gold:SetText(m.stake and ns.StakeText(m.stake) or "")
		f.mid:SetPoint("CENTER", 0, m.stake and -4 or -10)
		f.b:Set(m.opp, m.oppClass, m.bot)
		f.an:SetText(ns.Short(ns.me)) f.bn:SetText(m.oppName) UI.Fit(f.an, 68, 12) UI.Fit(f.bn, 68, 12)
		f.ap:SetText(m.bot and "" or m.myRating) f.bp:SetText(m.bot and ns.LEVELS[m.level] or m.rated and m.oppRating or "Freund")
		if m.plan then -- Glücksspiel: keine Punkte, beim Münzwurf die Seite
			local coin = game == "muenze"
			f.ap:SetText(coin and UI.COINSIDE[m.host and 1 or 2] or "") f.bp:SetText(coin and UI.COINSIDE[m.host and 2 or 1] or "")
		end
	end
	-- Kommt eine Nachricht länger nicht durch, sieht man das
	local late = UI.Text(f, 11, "", C.gold)
	late:SetPoint("CENTER", f, "TOP", 0, -146)
	late:SetText("Warte auf Verbindung, dein Zug wird nachgeliefert")
	late:Hide()
	local acc = 0
	f:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if acc < 0.5 then return end
		acc = 0
		local m = ns.matches[game]
		late:SetShown(m ~= nil and not m.bot and m.state == "play" and ns.Waiting(m.opp))
	end)
	function f:Turn(m, mine)
		f.a:Halo(m.state == "play" and mine)
		f.b:Halo(m.state == "play" and not mine and not m.roll)
		f.nudge:Enable2(not m.bot and m.state == "play" and not mine and not m.roll)
	end
	return f
end

---------------------------------------------------------------- Ergebnis
local function buildResult(page, game)
	local f = UI.Frame(page, W, UI.PAGE_H)
	f:SetPoint("TOPLEFT")
	f:SetFrameLevel(page:GetFrameLevel() + 32)
	f:EnableMouse(true)
	f:Hide()
	local dim = UI.Tex(f, nil, "BACKGROUND", 0)
	UI.OnStyle(function(s) if s.light then dim:SetVertexColor(0.95, 0.96, 0.98, 0.93) else dim:SetVertexColor(0, 0, 0, 0.84) end end)
	dim:SetPoint("TOPLEFT", 0, 60) dim:SetPoint("BOTTOMRIGHT", 0, -90)
	local rays = UI.Tex(f, "rays", "BORDER", 0, C.gold, 0.5)
	rays:SetPoint("CENTER", f, "TOP", 0, -170)
	local art = UI.Piece(f, 120, "x")
	art:SetPoint("CENTER", f, "TOP", 0, -165)
	local title = UI.Text(f, 46, "", C.white, UI.DISPLAY)
	title:SetPoint("CENTER", f, "TOP", 0, -264)
	local sub = UI.Text(f, 13, "", C.white)
	sub:SetPoint("CENTER", f, "TOP", 0, -298)
	local pts = UI.Panel(f, 160, 38, 19, 1, UI.hex("1b1d2a"))
	pts:SetPoint("CENTER", f, "TOP", 0, -334)
	pts.t = UI.Text(pts, 17, "", C.gold, UI.DISPLAY)
	pts.t:SetPoint("CENTER")
	-- Goldspiel: was auf den Deckel kommt und wie es jetzt steht
	local gold = UI.Text(f, 14, "", C.gold, UI.DISPLAY) gold:SetPoint("CENTER", f, "TOP", 0, -343)
	local debt = UI.Text(f, 11.5, "", C.white) debt:SetPoint("CENTER", f, "TOP", 0, -360)
	local again = UI.Button(f, W - 64, 50, "Revanche", "gold", "again", function() ns.Rematch(game) end)
	again:SetPoint("TOP", 0, -374)
	local close = UI.Button(f, W - 64, 44, "Fertig", "glass", nil, function()
		if ns.pending[game] then ns.CancelInvite(game) end
		ns.CloseMatch(game)
	end)
	close:SetPoint("TOP", 0, -432)
	local conf = UI.Confetti(f, W, UI.PAGE_H)
	conf:SetFrameLevel(f:GetFrameLevel() + 5)
	local time = 0
	f:SetScript("OnUpdate", function(_, dt) time = time + dt rays:SetRotation(time * 0.35) end)

	function f:Buttons(m)
		local mode = ns.pending[game] and "wait" or ns.accepting[game] and "conn"
			or (not m.bot and ns.FindInvite(game, m.opp)) and "ask" or "free"
		again:Enable2(mode == "free" or mode == "ask")
		again:Text(({ wait = "Warte ...", conn = "Verbinde ...", ask = "Annehmen!", free = m.bot and "Nochmal" or m.stake and "Revanche um " .. ns.StakeText(m.stake) or "Revanche" })[mode])
		if mode == "ask" then
			local i = ns.incoming[ns.FindInvite(game, m.opp)]
			sub:SetText(m.oppName .. " will Revanche" .. (i and i.stake and " um " .. ns.StakeText(i.stake) .. "!" or "!"))
		end
	end
	function f:Open(m)
		local win, lose = m.result == 1, m.result == -1
		title:SetText(win and "Sieg!" or lose and "Niederlage" or m.result == 0 and "Unentschieden" or "Vorbei")
		title:SetFont(UI.DISPLAY, (win and 46) or (lose and 32) or 26, "")
		local col = win and C.gold or C.white
		title:SetTextColor(col[1], col[2], col[3])
		sub:SetText(m.reason or (win and (m.bot and (m.level == "h" and "Gobbo auf Schwer geschlagen!" or "Geschafft! Trau dich an Schwer.") or "Stark gegen " .. m.oppName .. "!"))
			or (lose and (m.oppName .. " war diesmal besser.")) or "Keiner gibt nach.")
		if m.plan and not m.reason then sub:SetText(win and "Das Glück war auf deiner Seite." or m.oppName .. " hatte mehr Glück.") end
		local up = m.stake and 1 or 0
		title:SetPoint("CENTER", f, "TOP", 0, -264 + up * 10)
		sub:SetPoint("CENTER", f, "TOP", 0, -298 + up * 14)
		pts:SetPoint("CENTER", f, "TOP", 0, -334 + up * 21)
		local e = m.stake and ns.Deckel.Get(m.opp)
		gold:SetText(m.stake and ((win or lose) and ns.StakeText(m.stake) .. (m.fate and " stehen auf dem Deckel" or " kommen auf den Deckel") or "Der Einsatz zählt nicht") or "")
		UI.Fit(gold, W - 30, 14, UI.DISPLAY)
		debt:SetText(m.stake and (e and e.b ~= 0 and UI.DebtText(m.opp, e.b, true) or "Zwischen euch ist nichts offen.") or "")
		UI.Fit(debt, W - 30, 11.5)
		pts:SetShown(m.delta ~= nil)
		if m.delta then
			local total = m.myRating + m.delta
			pts.t:SetText((m.delta >= 0 and "+" or "") .. m.delta .. "  Punkte")
			UI.Tween("pts" .. game, 0.9, m.myRating, total, function(v)
				pts.t:SetText((m.delta >= 0 and "+" or "") .. m.delta .. "  =  " .. math.floor(v + 0.5))
			end, "out", nil, 0.5)
		end
		local WINART = { hoch = { "d6", "d3" }, tod = { "king1", "tod" }, muenze = m.host and { "kopf", "zahl" } or { "zahl", "kopf" }, schiff = { "x", "o" }, kniffel = { "d6", "d5" }, flug = { "welpe", "welpe2" }, vier = { "disc1", "disc2" }, dame = { "king1", "king2" }, murmel = { "marble1", "marble2" }, schub = { "g1", "g6" }, raub = { m.beg == 1 and "cwN" or "cbN", m.beg == 1 and "cbN" or "cwN" }, schach = { m.beg == 1 and "cwK" or "cbK", m.beg == 1 and "cbK" or "cwK" } }
		local file = "disc1"
		if WINART[game] then file = WINART[game][lose and 2 or 1]
		elseif game == "ttt" then file = lose and m.oppMark or m.myMark or "x"
		elseif game == "ssp" then file = ({ r = "rock", p = "paper", s = "scissors" })[lose and m.oppPick or m.myPick] or "rock" end
		art:Set(file)
		if ns.Style().flat then rays:SetVertexColor(0.40, 0.70, 1, win and 0.45 or 0) else rays:SetVertexColor(1, 0.8, 0.35, win and 0.6 or 0.12) end
		f:Show()
		UI.Tween("res" .. game, 0.5, 0, 1, function(v)
			f:SetAlpha(math.max(0, math.min(1, v * 1.5)))
			art:SetSize(math.max(1, 116 * v), math.max(1, 116 * v))
			rays:SetSize(math.max(1, 330 * v), math.max(1, 330 * v))
		end, "back")
		if win then conf:Burst() UI.Blaze() end
		if f:IsVisible() or not m.bot then ns.Sound(win and "win" or lose and "lose" or "draw") end
		f:Buttons(m)
	end
	return f
end

---------------------------------------------------------------- Tic Tac Toe: Brett
UI.Boards = {}
function UI.Boards.ttt(tab)
	local S, G = 80, 8
	local size = S * 3 + G * 2
	local bd = UI.Frame(tab, size, size)
	bd:SetPoint("TOP", 0, -150)
	UI.Slice(bd, 11, C.black, 0.22, "BACKGROUND", -1, -7, -7, -7, -7)
	local tiles = {}
	local function markSize(t, v) t:SetSize(math.max(1, 62 * v), math.max(1, 62 * v)) end
	for i = 1, 9 do
		local b = UI.Frame(bd, S, S, "Button")
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		b:SetPoint("TOPLEFT", col * (S + G), -row * (S + G))
		b.bg = UI.Slice(b, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
		b.win = UI.Hex(b, "g", S, S)
		b.win:Shown(false)
		b.mark = UI.Piece(b, 62, "x")
		b.mark:SetPoint("CENTER")
		b.mark:Hide()
		b.old = UI.Piece(b, 62, "x") -- verschwindender Stein im Endlos-Modus
		b.old:SetPoint("CENTER")
		b.old:Hide()
		b:SetScript("OnClick", function() ns.Play("ttt", tostring(i)) end)
		b:SetScript("OnEnter", function()
			local m = ns.matches.ttt
			if m and m.state == "play" and m.turn == 1 and not m.board[i] then
				b.mark:Set(m.myMark)
				markSize(b.mark, 1) b.mark:SetAlpha(0.3) b.mark:Show()
				b.ghost = true
			end
		end)
		b:SetScript("OnLeave", function()
			if b.ghost then b.ghost = nil b.mark:SetAlpha(1) b.mark:Hide() end
		end)
		tiles[i] = b
	end
	local time = 0
	bd:SetScript("OnUpdate", function(_, dt)
		time = time + dt
		local m = ns.matches.ttt
		local fade = m and ns.Fading(m)
		for i = 1, 9 do
			local b = tiles[i]
			if not b.ghost then b.mark:SetAlpha(i == fade and 0.45 + 0.25 * math.sin(time * 6) or 1) end
		end
	end)
	local bits = UI.Flying(bd, bd:GetFrameLevel() + 12) bits:SetPoint("CENTER", bd, "TOPLEFT")
	local HUE = { x = { 1, 0.5, 0.15 }, o = { 0.4, 0.75, 1 } }
	local SHOT = {} for k, c in pairs(HUE) do SHOT[k] = { tex = "gr_funke", add = true, size = 16, speed = 160, up = 10, grav = 60, life = 0.6, spin = 9, col = c } end
	local function burst(i, n, mark) bits:Burst(((i - 1) % 3) * (S + G) + S / 2, -math.floor((i - 1) / 3) * (S + G) - S / 2, n, SHOT[mark] or UI.FX.star) end
	function bd:Reset()
		for i = 1, 9 do
			local b = tiles[i]
			UI.Stop("mark" .. i) UI.Stop("old" .. i) UI.Stop("win" .. i)
			b.ghost = nil
			b.mark:Hide() b.old:Hide() b.win:Shown(false)
		end
	end
	function bd:Place(m, who, info)
		local cell = info.cell
		local b = tiles[cell]
		b.ghost = nil
		if info.gone and info.gone ~= cell then
			local o = tiles[info.gone]
			o.mark:Hide()
			o.old:Set(who == 1 and m.myMark or m.oppMark)
			o.old:Show()
			UI.Tween("old" .. info.gone, 0.25, 1, 0, function(v) markSize(o.old, v) o.old:SetAlpha(v) end, "out", function() o.old:Hide() end)
		end
		b.mark:Set(who == 1 and m.myMark or m.oppMark)
		b.mark:SetAlpha(1)
		b.mark:Show()
		UI.Tween("mark" .. cell, 0.32, 0.3, 1, function(v) markSize(b.mark, v) end, "back")
		burst(cell, 12, who == 1 and m.myMark or m.oppMark)
		if UI.Visible("ttt") then ns.Sound("place") end
	end
	function bd:Win(line)
		for k, c in ipairs(line) do
			local b = tiles[c]
			UI.Tween("win" .. c, 0.35, 0, 1, function(v)
				b.win:Shown(true) 
				markSize(b.mark, 1 + math.sin(math.min(1, v) * math.pi) * 0.25)
			end, "linear", nil, 0.25 + k * 0.12)
			C_Timer.After(0.25 + k * 0.12, function() burst(c, 16, b.mark.id) end)
		end
	end
	return bd
end

---------------------------------------------------------------- Schere Stein Papier: Arena
local ART = { r = "rock", p = "paper", s = "scissors" }
local LABEL = { r = "Stein", p = "Papier", s = "Dolch" }
local function buildArena(tab)
	local a = UI.Frame(tab, W, 300)
	a:SetPoint("TOP", 0, -150)
	local cards = {}
	for side = 1, 2 do
		local c = UI.Frame(a, 118, 146)
		c.base = side == 1 and -66 or 66
		c.glow = UI.Tex(c, "glow", "BACKGROUND", 0, C.gold, 0.8) c.glow:SetSize(230, 260) c.glow:SetPoint("CENTER") c.glow:SetBlendMode("ADD")
		c.bg = UI.Slice(c, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
		c.q = UI.Text(c, 58, "?", C.cream, UI.DISPLAY)
		c.q:SetPoint("CENTER", 0, 3)
		c.art = UI.Piece(c, 84, "rock")
		c.art:SetPoint("CENTER", 0, 8)
		c.name = UI.Text(c, 14, "", C.white, UI.DISPLAY)
		c.name:SetPoint("BOTTOM", 0, 13)
		c.ok = UI.Frame(c, 32, 32)
		c.ok:SetPoint("TOPRIGHT", 7, 7)
		local r = UI.Tex(c.ok, "round", "ARTWORK", 0, C.white, 1) r:SetAllPoints()
		local q = UI.Tex(c.ok, "round", "ARTWORK", 1, C.green, 1) q:SetPoint("TOPLEFT", 3, -3) q:SetPoint("BOTTOMRIGHT", -3, 3)
		local k = UI.Tex(c.ok, "i_check", "OVERLAY", 0, C.white, 1) k:SetSize(17, 17) k:SetPoint("CENTER")
		function c:At(dx, dy) c:ClearAllPoints() c:SetPoint("TOP", a, "TOP", c.base + (dx or 0), dy or 0) end
		function c:Show2(pick, face, v)
			-- v: Breite beim Umdrehen, 1 = ganz
			c:SetWidth(math.max(36, 118 * v))
			c.q:SetShown(not face and v > 0.5)
			c.art:SetShown(face) c.name:SetShown(face and v > 0.7)
			if face then
				c.art:Set(ART[pick])
				c.art:SetSize(math.max(1, 84 * v), math.max(1, 84 * v))
				c.name:SetText(LABEL[pick])
			end
		end
		c:At()
		cards[side] = c
	end
	local shout = UI.Text(a, 32, "", C.white, UI.DISPLAY)
	shout:SetPoint("CENTER", a, "TOP", 0, -72)
	local sf = UI.Frame(a, 10, 10)
	sf:SetFrameLevel(a:GetFrameLevel() + 12)
	shout:SetParent(sf)
	local pill = UI.Frame(a, 178, 58)
	pill:SetPoint("CENTER", a, "TOP", 0, -72)
	pill:SetFrameLevel(a:GetFrameLevel() + 8)
	UI.Back(pill, -2, true)
	UI.Slice(pill, 29, UI.hex("14100f"), 0.96)
	pill:Hide()
	local function say(t) shout:SetText(t) pill:SetShown(t ~= "" and t ~= " ") end

	local bits = UI.Flying(a, a:GetFrameLevel() + 11) bits:SetPoint("CENTER", a, "TOP", 0, -72)
	local boom = UI.Boom(a, a:GetFrameLevel() + 10) boom:SetPoint("CENTER", a, "TOP", 0, -72)
	local picks = {}
	for i, k in ipairs({ "s", "r", "p" }) do
		local b = UI.Frame(a, 80, 106, "Button")
		b:SetPoint("TOPLEFT", 16 + (i - 1) * 88, -168)
		b.bg = UI.Slice(b, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
		b.sel = UI.Hex(b, "r", 80, 80)
		b.sel:Shown(false)
		b.art = UI.Piece(b, 56, ART[k])
		b.art:SetPoint("CENTER", 0, 12)
		b.label = UI.Text(b, 14, LABEL[k], C.white, UI.DISPLAY)
		b.label:SetPoint("BOTTOM", 0, 13)
		b:SetScript("OnEnter", function() if b:IsEnabled() then b.art:SetSize(62, 62) end end)
		b:SetScript("OnLeave", function() b.art:SetSize(56, 56) end)
		b:SetScript("OnClick", function() if ns.Pick(k) then ns.Sound("place") end end)
		picks[k] = b
	end

	function a:Refresh(m)
		local canPick = m.state == "play" and m.phase == "pick" and not m.myPick
		for k, b in pairs(picks) do
			local sel = m.myPick == k
			b.sel:Shown(sel)
			b:SetAlpha((canPick or sel) and 1 or 0.4)
			if canPick then b:Enable() else b:Disable() end
		end
		if m.phase == "pick" then
			cards[1].ok:SetShown(m.myPick ~= nil)
			cards[2].ok:SetShown(ns.OppReady(m))
		end
	end
	function a:Reset()
		for _, k in ipairs({ "count1", "count2", "count3", "flip1", "flip2", "after", "shoutfade" }) do UI.Stop("ssp" .. k) end
		say("")
		shout.word = nil
		for i = 1, 2 do
			local c = cards[i]
			c:SetAlpha(1) c:SetSize(118, 146) c:At()
			c.glow:SetAlpha(0)
			c:Show2(nil, false, 1)
			c.ok:Hide()
		end
	end
	function a:Reveal(m)
		cards[1].ok:Hide() cards[2].ok:Hide()
		local vis = UI.Visible("ssp")
		local words = { "Schere", "Stein", "Papier!" }
		for i = 1, 3 do
			UI.Tween("sspcount" .. i, 0.32, 0, 1, function(v)
				if shout.word ~= i then
					shout.word = i
					say(words[i])
					if vis then ns.Sound("count") end
				end
				local dy = math.sin(v * math.pi) * 16
				cards[1]:At(0, dy) cards[2]:At(0, dy)
			end, "linear", nil, (i - 1) * 0.36)
		end
		for side = 1, 2 do
			local c = cards[side]
			local pick = side == 1 and m.myPick or m.oppPick
			UI.Tween("sspflip" .. side, 0.3, -1, 1, function(v)
				if v > -0.9 then say("") end
				c:Show2(pick, v > 0, math.abs(v))
			end, "inOut", nil, 1.1)
		end
		UI.Tween("sspafter", 0.35, 0, 1, function(v)
			local res = m.roundResult
			shout.word = nil
			if v > 0 and shout:GetText() ~= " " then
				UI.afterReveal(m)
				shout:SetText(" ")
				if res == 0 then bits:Burst(0, 0, 12, UI.FX.pop) else
					local x = res == 1 and 66 or -66 -- der Verlierer bekommt es ab
					boom:Fire(x, 0, 170) bits:Burst(x, 0, 16, UI.FX.blast) bits:Burst(x, 0, 8, UI.FX.chip)
					if vis then UI.Shake() end
				end
				if vis then ns.Sound(res == 0 and "draw" or res == 1 and "turn" or "place") end
			end
			if res ~= 0 then
				local w, l = cards[res == 1 and 1 or 2], cards[res == 1 and 2 or 1]
				w:At(0, math.sin(v * math.pi) * 14)
				w.glow:SetAlpha(v)
				l:SetAlpha(1 - 0.5 * v) l:At(0, -6 * v)
			end
		end, "out", nil, 1.5)
	end
	return a
end

---------------------------------------------------------------- Seiten zusammensetzen
function UI.BuildGames()
	local view = {}
	for _, game in ipairs(ns.PLAY) do
		local page = UI.NewPage(game, ns.GAME_NAME[game])
		local v = { page = page }
		v.idle, v.tab, v.res = buildIdle(page, game), buildTable(page, game), buildResult(page, game)
		if game == "ssp" then v.arena = buildArena(v.tab) else v.board = UI.Boards[game](v.tab) end
		view[game] = v
	end
	UI.GameView = view
	local arena = view.ssp.arena

	local function status(game, m, text)
		local t = view[game].tab.status
		if text then t:SetText(text)
		elseif m.roll and m.state == "play" then t:SetText("Der höhere Würfel beginnt")
		elseif m.state == "over" then t:SetText("")
		elseif m.sync then t:SetText("Noch nicht würfeln, " .. m.oppName .. " ist gleich so weit")
		elseif game ~= "ssp" then
			t:SetText(m.turn == 1 and (view[game].board.Prompt and view[game].board:Prompt(m) or "Du bist dran") or m.oppName .. (m.plan and " ist dran ..." or " überlegt ..."))
		elseif m.phase == "pick" then
			t:SetText(not m.myPick and (ns.OppReady(m) and m.oppName .. " hat gewählt" or "Runde " .. m.round .. ": wähle!") or "Warte auf " .. m.oppName .. " ...")
		end
		UI.Fit(t, W - 24, 13.5, UI.DISPLAY)
	end
	local function score(m)
		view[m.game].tab.mid:SetText(m.score and (m.score[1] .. " : " .. m.score[2]) or "VS")
	end
	UI.afterReveal = function(m)
		status("ssp", m, m.roundResult == 0 and "Gleichstand, nochmal!" or m.roundResult == 1 and "Punkt für dich!" or "Punkt für " .. m.oppName)
		score(m)
	end

	local function refresh(game)
		local v, m = view[game], ns.matches[game]
		v.idle:SetShown(not m)
		v.tab:SetShown(m ~= nil)
		if not m then
			v.res:Hide()
			v.idle:Refresh()
			return
		end
		if m.state == "play" then
			v.res:Hide()
			v.tab:Turn(m, ns.MyTurn(m))
			if not (game == "ssp" and m.phase == "reveal") then status(game, m) end
		else
			v.tab:Turn(m, false)
			status(game, m)
			if v.res:IsShown() then v.res:Buttons(m) end
		end
		if game == "ssp" then arena:Refresh(m) elseif v.board.Refresh then v.board:Refresh(m) end
	end
	for _, g in ipairs(ns.PLAY) do refresh(g) end

	ns.On("MATCH", refresh)
	ns.On("RECORDS", function() for _, g in ipairs(ns.PLAY) do if not ns.matches[g] then refresh(g) end end end)
	ns.On("START", function(m)
		local v = view[m.game]
		v.res:Hide() v.tab.menu:Hide()
		v.tab:Players(m)
		if m.game == "ssp" then arena:Reset() else v.board:Reset(m) end
		score(m)
	end)
	ns.On("PLACED", function(m, who, info)
		view[m.game].board:Place(m, who, info)
		if m.score then C_Timer.After(info.time or 0, function() if ns.matches[m.game] == m then score(m) end end) end
	end)
	ns.On("REVEAL", function(m) status("ssp", m, "") arena:Reveal(m) end)
	ns.On("NEXTROUND", function() arena:Reset() end)
	ns.On("OVER", function(m)
		if m.line then view[m.game].board:Win(m.line) end
		C_Timer.After((m.hold or 0) + (m.line and 1.4 or 0.45), function()
			if ns.matches[m.game] == m then view[m.game].res:Open(m) UI.Badges() end
		end)
	end)
	ns.On("EMOTE", function(m, side, text)
		local v = view[m.game]
		if ns.matches[m.game] ~= m then return end
		if v.res:IsShown() then ns.Fire("NOTICE", (side == 1 and "Du" or m.oppName) .. ": " .. text)
		else v.tab:Say(side, text) end
		if side == 2 then ns.Sound("tap") end
	end)
	-- Chatnachricht des Gegners erscheint als Sprechblase am Brett
	function UI.SayInGame(peer, text)
		for _, g in ipairs(ns.PLAY) do
			local m = ns.matches[g]
			if m and m.opp == peer and UI.Visible(g) and not view[g].res:IsShown() then
				view[g].tab:Say(2, text)
				return true
			end
		end
	end
end
