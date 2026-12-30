-- Lava-Arena: Regeln. Feld 5 x 5, Zelle z(x, y) mit x und y von 1 bis 5, y zählt nach unten
local W, Client = ...
local function rules() local w = W.New() return Client.New(w, "Anna", {}).ns.RoundRules end
local UP, RIGHT, DOWN, LEFT, HOLD = 1, 2, 3, 4, 9
local function shove(d) return d + 4 end
local function new(K, n, v, id) local s = K.New("arena", "n", n, id or "abc", { open = true }) s:Entry(1, v or 1, n, 0) return s end
local function z(s, x, y) return y * s.wide + x + 1 end
-- alle Platten heil, keine Risse, Figuren an diese Stellen: put(s, { {x, y}, ... })
local function put(s, l) for y = 1, s.size do for x = 1, s.size do s.floor[z(s, x, y)] = true end end s.crack = {} for i, p in ipairs(l) do s.pos[i] = z(s, p[1], p[2]) end end
-- alle planen: { {a, b}, ... }
local function play(s, l, t) for i, p in ipairs(l) do if s.live[i] and s.phase == "play" then s:Plan(i, p[1] * 10 + (p[2] or 0), t or 1, i * 7) end end end
local function at(T, s, i, x, y, text) T.eq(s.pos[i], z(s, x, y), text or "Platz " .. i) end
local function last(s, k) for i = #s.ev, 1, -1 do if s.ev[i].k == k then return s.ev[i] end end end
return {
	["Arena: Größe nach Leuten, alle starten am Rand, keiner auf derselben Platte"] = function(T)
		local K = rules()
		for n = 2, 20 do for v = 1, n do
			local s, used = new(K, n, v), {}
			T.eq(s.size, n <= 5 and 5 or n <= 10 and 6 or 7) T.eq(s.stage, "plan")
			for i = 1, n do
				local x, y = (s.pos[i] - 1) % s.wide, math.floor((s.pos[i] - 1) / s.wide)
				T.ok(x == 1 or y == 1 or x == s.size or y == s.size, "Rand") T.ok(not used[s.pos[i]], "doppelt") used[s.pos[i]] = true T.ok(s.due[i])
			end
			local c = 0 for f in pairs(s.crack) do c = c + 1 T.ok(s.floor[f]) end T.eq(c, s.size - 2)
		end end
	end,
	["Arena: laufen, und wer dieselbe Platte will, bleibt stehen"] = function(T)
		local s = new(rules(), 4) put(s, { { 1, 1 }, { 3, 1 }, { 1, 5 }, { 5, 5 } })
		play(s, { { RIGHT, RIGHT }, { LEFT, DOWN }, { UP, 0 }, { 0, 0 } })
		at(T, s, 1, 2, 1, "erst gegen Bert, dann frei") at(T, s, 2, 3, 2) at(T, s, 3, 1, 4) at(T, s, 4, 5, 5) T.eq(s.nr, 2)
	end,
	["Arena: Plätze tauschen geht nicht, hintereinander herlaufen schon"] = function(T)
		local s = new(rules(), 3) put(s, { { 2, 2 }, { 3, 2 }, { 1, 2 } }) play(s, { { RIGHT }, { LEFT }, { 0 } }) at(T, s, 1, 2, 2) at(T, s, 2, 3, 2)
		s = new(rules(), 3) put(s, { { 2, 2 }, { 3, 2 }, { 1, 2 } }) play(s, { { RIGHT }, { RIGHT }, { RIGHT } }) at(T, s, 1, 3, 2) at(T, s, 2, 4, 2) at(T, s, 3, 2, 2)
	end,
	["Arena: Schubsen kommt vor Laufen, wer geschubst wird, läuft nicht mehr"] = function(T)
		local s = new(rules(), 2) put(s, { { 2, 2 }, { 3, 2 } }) play(s, { { shove(RIGHT) }, { DOWN } }) at(T, s, 1, 2, 2) at(T, s, 2, 4, 2)
	end,
	["Arena: Domino, die ganze Reihe rutscht, und der Letzte fällt. Das zählt für den, der geschubst hat"] = function(T)
		local s = new(rules(), 4) put(s, { { 3, 3 }, { 4, 3 }, { 5, 3 }, { 1, 1 } }) play(s, { { shove(RIGHT) }, { 0 }, { 0 }, { 0 } })
		at(T, s, 2, 5, 3) T.ok(not s.live[3]) T.eq(s.out[3], "lava") T.eq(s.score[1], 1) T.eq(s.score[2], 0)
		local e = last(s, "turn") T.eq(e.steps[1].fell[1], 3) T.eq(e.steps[1].hit[1], 2)
	end,
	["Arena: Festhalten lässt den Schubser abprallen, auch in die Lava"] = function(T)
		local s = new(rules(), 3) put(s, { { 1, 3 }, { 2, 3 }, { 5, 5 } }) play(s, { { shove(RIGHT) }, { HOLD }, { 0 } })
		at(T, s, 2, 2, 3) T.ok(not s.live[1]) T.eq(s.score[2], 1)
	end,
	["Arena: Wer sich festhält, stoppt auch das Domino"] = function(T)
		local s = new(rules(), 3) put(s, { { 2, 3 }, { 3, 3 }, { 4, 3 } }) play(s, { { shove(RIGHT) }, { 0 }, { HOLD } }) at(T, s, 2, 3, 3) at(T, s, 3, 4, 3) at(T, s, 1, 2, 3)
	end,
	["Arena: Zwei Schubser über Eck zählen zusammen, genau gegeneinander heben sie sich auf"] = function(T)
		local s = new(rules(), 3) put(s, { { 2, 3 }, { 3, 2 }, { 3, 3 } }) play(s, { { shove(RIGHT) }, { shove(DOWN) }, { 0 } }) at(T, s, 3, 4, 4)
		s = new(rules(), 3) put(s, { { 2, 3 }, { 4, 3 }, { 3, 3 } }) play(s, { { shove(RIGHT) }, { shove(LEFT) }, { UP } }) at(T, s, 3, 3, 3, "geschubst, also kein Laufen")
		s = new(rules(), 2) put(s, { { 2, 3 }, { 3, 3 } }) play(s, { { shove(RIGHT) }, { shove(LEFT) } }) at(T, s, 1, 1, 3) at(T, s, 2, 4, 3)
	end,
	["Arena: Festhalten nie zweimal hintereinander, auch nicht über zwei Züge"] = function(T)
		local s = new(rules(), 2) put(s, { { 2, 3 }, { 4, 3 } }) T.ok(not s:Legal(1, 99)) T.ok(s:Legal(1, 90)) T.ok(s:Legal(1, 9)) T.ok(s:Legal(1, 0)) T.ok(not s:Legal(1, 101)) T.ok(not s:Legal(1, 5.5)) T.ok(not s:Legal(1, -1))
		play(s, { { 0, HOLD }, { 0 } }) T.ok(not s:Legal(1, 90)) T.ok(s:Legal(1, 9)) T.ok(s:Legal(2, 90))
	end,
	["Arena: Glühende Platten versinken nach dem Zug, wer noch draufsteht, fällt"] = function(T)
		local s = new(rules(), 3) put(s, { { 1, 1 }, { 3, 3 }, { 4, 4 } }) s.crack = { [z(s, 1, 1)] = true, [z(s, 1, 2)] = true }
		play(s, { { 0 }, { 0 }, { 0 } }) T.ok(not s.live[1]) T.ok(not s.floor[z(s, 1, 1)]) T.ok(not s.floor[z(s, 1, 2)]) T.eq(s.phase, "play") T.eq(last(s, "turn").drown[1], 1)
		local n = 0 for f in pairs(s.crack) do n = n + 1 T.ok(s.floor[f]) end T.eq(n, 3)
	end,
	["Arena: Risse gehen von außen nach innen, und niemand kennt sie einen Zug vorher"] = function(T)
		local K = rules() local s = new(K, 2) put(s, { { 3, 3 }, { 3, 4 } })
		for _ = 1, 5 do play(s, { { 0 }, { 0 } }) for f in pairs(s.crack) do local x, y = (f - 1) % s.wide, math.floor((f - 1) / s.wide) T.ok(x == 1 or y == 1 or x == 5 or y == 5, "erst der Rand") end end
		local function crack(v) local q = new(K, 2) put(q, { { 3, 3 }, { 3, 4 } }) q:Plan(1, 0, 1, v) q:Plan(2, 0, 1, 1) local l = {} for f in pairs(q.crack) do l[#l + 1] = f end table.sort(l) return table.concat(l, ".") end
		local seen, n = {}, 0 for v = 1, 40 do local c = crack(v) if not seen[c] then seen[c] = true n = n + 1 end end T.ok(n > 20, "hängt an den Zahlen des Servers: " .. n)
	end,
	["Arena: Der Letzte gewinnt"] = function(T)
		local s = new(rules(), 2) put(s, { { 4, 3 }, { 5, 3 } }) play(s, { { shove(RIGHT) }, { 0 } }) T.eq(s.phase, "over") T.eq(s:Result(), "s1") T.ok(last(s, "turn"))
	end,
	["Arena: Fallen die Letzten zugleich, zählt, wer mehr rausgeschubst hat, sonst teilen sie"] = function(T)
		local K = rules() local s = new(K, 2) put(s, { { 1, 1 }, { 5, 5 } }) play(s, { { UP }, { DOWN } }) T.eq(s:Result(), "s1.2")
		s = new(K, 3) put(s, { { 1, 1 }, { 5, 5 }, { 5, 4 } }) s.score[2] = 1 play(s, { { UP }, { DOWN }, { RIGHT } }) T.eq(s:Result(), "s2")
	end,
	["Arena: Wer geht, ist raus. Bleibt einer, gewinnt er, sonst wird weitergespielt"] = function(T)
		local s = new(rules(), 3) put(s, { { 1, 1 }, { 3, 3 }, { 5, 5 } }) s:Plan(1, 0, 1, 1) s:Plan(2, 0, 1, 1) s:Entry(3, 5, 2000, 2) T.eq(s.nr, 2) T.ok(not s.pos[3]) s:Entry(2, 5, 2000, 2) T.eq(s:Result(), "s1")
	end,
	["Arena: Zwei Züge lang nichts geplant, dann darf man rausgeworfen werden. Absichtlich stehen zählt nicht"] = function(T)
		local s = new(rules(), 3) put(s, { { 2, 2 }, { 3, 3 }, { 4, 4 } })
		s:Plan(1, 1000, 1, 1) s:Plan(2, 0, 1, 1) s:Plan(3, 0, 1, 1) T.ok(not s:Entry(2, 1, 2001, 9))
		s:Plan(1, 1000, 1, 1) s:Plan(2, 0, 1, 1) s:Plan(3, 0, 1, 1) T.ok(not s:Entry(2, 1, 2003, 9)) T.ok(s:Entry(2, 1, 2001, 9)) T.ok(not s.live[1])
	end,
	["Gobbos: Leichte laufen nie von selbst in die Lava, solange es anders geht"] = function(T)
		local K = rules()
		for k = 1, 40 do
			local s = new(K, 7, 1, "l" .. k)
			for i = 1, 7 do
				local c = K.ArenaPlan(s, i) T.ok(s:Legal(i, c))
				local p = { [i] = s.pos[i] }
				for q = 1, 2 do p = K.ArenaStep(p, { [i] = q == 1 and math.floor(c / 10) or c % 10 }, s.floor, s.wide, 7, 1) T.ok(s.floor[p[i]], "steht noch") end
				T.ok(not s.crack[p[i]], "nicht auf einer glühenden Platte")
			end
		end
	end,
	["Arena: Einen Punkt bekommt nur, wer wirklich in diese Richtung geschoben hat"] = function(T)
		local K = rules() local wide, floor = 7, {} for y = 1, 5 do for x = 1, 5 do floor[y * wide + x + 1] = true end end
		local function z(x, y) return y * wide + x + 1 end
		-- 1 und 2 schubsen 3 genau gegeneinander, 4 schubst 5 von oben, und 5 schiebt 3 mit nach unten in die Lava
		local new, by = K.ArenaStep({ z(2, 5), z(4, 5), z(3, 5), z(3, 3), z(3, 4) }, { 6, 8, 0, 7, 0 }, floor, wide, 5)
		T.ok(not floor[new[3]], "3 fällt") T.eq(table.concat(by[3], ","), "4")
		-- zwei von links, einer von rechts gibt es nicht. Links und oben zugleich: beide zählen
		new, by = K.ArenaStep({ z(4, 5), z(5, 4), z(5, 5) }, { 6, 7, 0 }, floor, wide, 3)
		T.ok(not floor[new[3]]) table.sort(by[3]) T.eq(table.concat(by[3], ","), "1,2")
		-- links gegen rechts hebt sich auf, der von oben schiebt allein
		new, by = K.ArenaStep({ z(2, 5), z(4, 5), z(3, 4), z(3, 5) }, { 6, 8, 7, 0 }, floor, wide, 4)
		T.ok(not floor[new[4]]) T.eq(table.concat(by[4], ","), "3")
	end,
	["Gobbos: Schwere schlagen leichte klar"] = function(T)
		local K = rules() local won, n = 0, 40
		for k = 1, n do
			local s = new(K, 5, 1, "s" .. k)
			while s.phase == "play" do for i = 1, 5 do if s.due[i] then s:Plan(i, K.ArenaPlan(s, i, i == 1), 1, math.random(1000)) end end end
			for _, i in ipairs(s.win) do if i == 1 then won = won + 1 / #s.win end end
		end
		T.ok(won > n * 0.5, won .. " von " .. n) -- Glück wären 8
	end,
	["Gobbos: Üben mit gewählter Zahl und Stärke, ohne Uhr, bis zum Ende"] = function(T)
		for _, o in ipairs({ { n = 1, hard = true }, { n = 4 }, { n = 19 } }) do
			local w = W.New() local a = Client.New(w, "Anna", {}) w:Run(2)
			T.ok(a.ns.RoundBots("arena", "n", nil, o)) T.eq(#a.ns.round.seats, o.n + 1) w:Run(3)
			local s = a.ns.round.S T.eq(s.stage, "plan") w:Run(60) T.eq(s.nr, 1, "wartet auf mich") T.ok(a.ns.RoundCanPlan())
			local seen = {} for _, p in ipairs(a.ns.round.seats) do T.ok(p.name and not seen[p.name]) seen[p.name] = true end
			for _ = 1, 400 do if a.ns.round.state == "over" then break end if a.ns.RoundCanPlan() then a.ns.RoundPlan(0) end w:Run(0.5) end
			T.eq(a.ns.round.state, "over")
		end
	end,
	["Arena: Jede Runde endet, höchstens zehn Züge, auch mit zwanzig"] = function(T)
		local K = rules()
		for _, n in ipairs({ 2, 5, 6, 10, 11, 20 }) do for k = 1, 12 do
			local s = new(K, n, 1, "r" .. k) local turns = 0
			while s.phase == "play" do turns = turns + 1 for i = 1, n do if s.due[i] then local c repeat c = math.random(0, 9) * 10 + math.random(0, 9) until s:Legal(i, c) s:Plan(i, c, 1, math.random(1000)) end end
				local on = {} for i in pairs(s.pos) do T.ok(s.live[i]) T.ok(s.floor[s.pos[i]], "steht auf Boden") T.ok(not on[s.pos[i]], "nur einer") on[s.pos[i]] = true end end
			T.ok(turns <= 10, turns .. " Züge") T.ok(#s.win >= 1)
		end end
	end,
}
