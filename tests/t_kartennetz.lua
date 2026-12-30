-- Gobbo-Rennen und Blackjack im Netz: Gruppe, Gold, Weggehen, alte Versionen
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local stand = L.stand
local function heard(c, s) for _, t in ipairs(c.notices) do if t:find(s, 1, true) then return true end end return false end
local function group(n, o) local w, c = L.group(n, o) w.limit = true return w, c end
local function lobby(w, c, game, mode, stake, cap)
	c[1].ns.RoundOpen(game, mode, stake and stake * 100, cap and cap * 100) w:Run(2)
	for i = 2, #c do local id = next(c[i].ns.incoming) if id then c[i].ns.Accept(id, true) end if i % 3 == 0 then w:Run(0.5) end end
	w:Run(8)
end
local function start(T, w, c, ...)
	lobby(w, c, ...) T.eq(#c[1].ns.round.seats, #c, "alle da") c[1].ns.RoundStart()
	for _ = 1, 60 do w:Run(0.5) local all = true for _, x in ipairs(c) do all = all and x.ns.round and x.ns.round.state == "play" end if all then return end end
	T.ok(false, "startet nicht")
end
local function act(x)
	local r, N = x.ns.round, x.ns
	if not r or r.state ~= "play" or not N.RoundMine() then return end
	local S = r.S
	if r.game == "rennen" then N.RoundRunner(math.random(6))
	elseif N.RoundCanDeal() then N.RoundDeal()
	elseif N.RoundCanDouble() and math.random(4) == 1 then N.RoundDouble()
	elseif S.bet[r.me] == 1 and S.Points(S.hand[r.me]) >= 16 then N.RoundStay() else N.RoundCard() end
end
local function play(T, w, c, max)
	for _ = 1, max or 900 do
		local on for _, x in ipairs(c) do act(x) on = on or x.ns.round and x.ns.round.state == "play" end
		if not on then return end w:Run(0.5)
	end
	T.ok(false, "wird nicht fertig")
end
-- Alle Paare sind sich einig und bei jedem steht genau, was die Regeln sagen
local function agree(T, c, text) for i = 1, #c do for j = i + 1, #c do T.near(stand(c[i], c[j].name) + stand(c[j], c[i].name), 0, 1e-9, (text or "") .. " " .. c[i].name .. "/" .. c[j].name) end end end
local function split(T, c, stake, seats, win)
	local won = {} for _, i in ipairs(win) do won[seats[i].name] = true end
	local part = math.floor(stake * 10000 / #win) / 10000
	for _, x in ipairs(c) do for _, y in ipairs(c) do if x ~= y then
		local want = (won[x.name] and not won[y.name]) and part or (won[y.name] and not won[x.name]) and -part or 0
		T.near(stand(x, y.name), want, 1e-9, x.name .. "/" .. y.name)
	end end end
end

return {
	["Zu zwanzigst: Rennen, alle sehen dasselbe, die Sieger teilen"] = function(T)
		for seed = 1, 3 do
			math.randomseed(seed)
			local w, c = group(20) start(T, w, c, "rennen", seed == 3 and "3" or "1", 10) play(T, w, c)
			local S = c[1].ns.round.S for _, x in ipairs(c) do T.eq(x.ns.round.S:Result(), S:Result()) end
			w:Run(40) split(T, c, 10, c[1].ns.round.seats, S.win)
		end
	end,
	["Rennen: durch drei geteilt wird auf Kupfer abgerundet, beide Seiten gleich"] = function(T)
		local w, c = group(5) start(T, w, c, "rennen", "1", 1)
		w.force = nil for i, x in ipairs(c) do x.ns.RoundRunner(i <= 3 and 1 or 2) end w:Run(5)
		local S = c[1].ns.round.S T.eq(S.phase, "over") T.ok(#S.win == 3 or #S.win == 2) w:Run(40) split(T, c, 1, c[1].ns.round.seats, S.win)
	end,
	["Den Startwurf macht einer, vorher würfelt nichts"] = function(T)
		local w, c = group(4) start(T, w, c, "rennen", "3")
		local n = #w.rolls w:Run(20) T.eq(#w.rolls, n) for _, x in ipairs(c) do x.ns.RoundRunner(2) end w:Run(3) local f = 0 for k = n + 1, #w.rolls do if w.rolls[k].hi == 50000 then f = f + 1 end end T.eq(f, 1)
		for _, x in ipairs(c) do x.ns.RoundRunner(2) end c[1].env.RandomRoll = function() end w:Run(12) T.eq(c[2].ns.round.S.nr, 3, "der Zweite springt ein")
	end,
	["Blackjack zu siebt: Karten, Halten, Verdoppeln, gebucht nur mit der Bank"] = function(T)
		for seed = 1, 4 do
			math.randomseed(seed)
			local w, c = group(7) start(T, w, c, "black", "5", 10, 300) play(T, w, c) w:Run(40)
			local S, seats, sum = c[1].ns.round.S, c[1].ns.round.seats, 0
			for i = 2, 7 do local x for _, y in ipairs(c) do if y.name == seats[i].name then x = y end end T.near(stand(x, "Anna"), S.net[i] * 10 / 2, 1e-9, seed .. " " .. i) sum = sum + S.net[i] end
			T.ok(sum / 2 <= 30, "Grenze") agree(T, c)
			for i = 2, 7 do for j = 2, 7 do if i ~= j then T.eq(stand(c[i], c[j].name), 0) end end end
		end
	end,
	["Blackjack: Grenze, Risiko und Zahl der Plätze"] = function(T)
		local w, c = group(8)
		T.ok(not c[1].ns.RoundOpen("black", "3", 1000, 8000)) T.ok(heard(c[1], "neun")) T.ok(not c[1].ns.RoundOpen("black", "3", 1000))
		T.eq(c[1].ns.RoundRisk("black", "5", 1000), 10000) T.eq(c[1].ns.RoundRisk("rennen", "3", 1000), 1000) T.eq(c[1].ns.RoundMax("black"), 7) T.eq(c[1].ns.RoundMax("rennen"), 20)
		lobby(w, c, "black", "3", 10, 90) T.eq(#c[1].ns.round.seats, 7, "der Achte passt nicht mehr")
	end,
	["Wer erst Stammtisch 1.2 hat, wird nicht gefragt"] = function(T)
		local w, c = group(3) for _, x in ipairs(c) do if x.ns.players.Cora then x.ns.players.Cora.version = "1.2.0" end end
		c[1].ns.RoundOpen("rennen", "1") w:Run(3) T.eq(c[1].ns.round.asked.Cora, nil) T.ok(next(c[2].ns.incoming)) c[1].ns.RoundLeave() w:Run(3)
		c[1].ns.RoundOpen("bombe", "5") w:Run(1) T.ok(c[1].ns.round.asked.Cora, "Bombe geht weiter")
	end,
	["Weggehen, neu laden, Gruppe verlassen: am Ende sind sich alle einig"] = function(T)
		for _, g in ipairs({ { 7, "rennen", "3" }, { 6, "black", "5", 300 }, { 3, "black", "3", 300 }, { 3, "rennen", "1" } }) do
			for seed = 1, 9 do
				math.randomseed(seed)
				local w, c = group(g[1]) start(T, w, c, g[2], g[3], 10, g[4])
				local at, who, how = math.random(1, 14), math.random(1, g[1]), seed % 3
				for k = 1, 500 do
					if k == at then if how == 0 then c[who].ns.RoundLeave() elseif how == 1 then L.ungroup(w, c[who].name, "leave") else c[who]:Reload() end end
					local on for i, x in ipairs(c) do if k < at or i ~= who then act(x) on = on or x.ns.round and x.ns.round.state == "play" end end w:Run(0.5)
					if k % 10 == 0 then for i, x in ipairs(c) do if i ~= who and x.ns.round then x.ns.RoundKickAll() end end end
					if not on then break end
				end
				w:Run(300) local text = g[2] .. " " .. g[1] .. " Saat " .. seed .. " " .. how
				for i, x in ipairs(c) do if i ~= who then T.ok(x.ns.round == nil or x.ns.round.state == "over", text .. " hängt bei " .. x.name) end end
				agree(T, c, text)
			end
		end
	end,
	["Geht die Bank mitten in der Hand, zahlt sie, geht ein Spieler, zahlt er"] = function(T)
		local w, c = group(3) start(T, w, c, "black", "3", 10, 300)
		repeat if c[1].ns.RoundCanDeal() then c[1].ns.RoundDeal() end w:Run(1) until c[1].ns.round.S.stage == "act" and c[1].ns.round.S.due[2] and c[1].ns.round.S.due[3] or c[1].ns.round.state == "over"
		if c[1].ns.round.state == "over" then return end
		local before = { c[1].ns.round.S.net[2], c[1].ns.round.S.net[3] } local seats = c[1].ns.round.seats
		c[1].ns.RoundLeave() w:Run(60) for i = 2, 3 do local x = c[2].name == seats[i].name and c[2] or c[3] T.near(stand(x, "Anna"), (before[i - 1] + 2) * 10 / 2, 1e-9) end agree(T, c)
	end,
	["Unmögliche Ergebnisse glaubt keiner"] = function(T)
		local w, c = group(4) start(T, w, c, "rennen", "1", 10) local id = c[2].ns.round.id c[2].ns.RoundLeave() w:Run(1)
		for _, bad in ipairs({ "s", "s5", "s2.1", "s1.1", "s1.x", "1", "n0.0.0.0", "s1.5" }) do for _, i in ipairs({ 1, 3, 4 }) do c[i].ns.Tell(c[2].name, "QE", id, bad) end w:Run(3) T.eq(c[2].ns.Mine().rounds[id].win, nil, bad) end
	end,
	["Üben allein: Rennen und Blackjack bis zum Ende, nichts geht raus"] = function(T)
		for _, g in ipairs({ { "rennen", "1", 8 }, { "rennen", "3", 8 }, { "black", "3", 4 }, { "black", "10", 4 } }) do
			local w = W.New() local a = Client.New(w, "Anna", {}) w:Run(10) local rolls = #w.rolls
			T.ok(a.ns.RoundBots(g[1], g[2])) w:Run(1) T.eq(#a.ns.round.seats, g[3])
			if g[1] == "black" then T.eq(a.ns.round.S.opt.bank, 2) T.ok(not a.ns.RoundCanDeal()) end
			play(T, w, { a }) T.eq(a.ns.round.state, "over") T.eq(#w.rolls, rolls)
		end
	end,
	["Zu zweit: Ein erfundenes Ergebnis vom anderen bucht niemand, solange die Runde läuft"] = function(T)
		for _, g in ipairs({ { "rennen", "1", nil, "s2" }, { "black", "10", 300, "n-40.40" }, { "roulette", "10", 300, "n-300.300" } }) do
			local w, c = group(2) start(T, w, c, g[1], g[2], 5, g[3]) local r = c[1].ns.round
			if g[1] == "black" then c[1].ns.RoundDeal() elseif g[1] == "rennen" then c[1].ns.RoundRunner(1) end w:Run(62)
			for _ = 1, 4 do c[2].ns.Tell("Anna", "QE", r.id, g[4]) w:Run(35) end
			T.eq(stand(c[1], "Bert"), 0, g[1]) T.eq(r.state, "play", g[1])
		end
	end,
	["Wer aus Blackjack oder Roulette geht, rechnet seinen Stand selbst aus"] = function(T)
		for seed = 1, 12 do
			math.randomseed(seed) local n = seed % 3 + 2 local w, c = group(n) local me = seed % 2 + 1
			start(T, w, c, "black", "10", 5, 300) local r = c[me].ns.round local id = r.id
			for _ = 1, 400 do if r.S.nr >= 3 and (seed % 4 < 2 or r.S.stage == "act") then break end for _, x in ipairs(c) do act(x) end w:Run(0.5) end
			c[me].ns.RoundLeave() w:Run(1) local win = c[me].ns.Mine().rounds[id].win T.ok(win, "steht gleich fest")
			local liar = c[3 - me] liar.ns.Tell(c[me].name, "QE", id, me == 1 and "n-40.40" .. (".0"):rep(n - 2) or "n40.-40" .. (".0"):rep(n - 2)) w:Run(2)
			play(T, w, c) w:Run(100)
			for i, x in ipairs(c) do if i ~= me then T.near(stand(c[me], x.name), -stand(x, c[me].name), 1e-6, "Saat " .. seed .. " " .. x.name) end end
		end
	end,
	["Wer schon gegangen ist, gibt anderen keine unfertigen Stände weiter"] = function(T)
		math.randomseed(4) local w, c = group(3) start(T, w, c, "black", "5", 10, 300) local id = c[1].ns.round.id
		for _ = 1, 8 do for _, x in ipairs(c) do act(x) end w:Run(0.5) end c[2].ns.RoundLeave() w:Run(2) T.ok(c[2].ns.Mine().rounds[id].win)
		local got local old = c[2].ns.Tell c[2].ns.Tell = function(n, k, ...) if k == "QE" then got = true end return old(n, k, ...) end c[2].ns.OnRound("Cora", "QF", id) T.eq(got, nil)
	end,
	["Fehlt beim Blackjack eine Zeile im Chat, wird nichts Falsches gebucht"] = function(T)
		local late = 0
		for seed = 1, 24 do
			math.randomseed(seed) local w, c = group(5) start(T, w, c, "black", "3", 10, 300)
			local at, miss = math.random(3, 14), nil local v = c[seed % 2 == 0 and 3 or 1] local ev, id = v.Event, c[2].ns.round.id
			v.Event = function(self, e, a, ...) if miss and e == "CHAT_MSG_SYSTEM" and a:find("würfelt") then miss = nil return end return ev(self, e, a, ...) end
			for k = 1, 500 do if k == at then miss = true end for _, x in ipairs(c) do act(x) end w:Run(0.5) if k % 10 == 0 then c[2].ns.RoundKickAll() end if c[2].ns.round.state == "over" then break end end
			w:Run(200) local a, b = v.ns.Mine().rounds[id].win, c[2].ns.Mine().rounds[id].win T.ok(b) if not a then late = late + 1 else T.eq(a, b, "Saat " .. seed) end
		end
		T.ok(late < 3, late .. " ohne Ergebnis")
	end,
	["Kommt eine Karte erst nach dem zweiten Tippen an, zählt nur eine"] = function(T)
		local n = 0
		for seed = 1, 30 do
			math.randomseed(seed) local w, c = group(3) start(T, w, c, "black", "3", 10, 300) c[1].ns.RoundDeal() w:Run(1)
			local b, S = c[2], c[2].ns.round.S
			if S.due[2] and S.Points(S.hand[2]) <= 10 then
				local roll = w.Roll w.Roll = function(self, ...) local k = #self.mail roll(self, ...) for i = k + 1, #self.mail do self.mail[i].at = self.now + 6 end end
				b.ns.RoundCard() w:Run(5.2) T.ok(b.ns.RoundCard()) w:Run(8) T.eq(#S.hand[2], 3) T.eq(#c[1].ns.round.S.hand[2], 3) n = n + 1 if n == 3 then break end
			end
		end
		T.eq(n, 3)
	end,
	["Neu geladen vor dem Austeilen, dann von Hand das Zeichen zum Verdoppeln gewürfelt: Die Buchung kommt trotzdem an"] = function(T)
		local n = 0
		for seed = 1, 20 do
			math.randomseed(seed) local w, c = group(3) start(T, w, c, "black", "3", 10, 300) local A = c[1].ns.round local id = A.id T.eq(A.S.stage, "deal")
			local me for i, s in ipairs(A.seats) do if s.name == "Bert" then me = i end end
			c[2]:Reload() w:Run(3) c[1].ns.RoundDeal() w:Run(2)
			if A.S.due[me] then
				c[2].env.RandomRoll(1, A.S:Sign(2, me)) w:Run(2) T.eq(A.S.bet[me], 2)
				for k = 1, 700 do for _, i in ipairs({ 1, 3 }) do act(c[i]) if k % 10 == 0 and c[i].ns.round then c[i].ns.RoundKickAll() end end w:Run(0.5) if A.state == "over" then break end end
				T.eq(A.state, "over") T.eq(A.S.net[me], -4) w:Run(120)
				T.near(stand(c[2], "Anna"), -20, 1e-9, "zwei Einsätze") agree(T, c) n = n + 1 if n == 3 then break end
			end
		end
		T.eq(n, 3)
	end,
	["Neu geladen: Mehr als eine verdoppelte Hand glaubt keiner, auch wenn es alle melden"] = function(T)
		math.randomseed(1) local w, c = group(3) start(T, w, c, "black", "3", 10, 300) local id, me = c[1].ns.round.id for i, s in ipairs(c[1].ns.round.seats) do if s.name == "Bert" then me = i end end
		c[2]:Reload() w:Run(3) local net = { 0, 0, 0 } net[1], net[me] = 5, -5 for _, i in ipairs({ 1, 3 }) do c[i].ns.Tell("Bert", "QE", id, "n" .. table.concat(net, ".")) end w:Run(5) T.eq(c[2].ns.Mine().rounds[id].win, nil)
		net[1], net[me] = 4, -4 for _, i in ipairs({ 1, 3 }) do c[i].ns.Tell("Bert", "QE", id, "n" .. table.concat(net, ".")) end w:Run(5) T.ok(c[2].ns.Mine().rounds[id].win)
	end,
	["Neu geladen und dann eine neue Runde: Die alte ist damit aufgegeben"] = function(T)
		math.randomseed(2) local w, c = group(5) c[1].ns.RoundOpen("black", "5", 1000, 30000) w:Run(2)
		for i = 2, 3 do c[i].ns.Accept((next(c[i].ns.incoming)), true) w:Run(0.3) end w:Run(9) c[1].ns.RoundStart() w:Run(8) local A = c[1].ns.round T.eq(A.state, "play")
		c[3]:Reload() w:Run(6) T.ok(A.S.live[3]) c[4].ns.RoundOpen("black", "3", 1000, 30000) w:Run(3)
		for id, v in pairs(c[3].ns.incoming) do if v.from == "Dora" then c[3].ns.Accept(id, true) end end w:Run(3) T.ok(not A.S.live[3]) T.ok(c[3].ns.round and c[3].ns.round.state ~= "play")
	end,
	["Zwei eröffnen gleichzeitig Blackjack: Keiner wird ungefragt vom Bankhalter zum Mitspieler"] = function(T)
		local w, c = group(3) c[1].ns.RoundOpen("black", "10", 500, 4500) c[2].ns.RoundOpen("black", "10", 500, 4500) w:Run(6)
		for i = 1, 2 do T.eq(#c[i].ns.round.seats, 1) T.eq(c[i].ns.round.me, 1) T.ok(next(c[i].ns.incoming), "Einladung zu sehen") end
		c[2].ns.Accept((next(c[2].ns.incoming)), true) w:Run(4) T.eq(#c[1].ns.round.seats, 2)
	end,
	["Fliegt die Bank im Moment ihres Wurfs aus der Gruppe, zählt er nicht: Die anderen haben ihn nicht gesehen"] = function(T)
		math.randomseed(4) local w, c = group(3) start(T, w, c, "black", "3", 10, 300) local S = c[1].ns.round.S
		L.ungroup(w, "Anna") c[1].env.RandomRoll(1, S:Give()) w:Run(0.4) T.eq(S.stage, "deal") T.eq(c[2].ns.round.S.stage, "deal")
	end,
}
