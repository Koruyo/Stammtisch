-- Stammtisch – Becher: Regeln des Lügenbechers für 2 bis 8 Leute. Jeder sieht nur die eigenen Würfel, reihum wird höher angesagt oder „Lügner!" gerufen.
-- Die Würfel folgen aus der eigenen verschlossenen Zahl und dem, was der Server beim Verschließen aller gewürfelt hat. So kann sie keiner wählen,
-- und keiner sieht sie vor dem Aufdecken.
local _, ns = ...
local K = ns.RoundRules

ns.GAME_NAME.becher = "Lügenbecher"
ns.MODES.becher = { { id = "5", name = "Fünf Würfel" }, { id = "3", name = "Drei Würfel" } }

local X = { codes = 8000, cut = 10, time = 20, first = 5, show = 9, span = 30 } -- siehe Geheim.lua
K.Sealed("becher", X)
K.SHARED.becher = true
local NONE, living = K.NONE, K.Living
-- Zeichen im Chat für Ansagen, je Runde andere: (Anzahl - 1) * 6 + Zahl, 241 ist „Lügner!"
local BID, HALF, LIAR = 12000, 250, 241

-- s.val: Würfel, die einer noch hat. s.inn[i]: ist in dieser Runde dabei. s.lead: wer sie beginnt. s.bid = { c = wie viele, f = welche Zahl, i = wer }
function K.BecherDice(s, i, code)
	local h = ns.DiceSeed(table.concat({ s.id, "w", s.nr, i, code, s.cast }, ".")) % 2147483646 + 1
	local function step() h = (h * 48271 + math.floor(h / 4099)) % 2147483647 return h end
	for _ = 1, 4 do step() end
	local l = {} for k = 1, s.val[i] do l[k] = math.floor(step() / 2147483647 * 6) + 1 end
	return l
end
function K:BecherTotal() local n = 0 for i in pairs(self.inn) do n = n + self.val[i] end return n end

local function shake(s, t)
	s.bid, s.caller, s.inn, s.bids, s.broke, s.turn = nil, nil, {}, 0, nil, nil
	K.NextPlan(s, t) s:Stamp()
	s:Push("shake", nil, { nr = s.nr, lead = s.lead })
end
function X.begin(s)
	for i = 1, s.n do s.val[i] = tonumber(s.mode) end
	s.lead = s.first
	shake(s, s.t)
