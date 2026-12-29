-- Schütteln bei „Wer fängt an?" und Kniffel
local W, Client = ...

local function paar(o, oa)
	local w = W.New()
	local a, b = Client.New(w, "Anna", oa or {}), Client.New(w, "Bert", o or {})
	w:Run(20)
	if oa and oa.ui then a.ns.OpenPhone("ttt") w:Run(1) end
	a.ns.Invite("ttt", "Bert") w:Run(2)
	b.ns.Accept((next(b.ns.incoming))) w:Run(0.5)
	return w, a, b
end
-- wie paar, aber für jedes Spiel, beide mit Oberfläche
local function spiel(game, tie)
	local w = W.New()
	local a, b = Client.New(w, "Anna", { ui = true }), Client.New(w, "Bert", {})
	w:Run(20) a.ns.OpenPhone(game) w:Run(1)
	-- neue Partien, bis der gesuchte Wurf dabei ist
	for _ = 1, 60 do
		a.ns.Invite(game, "Bert") w:Run(2)
		local id = next(b.ns.incoming)
		assert(id, game .. ": keine Einladung")
		b.ns.Accept(id) w:Run(0.5)
		local m = a.ns.matches[game]
		if game == "ssp" or #m.roll.dice == (tie and 2 or 1) then return w, a, b, m end
		a.ns.Forfeit(game) w:Run(1) a.ns.CloseMatch(game) b.ns.CloseMatch(game) w:Run(1)
	end
	error("kein passender Wurf für " .. game)
