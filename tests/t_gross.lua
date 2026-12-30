-- Regeln der großen Runden: Gobbo-Bombe, Roulette
local W, Client = ...
local function rules() local w = W.New() return Client.New(w, "Anna", {}).ns.RoundRules end
local function new(K, game, mode, n, first, opt) local s = K.New(game, mode, n, "abc", opt) s:Entry(1, first or 1, n, 0) return s end
local function alive(s) local n = 0 for i = 1, s.n do if s.live[i] then n = n + 1 end end return n end
local function wins(T, s, i, text) T.eq(s.phase, "over", text) T.eq(#s.win, 1, text) T.eq(s.win[1], i, text) end
local AT = 100

return {
	---------------------------------------------------------------- Bombe
	["Bombe: weiterreichen, wohin man will, die Lunte wird kürzer"] = function(T)
		local s = new(rules(), "bombe", "5", 4, 2)
		T.eq(s.turn, 2) T.eq(s.cur, 5)
		T.ok(not s:Entry(1, 1, AT + 3, 1), "nicht dran") T.ok(not s:Entry(2, 1, AT + 2, 1), "nicht an sich selbst") T.ok(not s:Entry(2, 1, AT + 5, 1), "gibt es nicht")
		T.ok(s:Entry(2, 9, AT + 4, 1)) T.eq(s.turn, 2, "erst der Wurf") T.ok(not s:Entry(2, 3, 4, 1), "falsche Lunte")
		T.ok(s:Entry(2, 3, 5, 1)) T.eq(s.turn, 4) T.eq(s.cur, 4)
		T.ok(s:Entry(4, 2, 4, 1), "ohne Ziel bekommt sie der Nächste") T.eq(s.turn, 1) T.eq(s.cur, 3)
		s:Entry(1, 2, 3, 1) T.eq(s.turn, 2) s:Entry(2, 2, 2, 1) T.eq(s.cur, 1)
		s:Entry(3, 1, 1, 1) T.eq(s.out[3], "bomb") T.eq(s.cur, 5, "neue Lunte") T.eq(s.turn, 4) T.eq(alive(s), 3)
	end,
	["Bombe: der Letzte gewinnt, auch wenn jemand geht"] = function(T)
		local s = new(rules(), "bombe", "10", 3)
		s:Entry(1, 1, AT + 3, 1) s:Entry(3, 1, 2000, 2) T.eq(s.turn, 1) s:Entry(1, 4, 10, 2) T.eq(s.turn, 2, "das Ziel ist weg")
		s:Entry(2, 1, 9, 3) wins(T, s, 1)
		s = new(rules(), "bombe", "5", 3) s:Entry(1, 1, 2000, 1) T.eq(s.turn, 2) s:Entry(2, 1, 2000, 1) wins(T, s, 3)
	end,
	["Bombe: ab neun Leuten fliegen die Nachbarn mit"] = function(T)
		local s = new(rules(), "bombe", "5", 10, 1)
		s:Entry(1, 1, 5, 1) for _, i in ipairs({ 10, 1, 2 }) do T.eq(s.out[i], "bomb", i) end T.eq(alive(s), 7) T.eq(s.turn, 3)
		s:Entry(3, 1, 5, 1) T.eq(alive(s), 6, "mit sieben nur noch einer")
		s = new(rules(), "bombe", "5", 9, 4) s:Entry(4, 1, 5, 1) T.eq(alive(s), 6)
	end,
	["Bombe: langsam sein heißt rausfliegen, aber nicht zu früh"] = function(T)
		local s = new(rules(), "bombe", "5", 3)
		T.ok(not s:Entry(2, 1, 2001, 15)) T.ok(s:Entry(2, 1, 2001, 41)) T.eq(s.out[1], "kick") T.eq(s.turn, 2)
	end,
	---------------------------------------------------------------- Roulette
	["Roulette: Auszahlung stimmt für jedes Feld, die Bank hat im Schnitt ein Siebenunddreißigstel"] = function(T)
		local K = rules()
		local red = {} for _, n in ipairs({ 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }) do red[n] = true end
		local P = K.Pay
		for n = 0, 36 do
			T.eq(P(38, n), red[n] and 1 or -1) T.eq(P(39, n), n > 0 and not red[n] and 1 or -1)
			T.eq(P(40, n), n > 0 and n % 2 == 0 and 1 or -1) T.eq(P(41, n), n % 2 == 1 and 1 or -1)
			T.eq(P(42, n), n >= 1 and n <= 18 and 1 or -1) T.eq(P(43, n), n >= 19 and 1 or -1)
			for d = 0, 2 do T.eq(P(44 + d, n), n > d * 12 and n <= d * 12 + 12 and 2 or -1) T.eq(P(47 + d, n), n > 0 and (n - 1) % 3 == d and 2 or -1) end
		end
		for spot = 1, 49 do local sum = 0 for n = 0, 36 do sum = sum + P(spot, n) end T.eq(sum, -1, "Feld " .. spot) end
	end,
	["Roulette: setzen, drehen, abrechnen nur mit der Bank"] = function(T)
		local s = new(rules(), "roulette", "3", 4, 3)
		T.eq(s.nr, 1) T.ok(not s.due[1]) T.ok(s.due[2] and s.due[3] and s.due[4])
		T.ok(not s:Entry(1, 5, 37, 1), "ohne Einsatz kein Dreh") T.ok(not s:Entry(1, 1, s:Spot(38), 1), "die Bank setzt nicht")
		s:Entry(2, 1, s:Spot(38), 1) T.ok(not s:Entry(2, 1, s:Spot(39), 1), "nur einmal") T.ok(not s:Entry(3, 1, AT + 50 + 15, 1), "Zeichen der nächsten Drehung") s:Entry(3, 1, s:Spot(15), 1) s:Entry(4, 1, s:Spot(50), 1) T.ok(s.due[1])
		T.ok(not s:Entry(2, 15, 37, 1), "nur die Bank dreht") s:Entry(1, 15, 37, 1) -- 14, rot
		T.eq(s.net[2], 1) T.eq(s.net[3], 35) T.eq(s.net[4], 0) T.eq(s.net[1], -36) T.eq(s.nr, 2)
		s:Entry(2, 1, s:Spot(38), 2) s:Entry(1, 1, 37, 2) T.eq(s.net[2], 0, "bei der Null verliert Rot") T.eq(s.net[3], 35, "wer nicht gesetzt hat, setzt aus") T.eq(s.nr, 3)
		for i = 2, 4 do s:Entry(i, 1, s:Spot(50), 3) end wins(T, s, 3) T.eq(s:Result(), "n-35.0.35.0")
	end,
	["Roulette: Grenze der Bank gilt nach der Reihenfolge und wird nie überschritten"] = function(T)
		local K = rules()
		local s = new(K, "roulette", "3", 4, 1, { cap = 36 })
		s:Entry(2, 1, s:Spot(8), 1) T.ok(s.bets[2]) s:Entry(3, 1, s:Spot(8), 1) T.eq(s.bets[3], nil) T.ok(s.due[3], "darf anders setzen") T.eq(s.ev[#s.ev].k, "full")
		T.ok(not s:Fits(3, 8)) T.ok(s:Fits(3, 9), "andere Zahl geht") s:Entry(3, 1, s:Spot(9), 1) T.ok(s.bets[3]) s:Entry(4, 1, s:Spot(39), 1) T.ok(s.bets[4])
		math.randomseed(3) local broke
		for _ = 1, 300 do
			local cap = math.random(1, 60) s = new(K, "roulette", "10", 6, 1, { cap = cap })
			for _ = 1, 400 do if s.phase == "over" then break end
				for i = 2, 6 do if s.due[i] then local f = math.random(50) s:Entry(i, 1, s:Spot(f), 1) end end
				s:Entry(1, math.random(37), 37, 1) local sum = 0 for i = 1, 6 do sum = sum + s.net[i] end T.eq(sum, 0) T.ok(-s.net[1] <= cap, "Bank verliert höchstens " .. cap)
			end
			T.eq(s.phase, "over") for _, e in ipairs(s.ev) do broke = broke or e.k == "broke" end
		end
		T.ok(broke, "gesprengt kam vor")
	end,
	["Roulette: wer geht, behält seinen Stand, geht die Bank, ist Schluss"] = function(T)
		local s = new(rules(), "roulette", "10", 4)
		for i = 2, 4 do s:Entry(i, 1, s:Spot(38), 1) end s:Entry(1, 2, 37, 1) for i = 2, 4 do T.eq(s.net[i], 1) end
		for i = 2, 3 do s:Entry(i, 1, s:Spot(38), 2) end s:Entry(4, 1, 2000, 2) T.ok(s.due[1], "die anderen haben gesetzt") s:Entry(1, 3, 37, 2) T.eq(s.net[4], 1) T.eq(s.net[2], 0)
		s:Entry(2, 1, s:Spot(38), 3) s:Entry(1, 1, 2000, 3) T.eq(s.phase, "over") T.eq(s:Result(), "n-1.0.0.1", "offener Einsatz gilt nicht")
		s = new(rules(), "roulette", "3", 2) s:Entry(2, 1, s:Spot(5), 1) s:Entry(2, 1, 2000, 1) T.eq(s.phase, "over") T.eq(s:Result(), "n0.0")
		s = new(rules(), "roulette", "3", 3, 1, { bank = 2 }) T.ok(s.due[1] and s.due[3] and not s.due[2])
	end,
	["Roulette: die Bank wird nur weggeschickt, wenn sie dran ist"] = function(T)
		local s = new(rules(), "roulette", "3", 3)
		T.ok(not s:Entry(2, 1, 2001, 500)) for i = 2, 3 do s:Entry(i, 1, s:Spot(38), 500) end T.ok(s:Entry(2, 1, 2001, 600)) T.eq(s.phase, "over")
	end,
	["Zu zwanzigst endet jede Runde mit einem Ergebnis, egal wer wann geht"] = function(T)
		local K = rules() math.randomseed(11)
		for z = 1, 240 do
			local g = ({ { "bombe", "5" }, { "bombe", "10" }, { "roulette", "10" } })[z % 3 + 1]
			local n = math.random(2, 20)
			local s, t = new(K, g[1], g[2], n, math.random(n), g[1] == "roulette" and { cap = 80 } or nil), 1
			for _ = 1, 4000 do
				if s.phase == "over" then break end
				t = t + 1 local i = math.random(n)
				if math.random(150) == 1 then s:Entry(i, 1, 2000, t) end
				if g[1] == "bombe" then i = s.turn or i if math.random(2) == 1 then s:Entry(i, 1, AT + math.random(n), t) end s:Entry(i, math.random(s.cur), s.cur, t)
				else s:Entry(i, 1, s:Spot(math.random(50)), t) if next(s.due) == 1 then s:Entry(1, math.random(37), 37, t) end end
			end
			T.eq(s.phase, "over", g[1] .. " zu " .. n) T.ok(#s.win >= 1)
			if g[1] ~= "roulette" then T.eq(#s.win, 1) T.ok(not s.gone[s.win[1]]) end
		end
	end,
}
