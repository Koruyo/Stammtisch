-- Glücksspiele mit dem /roll des Servers
local W, Client = ...
local G = 10000
local ALL = { { "hoch", "1" }, { "hoch", "2" }, { "tod", "100" }, { "tod", "1000" }, { "muenze", "1" }, { "muenze", "3" } }
local function two(o, p)
	local w = W.New()
	local a, b = Client.New(w, "Anna", o or {}), Client.New(w, "Bert", p or {})
	a.group, b.group = { "Bert" }, { "Anna" } -- um Gold geht es nur in einer Gruppe
	w:Run(30)
	a.ns.db.opts.srvRoll = true
	return w, a, b
end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return e and e.b or 0 end
local function void(c, name) local e = c.ns.Deckel.Get(name) return e and e.void or 0 end
local function heard(c, text) for _, t in ipairs(c.notices) do if t:find(text, 1, true) then return true end end return false end
local function go(T, w, a, b, game, mode, stake)
	a.ns.Invite(game, "Bert", mode, stake and stake * 100) w:Run(2)
	local id = next(b.ns.incoming)
	T.ok(id, "Einladung kam an") T.ok(b.ns.incoming[id].srv, "mit /roll")
	T.ok(b.ns.Accept(id, true), "angenommen") w:Run(4)
	return a.ns.matches[game], b.ns.matches[game]
end
local function both(a, b, game) a.ns.Play(game, "w") b.ns.Play(game, "w") end
local function finish(T, w, a, b, game)
	local ma, mb = a.ns.matches[game], b.ns.matches[game]
	for _ = 1, 4000 do
		if ma.state == "over" and mb.state == "over" then return ma, mb end
		both(a, b, game) w:Run(0.25)
	end
	T.ok(false, "Partie endet nicht")
end
-- bis mindestens n Würfe gefallen sind und noch gespielt wird
local function midway(T, w, a, b, n)
	for _ = 1, 40 do
		local ma, mb = go(T, w, a, b, "tod", "1000", 10)
		for _ = 1, 200 do if ma.moves >= n or ma.state == "over" then break end both(a, b, "tod") w:Run(0.25) end
		w:Run(1)
		if ma.state == "play" and mb.state == "play" then return ma, mb end
		w:Run(5) a.ns.CloseMatch("tod") b.ns.CloseMatch("tod")
	end
	error("kein Zwischenstand")
end

