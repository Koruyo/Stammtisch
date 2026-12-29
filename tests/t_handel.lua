-- Handel mitzählen: nur abgeschlossene, nur das Gold des Schuldners, auf beiden Seiten gleich
local W, Client = ...
local G = 10000
local DONE = "Handel abgeschlossen."

-- Bert schuldet Anna `debt` Gold
local function two(debt)
	local w = W.New()
	local a, b = Client.New(w, "Anna", {}), Client.New(w, "Bert", {})
	w:Run(30)
	if debt ~= 0 then
		a.ns.Deckel.Game("Bert", "p1", "ttt", debt * G) b.ns.Deckel.Game("Anna", "p1", "ttt", -debt * G)
		w:Run(25)
	end
	return w, a, b
end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return e and e.b or 0 end
local function open(c, who) c.npc, c.give, c.get = { who }, 0, 0 c:Event("TRADE_SHOW") end
local function money(c, give, get) c.give, c.get = give * G, get * G c:Event("PLAYER_TRADE_MONEY") c:Event("TRADE_MONEY_CHANGED") end
local function shut(c, twice) c.give, c.get = 0, 0 c:Event("TRADE_CLOSED") if twice then c:Event("TRADE_CLOSED") end end
local function done(c) c:Event("UI_INFO_MESSAGE", 1, DONE) end
-- Bert gibt `v`; Bert nimmt zuerst an, Anna als Zweite und sieht deshalb nie „beide“
local function deal(w, a, b, v, back)
	open(a, "Bert") open(b, "Anna") w:Run(1)
	money(b, v, back or 0) money(a, back or 0, v) w:Run(1)
	b:Event("TRADE_ACCEPT_UPDATE", 1, 0) a:Event("TRADE_ACCEPT_UPDATE", 0, 1) w:Run(0.5)
	b:Event("TRADE_ACCEPT_UPDATE", 1, 1)
end

