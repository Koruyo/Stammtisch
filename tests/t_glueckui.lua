-- Glücksspiele in der Oberfläche: werfen nur mit der Hand, Anzeige stimmt, alle Listen kennen sie
local W, Client = ...
local G = 10000
local ALL = { { "hoch", "1" }, { "hoch", "2" }, { "tod", "100" }, { "tod", "1000" }, { "muenze", "1" }, { "muenze", "3" } }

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
local function two()
	local w, a, UI = one()
	local b = Client.New(w, "Bert", {}) w:Run(30)
	return w, a, UI, b
end
local function see(c, text, plain) for _, f in ipairs(c.frames) do if f._kind == "font" and f.text ~= "" and f:IsVisible() and (f.text == text or not plain and f.text:find(text, 1, true)) then return f end end end
local function click(T, c, text)
	local f = see(c, text, true)
	T.ok(f, "zu sehen: " .. text)
	while f and not f.scripts.OnClick do f = f.parent end
	T.ok(f and f.enabled, "anklickbar: " .. text)
	f.scripts.OnClick(f)
end
local function start(w, a, UI, s, want) -- want: bis der Ablauf passt
	a.ns.db.opts.mode[s[1]] = s[2]
	UI.GoKey(s[1]) w:Run(1)
	for _ = 1, 300 do
		a.ns.StartBot(s[1], "e")
		local m = a.ns.matches[s[1]]
		if not want or want(m) then return m, UI.GameView[s[1]].board end
		a.ns.Forfeit(s[1]) a.ns.CloseMatch(s[1])
	end
	error("kein passender Ablauf")
end
local function press(c, w, hand, hold)
	c.mx, c.my, c.down = 0, -20, true hand:Fire("OnMouseDown", "LeftButton")
	if hold then for i = 1, 8 do c.mx, c.my = math.sin(i) * 60, math.cos(i * 1.3) * 30 w:Run(0.05) end else w:Run(0.05) end
end
local function release(c, hand) c.down = false hand:Fire("OnMouseUp", "LeftButton") end
local function mine(m) return m.state == "play" and m.turn == 1 end
local function until_(w, fn, n) for _ = 1, n or 400 do if fn() then return true end w:Run(0.1) end end

