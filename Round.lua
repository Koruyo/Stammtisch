-- Stammtisch – Round: Runden für 2 bis 5 Leute aus der eigenen Gruppe
-- Protokoll ist der Chat des Servers: Alle sehen dieselben /roll in derselben Reihenfolge, daraus rechnet jeder den Stand selbst aus.
-- Auch was kein Wurf ist, steht dort: Los = 1 bis Zahl der Spieler (Gastgeber), Halten = 1 bis 1, Gehen = 1 bis 2000,
-- Platz n rauswerfen = 1 bis 2000+n. Nachrichten braucht es nur zum Einladen und für die Züge bei Kniffel.
local _, ns = ...

---------------------------------------------------------------- Regeln. Plätze sind Zahlen, Platz 1 ist der Gastgeber.
local LEAVE = 2000
local K = { LEAVE = LEAVE }
K.__index = K
ns.RoundRules = K
ns.GAME_NAME.ein = "Einundzwanzig"
ns.MODES.ein = { { id = "1", name = "Ein Würfel" }, { id = "2", name = "Zwei Würfel" } }

-- So lange darf man nichts tun, bevor die anderen einen rauswerfen dürfen
function K.Idle(game) return game == "kniffel" and 180 or 90 end
-- live: spielt noch um den Sieg. gone: ist weggegangen. out: warum nicht mehr dabei (gone, kick, one, bust, low). due: wer jetzt handeln muss
function K.New(game, mode, n, id)
	local s = setmetatable({ game = game, mode = mode, n = n, id = id, phase = "draw", live = {}, gone = {}, out = {}, due = {}, val = {}, rolls = {}, held = {}, ev = {} }, K)
	for i = 1, n do s.live[i] = true end
	return s
