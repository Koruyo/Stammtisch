-- Stammtisch – Round2: Regeln der großen Runden für 2 bis 20 Leute. Gobbo-Bombe und Roulette
-- Wie in Round.lua ist der Chat des Servers das Protokoll. 101 bis 200 heißt „dieses Ziel, dieses Feld, dieser Einsatz", 1 bis 50000 ist der Startwurf beim Rennen.
local _, ns = ...
local K = ns.RoundRules
local AT, LAVA, PASS = 100, 50000, 50
K.AT, K.LAVA, K.PASS = AT, LAVA, PASS

ns.GAME_NAME.bombe, ns.GAME_NAME.lava, ns.GAME_NAME.roulette = "Gobbo-Bombe", "Lavaboden", "Roulette" -- den Lavaboden gab es bis 1.3, im Deckel steht er vielleicht noch
ns.MODES.bombe = { { id = "5", name = "Kurze Lunte" }, { id = "10", name = "Lange Lunte" } }
ns.MODES.roulette = { { id = "3", name = "3 Drehungen" }, { id = "5", name = "5 Drehungen" }, { id = "10", name = "10 Drehungen" } }

local M = K.MORE
local function living(s) local l = {} for i = 1, s.n do if s.live[i] then l[#l + 1] = i end end return l end
local function last(s) local l = living(s) if #l == 1 then s:Win(l) return true end end
K.Living, K.Last = living, last

---------------------------------------------------------------- Gobbo-Bombe
-- cur: Länge der Lunte. aim: wem der Werfer sie zuwirft
local CROWD = 9 -- ab so vielen fliegen die Nachbarn mit
local B = { idle = 40 }
M.bombe = B
function B.begin(s) s.cur = tonumber(s.mode) s:Turn(s.first) end
function B.entry(s, i, v, max, t)
	if i ~= s.turn then return end
	local j = max - AT
	if j >= 1 then
		if j > s.n or j == i or not s.live[j] then return end
		s.t, s.aim = t, j
		return true
	end
	if max ~= s.cur then return end
	s.t = t
	local to = s.aim and s.live[s.aim] and s.aim or s:After(i)
	s.aim = nil
	s:Push("throw", i, { v = v, max = max, to = to, boom = v == 1 or nil })
	if v > 1 then s.cur = s.cur - 1 s:Turn(to) return true end
	local hit = { i }
	if #living(s) >= CROWD then hit[2], hit[3] = s:After(i, nil, -1), s:After(i) end
	for _, k in ipairs(hit) do s.live[k], s.out[k] = false, "bomb" end
	s.cur = tonumber(s.mode)
	s:Push("boom", i, { list = hit })
	if not last(s) then s:Turn(s:After(i)) end
	return true
end
function B.gone(s, i)
	if last(s) or s.phase ~= "play" then return end
	if s.turn == i then s.aim = nil s:Turn(s:After(i)) end
end

---------------------------------------------------------------- Roulette
-- Felder: 1 bis 37 = Zahl 0 bis 36, dann Rot, Schwarz, Gerade, Ungerade, 1–18, 19–36, drei Dutzend, drei Kolonnen, 50 = aussetzen
-- net[i]: Stand in Einsätzen, alle zusammen ergeben immer null. opt.bank: Platz der Bank, opt.cap: so viele Einsätze verliert sie höchstens
local RED = {}
for _, n in ipairs({ 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }) do RED[n] = true end
K.RED = RED
local EVEN = {
	[38] = function(n) return RED[n] end, [39] = function(n) return not RED[n] end, [40] = function(n) return n % 2 == 0 end, [41] = function(n) return n % 2 == 1 end,
	[42] = function(n) return n <= 18 end, [43] = function(n) return n >= 19 end,
}
-- Was ein Einsatz auf spot bringt, wenn die Zahl n fällt
function K.Pay(spot, n)
	if spot <= 37 then return spot - 1 == n and 35 or -1 end
	if n == 0 then return -1 end
	if spot <= 43 then return EVEN[spot](n) and 1 or -1 end
	if spot <= 46 then return math.ceil(n / 12) == spot - 43 and 2 or -1 end
	return (n - 1) % 3 == spot - 47 and 2 or -1
end
local R = { idle = 60 }
M.roulette = R
local function bankOf(s) return s.opt.bank or 1 end
K.Bank = bankOf
local function nets(s) if not s.net then s.net, s.bets, s.nr = {}, {}, 0 for i = 1, s.n do s.net[i], s.val[i] = 0, 0 end end end
local function finish(s)
	local best, list = -1e9, {}
	s.bets = {}
	for _, i in ipairs(living(s)) do if s.net[i] > best then best, list = s.net[i], { i } elseif s.net[i] == best then list[#list + 1] = i end end
	s:Win(list)
end
K.Nets, K.Close = nets, finish -- auch fürs Blackjack
local function spinNext(s)
	if s.nr >= tonumber(s.mode) then finish(s) return end
	s.nr, s.bets, s.due, s.turn = s.nr + 1, {}, {}, nil
	for _, i in ipairs(living(s)) do if i ~= bankOf(s) then s.due[i] = true end end
	s:Push("bets", nil, { nr = s.nr })
end
local function placed(s)
	if next(s.due) then return end
	if next(s.bets) then s:Turn(bankOf(s)) return end
	s:Push("empty") spinNext(s)
end
-- Passt dieser Einsatz noch unter die Grenze der Bank, egal welche Zahl fällt?
function K:Fits(i, spot)
	if not self.opt.cap or spot == PASS then return true end
	local lost = -self.net[bankOf(self)]
	for n = 0, 36 do
		local sum = lost + K.Pay(spot, n)
		for j, b in pairs(self.bets) do if j ~= i then sum = sum + K.Pay(b, n) end end
		if sum > self.opt.cap then return false end
	end
	return true
end
-- Zeichen für einen Einsatz. Gerade Drehungen haben andere Zahlen als ungerade: Wer zu spät setzt, landet nicht in der nächsten.
local function base(s) return AT + (s.nr % 2 == 0 and PASS or 0) end
function K:Spot(spot) return base(self) + spot end
function R.begin(s) nets(s) spinNext(s) end
function R.entry(s, i, v, max, t)
	local bank = bankOf(s)
	if i == bank then
		if max ~= 37 or not next(s.bets) then return end
		local n, won = v - 1, {}
		s.t = t
		for j, b in pairs(s.bets) do won[j] = K.Pay(b, n) s.net[j] = s.net[j] + won[j] s.net[bank] = s.net[bank] - won[j] end
		for j = 1, s.n do s.val[j] = s.net[j] end
		s.due = {}
		s:Push("spin", i, { n = n, won = won, bets = s.bets })
		if s.opt.cap and -s.net[bank] >= s.opt.cap then s:Push("broke", bank) finish(s) else spinNext(s) end
		return true
	end
	local spot = max - base(s)
	if not s.due[i] or spot < 1 or spot > PASS then return end
	if not s:Fits(i, spot) then s:Push("full", i, { spot = spot }) return true end
	s.t, s.due[i] = t, nil
	if spot ~= PASS then s.bets[i] = spot end
	s:Push("bet", i, { spot = spot })
	placed(s)
	return true
end
function R.gone(s, i)
	nets(s)
	local bank = bankOf(s)
	if i == bank or #living(s) == 1 then finish(s) return end
	s.bets[i] = nil
	if s.phase == "play" and (next(s.due) == nil or next(s.due) == bank) then s.due = {} placed(s) end
end
