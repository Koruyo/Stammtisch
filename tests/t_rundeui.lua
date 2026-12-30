-- Runden in der Oberfläche: Auswahl, Warteraum, Tisch, Ergebnis. Geworfen wird nur mit der Hand.
local W, Client = ...
local G = 10000
local NAMES = { "Anna", "Bert", "Cora", "Dora", "Emil" }
local function one(style)
	local w = W.New()
	local a = Client.New(w, "Anna", { ui = true })
	w:Run(3)
	local o = a.ns.db.opts
	o.welcomed, o.fx, o.goldTold, o.style = true, false, true, style or "nd"
	if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end
	a.ns.UI.Restyle() a.ns.OpenPhone("apps") w:Run(2)
	return w, a, a.ns.UI
end
local function group(n, uis)
	local w, a, UI = one()
	local c = { a }
	for i = 2, n do c[i] = Client.New(w, NAMES[i], { ui = uis }) if uis then local o = c[i].ns.db.opts o.welcomed, o.goldTold, o.fx = true, true, false end end
	for i = 1, n do c[i].group = {} for j = 1, n do if j ~= i then table.insert(c[i].group, NAMES[j]) end end end
	w:Run(30)
	return w, c, UI
end
local function see(c, text, plain) for _, f in ipairs(c.frames) do if f._kind == "font" and f.text ~= "" and f:IsVisible() and (f.text == text or not plain and f.text:find(text, 1, true)) then return f end end end
local function click(T, c, text)
	local f = see(c, text, true)
	T.ok(f, "zu sehen: " .. text)
	while f and not f.scripts.OnClick do f = f.parent end
	T.ok(f and f.enabled, "anklickbar: " .. text)
	f.scripts.OnClick(f)
end
local function throw(c, w, hand, hold)
	c.mx, c.my, c.down = 0, -20, true hand:Fire("OnMouseDown", "LeftButton")
	if hold then for i = 1, 8 do c.mx, c.my = math.sin(i) * 60, math.cos(i * 1.3) * 30 w:Run(0.05) end else w:Run(0.05) end
	c.down = false hand:Fire("OnMouseUp", "LeftButton")
end
-- der Mensch spielt mit der Maus, die anderen über ihre Logik
local function finish(T, w, c, UI, hold)
	local v, a = UI.RoundView, c[1]
	for _ = 1, 6000 do
		if v.result:IsShown() then return end
		for i = 2, #c do
			local x = c[i] local r = x.ns.round
			if r and r.state == "play" and r.S.due[r.me] then if r.game == "ein" and r.S.val[r.me] >= 16 then x.ns.RoundHold() else x.ns.RoundThrow() end end
		end
		local r = a.ns.round
		if r.game == "kniffel" then
			if v.kniffel.vm.turn == 1 and v:Ready() then w:Run(0.5) for k = 1, 13 do if not r.S.card[1][k] then v.kniffel.vm.play(tostring(k)) break end end end
		elseif v:Ready() then
			if r.game == "ein" and r.S.val[1] >= 16 and a.ns.RoundCanHold() then click(T, a, "Halten") else throw(a, w, v:Hand(), hold) end
		end
		w:Run(0.2)
	end
	T.ok(false, "Runde endet nicht")
end

-- eine laufende Runde über das Netz, Seite offen
local function running(T, n, game, mode, stake, uis)
	local w, c, UI = group(n, uis)
	UI.GoKey("runde") c[1].ns.RoundOpen(game, mode, stake and stake * 100) w:Run(2)
	for i = 2, n do T.ok(c[i].ns.Accept((next(c[i].ns.incoming)), true)) w:Run(2) end
	c[1].ns.RoundStart() w:Run(6)
	T.eq(c[1].ns.round.state, "play")
	return w, c, UI
end
local function feed(w, c, who, v, max) for _, x in ipairs(c) do x.ns.Roll.Seen(who, v, max) end end
local function seat(UI, i) return UI.RoundView.seats[i].v.text end

