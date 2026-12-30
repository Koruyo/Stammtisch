-- Runden über das Netz: vier Spieler, ein Protokoll
local W, Client = ...
local G = 10000
local NAMES = { "Anna", "Bert", "Cora", "Dora", "Emil" }
local function group(n, o)
	local w, c = W.New(), {}
	for i = 1, n do c[i] = Client.New(w, NAMES[i], o or {}) end
	for i = 1, n do c[i].group = {} for j = 1, n do if j ~= i then table.insert(c[i].group, NAMES[j]) end end end
	w:Run(30)
	return w, c
end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return (e and e.b or 0) / G end
local function heard(c, text) for _, t in ipairs(c.notices) do if t:find(text, 1, true) then return true end end return false end
local function lobby(T, w, c, game, mode, stake)
	c[1].ns.RoundOpen(game, mode, stake and stake * 100) w:Run(2)
	for i = 2, #c do local id = next(c[i].ns.incoming) T.ok(id, NAMES[i] .. " wurde gefragt") T.ok(c[i].ns.Accept(id, true)) w:Run(1) end
	w:Run(2)
	for i = 1, #c do T.eq(#c[i].ns.round.seats, #c) end
end
local function start(T, w, c, ...) lobby(T, w, c, ...) c[1].ns.RoundStart() w:Run(4) for i = 1, #c do T.eq(c[i].ns.round.state, "play", NAMES[i]) end end
local function act(c)
	for _, x in ipairs(c) do
		local r = x.ns.round
		if r and r.state == "play" then
			if r.game == "kniffel" then local s = r.S local i = r.me if s.due[i] then for k = 1, 13 do if x.ns.RoundMove(tostring(k)) then break end end end
			elseif r.game == "ein" and (r.S.val[r.me] or 0) >= 16 then x.ns.RoundHold() else x.ns.RoundThrow() end
		end
	end
end
local function play(T, w, c, max)
	for _ = 1, max or 3000 do
		local open = false
		for _, x in ipairs(c) do local r = x.ns.round if r and r.state ~= "over" then open = true end end
		if not open then return end
		act(c) w:Run(0.4)
	end
	T.ok(false, "Runde endet nicht")
end
-- einer bekommt von jedem anderen genau den Einsatz, sonst schuldet keiner etwas
local function paid(T, c, stake, times)
	local w = c[1].ns.round.S.win[1]
	for i, x in ipairs(c) do for j, y in ipairs(c) do if i ~= j then T.eq(stand(x, y.name), i == w and stake or j == w and -stake or 0, x.name .. " zu " .. y.name) end end end
	return w
end

