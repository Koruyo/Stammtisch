-- Glücksspiele: Ablauf aus dem gemeinsamen Zufall, sofort gebucht, Nachbuchen nach einem Abbruch
local W, Client = ...
local G = 10000
local ALL = { { "hoch", "1" }, { "hoch", "2" }, { "tod", "100" }, { "tod", "1000" }, { "muenze", "1" }, { "muenze", "3" } }

local function two(o, p)
	local w = W.New()
	local a, b = Client.New(w, "Anna", o or {}), Client.New(w, "Bert", p or {})
	w:Run(30)
	return w, a, b
end
local solo
local function one() solo = solo or Client.New(W.New(), "Anna", {}) return solo.ns end
local function key(ns, i) return ns.Fair.Key("ab12cd" .. i, ns.Fair.Letters(32), ns.Fair.Letters(32)) end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return e and e.b or 0 end
local function void(c, name) local e = c.ns.Deckel.Get(name) return e and e.void or 0 end
local function booked(c, name) local n, e = 0, c.ns.Deckel.Get(name) for _, l in ipairs(e and e.log or {}) do if l.k == "g" then n = n + 1 end end return n end
local function last(c) return c.notices[#c.notices] end
local function heard(c, text) for _, t in ipairs(c.notices) do if t:find(text, 1, true) then return true end end return false end
local function sent(w, from, what, since)
	local n = 0
	for i = since or 1, #w.sent do local m = w.sent[i] if m.from == from and m.prefix == "GPHN4" and m.text:find(what) then n = n + 1 end end
	return n
end
local function ask(T, w, a, b, game, mode, stake)
	a.ns.Invite(game, "Bert", mode, stake and stake * 100) w:Run(2)
	local id = next(b.ns.incoming)
	T.ok(id, "Einladung kam an")
	return id
end
local function go(T, w, a, b, game, mode, stake, wait)
	T.ok(b.ns.Accept(ask(T, w, a, b, game, mode, stake), true), "angenommen") w:Run(wait or 3)
	return a.ns.matches[game], b.ns.matches[game]
end
local function sum(v) local n = 0 for _, x in ipairs(v) do n = n + x end return n end
-- bis zum Ende spielen, beide werfen, sobald sie dürfen
local function finish(T, w, a, b, game)
	local ma, mb = a.ns.matches[game], b.ns.matches[game]
	for _ = 1, 4000 do
		if ma.state == "over" and mb.state == "over" then return ma, mb end
		a.ns.Play(game, "w") b.ns.Play(game, "w") w:Run(0.25)
	end
	T.ok(false, "Partie endet nicht")
end
-- Zug für Zug prüfen: Der Plan ist in sich richtig
local function sane(T, game, mode, p)
	local who, n = p.first, #p.steps
	T.ok(n > 0)
	local heads, tails = 0, 0
	for i, s in ipairs(p.steps) do
		T.eq(s.who, who, "abwechselnd") who = who == "h" and "g" or "h"
		if game == "hoch" then
			T.eq(#s.v, tonumber(mode)) for _, v in ipairs(s.v) do T.ok(v >= 1 and v <= 6 and v % 1 == 0) end
			if i % 2 == 0 then
				local d = sum(p.steps[i - 1].v) - sum(s.v)
				T.eq(d ~= 0, i == n, "nur der letzte Durchgang entscheidet")
				if d ~= 0 then T.eq(p.win, d > 0 and p.steps[i - 1].who or s.who) end
			end
		elseif game == "tod" then
			T.eq(s.max, i == 1 and tonumber(mode) or p.steps[i - 1].v, "von 1 bis zur letzten Zahl")
			T.ok(s.v >= 1 and s.v <= s.max and s.v % 1 == 0) T.eq(s.v == 1, i == n)
			if i == n then T.ok(p.win ~= s.who, "die 1 verliert") end
		else
			T.ok(s.v == 1 or s.v == 2) if s.v == 1 then heads = heads + 1 else tails = tails + 1 end
			local need = mode == "3" and 2 or 1
			T.eq(heads == need or tails == need, i == n)
			if i == n then T.eq(p.win, heads == need and "h" or "g", "Kopf ist der Einladende") end
		end
	end
	if game == "hoch" then T.eq(n % 2, 0) end
end

local TESTS = {
	["Bestenliste bleibt gleich"] = function(T)
		local w, a, b = two()
		local before = table.concat(a.ns.GAMES, " ")
		T.eq(before, "ttt ssp vier dame murmel schub schach raub schiff kniffel flug")
		T.eq(table.concat(a.ns.PLAY, " "), before .. " hoch tod muenze")
		local old = a.ns.MyRecord().v
		for i, s in ipairs(ALL) do
			go(T, w, a, b, s[1], s[2], i % 2 == 0 and 5 or nil)
			local ma = finish(T, w, a, b, s[1])
			T.eq(ma.delta, nil) T.eq(ma.rated, false) T.eq(a.ns.MyRating(s[1]), 1000)
			a.ns.CloseMatch(s[1]) b.ns.CloseMatch(s[1]) w:Run(1)
		end
		T.eq(a.ns.MyRecord().v, old, "Datensatz nicht angefasst") T.eq(next(a.ns.Duels()), nil) T.eq(next(b.ns.Duels()), nil)
		for _, g in ipairs({ "hoch", "tod", "muenze" }) do T.eq(a.ns.MyRecord()[g], nil) end
		T.eq(#a.ns.PersonalRanking("all"), 0) T.eq(a.ns.Total("Anna"), 1000)
	end,
	["ohne Gold: beide sehen dasselbe, nichts wird gebucht"] = function(T)
		for _, s in ipairs(ALL) do
			local w, a, b = two()
			local ma, mb = go(T, w, a, b, s[1], s[2])
			T.ok(ma and mb) T.eq(ma.roll, nil, "kein Auswürfeln vorher") T.eq(ma.turn, 3 - mb.turn) T.eq(ma.fate, nil)
			T.ok(ma.host) T.ok(not mb.host)
			finish(T, w, a, b, s[1])
			T.eq(ma.result, -mb.result) T.eq(ma.result, ma.plan.win == "h" and 1 or -1) T.eq(ma.moves, #ma.plan.steps)
			T.eq(a.ns.Deckel.Get("Bert"), nil) T.eq(b.ns.Deckel.Get("Anna"), nil)
		end
	end,
	["gegen Gobbo"] = function(T)
		local w = W.New() local a = Client.New(w, "Anna", {}) w:Run(2)
		for _, s in ipairs(ALL) do
			a.ns.db.opts.mode[s[1]] = s[2]
			for _ = 1, 4 do
				a.ns.StartBot(s[1], "e")
				local m = a.ns.matches[s[1]]
				T.ok(m.host) T.eq(m.stake, nil) T.eq(m.fate, nil)
				for _ = 1, 2000 do if m.state == "over" then break end a.ns.Play(s[1], "w") w:Run(0.25) end
				T.eq(m.state, "over") T.eq(m.result, m.plan.win == "h" and 1 or -1)
				a.ns.CloseMatch(s[1])
			end
		end
		T.eq(next(a.ns.Mine().tab), nil)
	end,
	["niemand wirft von selbst"] = function(T)
		local w, a, b = two()
		for _, s in ipairs(ALL) do
			local ma, mb = go(T, w, a, b, s[1], s[2], 5)
			w:Run(60)
			T.eq(ma.moves, 0) T.eq(mb.moves, 0) T.eq(ma.state, "play")
			local x = ma.turn == 1 and a or b
			T.ok(x.ns.Play(s[1], "w")) w:Run(60)
			T.ok(ma.moves == 1 and mb.moves == 1, "nach dem ersten Wurf wartet der andere") 
			a.ns.Forfeit(s[1]) w:Run(3) a.ns.CloseMatch(s[1]) b.ns.CloseMatch(s[1])
		end
	end,
	["nur gültige Würfe zählen"] = function(T)
		local ns = one()
		for _, g in ipairs({ "hoch", "tod", "muenze" }) do
			local ok = ns.Rules[g].check
			T.ok(ok({}, 1, "w")) T.ok(ok({}, 2, "w-45.30")) T.ok(ok({}, 2, "w5.-3"))
			for _, x in ipairs({ "", "x", "w1", "wabc", "w1.2.3", "ww", "6", "w-45.30x" }) do T.ok(not ok({}, 2, x), x) end
		end
	end,
	["Wurfrichtung kommt beim anderen an"] = function(T)
		local w, a, b = two()
		local ma = go(T, w, a, b, "hoch", "2")
		local x, y = a, b
		if ma.turn == 2 then x, y = b, a end
		local aim
		y.ns.On("PLACED", function(_, who, info) if who == 2 then aim = info.aim end end)
		T.ok(x.ns.Play("hoch", "w-45.30")) w:Run(2)
		T.eq(aim, "-45.30")
	end,
	["sofort gebucht"] = function(T)
		for _, s in ipairs(ALL) do
			local w, a, b = two()
			local ma, mb = go(T, w, a, b, s[1], s[2], 50)
			T.eq(ma.moves, 0) T.eq(ma.rnd, mb.rnd) T.ok(ma.rnd ~= ma.id)
			local f = ma.plan.win == "h" and 1 or -1
			T.eq(ma.fate, f) T.eq(mb.fate, -f)
			T.eq(stand(a, "Bert"), f * 50 * G) T.eq(stand(b, "Anna"), -f * 50 * G)
			T.eq(next(a.ns.Mine().tell), nil, "Aufdeckung bestätigt") T.eq(next(b.ns.Mine().late), nil)
			w:Run(20) finish(T, w, a, b, s[1])
			T.eq(ma.result, f) T.eq(mb.result, -f) w:Run(30)
			T.eq(stand(a, "Bert"), f * 50 * G) T.eq(stand(b, "Anna"), -f * 50 * G) T.eq(booked(a, "Bert"), 1) T.eq(booked(b, "Anna"), 1)
		end
	end,
	["Aufgeben ändert nichts"] = function(T)
		for seed = 1, 6 do
			math.randomseed(seed)
			local w, a, b = two()
			local ma, mb = go(T, w, a, b, "tod", "100", 50)
			if seed > 3 then (ma.turn == 1 and a or b).ns.Play("tod", "w") w:Run(2) end
			a.ns.Forfeit("tod") w:Run(3)
			T.eq(ma.result, ma.fate) T.eq(mb.result, mb.fate) T.eq(stand(a, "Bert"), ma.fate * 50 * G) T.eq(stand(b, "Anna"), mb.fate * 50 * G)
			if ma.fate == 1 then T.eq(ma.reason, "Das Ergebnis stand schon fest.") T.eq(mb.reason, "Das Ergebnis stand schon fest.") end
			T.eq(void(a, "Bert"), 0) T.eq(void(b, "Anna"), 0)
		end
	end,
	["Trennen ändert nichts"] = function(T)
		for seed = 1, 6 do
			math.randomseed(seed)
			local w, a, b = two()
			local ma = go(T, w, a, b, "muenze", "3", 50)
			local f = ma.fate
			;(ma.turn == 1 and a or b).ns.Play("muenze", "w") w:Run(3)
			b:Reload() w:Run(60)
			T.eq(ma.state, "over") T.eq(ma.result, f) T.eq(stand(a, "Bert"), f * 50 * G) T.eq(stand(b, "Anna"), -f * 50 * G)
			T.eq(void(a, "Bert"), 0) T.eq(void(b, "Anna"), 0) T.eq(booked(b, "Anna"), 1)
		end
	end,
	["Annehmender verschwindet vor dem Start"] = function(T)
		for seed = 1, 8 do
			math.randomseed(seed)
			local w, a, b = two()
			-- schon eine offene Schuld in die eine oder andere Richtung, damit der Vergleich etwas übernehmen könnte
			local old = (seed % 2 == 0 and 100 or -100) * G
			a.ns.Deckel.Game("Bert", "alt", "ttt", old) b.ns.Deckel.Game("Anna", "alt", "ttt", -old) w:Run(30)
			T.ok(b.ns.Accept(ask(T, w, a, b, "hoch", "1", 50), true))
			T.ok(next(b.ns.Mine().late), "gemerkt")
			for _ = 1, 200 do if a.ns.matches.hoch then break end w:Step() end
			T.ok(a.ns.matches.hoch, "Anna hat gestartet") T.eq(b.ns.matches.hoch, nil)
			local f = a.ns.matches.hoch.fate
			if seed > 4 then w.drop.Bert = true w:Run(seed > 6 and 1500 or 5) w.drop.Bert = nil end
			b:Reload() w:Run(90)
			T.eq(stand(a, "Bert"), old + f * 50 * G) T.eq(stand(b, "Anna"), -old - f * 50 * G) T.eq(booked(b, "Anna"), 2) T.eq(booked(a, "Bert"), 2)
			T.eq(void(b, "Anna"), 0) T.eq(next(b.ns.Mine().late), nil) T.eq(next(a.ns.Mine().tell), nil)
			T.ok(heard(b, "Nachgetragen"), "sagt Bescheid") T.eq(a.ns.matches.hoch.state, "over") T.eq(a.ns.matches.hoch.result, f)
			b:Reload() w:Run(60) T.eq(booked(b, "Anna"), 2, "nicht doppelt")
		end
	end,
	["beide laden neu, bevor der Start ankommt"] = function(T)
		local w, a, b = two()
		T.ok(b.ns.Accept(ask(T, w, a, b, "muenze", "1", 50), true))
		for _ = 1, 200 do if a.ns.matches.muenze then break end w:Step() end
		local f = a.ns.matches.muenze.fate
		w.drop.Bert = true a:Reload() b:Reload() w:Run(5) w.drop.Bert = nil
		b:Reload() w:Run(120)
		T.eq(stand(a, "Bert"), f * 50 * G) T.eq(stand(b, "Anna"), -f * 50 * G) T.eq(next(a.ns.Mine().tell), nil)
	end,
	["Nachholen mit falscher Zahl"] = function(T)
		local w, a, b = two()
		b.ns.Mine().late.ab12cd34 = { from = "Anna", game = "tod", mode = "100", stake = 5000, hash = b.ns.Fair.Commit("ab12cd34", ("r"):rep(32)), num = "zahl", t = b.ns.Now() }
		a.ns.Tell("Bert", "GS", "ab12cd34", 1000, ("f"):rep(32)) w:Run(3)
		T.eq(stand(b, "Anna"), 0) T.eq(booked(b, "Anna"), 0) T.ok(b.ns.Mine().late.ab12cd34, "bleibt gemerkt")
		-- ein anderer kann auch mit der richtigen Zahl nichts buchen
		local c = Client.New(w, "Carl", {}) w:Run(20)
		c.ns.Tell("Bert", "GS", "ab12cd34", 1000, ("r"):rep(32)) w:Run(3)
		T.eq(stand(b, "Carl"), 0) T.eq(stand(b, "Anna"), 0)
		a.ns.Tell("Bert", "GS", "ab12cd34", 1000, ("r"):rep(32)) w:Run(3)
		T.eq(math.abs(stand(b, "Anna")), 50 * G) T.eq(b.ns.Mine().late.ab12cd34, nil)
	end,
	["kein Start"] = function(T)
		local w, a, b = two()
		local id = ask(T, w, a, b, "tod", "100", 50)
		local tell = a.ns.Tell
		a.ns.Tell = function(to, cmd, ...) if cmd ~= "GS" then tell(to, cmd, ...) end end
		b.ns.Accept(id, true) w:Run(100)
		T.eq(b.ns.matches.tod, nil) T.eq(b.ns.accepting.tod, nil) T.eq(stand(b, "Anna"), 0) T.eq(void(b, "Anna"), 1)
		b:Reload() w:Run(10) T.eq(void(b, "Anna"), 1, "nur einmal gezählt")
	end,
	["zu später Start wird trotzdem gebucht"] = function(T)
		local w, a, b = two()
		local id = ask(T, w, a, b, "tod", "100", 50)
		local tell, kept = a.ns.Tell, nil
		a.ns.Tell = function(to, cmd, ...) if cmd == "GS" then kept = { to, cmd, ... } else tell(to, cmd, ...) end end
		b.ns.Accept(id, true) w:Run(80)
		T.eq(void(b, "Anna"), 1) T.eq(stand(b, "Anna"), 0)
		tell(unpack(kept)) w:Run(3)
		T.eq(math.abs(stand(b, "Anna")), 50 * G) T.eq(void(b, "Anna"), 0, "doch kein Spiel ohne Ergebnis") T.eq(b.ns.matches.tod, nil)
	end,
	["Da war jemand schneller: nichts bleibt gemerkt"] = function(T)
		local w, a, b = two()
		local c = Client.New(w, "Carl", {}) w:Run(20)
		a.ns.Invite("muenze", nil, "1", 5000) w:Run(3)
		local ib, ic = next(b.ns.incoming), next(c.ns.incoming)
		T.ok(ib and ic)
		b.ns.Accept(ib, true) c.ns.Accept(ic, true) w:Run(10)
		local m = a.ns.matches.muenze
		local x = m.opp == "Bert" and c or b
		T.eq(x.ns.matches.muenze, nil) T.eq(next(x.ns.Mine().late), nil) T.eq(void(x, "Anna"), 0) T.eq(stand(x, "Anna"), 0)
	end,
	["gemerktes verfällt nach zwei Wochen"] = function(T)
		local w, a, b = two()
		local now = b.ns.Now()
		b.ns.Mine().late.alt = { from = "Anna", game = "tod", mode = "100", stake = 500, hash = "1.2", num = "x", t = now - 15 * 86400 }
		b.ns.Mine().late.neu = { from = "Anna", game = "tod", mode = "100", stake = 500, hash = "1.2", num = "x", t = now - 13 * 86400 }
		b.ns.Mine().tell.alt = { to = "Carl", secret = "x", t = now - 15 * 86400 }
		b.ns.Mine().tell.neu = { to = "Carl", secret = "x", t = now - 13 * 86400 }
		b:Reload() w:Run(3)
		T.eq(b.ns.Mine().late.alt, nil) T.eq(b.ns.Mine().tell.alt, nil) T.ok(b.ns.Mine().late.neu) T.ok(b.ns.Mine().tell.neu)
		T.eq(void(b, "Anna"), 1)
	end,
	["Nachtrag geht auch, wenn beide nicht mehr befreundet sind"] = function(T)
		for _, asks in ipairs({ "a", "b" }) do -- wer von beiden sich zuerst meldet
			local w, a, b = two()
			T.ok(b.ns.Accept(ask(T, w, a, b, "hoch", "1", 50), true))
			for _ = 1, 200 do if a.ns.matches.hoch then break end w:Step() end
			local f = a.ns.matches.hoch.fate
			w.drop.Bert = true w:Run(3) b.guild = "Andere"
			if asks == "a" then b:Reload() w.drop.Bert = nil a:Reload() else a:Reload() w:Run(200) w.drop.Bert = nil b:Reload() end
			w:Run(60)
			T.eq(stand(a, "Bert"), f * 50 * G, asks) T.eq(stand(b, "Anna"), -f * 50 * G, asks)
		end
	end,
	["Nachtrag geht auch, wenn der Deckel sonst leer ist"] = function(T)
		local null
		for seed = 1, 6 do
			math.randomseed(seed)
			local w, a, b = two()
			local old = 50 * G
			a.ns.Deckel.Game("Bert", "alt", "ttt", old) b.ns.Deckel.Game("Anna", "alt", "ttt", -old) w:Run(30)
			T.ok(b.ns.Accept(ask(T, w, a, b, "muenze", "1", 50), true))
			for _ = 1, 200 do if a.ns.matches.muenze then break end w:Step() end
			w.drop.Bert = true w:Run(1500) w.drop.Bert = nil b:Reload() w:Run(60)
			T.eq(stand(b, "Anna"), -stand(a, "Bert")) T.eq(booked(b, "Anna"), 2) T.eq(next(b.ns.Mine().late), nil)
			null = null or stand(a, "Bert") == 0
		end
		T.ok(null, "einmal ging es genau auf")
	end,
	["1.0 als Gegner"] = function(T)
		local w, a, b = two(nil, { tag = "v1.0.0" })
		local n = #w.sent
		for _, g in ipairs({ "hoch", "tod", "muenze" }) do
			for _, s in ipairs({ false, 50 }) do
				a.ns.Invite(g, "Bert", nil, s or nil) w:Run(2)
				T.eq(last(a), "Bert braucht dafür Stammtisch 1.1.") T.eq(a.ns.pending[g], nil)
				a.ns.Invite(g, nil, nil, s or nil) w:Run(2) T.eq(a.ns.pending[g], nil)
			end
		end
		T.eq(sent(w, "Anna", "[IO]:", n + 1), 0) T.eq(next(b.ns.incoming), nil)
	end,
	["offener Ruf ohne Gold geht nur einzeln raus"] = function(T)
		local w, a, b = two()
		local n = #w.sent
		a.ns.Invite("hoch", nil, "2") w:Run(3)
		local id, inv = next(b.ns.incoming)
		T.ok(inv and inv.open) T.eq(inv.stake, nil)
		for i = n + 1, #w.sent do T.ok(not (w.sent[i].chan == "GUILD" and w.sent[i].text:find("hoch")), "nichts in den Gildenkanal") end
		b.ns.Accept(id) w:Run(4)
		T.ok(a.ns.matches.hoch and b.ns.matches.hoch) finish(T, w, a, b, "hoch")
	end,
	["Revanche: der Fordernde hat Kopf"] = function(T)
		local w, a, b = two()
		go(T, w, a, b, "muenze", "1", 20) finish(T, w, a, b, "muenze")
		b.ns.Rematch("muenze") w:Run(2)
		local id, inv = next(a.ns.incoming)
		T.eq(inv.stake, 2000) T.eq(inv.mode, "1") a.ns.Accept(id, true) w:Run(4)
		T.ok(b.ns.matches.muenze.host) T.ok(not a.ns.matches.muenze.host)
	end,
}
for _, s in ipairs(ALL) do
	TESTS["Plan ist richtig: " .. s[1] .. " " .. s[2]] = function(T)
		local ns = one()
		for i = 1, 5000 do sane(T, s[1], s[2], ns.Gamble.Plan(s[1], s[2], key(ns, i))) end
	end
	TESTS["keiner ist im Vorteil: " .. s[1] .. " " .. s[2]] = function(T)
		local ns = one()
		local n, h, f = 20000, 0, 0
		for i = 1, n do
			-- die Hälfte mit kurzer Nummer wie bei Partien ohne Gold
			local p = ns.Gamble.Plan(s[1], s[2], i % 2 == 0 and key(ns, i) or string.format("%x%x", math.random(4096, 65535), math.random(4096, 65535)))
			if p.win == "h" then h = h + 1 end
			if p.first == p.win then f = f + 1 end
		end
		T.near(h / n, 0.5, 0.02, "Einladender gewinnt") T.near(f / n, 0.5, 0.03, "wer anfängt, gewinnt")
	end
end
return TESTS
