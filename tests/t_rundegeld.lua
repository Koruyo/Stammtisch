-- Runden um Gold: Schummeln, Weglaufen, Neuladen. Funde der unabhängigen Prüfung.
local W = assert(loadfile("tests/wow.lua"))()
local Client = assert(loadfile("tests/client.lua"))(W)
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)

local function round(T, n, game, mode, stake, seed)
	math.randomseed(seed or 5)
	local w, c = L.group(n)
	T.ok(L.start(w, c, game, mode, stake), "gestartet")
	return w, c, c[1].ns.round.id
end
-- wer dran ist, wirft genau v
local function throw(w, c, v)
	for _, x in ipairs(c) do if x.ns.RoundMine() then w.force = { v } x.ns.RoundThrow() w:Run(1) return x end end
end
local function play(w, c, n)
	for _ = 1, n or 400 do
		local busy = false
		for _, x in ipairs(c) do if x.ns.RoundLive() then busy = true x.ns.RoundThrow() end end
		if not busy then return end
		w:Run(0.5)
	end
end
-- win hat gewonnen, alle in losers zahlen ihm, sonst schuldet keiner etwas
local function booked(T, c, win, losers, v)
	for _, a in ipairs(c) do for _, b in ipairs(c) do if a ~= b then
		local want = 0
		if a == win and losers[b.name] then want = v elseif b == win and losers[a.name] then want = -v end
		T.eq(L.stand(a, b.name), want, a.name .. " über " .. b.name)
	end end end
end

