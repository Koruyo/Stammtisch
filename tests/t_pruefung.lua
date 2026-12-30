-- Was die unabhängige Prüfung von 1.1 gefunden hat
local W, Client = ...
local G = 10000
local function two(o, p) local w = W.New() local a, b = Client.New(w, "Anna", o or {}), Client.New(w, "Bert", p or {}) w:Run(30) return w, a, b end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return (e and e.b or 0) / G end
local function void(c, name) local e = c.ns.Deckel.Get(name) return e and e.void or 0 end
local function open(c, who) c.npc, c.give, c.get = { who }, 0, 0 c:Event("TRADE_SHOW") end
local function money(c, give, get) c.give, c.get = give * G, get * G c:Event("PLAYER_TRADE_MONEY") c:Event("TRADE_MONEY_CHANGED") end
local function done(c) c:Event("UI_INFO_MESSAGE", 1, "Handel abgeschlossen.") c:Event("TRADE_CLOSED") end
-- Bert gibt Anna v Gold, bis kurz vor dem Abschluss
local function pay(w, a, b, v)
	open(a, "Bert") open(b, "Anna") w:Run(1) money(b, v, 0) money(a, 0, v) w:Run(1)
	b:Event("TRADE_ACCEPT_UPDATE", 1, 0) a:Event("TRADE_ACCEPT_UPDATE", 0, 1) w:Run(0.5) b:Event("TRADE_ACCEPT_UPDATE", 1, 1)
end
local function debt(w, a, b, v) a.ns.Deckel.Game("Bert", "p1", "ttt", v * G) b.ns.Deckel.Game("Anna", "p1", "ttt", -v * G) w:Run(25) end
local function start(T, w, a, b, game, mode, stake)
	a.ns.Invite(game, "Bert", mode, stake and stake * 100) w:Run(2)
	T.ok(b.ns.Accept((next(b.ns.incoming)), true)) w:Run(game == "ssp" and 3 or 40)
	return a.ns.matches[game], b.ns.matches[game]
end

