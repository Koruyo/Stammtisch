-- Stammtisch – Round3: Regeln von Gobbo-Rennen (2 bis 20 Leute) und Blackjack (2 bis 7)
-- Ein Wurf des Servers von 1 bis 50000 startet ein Rennen oder gibt Karten. Daraus rechnet jeder dasselbe aus.
local _, ns = ...
local K = ns.RoundRules
local AT, FATE, CARDS = K.AT, K.LAVA, 52
K.CARDS = CARDS

ns.GAME_NAME.rennen, ns.GAME_NAME.black = "Gobbo-Rennen", "Blackjack"
ns.MODES.rennen = { { id = "1", name = "Ein Rennen" }, { id = "3", name = "Pokal, 3 Rennen" } }
ns.MODES.black = { { id = "3", name = "3 Hände" }, { id = "5", name = "5 Hände" }, { id = "10", name = "10 Hände" } }

local M, living = K.MORE, K.Living
-- Zufall aus der Zahl des Servers: next(n) liefert 1 bis n
local function dice(s, what, v)
	local h = (ns.DiceSeed(table.concat({ s.id, what, s.nr }, ".")) * 50021 + v * 104729) % 2147483646 + 1
	local function step() h = (h * 48271 + math.floor(h / 4099)) % 2147483647 return h end -- der zweite Teil bricht das Muster, sonst fehlten einzelne Reihenfolgen
	for _ = 1, 4 do step() end
	return function(n) return math.floor(step() / 2147483647 * n) + 1 end
end

---------------------------------------------------------------- Gobbo-Rennen
-- pick[i]: auf diesen Gobbo setzt Platz i. wait: alle haben gewählt, jetzt fehlt der Wurf. val[i]: Punkte
local RUNNERS, POINTS = 6, { 10, 6, 4, 3, 2, 1 }
K.RUNNERS, K.POINTS = RUNNERS, POINTS
local N = { idle = 40 }
M.rennen = N
local function choose(s)
	s.nr, s.pick, s.wait, s.due = s.nr + 1, {}, nil, {}
	for _, i in ipairs(living(s)) do s.due[i] = true end
	s:Push("choose", nil, { nr = s.nr })
