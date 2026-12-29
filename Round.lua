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
K.MORE = {} -- [Spiel] = { begin, entry, gone, idle }, siehe Round2.lua
function K.Idle(game) return K.MORE[game] and K.MORE[game].idle or game == "kniffel" and 180 or 90 end
-- live: spielt noch um den Sieg. gone: ist weggegangen. away: nicht mehr in der Gruppe (setzt das Netz weiter unten). out: warum nicht mehr dabei (gone, kick, one, bust, low). due: wer jetzt handeln muss
-- opt: Grenze und Platz der Bank beim Roulette
function K.New(game, mode, n, id, opt)
	local s = setmetatable({ opt = opt or {}, game = game, mode = mode, n = n, id = id, phase = "draw", live = {}, gone = {}, away = {}, out = {}, due = {}, val = {}, rolls = {}, held = {}, ev = {} }, K)
	for i = 1, n do s.live[i] = true end
	return s
end
-- Ereignis für die Anzeige, dazu der Stand in diesem Moment
local function push(s, k, i, t) t = t or {} t.k, t.i, t.snap = k, i, s:Snap() s.ev[#s.ev + 1] = t end
K.Push = push
local function count(t) local n, last = 0, nil for i, v in pairs(t) do if v then n, last = n + 1, i end end return n, last end
function K:Per() return (self.game == "hoch" or self.game == "ein") and self.mode == "2" and 2 or 1 end
function K:Max() return self.game == "tod" and self.cur or 6 end
-- wie viele Würfe fehlen Platz i noch bis zum fertigen Wurf
function K:Need(i) local per = self:Per() return per - #(self.rolls[i] or {}) % per end
-- der Nächste nach i, für den ok gilt. dir = -1: der davor
function K:After(i, ok, dir) for k = 1, self.n do local j = (i + k * (dir or 1) - 1) % self.n + 1 if self.live[j] and (not ok or ok(j)) then return j end end end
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
	local X = K.MORE[self.game]
	if X then X.gone(self, i) return end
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
	if max > LEAVE and max <= LEAVE + self.n then
		local j = max - LEAVE
		if j == i or self.gone[i] or not self.live[j] then return end
		if not self.away[j] and (not self.due[j] or t - self.t < K.Idle(self.game) - (self.game == "kniffel" and 60 or 10)) then return end -- die Uhren laufen nicht ganz gleich, beim Kniffel kommen die Züge als Nachricht noch später an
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
		local X = K.MORE[self.game]
		if X then X.begin(self) else BEGIN[self.game](self) end
		return true
	end
	if K.MORE[self.game] then return K.MORE[self.game].entry(self, i, v, max, t) end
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
local FLAT = { "phase", "turn", "cur", "moves", "first", "nr", "wait" }
function K:Snap()
	local o = {}
	for _, k in ipairs(FLAT) do o[k] = self[k] end
	for _, k in ipairs({ "live", "gone", "out", "due", "val", "held", "win", "heat", "floor", "pick", "bets", "net" }) do if self[k] then local t = {} for a, b in pairs(self[k]) do t[a] = b end o[k] = t end end
	return o
end

-- Ergebnis zum Weitersagen: Platz des Siegers, beim Roulette die Stände aller, etwa "n-3.1.2"
function K:Result() if self.net then return "n" .. table.concat(self.net, ".") end return self.win and self.win[1] end

---------------------------------------------------------------- Ablauf: einladen, mitmachen, starten
-- ns.round = { id, game, mode, stake, seats = { { name, class } }, me = mein Platz, state, S = Stand nach den Regeln, at = Stelle im Protokoll }
-- state: "join" wartet auf die Zusage, "lobby", "start" alle bestätigen, "play", "over". Platz 1 ist der Gastgeber.
local MAX, READY = { kniffel = 4 }, 3000
ns.ROUNDS = { "hoch", "tod", "ein", "kniffel" }
local PLAYS = { hoch = true, tod = true, ein = true, kniffel = true }
local ONE = "Mit /roll geht nur eine Partie auf einmal."
local settle -- Ergebnis buchen, steht weiter unten

local function note(t) ns.Fire("NOTICE", t) end
local function fire() ns.Fire("ROUND", ns.round) end
local function full(game) return MAX[game] or 5 end
ns.RoundMax = full
local function seatOf(r, name) for i, s in ipairs(r.seats) do if s.name == name then return i end end end
local function classOf(name) local p, m = ns.players[name], ns.roster[name] return p and p.class ~= "?" and p.class or m and m.class end
local function others(r, fn) if not r.bots then for i, s in ipairs(r.seats) do if i ~= r.me then fn(s.name, i) end end end end
function ns.RoundLive() local r = ns.round return r ~= nil and r.state ~= "over" end
-- Eine Runde mit anderen verträgt sich nicht mit einer Partie mit /roll, sonst zählte ein Wurf doppelt
function ns.RoundRolls() return ns.RoundLive() and not ns.round.bots end
function ns.RoundMine() local r = ns.round return r and r.state == "play" and r.S.due[r.me] or false end

local function names(r) local t = {} for i = 2, #r.seats do t[#t + 1] = r.seats[i].name end return table.concat(t, ",") end
local function seated(host, list)
	local t = { { name = host, class = classOf(host) } }
	for _, n in ipairs(ns.Split(list or "", ",")) do if #n > 1 and #t < 5 then t[#t + 1] = { name = n, class = classOf(n) } end end
	return t
end
-- „bereit" im Chat: eine Zahl, die nur für diesen Startversuch gilt
-- und nur, wenn alle dasselbe Spiel, denselben Einsatz und dieselbe Sitzordnung vor sich haben
local function ready(r) return READY + 1 + ns.DiceSeed(table.concat({ r.id, r.try, r.game, r.mode, r.stake or 0, names(r) }, ".")) % 6000 end
local floor = 0 -- bis zu dieser Stelle im Protokoll gehört alles zu meiner letzten Runde
local used = {} -- Kennungen, mit denen schon eine Runde lief
-- Wer dazukommt, bekommt die Liste sofort, alle anderen gesammelt: WoW lässt nur etwa eine Nachricht je Sekunde durch
local function tellSeats(r, new)
	if new then ns.Tell(new, "QS", r.id, names(r)) end
	local mark = {}
	r.telling = mark
	C_Timer.After(1, function()
		if ns.round == r and r.telling == mark and r.state == "lobby" then others(r, function(n) if n ~= new then ns.Tell(n, "QS", r.id, names(r)) end end) end
	end)
end
local function drop(text) ns.round = nil if text then note(text) end fire() end

local function valid(game, mode) for _, m in ipairs(PLAYS[game] and ns.MODES[game] or {}) do if m.id == mode then return true end end end
function ns.RoundOpen(game, mode, stake)
	if not valid(game, mode) then return end
	if ns.RoundLive() then note("Du bist schon in einer Runde.") return end
	if not IsInGroup() then note("Dafür müsst ihr in einer Gruppe sein.") return end
	if ns.Rolling() then note(ONE) return end
	if ns.CommLocked() then note("WoW sperrt gerade Nachrichten. Versuch es nach dem Kampf.") return end
	if stake then
		stake = ns.ParseStake(stake)
		if not stake or game == "kniffel" then note("Das geht nicht um Gold.") return end
		if not ns.db.opts.goldOn then note("Goldspiele sind bei dir ausgeschaltet.") return end
		if not ns.CanPay(stake) then note("So viel Gold hast du nicht dabei.") return end
	end
	local r = { id = ns.NewId(), game = game, mode = mode, stake = stake, state = "lobby", me = 1, asked = {}, try = 0, seats = { { name = ns.me, class = ns.myClass } } }
	ns.round = r
	if not ns.RoundAsk() then ns.round = nil return end
	ns.StopRolls()
	fire()
	return true
end
-- alle in der Gruppe fragen, die es können und noch nicht dabei sind
function ns.RoundAsk()
	local r = ns.round
	if not r or r.me ~= 1 or r.state ~= "lobby" or r.bots then return end
	local n = 0
	for _, p in ipairs(ns.OnlinePlayers()) do
		if ns.Supports(p.name) and not ns.IsTest(p.name) and ns.CanTalk(p.name) and ns.Roll.Together(p.name) and not seatOf(r, p.name) then
			n = n + 1
			local mark = {}
			r.asked[p.name] = mark
			C_Timer.After(ns.INVITE_TIME, function() if ns.round == r and r.asked and r.asked[p.name] == mark then r.asked[p.name] = nil note(ns.Short(p.name) .. " hat nicht geantwortet.") fire() end end)
			ns.Forgive(p.name)
			ns.Tell(p.name, "QI", r.id, r.game, r.mode, ns.StakeOut(r.stake))
		end
	end
	if n == 0 then note(#r.seats > 1 and "Es ist niemand mehr da, den du fragen kannst." or "Niemand in deiner Gruppe hat Stammtisch 1.1 und ist in deiner Gilde oder Freundesliste.") return end
	return n
end
-- kommt aus ns.Accept, der Einsatz ist dann schon bestätigt
-- Ich warte noch allein in meiner eigenen Runde
local function lonely() local r = ns.round return r and not r.bots and r.me == 1 and r.state == "lobby" and #r.seats == 1 and r or nil end
function ns.RoundJoin(i)
	if lonely() then ns.RoundLeave() end
	if ns.RoundLive() then note("Du bist schon in einer Runde.") return end
	if ns.Rolling() then note(ONE) return end
	if i.stake and not ns.CanPay(i.stake) then note("So viel Gold hast du nicht dabei.") return end
	if not ns.Roll.Together(i.from) then note("Dafür müsst ihr in derselben Gruppe sein.") return end
	ns.StopRolls()
	ns.DropInvite(i.id)
	ns.Forgive(i.from)
	local r = { id = i.id, game = i.game, mode = i.mode, stake = i.stake, state = "join", me = 2, seats = { { name = i.from, class = i.class }, { name = ns.me, class = ns.myClass } } }
	ns.round = r
	ns.Tell(i.from, "QJ", r.id)
	C_Timer.After(30, function() if ns.round == r and r.state == "join" then ns.Tell(i.from, "QL", r.id) drop(ns.Short(i.from) .. " antwortet nicht.") end end)
	fire()
	return true
end

local function back(r, text) r.state = "lobby" if text then note(text) end fire() end
function ns.RoundStart()
	local r = ns.round
	if not r or r.me ~= 1 or r.state ~= "lobby" then return end
	if #r.seats < 2 then note("Es braucht mindestens zwei Spieler.") return end
	if ns.CommLocked() then note("WoW sperrt gerade Nachrichten. Versuch es nach dem Kampf.") return end
	if r.stake and not ns.CanPay(r.stake) then note("So viel Gold hast du nicht dabei.") return end
	r.try, r.state, r.drawn = r.try + 1, "start", nil
	local try = r.try
	for name in pairs(r.asked) do if not seatOf(r, name) then ns.Tell(name, "QX", r.id, "run") end end
	r.asked = {}
	others(r, function(n) ns.Tell(n, "QR", r.id, try, names(r)) end)
	C_Timer.After(30, function() -- zu fünft um Gold stauen sich die Nachrichten, wenn gerade erst eine Runde zu Ende ging
		if ns.round ~= r or r.state ~= "start" or r.try ~= try or r.drawn then return end
		local l = {}
		for i = #r.seats, 2, -1 do if not (r.marks and r.marks[i]) then l[#l + 1] = ns.Short(r.seats[i].name) ns.Tell(r.seats[i].name, "QX", r.id, "late") table.remove(r.seats, i) end end
		tellSeats(r)
		back(r, #l > 0 and table.concat(l, ", ") .. (#l == 1 and " hat" or " haben") .. " nicht bestätigt." or "Der Start hat nicht geklappt. Versuch es noch einmal.")
	end)
	fire()
	return true
end

---------------------------------------------------------------- Spielen
local function begin(r, v, t)
	r.state, r.asked = "play", nil
	used[r.id] = true
	r.S = K.New(r.game, r.mode, #r.seats, r.id)
	if r.stake and not r.bots then
		local l = {} for i, s in ipairs(r.seats) do l[i] = s.name end
		ns.Mine().rounds[r.id] = { game = r.game, stake = r.stake, seats = l, me = r.me, t = ns.Now() }
	end
	r.S:Entry(1, v, #r.seats, t)
	ns.Fire("ROUNDSTART", r)
end
local function over(r)
	if r.S.phase ~= "over" or r.state == "over" then return end
	r.state = "over"
	if not r.bots then floor = r.at end
	settle(r)
end
-- Los geht es für alle an derselben Stelle: Haben alle ihr „bereit" im Chat, zählt der nächste Wurf des Gastgebers als Los. Was er
-- vorher gewürfelt hat, zählt für niemanden.
local function starting(r)
	local code, have, n = ready(r), {}, #r.seats
	local left = n - 1
	for k, e in ipairs(ns.Roll.log) do
		local i = k > floor and GetTime() - e.t < 60 and seatOf(r, e.who) -- Älteres gehört zu früheren Runden
		if not i then
		elseif left > 0 then
			if i and i > 1 and e.max == code and not have[i] then have[i] = true left = left - 1 end
		elseif i == 1 and e.max == n then
			r.at = k
			begin(r, e.v, e.t)
			return
		end
	end
	r.marks = have
	if left == 0 and r.me == 1 and not r.drawn then
		r.drawn = true
		pcall(RandomRoll, 1, n)
		C_Timer.After(6, function() if ns.round == r and r.state == "start" then r.drawn = nil starting(r) end end)
	end
end
local function pump()
	local r = ns.round
	if not r or r.bots then return end
	if r.state == "start" then starting(r) end
	if r.state ~= "play" then return end
	while r.at < #ns.Roll.log do
		r.at = r.at + 1
		local e = ns.Roll.log[r.at]
		if e.who == ns.me then r.asked = nil end
		r.S:Entry(seatOf(r, e.who), e.v, e.max, e.t)
	end
	over(r)
	fire()
end
ns.On("ROLLSEEN", pump)

-- den Server würfeln lassen, bei gespielten Mitspielern den eigenen Rechner
local function ask(r, max, n)
	if r.asked then return end
	local a = {} r.asked = a
	for _ = 1, n or 1 do
		if r.bots then C_Timer.After(0.1, function() if ns.round == r and r.state == "play" then r.asked = nil r.S:Entry(r.me, math.random(max), max, GetTime()) over(r) fire() end end)
		else pcall(RandomRoll, 1, max) end
	end
	C_Timer.After(5, function() if r.asked == a and ns.round == r then r.asked = nil note("WoW hat deinen Wurf nicht gemeldet. Versuch es noch einmal.") fire() end end)
	return true
end
-- Im Bosskampf kann WoW den Chat verstecken, dann sähe nicht jeder denselben Wurf
local function locked(r) if not r.bots and ns.CommLocked() then note("Im Bosskampf geht das nicht.") return true end end
function ns.RoundThrow()
	local r = ns.round
	if not ns.RoundMine() or r.game == "kniffel" or locked(r) then return end
	return ask(r, r.S:Max(), r.S:Need(r.me))
end
function ns.RoundCanHold() local r = ns.round return ns.RoundMine() and r.game == "ein" and #r.S.rolls[r.me] > 0 and r.S:Need(r.me) == r.S:Per() end
function ns.RoundHold() if ns.RoundCanHold() and not locked(ns.round) then return ask(ns.round, 1) end end
-- Wie lange noch, bis Platz i rausgeworfen werden darf? nil, wenn er gar nicht dran ist
function ns.RoundIdle(i)
	local r = ns.round
	if not r or r.state ~= "play" or r.bots or i == r.me or not r.S.due[i] or r.S.gone[r.me] then return end
	return math.max(0, K.Idle(r.game) - (GetTime() - r.S.t))
end
function ns.RoundKick(i)
	local left = ns.RoundIdle(i)
	if not left then return end
	if left > 0 then note(ns.Short(ns.round.seats[i].name) .. " hat noch " .. math.ceil(left) .. " Sekunden.") return end
	if ns.CommLocked() then note("Im Bosskampf geht das nicht.") return end
	pcall(RandomRoll, 1, LEAVE + i)
	return true
end
-- Kniffel: jeder Zug hat eine Nummer, fehlt davor noch einer, wartet er
local function moves(r)
	while r.S.phase == "play" do
		local b = r.moves and r.moves[r.S.moves + 1]
		if not b then break end
		r.moves[r.S.moves + 1] = nil
		if not r.S:Move(b.i, b.mv, GetTime()) then ns.round = nil others(r, function(n) ns.Tell(n, "QL", r.id) end) note("Eure Stände passen nicht mehr zusammen. Die Runde ist für dich beendet.") break end
	end
	over(r)
	fire()
end
function ns.RoundMove(mv)
	local r = ns.round
	if not ns.RoundMine() or not r.S:Move(r.me, mv, GetTime()) then return end
	others(r, function(n) ns.Tell(n, "QM", r.id, r.S.moves, mv) end)
	moves(r)
	return true
end

function ns.RoundLeave()
	local r = ns.round
	if not r then return end
	if r.state == "over" then ns.RoundClose() return end
	ns.round = nil
	if not r.bots then
		if r.state == "play" then
			local e = ns.Mine().rounds[r.id]
			if e then e.left = true end
			floor = #ns.Roll.log
			-- Beim Kniffel reist der letzte Zug als Nachricht und kommt nach dem Chat an: erst abwarten, bis ihn alle haben
			local function bye(n)
				if n > 0 and r.game == "kniffel" then for i, s in ipairs(r.seats) do if i ~= r.me and ns.Sending(s.name) then C_Timer.After(0.5, function() bye(n - 1) end) return end end end
				pcall(RandomRoll, 1, LEAVE)
			end
			bye(20)
		elseif r.me == 1 then
			others(r, function(n) ns.Tell(n, "QX", r.id, "end") end)
			for n in pairs(r.asked or {}) do if not seatOf(r, n) then ns.Tell(n, "QX", r.id, "end") end end
		else ns.Tell(r.seats[1].name, "QL", r.id) end
	end
	fire()
end
function ns.RoundClose() if ns.round and ns.round.state == "over" then ns.round = nil fire() end end

---------------------------------------------------------------- Buchen
-- Jeder bucht nur, was zwischen ihm und dem Sieger liegt. e: { game, stake, seats, me, win }
local function pair(id, e, i, win)
	local name = e.seats[i]
	local v = (win == e.me and 1 or -1) * e.stake * 100
	ns.Deckel.Game(name, id, e.game, v, classOf(name))
	if ns.Probe2.on and name == ns.Probe2.NAME then ns.Probe2.Owe(v) end
end
local function book(id, e, win)
	if e.win then return end
	e.win = win
	for i in ipairs(e.seats) do if i ~= e.me and (i == win or win == e.me) then pair(id, e, i, win) end end
end
local knows = {} -- [Kennung][Platz]: hat mir das Ergebnis schon selbst gemeldet
settle = function(r)
	if not r.stake then return end
	if r.bots then
		local l = {} for i, s in ipairs(r.seats) do l[i] = s.name end
		book(r.id, { game = r.game, stake = r.stake, seats = l, me = r.me }, r.S.win[1])
		return
	end
	local e = ns.Mine().rounds[r.id]
	if not e then return end
	book(r.id, e, r.S.win[1])
	-- Wer weg ist, erfährt es gleich. Die anderen haben es wohl selbst gesehen: Sie bekommen es nacheinander und nur, wenn sie sich nicht
	-- schon gemeldet haben. Sonst stauen sich zu fünft die Nachrichten, wenn gleich die nächste Runde kommt.
	local function tell(gone) for i, s in ipairs(r.seats) do if i ~= r.me and (r.S.gone[i] or r.S.away[i] or false) == gone and not (knows[r.id] and knows[r.id][i]) then ns.Tell(s.name, "QE", r.id, e.win) end end end
	tell(true)
	C_Timer.After(1 + 4 * r.me, function() tell(false) end)
end

-- Wer das Ende nicht gesehen hat, fragt die anderen. votes[Kennung][Platz] = Sieger, running: bis wann es bei einem anderen noch läuft
local votes, running, since = {}, {}, {}
-- Fehlt zwischen name und mir noch das Ergebnis einer Runde? Dann wartet der Vergleich der Deckel, höchstens drei Minuten.
function ns.RoundPending(name)
	for id, e in pairs(ns.Mine().rounds) do
		if not e.win then
			for i, n in ipairs(e.seats) do
				if i ~= e.me and n == name then
					if ns.round and ns.round.id == id then return true end
					since[id] = since[id] or GetTime()
					if GetTime() - since[id] < 180 then return true end
				end
			end
		end
	end
	return false
end
local function count(id, e, late)
	local n, lead, best, tie, self, against = #e.seats - 1, nil, 0, false, false, false
	local c = {}
	for i, w in pairs(votes[id]) do c[w] = (c[w] or 0) + 1 if i == w then c.own = c.own or {} c.own[w] = true end end
	for w = 1, #e.seats do local k = c[w] or 0 if k > best then lead, best, tie = w, k, false elseif k > 0 and k == best then tie = true end end
	if not lead or tie then return end
	for _, w in pairs(votes[id]) do if w ~= lead then against = true end end
	if (running[id] or 0) > GetTime() then against = true end
	self = best == 1 and c.own and c.own[lead] and not (e.left and n == 1) -- wer zu zweit geht, weiß, wer gewonnen hat
	if lead == e.me and e.left or self and e.cut then return end -- wer gegangen ist, gewinnt nicht. Wer entfernt wurde, glaubt keinem, der nur für sich spricht
	if best * 2 > n and not self then return lead end
	return late and not against and lead or nil
end
local function decide(id, late)
	local e = ns.Mine().rounds[id]
	if not e or e.win or not votes[id] then return end
	local r = ns.round
	local mine = r and r.id == id and r.state == "play" and r
	local w = count(id, e, late and not mine)
	-- Läuft sie bei mir noch, entscheidet der Chat. Nur wenn sich eine Minute nichts rührt und alle anderen dasselbe melden, habe ich etwas verpasst.
	if mine then for i in ipairs(e.seats) do if i ~= e.me and votes[id][i] ~= w then return end end end
	if not w or mine and GetTime() - mine.S.t < 60 then return end
	votes[id] = nil
	if mine then r.S:Win({ w }) over(r) fire() return end
	book(id, e, w)
	note("Nachgetragen: " .. ns.GAME_NAME[e.game] .. " mit der Gruppe, " .. (w == e.me and "du hast gewonnen." or ns.Short(e.seats[w]) .. " hat gewonnen."))
end
-- noch einmal nachfragen, solange es bei einem anderen läuft oder meine eigene Runde klemmt
local function again(id, sec)
	C_Timer.After(sec, function()
		local e = ns.Mine().rounds[id]
		if not e or e.win then return end
		local mine = ns.round and ns.round.id == id and ns.round.state == "play"
		if not mine and (running[id] or 0) <= GetTime() + 1 then for i, n in ipairs(e.seats) do if i ~= e.me then ns.Tell(n, "QF", id) end end end
		C_Timer.After(5, function() decide(id, true) end)
		if mine and votes[id] then again(id, 30) end
	end)
end
local function inquire(name) for id, e in pairs(ns.Mine().rounds) do if not e.win and not (ns.round and ns.round.id == id) then for i, n in ipairs(e.seats) do if i ~= e.me and n == name then ns.Tell(name, "QF", id) end end end end end
ns.On("CAMEONLINE", inquire)

---------------------------------------------------------------- Nachrichten
local on = {}
local WHY = { no = " macht nicht mit.", dnd = " möchte gerade nicht gestört werden.", busy = " spielt gerade.", nogold = " spielt nicht um Gold.", limit = ": Der Einsatz ist zu hoch.", cool = " möchte gerade keine Einladung." }
function on.QI(from, id, game, mode, stake)
	if not valid(game, mode) or ns.incoming[id] or used[id] or ns.Mine().rounds[id] then return end
	local free = stake == nil or stake == ""
	stake = ns.StakeIn(stake)
	if not stake and not free or stake and game == "kniffel" then return end
	local mine = lonely()
	local why = ns.Refuse(from, stake) or not mine and (ns.RoundLive() or ns.Rolling()) and "busy" or not ns.Roll.Together(from) and "busy" or ns.TooMany(from) and "cool"
	if why then ns.Tell(from, "QN", id, why) return end
	local inv = { id = id, game = game, mode = mode, from = from, class = classOf(from), stake = stake, round = true, t = GetTime() }
	-- Beide wollen dasselbe Spiel um denselben Einsatz: Der im Alphabet vordere bleibt Gastgeber, der andere kommt dazu
	if mine and mine.game == game and mine.mode == mode and mine.stake == stake then
		if from < ns.me then ns.RoundJoin(inv) end
		return
	end
	ns.incoming[id] = inv
	C_Timer.After(ns.INVITE_TIME, function() if ns.incoming[id] == inv then ns.DropInvite(id) end end)
	ns.AddLine(from, { d = 0, x = ns.Short(from) .. " lädt zur Runde: " .. ns.GameTitle(game, stake), g = game, inv = id })
	ns.Fire("INVITED", inv)
end
function on.QN(from, id, why)
	local r = ns.round
	if not r or r.id ~= id or r.me ~= 1 or not r.asked or not r.asked[from] then return end
	r.asked[from] = nil
	note(ns.Short(from) .. (WHY[why] or WHY.no))
	fire()
end
function on.QJ(from, id)
	local r = ns.round
	if not r or r.id ~= id or r.me ~= 1 then ns.Tell(from, "QX", id, "end") return end
	if seatOf(r, from) then ns.Tell(from, "QS", id, names(r)) return end
	local why = r.state ~= "lobby" and "run" or #r.seats >= full(r.game) and "full" or not (r.asked[from] and ns.Roll.Together(from)) and "end"
	if why then ns.Tell(from, "QX", id, why) return end
	r.asked[from] = nil
	r.seats[#r.seats + 1] = { name = from, class = classOf(from) }
	tellSeats(r, from)
	fire()
end
local function out(r, from, text)
	local i = seatOf(r, from)
	if not i or i == 1 then return end
	table.remove(r.seats, i)
	r.state = "lobby"
	tellSeats(r)
	note(ns.Short(from) .. (text or " ist gegangen."))
	fire()
end
function on.QL(from, id)
	local r = ns.round
	if not r or r.id ~= id then return end
	if r.me == 1 and r.state ~= "play" and r.state ~= "over" then out(r, from) end
end
-- Mitspieler, die ich nicht kenne, können mir nichts schicken
local function stranger(r) for i, s in ipairs(r.seats) do if i ~= r.me and not (ns.CanTalk(s.name) and ns.Roll.Together(s.name)) then return s.name end end end
local function waiting(from, id) local r = ns.round return r and r.id == id and r.me ~= 1 and r.seats[1].name == from and r.state ~= "play" and r.state ~= "over" and r or nil end
function on.QS(from, id, list)
	local r = waiting(from, id)
	if not r then return end
	r.seats = seated(from, list)
	r.me = seatOf(r, ns.me)
	if not r.me then drop("Du bist nicht mehr in der Runde.") return end
	r.state = "lobby"
	local s = stranger(r)
	if s then ns.Tell(from, "QL", id) drop(ns.Short(s) .. " ist nicht in deiner Gilde und kein Freund. Alle in der Runde müssen sich kennen.") return end
	fire()
end
function on.QR(from, id, try, list)
	local r = waiting(from, id)
	try = tonumber(try)
	if not r or not try then return end
	r.seats = seated(from, list)
	r.me = seatOf(r, ns.me)
	if not r.me then drop("Du bist nicht mehr in der Runde.") return end
	if stranger(r) or #r.seats > full(r.game) or r.stake and not ns.CanPay(r.stake) then ns.Tell(from, "QL", id) drop("Die Runde passt für dich nicht mehr, du bist draußen.") return end
	r.state, r.try = "start", try
	pcall(RandomRoll, 1, ready(r))
	C_Timer.After(45, function() if ns.round == r and r.state == "start" and r.try == try then back(r) end end)
	pump()
	fire()
end
local GONE = { ["end"] = "Die Runde wurde aufgelöst.", full = "Die Runde ist schon voll.", run = "Die Runde läuft schon.", late = "Der Start ging ohne dich weiter." }
function on.QX(from, id, why)
	local i = ns.incoming[id]
	if i and i.round and i.from == from then ns.DropInvite(id) end
	if waiting(from, id) then drop(GONE[why] or GONE["end"]) end
end
function on.QM(from, id, n, mv)
	local r, i = ns.round, nil
	if r and r.id == id then i = seatOf(r, from) end
	n = tonumber(n)
	if not i or not n or r.game ~= "kniffel" or r.state ~= "play" and r.state ~= "start" or r.S and n <= r.S.moves or n > 99 then return end
	r.moves = r.moves or {}
	r.moves[n] = { i = i, mv = mv }
	if r.S then moves(r) end
end
ns.On("ROUNDSTART", function(r) if r.moves then moves(r) end end)
function on.QE(from, id, w)
	local e = ns.Mine().rounds[id]
	w = tonumber(w)
	if not e or not w or w < 0 or w > #e.seats or w % 1 ~= 0 then return end
	local i for k, n in ipairs(e.seats) do if n == from then i = k end end
	if not i or i == e.me then return end
	if w > 0 then knows[id] = knows[id] or {} knows[id][i] = true end
	if e.win then return end
	if w == 0 then running[id] = GetTime() + 45 again(id, 45) return end
	if w == e.me and not e.left then pair(id, e, i, w) end -- er sagt selbst, dass er mir etwas schuldet
	local first = not votes[id]
	votes[id] = votes[id] or {}
	votes[id][i] = w
	decide(id)
	if first and votes[id] then for k, n in ipairs(e.seats) do if k ~= e.me and k ~= i then ns.Tell(n, "QF", id) end end end
	if ns.round and ns.round.id == id then again(id, 30) else C_Timer.After(60, function() decide(id, true) end) end
end
function on.QF(from, id)
	local e = ns.Mine().rounds[id]
	if not e then return end
	local r = ns.round
	if not e.win and not (r and r.id == id) then return end -- weiß es selbst nicht
	for _, n in ipairs(e.seats) do if n == from then ns.Tell(from, "QE", id, e.win or 0) end end
end
function ns.OnRound(from, cmd, ...) if on[cmd] and (...) then on[cmd](from, ...) end end

---------------------------------------------------------------- Weg, neu geladen, Gruppe verlassen
local function gone(name)
	local r = ns.round
	if not r or r.bots or r.state == "play" or r.state == "over" then return end
	if r.me ~= 1 then if r.seats[1].name == name then drop("Die Runde wurde aufgelöst, " .. ns.Short(name) .. " ist weg.") end
	else out(r, name, " ist weg.") end
end
ns.On("OFFLINE", gone)
ns.On("RELOGGED", gone)
-- Wer die Gruppe verlässt oder einen Mitspieler hinauswirft, hat aufgegeben. Wer nur übrig bleibt, nicht.
local size = 1
local function alone(r) return ns.Roll.Size() == 1 end
local function left_(r) local l = {} for i in ipairs(r.seats) do if i ~= r.me and r.S.live[i] then l[#l + 1] = i end end return l end
local function finishAs(r, w) r.S:Win({ w }) over(r) end
-- Ich bin selbst gegangen: Ist nur noch einer übrig, hat er gewonnen, sonst melden es die anderen
local function walked(r)
	local e, l = ns.Mine().rounds[r.id], left_(r)
	if e then e.left = true end
	if #l == 1 and r.S.live[r.me] then finishAs(r, l[1]) fire() return end
	drop(r.stake and "Du hast die Gruppe verlassen und bist raus aus der Runde. Das Ergebnis kommt nach." or "Du hast die Gruppe verlassen und bist raus aus der Runde.")
end
-- Einer ist nicht mehr in der Gruppe: Die anderen setzen das Zeichen dafür in den Chat, der Reihe nach, bis eines steht
local function missing(r)
	local turn = 0
	for i in ipairs(r.seats) do if i < r.me and not r.S.away[i] and not r.S.gone[i] then turn = turn + 1 end end
	C_Timer.After(2 + turn * 2, function()
		if ns.round ~= r or r.state ~= "play" or r.S.gone[r.me] or r.left or alone(r) then return end
		for _, i in ipairs(left_(r)) do if r.S.away[i] then pcall(RandomRoll, 1, LEAVE + i) end end
	end)
end
local function regroup()
	local before = size
	size = ns.Roll.Size()
	local now = size
	local r = ns.round
	if not r or r.bots or r.state == "over" then return end
	if r.state == "play" then
		local new
		for i, s in ipairs(r.seats) do
			local away = i ~= r.me and not ns.Roll.Together(s.name) or nil
			if away and not r.S.away[i] and r.S.live[i] then new = true end
			r.S.away[i] = away
		end
		if now > 1 then if new then missing(r) end return end
		C_Timer.After(1, function()
			if ns.round ~= r or r.state ~= "play" or not alone(r) then return end
			if r.left then walked(r) return end
			if before == 2 and r.S.live[r.me] then finishAs(r, r.me) fire() return end -- alle anderen sind weg, die Gruppe hat sich aufgelöst
			local e = ns.Mine().rounds[r.id]
			if e then e.cut = true end
			drop(r.stake and "Du bist nicht mehr in der Gruppe und raus aus der Runde. Das Ergebnis kommt nach." or "Du bist nicht mehr in der Gruppe und raus aus der Runde.")
		end)
	else
		C_Timer.After(1.5, function()
			for i = #r.seats, 1, -1 do if ns.round ~= r or r.state == "play" or r.state == "over" then return end if i ~= r.me and r.seats[i] and not ns.Roll.Together(r.seats[i].name) then gone(r.seats[i].name) end end
		end)
	end
end
ns.Event("GROUP_ROSTER_UPDATE", regroup)
ns.On("ROUNDSTART", function() size = ns.Roll.Size() end)
local function leaving()
	local r = ns.round
	if not r or r.bots or r.state ~= "play" then regroup() return end
	r.left = true
	-- vielleicht war nur die Instanzgruppe gemeint: erst nachsehen
	C_Timer.After(0.5, function()
		if ns.round ~= r or r.state ~= "play" then return end
		if alone(r) then walked(r) else r.left = nil end
	end)
end
local function throwing(who)
	local r = ns.round
	local i = r and not r.bots and r.state == "play" and type(who) == "string" and (seatOf(r, ns.Full(who)) or seatOf(r, ns.UnitFull(who)))
	if not i or i == r.me or not r.S.live[i] or r.S.gone[r.me] then return end
	pcall(RandomRoll, 1, LEAVE)
	note("Du hast " .. ns.Short(r.seats[i].name) .. " aus der Gruppe geworfen und bist damit selbst raus aus der Runde.")
	r.left = true
	C_Timer.After(0.5, function() if ns.round == r and r.state == "play" and alone(r) then walked(r) end end)
end
if hooksecurefunc then
	local P = C_PartyInfo or {}
	if P.LeaveParty then hooksecurefunc(P, "LeaveParty", leaving) elseif LeaveParty then hooksecurefunc("LeaveParty", leaving) end
	if P.UninviteUnit then hooksecurefunc(P, "UninviteUnit", throwing) end
	if UninviteUnit then hooksecurefunc("UninviteUnit", throwing) end
end
ns.Event("PLAYER_LOGIN", function()
	local open
	for id, e in pairs(ns.Mine().rounds) do if e.t < ns.Now() - 14 * 86400 then ns.Mine().rounds[id] = nil elseif not e.win then open = e end end
	if open then C_Timer.After(5, function() ns.Print("Du warst mitten in einer Runde " .. ns.GAME_NAME[open.game] .. " um " .. ns.StakeText(open.stake) .. " weg. Das Ergebnis kommt von den anderen.") end) end
end)

---------------------------------------------------------------- Üben gegen gespielte Mitspieler
local PLAYER = { { name = "Gobbo" }, { name = "Gobbi" }, { name = "Gobbine" } }
local function think(r, i)
	local S = r.S
	if r.game == "kniffel" then
		local m = { seed = S.seed, moves = S.moves, card = { {}, S.card[i] }, upper = { 0, S.upper[i] }, level = "h", mode = r.mode }
		S:Move(i, tostring(ns.Rules.kniffel.bot(m)), GetTime())
		return
	end
	if r.game == "ein" and #S.rolls[i] > 0 and S:Need(i) == S:Per() then
		local best = 0
		for j in pairs(S.heat) do if S.held[j] and S.val[j] <= 21 then best = math.max(best, S.val[j]) end end
		if S.val[i] >= math.max(best, S:Per() == 2 and 15 or 17) or S.val[i] > best and S.val[i] >= 14 and best > 0 then S:Entry(i, 1, 1, GetTime()) return end
	end
	local max = S:Max()
	for _ = 1, S:Need(i) do S:Entry(i, math.random(max), max, GetTime()) end
end
-- r.wait: so lange zeigt der Tisch noch den letzten Wurf, bis dahin warten sie
function ns.RoundBots(game, mode, stake)
	if not valid(game, mode) then return end
	if ns.RoundLive() then note("Du bist schon in einer Runde.") return end
	stake = ns.Probe2.on and game ~= "kniffel" and ns.ParseStake(stake) or nil
	local r = { id = ns.NewId(), game = game, mode = mode, stake = stake, bots = true, state = "start", me = 1, try = 0, seats = { { name = ns.me, class = ns.myClass } } }
	for i = 1, 3 do r.seats[i + 1] = { name = ns.Probe2.on and ns.Probe2.NAMES[i] or PLAYER[i].name, class = ns.Probe2.on and "WARRIOR" or nil, bot = true } end
	ns.round = r
	local tick
	local due = {}
	C_Timer.After(0.6, function() if ns.round == r then begin(r, math.random(4), GetTime()) fire() end end)
	tick = C_Timer.NewTicker(0.2, function()
		if ns.round ~= r or r.state == "over" then tick:Cancel() return end
		if r.state ~= "play" or GetTime() < (r.wait or 0) then return end
		for i = 2, 4 do
			if not r.S.due[i] then due[i] = nil
			elseif not due[i] then due[i] = GetTime() + 0.5 + math.random() * 0.8
			elseif GetTime() >= due[i] then due[i] = nil think(r, i) over(r) fire() break end
		end
	end)
	fire()
	return true
end
