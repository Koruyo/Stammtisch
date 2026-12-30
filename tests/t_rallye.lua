-- Gobbo-Rallye: Regeln
local W, Client = ...
local function rules() local w = W.New() return Client.New(w, "Anna", {}).ns.RoundRules end
local BUMP, OIL, TURBO = 7, 8, 9
local function new(K, n, id) local s = K.New("rallye", "n", n, id or "abc", { open = true }) s:Entry(1, 1, n, 0) return s end
-- alle legen: { Karte, ... }, nil: nichts
local function play(K, s, l) for i = 1, s.n do if s.live[i] and s.phase == "play" then s:Plan(i, l[i] and l[i] - 1 or K.NONE, 1, i * 7) end end end
local function put(s, l) for i, p in ipairs(l) do s.pos[i] = p end end
local function at(T, s, ...) for i, p in ipairs({ ... }) do T.eq(s.pos[i], p, "Platz " .. i) end end
local function last(s, k) for i = #s.ev, 1, -1 do if s.ev[i].k == k then return s.ev[i] end end end
return {
	["Rallye: Alle starten auf null mit neun Karten, jede geht einmal, danach gibt es den Satz neu"] = function(T)
		local K = rules() local s = new(K, 2) at(T, s, 0, 0) for c = 1, 9 do T.ok(K.RallyeHas(s.deck[1], c)) T.ok(s:Legal(1, c - 1)) end T.ok(not s:Legal(1, 9)) T.ok(not s:Legal(1, -1))
		play(K, s, { 3, 5 }) at(T, s, 3, 5) T.ok(not s:Legal(1, 2)) T.ok(s:Legal(2, 2)) T.ok(not K.RallyeHas(s.deck[1], 3))
		put(s, { 0, 0 }) for _, c in ipairs({ 1, 2, 4, 5, 6, 7, 8 }) do play(K, s, { c }) put(s, { 0, 0 }) end T.ok(s:Legal(1, 8)) T.ok(not s:Legal(1, 0)) play(K, s, { 9 }) T.ok(s:Legal(1, 0), "neuer Satz") T.ok(s:Legal(1, 8))
	end,
	["Rallye: Gleiches Tempo stößt zusammen und fährt ein Feld, zu acht erst ab drei, zu vierzehnt ab vier"] = function(T)
		local K = rules() local s = new(K, 3) play(K, s, { 6, 6, 4 }) at(T, s, 1, 1, 4) T.ok(last(s, "turn").crash[1]) T.ok(not last(s, "turn").crash[3])
		s = new(K, 8) play(K, s, { 6, 6, 5, 5, 5, 4, 3, 2 }) at(T, s, 6, 6, 1, 1, 1, 4, 3, 2)
		s = new(K, 14) play(K, s, { 6, 6, 6, 5, 5, 5, 5, 4, 4, 3, 3, 2, 2, 1 }) at(T, s, 6, 6, 6, 1, 1, 1, 1, 4, 4, 3, 3, 2, 2, 1)
		s = new(K, 2) play(K, s, { OIL, OIL }) T.ok(not next(last(s, "turn").crash), "nur Tempo stößt zusammen")
	end,
	["Rallye: Der Rempler trifft alle auf dem nächsten Feld davor, zwei zurück, auch bei mehreren Remplern"] = function(T)
		local K = rules() local s = new(K, 5) put(s, { 3, 5, 5, 9, 4 }) play(K, s, { BUMP, 1, 3, 4, 2 }) at(T, s, 4, 6, 8, 13, 4) -- 1 trifft Platz 5 auf Feld 4
		s = new(K, 4) put(s, { 3, 3, 5, 1 }) play(K, s, { BUMP, BUMP, 4, 1 }) at(T, s, 4, 4, 7, 2) local e = last(s, "turn") T.eq(e.hit[1][1], 3) T.eq(e.back[3], 3)
		s = new(K, 2) put(s, { 0, 1 }) play(K, s, { BUMP, 2 }) at(T, s, 1, 2) -- weiter als bis zum Start geht es nicht zurück
		s = new(K, 2) put(s, { 5, 5 }) play(K, s, { BUMP, 2 }) at(T, s, 6, 7) -- keiner davor
	end,
	["Rallye: Öl bleibt auf dem Feld liegen, wer später darüber fährt, bleibt dort stehen, dann ist es weg"] = function(T)
		local K = rules() local s = new(K, 3) put(s, { 6, 3, 2 }) play(K, s, { OIL, 5, 1 }) at(T, s, 7, 8, 3) T.ok(s.oil[6], "erst ab dem nächsten Zug glatt")
		play(K, s, { 1, 2, 6 }) at(T, s, 8, 10, 6) T.ok(not s.oil[6]) T.eq(last(s, "turn").slip[3], 6)
		s = new(K, 3) put(s, { 10, 3, 2 }) s.oil[5] = true play(K, s, { 1, 6, 5 }) at(T, s, 11, 5, 5) T.ok(not s.oil[5])
	end,
	["Rallye: Turbo steht erst und verdoppelt dann die nächste Tempokarte"] = function(T)
		local K = rules() local s = new(K, 2) play(K, s, { TURBO, 1 }) at(T, s, 0, 1) T.ok(s.turbo[1]) play(K, s, { OIL, 2 }) at(T, s, 1, 3) T.ok(s.turbo[1], "wartet auf Tempo") play(K, s, { 6, 3 }) at(T, s, 13, 6) T.ok(not s.turbo[1])
		s = new(K, 2) play(K, s, { TURBO, 1 }) play(K, s, { 6, 6 }) at(T, s, 1, 2) T.ok(not s.turbo[1], "beim Zusammenstoß verpufft")
	end,
	["Rallye: Wer nichts legt, bleibt stehen und behält seine Karten, beim zweiten Mal darf er raus"] = function(T)
		local K = rules() local s = new(K, 3) play(K, s, { nil, 2, 3 }) at(T, s, 0, 2, 3) T.eq(s.deck[1], 511) T.eq(s.idle[1], 1) T.ok(not s:Entry(2, 1, 2001, 9)) play(K, s, { nil, 3, 4 }) T.ok(s:Entry(2, 1, 2001, 9)) T.ok(not s.live[1])
	end,
	["Rallye: Wer am weitesten über die Ziellinie kommt, gewinnt, gleich weit teilt"] = function(T)
		local K = rules() local s = new(K, 3) put(s, { 20, 21, 5 }) play(K, s, { 5, 6, 1 }) T.eq(s:Result(), "s2") T.eq(s.val[1], 25)
		s = new(K, 3) put(s, { 20, 21, 5 }) play(K, s, { 6, 5, 1 }) T.eq(s:Result(), "s1.2")
		s = new(K, 2) put(s, { 23, 20 }) play(K, s, { TURBO, 3 }) T.eq(s.phase, "play") play(K, s, { 1, 4 }) T.eq(s:Result(), "s2", "25 gegen 27")
	end,
	["Rallye: Wer geht, ist raus, bleibt einer, gewinnt er"] = function(T)
		local K = rules() local s = new(K, 3) s:Plan(1, 0, 1, 1) s:Plan(2, 1, 1, 1) s:Entry(3, 5, 2000, 2) T.eq(s.nr, 2) at(T, s, 1, 2) s:Entry(2, 5, 2000, 2) T.eq(s:Result(), "s1")
	end,
	["Rallye: Jede Runde endet, höchstens 27 Züge, meist sind es sieben bis zwölf"] = function(T)
		local K = rules()
		for _, n in ipairs({ 2, 4, 8, 20 }) do local sum = 0 for k = 1, 8 do
			local s, turns = new(K, n, "r" .. k), 0
			while s.phase == "play" do turns = turns + 1 for i = 1, n do if s.due[i] then local c = K.RallyePlan(s, i, i % 2 == 0) T.ok(s:Legal(i, c)) s:Plan(i, c, 1, math.random(1000)) end end end
			sum = sum + turns T.ok(turns <= 27)
		end T.ok(sum / 8 >= 6 and sum / 8 <= 13, n .. " Leute: " .. sum / 8) end
		local s = new(K, 2) for _ = 1, 27 do play(K, s, {}) end T.eq(s.phase, "over", "auch wenn keiner fährt") T.eq(s:Result(), "s1.2")
	end,
	["Rallye: Schwere Gobbos schlagen leichte klar"] = function(T)
		local K = rules() local won, n = 0, 60
		for k = 1, n do
			local s = new(K, 4, "s" .. k)
			while s.phase == "play" do for i = 1, 4 do if s.due[i] then s:Plan(i, K.RallyePlan(s, i, i == 1), 1, math.random(1000)) end end end
			for _, i in ipairs(s.win) do if i == 1 then won = won + 1 / #s.win end end
		end
		T.ok(won > n * 0.45, won .. " von " .. n) -- Glück wären 15
	end,
}
