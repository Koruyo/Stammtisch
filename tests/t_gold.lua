-- Spielen um Gold: Einladung, Grenzen, Buchung
local W, Client = ...
local G = 10000

local function two(o, p)
	local w = W.New()
	local a, b = Client.New(w, "Anna", o or {}), Client.New(w, "Bert", p or {})
	w:Run(30)
	return w, a, b
end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return e and e.b or 0 end
local function void(c, name) local e = c.ns.Deckel.Get(name) return e and e.void or 0 end
local function last(c) return c.notices[#c.notices] end
local function go(T, w, a, b, game, stake, wait)
	a.ns.Invite(game or "ttt", "Bert", nil, (stake or 50) * 100) w:Run(2)
	local id, inv = next(b.ns.incoming)
	T.ok(id, "Einladung kam an") T.eq(inv.stake, (stake or 50) * 100)
	T.ok(b.ns.Accept(id, true), "angenommen") w:Run(wait or 40)
	return a.ns.matches[game or "ttt"], b.ns.matches[game or "ttt"]
end
local function wins(w, a, b)
	local x, y = a, b
	if a.ns.matches.ttt.beg == 2 then x, y = b, a end
	for i = 1, 3 do x.ns.Play("ttt", tostring(i)) w:Run(4) if i < 3 then y.ns.Play("ttt", tostring(i + 3)) w:Run(4) end end
	return x, y
end
local function sent(w, from, what, since)
	local n = 0
	for i = since or 1, #w.sent do local m = w.sent[i] if m.from == from and m.prefix == "GPHN4" and m.text:find(what) then n = n + 1 end end
	return n
end

return {
	["ganze Partie um Gold"] = function(T)
		local w, a, b = two()
		local ma, mb = go(T, w, a, b)
		T.eq(ma.state, "play") T.eq(ma.stake, 5000) T.eq(mb.stake, 5000) T.eq(ma.rnd, mb.rnd) T.ok(ma.rnd ~= ma.id)
		T.eq(ma.beg, 3 - mb.beg) T.ok(ma.host) T.ok(not mb.host)
		T.eq(ma.beg, a.ns.Fair.Int(ma.rnd, 1, 2), "wer anfängt, kommt aus dem gemeinsamen Zufall")
		local x, y = wins(w, a, b)
		T.eq(x.ns.matches.ttt.result, 1)
		T.eq(stand(x, y.name), 500000) T.eq(stand(y, x.name), -500000)
		T.eq(x.ns.Mine().duel[y.name].g.ttt.w, 1, "zählt weiter für die Bestenliste") T.eq(x.ns.MyRecord().ttt.w, 1)
		w:Run(60) T.eq(stand(x, y.name), 500000) T.eq(stand(y, x.name), -500000)
	end,
	["alle Goldspiele starten gleich"] = function(T)
		for _, g in ipairs({ "ssp", "vier", "dame", "murmel", "schub", "schach", "raub", "kniffel" }) do
			local w, a, b = two()
			local ma, mb = go(T, w, a, b, g, 5)
			T.ok(ma and mb, g) T.eq(ma.state, "play", g) T.eq(ma.rnd, mb.rnd, g) T.eq(ma.seed, mb.seed, g)
			a.ns.Forfeit(g) w:Run(3)
			T.eq(stand(a, "Bert"), 0, g)
		end
	end,
	["Unentschieden kostet nichts"] = function(T)
		local w, a, b = two()
		local ma = go(T, w, a, b)
		local x, y = a, b
		if ma.beg == 2 then x, y = b, a end
		for i, f in ipairs({ 1, 2, 3, 5, 4, 6, 8, 7, 9 }) do T.ok((i % 2 == 1 and x or y).ns.Play("ttt", tostring(f)), "Zug " .. i) w:Run(4) end
		T.eq(ma.result, 0) T.eq(stand(a, "Bert"), 0) T.eq(stand(b, "Anna"), 0) T.eq(void(a, "Bert"), 0)
	end,
	["Aufgeben"] = function(T)
		local w, a, b = two()
		go(T, w, a, b) a.ns.Forfeit("ttt") w:Run(3)
		T.eq(stand(a, "Bert"), 0) T.eq(stand(b, "Anna"), 0) T.eq(void(a, "Bert"), 0) T.eq(void(b, "Anna"), 0)
		a.ns.CloseMatch("ttt") b.ns.CloseMatch("ttt")
		local ma = go(T, w, a, b)
		local x = ma.beg == 1 and a or b
		x.ns.Play("ttt", "5") w:Run(4)
		a.ns.Forfeit("ttt") w:Run(3)
		T.eq(stand(a, "Bert"), -50 * G) T.eq(stand(b, "Anna"), 50 * G)
	end,
	["Verbindung weg"] = function(T)
		local w, a, b = two()
		local ma = go(T, w, a, b)
		local x = ma.beg == 1 and a or b
		x.ns.Play("ttt", "5") w:Run(4)
		b:Reload() w:Run(40)
		T.eq(ma.state, "over") T.eq(stand(a, "Bert"), 0) T.eq(stand(b, "Anna"), 0) T.eq(void(a, "Bert"), 1)
	end,
	["1.0 bekommt kein Goldspiel"] = function(T)
		local w, a, b = two(nil, { tag = "v1.0.0" })
		T.eq(a.ns.Supports("Bert"), false) T.eq(a.ns.Supports("Niemand"), nil)
		local n = #w.sent
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(3)
		T.eq(last(a), "Bert braucht dafür Stammtisch 1.1.") T.eq(a.ns.pending.ttt, nil) T.eq(sent(w, "Anna", "G[IO]:", n + 1), 0)
		a.ns.Invite("ttt", nil, nil, 5000) w:Run(5)
		T.eq(sent(w, "Anna", "G[IO]:", n + 1), 0) T.eq(next(b.ns.incoming), nil) T.eq(a.ns.pending.ttt, nil)
		-- selbst wenn doch eine ankäme: 1.0 übergeht sie
		a.ns.Tell("Bert", "GI", "ab12cd34", "ttt", "c", 1000, "MAGE", "5000s", "1.2") w:Run(3)
		T.eq(next(b.ns.incoming), nil)
	end,
	["Versionen erkennen"] = function(T)
		local _, a = two()
		for v, s in pairs({ ["1.0.0"] = false, ["1.0.9"] = false, ["1.1.0"] = true, ["1.12.0"] = true, ["2.0.0"] = true, ["6.3.1"] = false, ["x"] = false }) do
			a.ns.players.Bert.version = v T.eq(a.ns.Supports("Bert"), s, v)
		end
	end,
	["Ruf an alle nennt nur Leute mit 1.1"] = function(T)
		local w, a, b = two()
		local c = Client.New(w, "Carl", { tag = "v1.0.0" })
		w:Run(30)
		local n = #w.sent
		a.ns.Invite("ttt", nil, nil, 5000) w:Run(3)
		local _, inv = next(b.ns.incoming)
		T.eq(inv.stake, 5000) T.ok(inv.open) T.eq(next(c.ns.incoming), nil)
		for i = n + 1, #w.sent do T.ok(not (w.sent[i].chan == "GUILD" and w.sent[i].text:find("ttt")), "nichts in den Gildenkanal") end
		b.ns.Accept(inv.id, true) w:Run(40)
		T.eq(a.ns.matches.ttt.stake, 5000) T.eq(b.ns.matches.ttt.state, "play")
	end,
	["Grenzen beim Eingeladenen"] = function(T)
		local w, a, b = two()
		b.ns.db.opts.goldOn = false
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(3)
		T.eq(last(a), "Bert spielt nicht um Gold.") T.eq(next(b.ns.incoming), nil) T.eq(a.ns.pending.ttt, nil)
		b.ns.db.opts.goldOn, b.ns.db.opts.goldMax = true, 40
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(3)
		T.eq(last(a), "Das ist Bert zu viel.") T.eq(next(b.ns.incoming), nil)
		local said = #a.notices
		a.ns.Invite("ttt", nil, nil, 5000) w:Run(3)
		T.eq(next(b.ns.incoming), nil, "offener Ruf erscheint nicht") T.eq(#a.notices, said) a.ns.CancelInvite("ttt")
		a.ns.Invite("ttt", "Bert", nil, 4000) w:Run(3)
		T.ok(next(b.ns.incoming), "keine Sperre, 40 kommt an")
	end,
	["selbst abgeschaltet"] = function(T)
		local w, a, b = two()
		a.ns.db.opts.goldOn = false
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(3)
		T.eq(next(b.ns.incoming), nil) T.eq(a.ns.pending.ttt, nil) T.eq(last(a), "Goldspiele sind bei dir ausgeschaltet.")
	end,
	["zu wenig Gold"] = function(T)
		local w, a, b = two({ money = 49 * G }, { money = 49 * G })
		local n = #w.sent
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(2)
		T.eq(last(a), "So viel Gold hast du nicht dabei.") T.eq(sent(w, "Anna", "GI:", n + 1), 0) T.eq(a.ns.pending.ttt, nil)
		a.money = 50 * G
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(2)
		local id = next(b.ns.incoming)
		T.ok(not b.ns.Accept(id, true)) w:Run(2)
		T.eq(last(b), "So viel Gold hast du nicht dabei.") T.ok(b.ns.incoming[id], "Einladung bleibt stehen") T.eq(sent(w, "Bert", "GA:"), 0)
	end,
	["krummer Einsatz beim Einladen"] = function(T)
		local w, a, b = two()
		for _, s in ipairs({ 0, -5, 12.5, 20000001, "abc", "50s" }) do a.ns.Invite("ttt", "Bert", nil, s) T.eq(a.ns.pending.ttt, nil, tostring(s)) end
		a.ns.Invite("flug", "Bert", nil, 5000) a.ns.Invite("schiff", "Bert", nil, 5000) w:Run(3)
		T.eq(next(a.ns.pending), nil) T.eq(next(b.ns.incoming), nil)
	end,
	["nie von selbst"] = function(T)
		local w, a, b = two()
		local asked = 0
		b.ns.On("ASKGOLD", function() asked = asked + 1 end) a.ns.On("ASKGOLD", function() asked = asked + 1 end)
		a.ns.Invite("ttt", "Bert", nil, 5000) b.ns.Invite("ttt", "Anna", nil, 5000) w:Run(5)
		T.eq(a.ns.matches.ttt, nil) T.eq(b.ns.matches.ttt, nil)
		local n = 0
		for _ in pairs(a.ns.incoming) do n = n + 1 end for _ in pairs(b.ns.incoming) do n = n + 1 end
		T.eq(n, 1, "genau eine Einladung ist zu sehen")
		local c = next(a.ns.incoming) and a or b
		local id = next(c.ns.incoming)
		T.ok(not c.ns.Accept(id)) T.eq(asked, 1) T.ok(c.ns.incoming[id])
		c.ns.Accept(id, true) w:Run(40)
		T.eq(a.ns.matches.ttt.state, "play")
		local x, y = wins(w, a, b)
		x.ns.Rematch("ttt") w:Run(3)
		local _, inv = next(y.ns.incoming)
		T.eq(inv.stake, 5000, "Revanche um denselben Einsatz")
		y.ns.Rematch("ttt") w:Run(3)
		T.eq(asked, 2) T.eq(y.ns.accepting.ttt, nil)
	end,
	["Gold trifft auf Einladung ohne Gold"] = function(T)
		for i = 1, 2 do
			local w, a, b = two()
			if i == 1 then a.ns.Invite("ttt", "Bert", nil, 5000) b.ns.Invite("ttt", "Anna") else a.ns.Invite("ttt", "Bert") b.ns.Invite("ttt", "Anna", nil, 5000) end
			w:Run(20)
			T.eq(stand(a, "Bert"), 0)
			for _, c in ipairs({ a, b }) do T.ok(not (c.ns.matches.ttt and c.ns.matches.ttt.stake), "kein Goldspiel ohne Zustimmung") end
		end
	end,
	["falsche geheime Zahl"] = function(T)
		local w, a, b = two()
		a.ns.Fair.Commit = function() return ("ab"):rep(20) end
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(2)
		b.ns.Accept((next(b.ns.incoming)), true) w:Run(5)
		T.eq(b.ns.matches.ttt, nil) T.eq(b.ns.accepting.ttt, nil) T.eq(last(b), "Unstimmiger Start, kein Spiel.")
		T.ok(a.ns.matches.ttt.state == "over", "auch drüben vorbei") T.eq(stand(a, "Bert"), 0) T.eq(stand(b, "Anna"), 0)
	end,
	["Start ohne geheime Zahl zählt nicht"] = function(T)
		local w, a, b = two()
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(2)
		local id = next(b.ns.incoming)
		b.ns.OnGameMessage("WHISPER", "Anna", { "S", id, "1", "1000" }) T.eq(b.ns.matches.ttt, nil)
		a.ns.OnGameMessage("WHISPER", "Bert", { "A", id, "1000", "MAGE" }) T.eq(a.ns.matches.ttt, nil, "nur mit GA")
		b.ns.Accept(id, true)
		b.ns.OnGameMessage("WHISPER", "Anna", { "S", id, "1", "1000" }) T.eq(b.ns.matches.ttt, nil)
	end,
	["krumme Nachricht"] = function(T)
		local w, a, b = two()
		local function try(...) b.ns.OnGameMessage("WHISPER", "Anna", { ... }) T.eq(next(b.ns.incoming), nil, table.concat({ ... }, ":")) end
		for i, s in ipairs({ "0s", "-5s", "1e9", "x", "", "12.5s", "50" }) do try("GI", "aa" .. i, "ttt", "c", "1000", "MAGE", s, "1.2") end
		try("GI", "bb1", "flug", "1", "1000", "MAGE", "5000s", "1.2") try("GI", "bb2", "schiff", "c", "1000", "MAGE", "5000s", "1.2")
		try("GI", "bb3", "ttt", "c", "1000", "MAGE", "5000s") try("GI", "bb4", "ttt", "quatsch", "1000", "MAGE", "5000s", "1.2") try("GI", "bb5")
		b.ns.OnGameMessage("GUILD", "Anna", { "GI", "bb6", "ttt", "c", "1000", "MAGE", "5000s", "1.2" }) T.eq(next(b.ns.incoming), nil)
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(2)
		local id = next(b.ns.incoming)
		a.ns.OnGameMessage("WHISPER", "Bert", { "GA", id, "1000", "MAGE", "" }) a.ns.OnGameMessage("WHISPER", "Bert", { "GA", id, "1000", "MAGE" }) a.ns.OnGameMessage("WHISPER", "Bert", { "GA", id, "1000", "MAGE", "A:B" })
		T.eq(a.ns.matches.ttt, nil) T.ok(a.ns.pending.ttt)
	end,
	["der Verlauf nennt den Betrag"] = function(T)
		local w, a, b = two()
		go(T, w, a, b)
		T.eq(a.ns.Chat("Bert").log[1].x, "Du forderst Bert: Tic Tac Toe um 50 Gold")
		T.eq(b.ns.Chat("Anna").log[1].x, "Anna fordert dich: Tic Tac Toe um 50 Gold")
		local x, y = wins(w, a, b)
		local l = x.ns.Chat(y.name).log
		T.eq(l[#l].x, "Tic Tac Toe um 50 Gold: Du gewinnst")
	end,
	["ohne Gold wie bisher"] = function(T)
		local function run(tag)
			math.randomseed(5)
			local w, a, b = two({ tag = tag }, { tag = tag })
			a.ns.Invite("ttt", "Bert") w:Run(3) b.ns.Accept((next(b.ns.incoming))) w:Run(40)
			wins(w, a, b)
			local l = { Anna = {}, Bert = {} }
			for _, m in ipairs(w.sent) do
				local body = m.prefix == "GPHN4" and m.text:match("^E:%w+:%d+:%d+:%w+:(.*)$")
				if body then table.insert(l[m.from], (body:gsub("^(%a+):%w+", "%1:#"):gsub("%d+", "#"))) end
			end
			table.sort(l.Anna) table.sort(l.Bert)
			return table.concat(l.Anna, "\n") .. "\n--\n" .. table.concat(l.Bert, "\n")
		end
		T.eq(run(nil), run("v1.0.0"))
	end,
}