return {
	["Alle Spiele zu viert: jeder sieht dasselbe, der Deckel stimmt"] = function(T)
		for _, g in ipairs({ { "hoch", "1" }, { "hoch", "2" }, { "tod", "100" }, { "ein", "1" }, { "ein", "2" } }) do
			local w, c = group(4)
			start(T, w, c, g[1], g[2], 10) play(T, w, c)
			local win = paid(T, c, 10)
			for i = 1, 4 do T.eq(#c[i].ns.round.S.win, 1) T.eq(c[i].ns.round.S.win[1], win) end
		end
	end,
	["Kniffel zu viert und zu dritt, ohne Gold"] = function(T)
		for _, n in ipairs({ 3, 4 }) do
			local w, c = group(n)
			c[1].ns.RoundOpen("kniffel", "k", 1000) T.eq(c[1].ns.round, nil, "nicht um Gold")
			start(T, w, c, "kniffel", "k") play(T, w, c)
			for i = 2, n do T.eq(table.concat(c[i].ns.round.S.win, ","), table.concat(c[1].ns.round.S.win, ",")) for k = 1, n do T.eq(c[i].ns.round.S.val[k], c[1].ns.round.S.val[k]) end end
			T.eq(c[1].ns.round.S.moves, 7 * n) T.eq(stand(c[1], "Bert"), 0)
		end
	end,
	["Kniffel nur bis zu viert, die anderen bis zu fünft"] = function(T)
		local w, c = group(5)
		c[1].ns.RoundOpen("kniffel", "k") w:Run(2)
		for i = 2, 5 do c[i].ns.Accept((next(c[i].ns.incoming)), true) w:Run(3) end
		T.eq(#c[1].ns.round.seats, 4) T.eq(c[5].ns.round, nil) T.ok(heard(c[5], "voll"))
		w, c = group(5) start(T, w, c, "hoch", "1", 3) play(T, w, c) paid(T, c, 3)
	end,
	["Nichts würfelt von selbst"] = function(T)
		local w, c = group(3)
		start(T, w, c, "tod", "100", 10)
		local n = #w.rolls w:Run(60) T.eq(#w.rolls, n) T.eq(n, 1, "nur das Los")
	end,
	["Absagen, gehen, auflösen im Warteraum"] = function(T)
		local w, c = group(3)
		c[1].ns.RoundOpen("ein", "1") w:Run(2)
		c[2].ns.Decline((next(c[2].ns.incoming))) w:Run(1) T.ok(heard(c[1], "Bert"))
		c[3].ns.Accept((next(c[3].ns.incoming)), true) w:Run(1) T.eq(#c[1].ns.round.seats, 2)
		c[3].ns.RoundLeave() w:Run(1) T.eq(c[3].ns.round, nil) T.eq(#c[1].ns.round.seats, 1)
		c[1].ns.RoundStart() w:Run(3) T.eq(c[1].ns.round.state, "lobby") T.ok(heard(c[1], "mindestens zwei"))
		c[1].ns.RoundAsk() w:Run(2) T.ok(c[3].ns.Accept((next(c[3].ns.incoming)), true)) w:Run(1)
		c[1].ns.RoundLeave() w:Run(1) T.eq(c[1].ns.round, nil) T.eq(c[3].ns.round, nil) T.ok(heard(c[3], "aufgelöst"))
	end,
	["Nur mit der eigenen Gruppe und nur mit Goldspielen an"] = function(T)
		local w, c = group(3)
		c[1].group = nil c[1].ns.RoundOpen("hoch", "1") T.eq(c[1].ns.round, nil) T.ok(heard(c[1], "Gruppe"))
		c[1].group = { "Bert" }
		c[2].ns.db.opts.goldOn = false
		c[1].ns.RoundOpen("hoch", "1", 1000) w:Run(2) T.eq(next(c[2].ns.incoming), nil) T.eq(next(c[3].ns.incoming), nil) T.ok(heard(c[1], "nicht um Gold"))
	end,
	["Ein Einsatz ohne Silber-Zeichen ist keine Runde ohne Gold"] = function(T)
		local w, c = group(2)
		for i, s in ipairs({ "10", "0s", "x" }) do c[1].ns.Tell("Bert", "QI", "ab12cd3" .. i, "hoch", "1", s) end w:Run(3)
		T.eq(next(c[2].ns.incoming), nil)
	end,
	["Mit Gold wird immer nachgefragt"] = function(T)
		local w, c = group(2)
		c[1].ns.RoundOpen("hoch", "1", 1000) w:Run(2)
		local asked c[2].ns.On("ASKGOLD", function(i) asked = i end)
		T.ok(not c[2].ns.Accept((next(c[2].ns.incoming)))) T.ok(asked) T.eq(c[2].ns.round, nil)
	end,
	["Wer geht, zahlt, die anderen spielen weiter"] = function(T)
		local w, c = group(4)
		start(T, w, c, "tod", "100", 10)
		c[3].ns.RoundLeave() w:Run(3) T.eq(c[3].ns.round, nil) T.eq(c[1].ns.round.S.out[3], "gone")
		play(T, w, c) w:Run(5)
		T.ok(paid(T, c, 10) ~= 3)
	end,
	["Neu geladen: wird rausgeworfen und bucht das Ergebnis der anderen"] = function(T)
		local w, c = group(4)
		start(T, w, c, "tod", "100", 10)
		c[2]:Reload() w:Run(5) T.eq(c[2].ns.round, nil)
		for _ = 1, 400 do act(c) w:Run(0.5) if c[1].ns.round.S.due[2] then break end end
		w:Run(60) c[1].ns.RoundKick(2) w:Run(2) T.ok(not c[1].ns.round.S.gone[2], "zu früh")
		w:Run(35) c[1].ns.RoundKick(2) w:Run(3) T.eq(c[4].ns.round.S.out[2], "kick")
		play(T, w, { c[1], c[3], c[4] }) w:Run(10)
		T.ok(paid(T, c, 10) ~= 2)
	end,
	["Neu geladen und trotzdem gewonnen"] = function(T)
		for i = 1, 40 do
			math.randomseed(i * 71)
			local w, c = group(3)
			start(T, w, c, "hoch", "1", 10)
			c[2].ns.RoundThrow() w:Run(1)
			if c[1].ns.round.S.val[2] == 6 then
				c[2]:Reload() w:Run(3) c[1].ns.RoundThrow() c[3].ns.RoundThrow() w:Run(6)
				if c[1].ns.round.S.phase == "over" then w:Run(8) T.eq(paid(T, c, 10), 2) return end
			end
		end
		T.ok(false, "kein passender Fall")
	end,
	["Gruppe verlassen: das Ergebnis kommt nach"] = function(T)
		local w, c = group(3)
		start(T, w, c, "tod", "100", 10)
		c[2].env.C_PartyInfo.LeaveParty() w:Run(2) T.eq(c[2].ns.round, nil)
		w.hide = nil
		for _ = 1, 400 do act({ c[1], c[3] }) w:Run(0.5) if c[1].ns.round.S.due[2] then break end end
		w:Run(95) c[3].ns.RoundKick(2) w:Run(3) play(T, w, { c[1], c[3] }) w:Run(10)
		T.ok(paid(T, c, 10) ~= 2)
	end,
	["Ein falsches Ergebnis zählt nicht"] = function(T)
		local w, c = group(4)
		start(T, w, c, "tod", "1000", 10)
		local id = c[1].ns.round.id
		c[2].ns.Tell("Anna", "QE", id, 2) w:Run(70) T.eq(stand(c[1], "Bert"), 0, "läuft noch, der Chat entscheidet")
		c[1]:Reload() w:Run(5)
		c[2].ns.Tell("Anna", "QE", id, 2) w:Run(3) T.eq(stand(c[1], "Bert"), 0, "einem allein wird nicht gleich geglaubt")
		c[3].ns.Tell("Anna", "QE", id, 4) w:Run(90) T.eq(stand(c[1], "Bert"), 0) T.eq(stand(c[1], "Dora"), 0, "widersprüchlich")
	end,
	["Vorher gelost zählt nicht"] = function(T)
		for i = 1, 6 do
			math.randomseed(i)
			local w, c = group(3)
			lobby(T, w, c, "tod", "100", 10)
			local tell, held = c[1].ns.Tell, {}
			c[1].ns.Tell = function(to, cmd, ...) if cmd == "QR" then held[#held + 1] = { to, cmd, ... } return end return tell(to, cmd, ...) end
			c[1].ns.RoundStart() c[1].env.RandomRoll(1, 3) w:Run(1)
			c[1].ns.Tell = tell for _, h in ipairs(held) do tell(unpack(h)) end w:Run(6)
			for k = 1, 3 do T.eq(c[k].ns.round.state, "play") T.eq(c[k].ns.round.S.first, w.rolls[2].v) end
		end
	end,
	["Wer die Sitzordnung nicht bestätigt, bleibt draußen"] = function(T)
		local w, c = group(3)
		lobby(T, w, c, "hoch", "1", 10)
		w.drop.Cora = true c[1].ns.RoundStart() w:Run(35)
		T.eq(c[1].ns.round.state, "lobby") T.eq(#c[1].ns.round.seats, 2) T.eq(c[2].ns.round.state, "lobby") T.eq(#c[2].ns.round.seats, 2)
		c[1].ns.RoundStart() w:Run(4) T.eq(c[2].ns.round.state, "play")
	end,
	["Entweder Runde oder Partie mit /roll, nicht beides"] = function(T)
		local w, c = group(3)
		c[1].ns.db.opts.srvRoll = true
		start(T, w, c, "tod", "100", 10)
		c[1].ns.Invite("hoch", "Bert", "1") T.eq(c[1].ns.pending.hoch, nil)
		play(T, w, c) c[1].ns.RoundClose() c[2].ns.RoundClose()
		c[1].ns.Invite("hoch", "Bert", "1") w:Run(2) c[2].ns.Accept((next(c[2].ns.incoming))) w:Run(4) T.ok(c[1].ns.matches.hoch)
		c[1].ns.RoundOpen("hoch", "1") T.eq(c[1].ns.round, nil)
	end,
	["Nachrichtensperre mitten in der Runde: danach geht es einfach weiter"] = function(T)
		local w, c = group(4)
		start(T, w, c, "ein", "2", 10)
		for _ = 1, 5 do act(c) w:Run(0.4) end
		w.lock = true for _ = 1, 50 do act(c) w:Run(0.4) end w.lock = false play(T, w, c) w:Run(10) paid(T, c, 10)
	end,
	["Üben gegen drei gespielte Gegner: kein Gold, nichts verlässt den Rechner"] = function(T)
		local w = W.New() local a = Client.New(w, "Anna", {}) w:Run(20)
		for _, g in ipairs({ { "hoch", "2" }, { "tod", "100" }, { "ein", "1" }, { "kniffel", "k" } }) do
			local sent = #w.sent
			a.ns.RoundBots(g[1], g[2]) T.eq(#a.ns.round.seats, 4) play(T, w, { a }, 4000)
			T.eq(#w.rolls, 0) T.eq(next(a.ns.Mine().tab), nil) T.eq(a.ns.round.state, "over") a.ns.RoundClose() T.eq(a.ns.round, nil)
			for i = sent + 1, #w.sent do T.ok(not tostring(w.sent[i].text or ""):find("Q%u:"), "nichts gesendet") end
		end
	end,
	["Testmodus: Runde um gespieltes Gold, getrennt vom echten Deckel"] = function(T)
		local w = W.New() local a = Client.New(w, "Anna", {}) w:Run(20)
		a.ns.Probe2.Start() a.ns.RoundBots("hoch", "1", 1000) play(T, w, { a }) w:Run(30)
		T.eq(next(a.ns.Mine().tab), nil)
		local r, sum = a.ns.round, 0
		for i = 2, 4 do sum = sum + stand(a, r.seats[i].name) end
		T.eq(sum, r.S.win[1] == 1 and 30 or -10) T.eq(#(a.ns.Deckel.List()), r.S.win[1] == 1 and 3 or 1)
	end,
}