end
local function chosen(s) if not next(s.due) then s.wait = "start" end end
-- Zeichen für Gobbo g, jedes zweite Rennen andere Zahlen
function K:Runner(g) return AT + (self.nr % 2 == 0 and RUNNERS or 0) + g end
function N.begin(s) s.nr = 0 for i = 1, s.n do s.val[i] = 0 end choose(s) end
function N.entry(s, i, v, max, t)
	if max == FATE then
		if not s.wait or s.gone[i] then return end
		local roll, order, pts = dice(s, "r", v), {}, {}
		s.t, s.wait = t, nil
		for g = 1, RUNNERS do order[g] = g end
		for p = RUNNERS, 2, -1 do local q = roll(p) order[p], order[q] = order[q], order[p] end
		for p, g in ipairs(order) do for j, w in pairs(s.pick) do if w == g then pts[j] = POINTS[p] s.val[j] = s.val[j] + POINTS[p] end end end
		s:Push("race", nil, { nr = s.nr, order = order, pick = s.pick, pts = pts, seed = roll(1000000) })
		if s.nr < tonumber(s.mode) then choose(s) return true end
		local best, list = -1, {}
		for _, j in ipairs(living(s)) do if s.val[j] > best then best, list = s.val[j], { j } elseif s.val[j] == best then list[#list + 1] = j end end
		s:Win(list)
		return true
	end
	local g = max - s:Runner(0)
	if not s.due[i] or g < 1 or g > RUNNERS then return end
	s.t, s.pick[i], s.due[i] = t, g, nil
	s:Push("pick", i)
	chosen(s)
	return true
end
function N.gone(s, i)
	if K.Last(s) or s.phase ~= "play" then return end
	s.pick[i] = nil
	chosen(s)
end

---------------------------------------------------------------- Blackjack
-- hand[i], dealer: Karten von 1 bis 52, wird nie verändert, nur ersetzt. bet[i]: 1 oder 2 Einsätze. net zählt in halben Einsätzen.
-- stage: "deal" die Bank gibt, "act" alle spielen, "draw" die Bank zieht
local B = { idle = 60, unit = 2 }
M.black = B
K.BANKMIN = { roulette = 1, black = 9 } -- so viele Einsätze muss die Bank mindestens decken: sechs Leute mal anderthalb
function K.Card(c) return (c - 1) % 13 + 1, math.floor((c - 1) / 13) + 1 end -- Wert (1 = Ass, 11 bis 13 = Bube, Dame, König) und Farbe
function K.Points(l)
	local n, ace = 0, false
	for _, c in ipairs(l) do local v = K.Card(c) n = n + math.min(v, 10) ace = ace or v == 1 end
	if ace and n <= 11 then return n + 10, true end
	return n, false
end
local P = K.Points
local function natural(l) return #l == 2 and P(l) == 21 end
K.Natural = natural
local function worst(l, bet) return P(l) > 21 and -2 * bet or natural(l) and 3 or 2 * bet end
-- was eine Hand gegen die Bank bringt, in halben Einsätzen
function K.Won(l, bet, d)
	local a, b = P(l), P(d)
	if a > 21 then return -2 * bet end
	if natural(l) then return natural(d) and 0 or 3 end
	if natural(d) then return -2 * bet end
	if b > 21 or a > b then return 2 * bet end
	return a == b and 0 or -2 * bet
end
function K:Sign(k, i) return AT + self.nr % 2 * 44 + 2 * #self.hand[i] - 2 + k end -- 1 = halten, 2 = verdoppeln. Auch hier zählt mit, wie viele Karten es sind
-- Jede Karte hat ihre eigene Zahl: Hand, wievielte Karte, verdoppelt. Eine doppelte oder fehlende Zeile im Chat fällt so auf. Karte = Rest durch 52
function K:Sheet(i, twice) return CARDS * (200 + self.nr % 2 * 50 + 2 * #self.hand[i] + ((twice or self.bet[i] == 2) and 1 or 0)) end
-- Die Bank gibt oder zieht. In der Zahl steckt der ganze Tisch: Wer etwas anderes vor sich hat, bleibt hier stehen, statt falsch weiterzurechnen.
function K:Give()
	local t = { self.id, self.nr, self.stage, self.dealt or 0, table.concat(self.net, ",") }
	for i = 1, self.n do local l = self.hand[i] t[#t + 1] = l and self.bet[i] .. ":" .. table.concat(l, ",") or "-" end
	return FATE + 1 + 2 * (ns.DiceSeed(table.concat(t, ".")) % 20000) + (self.stage == "draw" and 1 or 0)
end
-- So viel hat Platz i am Ende mindestens, auch wenn ihm ab jetzt alles misslingt und er nichts mehr tut. Beim Blackjack kommt eine Hand dazu, und zwar
-- verdoppelt: Würfelt er nach dem Neuladen von Hand genau dieses Zeichen, zählt es bei den anderen.
function K:Low(i)
	if self.game == "black" then
		if i ~= K.Bank(self) then return self.net[i] - (self.hand[i] and (self.due[i] and 4 or 2 * self.bet[i]) or 0) - 4 end
		local n = self.net[i] for _, l in pairs(self.hand) do n = n - (P(l) > 21 and 0 or 4) end
		return n
	end
	if self.game == "roulette" and i ~= K.Bank(self) then return self.net[i] - 2 end
end
local function lost(s) local n = -s.net[K.Bank(s)] for i, l in pairs(s.hand) do n = n + worst(l, s.bet[i]) end return n end
function K:CanDouble(i)
	local l = self.stage == "act" and self.due[i] and self.hand[i]
	return l and #l == 2 and self.bet[i] == 1 and not (self.opt.cap and lost(self) + 2 > self.opt.cap * 2) or false
end
local function pay(s, won)
	local bank = K.Bank(s)
	for i, v in pairs(won) do s.net[i], s.net[bank] = s.net[i] + v, s.net[bank] - v end
	for i = 1, s.n do s.val[i] = s.net[i] end
end
local function nextHand(s)
	local n = 0 for _, i in ipairs(living(s)) do if i ~= K.Bank(s) then n = n + 1 end end
	if s.nr >= tonumber(s.mode) then K.Close(s) return end
	if s.opt.cap and 3 * n - s.net[K.Bank(s)] > s.opt.cap * 2 then s:Push("broke", K.Bank(s)) K.Close(s) return end
	s.nr, s.hand, s.bet, s.dealer, s.stage = s.nr + 1, {}, {}, {}, "deal"
	s:Turn(K.Bank(s))
	s:Push("hand", nil, { nr = s.nr })
end
local function score(s, how)
	local won, d = {}, s.dealer
	for i, l in pairs(s.hand) do won[i] = how(l, s.bet[i], d) end
	pay(s, won)
	s.due, s.turn, s.stage = {}, nil, "paid"
	s:Push("pay", K.Bank(s), { won = won, dealer = d, hand = s.hand })
	s.hand = {}
end
-- Sind alle fertig, zieht die Bank. Sind alle über 21, ist die Hand vorbei.
local function acted(s)
	if s.stage ~= "act" or next(s.due) then return end
	for _, l in pairs(s.hand) do if P(l) <= 21 then s.stage = "draw" s:Turn(K.Bank(s)) return end end
	score(s, K.Won) nextHand(s)
end
function B.begin(s) K.Nets(s) nextHand(s) end
function B.entry(s, i, v, max, t)
	if not s.due[i] then return end
	if i == K.Bank(s) then
		if max ~= s:Give() then return end
		s.t, s.dealt = t, v
		if s.stage == "deal" then
			local card = dice(s, "g", v)
			s.stage, s.due, s.turn = "act", {}, nil
			for _, j in ipairs(living(s)) do if j ~= i then s.hand[j], s.bet[j] = { card(CARDS), card(CARDS) }, 1 s.due[j] = not natural(s.hand[j]) or nil end end
			s.dealer = { card(CARDS) }
			s:Push("deal", i)
			acted(s)
			return true
		end
		local card, d = dice(s, "z", v), { s.dealer[1] }
		while P(d) < 17 do d[#d + 1] = card(CARDS) end
		s.dealer = d
		s:Push("bank", i, { dealer = d })
		score(s, K.Won) nextHand(s)
		return true
	end
	local l = s.hand[i]
	if max == s:Sign(1, i) and s.bet[i] == 1 then
		s.t, s.due[i] = t, nil
		s:Push("stay", i)
	elseif max == s:Sign(2, i) then
		if #l ~= 2 or s.bet[i] == 2 then return end
		if not s:CanDouble(i) then s:Push("full", i) return true end
		s.t, s.bet[i] = t, 2
		s:Push("double", i)
		return true
	elseif max == s:Sheet(i) then
		v = (v - 1) % CARDS + 1
		local new = {} for k, c in ipairs(l) do new[k] = c end new[#new + 1] = v
		s.t, s.hand[i] = t, new
		local p = P(new)
		if p >= 21 or s.bet[i] == 2 then s.due[i] = nil end
		s:Push("card", i, { card = v, sum = p })
	else return end
	acted(s)
	return true
end
-- Wer mitten in einer Hand geht, verliert ihren Einsatz. Geht die Bank, zahlt sie jede Hand, die noch im Spiel ist.
function B.gone(s, i)
	K.Nets(s)
	if s.phase ~= "play" then if K.Last(s) or i == K.Bank(s) then K.Close(s) end return end
	if i == K.Bank(s) then
		if next(s.hand) then score(s, worst) end
		K.Close(s)
		return
	end
	if s.hand[i] then pay(s, { [i] = -2 * s.bet[i] }) s.hand[i] = nil end
	if #living(s) == 1 then K.Close(s) return end
	if s.stage == "draw" then -- vielleicht war es die letzte Hand, die noch zählt
		s.stage, s.due, s.turn = "act", {}, nil
	end
	acted(s)
end
