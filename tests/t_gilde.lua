-- Runden mit der Gilde ohne Gruppe: Der Gastgeber führt die Liste, kein /roll, nie um Gold
local W, Client = ...
local J = assert(loadfile("tests/gildenrunde.lua"))(W, Client)
local L = J.L
local ALL = { { "arena", "n" }, { "spur", "n" }, { "rallye", "n" }, { "becher", "3" }, { "bombe", "5" }, { "roulette", "3" }, { "rennen", "1" }, { "black", "3" }, { "hoch", "2" }, { "tod", "100" }, { "ein", "1" }, { "kniffel", "k" } }
local function said(c, s) for _, t in ipairs(c.notices) do if t:find(s, 1, true) then return true end end return false end
local t = {}
for k, g in ipairs(ALL) do
	t["Gilde: " .. g[1] .. " zu viert, ohne Gruppe, alle sind sich einig"] = function(T)
		math.randomseed(k) local w, c = J.guild(4) J.start(T, w, c, g[1], g[2]) J.play(T, w, c) J.agree(T, c)
	end
	t["Gilde: " .. g[1] .. ", Nachrichten gehen verloren oder kommen spät"] = function(T)
		for seed = 1, 2 do math.randomseed(seed * 100 + k) local w, c = J.guild(3) w.loss = 0.12 J.start(T, w, c, g[1], g[2]) J.play(T, w, c) J.agree(T, c, nil, "Saat " .. seed) end
	end
end
t["Gilde: Zu zwanzigst in der Arena, der Gastgeber kommt mit"] = function(T)
	math.randomseed(5) local w, c = J.guild(20) J.start(T, w, c, "arena", "n") local from = w.now
	J.play(T, w, c) J.agree(T, c) T.ok((w.now - from) / c[1].ns.round.S.nr < 32, "Sekunden je Zug " .. (w.now - from) / c[1].ns.round.S.nr)
end
t["Gilde: Zu zwanzigst, einer lädt lange und einer schläft: Es meldet sie einer, nicht alle"] = function(T)
	math.randomseed(11) local w, c = J.guild(20) w.loss = 0.05 J.start(T, w, c, "rallye", "n") w:Run(2) w.hold[c[16].name] = w.now + 40
	local log = c[1].ns.round.log J.play(T, w, c, { [9] = "schläft" }, nil, 900) J.agree(T, c, nil)
	local n = 0 for _, e in ipairs(log) do if e.max >= 2100 and e.max < 2200 then n = n + 1 end end
	T.ok(n < 80, "Meldungen: " .. n)
end
t["Gilde: Fragen alle zugleich nach, geht eine Liste an alle, und die Würfe kommen weiter durch"] = function(T)
	math.randomseed(12) local w, c = J.guild(20) J.lobby(w, c, "rallye", "n") w.loss = 0.5 c[1].ns.RoundStart() w:Run(3) w.loss = nil local from, n = w.now, 0
	for _ = 1, 10 do for i = 2, 20 do c[i].ns.TellOne("Anna", "QJ", c[1].ns.round.id) end w:Run(2) end
	for _, m in ipairs(w.sent) do if m.from == "Anna" and m.t > from and m.text:find("QS:", 1, true) then n = n + 1 end end
	T.ok(n <= 24, "Listen: " .. n) for i, x in ipairs(c) do T.eq(x.ns.round and x.ns.round.state, "play", x.name) end
end
t["Gilde: Wer den Gildenkanal nicht hört, bekommt alles geflüstert"] = function(T)
	math.randomseed(6) local w, c = J.guild(4) J.lobby(w, c, "arena", "n") w.deaf = { Cora = true } c[1].ns.RoundStart() w:Run(25) T.eq(c[3].ns.round.state, "play") J.play(T, w, c) J.agree(T, c)
end
t["Gilde: Ladebildschirm mittendrin, danach stimmt alles wieder"] = function(T)
	for who = 1, 3 do math.randomseed(who) local w, c = J.guild(3) J.start(T, w, c, "becher", "3") w:Run(5) w.hold[c[who].name] = w.now + 40 J.play(T, w, c) J.agree(T, c, nil, "wer " .. who) end
end
t["Gilde: Einer lädt neu, einer geht: Die anderen spielen weiter"] = function(T)
	for _, g in ipairs({ { "bombe", "5" }, { "arena", "n" }, { "hoch", "1" }, { "kniffel", "k" } }) do
		math.randomseed(3) local w, c = J.guild(4) J.start(T, w, c, g[1], g[2]) w:Run(3)
		c[2].ns.RoundLeave() T.eq(c[2].ns.round, nil) c[3]:Reload() c[3].env.RandomRoll = error w:Run(25)
		for _, i in ipairs({ 1, 4 }) do T.ok(c[i].ns.round.S.gone[2], g[1] .. " Bert ging") T.ok(c[i].ns.round.S.gone[3], g[1] .. " Cora ist weg") end
		J.play(T, w, c, { [2] = true, [3] = true }) J.agree(T, c, { [2] = true, [3] = true }, g[1])
	end
end
t["Gilde: Einer ist lange stumm und fliegt raus"] = function(T)
	local w, c = J.guild(3) J.start(T, w, c, "tod", "100") w.off = { Cora = true } w:Run(115) T.ok(c[1].ns.round.S.gone[3]) T.ok(c[2].ns.round.S.gone[3])
	J.play(T, w, c, { [3] = true }) J.agree(T, c, { [3] = true })
