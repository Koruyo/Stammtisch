-- Große Runden im Netz: bis zu zwanzig Leute über den Gruppenkanal, Weggehen, Gold, alte Versionen
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local stand, G = L.stand, 10000
local function heard(c, s) for _, t in ipairs(c.notices) do if t:find(s, 1, true) then return true end end return false end
local function group(n, o)
	local w, c = L.group(n, o) w.limit = true
	return w, c
end
-- alle bis auf skip machen mit, jeder braucht etwas anders lang
local function lobby(w, c, game, mode, stake, cap, skip)
	c[1].ns.RoundOpen(game, mode, stake and stake * 100, cap and cap * 100)
	w:Run(2)
	for i = 2, #c do if not (skip and skip[i]) then local id = next(c[i].ns.incoming) if id then c[i].ns.Accept(id, true) end if i % 3 == 0 then w:Run(0.5) end end end
	w:Run(8)
end
local function start(T, w, c, ...)
	lobby(w, c, ...)
	T.eq(#c[1].ns.round.seats, #c, "alle da")
	c[1].ns.RoundStart()
	for _ = 1, 60 do w:Run(0.5) local all = true for _, x in ipairs(c) do all = all and x.ns.round and x.ns.round.state == "play" end if all then break end end
	for i, x in ipairs(c) do T.eq(x.ns.round and x.ns.round.state, "play", x.name) T.eq(x.ns.round.me, x == c[1] and 1 or x.ns.round.me, i) end
end
local function act(x)
	local r = x.ns.round
	if not r or r.state ~= "play" then return end
	local S, N = r.S, x.ns
	if r.game == "bombe" then
		if N.RoundMine() then local j repeat j = math.random(#r.seats) until j ~= r.me and S.live[j] N.RoundPass(j) end
	elseif r.game == "lava" then
		if N.RoundMine() then local f repeat f = math.random(16) until S.floor[f] N.RoundPick(f) end
	elseif r.me == (r.bank or 1) then if N.RoundMine() then N.RoundSpin() end
	elseif N.RoundMine() then N.RoundBet(math.random(50)) end
end
local function play(T, w, c, max)
	for _ = 1, max or 900 do
		local on
		for _, x in ipairs(c) do act(x) on = on or x.ns.round and x.ns.round.state == "play" end
		if not on then return end
		w:Run(0.5)
	end
	T.ok(false, "wird nicht fertig")
end
-- jeder Verlierer schuldet dem Sieger genau den Einsatz, sonst nichts
local function paid(T, c, stake)
	local win
	for i, x in ipairs(c) do if stand(x, c[i % #c + 1].name) > 0 then win = i end end
	T.ok(win, "einer bekommt")
	for i, x in ipairs(c) do for j, y in ipairs(c) do if i ~= j then T.eq(stand(x, y.name), i == win and stake or j == win and -stake or 0, x.name .. "/" .. y.name) end end end
	return win
end
-- Stand mit der Bank, Platz für Platz
local function banked(T, c, stake)
	local sum = 0
	for i = 2, #c do
		local a, b = stand(c[i], c[1].name), stand(c[1], c[i].name)
		T.ok(math.abs(a + b) < 1e-6, c[i].name .. " " .. a .. "/" .. b)
		sum = sum + a
		for j = 2, #c do if i ~= j then T.eq(stand(c[i], c[j].name), 0) end end
	end
	return sum
end

return {
	["Zu zwanzigst: Bombe um Gold, jeder schuldet dem Sieger den Einsatz"] = function(T)
		local w, c = group(20)
		start(T, w, c, "bombe", "5", 10) play(T, w, c) w:Run(40)
		paid(T, c, 10)
	end,
	["Zu zwanzigst: Lavaboden, alle sehen dasselbe"] = function(T)
		local w, c = group(20)
		start(T, w, c, "lava", "g", 10)
		play(T, w, c)
		for _, x in ipairs(c) do T.eq(x.ns.round.S.win[1], c[1].ns.round.S.win[1]) for f = 1, 16 do T.eq(x.ns.round.S.floor[f], c[1].ns.round.S.floor[f]) end end
		w:Run(40) paid(T, c, 10)
	end,
	["Zu zwanzigst: Roulette, gebucht wird nur mit der Bank und nie über ihre Grenze"] = function(T)
		local w, c = group(20)
		start(T, w, c, "roulette", "3", 10, 400)
		T.eq(c[7].ns.round.S.opt.cap, 40) play(T, w, c) w:Run(40)
		T.ok(banked(T, c, 10) <= 400) local S = c[1].ns.round.S
		for i = 2, 20 do local k = c[i].ns.round.me T.eq(stand(c[i], "Anna"), S.net[k] * 10) end
	end,
	["Der Start dauert zu zwanzigst nur Sekunden und WoW drosselt nichts"] = function(T)
		local w, c = group(20)
		lobby(w, c, "bombe", "5") local t = w.now
		c[1].ns.RoundStart()
		repeat w:Run(0.25) until c[20].ns.round.state == "play" or w.now > t + 30
		T.ok(w.now - t < 8, "nach " .. w.now - t) T.eq(w.choked, nil)
	end,
	["Nachrichten gehen verloren, trotzdem sitzen am Ende alle gleich"] = function(T)
		math.randomseed(5)
		local w, c = group(12)
		local send = w.Send
		w.Send = function(self, ...) local n = #self.mail local r = send(self, ...) for i = #self.mail, n + 1, -1 do if self.mail[i].ev[1] == "CHAT_MSG_ADDON" and math.random(4) == 1 then table.remove(self.mail, i) end end return r end
		c[1].ns.RoundOpen("lava", "w", 1000)
		for _ = 1, 20 do w:Run(1) for i = 2, 12 do local id = next(c[i].ns.incoming) if id then c[i].ns.Accept(id, true) end end end
		T.eq(#c[1].ns.round.seats, 12)
		for _ = 1, 4 do if c[1].ns.round.state == "lobby" then c[1].ns.RoundStart() end w:Run(35) end
		for i = 1, 12 do T.eq(c[i].ns.round.state, "play", i) end
		play(T, w, c) w:Run(60) paid(T, c, 10)
	end,
	["Bombe und Lavaboden brauchen drei, Roulette reichen zwei"] = function(T)
		local w, c = group(2)
		lobby(w, c, "bombe", "5") c[1].ns.RoundStart() T.eq(c[1].ns.round.state, "lobby") T.ok(heard(c[1], "mindestens drei"))
		c[1].ns.RoundLeave() w:Run(3) T.eq(c[2].ns.round, nil)
		start(T, w, c, "roulette", "3") play(T, w, c)
	end,
	["Mit einer älteren Version kommt keine Einladung an"] = function(T)
		local w, c = group(4, { nil, nil, nil, { tag = "v1.1.1" } })
		lobby(w, c, "bombe", "5") T.eq(#c[1].ns.round.seats, 3) T.eq(next(c[4].ns.incoming), nil)
		w, c = group(2, { nil, { tag = "v1.1.1" } })
		c[1].ns.RoundOpen("bombe", "5") T.eq(c[1].ns.round, nil) T.ok(heard(c[1], "Stammtisch 1.2"))
	end,
	["Absagen, gehen, auflösen, und wer nur zuhört, bekommt nichts"] = function(T)
		local w, c = group(8)
		lobby(w, c, "lava", "g", nil, nil, { [7] = true, [8] = true })
		c[7].ns.Decline((next(c[7].ns.incoming))) w:Run(3) T.eq(c[1].ns.round.nope, 1) T.eq(c[8].ns.round, nil)
		c[3].ns.RoundLeave() w:Run(6) T.eq(#c[1].ns.round.seats, 5) for i = 2, 6 do if i ~= 3 then T.eq(#c[i].ns.round.seats, 5) end end
		c[1].ns.RoundAsk() w:Run(3) T.ok(next(c[3].ns.incoming), "darf wieder gefragt werden")
		c[1].ns.RoundLeave() w:Run(3) for i = 2, 8 do T.eq(c[i].ns.round, nil) T.eq(next(c[i].ns.incoming), nil) end
	end,
	["Wer schon in einer Runde ist, wird nicht gestört"] = function(T)
		local w, c = group(6)
		lobby(w, c, "bombe", "5", nil, nil, { [6] = true }) T.eq(c[6].ns.RoundOpen("lava", "g"), true) w:Run(8)
		for i = 1, 5 do T.eq(c[i].ns.round.game, "bombe") T.eq(next(c[i].ns.incoming), nil) end
	end,
	["Fremde: ohne Gold egal, mit Gold bleibt nur der Neue draußen"] = function(T)
		-- Emil ist nicht in der Gilde, nur mit Anna befreundet
		local function strange()
			local w, c = group(5, { nil, nil, nil, nil, { guild = false } })
			c[1].ns.Mine().friends.Emil = { state = "ok", since = 1 } c[5].ns.Mine().friends.Anna = { state = "ok", since = 1 }
			c[1].ns.GreetFriends() c[5].ns.GreetFriends() w:Run(10)
			return w, c
		end
		local w, c = strange()
		start(T, w, c, "bombe", "5") play(T, w, c)
		w, c = strange()
		lobby(w, c, "bombe", "5", 10) w:Run(5) T.eq(#c[1].ns.round.seats, 4) T.eq(c[5].ns.round, nil) T.ok(heard(c[5], "müssen sich alle kennen")) for i = 2, 4 do T.eq(#c[i].ns.round.seats, 4) end
	end,
	["Roulette: Grenze der Bank und Risiko der Mitspieler werden geprüft"] = function(T)
		local w, c = group(3)
		T.ok(not c[1].ns.RoundOpen("roulette", "3", 1000, 900)) T.ok(heard(c[1], "mindestens"))
		T.ok(not c[1].ns.RoundOpen("roulette", "3", 1000)) c[1].money = 50 * G
		T.ok(not c[1].ns.RoundOpen("roulette", "3", 1000, 6000)) T.ok(heard(c[1], "nicht dabei"))
		T.eq(c[1].ns.RoundRisk("roulette", "10", 1000), 10000) T.eq(c[1].ns.RoundRisk("bombe", "10", 1000), 1000)
		c[1].money = 1000 * G c[2].money = 25 * G c[3].ns.db.opts.goldMax = 25
		T.ok(c[1].ns.RoundOpen("roulette", "3", 1000, 6000)) w:Run(3) T.eq(next(c[3].ns.incoming), nil, "3 mal 10 ist über seiner Grenze")
		local i = c[2].ns.incoming[(next(c[2].ns.incoming))] T.eq(i.cap, 6000) T.eq(i.risk, 3000) c[2].ns.Accept(i.id, true) T.eq(c[2].ns.round, nil) T.ok(heard(c[2], "nicht dabei"))
	end,
	["Wer geht, zahlt, der Rest spielt weiter"] = function(T)
		local w, c = group(10)
		start(T, w, c, "bombe", "10", 10)
		c[4].ns.RoundLeave() c[9].ns.RoundLeave() w:Run(1) L.ungroup(w, c[6].name, "leave") w:Run(8)
		T.eq(c[1].ns.round.S.gone[c[2].ns.round.me], nil) play(T, w, c) w:Run(80)
		local win = paid(T, c, 10) T.ok(win ~= 4 and win ~= 9 and win ~= 6)
	end,
	["Wer im Augenblick des Endes geht, dem sagt es keiner: Er fragt von selbst nach"] = function(T)
		local w, c = group(8)
		start(T, w, c, "bombe", "10", 10)
		c[4].ns.RoundLeave() w:Run(1)
		-- so sieht es aus, wenn die Runde bei den anderen einen Wimpernschlag vorher zu Ende war: Keiner meldet sich bei ihm
		local quiet = true
		for i, x in ipairs(c) do local tell = x.ns.Tell x.ns.Tell = function(to, cmd, ...) if not (quiet and cmd == "QE" and to == c[4].name) then return tell(to, cmd, ...) end end end
		play(T, w, c) w:Run(2)
		local id = c[1].ns.round.id T.ok(c[1].ns.Mine().rounds[id].win) T.eq(c[4].ns.Mine().rounds[id].win, nil)
		quiet = false w:Run(200) paid(T, c, 10)
	end,
	["Dieselbe Bank kann gleich die nächste Runde öffnen, auch während die Deckel verglichen werden"] = function(T)
		math.randomseed(3)
		local w, c = group(20)
		start(T, w, c, "roulette", "3", 10, 400) play(T, w, c)
		w:Run(14) for _, x in ipairs(c) do x.ns.RoundClose() end
		start(T, w, c, "roulette", "3", 10, 400)
	end,
	["Nachrichten an die Gruppe bleiben in ihrer Reihenfolge, auch vor einer vollen Leitung"] = function(T)
		local w, c = group(3)
		for i = 1, 30 do c[1].ns.Tell(c[2].name, "XX", i) end
		local n = #w.sent for i = 1, 4 do c[1].ns.TellGroup("YY", i) end w:Run(20)
		local l = {} for i = n + 1, #w.sent do local k = w.sent[i].text:match("YY:(%d)") if k then l[#l + 1] = k end end
		T.eq(table.concat(l), "1234")
	end,
	["Fehlt einem eine Zeile im Chat, fragt er nach und hängt nicht"] = function(T)
		for _, g in ipairs({ { 12, "bombe", "5" }, { 12, "lava", "g" }, { 10, "roulette", "5", 400 } }) do
			for seed = 1, 4 do
				math.randomseed(seed)
				local w, c = group(g[1]) start(T, w, c, g[2], g[3], 10, g[4])
				local at, miss, event = math.random(3, 20), nil, c[3].Event
				c[3].Event = function(self, e, a, ...) if miss and e == "CHAT_MSG_SYSTEM" and a:find("würfelt") then miss = nil return end return event(self, e, a, ...) end
				for k = 1, 500 do
					if k == at then miss = true end
					for _, x in ipairs(c) do act(x) end w:Run(0.5)
					if k % 10 == 0 then c[2].ns.RoundKickAll() end
					if c[1].ns.round.state == "over" and c[2].ns.round.state == "over" then break end
				end
				w:Run(300)
				T.eq(c[3].ns.round and c[3].ns.round.state, "over", g[2] .. " " .. seed)
				for i = 1, #c do for j = i + 1, #c do T.near(stand(c[i], c[j].name) + stand(c[j], c[i].name), 0, 1e-6, g[2] .. " " .. seed .. " " .. c[i].name .. "/" .. c[j].name) end end
			end
		end
	end,
	["Wer geht, während die Lava kommt, würfelt nicht für sich allein weiter"] = function(T)
		local tot = 0
		for seed = 1, 12 do
			math.randomseed(seed)
			local w, c = group(5) start(T, w, c, "lava", "w", 10)
			for _, x in ipairs(c) do act(x) end w:Run(0.2)
			if c[1].ns.round.state == "play" and c[1].ns.round.S.wait == "lava" then
				local id = c[1].ns.round.id
				L.ungroup(w, c[1].name, "leave") tot = tot + 1
				for _ = 1, 300 do for i = 2, 5 do act(c[i]) end w:Run(0.5) if c[2].ns.round.state == "over" then break end end w:Run(150)
				T.eq(c[1].ns.Mine().rounds[id].win, c[2].ns.Mine().rounds[id].win, "Runde " .. seed)
			end
		end
		T.ok(tot > 3)
	end,
	["Roulette zu zweit übrig: Wer mit offenem Einsatz die Gruppe verlässt, bucht dasselbe wie die Bank"] = function(T)
		for seed = 1, 4 do
			math.randomseed(seed)
			local w, c = group(3) start(T, w, c, "roulette", "3", 10, 400)
			c[2].ns.RoundLeave() w:Run(1) c[3].ns.RoundBet(39) w:Run(1) L.ungroup(w, c[3].name, "leave")
			w:Run(1) c[1].ns.RoundSpin() w:Run(8) for _ = 1, 60 do act(c[1]) w:Run(0.5) end w:Run(200)
			T.near(stand(c[1], c[3].name) + stand(c[3], c[1].name), 0, 1e-6, "Runde " .. seed)
		end
	end,
	["Schickt der Gastgeber verschiedene Grenzen, startet die Runde nicht"] = function(T)
		local w, c = group(4)
		lobby(w, c, "roulette", "3", 10, 400) T.eq(#c[1].ns.round.seats, 4)
		c[3].ns.round.cap = 90000 c[1].ns.RoundStart() w:Run(45)
		local n = 0 for _, x in ipairs(c) do if x.ns.round and x.ns.round.state == "play" then n = n + 1 T.ok(x ~= c[3]) end end
		T.ok(n ~= 4)
	end,
	["Neu geladen: das Ergebnis kommt nach, auch beim Roulette"] = function(T)
		for _, g in ipairs({ { "lava", "g" }, { "roulette", "3" } }) do
			local w, c = group(9)
			start(T, w, c, g[1], g[2], 10, g[1] == "roulette" and 400 or nil)
			for _ = 1, 3 do for _, x in ipairs(c) do act(x) end w:Run(1) end
			local alive = c[1].ns.round and c[1].ns.round.state == "play" c[5]:Reload() w:Run(5) T.eq(c[5].ns.round, nil)
			for _ = 1, 400 do
				for i, x in ipairs(c) do if i ~= 5 then act(x) end end w:Run(0.5)
				if not c[1].ns.round or c[1].ns.round.state ~= "play" then break end
				c[2].ns.RoundKickAll()
			end
			T.eq(c[1].ns.round.state, "over") w:Run(100) T.eq(next(c[5].ns.Mine().rounds) ~= nil, true)
			if g[1] == "lava" then paid(T, c, 10) else banked(T, c, 10) for _, e in pairs(c[5].ns.Mine().rounds) do T.ok(e.win) end end
		end
	end,
	["Mehrere, die schlafen, fliegen zusammen raus"] = function(T)
		local w, c = group(8)
		start(T, w, c, "lava", "g", 10)
		for i = 1, 4 do act(c[i]) end w:Run(20) c[1].ns.RoundKickAll() w:Run(2) for i = 1, 8 do T.eq(c[1].ns.round.S.gone[i], nil) end
		w:Run(25) c[1].ns.RoundKickAll() w:Run(4) local n = 0 for i = 1, 8 do if c[2].ns.round.S.out[i] == "kick" then n = n + 1 end end T.eq(n, 4)
		play(T, w, { c[1], c[2], c[3], c[4] }) w:Run(40) T.ok(paid(T, c, 10) <= 4)
	end,
	["Im Ladebildschirm rausgeflogen: danach sehen es alle gleich"] = function(T)
		local w, c = group(5)
		start(T, w, c, "bombe", "5", 10)
		local at = c[1].ns.round.S.turn
		local x = at % 5 + 1
		w.hold[c[x].name] = w.now + 47
		w.force = { 1, 5 } c[at].ns.RoundPass(x) w:Run(43)
		local k = at % 5 + 2 if k > 5 then k = 1 end
		if k == x then k = k % 5 + 1 end
		T.eq(c[k].ns.round.S.turn, x) c[k].ns.RoundKickAll() w:Run(6)
		T.eq(c[k].ns.round.S.out[x], "kick") T.eq(c[x].ns.round.S.out[x], "kick")
		play(T, w, c) w:Run(40) paid(T, c, 10)
	end,
	["Den Lavawurf macht einer, fällt er aus, der nächste"] = function(T)
		local w, c = group(5)
		start(T, w, c, "lava", "g")
		local n = #w.rolls w:Run(20) T.eq(#w.rolls, n, "vor der Wahl würfelt nichts")
		for i = 1, 5 do act(c[i]) end w:Run(2.5) local lava = 0 for k = n + 1, #w.rolls do if w.rolls[k].hi == 50000 then lava = lava + 1 end end T.eq(lava, 1)
		if c[1].ns.round.state ~= "play" then return end
		for _, x in ipairs(c) do act(x) end c[1].env.RandomRoll = function() end w:Run(12)
		T.ok(c[2].ns.round.S.nr > 2 or c[2].ns.round.state == "over")
	end,
	["Beim Roulette dreht nur die Bank, geht sie, zählt der Stand"] = function(T)
		local w, c = group(6)
		start(T, w, c, "roulette", "10", 10, 400)
		local n = #w.rolls w:Run(20) T.eq(#w.rolls, n) for i = 2, 6 do c[i].ns.RoundBet(38) end w:Run(2) T.eq(#w.rolls, n + 5, "noch nicht gedreht")
		c[1].ns.RoundSpin() w:Run(2) T.eq(c[3].ns.round.S.nr, 2) for i = 2, 6 do c[i].ns.RoundBet(39) end w:Run(1)
		c[1].ns.RoundLeave() w:Run(30) for i = 2, 6 do T.eq(c[i].ns.round.state, "over") T.eq(math.abs(stand(c[i], "Anna")), 10) end banked(T, c, 10)
	end,
	["Ein Einsatz, der zu spät kommt, zählt nicht für die nächste Drehung"] = function(T)
		local w, c = group(3)
		start(T, w, c, "roulette", "3")
		c[2].ns.RoundBet(38) w:Run(1) c[1].ns.RoundSpin() c[3].ns.RoundBet(39) w:Run(1)
		T.eq(c[1].ns.round.S.nr, 2) T.eq(next(c[1].ns.round.S.bets), nil)
	end,
	["Üben gegen sieben Gobbos, nichts geht raus"] = function(T)
		for _, g in ipairs({ { "bombe", "5" }, { "bombe", "10" }, { "lava", "g" }, { "lava", "w" }, { "roulette", "3" } }) do
			local w = W.New() local a = Client.New(w, "Anna", {}) w:Run(10)
			local rolls = #w.rolls
			local function sent() local n = 0 for _, m in ipairs(w.sent) do if m.prefix == "GPHN4" then n = n + 1 end end return n end
			T.ok(a.ns.RoundBots(g[1], g[2])) w:Run(1) T.eq(#a.ns.round.seats, 8)
			if g[1] == "roulette" then T.eq(a.ns.round.S.opt.bank, 2) T.eq(a.ns.RoundCanSpin(), false) end
			play(T, w, { a }) T.eq(a.ns.round.state, "over") T.eq(#w.rolls, rolls) T.eq(sent(), 0)
		end
	end,
	["Im Testmodus wird auch gegen die Gobbos gebucht"] = function(T)
		for _, g in ipairs({ { "bombe", "5" }, { "roulette", "10" } }) do
			local w = W.New() local a = Client.New(w, "Anna", {}) w:Run(5) a.ns.Probe2.Start()
			a.ns.RoundBots(g[1], g[2], 1000) w:Run(1) local r = a.ns.round T.eq(r.stake, 1000) play(T, w, { a }) w:Run(2)
			local sum = 0 for i = 2, 8 do T.ok(a.ns.IsTest(r.seats[i].name), r.seats[i].name) sum = sum + stand(a, r.seats[i].name) end
			if g[1] == "bombe" then T.eq(sum, r.S.win[1] == 1 and 70 or -10) else T.eq(sum, r.S.net[1] * 10) T.eq(sum, stand(a, r.seats[2].name)) end
			a.ns.Probe2.Stop()
		end
	end,
	["Zeichen im Chat, die keine Würfe sind, blendet das Addon während der Runde aus"] = function(T)
		local w, c = group(4)
		start(T, w, c, "lava", "g")
		local hide = c[1].ns.RoundHides
		local function line(who, v, max) return ("%s würfelt. Ergebnis: %d (1-%d)"):format(who, v, max) end
		T.ok(hide(line("Bert", 1, 105))) T.ok(hide(line("Bert", 1, 2000))) T.ok(hide(line("Bert", 1, 4711)))
		T.ok(not hide(line("Bert", 7, 50000)), "die Lava ist ein echter Wurf") T.ok(not hide(line("Bert", 7, 100))) T.ok(not hide(line("Zora", 1, 105)), "spielt nicht mit") T.ok(not hide("Hallo"))
		play(T, w, c) for _, x in ipairs(c) do x.ns.RoundClose() end T.ok(not hide(line("Bert", 1, 105)))
	end,
	["Ergebnisse, die nicht sein können, glaubt keiner"] = function(T)
		local w, c = group(4)
		start(T, w, c, "roulette", "3", 10, 400)
		local id = c[1].ns.round.id c[2]:Reload() w:Run(5)
		local e = c[2].ns.Mine().rounds[id]
		for _, s in ipairs({ "2", "n1.1.1.1", "n-50.50.0.0", "n0.0.0", "nx.0.0.0", "n0.0.0.0.0", "n0.5.-0.5.0" }) do for _, i in ipairs({ 1, 3, 4 }) do c[i].ns.Tell(c[2].name, "QE", id, s) end w:Run(3) T.eq(e.win, nil, s) end
	end,
}