local function again(T, gap)
	local w, c = running(T, 3, "hoch", "1", nil, true)
	for _ = 1, 30 do for i = 1, 3 do c[i].ns.RoundThrow() end w:Run(4) if c[1].ns.round.state == "over" then break end end
	w:Run(3)
	for _, i in ipairs({ 2, 3, 1 }) do c[i].ns.UI.GoKey("runde") w:Run(gap) click(T, c[i], "Nochmal") end
	w:Run(8)
	local id = c[1].ns.round.id
	for i = 1, 3 do T.eq(c[i].ns.round.id, id, NAMES[i]) T.eq(#c[i].ns.round.seats, 3) end
end

return {
	["Karte in der Spieleliste führt zur Auswahl"] = function(T)
		local w, a, UI = one()
		UI.GoKey("hub") w:Run(1) click(T, a, "Runde mit Gruppe oder Gilde") w:Run(1)
		T.eq(UI.CurrentKey(), "runde") T.ok(UI.Visible("runde"))
		for _, n in ipairs({ "Hoher Wurf", "Todeswurf", "Einundzwanzig", "Kniffel" }) do T.ok(see(a, n, true), n) end
		T.eq(#a.ns.PLAY, 14, "die Liste der Spiele zu zweit bleibt")
		click(T, a, "Runde eröffnen") T.eq(a.ns.round, nil) T.ok(a.notices[#a.notices]:find("Gruppe"))
	end,
	["Jedes Spiel lässt sich ohne weitere Wahl üben, auch auf frischem Speicher"] = function(T)
		local w, a, UI = one()
		UI.GoKey("runde") w:Run(1)
		for n, g in pairs({ ["Hoher Wurf"] = "hoch", Todeswurf = "tod", Einundzwanzig = "ein", Kniffel = "kniffel" }) do
			click(T, a, n) click(T, a, "Üben gegen drei Gobbos") T.ok(a.ns.round, n) T.eq(a.ns.round.game, g) T.eq(a.ns.round.mode, a.ns.MODES[g][1].id)
			w:Run(1) a.ns.RoundLeave() w:Run(1)
		end
	end,
	["Kniffel geht nicht um Gold"] = function(T)
		local w, a, UI = one()
		UI.GoKey("runde") w:Run(1)
		local v = UI.RoundView
		click(T, a, "Todeswurf") T.ok(v.row:IsVisible()) click(T, a, "Kniffel") T.ok(not v.row:IsVisible())
	end,
	["Üben: alle Spiele mit der Maus bis zum Ergebnis, Klick und Schütteln"] = function(T)
		local w, a, UI = one()
		UI.GoKey("runde") w:Run(1)
		for k, g in ipairs({ { "hoch", "1" }, { "hoch", "2" }, { "tod", "100" }, { "ein", "1" }, { "ein", "2" }, { "kniffel", "k" } }) do
			a.ns.RoundBots(g[1], g[2]) w:Run(1)
			finish(T, w, { a }, UI, k % 2 == 0)
			local r = a.ns.round
			T.eq(r.state, "over") T.ok(see(a, r.S.win[1] == 1 and "Sieg!" or "gewinn"), g[1])
			click(T, a, "Fertig") w:Run(1) T.eq(a.ns.round, nil) T.ok(see(a, "Runde eröffnen", true))
		end
	end,
	["Nichts würfelt ohne Hand, auch nicht nach langer Zeit"] = function(T)
		local w, a, UI = one()
		UI.GoKey("runde")
		for _, g in ipairs({ "hoch", "tod", "ein" }) do
			a.ns.RoundBots(g, g == "tod" and "100" or "1") w:Run(1)
			local S = a.ns.round.S
			for _ = 1, 120 do if S.due[1] then break end w:Run(1) end w:Run(40) -- erst sind vielleicht Gobbos dran
			T.eq(#(S.rolls[1] or {}), 0, g) T.ok(S.due[1], g .. ": ich bin dran") T.ok(UI.RoundView:Ready(), g)
			a.ns.RoundLeave() w:Run(1)
		end
	end,
	["Zu viert mit Einladung, Gold und Ergebnis"] = function(T)
		local w, c, UI = group(4)
		local a = c[1]
		UI.GoKey("runde") w:Run(1) click(T, a, "Hoher Wurf")
		UI.RoundView.row:Set(true) UI.RoundView.row:Put(2500)
		click(T, a, "Runde um 25 Gold eröffnen") w:Run(2) T.ok(see(a, "Los geht's") )
		for i = 2, 4 do T.ok(c[i].ns.Accept((next(c[i].ns.incoming)), true)) w:Run(2) end
		T.ok(see(a, "Dora")) click(T, a, "Los geht's") w:Run(6) T.eq(a.ns.round.state, "play")
		finish(T, w, c, UI) w:Run(3)
		T.ok(see(a, "Deckel")) local n = 0 for _, e in ipairs((a.ns.Deckel.List())) do n = n + e.b / G end
		T.eq(n, a.ns.round.S.win[1] == 1 and 75 or -25)
	end,
	["Eingeladen: Banner, Annehmen fragt um Gold nach, Seite geht auf"] = function(T)
		local w, c, UI = group(3)
		local a = c[1]
		c[2].ns.RoundOpen("ein", "2", 1000) w:Run(2)
		T.ok(see(a, "Bert lädt euch ein")) T.ok(see(a, "Einundzwanzig um 10 Gold"))
		a.ns.Accept((next(a.ns.incoming))) w:Run(1) click(T, a, "Annehmen") w:Run(3)
		T.ok(a.ns.round) T.eq(UI.CurrentKey(), "runde") T.ok(see(a, "Warte auf Bert"))
		c[2].ns.RoundLeave() w:Run(3) T.eq(a.ns.round, nil) T.ok(see(a, "Runde eröffnen", true))
	end,
	["Gehen fragt um Gold nach, Rauswerfen erst nach der Zeit"] = function(T)
		local w, c, UI = group(3)
		local a = c[1]
		UI.GoKey("runde")
		a.ns.RoundOpen("hoch", "1", 1000) w:Run(2)
		for i = 2, 3 do c[i].ns.Accept((next(c[i].ns.incoming)), true) w:Run(2) end
		a.ns.RoundStart() w:Run(6)
		a.ns.RoundThrow() c[2].ns.RoundThrow() w:Run(5) T.ok(not see(a, "rauswerfen")) w:Run(95)
		click(T, a, "Cora rauswerfen") w:Run(8)
		T.eq(a.ns.round.S.out[3], "kick")
		if a.ns.round.state == "over" then a.ns.RoundClose() else
			UI.RoundView:Leave() T.ok(a.ns.round, "erst nachfragen") UI.RoundView:Leave() T.eq(a.ns.round, nil) end
	end,
	["Todeswurf um Gold: Gehen fragt nach"] = function(T)
		local w, c, UI = group(2)
		local a = c[1]
		UI.GoKey("runde") a.ns.RoundOpen("tod", "1000", 1000) w:Run(2) c[2].ns.Accept((next(c[2].ns.incoming)), true) w:Run(2) a.ns.RoundStart() w:Run(6)
		UI.RoundView:Leave() T.ok(a.ns.round) UI.RoundView:Leave() T.eq(a.ns.round, nil) w:Run(8) T.eq(a.ns.Deckel.Get("Bert").b, -10 * G)
	end,
	["In jedem Style ohne Fehler"] = function(T)
		for _, s in ipairs({ "hl", "on", "al", "kr" }) do
			local w, a, UI = one(s)
			UI.GoKey("runde") w:Run(1) a.ns.RoundBots("hoch", "2") w:Run(1) finish(T, w, { a }, UI) T.ok(see(a, "Fertig", true))
		end
	end,
	["Handy zu: dran sein meldet sich, das Symbol führt zur Runde"] = function(T)
		local w, a, UI = one()
		a.ns.RoundBots("tod", "1000") a.ns.ClosePhone()
		for _ = 1, 600 do if a.ns.RoundMine() then break end w:Run(0.1) end w:Run(3)
		T.ok(see(a, "Du bist dran")) a.ns.TogglePhone() w:Run(1) T.eq(UI.CurrentKey(), "runde")
	end,
	["Hoher Wurf: schütteln, während ein anderer wirft, der Wurf zählt trotzdem"] = function(T)
		for _, how in ipairs({ "throw", "leave" }) do
			local w, c, UI = running(T, 4, "hoch", "1")
			local a, v = c[1], UI.RoundView
			T.ok(v:Ready())
			a.mx, a.my, a.down = 0, -20, true v:Hand():Fire("OnMouseDown", "LeftButton") w:Run(0.4)
			if how == "throw" then c[2].ns.RoundThrow() else c[2].ns.RoundLeave() end
			for i = 1, 8 do a.mx = i * 8 w:Run(0.05) end
			a.down = false v:Hand():Fire("OnMouseUp", "LeftButton") w:Run(1)
			T.eq(#a.ns.round.S.rolls[1], 1, how)
		end
	end,
	["Hoher Wurf: greifen geht auch, während die Würfel der anderen rollen"] = function(T)
		local w, c, UI = running(T, 4, "hoch", "1")
		for i = 2, 4 do c[i].ns.RoundThrow() w:Run(0.5) T.ok(UI.RoundView:Ready(), "nach Wurf " .. i) end
	end,
	["Hoher Wurf mit zwei Würfeln: einer ist schon getippt, der andere lässt sich werfen"] = function(T)
		local w, c, UI = running(T, 2, "hoch", "2")
		local a, v = c[1], UI.RoundView
		a.ns.ClosePhone() w:Run(1) a.env.RandomRoll(1, 6) w:Run(2) a.ns.OpenPhone("runde") w:Run(5)
		throw(a, w, v:Hand()) w:Run(3)
		T.eq(#a.ns.round.S.rolls[1], 2)
	end,
	["Gleichstand: die Zahlen bleiben stehen, bis neu gewürfelt wird"] = function(T)
		local w, c, UI = running(T, 2, "hoch", "1")
		feed(w, c, "Anna", 5, 6) w:Run(3) feed(w, c, "Bert", 5, 6)
		local both = false
		for _ = 1, 60 do w:Run(0.05) both = both or seat(UI, 1) == "5" and seat(UI, 2) == "5" end
		T.ok(both, "beide Fünfen zu sehen")
		w, c, UI = running(T, 2, "ein", "1")
		local S = c[1].ns.round.S
		local said
		for _ = 1, 2 do local who = NAMES[S.turn] for _ = 1, 3 do feed(w, c, who, 6, 6) w:Run(2.5) end feed(w, c, who, 1, 1) for _ = 1, 40 do w:Run(0.05) local t = UI.RoundView.boards.ein.cap.title.text T.ok(not t:find("hält 0") and not t:find("hältst 0"), t) said = said or t:find("18") end end
		T.ok(said)
	end,
	["Nach einem Stechen steht, wer im Stechen war, vor den anderen"] = function(T)
		local w, c, UI = running(T, 3, "hoch", "1")
		for _, x in ipairs({ { "Anna", 6 }, { "Bert", 6 }, { "Cora", 5 }, { "Anna", 2 }, { "Bert", 1 } }) do feed(w, c, x[1], x[2], 6) w:Run(3) end
		w:Run(4)
		T.ok(UI.RoundView.result:IsShown())
		local l = {}
		for i = 1, 3 do local r = UI.RoundView.result.rows[i] l[i] = r.n.text .. " " .. r.v.text end
		T.eq(table.concat(l, " / "), "Du 6, dann 2 / Bert 6, dann 1 / Cora 5")
	end,
	["Der Umschalter zeigt, was eröffnet wird"] = function(T)
		local w, a, UI = one()
		UI.GoKey("tod") w:Run(1) click(T, a, "Ab 1000") w:Run(1) UI.GoKey("runde") w:Run(1) click(T, a, "Todeswurf") w:Run(1)
		for _, f in ipairs(a.frames) do if rawget(f, "cells") and f:IsVisible() and #f.cells > 1 and f.cells[1].label.text:find("^Ab ") then T.eq(f.cells[f.sel].label.text, "Ab 1000") end end
		click(T, a, "Üben gegen drei Gobbos") T.eq(a.ns.round.mode, "1000")
	end,
	["Nochmal von allen fast zugleich führt in dieselbe Runde"] = function(T) again(T, 0.05) end,
	["Nochmal von allen kurz nacheinander führt in dieselbe Runde"] = function(T) again(T, 1) end,
	["Nochmal von allen mit Abstand führt in dieselbe Runde"] = function(T) again(T, 3) end,
	["Zu fünft um Gold gleich noch einmal"] = function(T)
		local w, c, UI = running(T, 5, "hoch", "1", 10)
		for _ = 1, 400 do for i = 1, 5 do if c[i].ns.RoundMine() then c[i].ns.RoundThrow() end end w:Run(0.5) if UI.RoundView.result:IsShown() then break end end
		w:Run(2) click(T, c[1], "Nochmal")
		for _ = 1, 30 do w:Run(0.5) for i = 2, 5 do local id = next(c[i].ns.incoming) if id then c[i].ns.RoundClose() c[i].ns.Accept(id, true) end end if c[1].ns.round and #c[1].ns.round.seats == 5 then break end end
		w:Run(1) c[1].ns.RoundStart() for _ = 1, 80 do w:Run(0.5) if c[1].ns.round.state ~= "start" then break end end
		T.eq(c[1].ns.round.state, "play") T.eq(#c[1].ns.round.seats, 5)
	end,
	["Während es losgeht, gibt es kein Gehen ohne Nachfrage"] = function(T)
		local w, c, UI = group(2)
		UI.GoKey("runde") c[1].ns.RoundOpen("hoch", "1") w:Run(2) c[2].ns.Accept((next(c[2].ns.incoming)), true) w:Run(2)
		c[1].ns.RoundStart()
		T.ok(see(c[1], "Gleich geht es los"))
		local f = see(c[1], "Auflösen", true) while f and not f.scripts.OnClick do f = f.parent end
		T.ok(not f.enabled)
	end,
	["Über 21, aber noch in der Runde: Gehen um Gold fragt nach"] = function(T)
		local w, c, UI = running(T, 3, "ein", "1", 25)
		local S = c[1].ns.round.S
		while S.turn ~= 1 do local n = NAMES[S.turn] feed(w, c, n, 6, 6) w:Run(1) feed(w, c, n, 1, 1) w:Run(1) end
		for _ = 1, 4 do feed(w, c, "Anna", 6, 6) w:Run(2) end
		T.eq(S.out[1], "bust") UI.RoundView:Leave() T.ok(c[1].ns.round, "erst nachfragen")
	end,
	["Wer nicht antwortet, steht nicht ewig als gefragt da"] = function(T)
		local w, c, UI = group(3)
		UI.GoKey("runde") c[1].ns.RoundOpen("hoch", "1") w:Run(2) T.ok(see(c[1], "gefragt ..."))
		w:Run(100) T.ok(not see(c[1], "gefragt ...")) T.ok(see(c[1], "Nochmal fragen"))
	end,
	["Kniffel: der Zettel rechts trägt einen Namen"] = function(T)
		local w, a, UI = one()
		UI.GoKey("runde") a.ns.RoundBots("kniffel", "k")
		for _ = 1, 600 do if UI.RoundView:Ready() then break end w:Run(0.1) end
		w:Run(0.5) T.ok(see(a, "rechts: Gobb"))
	end,
}
