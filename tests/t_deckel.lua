-- Der Deckel: Buchführung für eine Seite
local W, Client = ...
local G = 10000
local function one(o) local w = W.New() local a = Client.New(w, "Anna", o or {}) return a.ns.Deckel, a, w end

return {
	["Spiele werden verrechnet"] = function(T)
		local D = one()
		D.Game("Bert", "a1", "ttt", 50 * G, "MAGE") D.Game("Bert", "a2", "vier", -80 * G)
		local e = D.Get("Bert")
		T.eq(e.b, -300000) T.eq(e.c, "MAGE") T.eq(#e.log, 2) T.eq(e.log[2].k, "g") T.eq(e.log[2].v, -800000) T.eq(e.log[2].game, "vier")
	end,
	["gleiche Partie nur einmal"] = function(T)
		local D = one()
		D.Game("Bert", "a1", "ttt", 50 * G) D.Game("Bert", "a1", "ttt", 50 * G)
		T.eq(D.Get("Bert").b, 50 * G) T.eq(#D.Get("Bert").log, 1)
	end,
	["Zahlung"] = function(T)
		local D = one()
		D.Game("Bert", "a", "ttt", -150 * G)
		T.eq(D.Pay("Bert", 100 * G, false), 0) T.eq(D.Get("Bert").b, -150 * G)
		T.eq(D.Pay("Bert", 100 * G, true), 100 * G) T.eq(D.Get("Bert").b, -50 * G)
		T.eq(D.Pay("Bert", 80 * G, true), 50 * G) T.eq(D.Get("Bert").b, 0)
		D.Game("Carl", "b", "ttt", 150 * G)
		T.eq(D.Pay("Carl", 100 * G, true), 0)
		T.eq(D.Pay("Carl", 100 * G, false), 100 * G) T.eq(D.Get("Carl").b, 50 * G)
		T.eq(D.Pay("Fremd", 100 * G, true), 0) T.eq(D.Get("Fremd"), nil, "Fremde bekommen keinen Eintrag")
	end,
	["nur der Gläubiger streicht"] = function(T)
		local D = one()
		D.Game("Bert", "a", "ttt", -50 * G) D.Game("Carl", "b", "ttt", 50 * G)
		T.eq(D.Settle("Bert", 50 * G, "e"), 0) T.eq(D.Get("Bert").b, -50 * G)
		D.Settle("Carl", 20 * G, "e") T.eq(D.Get("Carl").b, 30 * G)
		T.eq(D.Settle("Carl", 0, "b"), 0) T.eq(D.Settle("Carl", -5, "b"), 0) T.eq(D.Get("Carl").b, 30 * G)
		D.Settle("Carl", 999 * G, "b") T.eq(D.Get("Carl").b, 0)
		T.eq(D.Settle("Fremd", 5, "b"), 0) T.eq(D.Get("Fremd"), nil)
	end,
	["Abgleich"] = function(T)
		local D = one()
		for _, c in ipairs({ { 0, 0, "same" }, { 50, 50, "same" }, { -100, -50, "adopt", -50 }, { -100, 0, "adopt", 0 }, { -100, 50, "adopt", 0 },
			{ -50, -100, "differ" }, { 100, 50, "differ" }, { 50, 100, "differ" }, { 50, -50, "differ" }, { 0, -50, "differ" }, { 0, 50, "differ" } }) do
			local how, new = D.Resolve(c[1] * G, c[2] * G)
			T.eq(how, c[3], c[1] .. "/" .. c[2]) T.eq(new, c[4] and c[4] * G, c[1] .. "/" .. c[2])
		end
	end,
	["fällig ist die kleinere Zahl"] = function(T)
		local D = one()
		D.Game("Bert", "a", "ttt", 50 * G)
		local e = D.Get("Bert")
		for _, c in ipairs({ { 100, 50, true, 50 }, { 50, 100, true, 50 }, { -50, -100, true, -50 }, { 50, -50, true, 0 }, { 0, 50, true, 0 }, { 100, 50, false, 100 } }) do
			e.b, e.o, e.ok = c[1] * G, c[2] * G, c[3]
			T.eq(D.Due("Bert"), c[4] * G, c[1] .. "/" .. c[2])
		end
		T.eq(D.Differs("Bert"), nil, "noch nicht verglichen")
		e.ok = true T.eq(D.Differs("Bert"), 50 * G)
		e.o = e.b T.eq(D.Differs("Bert"), nil)
		T.eq(D.Due("Fremd"), 0) T.eq(D.Differs("Fremd"), nil)
	end,
	["bestätigen"] = function(T)
		local D = one()
		D.Game("Bert", "a", "ttt", 100 * G)
		local e = D.Get("Bert")
		T.ok(not D.CanAccept("Bert"), "ohne Vergleich nicht")
		e.o, e.ok = 150 * G, true
		T.ok(not D.CanAccept("Bert"), "nie zum eigenen Vorteil") T.ok(not D.Accept("Bert")) T.eq(e.b, 100 * G)
		e.o = 40 * G
		T.ok(D.CanAccept("Bert")) T.ok(D.Accept("Bert"))
		T.eq(e.b, 40 * G) T.eq(e.log[#e.log].k, "a") T.eq(e.log[#e.log].v, -60 * G)
	end,
	["Verlauf bleibt kurz"] = function(T)
		local D = one()
		for i = 1, 30 do D.Game("Bert", "g" .. i, "ttt", G) end
		T.eq(#D.Get("Bert").log, 20) T.eq(D.Get("Bert").b, 30 * G) T.eq(D.Get("Bert").log[20].id, "g30")
	end,
	["Beträge lesen"] = function(T)
		local _, a = one()
		T.eq(a.ns.ParseStake("50"), 50) T.eq(a.ns.ParseStake(" 7 "), 7) T.eq(a.ns.ParseStake("20000000"), 20000000) T.eq(a.ns.ParseStake(20000000), 20000000) T.eq(a.ns.ParseStake(12), 12)
		for _, s in ipairs({ "", "0", "-5", "abc", "12.5", "1e9", "20000001", "99999999999999999999", "0x10" }) do T.eq(a.ns.ParseStake(s), nil, s) end
		T.eq(a.ns.ParseStake(nil), nil)
	end,
	["Beträge zeigen"] = function(T)
		local _, a = one()
		for v, s in pairs({ [1500000] = "150 Gold", [1505000] = "150 Gold 50 Silber", [42] = "42 Kupfer", [0] = "0 Gold", [-500000] = "50 Gold", [2000000000] = "200000 Gold", [10203] = "1 Gold 2 Silber 3 Kupfer" }) do
			T.eq(a.ns.GoldText(v), s)
		end
	end,
	["bezahlen können"] = function(T)
		local _, a = one({ money = 50 * G })
		T.ok(a.ns.CanPay(5000)) T.ok(not a.ns.CanPay(5001))
	end,
	["Einsatz auf der Leitung: in Silber und nur mit Zeichen dahinter, sonst liest ein älterer Stand Gold"] = function(T)
		local _, a = one()
		T.eq(a.ns.StakeOut(10), "10s") T.eq(a.ns.StakeOut(nil), "") T.eq(a.ns.StakeIn("10s"), 10) T.eq(a.ns.StakeIn(a.ns.StakeOut(20000000)), 20000000)
		for _, s in ipairs({ "10", "0s", "-5s", "1.5s", "10ss", "s", "", "20000001s" }) do T.eq(a.ns.StakeIn(s), nil, s) end
		T.eq(a.ns.ParseStake("10s"), nil)
	end,
	["Plus und Minus: Gold in Einerschritten, Silber in Zehnerschritten"] = function(T)
		local _, a = one()
		local S = a.ns.StakeStep
		local v, way = 10, {}
		for i = 1, 11 do v = S(v, "silver", 1) way[i] = v end
		T.eq(table.concat(way, " "), "20 30 40 50 60 70 80 90 100 110 120")
		for i = 1, 12 do v = S(v, "silver", -1) way[i] = v end
		T.eq(table.concat(way, " "), "110 100 90 80 70 60 50 40 30 20 10 10", "nie unter 10 Silber")
		T.eq(S(10, "gold", 1), 110) T.eq(S(110, "gold", -1), 10) T.eq(S(100, "gold", -1), 10, "nie ganz auf null") T.eq(S(40, "gold", -1), 40)
		T.eq(S(150000, "gold", 1), 150100, "auch bei viel Gold um eins")
		T.eq(S(15, "silver", 1), 20) T.eq(S(15, "silver", -1), 10) T.eq(S(7, "silver", -1), 7)
		T.eq(S(0, "silver", 1), 10) T.eq(S(0, "silver", -1), 0) T.eq(S(0, "gold", 1), 100) T.eq(S(0, "gold", -1), 0)
		T.eq(S(20000000, "gold", 1), 20000000) T.eq(S(20000000, "silver", 1), 20000000)
	end,
	["Gemerkte Partien aus der Zeit mit ganzem Gold werden einmal umgerechnet"] = function(T)
		local _, a, w = one()
		local m = a.ns.Mine()
		m.unit = nil
		m.live.x = { to = "Bert", game = "tod", stake = 5 } m.late.y = { from = "Bert", game = "tod", stake = 7, t = a.ns.Now() } m.rounds.z = { game = "tod", stake = 9, seats = {}, me = 1, t = a.ns.Now() }
		m = a.ns.Mine() m = a.ns.Mine()
		T.eq(m.live.x.stake, 500) T.eq(m.late.y.stake, 700) T.eq(m.rounds.z.stake, 900)
	end,
	["offen, Liste und Summen"] = function(T)
		local D = one()
		local seen = {}
		D.Game("Bert", "a", "ttt", 150 * G) D.Game("Carl", "b", "ttt", -40 * G) D.Game("Dora", "c", "ttt", 5 * G) D.Pay("Dora", 5 * G, false) D.Void("Emil")
		T.eq(D.Get("Emil").void, 1) T.ok(not D.Open("Emil")) T.ok(D.Open("Bert")) T.ok(not D.Open("Fremd"))
		local l, me, them = D.List()
		for _, e in ipairs(l) do seen[#seen + 1] = e.name end
		T.eq(table.concat(seen, ","), "Bert,Carl") T.eq(me, 150 * G) T.eq(them, 40 * G)
		D.Get("Dora").o = 5 * G T.ok(D.Open("Dora"), "offen, bis auch der andere auf null ist")
	end,
	["Startwerte"] = function(T)
		local _, a = one()
		local o = a.ns.db.opts
		T.eq(o.goldOn, true) T.eq(o.goldMax, 100) T.eq(o.goldTold, false)
	end,
	["übersteht Gildenwechsel und /reload"] = function(T)
		local D, a, w = one()
		D.Game("Bert", "a", "ttt", 50 * G) w:Run(5)
		a.guild = "Andere" a:Event("PLAYER_GUILD_UPDATE") w:Run(5)
		a:Reload() w:Run(5)
		T.eq(a.ns.Deckel.Get("Bert").b, 50 * G)
	end,
	["Charakter aus 1.0 bekommt einen leeren Deckel"] = function(T)
		local D, a = one({ sv = { chars = { Anna = { friends = {}, chats = {}, duel = {}, block = {}, mute = {} } } } })
		T.eq(D.Get("Bert"), nil) D.Game("Bert", "a", "ttt", G) T.eq(a.ns.Mine().tab.Bert.b, G)
	end,
}
