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
		c[1].ns.RoundOpen("lava", "g") w:Run(1) T.ok(c[1].ns.round.asked.Cora, "Lavaboden geht weiter")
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
}