return {
	["alle Spiele: Zahlen kommen vom Server, beide sehen dasselbe, Deckel stimmt"] = function(T)
		local w, a, b = two()
		local sum = 0
		for _, s in ipairs(ALL) do
			local from = #w.rolls
			local ma, mb = go(T, w, a, b, s[1], s[2], 10)
			T.ok(ma.srv and mb.srv) T.eq(stand(a, "Bert"), sum, "vor dem ersten Wurf ist nichts gebucht")
			finish(T, w, a, b, s[1])
			T.eq(ma.result, -mb.result)
			sum = sum + ma.result * 10 * G
			T.eq(stand(a, "Bert"), sum) T.eq(stand(b, "Anna"), -sum)
			-- der Ablauf ist genau das, was der Server gewürfelt hat
			local k = from
			for _, st in ipairs(ma.plan.steps) do
				for _, v in ipairs(type(st.v) == "table" and st.v or { st.v }) do k = k + 1 T.eq(v, w.rolls[k].v) T.eq(w.rolls[k].who, (st.who == "h") and "Anna" or "Bert") end
			end
			T.eq(k, #w.rolls, "kein Wurf zu viel")
			w:Run(5) a.ns.CloseMatch(s[1]) b.ns.CloseMatch(s[1])
		end
	end,
	["niemand würfelt von selbst, Doppelklick würfelt einmal"] = function(T)
		local w, a, b = two()
		local ma, mb = go(T, w, a, b, "tod", "1000")
		w:Run(40) T.eq(#w.rolls, 0)
		local c = ma.turn == 1 and a or b
		T.ok(c.ns.Play("tod", "w")) T.ok(not c.ns.Play("tod", "w")) w:Run(20)
		T.eq(#w.rolls, 1) T.eq(ma.moves, 1) T.eq(mb.moves, 1)
	end,
	["selbst getipptes /roll zählt, Nachwürfeln nicht"] = function(T)
		local w, a, b = two()
		local ma, mb = go(T, w, a, b, "tod", "1000", 10)
		local c, d = ma.turn == 1 and a or b, ma.turn == 1 and b or a
		c.env.RandomRoll(1, 100) w:Run(2) T.eq(ma.moves, 0, "falscher Bereich")
		d.env.RandomRoll(1, 1000) w:Run(2) T.eq(ma.moves, 0, "nicht dran")
		c.env.RandomRoll(1, 1000) c.env.RandomRoll(1, 1000) c.env.RandomRoll(1, 1000) w:Run(3)
		T.eq(ma.moves, 1) T.eq(mb.moves, 1) T.eq(ma.plan.steps[1].v, w.rolls[3].v) T.eq(mb.plan.steps[1].v, w.rolls[3].v)
	end,
	["wer eine andere Zahl meldet, ändert nichts: es gilt der Chat"] = function(T)
		local w, a, b = two()
		local ma, mb = go(T, w, a, b, "tod", "1000", 10)
		local c, d, mc, md = a, b, ma, mb
		if ma.turn ~= 1 then c, d, mc, md = b, a, mb, ma end
		c.env.RandomRoll(1, 1000)
		local v = w.rolls[#w.rolls].v
		mc.state = "weg" -- das eigene Addon hält still, die Meldung ist gefälscht
		c.ns.Tell(d.name, "M", mc.id, 1, "w", tostring(v % 1000 + 1)) w:Run(3)
		T.eq(md.moves, 1) T.eq(md.plan.steps[1].v, v)
	end,
	["zu weit weg: ohne Ergebnis, mit Erklärung auf beiden Seiten"] = function(T)
		local w, a, b = two()
		local ma, mb = go(T, w, a, b, "tod", "1000")
		w.far = true
		both(a, b, "tod") w:Run(12)
		T.eq(ma.state, "over") T.eq(mb.state, "over") T.eq(ma.result, nil) T.eq(mb.result, nil)
		T.eq(stand(a, "Bert"), 0) T.eq(stand(b, "Anna"), 0)
		T.ok(ma.reason:find("nicht gesehen", 1, true) and mb.reason:find("nicht gesehen", 1, true), ma.reason .. " / " .. mb.reason)
	end,
	["Aufgeben um Gold ist verloren"] = function(T)
		local w, a, b = two()
		midway(T, w, a, b, 1)
		local x, y = stand(a, "Bert"), stand(b, "Anna")
		a.ns.Forfeit("tod") w:Run(3)
		T.eq(stand(a, "Bert"), x - 10 * G) T.eq(stand(b, "Anna"), y + 10 * G)
	end,
	["Neu laden mitten im Spiel um Gold ist verloren, auf beiden Seiten"] = function(T)
		local w, a, b = two()
		midway(T, w, a, b, 1)
		local x, y = stand(a, "Bert"), stand(b, "Anna")
		b:Reload() w:Run(40)
		T.eq(stand(b, "Anna"), y - 10 * G) T.eq(stand(a, "Bert"), x + 10 * G)
		b:Reload() w:Run(40)
		T.eq(stand(b, "Anna"), y - 10 * G, "nur einmal")
	end,
	["Neu laden vor dem ersten Wurf kostet nichts"] = function(T)
		local w, a, b = two()
		go(T, w, a, b, "tod", "1000", 10)
		b:Reload() w:Run(40)
		T.eq(stand(b, "Anna"), 0) T.eq(stand(a, "Bert"), 0) T.eq(a.ns.matches.tod.state, "over")
	end,
	["Ausloggen: nach einer Minute gewonnen, kurze Aussetzer schaden nicht"] = function(T)
		local w, a, b = two()
		local ma repeat ma = midway(T, w, a, b, 1) if ma.turn ~= 2 then finish(T, w, a, b, "tod") w:Run(5) a.ns.CloseMatch("tod") b.ns.CloseMatch("tod") end until ma.turn == 2
		local x = stand(a, "Bert")
		a.ns.Offline("Bert") w:Run(5) T.eq(ma.state, "play")
		b.ns.Nudge("tod") a.ns.Nudge("tod") w:Run(70) T.eq(ma.state, "play", "er war wieder da")
		w.drop.Bert = true
		a.ns.Offline("Bert") w:Run(30) T.eq(ma.state, "play") w:Run(40)
		T.eq(ma.state, "over") T.eq(stand(a, "Bert"), x + 10 * G)
	end,
	["beide gleichzeitig weg: niemand schuldet etwas dafür"] = function(T)
		local w, a, b = two()
		midway(T, w, a, b, 1)
		local x = stand(a, "Bert")
		a:Reload() b:Reload() w:Run(120)
		T.eq(stand(a, "Bert"), -stand(b, "Anna"))
		T.ok(math.abs(stand(a, "Bert")) <= math.abs(x) + 10 * G)
	end,
	["blockieren ist aufgeben"] = function(T)
		local w, a, b = two()
		midway(T, w, a, b, 1)
		local x = stand(a, "Bert")
		a.ns.Mine().block.Bert = true a.ns.Fire("OFFLINE", "Bert") w:Run(3)
		T.eq(stand(a, "Bert"), x - 10 * G)
	end,
	["nur wer den Wurf sehen kann, darf mitspielen"] = function(T)
		local w, a, b = two()
		b.group = nil
		a.group = { "Cora" }
		a.ns.Invite("tod", "Bert", "100") T.eq(a.ns.pending.tod, nil) T.ok(heard(a, "in derselben Gruppe"))
		a.group = { "Bert" }
		a.ns.Invite("tod", "Bert", "100") T.ok(a.ns.pending.tod) a.ns.CancelInvite("tod")
		a.group = nil w:Run(3)
		a.ns.Invite("tod", "Bert", "100") w:Run(2)
		b.group = { "Cora" }
		T.ok(not b.ns.Accept((next(b.ns.incoming)))) T.ok(heard(b, "in derselben Gruppe"))
		b.group = nil T.ok(b.ns.Accept((next(b.ns.incoming)))) w:Run(3) T.ok(a.ns.matches.tod)
	end,
	["offener Ruf geht nur an die eigene Gruppe"] = function(T)
		local w, a, b = two()
		a.group, b.group = nil, nil
		local c = Client.New(w, "Cora", {}) w:Run(30)
		a.ns.Invite("tod", nil, "100") T.eq(a.ns.pending.tod, nil) T.ok(heard(a, "Gruppe"))
		a.group = { "Bert" }
		a.ns.Invite("tod", nil, "100") w:Run(2)
		T.ok(next(b.ns.incoming)) T.eq(next(c.ns.incoming), nil)
	end,
	["nur eine Partie mit /roll auf einmal"] = function(T)
		local w, a, b = two()
		go(T, w, a, b, "tod", "1000")
		a.ns.Invite("hoch", "Bert", "1") T.eq(a.ns.pending.hoch, nil) T.ok(heard(a, "auf einmal"))
		a.ns.db.opts.srvRoll = false
		a.ns.Invite("hoch", "Bert", "1") T.ok(a.ns.pending.hoch and not a.ns.pending.hoch.srv)
	end,
	["Schalter aus: kein /roll. Andere Spiele nie"] = function(T)
		local w, a, b = two()
		a.ns.Invite("ttt", "Bert") T.ok(a.ns.pending.ttt and not a.ns.pending.ttt.srv)
		a.ns.db.opts.srvRoll = false
		a.ns.Invite("tod", "Bert", "100", 1000) w:Run(2)
		local id for k, i in pairs(b.ns.incoming) do if i.game == "tod" then id = k T.ok(not i.srv) end end
		b.ns.Accept(id, true) w:Run(3) finish(T, w, a, b, "tod") T.eq(#w.rolls, 0)
	end,
	["Üben gegen Gobbo: ich würfle echt, er nur im Addon"] = function(T)
		local w, a = two()
		for _, s in ipairs(ALL) do
			a.ns.db.opts.mode[s[1]] = s[2] a.ns.StartBot(s[1], "e")
			local m = a.ns.matches[s[1]]
			T.ok(m.srv)
			for _ = 1, 2000 do if m.state == "over" then break end a.ns.Play(s[1], "w") w:Run(0.25) end
			T.eq(m.state, "over") a.ns.CloseMatch(s[1])
		end
		for _, r in ipairs(w.rolls) do T.eq(r.who, "Anna") end
	end,
	["Testmodus spielt mit /roll mit und bucht"] = function(T)
		local w, a = two()
		local P = a.ns.Probe2 P.Start()
		for i, s in ipairs(ALL) do
			if i % 2 == 0 then a.ns.Invite(s[1], P.NAME, s[2], 1000) else P.Challenge(s[1], s[2], 1000) w:Run(1) T.ok(a.ns.Accept(next(a.ns.incoming), true)) end
			w:Run(3)
			local m = a.ns.matches[s[1]]
			T.ok(m and m.srv, s[1])
			for _ = 1, 2000 do if m.state == "over" then break end a.ns.Play(s[1], "w") w:Run(0.25) end
			T.eq(m.state, "over") T.ok(m.result == 1 or m.result == -1)
			T.eq(stand(a, P.NAME), -P.His()) a.ns.CloseMatch(s[1]) w:Run(3)
		end
	end,
	["Der Wurf fehlt im Chat: Hinweis, noch einmal werfen geht"] = function(T)
		local w, a = two()
		a.ns.db.opts.mode.tod = "1000"
		local m repeat a.ns.StartBot("tod", "e") m = a.ns.matches.tod if m.turn ~= 1 then a.ns.Forfeit("tod") a.ns.CloseMatch("tod") end until m.turn == 1
		w.mute = true a.ns.Play("tod", "w") w:Run(7) T.eq(m.moves, 0) T.ok(heard(a, "nicht gemeldet"))
		w.mute = false T.ok(a.ns.Play("tod", "w")) w:Run(1) T.ok(m.moves >= 1)
	end,
	["liest die Meldung in jeder Form"] = function(T)
		local w, a = two()
		local R = a.ns.Roll
		for fmt, text in pairs({ ["%s würfelt. Ergebnis: %d (%d-%d)"] = "Bert würfelt. Ergebnis: 57 (1-100)", ["%s rolls %d (%d-%d)"] = "Bert rolls 57 (1-100)",
			["%1$s würfelt. Ergebnis: %2$d (%3$d-%4$d)"] = "|Hplayer:Bert|h[Bert]|h würfelt. Ergebnis: 57 (1-100)" }) do
			a.env.RANDOM_ROLL_RESULT = fmt
			local who, v, lo, hi = R.Parse(text)
			T.eq(who, "Bert") T.eq(v, 57) T.eq(lo, 1) T.eq(hi, 100)
		end
		T.eq(R.Parse("Bert hat sich angemeldet."), nil)
	end,
	["Revanche behält /roll"] = function(T)
		local w, a, b = two()
		go(T, w, a, b, "muenze", "1", 10) finish(T, w, a, b, "muenze") w:Run(5)
		b.ns.Rematch("muenze") w:Run(2)
		T.ok(a.ns.incoming[next(a.ns.incoming)].srv)
	end,
	["Kampfsperre: danach geht es normal weiter"] = function(T)
		local w, a, b = two()
		local ma, mb = go(T, w, a, b, "tod", "1000", 10)
		w.lock = true both(a, b, "tod") w:Run(60) w.lock = false w:Run(30)
		T.eq(ma.moves, mb.moves) T.ok(ma.moves >= 1)
		finish(T, w, a, b, "tod") T.eq(stand(a, "Bert"), -stand(b, "Anna"))
	end,
}
