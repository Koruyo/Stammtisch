-- Lügenbecher: Tisch. Schütteln mit der Maus, ansagen, rufen, Anzeige, Üben
local W, Client = ...
local U = assert(loadfile("tests/tisch.lua"))(W, Client)
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local see, click, wait = U.see, U.click, U.wait
local function table_(T, o, style)
	local w, a, v = U.one(style) T.ok(a.ns.RoundBots("becher", "5", nil, o or { n = 3 }))
	wait(T, w, function() return v:Ready() end, "Schütteln") w:Run(0.3)
	return w, a, v, a.ns.round.S, v.boards.becher
end
-- Becher nehmen, k mal hin und her, loslassen
local function shake(w, a, b, k)
	a.mx, a.my, a.down = 0, -58, true b.felt:Fire("OnMouseDown", "LeftButton") w:Run(0.1)
	for q = 1, k do a.mx, a.my = q % 2 == 0 and -60 or 60, -58 + q % 3 * 12 w:Run(0.12) end
	a.down = false w:Run(0.2)
end
local function mine(T, w, a, v, S) for i = 1, 60 do if S.due[1] and S.stage == "say" and v:Ready() then return end if S.stage == "plan" and v:Ready() and a.ns.RoundCanPlan() then a.ns.RoundPlan(i) end w:Run(0.5) end wait(T, w, function() if S.stage == "plan" and a.ns.RoundCanPlan() and v:Ready() then a.ns.RoundPlan(3) end return S.phase == "over" or S.due[1] and S.stage == "say" and v:Ready() end, "Ich bin dran") end
return {
	["Bechertisch: Halten, wackeln, loslassen schüttelt, nur antippen oder von selbst nicht"] = function(T)
		local w, a, v, S, b = table_(T) T.ok(see(a, "Nimm den Becher")) w:Run(15) T.ok(S.due[1], "von selbst passiert nichts") shake(w, a, b, 0) T.ok(S.due[1], "nur angetippt") T.ok(see(a, "Halten und wackeln")) T.ok(not b:Held())
		w:Run(3) a.mx, a.my, a.down = 0, -58, true b.felt:Fire("OnMouseDown", "LeftButton") a.mx = 70 w:Run(0.2) T.ok(b:Held(), "in der Hand") a.mx = -70 w:Run(0.2) a.mx = 70 w:Run(0.2) T.ok(S.due[1], "solange ich halte, nicht") a.down = false w:Run(0.3) T.ok(not S.due[1] or S.nr > 1 or S.stage == "say", "losgelassen wirft") T.ok(not b:Held(), "Hand leer") T.ok(v)
	end,
	["Bechertisch: Danach sehe ich meine Würfel, von den anderen nur die Becher"] = function(T)
		local w, a, v, S, b = table_(T) shake(w, a, b, 6) wait(T, w, function() return S.stage == "say" and v:Ready() or S.bid and S.bids > 0 end) w:Run(0.6) local d = a.ns.RoundDice() T.eq(#d, 5) for k = 1, 5 do T.ok(b.cups[1].dice[k]:IsShown()) T.eq(b.cups[1].dice[k].v, d[k]) for i = 2, 4 do T.ok(not b.cups[i].dice[k]:IsShown(), "fremde Würfel") end end
	end,
	["Bechertisch: Zahl und Anzahl wählen, zu niedrig geht nicht, erst Ansagen zählt"] = function(T)
		local w, a, v, S, b = table_(T) shake(w, a, b, 6) mine(T, w, a, v, S) w:Run(0.3) local old = S.bid T.ok(see(a, "Such dir eine Zahl aus", true)) for _ = 1, 12 do b:Count(-1) end b:Face(1) local c, f = b:Chosen() T.eq(f, 1) T.ok(not old or c > old.c) b:Count(1) T.eq((b:Chosen()), c + 1) b:Count(-1) b:Count(-1) T.eq((b:Chosen()), c) local n = S.bids w:Run(20) T.eq(S.bids, n, "von selbst wird nichts angesagt")
		b:Face(6) w:Run(0.2) c = b:Chosen() click(T, a, "Ansagen: " .. (c == 1 and "eine Sechs" or c .. " Sechsen")) T.eq(S.bid.i, 1) T.eq(S.bid.c, c) T.eq(S.bid.f, 6) wait(T, w, function() return b.cups[1].say:IsShown() end)
	end,
	["Bechertisch: Lügner rufen deckt alles auf, zählt nach, einer verliert einen Würfel"] = function(T)
		local w, a, v, S, b = table_(T, { n = 1 }) for _ = 1, 20 do mine(T, w, a, v, S) if S.phase == "over" or S.bid then break end a.ns.RoundBid(1, 1) w:Run(1) end
		T.ok(S.bid) local nr, sum = S.nr, S.val[1] + S.val[2] w:Run(0.3) click(T, a, "Lügner!") T.eq(S.nr, nr + 1) T.eq(S.val[1] + S.val[2], sum - 1) wait(T, w, function() return b.cups[2].dice[1]:IsShown() end, "aufgedeckt") wait(T, w, function() return see(a, "verlier") end, "Urteil") wait(T, w, function() return v:Ready() end) T.ok(not b.cups[2].dice[1]:IsShown())
	end,
	["Bechertisch: Handy zu beim Schütteln wirft nicht, beim Öffnen steht alles richtig"] = function(T)
		local w, a, v, S, b = table_(T) a.mx, a.my, a.down = 0, -58, true b.felt:Fire("OnMouseDown", "LeftButton") a.mx = 70 w:Run(0.2) a.mx = -70 w:Run(0.2) a.ns.ClosePhone() w:Run(0.4) a.down = false w:Run(0.5) T.ok(not b:Held(), "Hand leer") T.ok(S.due[1], "nicht geworfen") a.ns.RoundPlan(5) w:Run(12) a.ns.OpenPhone("runde") w:Run(1)
		if S.stage == "say" then for k = 1, 5 do T.ok(b.cups[1].dice[k]:IsShown(), "Würfel " .. k) end if S.bid then T.ok(b.cups[S.bid.i].say:IsShown(), "Blase") end end T.ok(v)
	end,
	["Bechertisch: Üben bis zum Ende, zu zweit, zu acht, leicht und schwer, in jedem Style ohne Fehler"] = function(T)
		for _, o in ipairs({ { "nd", { n = 3 }, "5" }, { "hl", { n = 7, hard = true }, "3" }, { "on", { n = 1, hard = true }, "3" } }) do
			local w, a, v = U.one(o[1]) T.ok(a.ns.RoundBots("becher", o[3], nil, o[2])) local r = a.ns.round
			for k = 1, 30000 do
				if v.result:IsShown() then break end
				if v:Ready() then if a.ns.RoundCanPlan() then a.ns.RoundPlan(k % 8000) elseif a.ns.RoundCanSay() then local c, f = a.ns.RoundRules.BecherMove(r.S, 1, true, a.ns.RoundDice()) if c then a.ns.RoundBid(c, f) else a.ns.RoundLiar() end end end
				w:Run(0.2)
			end
			T.ok(v.result:IsShown(), "Ergebnis " .. o[1]) T.ok(see(a, "Würfel"))
		end
	end,
	["Bechertisch: Beim Üben sind Würfelzahl und Stärke wählbar, höchstens sieben Gobbos"] = function(T)
		local w, a, v = U.one() a.ns.db.opts.arenaBots = 19 click(T, a, "Lügenbecher") w:Run(0.3) T.ok(see(a, "7 Gobbos", true)) T.ok(see(a, "Drei Würfel", true)) click(T, a, "leicht") T.ok(a.ns.db.opts.arenaHard) T.ok(see(a, "schwer", true)) click(T, a, "Drei Würfel") click(T, a, "7 Gobbos") w:Run(1) T.eq(a.ns.round.mode, "3") T.eq(#a.ns.round.seats, 8) T.ok(a.ns.round.hard) T.ok(v)
	end,
	["Bechertisch: Du bist dran meldet sich einmal je Aufgabe, beim Aufdecken nicht"] = function(T)
		local w, c = L.group(4, { { ui = true } }) local a, n = c[1], 0 a.ns.db.opts.welcomed = true if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end a.ns.OpenPhone("runde") a.ns.On("YOURTURN", function() n = n + 1 end)
		L.lobby(w, c, "becher", "5") w:Run(8) a.ns.RoundStart() wait(T, w, function() return a.ns.RoundCanPlan() end) w:Run(2) for i = 2, 4 do c[i].ns.RoundPlan(i) w:Run(1.5) end T.eq(n, 1, "Schütteln")
		a.ns.RoundPlan(1) wait(T, w, function() return a.ns.round.S.stage == "say" end) w:Run(2) for _ = 1, 4 do local s = a.ns.round.S local i = s.turn n = 0 w:Run(3) T.ok(n <= 1) c[i].ns.RoundBid((s.bid and s.bid.c or 0) + 1, 1) w:Run(2) end
		local s = a.ns.round.S n = 0 w.hold.Bert = w.now + 5 for i = 1, 4 do if s.turn == i then c[i].ns.RoundLiar() break end end w:Run(4) T.eq(s.stage, "open") T.eq(n, 0, "Aufdecken")
	end,
	["Bechertisch: In der Gruppe mit Uhr, Haken und fremder Ansage"] = function(T)
		local w, c = L.group(3, { { ui = true } }) local a = c[1] a.ns.db.opts.welcomed = true if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end a.ns.OpenPhone("runde")
		L.lobby(w, c, "becher", "5") w:Run(8) a.ns.RoundStart() local v = a.ns.UI.RoundView wait(T, w, function() return a.ns.RoundCanPlan() and v:Ready() end) w:Run(0.3) T.ok(see(a, "schüttle: noch")) local b = v.boards.becher
		c[2].ns.RoundPlan(3) w:Run(4) T.ok(b.heads[2].ok:IsShown(), "Haken") shake(w, a, b, 6) c[3].ns.RoundPlan(9) wait(T, w, function() return a.ns.round.S.stage == "say" end) w:Run(2) local i = a.ns.round.S.turn if i ~= 1 then T.ok(see(a, "überlegt"), "überlegt") end c[i].ns.RoundBid(2, 4) w:Run(3) T.ok(b.cups[i].say:IsShown(), "Blase")
	end,
}