return {
	["SHA-256 rechnet richtig"] = function(T)
		local w, a = two()
		local S = a.ns.Fair.Sha
		T.eq(S(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
		T.eq(S("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
		T.eq(S("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"), "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
		T.eq(S(("a"):rep(200)), "c2a908d98f5df987ade41b5fce213067efbcc21ef2240212a41e54b5e7c28ae5")
	end,
	["Schere Stein Papier: der Fingerabdruck verrät nichts, auch ohne Gold"] = function(T)
		for _, stake in ipairs({ 50, false }) do
			local w, a, b = two()
			local ma = start(T, w, a, b, "ssp", "3", stake or nil)
			b.ns.Pick("s") w:Run(1)
			T.eq(#ma.hashes[1], 40, "neuer Fingerabdruck") T.ok(ma.hashes[1]:find("^%x+$"))
			a.ns.Pick("r") w:Run(2) T.eq(ma.roundResult, 1)
		end
	end,
	["Schere Stein Papier um Gold: alter Fingerabdruck gilt nicht"] = function(T)
		local w, a, b = two()
		local ma = start(T, w, a, b, "ssp", "3", 50)
		local s = ("a"):rep(16)
		b.ns.Tell("Anna", "C", ma.id, 1, (b.ns.Fair.Hash(s .. ma.id .. 1 .. "s" .. s))) w:Run(1) a.ns.Pick("r") w:Run(1)
		b.ns.Tell("Anna", "V", ma.id, 1, "s", s) w:Run(1)
		T.eq(ma.state, "over") T.eq(ma.result, nil)
	end,
	["Schere Stein Papier geht weiter mit 1.0"] = function(T)
		local w, a, b = two(nil, { tag = "v1.0.0" })
		local ma, mb = start(T, w, a, b, "ssp", "3")
		a.ns.Pick("r") b.ns.Pick("s") w:Run(2) T.eq(ma.roundResult, 1) T.eq(mb.roundResult, -1)
	end,
	["Einladender kann seine Zahl nicht nachträglich tauschen"] = function(T)
		local w, a, b = two()
		local id
		a.ns.Invite("muenze", "Bert", "1", 5000) w:Run(2) id = next(b.ns.incoming)
		T.ok(#b.ns.incoming[id].hash == 40)
		b.ns.Accept(id, true)
		a.ns.pending.muenze.secret = a.ns.Fair.Secret() w:Run(3)
		T.eq(b.ns.matches.muenze, nil) T.eq(stand(b, "Anna"), 0)
		-- eine Zahl mit falscher Länge gilt auch dann nicht, wenn der Fingerabdruck stimmt
		w, a, b = two()
		local s = ("a"):rep(40)
		a.ns.Tell("Bert", "GI", "x1", "muenze", "1", 1000, "WARRIOR", "5000s", a.ns.Fair.Commit("x1", s)) w:Run(2)
		b.ns.Accept("x1", true) w:Run(1) a.ns.Tell("Bert", "GS", "x1", 1000, s) w:Run(2)
		T.eq(b.ns.matches.muenze, nil) T.eq(stand(b, "Anna"), 0)
	end,
	["Zahlung zählt, auch wenn sofort der nächste Handel aufgeht"] = function(T)
		local w, a, b = two() debt(w, a, b, 150)
		pay(w, a, b, 100) done(a) done(b) w:Run(1)
		open(a, "Carl") open(b, "Dora") w:Run(60)
		T.eq(stand(a, "Bert"), 50) T.eq(stand(b, "Anna"), -50)
		-- auch mit demselben Partner, und nicht doppelt
		pay(w, a, b, 20) done(a) done(b) w:Run(0.5) open(a, "Bert") open(b, "Anna") w:Run(60)
		T.eq(stand(a, "Bert"), 30) T.eq(stand(b, "Anna"), -30)
	end,
	["lange Nachrichtensperre: danach sind sich beide einig"] = function(T)
		local w, a, b = two() debt(w, a, b, 150)
		w.lock = true a.ns.Deckel.Settle("Bert", 50 * G, "b") w:Run(400) w.lock = false w:Run(300)
		T.eq(stand(a, "Bert"), 100) T.eq(stand(b, "Anna"), -100)
	end,
	["Schere Stein Papier: Neuladen nach der letzten Hand hilft nicht"] = function(T)
		local w, a, b = two()
		start(T, w, a, b, "ssp", "2", 50)
		a.ns.Pick("r") b.ns.Pick("s") w:Run(6) a.ns.Pick("r") b.ns.Pick("s") w:Run(1)
		b:Reload() w:Run(60)
		T.eq(stand(a, "Bert"), 50) T.eq(stand(b, "Anna"), -50)
	end,
	["Neuladen zählt auch beim Neulader als ohne Ergebnis, einmal"] = function(T)
		local w, a, b = two()
		local ma = start(T, w, a, b, "ttt", nil, 50)
		local x, y = a, b if ma.beg ~= 1 then x, y = b, a end
		x.ns.Play("ttt", "5") w:Run(4) x:Reload() w:Run(60) x:Reload() w:Run(60)
		T.eq(void(x, y.name), 1) T.eq(void(y, x.name), 1) T.eq(stand(x, y.name), 0) T.eq(stand(y, x.name), 0)
	end,
	["Verlassen nach 3 Minuten macht einen Siegzug nicht ungültig"] = function(T)
		local w, a, b = two()
		local ma = start(T, w, a, b, "ttt", nil, 50)
		local x, y = a, b if ma.beg ~= 1 then x, y = b, a end
		for _, p in ipairs({ { x, "1" }, { y, "4" }, { x, "2" }, { y, "5" } }) do T.ok(p[1].ns.Play("ttt", p[2])) w:Run(3) end
		w.lock = true T.ok(x.ns.Play("ttt", "3")) w:Run(190) y.ns.LeaveIdle("ttt") T.eq(y.ns.matches.ttt.state, "over") w.lock = false w:Run(90)
		T.eq(stand(x, y.name), 50) T.eq(stand(y, x.name), -50) T.eq(void(y, x.name), 0)
	end,
	["Häkchen kommt zu spät an: die Zahlung wird zurückgenommen"] = function(T)
		local w, a, b = two() debt(w, a, b, 150)
		pay(w, a, b, 100) w.lock = true b.ns.Trade.Count(false) w:Run(1) done(a) done(b) w:Run(30) w.lock = false w:Run(80)
		T.eq(stand(a, "Bert"), 150) T.eq(stand(b, "Anna"), -150)
		-- ein Häkchen für den nächsten Handel nimmt nichts vom letzten zurück
		pay(w, a, b, 100) done(a) done(b) w:Run(5)
		open(b, "Anna") b.ns.Trade.Count(false) w:Run(1) open(a, "Bert") w:Run(1)
		T.eq(a.ns.Trade.now.counts, false) T.eq(stand(a, "Bert"), 50) T.eq(stand(b, "Anna"), -50)
	end,
}
