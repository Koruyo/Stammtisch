-- Stammtisch – Gruppenspiele – Regeln: Deathroll und Roulette
local _, main = ...
local ns = main.P
local E = ns.E

---------------------------------------------------------------- Deathroll
local D = { id = "death", name = "Deathroll", min = 2, max = 5, modes = { 100, 1000 }, idle = 90 }
E.games.death = D
function D.start(R, s)
	R.phase, R.cur, R.turn, R.fresh = "play", R.mode, s, true
	E.Ev(R, "turn", { seat = s })
end
local function lost(R, s)
	R.alive[s] = false
	local c, last = E.Count(R)
	if c == 1 then E.Finish(R, { last }) return end
	R.cur, R.turn, R.fresh = R.mode, E.Next(R, s), true
	E.Ev(R, "turn", { seat = R.turn })
end
function D.line(R, who, v, max)
	if who ~= R.turn or max ~= R.cur then return false end
	R.last = { seat = who, v = v, max = max }
	E.Ev(R, "roll", { seat = who, v = v, max = max })
	if v == 1 then
		E.Ev(R, "out", { seat = who })
		lost(R, who)
	else
		R.cur, R.turn, R.fresh = v, E.Next(R, who), nil
		E.Ev(R, "turn", { seat = R.turn })
	end
	return true
end
function D.gone(R, s)
	if s == R.turn then return lost(R, s) end
	local c, last = E.Count(R)
	if c == 1 then E.Finish(R, { last }) end
end

---------------------------------------------------------------- Roulette. Platz 1 ist die Bank.
local W = { id = "roul", name = "Roulette", min = 2, max = 20, modes = { 3, 5, 10 }, idle = 60 }
E.games.roul = W
W.WHEEL = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26 }
local RED = {}
for _, n in ipairs({ 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }) do RED[n] = true end
W.RED = RED
local EVEN = {
	[38] = function(n) return RED[n] end, [39] = function(n) return not RED[n] end,
	[40] = function(n) return n % 2 == 0 end, [41] = function(n) return n % 2 == 1 end,
	[42] = function(n) return n <= 18 end, [43] = function(n) return n >= 19 end,
}
function W.Pay(spot, n)
	if spot <= 37 then return spot - 1 == n and 35 or -1 end
	if n == 0 then return -1 end
	if spot <= 43 then return EVEN[spot](n) and 1 or -1 end
	if spot <= 46 then return math.ceil(n / 12) == spot - 43 and 2 or -1 end
	return (n - 1) % 3 == spot - 47 and 2 or -1
end
W.SPOT = { [38] = "Rot", [39] = "Schwarz", [40] = "Gerade", [41] = "Ungerade", [42] = "1 bis 18", [43] = "19 bis 36", [44] = "1. Dutzend", [45] = "2. Dutzend", [46] = "3. Dutzend", [47] = "Kolonne 1", [48] = "Kolonne 2", [49] = "Kolonne 3", [50] = "Aussetzen" }
for i = 0, 36 do W.SPOT[i + 1] = "die " .. i end
W.SKIP, W.SPIN = 50, 37
function W.BetMax(R, spot) return (R.nr % 2 == 0 and 150 or 100) + spot end
-- liegt schon etwas, fehlt noch jemand?
function W.State(R)
	local real, open = 0, 0
	for i = 2, R.n do
		if R.alive[i] then
			if not R.bet[i] then open = open + 1 elseif R.bet[i] ~= W.SKIP then real = real + 1 end
		end
	end
	return real, open
end
local function best(R)
	local top, w = nil, {}
	for i = 1, R.n do
		if not R.gone[i] then
			if not top or R.pts[i] > top then top, w = R.pts[i], {} end
			if R.pts[i] == top then w[#w + 1] = i end
		end
	end
	return w
end
local function round(R)
	if R.nr >= R.mode then E.Finish(R, best(R)) return end
	R.nr, R.bet = R.nr + 1, {}
	E.Ev(R, "bets", { nr = R.nr })
end
local function check(R)
	local real, open = W.State(R)
	if real == 0 and open == 0 then
		E.Ev(R, "pass")
		round(R)
	end
end
function W.start(R) R.phase, R.hist = "play", {} round(R) end
function W.line(R, who, v, max)
	if who == 1 then
		if max ~= W.SPIN or W.State(R) == 0 then return false end
		local n, win = v - 1, {}
		for i, b in pairs(R.bet) do
			if b ~= W.SKIP then
				local p = W.Pay(b, n)
				R.pts[i], R.pts[1], win[i] = R.pts[i] + p, R.pts[1] - p, p
			end
		end
		table.insert(R.hist, 1, n)
		E.Ev(R, "spin", { n = n, win = win })
		round(R)
		return true
	end
	local spot = max - W.BetMax(R, 0)
	if spot < 1 or spot > 50 or R.bet[who] then return false end
	R.bet[who] = spot
	E.Ev(R, "bet", { seat = who, spot = spot })
	check(R)
	return true
end
function W.gone(R, s)
	R.bet[s] = nil
	if s == 1 then E.Finish(R, best(R), "bank") return end
	if E.Count(R) == 1 then E.Finish(R, best(R)) return end
	check(R)
end