local TESTS = {
	["kurzer Klick wirft genau einmal"] = function(T)
		local w, a, UI = one()
		for _, s in ipairs(ALL) do
			local m, bd = start(w, a, UI, s, mine)
			w:Run(1) T.eq(m.moves, 0)
			press(a, w, bd:Hand()) release(a, bd:Hand())
			T.eq(m.moves, 1) w:Run(0.1) T.eq(m.moves, 1)
			a.ns.Forfeit(s[1]) w:Run(8) a.ns.CloseMatch(s[1])
		end
	end,
	["halten und loslassen wirft genau einmal"] = function(T)
		local w, a, UI = one()
		for _, s in ipairs(ALL) do
			local m, bd = start(w, a, UI, s, mine)
			local aim
			a.ns.On("PLACED", function(q, who, info) if q == m and who == 1 then aim = info.aim end end)
			w:Run(1) press(a, w, bd:Hand(), true)
			T.eq(m.moves, 0, "noch in der Hand") release(a, bd:Hand())
			T.eq(m.moves, 1) T.eq(aim ~= nil, s[1] == "hoch", "Würfel fliegen in die Richtung der Hand")
			w:Run(0.2) T.eq(m.moves, 1)
			a.ns.Forfeit(s[1]) w:Run(8) a.ns.CloseMatch(s[1])
		end
	end,
	["Taste los ohne OnMouseUp gilt als Loslassen"] = function(T)
		local w, a, UI = one()
		for _, s in ipairs({ ALL[3], ALL[5] }) do
			local m, bd = start(w, a, UI, s, mine)
			w:Run(1) press(a, w, bd:Hand(), true) a.down = false w:Run(0.1)
			T.eq(m.moves, 1) bd:Hand():Fire("OnMouseUp", "LeftButton") w:Run(0.2) T.eq(m.moves, 1)
			a.ns.Forfeit(s[1]) w:Run(8) a.ns.CloseMatch(s[1])
		end
	end,
	["Handy zu mit Würfeln in der Hand: kein Wurf"] = function(T)
		local w, a, UI = one()
		for _, s in ipairs(ALL) do
			local m, bd = start(w, a, UI, s, mine)
			w:Run(1) press(a, w, bd:Hand(), true)
			a.ns.ClosePhone() w:Run(2) a.down = false w:Run(5)
			T.eq(m.moves, 0) a.ns.OpenPhone(s[1]) w:Run(2) T.eq(m.moves, 0)
			press(a, w, bd:Hand()) release(a, bd:Hand()) T.eq(m.moves, 1, "danach geht es normal weiter")
			a.ns.Forfeit(s[1]) w:Run(8) a.ns.CloseMatch(s[1])
		end
	end,
	["nicht dran: Klicken und Halten tut nichts"] = function(T)
		local w, a, UI, b = two()
		for _, s in ipairs(ALL) do
			for _ = 1, 20 do
				a.ns.Invite(s[1], "Bert", s[2]) w:Run(2) b.ns.Accept((next(b.ns.incoming))) w:Run(3)
				if a.ns.matches[s[1]].turn == 2 then break end
				a.ns.Forfeit(s[1]) w:Run(2) a.ns.CloseMatch(s[1]) b.ns.CloseMatch(s[1])
			end
			local m, h = a.ns.matches[s[1]], UI.GameView[s[1]].board:Hand()
			T.eq(m.turn, 2) UI.GoKey(s[1]) w:Run(1)
			press(a, w, h) release(a, h) press(a, w, h, true) release(a, h) w:Run(1)
			T.eq(m.moves, 0) a.ns.Forfeit(s[1]) w:Run(3) a.ns.CloseMatch(s[1]) b.ns.CloseMatch(s[1])
		end
	end,
	["nach Gleichstand warten die Würfel auf die Hand"] = function(T)
		local w, a, UI = one()
		for _, s in ipairs({ ALL[1], ALL[2] }) do
			local m, bd = start(w, a, UI, s, function(m) return #m.plan.steps >= 6 end)
			for r = 1, 2 do
				T.ok(until_(w, function() return mine(m) and bd:Ready() end), "dran in Runde " .. r)
				local n = m.moves w:Run(20) T.eq(m.moves, n, "von selbst passiert nichts") T.ok(bd:Ready())
				press(a, w, bd:Hand(), r == 2) release(a, bd:Hand()) T.eq(m.moves, n + 1)
				T.ok(until_(w, function() return m.moves >= r * 2 end))
			end
			T.ok(until_(w, function() return see(a, "Gleichstand!", true) end), "sagt Gleichstand")
			w:Run(6) T.eq(m.state, "play")
			a.ns.Forfeit(s[1]) w:Run(8) a.ns.CloseMatch(s[1])
		end
	end,
	["Würfel zeigen die Augen des Plans"] = function(T)
		local w, a, UI = one()
		for i, s in ipairs({ ALL[1], ALL[2], ALL[1], ALL[2] }) do
			local m, bd = start(w, a, UI, s, function(m) return #m.plan.steps == 2 end)
			until_(w, function() return mine(m) and bd:Ready() end)
			press(a, w, bd:Hand(), i > 2) release(a, bd:Hand())
			until_(w, function() return m.state == "over" end) w:Run(4)
			local k = tonumber(s[2])
			for n, st in ipairs(m.plan.steps) do
				local me = st.who == "h"
				for j = 1, k do
					local d = bd:Hand().dice[(me and 0 or k) + j]
					T.eq(d.mode, "rest") T.eq(d.shown, st.v[j]) T.eq(d.who, me and 1 or 2)
				end
				T.eq(bd.sums[me and 1 or 2].text, tostring(a.ns.Gamble.Sum(st.v)))
			end
			w:Run(4) T.ok(UI.GameView.hoch.res:IsShown(), "Ergebnis kommt") a.ns.CloseMatch("hoch") w:Run(1)
		end
	end,
	["Würfel bleiben nie auf Titel, Summen oder am Rand liegen"] = function(T)
		local w, a, UI = one()
		for i = 1, 24 do
			local s = ALL[i % 2 + 1]
			local px = i % 2 == 0 and 62 or 44
			local m, bd = start(w, a, UI, s, function(m) return mine(m) and #m.plan.steps == 2 end)
			w:Run(0.5) press(a, w, bd:Hand())
			-- in alle Richtungen, auch steil nach unten
			for k = 1, 6 do a.mx, a.my = math.cos(i) * k * 25, math.sin(i) * k * 25 - 20 w:Run(0.05) end
			release(a, bd:Hand())
			until_(w, function() return m.state == "over" and bd.sums[1].text ~= "" and bd.sums[2].text ~= "" end)
			for _, d in ipairs(bd:Hand().dice) do
				T.eq(d.mode, "rest")
				T.ok(math.abs(d.x) <= 129 - px * 0.6, "Rand: " .. d.x) T.ok(d.y >= -62 + px * 0.4 and d.y <= 84 - px * 0.4, "Höhe: " .. d.y)
			end
			w:Run(5) a.ns.CloseMatch("hoch")
		end
	end,
	["mit /roll: jeder Tisch wartet auf den Server und zeigt seine Zahl"] = function(T)
		local w, a, UI = one()
		a.ns.db.opts.srvRoll = true
		for _, s in ipairs(ALL) do for _, hold in ipairs({ false, true }) do
			local m, bd = start(w, a, UI, s, mine)
			w:Run(1)
			local from = #w.rolls
			press(a, w, bd:Hand(), hold) release(a, bd:Hand())
			T.eq(m.moves, 0, "noch keine Antwort") T.ok(not bd:Ready(), "kein zweiter Wurf")
			press(a, w, bd:Hand()) release(a, bd:Hand())
			w:Run(0.3) T.eq(m.moves, 1) T.eq(#w.rolls - from, s[1] == "hoch" and tonumber(s[2]) or 1)
			T.eq(m.plan.steps[1].who, "h")
			-- zu Ende spielen, die Anzeige kommt ohne Fehler mit
			until_(w, function() if bd:Ready() then press(a, w, bd:Hand()) release(a, bd:Hand()) end return m.state == "over" end, 3000)
			T.eq(m.state, "over") w:Run(8) a.ns.CloseMatch(s[1])
		end end
	end,
	["mit /roll: kommt nichts zurück, liegen die Würfel wieder bereit"] = function(T)
		local w, a, UI = one()
		a.ns.db.opts.srvRoll = true
		local m, bd = start(w, a, UI, { "hoch", "2" }, mine)
		w:Run(1) w.mute = true
		press(a, w, bd:Hand(), true) release(a, bd:Hand()) w:Run(6)
		T.eq(m.moves, 0) T.ok(bd:Ready()) for i = 1, 2 do T.eq(bd:Hand().dice[i].mode, "hover") end
	end,
	["Schalter Mit /roll steht nur bei den Glücksspielen und wirkt"] = function(T)
		local w, a, UI = one()
		UI.GoKey("tod") w:Run(1)
		T.ok(not a.ns.db.opts.srvRoll) click(T, a, "Mit /roll") T.eq(a.ns.db.opts.srvRoll, true)
		T.ok(a.notices[#a.notices]:find("Gruppe", 1, true))
		UI.GoKey("muenze") w:Run(1) click(T, a, "Mit /roll") T.eq(a.ns.db.opts.srvRoll, false)
		UI.GoKey("ttt") w:Run(1) T.eq(see(a, "Mit /roll"), nil)
	end,
	["Todeswurf zeigt die Zahlen des Plans"] = function(T)
		local w, a, UI = one()
		for _, s in ipairs({ ALL[3], ALL[4] }) do
			local m, bd = start(w, a, UI, s)
			T.eq(bd.num.text, s[2]) T.eq(bd.range.text, "1 bis " .. s[2])
			for n, st in ipairs(m.plan.steps) do
				until_(w, function() return m.moves >= n or mine(m) and bd:Ready() end)
				if m.moves < n then press(a, w, bd:Hand()) release(a, bd:Hand()) end
				T.eq(m.moves, n) w:Run(1.05)
				T.eq(bd.num.text, tostring(st.v)) if st.v > 1 then T.eq(bd.range.text, "1 bis " .. st.v) end
			end
			w:Run(4) T.eq(m.state, "over") T.ok(UI.GameView.tod.res:IsShown()) a.ns.CloseMatch("tod")
		end
	end,
	["Münze liegt auf der Seite des Plans"] = function(T)
		local w, a, UI = one()
		for i = 1, 6 do
			local m, bd = start(w, a, UI, i % 2 == 0 and ALL[5] or ALL[6])
			for n, st in ipairs(m.plan.steps) do
				until_(w, function() return m.moves >= n or mine(m) and bd:Ready() end)
				if m.moves < n then press(a, w, bd:Hand()) release(a, bd:Hand()) end
				w:Run(1.3)
				T.ok(bd.coin._tex:find(st.v == 1 and "muenze_k" or "muenze_z"), "Seite") T.eq(bd.title.text, st.v == 1 and "Kopf!" or "Zahl!")
			end
			w:Run(5) T.eq(m.state, "over")
			if m.mode == "3" then T.eq(UI.GameView.muenze.tab.mid.text, m.score[1] .. " : " .. m.score[2]) end
			a.ns.CloseMatch("muenze") w:Run(1)
		end
	end,
	["der andere wirft, während hier noch etwas fliegt"] = function(T)
		local w, a, UI, b = two()
		for _, s in ipairs(ALL) do
			a.ns.Invite(s[1], "Bert", s[2]) w:Run(2) b.ns.Accept((next(b.ns.incoming))) w:Run(3)
			local ma, mb = a.ns.matches[s[1]], b.ns.matches[s[1]]
			for _ = 1, 800 do
				if ma.state == "over" and mb.state == "over" then break end
				mb.wait = 0 b.ns.Play(s[1], "w") a.ns.Play(s[1], "w") w:Run(0.1)
			end
			T.eq(ma.state, "over") T.eq(ma.result, -mb.result) w:Run(6)
			local bd, st = UI.GameView[s[1]].board, ma.plan.steps[#ma.plan.steps]
			if s[1] == "tod" then T.eq(bd.num.text, "1") elseif s[1] == "muenze" then T.ok(bd.coin._tex:find(st.v == 1 and "muenze_k" or "muenze_z"))
			else T.eq(bd.sums[(st.who == "h") and 1 or 2].text, tostring(a.ns.Gamble.Sum(st.v))) end
			a.ns.CloseMatch(s[1]) b.ns.CloseMatch(s[1]) w:Run(1)
		end
	end,
	["neue Partie mitten im Wurf: sauberer Anfang"] = function(T)
		local w, a, UI = one()
		for _, s in ipairs(ALL) do
			local m, bd = start(w, a, UI, s, mine)
			w:Run(1) press(a, w, bd:Hand()) release(a, bd:Hand()) w:Run(0.3)
			a.ns.Forfeit(s[1]) a.ns.CloseMatch(s[1])
			m = start(w, a, UI, s, function(q) return mine(q) and (#q.plan.steps > 2 or s[2] == "1") end)
			w:Run(3) T.eq(m.moves, 0) T.ok(bd:Ready(), s[1])
			if s[1] == "tod" then T.eq(bd.num.text, s[2]) elseif s[1] == "hoch" then T.eq(bd.sums[1].text, "") else T.eq(bd.title.text, "") end
			a.ns.Forfeit(s[1]) w:Run(8) a.ns.CloseMatch(s[1])
		end
	end,
	["Startseite: offener Deckel statt Punkte, Üben fängt gleich an"] = function(T)
		local w, a, UI = one()
		a.ns.Deckel.Game("Bert", "p1", "ttt", 70 * G) a.ns.Deckel.Game("Cora", "p2", "ttt", -30 * G)
		for _, g in ipairs({ "hoch", "tod", "muenze" }) do
			UI.GoKey(g) w:Run(1)
			T.eq(see(a, "Punkte", true), nil) T.ok(see(a, "70 Gold", true)) T.ok(see(a, "30 Gold", true))
			click(T, a, "Üben") w:Run(0.5)
			T.ok(a.ns.matches[g], g .. " läuft") T.eq(see(a, "Wie stark ist Gobbo?"), nil)
			a.ns.Forfeit(g) a.ns.CloseMatch(g) w:Run(1)
		end
		a.ns.Deckel.Settle("Bert", 20 * G, "b") w:Run(1) UI.GoKey("tod") w:Run(1) T.ok(see(a, "50 Gold", true), "bleibt aktuell")
	end,
	["um Gold: Einladung, Leiste oben, Ergebnis"] = function(T)
		local w, a, UI, b = two()
		UI.GoKey("muenze") w:Run(1)
		UI.GameView.muenze.idle.row:Set(true) UI.GameView.muenze.idle.row:Put(1000) click(T, a, "Suchen um 10 Gold") w:Run(2)
		local id, inv = next(b.ns.incoming) T.eq(inv.stake, 1000) b.ns.Accept(id, true) w:Run(3)
		local m = a.ns.matches.muenze
		T.eq(m.stake, 1000)
		local tab = UI.GameView.muenze.tab
		T.eq(tab.ap.text, "Kopf") T.eq(tab.bp.text, "Zahl")
		a.ns.Forfeit("muenze") w:Run(6)
		T.ok(see(a, m.fate == 1 and "Sieg!" or "Niederlage", true)) T.ok(see(a, "10 Gold stehen auf dem Deckel", true))
		T.ok(see(a, "Revanche um 10 Gold", true))
	end,
	["Gobbo verliert ohne dummen Spruch"] = function(T)
		local w, a, UI = one()
		for _, want in ipairs({ "h", "g" }) do
			local m = start(w, a, UI, ALL[5], function(m) return m.plan.win == want end)
			for _ = 1, 100 do if m.state == "over" then break end a.ns.Play("muenze", "w") w:Run(0.3) end
			w:Run(5) T.eq(see(a, "Schwer"), nil) T.ok(see(a, want == "h" and "Sieg!" or "Niederlage", true))
			a.ns.CloseMatch("muenze") w:Run(1)
		end
	end,
	["alle Listen kennen sie, nur die Bestenliste nicht"] = function(T)
		local w, a, UI = one()
		local function icon(g) for _, f in ipairs(a.frames) do if f._tex and f:IsVisible() and tostring(f._tex):find("nd_i_" .. g .. "$") then return true end end return false end
		UI.GoKey("hub") w:Run(1)
		for _, n in ipairs({ "Hoher Wurf", "Todeswurf", "Münzwurf" }) do T.ok(see(a, n, true), n) end
		UI.GoKey("rank") w:Run(1)
		T.ok(icon("ttt")) for _, g in ipairs({ "hoch", "tod", "muenze" }) do T.ok(not icon(g), g) end
		UI.OpenChat(a.ns.ROOM) w:Run(1) UI.talk.games:Show()
		for _, g in ipairs({ "hoch", "tod", "muenze" }) do T.ok(UI.talk.games.b[g]:IsVisible(), g) T.ok(icon(g)) end
		a.ns.OpenGoldTest() w:Run(1) UI.talk.games:Hide()
		for _, g in ipairs({ "hoch", "tod", "muenze" }) do T.ok(icon(g), "Testfenster " .. g) end
		for _, f in ipairs(a.frames) do if f._kind == "font" then T.ok(not f.text:find("[Ee]lf Spiele"), f.text) end end
	end,
	["im großen Fenster"] = function(T)
		local w, a, UI = one()
		for _, s in ipairs(ALL) do
			local m, bd = start(w, a, UI, s, mine)
			UI.PopOut(s[1]) w:Run(1)
			press(a, w, bd:Hand(), true) release(a, bd:Hand()) T.eq(m.moves, 1)
			w:Run(6) a.ns.Forfeit(s[1]) w:Run(3) a.ns.CloseMatch(s[1]) w:Run(1)
		end
	end,
}
for _, st in ipairs({ "on", "kr", "nd" }) do
	TESTS["ganze Partien ohne Fehler im Style " .. st] = function(T)
		local w, a, UI = one(st)
		for i, s in ipairs(ALL) do
			local m, bd = start(w, a, UI, s)
			local own = 0
			a.ns.On("PLACED", function(q, who) if q == m and who == 1 then own = own + 1 end end)
			local hand = 0
			for k = 1, 400 do
				if m.state == "over" then break end
				if mine(m) and bd:Ready() then press(a, w, bd:Hand(), (k + i) % 2 == 0) release(a, bd:Hand()) hand = hand + 1 end
				w:Run(0.3)
			end
			T.eq(m.state, "over") T.eq(own, hand, "jeder eigene Wurf kam aus der Hand") w:Run(7)
			T.ok(UI.GameView[s[1]].res:IsShown()) a.ns.CloseMatch(s[1]) w:Run(1)
		end
	end
end
return TESTS