end
local function lauscht(c, sig)
	local l = {}
	c.ns.On(sig, function(m, who, v, aim) l[#l + 1] = { who = who, v = v, aim = aim, t = c.world.now } end)
	return l
end
local function count(w, from, what)
	local n = 0
	for _, s in ipairs(w.sent) do if s.from == from and s.text:find(what) then n = n + 1 end end
	return n
end
-- der sichtbare Würfeltisch mit so vielen Würfeln
local function tisch(c, n)
	for _, f in ipairs(c.frames) do if rawget(f, "Toss") and #f.dice == n and f:IsVisible() then return f end end
end
local function press(c, f) c.down = true f:Fire("OnMouseDown", "LeftButton") end
local function release(c, f) c.down = false f:Fire("OnMouseUp", "LeftButton") end
-- eine Partie, in der es nicht gleich unentschieden steht
local function ohneTie(o, oa) for i = 1, 20 do local w, a, b = paar(o, oa) if #a.ns.matches.ttt.roll.dice == 1 then return w, a, b end end end

-- Kniffel gegen Gobbo bis zum eigenen Zug
local function kniffel()
	local w = W.New()
	local c = Client.New(w, "Anna", { ui = true })
	w:Run(5)
	c.ns.OpenPhone("kniffel") w:Run(1)
	c.ns.StartBot("kniffel", "e")
	for _ = 1, 60 do w:Run(0.5) local m = c.ns.matches.kniffel if m.turn == 1 and w.now >= (m.wait or 0) and tisch(c, 5) and tisch(c, 5).can() then break end end
	return w, c, c.ns.matches.kniffel, tisch(c, 5)
end
local function knopf(c)
	for _, f in ipairs(c.frames) do local l = rawget(f, "label") if l and l.text:find("^Nochmal würfeln") then return f end end
end
local function count2(t, mode) local n = 0 for _, d in ipairs(t.dice) do if d.mode == mode then n = n + 1 end end return n end
-- die fünf Würfel der Reihe über dem Zettel. Das Brett der Runde (UI_Round.lua) kommt später und hat eigene fünf.
local function reihe(c)
	local l = {}
	for _, f in ipairs(c.frames) do if rawget(f, "glow") and type(rawget(f, "t")) == "table" and rawget(f.t, "Tint") and rawget(f, "v") then l[#l + 1] = f end end
	assert(#l == 10, "zwei Bretter mit je fünf Würfeln")
	for i = 10, 6, -1 do l[i] = nil end
	return l
end

local TESTS = {
	["aufgegeben beim Auswürfeln: die alte Partie würfelt nicht in der neuen weiter"] = function(T)
		local w, a, b = paar()
		local l = lauscht(a, "THROW")
		local old = a.ns.matches.ttt
		a.ns.Forfeit("ttt") w:Run(1) a.ns.CloseMatch("ttt") b.ns.CloseMatch("ttt") w:Run(1)
		w:Run(40)
		T.ok(old.state ~= "play") T.eq(#l, 0)
	end,
	["Richtung reist mit"] = function(T)
		local w, a, b = paar()
		local l = lauscht(b, "THROW")
		a.ns.Throw(a.ns.matches.ttt, "-45.30") w:Run(0.5)
		T.eq(#l, 1) T.eq(l[1].who, 2) T.eq(l[1].aim, "-45.30") T.eq(l[1].v, b.ns.matches.ttt.roll.dice[1][2])
	end,
	["1.0 versteht den Wurf"] = function(T)
		local w, a, b = paar({ tag = "v1.0.0" })
		local n = 0
		a.ns.On("ROLLROUND", function(m) n = n + 1 w:After(a.live, 0.3, function() a.ns.Throw(m, "80.-20") end) end)
		a.ns.Throw(a.ns.matches.ttt, "-45.30")
		w:Run(45)
		local ma, mb = a.ns.matches.ttt, b.ns.matches.ttt
		T.eq(ma.roll, nil) T.eq(mb.roll, nil) T.eq(ma.state, "play") T.eq(mb.state, "play") T.eq(ma.beg, 3 - mb.beg)
	end,
	["1.0 zieht schon, während bei mir noch gewürfelt wird"] = function(T)
		for _ = 1, 4 do
			local w, a, b = ohneTie({ tag = "v1.0.0" })
			b.ns.Throw(b.ns.matches.ttt) a.ns.Throw(a.ns.matches.ttt, "10.10") w:Run(3.6)
			local mb = b.ns.matches.ttt
			if mb.beg == 1 then T.ok(b.ns.Play("ttt", "5")) end
			w:Run(6)
			T.eq(a.ns.matches.ttt.moves, mb.moves) T.eq(a.ns.matches.ttt.roll, nil)
		end
	end,
	["Unfug als Richtung"] = function(T)
		for _, s in ipairs({ "x:y", "", ("9"):rep(150), "1.2.3", "-.5" }) do
			local w, a, b = paar()
			local l = lauscht(b, "THROW")
			local m = a.ns.matches.ttt
			a.ns.Tell("Bert", "W", m.id, 1, s) w:Run(0.5)
			T.eq(#l, 1, s) T.eq(l[1].aim, nil, s)
		end
	end,
	["Landung beendet das Warten"] = function(T)
		local w, a, b = ohneTie()
		local ra, rb = lauscht(a, "ROLLED"), lauscht(b, "ROLLED")
		local t0 = w.now
		a.ns.Throw(a.ns.matches.ttt, "10.10") b.ns.Throw(b.ns.matches.ttt, "10.10") w:Run(1)
		T.eq(#ra, 0)
		a.ns.Landed(a.ns.matches.ttt, 1) T.eq(#ra, 0)
		a.ns.Landed(a.ns.matches.ttt, 2) T.eq(#ra, 1, "sofort")
		w:Run(1.5) T.eq(#rb, 0)
		w:Run(1.5) T.eq(#rb, 1, "spätestens nach TOSS_MAX") T.near(rb[1].t - t0, b.ns.TOSS_MAX, 0.3)
		w:Run(3) T.eq(#ra, 1) T.eq(a.ns.matches.ttt.roll, nil)
	end,
	["kein doppelter Wurf"] = function(T)
		local w, a = paar()
		local l = lauscht(a, "THROW")
		T.ok(a.ns.Throw(a.ns.matches.ttt, "10.10")) T.ok(not a.ns.Throw(a.ns.matches.ttt, "20.20")) w:Run(0.5)
		T.eq(#l, 1) T.eq(count(w, "Anna", "^W:") + count(w, "Anna", ":W:") + count(w, "Anna", "^W~"), 1)
	end,
	["Wer fängt an: halten, schütteln, werfen"] = function(T)
		local w, a, b = ohneTie(nil, { ui = true })
		local t = tisch(a, 2)
		T.ok(t, "Tisch sichtbar")
		local l = lauscht(b, "THROW")
		press(a, t) w:Run(0.3)
		T.eq(t.dice[1].mode, "hand") T.eq(t.dice[2].mode, "hover")
		b.ns.Throw(b.ns.matches.ttt, "-30.5") w:Run(0.6)
		T.ok(t.held, "der andere wirft, ich halte weiter")
		for i = 1, 6 do a.mx = i * 9 w:Run(0.05) end
		release(a, t) w:Run(0.4)
		T.eq(#l, 2) T.ok(l[2].who == 2 and l[2].aim)
		w:Run(3)
		local d = a.ns.matches.ttt.roll and a.ns.matches.ttt.roll.dice[1]
		if d then T.eq(t.dice[1].v, d[1]) T.eq(t.dice[2].v, d[2]) end
		w:Run(5) T.eq(a.ns.matches.ttt.roll, nil)
		T.eq(t:IsShown(), false)
	end,
	["Wer fängt an: nach 12 Sekunden fliegt der Würfel aus der Hand"] = function(T)
		local w, a, b = ohneTie(nil, { ui = true })
		local t, l = tisch(a, 2), lauscht(a, "THROW")
		press(a, t) w:Run(13)
		T.eq(#l, 2) T.eq(t.held, false)
		local mine = l[1].who == 1 and l[1] or l[2]
		T.ok(mine.aim, "mit Richtung") release(a, t) w:Run(8)
		T.eq(#l, 2) T.eq(a.ns.matches.ttt.roll, nil)
	end,
	["Kniffel: erster Wurf mit der Hand"] = function(T)
		local w, c, m, t = kniffel()
		T.ok(t, "Tisch sichtbar")
		press(c, t) w:Run(0.3) T.eq(count2(t, "hand"), 5)
		c.mx = 60 w:Run(0.05) release(c, t) w:Run(4)
		T.eq(t:IsShown(), false)
		local want = c.ns.Dice(m, m.moves + 1, {})
		for i, b in ipairs(reihe(c)) do T.eq(b.v, want[i]) end
	end,
	["Kniffel: Nachwurf halten nimmt nur die losen Würfel"] = function(T)
		local w, c, m, t = kniffel()
		press(c, t) w:Run(0.05) release(c, t) w:Run(4)
		local r, k = reihe(c), knopf(c)
		r[1]:Fire("OnClick") r[3]:Fire("OnClick")
		press(c, k) w:Run(0.3)
		T.eq(count2(t, "hand"), 3) T.eq(count2(t, "park"), 2)
		for i = 1, 6 do c.mx = -i * 9 w:Run(0.05) end
		release(c, k) k:Fire("OnClick") w:Run(4)
		T.eq(t:IsShown(), false)
		local want = c.ns.Dice(m, m.moves + 1, { "10100" })
		for i, b in ipairs(r) do T.eq(b.v, want[i]) end
		T.ok(k.label.text:find("%(1%)"), "ein Nachwurf übrig: " .. k.label.text)
	end,
	["Kniffel: Nachwurf geklickt, die losen Würfel warten"] = function(T)
		for _, halten in ipairs({ false, true }) do
			local w, c, m, t = kniffel()
			press(c, t) w:Run(0.05) release(c, t) w:Run(4)
			local r, k = reihe(c), knopf(c)
			r[2]:Fire("OnClick")
			local old = {} for i, b in ipairs(r) do old[i] = b.v end
			press(c, k) w:Run(0.05) release(c, k) k:Fire("OnClick") w:Run(6)
			T.ok(t:IsVisible(), "Tisch bleibt offen")
			T.eq(count2(t, "hover"), 4) T.eq(count2(t, "park"), 1)
			for i, b in ipairs(r) do T.eq(b.v, old[i], "noch nicht geworfen") end
			press(c, t) w:Run(halten and 0.4 or 0.05)
			T.eq(count2(t, "hand"), halten and 4 or 0)
			release(c, t) w:Run(4)
			local want = c.ns.Dice(m, m.moves + 1, { "01000" })
			for i, b in ipairs(r) do T.eq(b.v, want[i]) end
			T.eq(t:IsShown(), false) T.ok(k.label.text:find("%(1%)"), k.label.text)
		end
	end,
	["Kniffel: Handy zu beim Nachwurf, die Würfel warten weiter"] = function(T)
		local w, c, m, t = kniffel()
		press(c, t) w:Run(0.05) release(c, t) w:Run(4)
		local r, k = reihe(c), knopf(c)
		press(c, k) w:Run(0.3) T.ok(t.held)
		c.env.UIParent:Hide() T.eq(t.held, false)
		c.down = false w:Run(5)
		c.env.UIParent:Show() w:Run(1)
		T.eq(count2(t, "hover"), 5)
		press(c, t) w:Run(0.05) release(c, t) w:Run(4)
		local want = c.ns.Dice(m, m.moves + 1, { "00000" })
		for i, b in ipairs(r) do T.eq(b.v, want[i]) end
		T.eq(t:IsShown(), false) T.ok(k.label.text:find("%(1%)"), k.label.text)
	end,
	["Kniffel: aufgeben mit Würfeln in der Hand"] = function(T)
		local w, c, m, t = kniffel()
		press(c, t) w:Run(0.3) T.ok(t.held)
		c.ns.Forfeit("kniffel") w:Run(1)
		c.down = false w:Run(4)
		T.eq(t.held, false)
	end,
	["Gleichstand: in der zweiten Runde geht es genauso"] = function(T)
		local w, a, b, m = spiel("schach", true)
		local t, l = tisch(a, 2), lauscht(a, "THROW")
		for round = 1, 2 do
			for _ = 1, 100 do if m.roll.round == round and t.dice[1].mode == "hover" then break end w:Run(0.1) end
			T.eq(t.dice[1].mode, "hover", "Runde " .. round)
			press(a, t) w:Run(0.4) T.eq(t.dice[1].mode, "hand")
			a.mx = a.mx + 40 w:Run(0.05) release(a, t) w:Run(0.2)
			T.eq(l[#l].who, 1) T.ok(l[#l].aim)
			-- Bert hat hier keine Oberfläche und ist deshalb später so weit
			for _ = 1, 100 do if b.ns.Throw(b.ns.matches.schach, "20.10") then break end w:Run(0.1) end
		end
		w:Run(8) T.eq(#l, 4) T.eq(m.roll, nil) T.eq(t:IsShown(), false)
	end,
	["Kniffel: auch der zweite Nachwurf wartet"] = function(T)
		local w, c, m, t = kniffel()
		press(c, t) w:Run(0.05) release(c, t) w:Run(4)
		local r, k = reihe(c), knopf(c)
		for i = 1, 2 do
			k:Fire("OnClick") w:Run(5)
			T.ok(t:IsVisible()) T.eq(count2(t, "hover"), 5, "Nachwurf " .. i)
			press(c, t) w:Run(0.4) T.eq(count2(t, "hand"), 5) release(c, t) w:Run(4)
			T.eq(t:IsShown(), false)
		end
		local want = c.ns.Dice(m, m.moves + 1, { "00000", "00000" })
		for i, b in ipairs(r) do T.eq(b.v, want[i]) end
		T.eq(k.label.text, "Feld auswählen") T.eq(k.enabled, false)
	end,
}
-- für jedes Spiel ein eigener Test
local GAMES = { "ttt", "ssp", "vier", "dame", "murmel", "schub", "schach", "raub", "schiff", "kniffel", "flug" }
for _, game in ipairs(GAMES) do
	TESTS["Wer fängt an in " .. game .. ": schwebt, lässt sich nehmen, fällt erst beim Loslassen"] = function(T)
		local w, a, b, m = spiel(game)
		T.eq(table.concat(a.ns.GAMES, " "), table.concat(GAMES, " "), "alle Spiele geprüft")
		local t = tisch(a, 2)
		if game == "ssp" then T.eq(t, nil, "Schere Stein Papier hat keine Würfel") return end
		T.ok(t, "Tisch sichtbar")
		local l = lauscht(a, "THROW")
		w:Run(3)
		T.eq(#l, 0, "fällt nicht von selbst") T.eq(t.dice[1].mode, "hover")
		press(a, t) w:Run(0.4) T.eq(t.dice[1].mode, "hand") T.eq(#l, 0)
		for i = 1, 5 do a.mx = i * 9 w:Run(0.05) end
		release(a, t) w:Run(0.1)
		T.eq(#l, 1) T.ok(l[1].aim) T.eq(t.dice[1].mode, "fly")
		b.ns.Throw(b.ns.matches[game]) w:Run(8)
		T.eq(m.roll, nil) T.eq(m.state, "play") T.eq(t:IsShown(), false)
		T.ok(m.turn == 1 or m.turn == 2 or m.turn == nil)
	end
end
return TESTS
