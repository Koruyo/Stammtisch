-- Drachenspur: Regeln. Zelle z(s, x, y) mit x und y ab 1, y zählt nach unten
local W, Client = ...
local function rules() local w = W.New() return Client.New(w, "Anna", {}).ns.RoundRules end
local UP, RIGHT, DOWN, LEFT = 1, 2, 3, 4
local S, L, R = 0, 1, 2
local function code(a, b, c, hop) return (hop or 0) * 27 + a * 9 + b * 3 + c end
local function new(K, n, v, id) local s = K.New("spur", "n", n, id or "abc", { open = true }) s:Entry(1, v or 1, n, 0) return s end
local function z(s, x, y) return y * s.wide + x + 1 end
-- Drachen an diese Stellen: { {x, y, Blick}, ... }, sonst brennt nichts
local function put(s, l) s.fire = {} for i, p in ipairs(l) do s.pos[i], s.head[i] = z(s, p[1], p[2]), p[3] s.fire[s.pos[i]] = i end end
local function play(s, l) for i = 1, s.n do if s.live[i] and s.phase == "play" then s:Plan(i, l[i] or 0, 1, i * 7) end end end
local function at(T, s, i, x, y, d) T.eq(s.pos[i], z(s, x, y), "Platz " .. i) if d then T.eq(s.head[i], d, "Blick " .. i) end end
local function last(s, k) for i = #s.ev, 1, -1 do if s.ev[i].k == k then return s.ev[i] end end end
return {
	["Spur: Feld nach Leuten, alle starten mit Abstand und Blick nach innen"] = function(T)
		local K = rules()
		for n = 2, 20 do for v = 1, n, 3 do
			local s, used = new(K, n, v), {}
			T.eq(s.size, n <= 2 and 11 or n <= 4 and 13 or n <= 8 and 15 or n <= 12 and 17 or 19) T.eq(s.stage, "plan")
			for i = 1, n do
				local x, y = K.ArenaXY(s, s.pos[i]) local d = s.head[i]
				T.ok(not used[s.pos[i]], "doppelt") used[s.pos[i]] = true T.eq(s.fire[s.pos[i]], i) T.ok(s.hop[i] and s.due[i])
				T.ok(d == DOWN and y == 3 or d == UP and y == s.size - 2 or d == RIGHT and x == 3 or d == LEFT and x == s.size - 2, "Blick nach innen")
			end
		end end
		local s = new(K, 2) local a, b = K.ArenaXY(s, s.pos[1]) local c, d = K.ArenaXY(s, s.pos[2]) T.eq(a + c, 12, "gegenüber") T.eq(b + d, 12)
	end,
	["Spur: Drei Schritte mit Kurven, und jedes Feld brennt danach"] = function(T)
		local s = new(rules(), 2) put(s, { { 3, 5, RIGHT }, { 9, 9, UP } }) play(s, { code(S, R, L), code(L, S, S) })
		at(T, s, 1, 5, 6, RIGHT) at(T, s, 2, 6, 9, LEFT) T.eq(s.nr, 2)
		for _, p in ipairs({ { 3, 5 }, { 4, 5 }, { 4, 6 }, { 5, 6 } }) do T.eq(s.fire[z(s, p[1], p[2])], 1) end
		for _, p in ipairs({ { 9, 9 }, { 8, 9 }, { 7, 9 }, { 6, 9 } }) do T.eq(s.fire[z(s, p[1], p[2])], 2) end
	end,
	["Spur: Rand, eigene und fremde Spur sind das Ende. In wessen Spur einer fliegt, der bekommt den Punkt"] = function(T)
		local s = new(rules(), 4) put(s, { { 2, 5, LEFT }, { 6, 6, UP }, { 9, 9, UP }, { 2, 12, UP } }) s.fire[z(s, 6, 4)], s.fire[z(s, 10, 9)] = 3, 3
		play(s, { 0, 0, code(R, R, R), 0 }) -- 1: Rand, 2: Spur von 3, 3: die eigene
		T.ok(not s.live[1]) T.ok(not s.live[2]) T.ok(not s.live[3]) T.eq(s.score[3], 1) T.eq(s:Result(), "s4")
		local e = last(s, "turn") T.eq(e.steps[1].by[3], 3) T.eq(e.steps[2].fell[1], 1) T.eq(e.steps[2].by[1], 0) T.eq(e.steps[2].by[2], 3)
	end,
	["Spur: Zwei auf demselben Feld fallen beide, Plätze tauschen auch"] = function(T)
		local s = new(rules(), 3) put(s, { { 4, 5, RIGHT }, { 6, 5, LEFT }, { 10, 10, UP } }) play(s, {}) T.ok(not s.live[1]) T.ok(not s.live[2]) T.eq(s.score[1] + s.score[2], 0) T.eq(s:Result(), "s3")
		s = new(rules(), 3) put(s, { { 4, 5, RIGHT }, { 5, 5, LEFT }, { 10, 10, UP } }) play(s, {}) T.ok(not s.live[1]) T.ok(not s.live[2])
	end,
	["Spur: Der Sprung geht zwei Felder weit über Feuer, einmal je Runde, das Feld dazwischen fängt nichts"] = function(T)
		local s = new(rules(), 2) put(s, { { 3, 5, RIGHT }, { 9, 9, UP } }) s.fire[z(s, 5, 5)] = 2 T.ok(s:Legal(1, code(S, S, S, 2)))
		play(s, { code(S, S, S, 2), 0 }) at(T, s, 1, 7, 5) T.eq(s.fire[z(s, 5, 5)], 2) T.eq(s.fire[z(s, 6, 5)], 1)
		T.ok(not s.hop[1]) T.ok(not s:Legal(1, code(S, S, S, 1))) T.ok(s:Legal(2, code(S, S, S, 1)))
		s = new(rules(), 2) put(s, { { 3, 5, RIGHT }, { 9, 9, UP } }) play(s, { code(S, S, S, 1), 0 }) T.eq(s.fire[z(s, 4, 5)], nil, "übersprungen brennt nicht")
		s = new(rules(), 3) put(s, { { 10, 5, RIGHT }, { 9, 9, UP }, { 3, 3, DOWN } }) s.size = 11 s.wide = 13 put(s, { { 11, 5, RIGHT }, { 9, 9, UP }, { 3, 3, DOWN } }) play(s, { code(S, S, S, 1) }) T.ok(not s.live[1], "über den Rand geht es nicht")
	end,
	["Spur: Verbotene Pläne"] = function(T)
		local s = new(rules(), 2) for _, c in ipairs({ -1, 108, 1.5, 1000 }) do T.ok(not s:Legal(1, c), c) end T.ok(s:Legal(1, 0)) T.ok(s:Legal(1, 107))
	end,
	["Spur: Wer nichts plant, fliegt geradeaus, beim zweiten Mal darf er raus"] = function(T)
		local K = rules() local s = new(K, 3) put(s, { { 2, 13, UP }, { 6, 13, UP }, { 10, 13, UP } })
		play(s, { K.NONE }) at(T, s, 1, 2, 10, UP) T.eq(s.idle[1], 1) T.eq(s.idle[2], 0) T.ok(not s:Entry(2, 1, 2001, 9)) play(s, { K.NONE }) T.ok(not s:Entry(2, 1, 2003, 9)) T.ok(s:Entry(2, 1, 2001, 9)) T.ok(not s.live[1])
	end,
	["Spur: Ab dem vierten Zug brennt der Rand ab, einen Zug vorher sieht man es"] = function(T)
		local s = new(rules(), 2) put(s, { { 5, 6, UP }, { 7, 6, UP } })
		for k = 1, 3 do T.eq(s.warn, nil) s.fire = {} put(s, { { 4, 6, UP }, { 8, 6, UP } }) play(s, {}) T.eq(s.nr, k + 1) end
		T.eq(s.warn, 1) put(s, { { 1, 6, UP }, { 8, 6, UP } }) play(s, {}) T.ok(not s.live[1], "stand auf dem Rand") T.eq(s.fire[z(s, 1, 1)], 0) T.eq(s.fire[z(s, 2, 2)], nil) T.eq(last(s, "turn").drown[1], 1) T.eq(s:Result(), "s2")
	end,
	["Spur: Fallen die Letzten zugleich, gewinnt, wer mehr abgedrängt hat, sonst teilen sie"] = function(T)
		local s = new(rules(), 2) put(s, { { 4, 5, RIGHT }, { 6, 5, LEFT } }) play(s, {}) T.eq(s:Result(), "s1.2")
		s = new(rules(), 2) put(s, { { 4, 5, RIGHT }, { 6, 5, LEFT } }) s.score[2] = 1 play(s, {}) T.eq(s:Result(), "s2")
	end,
	["Spur: Wer geht, ist raus, seine Spur bleibt"] = function(T)
		local s = new(rules(), 3) local c = s.pos[3] s:Plan(1, 0, 1, 1) s:Plan(2, 0, 1, 1) s:Entry(3, 5, 2000, 2) T.eq(s.nr, 2) T.eq(s.pos[3], nil) T.eq(s.fire[c], 3) s:Entry(2, 5, 2000, 2) T.eq(s:Result(), "s1")
	end,
	["Spur: Jede Runde endet, höchstens vierzehn Züge, und der Stand bleibt heil"] = function(T)
		local K = rules()
		for _, n in ipairs({ 2, 3, 6, 12, 20 }) do for k = 1, 6 do
			local s, turns = new(K, n, 1, "r" .. k), 0
			while s.phase == "play" do turns = turns + 1 for i = 1, n do if s.due[i] then local c = K.SpurPlan(s, i, k > 4 and i < 4) T.ok(s:Legal(i, c)) s:Plan(i, c, 1, math.random(1000)) end end
				for i, c in pairs(s.pos) do T.ok(s.live[i]) T.eq(s.fire[c], i, "sitzt auf eigenem Feuer") end end
			T.ok(turns <= 14, turns .. " Züge") T.ok(#s.win >= 1)
		end end
	end,
	["Spur: Gobbos fliegen nicht ohne Not ins Feuer, schwere schlagen leichte klar"] = function(T)
		local K = rules() local won, n = 0, 40
		for k = 1, 20 do local s = new(K, 6, 1, "l" .. k) for i = 1, 6 do local old = s.live[i] local c = K.SpurPlan(s, i) local p, h, out = K.SpurFly(s, { [i] = s.pos[i] }, s.head, { [i] = math.floor(c % 27 / 9) }, {}) T.ok(old and p[i] and not out[i]) end end
		for k = 1, n do
			local s = new(K, 4, 1, "s" .. k)
			while s.phase == "play" do for i = 1, 4 do if s.due[i] then s:Plan(i, K.SpurPlan(s, i, i == 1), 1, math.random(1000)) end end end
			for _, i in ipairs(s.win) do if i == 1 then won = won + 1 / #s.win end end
		end
		T.ok(won > n * 0.42, won .. " von " .. n) -- Glück wären 10
	end,
}