end
function X.text(s, t) for i = 1, s.n do t[#t + 1] = s.live[i] and s.val[i] or "-" end t[#t + 1] = s.lead end

local function lose(s, l)
	for _, i in ipairs(l) do
		s.val[i] = s.val[i] - 1
		if s.val[i] <= 0 then s.live[i], s.out[i], s.due[i] = false, "one", nil end
	end
end
-- Runde vorbei. before: wer vorher noch dabei war
local function after(s, t, lead, before)
	local l = living(s)
	if #l < 2 then s:Win(#l == 1 and l or before) return end
	s.lead = s.live[lead] and lead or s:After(lead)
	shake(s, t)
end
local function turn(s, i, t) s:Turn(i) K.Stage(s, "say", t) end
local function inside(s) return function(j) return s.inn[j] end end

-- Alle haben geschüttelt oder ihre Zeit ist um
function X.sealed(s, t)
	local before, asleep, n = living(s), {}, 0
	s.cast = s.luck
	for _, i in ipairs(before) do
		if s.plan[i] ~= NONE and (s.opt.open or s.seal[i]) then s.inn[i], n = true, n + 1 else asleep[#asleep + 1] = i K.Tired(s, i, true) end
	end
	lose(s, asleep)
	s:Push("cast", nil, { asleep = asleep })
	if n < 2 then after(s, t, s.lead, before) return end
	turn(s, s.inn[s.lead] and s.lead or s:After(s.lead, inside(s)), t)
end

function K:CanBid(i, c, f)
	local b = self.bid
	return self.phase == "play" and self.stage == "say" and self.due[i] == true and type(c) == "number" and type(f) == "number" and c % 1 == 0 and f % 1 == 0
		and f >= 1 and f <= 6 and c >= 1 and c <= self:BecherTotal() and (not b or c > b.c or c == b.c and f > b.f)
end
function K:Bid(i, c, f, t)
	if not self:CanBid(i, c, f) then return end
	self.bid, self.bids = { c = c, f = f, i = i }, self.bids + 1
	turn(self, self:After(i, inside(self)), t)
	self:Push("bid", i, { c = c, f = f })
	return true
end
function K:Liar(i, t)
	if self.phase ~= "play" or self.stage ~= "say" or not self.due[i] or not self.bid then return end
	self.caller, self.due, self.turn = i, {}, nil
	self:Push("liar", i, { bid = self.bid })
	if self.opt.open then X.resolve(self, t) else K.OpenAll(self, t) end
	return true
end

function X.resolve(s, t)
	local before, bad, dice, n, b = living(s), {}, {}, 0, s.bid
	for _, i in ipairs(before) do if s.inn[i] then
		local c = s.plan[i] or NONE
		K.Tired(s, i, c == NONE)
		if c == NONE then bad[#bad + 1] = i else
			dice[i] = K.BecherDice(s, i, c)
			for _, d in ipairs(dice[i]) do if d == b.f then n = n + 1 end end
		end
	end end
	-- Hat einer nicht aufgedeckt, lässt sich nicht nachzählen: Dann zahlt er, und sonst keiner.
	local loser = #bad == 0 and (n < b.c and b.i or s.caller) or nil
	local l = loser and { loser } or bad
	lose(s, l)
	s:Push("show", nil, { dice = dice, bid = b, caller = s.caller, count = n, loser = loser, bad = bad })
	after(s, t, l[1], before)
end
-- Wer dran ist und nichts sagt
function X.skip(s, j, t)
	local before = living(s)
	for _, i in ipairs(before) do if s.inn[i] then K.Tired(s, i, i == j) end end
	lose(s, { j })
	s:Push("skip", j)
	after(s, t, j, before)
end
-- Geht einer, der mitspielt, stimmt die Zahl der Würfel nicht mehr: neu schütteln
function X.gone(s, i) if s.inn[i] then s.inn[i], s.broke = nil, true end end
function X.left(s, t)
	if not s.broke then return end
	s:Push("void")
	after(s, t, s.lead, living(s))
end

---------------------------------------------------------------- Funk
function K:BidSign(c, f) return BID + self.nr % 2 * HALF + (c - 1) * 6 + f end
function K:LiarSign() return BID + self.nr % 2 * HALF + LIAR end
function X.sign(max) return max > BID and max <= BID + 2 * HALF end
function X.line(s, i, v, max, t)
	local q = max - BID - s.nr % 2 * HALF
	if q == LIAR then return s:Liar(i, t) end
	if q < 1 or q >= LIAR then return end
	return s:Bid(i, math.ceil(q / 6), (q - 1) % 6 + 1, t)
end
-- Gehört dieses Zeichen von Platz i in einen späteren Abschnitt als den, in dem ich bin?
function X.later(s, i, max, within)
	local p, S = s.nr % 2, K.SEALS
	local new = within(S.SEAL + (1 - p) * S.SPAN, S.SPAN) or within(S.SKIP + (1 - p) * 40, 20)
	if s.stage ~= "plan" then return new end
	-- hat er schon verschlossen, ist ein Siegel der anderen Sorte das der nächsten Runde und kein verspätetes
	return within(BID + p * HALF, HALF) or within(S.SKIP + p * 40 + 10, 30) or s.seal[i] ~= nil and new
end

---------------------------------------------------------------- Gobbos zum Üben
-- Wie wahrscheinlich zeigen von n fremden Würfeln mindestens k diese Zahl?
local function least(n, k, p)
	if k <= 0 then return 1 end
	if k > n then return 0 end
	local q, sum = (1 - p) ^ n, 0
	for j = 0, n do
		if j >= k then sum = sum + q end
		q = q * (n - j) / (j + 1) * p / (1 - p)
	end
	return math.min(1, sum)
end
-- Liefert Anzahl und Zahl oder nil für „Lügner!". dice: die eigenen Würfel, mehr weiß er nicht. hard rechnet genau und hört auf die Ansagen der anderen.
function K.BecherMove(s, i, hard, dice)
	local own, b = { 0, 0, 0, 0, 0, 0 }, s.bid
	for _, d in ipairs(dice) do own[d] = own[d] + 1 end
	local total = s:BecherTotal()
	local rest = total - #dice
	local said = {} -- wer eine Zahl ansagt, hat sie eher
	if hard then for k = #s.ev, 1, -1 do local e = s.ev[k] if e.k == "shake" then break end if e.k == "bid" and e.i ~= i then said[e.f] = math.min(0.09, (said[e.f] or 0) + 0.05) end end end
	local function true_(c, f) return least(rest, c - own[f], 1 / 6 + (said[f] or 0)) end
	local blur = hard and 0.06 or 0.45
	local best, bc, bf = -1, nil, nil
	for c = b and b.c or 1, math.min(total, (b and b.c or math.floor(total / 6)) + 2) do for f = 1, 6 do
		if not b or c > b.c or f > b.f then
			local p = true_(c, f)
			-- hoch ansagen setzt den Nächsten unter Druck, zu niedrig verrät nur etwas
			local v = p + (hard and c * 6 / total * 0.12 or 0) + math.random() * blur
			if v > best then best, bc, bf = v, c, f end
		end
	end end
	if b and (not bc or 1 - true_(b.c, b.f) + math.random() * blur > best) then return end
	return bc, bf
end
