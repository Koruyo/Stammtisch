-- Runden für 2 bis 5 Leute: Regeln, Ablauf über das Netz, Deckel
local W, Client = ...
local G = 10000
local function rules() local w = W.New() return Client.New(w, "Anna", {}).ns.RoundRules end
-- Zustand mit schon gefallenem Los: first beginnt
local function new(K, game, mode, n, first) local s = K.New(game, mode, n, "abc") s:Entry(1, first or 1, n, 0) return s end
local function wins(T, s, i, text) T.eq(s.phase, "over", text) T.eq(#s.win, 1, text) T.eq(s.win[1], i, text) end

return {
	["Los: nur der Gastgeber, nur mit der Zahl der Spieler"] = function(T)
		local s = rules().New("tod", "100", 3, "x")
		T.ok(not s:Entry(2, 2, 3, 0)) T.ok(not s:Entry(1, 2, 4, 0)) T.eq(s.phase, "draw")
		T.ok(s:Entry(1, 2, 3, 0)) T.eq(s.phase, "play") T.eq(s.turn, 2)
	end,
	["Hoher Wurf: alle zugleich, Gleichstand geht nur für die Besten weiter"] = function(T)
		local s = new(rules(), "hoch", "1", 4, 2)
		s:Entry(3, 5, 6, 1) s:Entry(3, 6, 6, 1) T.eq(s.val[3], 5, "nur der erste Wurf zählt")
		s:Entry(1, 5, 6, 1) s:Entry(2, 1, 6, 1) T.eq(s.phase, "play") s:Entry(4, 4, 6, 1)
		T.eq(s.phase, "play") T.ok(s.due[1] and s.due[3] and not s.due[2] and not s.due[4])
		s:Entry(2, 6, 6, 2) s:Entry(1, 2, 6, 2) s:Entry(3, 3, 6, 2) wins(T, s, 3)
	end,
	["Hoher Wurf mit zwei Würfeln zählt die Summe"] = function(T)
		local s = new(rules(), "hoch", "2", 2)
		s:Entry(1, 6, 6, 1) T.ok(s.due[1]) s:Entry(2, 5, 6, 1) s:Entry(2, 5, 6, 1) s:Entry(1, 1, 6, 1)
		wins(T, s, 2) T.eq(s.val[1], 7)
	end,
	["Todeswurf: die 1 fliegt raus, dann geht es von oben los"] = function(T)
		local s = new(rules(), "tod", "100", 3, 3)
		T.eq(s.turn, 3) s:Entry(3, 40, 100, 1) T.eq(s.turn, 1) T.ok(not s:Entry(1, 9, 100, 1), "falscher Bereich")
		s:Entry(1, 1, 40, 1) T.eq(s.live[1], false) T.eq(s.cur, 100) T.eq(s.turn, 2)
		s:Entry(2, 7, 100, 1) T.eq(s.turn, 3) s:Entry(3, 1, 7, 1) wins(T, s, 2)
	end,
	["Einundzwanzig: halten, drüber, genau 21"] = function(T)
		local K = rules()
		local s = new(K, "ein", "1", 3)
		T.ok(not s:Entry(1, 1, 1, 1), "ohne Wurf kein Halten")
		for _ = 1, 3 do s:Entry(1, 6, 6, 1) end T.eq(s.val[1], 18) s:Entry(1, 1, 1, 1) T.eq(s.turn, 2)
		for _ = 1, 4 do s:Entry(2, 6, 6, 1) end T.eq(s.out[2], "bust") T.eq(s.turn, 3)
		for _ = 1, 3 do s:Entry(3, 6, 6, 1) end s:Entry(3, 3, 6, 1) wins(T, s, 3, "21 hält von selbst")
	end,
	["Einundzwanzig: Gleichstand und alle drüber gehen weiter, der Letzte muss nicht mehr werfen"] = function(T)
		local K = rules()
		local s = new(K, "ein", "2", 3)
		for i = 1, 3 do for _ = 1, i == 2 and 2 or 4 do s:Entry(i, 5, 6, 1) end T.eq(s.val[i], i == 2 and 10 or 20) s:Entry(i, 1, 1, 1) end
		T.eq(s.phase, "play") T.eq(s.turn, 1) T.eq(s.val[1], 0) T.eq(s.out[2], "low")
		for _ = 1, 4 do s:Entry(1, 6, 6, 2) end wins(T, s, 3, "der andere ist drüber")
	end,
	["Gehen und Rauswerfen"] = function(T)
		local K = rules()
		local s = new(K, "tod", "100", 4)
		s:Entry(3, 77, 2000, 1) T.eq(s.out[3], "gone") s:Entry(1, 50, 100, 5) T.eq(s.turn, 2)
		T.ok(not s:Entry(1, 5, 2002, 50), "zu früh") T.ok(not s:Entry(3, 5, 2002, 200), "wer raus ist, wirft keinen raus") T.ok(not s:Entry(1, 5, 2004, 200), "ist nicht dran")
		T.ok(s:Entry(1, 5, 2002, 200)) T.eq(s.out[2], "kick") T.eq(s.turn, 4) T.eq(s.cur, 50)
		s:Entry(4, 3, 2000, 201) wins(T, s, 1)
		-- im Gleichstand gehen beide: die anderen spielen weiter
		s = new(K, "hoch", "1", 4) for i, v in ipairs({ 6, 6, 2, 3 }) do s:Entry(i, v, 6, 1) end
		s:Entry(1, 1, 2000, 2) wins(T, s, 2)
		s = new(K, "hoch", "1", 3) s:Entry(1, 6, 6, 1) s:Entry(2, 2, 6, 1) s:Entry(1, 1, 2000, 2) s:Entry(3, 1, 6, 2) wins(T, s, 2, "wer geht, gewinnt nicht")
	end,
	["Kniffel zu viert: jeder ein Zettel, der Beste gewinnt, wer geht, wird übersprungen"] = function(T)
		local K = rules()
		local s = new(K, "kniffel", "k", 4, 2)
		T.ok(not s:Move(1, "13", 1)) T.ok(s:Move(2, "13", 1)) T.ok(not s:Move(2, "13", 1)) T.eq(s.turn, 3)
		s:Entry(3, 1, 2000, 2) T.eq(s.turn, 4)
		local guard = 0
		while s.phase == "play" and guard < 99 do guard = guard + 1 for c = 1, 13 do if s:Move(s.turn, tostring(c), 3) then break end end end
		T.eq(s.phase, "over") T.eq(s.moves, 21)
		local best = 0 for _, i in ipairs({ 1, 2, 4 }) do best = math.max(best, s.val[i]) end
		for _, i in ipairs(s.win) do T.eq(s.val[i], best) end
	end,
	["Tausend zufällige Runden enden immer, genau einer gewinnt"] = function(T)
		local K = rules()
		local MODE = { hoch = { "1", "2" }, tod = { "100", "1000" }, ein = { "1", "2" } }
		for k = 1, 1000 do
			local game = ({ "hoch", "tod", "ein" })[k % 3 + 1]
			local n = math.random(2, 5)
			local s = new(K, game, MODE[game][k % 2 + 1], n, math.random(n))
			local c = 0
			while s.phase == "play" do
				c = c + 1 T.ok(c < 5000, game .. " endet nicht")
				local i = math.random(n)
				if math.random(60) == 1 then s:Entry(i, 1, 2000, c)
				elseif s.due[i] then
					if game == "ein" and s.val[i] > 14 and math.random(2) == 1 then s:Entry(i, 1, 1, c) else local m = s:Max() s:Entry(i, math.random(m), m, c) end
				end
			end
			T.eq(#s.win, 1) T.ok(s.live[s.win[1]] and not s.gone[s.win[1]], "der Sieger ist noch da")
		end
	end,
}