end
local function push(s, k, i, t) t = t or {} t.k, t.i = k, i s.ev[#s.ev + 1] = t end
local function count(t) local n, last = 0, nil for i, v in pairs(t) do if v then n, last = n + 1, i end end return n, last end
function K:Per() return (self.game == "hoch" or self.game == "ein") and self.mode == "2" and 2 or 1 end
function K:Max() return self.game == "tod" and self.cur or 6 end
-- wie viele Würfe fehlen Platz i noch bis zum fertigen Wurf
function K:Need(i) local per = self:Per() return per - #(self.rolls[i] or {}) % per end
-- der Nächste nach i, für den ok gilt
function K:After(i, ok) for k = 1, self.n do local j = (i + k - 1) % self.n + 1 if self.live[j] and (not ok or ok(j)) then return j end end end
function K:Turn(i) self.turn, self.due = i, { [i] = true } end
function K:Win(list) self.phase, self.win, self.due, self.turn = "over", list, {}, nil push(self, "win", list[1], { list = list }) end

-- neuer Durchgang für die in heat, die anderen haben verloren
local function heat(s, who)
	s.heat, s.held = who, {}
	for i = 1, s.n do
		if who[i] then s.rolls[i], s.val[i], s.out[i] = {}, 0, nil elseif s.live[i] and s.heat then s.out[i] = s.out[i] or "low" end
	end
	if s.game == "hoch" then s.turn, s.due = nil, {} for i in pairs(who) do s.due[i] = true end
	else s:Turn(who[s.first] and s.live[s.first] and s.first or s:After(s.first, function(j) return who[j] end)) end
end
local function judge(s)
	local n, only = count(s.heat)
	if n == 0 then -- alle, die noch gewinnen konnten, sind gegangen
		local all = {} for i = 1, s.n do if s.live[i] then all[i] = true end end
		push(s, "again") heat(s, all) return
	end
	if n == 1 then s:Win({ only }) return end
	if s.game == "hoch" then if next(s.due) then return end
	else
		local open, last, ok = 0, nil, 0
		for i in pairs(s.heat) do if not s.held[i] then open, last = open + 1, i elseif s.val[i] <= 21 then ok = ok + 1 end end
		if open == 1 and ok == 0 then s:Win({ last }) return end
		if open > 0 then
			if not s.due[s.turn] or s.held[s.turn] or not s.heat[s.turn] then s:Turn(s:After(s.turn, function(j) return s.heat[j] and not s.held[j] end)) end
			return
		end
	end
	local best, list, who = -1, {}, {}
	for i = 1, s.n do
		local v = s.heat[i] and (s.game == "hoch" or s.val[i] <= 21) and s.val[i]
		if v and v > best then best, list, who = v, { i }, { [i] = true } elseif v and v == best then list[#list + 1] = i who[i] = true end
	end
	if #list == 1 then s:Win(list) return end
	push(s, "tie", nil, { list = list, bust = #list == 0 or nil })
	heat(s, #list > 0 and who or s.heat)
end

local BEGIN = {}
local function all(s) local t = {} for i = 1, s.n do if s.live[i] then t[i] = true end end return t end
function BEGIN.hoch(s) heat(s, all(s)) end
function BEGIN.ein(s) heat(s, all(s)) end
function BEGIN.tod(s) s.cur = tonumber(s.mode) s:Turn(s.first) end
function BEGIN.kniffel(s)
	s.moves, s.seed, s.rounds, s.card, s.upper, s.filled = 0, ns.DiceSeed(s.id), s.mode == "k" and 7 or 13, {}, {}, {}
	for i = 1, s.n do s.card[i], s.upper[i], s.filled[i], s.val[i] = {}, 0, 0, 0 end
	s:Turn(s.first)
end

function K:Gone(i, why)
	self.live[i], self.gone[i], self.out[i], self.due[i] = false, true, why, nil
	push(self, why, i)
	local n, only = count(self.live)
	if n == 1 then self:Win({ only }) return end
	if self.phase ~= "play" then return end
	if self.heat then self.heat[i] = nil judge(self)
	elseif self.game == "kniffel" then self:Next()
	elseif self.turn == i then self:Turn(self:After(i)) end
end

local ROLL = {}
function ROLL.hoch(s, i)
	if s:Need(i) ~= s:Per() then return end
	s.due[i] = nil judge(s)
end
function ROLL.ein(s, i)
	if s:Need(i) ~= s:Per() or s.val[i] < 21 then return end
	s.held[i] = true
	if s.val[i] > 21 then s.out[i] = "bust" push(s, "bust", i) else push(s, "hold", i) end
	judge(s)
end
function ROLL.tod(s, i, v)
	s.val[i], s.cur = v, v
	if v > 1 then s:Turn(s:After(i)) return end
	s.live[i], s.out[i], s.cur = false, "one", tonumber(s.mode)
	push(s, "dead", i)
	local n, only = count(s.live)
	if n == 1 then s:Win({ only }) else s:Turn(s:After(i)) end
end

-- Eine Zeile aus dem Chat: Platz i hat v von 1 bis max. t ist die Uhrzeit dazu. Liefert true, wenn sie etwas bedeutet hat.
function K:Entry(i, v, max, t)
	if self.phase == "over" or not i then return end
	self.t = self.t or t
	if max > LEAVE then
		local j = max - LEAVE
		if j == i or self.gone[i] or not self.due[j] or t - self.t < K.Idle(self.game) - 10 then return end -- die Uhren laufen nicht ganz gleich
		self.t = t self:Gone(j, "kick") return true
	end
	if max == LEAVE then
		if self.gone[i] then return end
		if self.live[i] then self.t = t self:Gone(i, "gone") else self.gone[i] = true end
		return true
	end
	if self.phase == "draw" then
		if i ~= 1 or max ~= self.n then return end
		self.phase, self.t = "play", t
		self.first = self.live[v] and v or self:After(v)
		push(self, "draw", self.first)
		BEGIN[self.game](self)
		return true
	end
	if not self.due[i] or self.game == "kniffel" then return end
	if max == 1 and self.game == "ein" then
		if #self.rolls[i] == 0 or self:Need(i) ~= self:Per() then return end
		self.t, self.held[i] = t, true push(self, "hold", i) judge(self)
		return true
	end
	if max ~= self:Max() then return end
	self.t = t
	local l = self.rolls[i] or {} self.rolls[i] = l
	l[#l + 1] = v
	if self.game ~= "tod" then self.val[i] = (self.val[i] or 0) + v end
	push(self, "roll", i, { v = v, max = max, nr = #l, sum = self.val[i], full = self:Need(i) == self:Per() })
	ROLL[self.game](self, i, v)
	return true
end

---------------- Kniffel: Der Zug kommt als Nachricht, die Würfel stehen durch die Partie fest
function K:Next()
	local open = function(j) return self.filled[j] < self.rounds end
	if self.turn and self.due[self.turn] and self.live[self.turn] and open(self.turn) and not self.moved then return end
	self.moved = nil
	local j = self:After(self.turn, open)
	if j then self:Turn(j) return end
	local best, list = -1, {}
	for i = 1, self.n do if self.live[i] then if self.val[i] > best then best, list = self.val[i], { i } elseif self.val[i] == best then list[#list + 1] = i end end end
	self:Win(list)
end
function K:Move(i, mv, t)
	if self.phase ~= "play" or self.game ~= "kniffel" or not self.due[i] then return end
	local cat, holds = ns.DiceMove(mv)
	if not cat or cat < 1 or cat > 13 or self.card[i][cat] then return end
	self.moves, self.t = self.moves + 1, t
	local d = ns.Dice(self, self.moves, holds)
	local p = ns.DicePoints(d, cat)
	self.card[i][cat], self.filled[i] = p, self.filled[i] + 1
	local bonus
	if cat <= 6 then
		local old = self.upper[i]
		self.upper[i] = old + p
		bonus = old < 63 and old + p >= 63 or nil
	end
	self.val[i] = self.val[i] + p + (bonus and 35 or 0)
	push(self, "move", i, { dice = d, cat = cat, pts = p, bonus = bonus })
	self.moved = true self:Next()
	return true
end
-- Kopie des Standes für die Anzeige, die den Ereignissen hinterherläuft
local FLAT = { "phase", "turn", "cur", "moves", "first" }
function K:Snap()
	local o = {}
	for _, k in ipairs(FLAT) do o[k] = self[k] end
	for _, k in ipairs({ "live", "gone", "out", "due", "val", "held", "win", "heat" }) do if self[k] then local t = {} for a, b in pairs(self[k]) do t[a] = b end o[k] = t end end
	return o
end