return {
	["erst fertig, dann zu"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100) done(a) done(b) shut(a) shut(b) w:Run(5)
		T.eq(stand(a, "Bert"), 50 * G) T.eq(stand(b, "Anna"), -50 * G)
		T.eq(a.ns.Trade.now, nil) w:Run(60)
		T.eq(stand(a, "Bert"), 50 * G) T.eq(stand(b, "Anna"), -50 * G) T.ok(a.ns.Deckel.Get("Bert").ok)
	end,
	["erst zu, dann fertig"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100) shut(a, true) shut(b, true) w:Run(1) done(a) done(b) w:Run(5)
		T.eq(stand(a, "Bert"), 50 * G) T.eq(stand(b, "Anna"), -50 * G)
	end,
	["Fenster geht zweimal zu"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100) done(a) shut(a, true) done(a) done(b) shut(b, true) w:Run(10)
		T.eq(stand(a, "Bert"), 50 * G) T.eq(stand(b, "Anna"), -50 * G)
		T.eq(#a.ns.Deckel.Get("Bert").log, 2)
	end,
	["abgebrochen nach Annahme"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100) shut(a) shut(b) w:Run(6)
		T.eq(a.ns.Trade.now, nil)
		open(b, "Carl") money(b, 20, 0) b:Event("TRADE_ACCEPT_UPDATE", 1, 1) done(b) shut(b) w:Run(5)
		T.eq(stand(a, "Bert"), 150 * G) T.eq(stand(b, "Anna"), -150 * G) T.eq(b.ns.Deckel.Get("Carl"), nil)
	end,
	["sofort ein neuer Handel mit jemand anderem"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100) shut(b) w:Run(1)
		open(b, "Carl") money(b, 20, 0) b:Event("TRADE_ACCEPT_UPDATE", 1, 1) done(b) shut(b) w:Run(5)
		T.eq(stand(b, "Anna"), -150 * G)
	end,
	["nie angenommen"] = function(T)
		local w, a, b = two(150)
		open(b, "Anna") money(b, 100, 0) shut(b) w:Run(1) done(b) w:Run(5)
		T.eq(stand(b, "Anna"), -150 * G)
	end,
	["Betrag nach Annahme geändert"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100)
		money(b, 60, 0) money(a, 0, 60) b:Event("TRADE_ACCEPT_UPDATE", 0, 0) a:Event("TRADE_ACCEPT_UPDATE", 0, 0) w:Run(1)
		a:Event("TRADE_ACCEPT_UPDATE", 1, 0) b:Event("TRADE_ACCEPT_UPDATE", 0, 1) done(a) done(b) shut(a) shut(b) w:Run(5)
		T.eq(stand(a, "Bert"), 90 * G) T.eq(stand(b, "Anna"), -90 * G)
	end,
	["zählt nicht"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100) a.ns.Trade.Count(false) T.eq(a.ns.Trade.now.counts, true, "der Gläubiger entscheidet das nicht")
		b.ns.Trade.Count(false) w:Run(1)
		T.eq(b.ns.Trade.now.counts, false) T.eq(a.ns.Trade.now.counts, false, "der andere sieht es")
		done(a) done(b) shut(a) shut(b) w:Run(5)
		T.eq(stand(a, "Bert"), 150 * G) T.eq(stand(b, "Anna"), -150 * G)
		deal(w, a, b, 100) T.eq(a.ns.Trade.now.counts, true, "beim nächsten Handel wieder an") done(a) done(b) shut(a) shut(b) w:Run(5)
		T.eq(stand(a, "Bert"), 50 * G) T.eq(stand(b, "Anna"), -50 * G)
	end,
	["Häkchen weg und wieder an"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100) b.ns.Trade.Count(false) w:Run(0.5) b.ns.Trade.Count(true) w:Run(0.5) done(a) done(b) w:Run(5)
		T.eq(stand(a, "Bert"), 50 * G) T.eq(stand(b, "Anna"), -50 * G)
	end,
	["Häkchen weg, bevor beim anderen das Fenster aufgeht"] = function(T)
		local w, a, b = two(150)
		open(b, "Anna") b.ns.Trade.Count(false) w:Run(2) open(a, "Bert") T.eq(a.ns.Trade.now.counts, false)
		shut(a) w:Run(20) open(a, "Bert") T.eq(a.ns.Trade.now.counts, true, "gilt nur kurz im Voraus")
	end,
	["Häkchen kommt erst, wenn das Fenster schon zu ist"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 100) shut(a) b.ns.Trade.Count(false) w:Run(0.5) T.eq(a.ns.Trade.now.counts, false)
		done(a) done(b) shut(b) w:Run(5)
		T.eq(stand(a, "Bert"), 150 * G) T.eq(stand(b, "Anna"), -150 * G)
	end,
	["erlassen, während das Fenster aufgeht"] = function(T)
		local w, a, b = two(150)
		w.drop.Bert = true a.ns.Deckel.Settle("Bert", 50 * G, "e") w:Run(1) w.drop.Bert = nil
		open(a, "Bert") open(b, "Anna") w:Run(2)
		T.eq(b.ns.Deckel.Due("Anna"), -100 * G, "der Vergleich kommt gleich beim Öffnen")
		b.ns.Deckel.Accept("Anna") a.ns.Deckel.Settle("Bert", 100 * G, "e") b.ns.Deckel.Compare("Anna") w:Run(2)
		T.eq(b.ns.Trade.now.iPay, false, "nichts mehr offen")
	end,
	["mehr als offen"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 200) done(a) done(b) w:Run(5)
		T.eq(stand(a, "Bert"), 0) T.eq(stand(b, "Anna"), 0)
	end,
	["Gold des Gläubigers zählt nicht"] = function(T)
		local w, a, b = two(150)
		deal(w, a, b, 0, 80) done(a) done(b) w:Run(5)
		T.eq(stand(a, "Bert"), 150 * G) T.eq(stand(b, "Anna"), -150 * G)
	end,
	["Fremder ohne Deckel"] = function(T)
		local w, a, b = two(0)
		deal(w, a, b, 100) done(a) done(b) shut(a) shut(b) w:Run(5)
		T.eq(a.ns.Deckel.Get("Bert"), nil) T.eq(b.ns.Deckel.Get("Anna"), nil)
	end,
	["Name in zwei Teilen"] = function(T)
		local w = W.New()
		local a = Client.New(w, "Anna", {})
		a.ns.Deckel.Game("Thor Gal", "p1", "ttt", 50 * G)
		a.npc = { "Thor", "Gal" } a:Event("TRADE_SHOW") T.eq(a.ns.Trade.now.who, "Thor Gal")
		a.npc = { "Thor Gal" } a:Event("TRADE_SHOW") T.eq(a.ns.Trade.now.who, "Thor Gal")
		T.eq(a.ns.UnitFull("player"), "Anna")
		a.npc = nil a:Event("TRADE_SHOW") T.eq(a.ns.Trade.now, nil)
	end,
	["Beträge laufen mit"] = function(T)
		local w, a, b = two(150)
		local n = 0
		b.ns.On("TRADE", function() n = n + 1 end)
		open(b, "Anna") T.eq(n, 1) T.eq(b.ns.Trade.now.iPay, true)
		money(b, 70, 5) T.eq(b.ns.Trade.now.give, 70 * G) T.eq(b.ns.Trade.now.get, 5 * G) T.ok(n >= 2)
		open(a, "Bert") T.eq(a.ns.Trade.now.iPay, false)
	end,
	["verborgene Beträge"] = function(T)
		local w, a, b = two(150)
		local HID = 77 * G
		b.env.issecretvalue = function(v) return v == HID end
		deal(w, a, b, 77) done(b) shut(b) w:Run(5)
		T.eq(stand(b, "Anna"), -150 * G) T.ok(b.notices[#b.notices]:find("nicht gezählt"), "Hinweis")
	end,
	["fehlgeschlagener Handel"] = function(T)
		local w, a, b = two(150)
		b.env.ERR_TRADE_BAG_FULL = "Taschen voll."
		deal(w, a, b, 100) b:Event("UI_ERROR_MESSAGE", 2, "Taschen voll.") shut(b) w:Run(1)
		T.eq(b.ns.Trade.now, nil) w:Run(5) T.eq(stand(b, "Anna"), -150 * G)
	end,
	["Vergleich mitten im Handel"] = function(T)
		for i = 0, 6 do
			local w, a, b = two(150)
			deal(w, a, b, 100) done(a) w:Run(i * 0.5) done(b) shut(a) shut(b)
			for _ = 1, 8 do b.ns.Deckel.Compare("Anna") a.ns.Deckel.Compare("Bert") w:Run(0.5) end
			w:Run(60)
			T.eq(stand(a, "Bert"), 50 * G, "Versatz " .. i) T.eq(stand(b, "Anna"), -50 * G, "Versatz " .. i)
		end
	end,
}