end
t["Gilde: Geht der Gastgeber, würfelt sein Addon weiter"] = function(T)
	math.randomseed(4) local w, c = J.guild(4) J.start(T, w, c, "rallye", "n") w:Run(5) c[1].ns.RoundLeave() T.ok(said(c[1], "würfelt für die anderen weiter")) w:Run(3)
	for i = 2, 4 do T.ok(c[i].ns.round.S.gone[1]) end J.play(T, w, c, { true }) J.agree(T, c, { true })
	w:Run(200) T.ok(not c[1].ns.Kette.Hosting(c[2].ns.round.id), "danach ist Schluss")
end
t["Gilde: Der Gastgeber geht, dann fällt noch einer aus: Es geht weiter"] = function(T)
	math.randomseed(4) local w, c = J.guild(4) J.start(T, w, c, "bombe", "10") w:Run(5) c[1].ns.RoundLeave() w:Run(3) c[2]:Reload() w:Run(15)
	T.ok(c[3].ns.round.S.gone[2]) T.ok(c[4].ns.round.S.gone[2]) J.play(T, w, c, { true, true }) J.agree(T, c, { true, true })
end
t["Gilde: Lädt der Gastgeber neu oder verschwindet, endet die Runde für alle ohne Sieger"] = function(T)
	for _, how in ipairs({ "neu", "weg" }) do
		local w, c = J.guild(3) J.start(T, w, c, "becher", "5") w:Run(3) if how == "neu" then c[1]:Reload() w:Run(20) else w.off = { Anna = true } w:Run(110) end
		for i = 2, 3 do T.eq(c[i].ns.round, nil, how) T.ok(said(c[i], "Anna ist weg"), how) end
	end
end
t["Gilde: Nie um Gold, auch nicht von außen"] = function(T)
	local w, c = J.guild(3) T.ok(c[1].ns.RoundOpen("bombe", "5", 1000, nil, true)) T.eq(c[1].ns.round.stake, nil) w:Run(2) local i = c[2].ns.incoming[next(c[2].ns.incoming)] T.eq(i.stake, nil) T.eq(i.guild, c[2].ns.guildKey)
	c[1].ns.RoundLeave() w:Run(2) c[1].ns.TellGuild("QI", "abc123", "bombe", "5", "10s", "", 1) w:Run(2) T.eq(c[2].ns.incoming.abc123, nil)
end
t["Gilde: Wer keine Einladungen will, bekommt keine, und alte Versionen werden nicht gefragt"] = function(T)
	local w, c = J.guild(4) c[2].ns.db.opts.guildRounds = false c[1].ns.players.Cora.version = "1.5.1" c[4].ns.db.opts.status = "dnd"
	T.ok(c[1].ns.RoundOpen("hoch", "1", nil, nil, true)) T.eq(c[1].ns.round.asked.Cora, nil) w:Run(3) T.eq(next(c[2].ns.incoming), nil) T.eq(next(c[4].ns.incoming), nil) T.eq(c[1].ns.round.asked.Bert, nil, "Absage kam an")
end
t["Gilde: Ohne Gilde geht es nicht, allein auch nicht"] = function(T)
	local w, c = J.guild(1) T.ok(not c[1].ns.RoundOpen("bombe", "5", nil, nil, true)) T.ok(said(c[1], "Aus deiner Gilde ist gerade niemand"))
	w, c = J.guild(1, { { guild = false } }) T.ok(not c[1].ns.RoundOpen("bombe", "5", nil, nil, true)) T.ok(said(c[1], "in einer Gilde"))
end
t["Gilde: Eine Gruppe hört nichts davon, und Würfe im Chat zählen nicht"] = function(T)
	math.randomseed(9) local w, c = J.guild(3) L.setgroup(w, { "Anna", "Bert" }) J.start(T, w, c, "tod", "100") local s = c[1].ns.round.S
	local n = #s.ev w:Roll(c[s.turn], 1, 100) w:Roll(c[1], 1, 2000) w:Run(1) T.eq(#s.ev, n) L.ungroup(w, "Bert", "leave") w:Run(5) T.ok(c[2].ns.round) J.play(T, w, c) J.agree(T, c)
end
t["Gilde: Warteraum: einer geht, einer lädt neu, der Gastgeber löst auf"] = function(T)
	local w, c = J.guild(5) J.lobby(w, c, "spur", "n") T.eq(#c[1].ns.round.seats, 5) c[2].ns.RoundLeave() c[3]:Reload() w:Run(20) T.eq(#c[1].ns.round.seats, 3) T.eq(#c[4].ns.round.seats, 3)
	c[1].ns.RoundLeave() w:Run(3) T.eq(c[4].ns.round, nil) T.eq(c[5].ns.round, nil)
end
t["Gilde: Zwei Runden zugleich stören sich nicht"] = function(T)
	math.randomseed(8) local w, c = J.guild(6) local a, b = { c[1], c[2], c[3] }, { c[4], c[5], c[6] }
	for k, l in ipairs({ a, b }) do l[1].ns.RoundOpen(k == 1 and "arena" or "bombe", k == 1 and "n" or "5", nil, nil, true) w:Run(2) for i = 2, 3 do for id, v in pairs(l[i].ns.incoming) do if v.from == l[1].name then l[i].ns.Accept(id, true) end end end w:Run(5) end
	for _, l in ipairs({ a, b }) do T.eq(#l[1].ns.round.seats, 3) l[1].ns.RoundStart() end w:Run(8) J.play(T, w, c) J.agree(T, a) J.agree(T, b)
end
t["Gilde: Zweite Runde gleich danach mit denselben Leuten"] = function(T)
	math.randomseed(2) local w, c = J.guild(3) for _ = 1, 2 do J.start(T, w, c, "hoch", "1") J.play(T, w, c) J.agree(T, c) for _, x in ipairs(c) do x.ns.RoundClose() end end
end
return t
