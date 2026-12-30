-- Zwei Deckel vergleichen sich
local W, Client = ...
local G = 10000
local function two(o, p)
	local w = W.New()
	local a, b = Client.New(w, "Anna", o or {}), Client.New(w, "Bert", p or {})
	w:Run(30)
	return w, a, b
end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return e and e.b or 0 end
local function count(w, since)
	local n = 0
	for i = since or 1, #w.sent do local m = w.sent[i] if m.prefix == "GPHN4" and m.text:find("^E:%w+:%d+:%d+:%w+:T[QR]:") then n = n + 1 end end
	return n
end
local function book(a, b, id, v) -- eine Partie, die Anna gewinnt
	a.ns.Deckel.Game("Bert", id, "ttt", v) b.ns.Deckel.Game("Anna", id, "ttt", -v)
end

return {
	["gleiche Zahlen gelten als verglichen"] = function(T)
		local w, a, b = two()
		book(a, b, "p1", 50 * G) T.ok(not a.ns.Deckel.Get("Bert").ok)
		w:Run(25)
		T.ok(a.ns.Deckel.Get("Bert").ok) T.ok(b.ns.Deckel.Get("Anna").ok)
		T.eq(a.ns.Deckel.Get("Bert").o, 50 * G) T.eq(b.ns.Deckel.Get("Anna").o, -50 * G)
	end,
	["erlassen kommt nach"] = function(T)
		local w, a, b = two()
		book(a, b, "p1", 50 * G) w:Run(25)
		w.drop.Bert = true w:Run(200)
		a.ns.Deckel.Settle("Bert", 50 * G, "e") w:Run(300)
		w.drop.Bert = nil b:Reload() w:Run(60)
		T.eq(stand(a, "Bert"), 0) T.eq(stand(b, "Anna"), 0)
	end,
	["verlorener letzter Zug"] = function(T)
		local w, a, b = two()
		a.ns.Deckel.Game("Bert", "p1", "ttt", 50 * G) w:Run(30)
		T.eq(stand(a, "Bert"), 50 * G) T.eq(stand(b, "Anna"), 0)
		T.eq(a.ns.Deckel.Due("Bert"), 0) T.eq(b.ns.Deckel.Due("Anna"), 0)
		T.eq(b.ns.Deckel.Differs("Anna"), -50 * G) T.eq(a.ns.Deckel.Differs("Bert"), 0)
		T.ok(b.ns.Deckel.Accept("Anna")) w:Run(30)
		T.eq(stand(b, "Anna"), -50 * G) T.ok(a.ns.Deckel.Get("Bert").ok) T.eq(a.ns.Deckel.Differs("Bert"), nil) T.eq(a.ns.Deckel.Due("Bert"), 50 * G)
	end,
	["Kampf hält alles fest"] = function(T)
		local w, a, b = two()
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(2) b.ns.Accept((next(b.ns.incoming)), true) w:Run(40)
		local x = a.ns.matches.ttt.beg == 1 and a or b
		x.ns.Play("ttt", "5") w:Run(4)
		w.lock = true
		a.ns.Forfeit("ttt") w:Run(300)
		T.eq(stand(a, "Bert"), -50 * G) T.eq(stand(b, "Anna"), 0)
		w.lock = false w:Run(60)
		T.eq(stand(a, "Bert"), -50 * G) T.eq(stand(b, "Anna"), 50 * G)
		T.ok(a.ns.Deckel.Get("Bert").ok) T.ok(b.ns.Deckel.Get("Anna").ok)
	end,
	["Schere Stein Papier: Vergleich mitten in der Auflösung"] = function(T)
		-- Bert verliert und hat gebucht, seine Wahl hängt aber noch im Kampf fest. Danach kommt sie zusammen mit seiner Frage an.
		local w, a, b = two()
		a.ns.db.opts.mode.ssp = "2"
		a.ns.Invite("ssp", "Bert", nil, 5000) w:Run(2) b.ns.Accept((next(b.ns.incoming)), true) w:Run(3)
		a.ns.Pick("r") b.ns.Pick("s") w:Run(6)
		b.ns.Pick("s") w:Run(2) a.ns.Pick("r")
		w.lock = true w:Run(5)
		T.eq(stand(b, "Anna"), -50 * G) T.eq(stand(a, "Bert"), 0, "Anna weiß es noch nicht")
		b.ns.Deckel.Compare("Anna") w:Run(1)
		w.lock = false w:Run(60)
		T.eq(stand(a, "Bert"), 50 * G) T.eq(stand(b, "Anna"), -50 * G)
	end,
	["nichts wächst von selbst"] = function(T)
		local w, a, b = two()
		local vals = { -100, -50, 0, 50, 100 }
		for i = 1, 40 do
			local x, y = vals[math.random(5)] * G, vals[math.random(5)] * G
			a.ns.Mine().tab.Bert = { b = x, o = 0, ok = false, void = 0, log = {} }
			b.ns.Mine().tab.Anna = { b = y, o = 0, ok = false, void = 0, log = {} }
			for _ = 1, 3 do a.ns.Deckel.Compare("Bert") b.ns.Deckel.Compare("Anna") w:Run(8) end
			T.ok(math.abs(stand(a, "Bert")) <= math.abs(x), i .. " Anna") T.ok(math.abs(stand(b, "Anna")) <= math.abs(y), i .. " Bert")
			T.ok(stand(a, "Bert") * x >= 0 and stand(b, "Anna") * y >= 0, "dreht sich nie um")
			if x > 0 and y < 0 and -y > x then T.eq(stand(b, "Anna"), -x, "der Schuldner nimmt die kleinere Zahl") end
			w:Run(40)
		end
	end,
	["kein Endlosgespräch"] = function(T)
		local w, a, b = two()
		local n = #w.sent
		a.ns.Deckel.Game("Bert", "p1", "ttt", 100 * G) b.ns.Deckel.Game("Anna", "p1", "ttt", -50 * G)
		w:Run(600)
		T.eq(a.ns.Deckel.Differs("Bert"), 50 * G)
		T.ok(count(w, n + 1) <= 6, count(w, n + 1) .. " Nachrichten")
	end,
	["nicht mehr in der Gilde"] = function(T)
		local w, a, b = two()
		book(a, b, "p1", 50 * G) w:Run(25)
		b.guild = "Andere" b:Event("PLAYER_GUILD_UPDATE") b:Event("GUILD_ROSTER_UPDATE") a:Event("GUILD_ROSTER_UPDATE") w:Run(5)
		a:Reload() b:Reload() w:Run(20)
		T.ok(not a.ns.CanTalk("Bert") and not b.ns.CanTalk("Anna"), "Fremde")
		a.ns.Deckel.Settle("Bert", 20 * G, "b") w:Run(40)
		T.eq(stand(a, "Bert"), 30 * G) T.eq(stand(b, "Anna"), -30 * G)
		a.ns.Tell("Bert", "I", "ab12", "ttt", "c", 1000, "MAGE") a.ns.SendText("Bert", "T", "1f", "Hallo") w:Run(20)
		T.eq(next(b.ns.incoming), nil) T.eq(b.ns.Chat("Anna"), nil)
	end,
	["Fremde ohne Deckel kommen nicht durch"] = function(T)
		local w, a, b = two({ guild = "Eine" }, { guild = "Andere" })
		a.ns.Tell("Bert", "TQ", 1, "500000") w:Run(5)
		T.eq(b.ns.Deckel.Get("Anna"), nil)
	end,
	["blockiert"] = function(T)
		local w, a, b = two()
		book(a, b, "p1", 50 * G) w:Run(25)
		b.ns.Mine().block.Anna = true
		local n = #w.sent
		a.ns.Deckel.Settle("Bert", 20 * G, "e") w:Run(60)
		T.eq(stand(b, "Anna"), -50 * G)
		for i = n + 1, #w.sent do T.ok(not (w.sent[i].from == "Bert" and w.sent[i].to == "Anna"), "keine Antwort") end
		b.ns.Deckel.Compare("Anna") w:Run(5)
		for i = n + 1, #w.sent do T.ok(not (w.sent[i].from == "Bert" and w.sent[i].to == "Anna"), "fragt auch selbst nicht") end
	end,
	["Unfug"] = function(T)
		local w, a, b = two()
		book(a, b, "p1", 50 * G) w:Run(25)
		local function snap() local e = b.ns.Deckel.Get("Anna") return e.b .. "/" .. e.o .. "/" .. tostring(e.ok) end
		local was = snap()
		for _, v in ipairs({ "x", "1e99", "0.5", "", "--5", "99999999999999999" }) do
			b.ns.OnGameMessage("WHISPER", "Anna", { "TQ", "1", v }) b.ns.OnGameMessage("WHISPER", "Anna", { "TR", "1", v })
			T.eq(snap(), was, v)
		end
		b.ns.OnGameMessage("WHISPER", "Anna", { "TQ" }) b.ns.OnGameMessage("WHISPER", "Anna", { "TQ", "x", "5" }) b.ns.OnGameMessage("WHISPER", "Anna", { "TR", "77", "0" }) b.ns.OnGameMessage("GUILD", "Anna", { "TQ", "1", "0" })
		T.eq(snap(), was)
	end,
	["neuer Zug während des Vergleichs"] = function(T)
		local w, a, b = two()
		book(a, b, "p1", 50 * G) w:Run(25)
		a.ns.Deckel.Settle("Bert", 50 * G, "e")
		b.ns.Deckel.Compare("Anna") -- Antwort ist unterwegs, da verliert Bert noch einmal
		b.ns.Deckel.Game("Anna", "p2", "ttt", -30 * G) a.ns.Deckel.Game("Bert", "p2", "ttt", 30 * G)
		w:Run(60)
		T.eq(stand(a, "Bert"), 30 * G) T.eq(stand(b, "Anna"), -30 * G)
	end,
}