return {
	["Zu zweit mit /roll: ein getipptes /roll 2001 gleich nach der Freigabe zählt nicht"] = function(T)
		for s = 1, 4 do
			math.randomseed(s)
			local w, c = L.group(2)
			c[1].ns.Invite("hoch", "Bert", "2", 1000, true) w:Run(2) c[2].ns.Accept((next(c[2].ns.incoming)), true) w:Run(4)
			local first = c[1].ns.matches.hoch.turn == 1 and 1 or 2
			c[3 - first].env.RandomRoll(1, 2001) w:Run(s % 2 == 0 and 130 or 1)
			w.force = { 6, 6 } c[first].ns.Play("hoch", "w") w:Run(3)
			T.eq(c[first].ns.matches.hoch.state, "play")
			T.eq(L.stand(c[1], "Bert"), 0) T.eq(L.stand(c[2], "Anna"), 0)
		end
	end,
	["Alte Würfe zählen nicht, auch wenn die Bereit-Zahl dieselbe ist"] = function(T)
		local w, c, id = round(T, 2, "hoch", "1")
		play(w, c) c[1].ns.RoundClose() c[2].ns.RoundClose() w:Run(40)
		local dice = c[1].ns.DiceSeed
		for i = 1, 2 do c[i].ns.DiceSeed = function() return 7 end end
		T.ok(L.start(w, c, "hoch", "1"))
		play(w, c) c[1].ns.RoundClose() c[2].ns.RoundClose() w:Run(40)
		T.ok(L.start(w, c, "hoch", "1", 10), "läuft und wartet auf echte Würfe")
		T.eq(#c[2].ns.round.S.rolls[1], 0)
	end,
	["Eine gespielte Runde lässt sich nicht noch einmal um Gold aufmachen"] = function(T)
		local w, c, id = round(T, 2, "hoch", "1")
		play(w, c) c[1].ns.RoundClose() c[2].ns.RoundClose() w:Run(5)
		c[1].ns.Tell("Bert", "QI", id, "hoch", "1", "10000s") w:Run(2)
		T.eq(c[2].ns.incoming[id], nil)
	end,
	["Jeder bestätigt mit dem Start auch Einsatz und Sitzordnung"] = function(T)
		math.randomseed(5)
		local w, c = L.group(3)
		local tell = c[1].ns.Tell
		c[1].ns.Tell = function(to, cmd, id, a, b, st) if cmd == "QI" and to == "Cora" then st = "9000s" end return tell(to, cmd, id, a, b, st) end
		T.ok(not L.start(w, c, "hoch", "1", 10))
	end,
	["Zu zweit: Wer die Gruppe verlässt, hat verloren, auch wenn er etwas anderes behauptet"] = function(T)
		for _, lie in ipairs({ false, true }) do
			local w, c, id = round(T, 2, "tod", "100", 10)
			local a = throw(w, c, 50) local b = throw(w, c, 2)
			L.ungroup(w, a.name, "leave") w:Run(1)
			if lie then a.ns.Tell(b.name, "QE", id, a == c[1] and 1 or 2) end
			w:Run(120) booked(T, c, b, { [a.name] = true }, 10)
			a:Reload() w:Run(60) booked(T, c, b, { [a.name] = true }, 10)
		end
	end,
	["Zu dritt: einer gibt auf, der nächste verlässt die Gruppe, der Letzte bekommt von beiden"] = function(T)
		local w, c = round(T, 3, "tod", "100", 10)
		c[3].ns.RoundLeave() w:Run(1) L.ungroup(w, "Cora", "leave") w:Run(3) L.ungroup(w, "Bert", "leave") w:Run(120)
		booked(T, c, c[1], { Bert = true, Cora = true }, 10)
	end,
	["Aus der Gruppe heißt raus, ohne dass jemand warten muss"] = function(T)
		local w, c = round(T, 4, "hoch", "1", 10)
		w.force = { 6 } c[2].ns.RoundThrow() w:Run(1)
		L.ungroup(w, "Bert", "leave") w:Run(8)
		for _, i in ipairs({ 1, 3, 4 }) do T.eq(c[i].ns.round.S.gone[2], true, c[i].name) end
		w.force = { 5 } c[1].ns.RoundThrow() w:Run(1) w.force = { 4 } c[3].ns.RoundThrow() w:Run(1) w.force = { 3 } c[4].ns.RoundThrow() w:Run(60)
		booked(T, c, c[1], { Bert = true, Cora = true, Dora = true }, 10)
	end,
	["Ein Rauswurf-Zeichen gegen jemanden, der noch da ist, zählt nicht vorzeitig"] = function(T)
		local w, c = round(T, 3, "hoch", "1", 10)
		c[1].env.RandomRoll(1, 2003) w:Run(5)
		for i = 1, 3 do T.ok(not c[i].ns.round.S.gone[3]) end
	end,
	["Wer einen Mitspieler aus der Gruppe wirft, ist selbst raus"] = function(T)
		local w, c = round(T, 3, "tod", "100", 10)
		c[1].env.UninviteUnit("Bert") L.ungroup(w, "Bert") w:Run(10)
		T.eq(c[3].ns.round.S.gone[1], true) T.eq(c[3].ns.round.S.win[1], 3) w:Run(120)
		booked(T, c, c[3], { Anna = true, Bert = true }, 10)
	end,
	["Wer einen hinauswirft und dann allein übrig bleibt, hängt nicht in der Runde fest"] = function(T)
		local w, c = round(T, 3, "ein", "1", 10)
		w.lock = true c[1].env.UninviteUnit("Bert") L.ungroup(w, "Bert") w.mute = true w:Run(0.3) L.ungroup(w, "Cora", "leave") w:Run(10)
		T.ok(not c[1].ns.RoundLive())
	end,
	["Der Anführer kann nicht alle rauswerfen und sich zum Sieger erklären"] = function(T)
		local w, c, id = round(T, 4, "tod", "1000", 10)
		for i = 2, 4 do L.ungroup(w, L.NAMES[i]) end
		w:Run(5)
		for i = 2, 4 do c[1].ns.Tell(L.NAMES[i], "QE", id, 1) end
		w:Run(120)
		for i = 2, 4 do for _, n in ipairs({ "Anna", "Bert", "Cora", "Dora" }) do T.ok(L.stand(c[i], n) >= 0, L.NAMES[i] .. " schuldet niemandem etwas") end end
	end,
	["Der Sieger fällt aus und bekommt sein Gold, auch wenn erst nur einer da ist"] = function(T)
		local w, c = round(T, 3, "hoch", "1", 10)
		w.force = { 6 } c[2].ns.RoundThrow() w:Run(1)
		w.drop.Bert = true
		w.force = { 3 } c[1].ns.RoundThrow() w:Run(1) w.force = { 2 } c[3].ns.RoundThrow() w:Run(60)
		w.drop.Cora = true w:Run(120) w.drop.Bert = nil c[2]:Reload() w:Run(200)
		T.eq(L.stand(c[1], "Bert"), -10) T.eq(L.stand(c[2], "Anna"), 10)
		w.drop.Cora = nil c[3]:Reload() w:Run(200)
		booked(T, c, c[2], { Anna = true, Cora = true }, 10)
	end,
	["„Läuft noch“ von einem, der dann neu lädt, hält das Ergebnis nicht ewig auf"] = function(T)
		local w, c, id = round(T, 3, "hoch", "1", 10)
		w.force = { 2 } c[2].ns.RoundThrow() w:Run(1)
		c[2]:Reload() w:Run(20) c[3]:Reload() w:Run(100)
		w.force = { 6 } c[1].ns.RoundThrow() w:Run(95) c[1].ns.RoundKick(3) w:Run(200)
		T.eq(c[1].ns.round.state, "over") booked(T, c, c[1], { Bert = true, Cora = true }, 10)
	end,
	["Zwei Lügner beenden keine laufende Runde"] = function(T)
		local w, c, id = round(T, 4, "tod", "1000", 10)
		for i = 1, 2 do local tell = c[i].ns.Tell c[i].ns.Tell = function(to, cmd, i, x) if cmd ~= "QE" or x ~= 0 then return tell(to, cmd, i, x) end end end
		for i = 1, 2 do for j = 3, 4 do c[i].ns.Tell(c[j].name, "QE", id, 1) end end
		w:Run(60)
		for i = 3, 4 do T.eq(c[i].ns.round.state, "play") T.eq(L.stand(c[i], "Anna"), 0) end
		play(w, c) w:Run(60)
		local win = c[c[3].ns.round.S.win[1]]
		for i = 3, 4 do if c[i] ~= win then T.eq(L.stand(c[i], win.name), -10) end end
	end,
	["Im Bosskampf wirft und hält niemand"] = function(T)
		local w, c = round(T, 2, "ein", "1", 10)
		w.lock = true
		local n = #w.rolls
		for i = 1, 2 do T.ok(not c[i].ns.RoundThrow()) T.ok(not c[i].ns.RoundHold()) end
		w:Run(1) T.eq(#w.rolls, n) w.lock = false
		c[1].ns.RoundThrow() c[2].ns.RoundThrow() w:Run(1) T.eq(#w.rolls, n + 1)
	end,
	["Kniffel: ziehen und sofort gehen wirft die anderen nicht raus"] = function(T)
		local w, c = round(T, 4, "kniffel", "k")
		local gone
		for _, x in ipairs(c) do if x.ns.RoundMine() then
			gone = x for i = 1, 6 do x.ns.Tell(c[x == c[1] and 2 or 1].name, "E", "x", 1) end
			x.ns.RoundMove("13") x.ns.RoundLeave() break
		end end
		w:Run(15)
		for _, x in ipairs(c) do if x ~= gone then T.ok(x.ns.round, x.name) T.eq(x.ns.round.S.moves, 1) T.eq(x.ns.round.S.live[gone == c[1] and 1 or gone == c[2] and 2 or gone == c[3] and 3 or 4], false) end end
	end,
}
