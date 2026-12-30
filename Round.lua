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
-- Spiele, bei denen sich mehrere Sieger den Gewinn teilen
K.SHARED = { rennen = true, arena = true }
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

-- Warten alle zugleich auf mehrere, läuft die Uhr der anderen weiter, wenn einer fliegt
function K:Drop(i, why, t)
	local nr, turn, wait = self.nr, self.turn, self.wait
	self:Gone(i, why)
	if K.SEALED[self.game] then return end -- die rechnen selbst, siehe Geheim.lua
	if not self.nr or self.nr ~= nr or self.turn ~= turn or self.wait ~= wait then self.t = t end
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
local function entry(self, i, v, max, t, late)
	if self.phase == "over" or not i then return end
	self.t, self.clock, self.lag = self.t or t, t, late -- Uhrzeit dieser Zeile, und um wie viel sie falsch sein kann
	local X = K.MORE[self.game]
	if max > LEAVE and max <= LEAVE + self.n then
		local j = max - LEAVE
		if j == i or self.gone[i] or not self.live[j] then return end
		if X and X.kick then if not self.away[j] and not X.kick(self, j) then return end
		elseif not self.away[j] and (not self.due[j] or t - self.t + (self.soft or 0) < K.Idle(self.game) - (self.game == "kniffel" and 60 or 10)) then return end -- die Uhren laufen nicht ganz gleich, beim Kniffel kommen die Züge als Nachricht noch später an
		self:Drop(j, "kick", t)
		return true
	end
	if max == LEAVE then
		if self.gone[i] then return end
		if self.live[i] then self:Drop(i, "gone", t) else self.gone[i] = true end
		return true
	end
	if self.phase == "draw" then
		if i ~= 1 or max ~= self.n then return end
		self.phase, self.t = "play", t
		self.first = self.live[v] and v or self:After(v)
		push(self, "draw", self.first)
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
-- late: kam erst nach einem Ladebildschirm von so vielen Sekunden an. So viel länger kann der Nächste schon dran sein, siehe Rauswurf.
function K:Entry(i, v, max, t, late)
	local was = self.t
	local ok = entry(self, i, v, max, t, late)
	if self.t ~= was then self.soft = late end
	return ok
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
local FLAT = { "size", "wide", "phase", "turn", "cur", "moves", "first", "nr", "wait", "stage", "warn", "lead", "caller" }
function K:Snap()
	local o = {}
	for _, k in ipairs(FLAT) do o[k] = self[k] end
	for _, k in ipairs({ "live", "gone", "out", "due", "val", "held", "win", "heat", "floor", "pick", "bets", "net", "hand", "bet", "dealer", "pos", "crack", "score", "grip", "head", "hop", "dice", "deck", "turbo", "oil", "inn", "bid" }) do if self[k] then local t = {} for a, b in pairs(self[k]) do t[a] = b end o[k] = t end end
	return o
end

-- Ergebnis zum Weitersagen: Platz des Siegers, beim Rennen alle Sieger ("s1.4"), mit Bank die Stände aller, etwa "n-3.1.2"
function K:Finish(w)
	if type(w) ~= "string" then self:Win({ w }) return end
	if w:sub(1, 1) == "s" then self:Win(ns.RoundNets(w)) return end
	self.net = ns.RoundNets(w)
	local best, list = -1e9, {}
	for i, v in ipairs(self.net) do self.val[i] = v if not self.gone[i] then if v > best then best, list = v, { i } elseif v == best then list[#list + 1] = i end end end
	self:Win(list)
end
function ns.RoundNets(w) local t = {} for v in w:sub(2):gmatch("[^.]+") do t[#t + 1] = tonumber(v) end return t end
function K:Result()
	if self.net then return "n" .. table.concat(self.net, ".") end
	if K.SHARED[self.game] then return self.win and "s" .. table.concat(self.win, ".") end
	return self.win and self.win[1]
end

---------------------------------------------------------------- Ablauf: einladen, mitmachen, starten
-- ns.round = { id, game, mode, stake, seats = { { name, class } }, me = mein Platz, state, S = Stand nach den Regeln, at = Stelle im Protokoll }
-- state: "join" wartet auf die Zusage, "lobby", "start" alle bestätigen, "play", "over". Platz 1 ist der Gastgeber.
local MAX, READY = { becher = 8, arena = 20, spur = 20, rallye = 20, kniffel = 4, bombe = 20, roulette = 20, rennen = 20, black = 7 }, 3000
local MIN = { bombe = 3 }
ns.ROUNDS = { "arena", "spur", "rallye", "becher", "bombe", "roulette", "rennen", "black", "hoch", "tod", "ein", "kniffel" }
local PLAYS = {} for _, g in ipairs(ns.ROUNDS) do PLAYS[g] = true end
-- Große Runden reden über den Gruppenkanal: eine Nachricht an alle, der Gastgeber wiederholt die Liste. Jeden einzeln anzuschreiben staut sich.
local BIG = { becher = true, arena = true, spur = true, rallye = true, bombe = true, roulette = true, rennen = true, black = true }
local NEED = { becher = 5, arena = 4, spur = 5, rallye = 5, bombe = 2, roulette = 2, rennen = 3, black = 3 } -- ab Stammtisch 1.x
local ONE = "Mit /roll geht nur eine Partie auf einmal."
local settle, settled -- Ergebnis buchen, steht weiter unten

local function note(t) ns.Fire("NOTICE", t) end
local function fire() ns.Fire("ROUND", ns.round) end
-- r.guild: Runde mit der Gilde ohne Gruppe. Statt des Chats gilt die Liste des Gastgebers (Kette.lua), und es geht nie um Gold.
local GUILD = 6 -- ab Stammtisch 1.6
ns.ROUNDGUILD = GUILD
local function big(r) return BIG[r.game] or r.guild or false end -- redet über einen Kanal, den alle hören
local function lines(r) return r.guild and r.log or ns.Roll.log end
local function roll(r, max) if r.guild then ns.Kette.Roll(r, max) else pcall(RandomRoll, 1, max) end end
local function say(r, ...) if r.guild then ns.TellGuild(...) else ns.TellGroup(...) end end
-- an den Gastgeber
local function tell(r, name, ...) if r.guild or not BIG[r.game] then ns.Tell(name, ...) else ns.TellGroup(...) end end
local function here(r, name) if r.guild then return ns.IsMember(name) end return ns.Roll.Together(name) end
local function full(game) return MAX[game] or 5 end
ns.RoundMax = full
function ns.RoundMin(game) return MIN[game] or 2 end
function ns.RoundBig(game) return BIG[game] or false end
function ns.RoundNeeds(game) return NEED[game] or 1 end
-- Spiele mit Bank: so viele Einsätze muss sie mindestens decken, sonst nil
function ns.RoundBank(game) return K.BANKMIN[game] end
-- so viel kann ein Mitspieler höchstens verlieren, die Bank höchstens ihre Grenze. Beim Blackjack kann er jede Hand verdoppeln.
function ns.RoundRisk(game, mode, stake) return stake and stake * (game == "roulette" and tonumber(mode) or game == "black" and 2 * tonumber(mode) or 1) end
-- so viele Teile hat ein Einsatz in den Ständen: Blackjack zählt halbe
function ns.RoundUnit(game) return K.MORE[game] and K.MORE[game].unit or 1 end
local function seatOf(r, name) for i, s in ipairs(r.seats) do if s.name == name then return i end end end
local function classOf(name) local p, m = ns.players[name], ns.roster[name] return p and p.class ~= "?" and p.class or m and m.class end
local function others(r, fn) if not r.bots then for i, s in ipairs(r.seats) do if i ~= r.me then fn(s.name, i) end end end end
function ns.RoundLive() local r = ns.round return r ~= nil and r.state ~= "over" end
-- Eine Runde mit anderen verträgt sich nicht mit einer Partie mit /roll, sonst zählte ein Wurf doppelt
function ns.RoundRolls() return ns.RoundLive() and not ns.round.bots and not ns.round.guild end
function ns.RoundMine()
	local r = ns.round
	if r and K.SEALED[r.game] and r.S and r.S.stage ~= "say" then return ns.RoundCanPlan() end -- aufdecken macht das Addon allein
	if r and K.SEALED[r.game] and r.S then return ns.RoundCanSay() end
	if r and r.zug and r.S and r.zug == r.S.moves then return false end -- mein Zug ist unterwegs
	return r and r.state == "play" and r.S.due[r.me] or false
end

local function names(r) local t = {} for i = 2, #r.seats do t[#t + 1] = r.seats[i].name end return table.concat(t, ",") end
local function seated(host, list)
	local t = { { name = host, class = classOf(host) } }
	for _, n in ipairs(ns.Split(list or "", ",")) do if #n > 1 and #t < 20 then t[#t + 1] = { name = n, class = classOf(n) } end end
	return t
end
-- „bereit" im Chat: eine Zahl, die nur für diesen Startversuch gilt
-- und nur, wenn alle dasselbe Spiel, denselben Einsatz und dieselbe Sitzordnung vor sich haben
-- (Grenze der Bank nur, wenn es eine gibt: Sonst passte die Zahl nicht mehr zu 1.1)
local function ready(r) return READY + 1 + ns.DiceSeed(table.concat({ r.id, r.try, r.game, r.mode, r.stake or 0, names(r), r.cap }, ".")) % 6000 end
local chase -- siehe „die anderen fragen"
local floor = 0 -- bis zu dieser Stelle im Protokoll gehört alles zu meiner letzten Runde
local used = {} -- Kennungen, mit denen schon eine Runde lief
-- Wer dazukommt, bekommt die Liste sofort, alle anderen gesammelt: WoW lässt nur etwa eine Nachricht je Sekunde durch
local post -- große Runden, siehe unten
local function tellSeats(r, new)
	if big(r) then post(r) return end
	if new then ns.Tell(new, "QS", r.id, names(r)) end
	local mark = {}
	r.telling = mark
	C_Timer.After(1, function()
		if ns.round == r and r.telling == mark and r.state == "lobby" then others(r, function(n) if n ~= new then ns.Tell(n, "QS", r.id, names(r)) end end) end
	end)
end
local PART = 180
local function parts(r)
	local t, cur = {}, ""
	for i = 2, #r.seats do
		local n = r.seats[i].name
		if cur ~= "" and #cur + #n + 1 > PART then t[#t + 1], cur = cur, "" end
		cur = cur == "" and n or cur .. "," .. n
	end
	t[#t + 1] = cur
	return t
end
-- Liste an alle, gesammelt und nie schneller, als der Server durchlässt. In der Startphase steht der Versuch dabei.
post = function(r, soon)
	if r.posting then return end
	r.posting = true
	C_Timer.After(math.max(soon or 0.8, (r.next or 0) - GetTime()), function()
		r.posting = nil
		if ns.round ~= r or r.me ~= 1 or r.state ~= "lobby" and r.state ~= "start" then return end
		r.rev = (r.rev or 0) + 1
		local l = parts(r)
		r.next = GetTime() + #l + 0.5
		for k, s in ipairs(l) do say(r, "QS", r.id, r.rev, r.state == "start" and r.try or 0, k, #l, s) end
	end)
end
-- solange noch nicht gespielt wird, wiederholt der Gastgeber die Liste
local function beat(r)
	local n = 0
	local t t = C_Timer.NewTicker(4, function()
		if ns.round ~= r or r.state == "play" or r.state == "over" then t:Cancel() return end
		n = n + 1
		if r.state == "start" or n % 3 == 0 then post(r, 0) end
	end)
end
local hosted = {} -- Runden, die ich eröffnet habe
local function drop(text) ns.round = nil if text then note(text) end fire() end
-- Einer sitzt schon, hat die Liste aber nicht bekommen: noch einmal, nur für ihn. Fragen mehrere, abwechselnd für alle und geflüstert.
-- Immer nur, wenn sonst nichts wartet: Zu zwanzigst kämen sonst die Würfe nicht mehr durch.
local function again_(r, name)
	r.knocks = r.knocks or {}
	r.knocks[name] = true
	if r.knocking then return end
	r.knocking = true
	local function answer()
		if ns.round ~= r or r.state == "over" then return end
		if ns.RoundQueue() > 0 then C_Timer.After(0.5, answer) return end
		local l, names = parts(r), {}
		for n in pairs(r.knocks) do if seatOf(r, n) then names[#names + 1] = n end end
		table.sort(names)
		r.rev, r.loud = (r.rev or 0) + 1, #names > 2 and not r.loud
		local function list(n) for k, s in ipairs(l) do local try = r.state == "lobby" and 0 or r.try if n then ns.TellOne(n, "QS", r.id, r.rev, try, k, #l, s) else say(r, "QS", r.id, r.rev, try, k, #l, s) end end end
		if r.loud then list() else for k = 1, math.min(3, #names) do list(names[k]) end end
		r.knocks = {}
		C_Timer.After(3, function() r.knocking = nil end)
	end
	C_Timer.After(0.5, answer)
end
-- Runde mit der Gilde: Solange sie nicht läuft, muss ich vom Gastgeber hören. Sonst frage ich nach, und irgendwann ist er weg.
local function watch(r)
	r.word = GetTime()
	local t t = C_Timer.NewTicker(5, function()
		if ns.round ~= r or r.state == "play" or r.state == "over" then t:Cancel() return end
		local quiet = GetTime() - r.word
		if quiet > 90 then t:Cancel() ns.RoundHostGone(r) elseif quiet > 16 and GetTime() - (r.knocked or 0) > 9 then r.knocked = GetTime() ns.TellOne(r.seats[1].name, "QJ", r.id) end
	end)
end

local function valid(game, mode) for _, m in ipairs(PLAYS[game] and ns.MODES[game] or {}) do if m.id == mode then return true end end end
-- Nach dem Neuladen läuft eine Runde bei den anderen noch, ich spiele nicht mehr mit. Vor der nächsten gebe ich sie auf, sonst zählten meine Würfe dort mit.
local function quit()
	local any
	for _, e in pairs(ns.Mine().rounds) do if not e.win and not e.left and not e.cut and not e.bye and ns.Now() - e.t < 7200 then e.bye, any = true, true end end
	if any and IsInGroup() then pcall(RandomRoll, 1, LEAVE) end
end
-- cap: so viel Silber verliert die Bank beim Roulette höchstens. guild: mit der Gilde statt der Gruppe
function ns.RoundOpen(game, mode, stake, cap, guild)
	if not valid(game, mode) then return end
	if ns.RoundLive() then note("Du bist schon in einer Runde.") return end
	if guild then
		if not ns.guildKey then note("Dafür musst du in einer Gilde sein.") return end
		stake, cap = nil, nil -- ohne /roll nie um Gold
	else
		if not IsInGroup() then note("Dafür müsst ihr in einer Gruppe sein.") return end
		if ns.Rolling() then note(ONE) return end
	end
	if ns.CommLocked() then note("WoW sperrt gerade Nachrichten. Versuch es nach dem Kampf.") return end
	if stake then
		stake = ns.ParseStake(stake)
		if not stake or game == "kniffel" then note("Das geht nicht um Gold.") return end
		if not ns.db.opts.goldOn then note("Goldspiele sind bei dir ausgeschaltet.") return end
		local min = ns.RoundBank(game)
		if min then
			cap = ns.ParseStake(cap)
			if not cap or cap < min * stake then note(min == 1 and "Die Bank muss mindestens einen Einsatz auszahlen können." or "Die Bank muss mindestens neun Einsätze auszahlen können.") return end
		else cap = nil end
		if not ns.CanPay(cap or stake) then note("So viel Gold hast du nicht dabei.") return end
	else cap = nil end
	local r = { id = ns.NewId(), game = game, mode = mode, stake = stake, cap = cap, guild = guild and ns.guildKey or nil, state = "lobby", me = 1, nope = 0, asked = {}, try = 0, seats = { { name = ns.me, class = ns.myClass } } }
	ns.round = r
	if not ns.RoundAsk() then ns.round = nil return end
	if big(r) then hosted[r.id] = true beat(r) end
	if not guild then quit() ns.StopRolls() end
	fire()
	return true
end
-- Große Runden fragen alle auf einmal, ein paarmal, falls einer gerade geladen hat
local function askAll(r)
	local n = 0
	for _, p in ipairs(ns.OnlinePlayers()) do
		if ns.Supports(p.name, r.guild and GUILD or NEED[r.game]) and not ns.IsTest(p.name) and ns.CanTalk(p.name) and here(r, p.name) and not seatOf(r, p.name) then
			n = n + 1
			local mark = {}
			r.asked[p.name] = mark
			C_Timer.After(ns.INVITE_TIME, function() if ns.round == r and r.asked and r.asked[p.name] == mark then r.asked[p.name] = nil fire() end end)
			ns.Forgive(p.name)
		end
	end
	if n == 0 then note(#r.seats > 1 and "Es ist niemand mehr da, den du fragen kannst." or r.guild and "Aus deiner Gilde ist gerade niemand mit Stammtisch 1." .. GUILD .. " online." or "Niemand in deiner Gruppe hat Stammtisch 1." .. NEED[r.game] .. " und ist in deiner Gilde oder Freundesliste.") return end
	r.call, r.nope = (r.call or 0) + 1, 0
	local call = r.call
	local function shout() if ns.round == r and r.call == call and r.state == "lobby" then say(r, "QI", r.id, r.game, r.mode, ns.StakeOut(r.stake), ns.StakeOut(r.cap), call) end end
	shout() for _, s in ipairs({ 4, 10, 18 }) do C_Timer.After(s, shout) end
	return n
end
-- alle in der Gruppe fragen, die es können und noch nicht dabei sind
function ns.RoundAsk()
	local r = ns.round
	if not r or r.me ~= 1 or r.state ~= "lobby" or r.bots then return end
	if big(r) then return askAll(r) end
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
	if ns.Rolling() and not i.guild then note(ONE) return end
	if i.stake and not ns.CanPay(i.risk or i.stake) then note("So viel Gold hast du nicht dabei.") return end
	if i.guild then if i.guild ~= ns.guildKey then return end
	elseif not ns.Roll.Together(i.from) then note("Dafür müsst ihr in derselben Gruppe sein.") return
	else quit() ns.StopRolls() end
	ns.DropInvite(i.id)
	ns.Forgive(i.from)
	local r = { id = i.id, game = i.game, mode = i.mode, stake = i.stake, cap = i.cap, guild = i.guild, state = "join", me = 2, seats = { { name = i.from, class = i.class }, { name = ns.me, class = ns.myClass } } }
	ns.round = r
	-- anklopfen, bis ich auf der Liste stehe
	local function knock() if ns.round == r and r.state == "join" then if r.guild then ns.TellOne(i.from, "QJ", r.id) else ns.TellGroup("QJ", r.id) end C_Timer.After(3, knock) end end
	if r.guild then ns.Tell(i.from, "QJ", r.id) C_Timer.After(3, knock) watch(r) elseif BIG[r.game] then knock() else ns.Tell(i.from, "QJ", r.id) end
	C_Timer.After(30, function() if ns.round == r and r.state == "join" then tell(r, i.from, "QL", r.id) drop(ns.Short(i.from) .. " antwortet nicht.") end end)
	fire()
	return true
end

local function back(r, text) r.state = "lobby" if text then note(text) end fire() end
function ns.RoundStart()
	local r = ns.round
	if not r or r.me ~= 1 or r.state ~= "lobby" then return end
	if #r.seats < ns.RoundMin(r.game) then note("Es braucht mindestens " .. (ns.RoundMin(r.game) == 3 and "drei" or "zwei") .. " Spieler.") return end
	if ns.CommLocked() then note("WoW sperrt gerade Nachrichten. Versuch es nach dem Kampf.") return end
	if r.stake and not ns.CanPay(r.cap or r.stake) then note("So viel Gold hast du nicht dabei.") return end
	r.try, r.state, r.drawn, r.marks = r.try + 1, "start", nil, nil
	local try = r.try
	if r.guild then ns.Kette.Host(r) end
	if big(r) then
		if next(r.asked) then say(r, "QX", r.id, "run", "-") end
		post(r, 0)
	else
		for name in pairs(r.asked) do if not seatOf(r, name) then ns.Tell(name, "QX", r.id, "run") end end
		others(r, function(n) ns.Tell(n, "QR", r.id, try, names(r)) end)
	end
	r.asked = {}
	-- Wer den Gildenkanal nicht hört, weiß noch nichts vom Start: ihm die Liste flüstern
	if r.guild then for _, s in ipairs({ 3, 9, 16 }) do C_Timer.After(s, function()
		if ns.round ~= r or r.state ~= "start" or r.try ~= try then return end
		local told = 0
		for i = 2, #r.seats do if told < 6 and r.chain.got[i] == 0 then told = told + 1 for k, t in ipairs(parts(r)) do ns.TellOne(r.seats[i].name, "QS", r.id, r.rev, try, k, #parts(r), t) end end end
	end) end end
	C_Timer.After(30, function() -- zu fünft um Gold stauen sich die Nachrichten, wenn gerade erst eine Runde zu Ende ging
		if ns.round ~= r or r.state ~= "start" or r.try ~= try or r.drawn then return end
		local l = {}
		for i = #r.seats, 2, -1 do if not (r.marks and r.marks[i]) then l[#l + 1] = ns.Short(r.seats[i].name) if big(r) then say(r, "QX", r.id, "late", r.seats[i].name) else ns.Tell(r.seats[i].name, "QX", r.id, "late") end table.remove(r.seats, i) end end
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
	local cap = r.cap and r.stake and math.floor(r.cap / r.stake) or nil
	r.S = K.New(r.game, r.mode, #r.seats, r.id, { cap = cap, bank = r.bank, open = r.bots, one = r.guild ~= nil })
	if r.stake and not r.bots then
		local l = {} for i, s in ipairs(r.seats) do l[i] = s.name end
		ns.Mine().rounds[r.id] = { game = r.game, stake = r.stake, seats = l, me = r.me, t = ns.Now(), mode = r.mode, cap = cap }
	end
	r.S:Entry(1, v, #r.seats, t)
	ns.Fire("ROUNDSTART", r)
end
local function over(r)
	if r.S.phase ~= "over" or r.state == "over" then return end
	r.state = "over"
	if not r.bots and not r.guild then floor = r.at end
	settle(r)
end
-- Los geht es für alle an derselben Stelle: Haben alle ihr „bereit" im Chat, zählt der nächste Wurf des Gastgebers als Los. Was er
-- vorher gewürfelt hat, zählt für niemanden.
local function starting(r)
	local code, have, n = ready(r), {}, #r.seats
	local left = n - 1
	if r.guild and not r.log then return end
	for k, e in ipairs(lines(r)) do
		if r.guild then e.t = ns.Kette.Time(r, e) end
		local i = (r.guild or k > floor and GetTime() - e.t < 60) and seatOf(r, e.who) -- Älteres gehört zu früheren Runden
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
		roll(r, n)
		C_Timer.After(6, function() if ns.round == r and r.state == "start" then r.drawn = nil starting(r) end end)
	end
end
-- schlechtester Stand, mit dem ich noch rechnen muss. Schlechteres glaube ich später keinem, auch nicht nach dem Neuladen.
local function low(r)
	local e = r.S.net and ns.Mine().rounds[r.id]
	if e and not e.win then e.low = r.S:Low(r.me) end
end
-- Eine Zeile aus dem Chat in die Regeln. Ohne Gruppe sehen die anderen den Wurf nicht, dann zählt er nicht.
local zug -- aus einer Zeile der Liste einen Zug beim Kniffel lesen, siehe unten
local function enter(r, e)
	if r.guild then
		if ns.Kette.Given(e.v, e.max) then r.S.away[e.max - LEAVE] = true end
		local mv = r.game == "kniffel" and zug(e.max)
		if mv then r.S:Move(e.i, mv, ns.Kette.Time(r, e)) return end
		local by = e.i
		-- „ist weg" trägt der Gastgeber ein. Ist der, bei dem es steht, selbst schon raus, gilt es trotzdem.
		if ns.Kette.Given(e.v, e.max) and r.S.gone[by] then for k = 1, r.S.n do if not r.S.gone[k] and k ~= e.max - LEAVE then by = k break end end end
		r.S:Entry(by, e.v, e.max, ns.Kette.Time(r, e))
		return
	end
	if e.solo then return end
	local p = r.seats[e.max - LEAVE] -- „raus mit Platz n": Nach einem Ladebildschirm kennt die Liste der Gruppe den Abgang vielleicht noch nicht
	if p and p.name ~= ns.me and not ns.Roll.Together(p.name) then r.S.away[e.max - LEAVE] = true end
	r.S:Entry(seatOf(r, e.who), e.v, e.max, e.t, e.late)
end
local trail = {} -- [Kennung] = Runde mit Bank, aus der ich gerade gehe: bis mein Zeichen im Chat steht, rechne ich mit
local function trailing(id, now)
	local r = trail[id]
	while not r.S.gone[r.me] and r.S.phase ~= "over" and r.at < #ns.Roll.log do
		r.at = r.at + 1
		local e = ns.Roll.log[r.at]
		enter(r, e)
	end
	if now and not r.S.gone[r.me] and r.S.phase ~= "over" then r.S:Drop(r.me, "gone", GetTime()) end
	if not r.S.gone[r.me] and r.S.phase ~= "over" then return end
	trail[id] = nil
	settled(r)
end
local function follow(r, now)
	if not r.S.net or not ns.Mine().rounds[r.id] then return end
	trail[r.id] = r
	trailing(r.id, now)
	C_Timer.After(15, function() if trail[r.id] == r then trailing(r.id, true) end end)
end
local function pump()
	for id in pairs(trail) do trailing(id) end
	local r = ns.round
	if not r or r.bots then return end
	if r.state == "start" then starting(r) end
	if r.state ~= "play" then return end
	local log = lines(r)
	while r.at < #log do
		r.at = r.at + 1
		local e = log[r.at]
		if e.who == ns.me and not (r.guild and (ns.Kette.Waits(r) or ns.Kette.Given(e.v, e.max))) then r.asked = nil end
		enter(r, e)
	end
	low(r)
	over(r)
	fire()
end
-- Rennen: Haben alle gewählt, würfelt das Addon des ersten Platzes. Kommt nichts, nach drei Sekunden das des nächsten, dann wieder von vorn.
local function erupt(r)
	local nr, k, n = r.S.nr, 0, 0
	if not r.S.wait or r.erupts == nr or not r.S.live[r.me] then return end
	r.erupts = nr
	for i in ipairs(r.seats) do if r.S.live[i] and not r.S.away[i] then n = n + 1 if i < r.me then k = k + 1 end end end
	local function try()
		if ns.round ~= r or r.state ~= "play" or r.S.nr ~= nr or not r.S.wait then return end
		if not ns.CommLocked() and not r.left and (r.guild and not ns.Kette.Waits(r, K.LAVA) or not r.guild and IsInGroup()) then roll(r, K.LAVA) end -- allein sähe nur ich den Wurf
		C_Timer.After(3 * math.max(n, 1), try)
	end
	C_Timer.After(0.3 + 3 * k, try)
end
ns.On("ROLLSEEN", function() pump() local r = ns.round if r and not r.bots and r.state == "play" then erupt(r) end end)

-- den Server würfeln lassen, bei gespielten Mitspielern den eigenen Rechner. l: eine Zeile nach der anderen, jede von 1 bis zu dieser Zahl
local function send(r, l)
	if r.asked then return end
	local a = {} r.asked = a
	for _, max in ipairs(l) do
		if r.bots then C_Timer.After(0.1, function() if ns.round == r and r.state == "play" then r.asked = nil r.S:Entry(r.me, math.random(max), max, GetTime()) over(r) fire() end end)
		else roll(r, max) end
	end
	if r.guild then return true end -- die Kette wiederholt es, bis es ankommt
	C_Timer.After(5, function() if r.asked == a and ns.round == r then r.asked = nil note("WoW hat deinen Wurf nicht gemeldet. Versuch es noch einmal.") fire() end end)
	return true
end
local function ask(r, max, n) local l = {} for i = 1, n or 1 do l[i] = max end return send(r, l) end
-- Im Bosskampf kann WoW den Chat verstecken, dann sähe nicht jeder denselben Wurf
local function locked(r) if not r.bots and ns.CommLocked() then note("Im Bosskampf geht das nicht.") return true end end
function ns.RoundThrow()
	local r = ns.round
	if not ns.RoundMine() or r.game == "kniffel" or BIG[r.game] or locked(r) then return end
	return ask(r, r.S:Max(), r.S:Need(r.me))
end
-- Gobbo-Bombe: an Platz j. Roulette: Einsatz auf ein Feld (K.PASS: aussetzen), die Bank dreht.
function ns.RoundPass(j)
	local r = ns.round
	if not ns.RoundMine() or r.game ~= "bombe" or j == r.me or not r.S.live[j] or locked(r) then return end
	return send(r, { K.AT + j, r.S.cur })
end
-- Rennen: auf Gobbo g setzen
function ns.RoundRunner(g)
	local r = ns.round
	if ns.RoundMine() and r.game == "rennen" and g >= 1 and g <= K.RUNNERS and not locked(r) then return send(r, { r.S:Runner(g) }) end
end
-- Blackjack: Die Bank gibt und zieht, die anderen nehmen eine Karte, halten oder verdoppeln
local function table_(bank) local r = ns.round return ns.RoundMine() and r.game == "black" and (r.me == K.Bank(r.S)) == bank and r or nil end
function ns.RoundCanDeal() return table_(true) ~= nil end
function ns.RoundDeal() local r = table_(true) if r and not locked(r) then return send(r, { r.S:Give() }) end end
function ns.RoundCard() local r = table_(false) if r and not locked(r) then return send(r, { r.S:Sheet(r.me) }) end end
function ns.RoundCanStay() local r = table_(false) return r ~= nil and r.S.bet[r.me] == 1 end
function ns.RoundStay() if ns.RoundCanStay() and not locked(ns.round) then return send(ns.round, { ns.round.S:Sign(1, ns.round.me) }) end end
function ns.RoundCanDouble() local r = table_(false) return r ~= nil and r.S:CanDouble(r.me) end
function ns.RoundDouble() if ns.RoundCanDouble() and not locked(ns.round) then return send(ns.round, { ns.round.S:Sign(2, ns.round.me), ns.round.S:Sheet(ns.round.me, true) }) end end
function ns.RoundBet(spot)
	local r = ns.round
	if not ns.RoundMine() or r.game ~= "roulette" or r.me == K.Bank(r.S) or spot < 1 or spot > K.PASS or locked(r) then return end
	if not r.S:Fits(r.me, spot) then note("Das kann die Bank nicht mehr auszahlen. Nimm ein anderes Feld.") return end
	return send(r, { r.S:Spot(spot) })
end
function ns.RoundCanSpin() local r = ns.round return r ~= nil and r.state == "play" and r.game == "roulette" and r.me == K.Bank(r.S) and next(r.S.bets) ~= nil end
function ns.RoundSpin() if ns.RoundCanSpin() and not locked(ns.round) then return send(ns.round, { 37 }) end end
function ns.RoundCanHold() local r = ns.round return ns.RoundMine() and r.game == "ein" and #r.S.rolls[r.me] > 0 and r.S:Need(r.me) == r.S:Per() end
function ns.RoundHold() if ns.RoundCanHold() and not locked(ns.round) then return ask(ns.round, 1) end end
-- Wie lange noch, bis Platz i rausgeworfen werden darf? nil, wenn er gar nicht dran ist
function ns.RoundIdle(i)
	local r = ns.round
	if r and K.SEALED[r.game] then return r.state == "play" and not r.bots and i ~= r.me and r.S.live[i] and not r.S.gone[r.me] and r.S.idle[i] >= 2 and 0 or nil end -- sonst geht es ohne ihn weiter
	if not r or r.state ~= "play" or r.bots or i == r.me or not r.S.due[i] or r.S.gone[r.me] then return end
	return math.max(0, K.Idle(r.game) - (GetTime() - r.S.t))
end
function ns.RoundKick(i)
	local r, left = ns.round, ns.RoundIdle(i)
	if not left then return end
	if left > 0 then note(ns.Short(ns.round.seats[i].name) .. " hat noch " .. math.ceil(left) .. " Sekunden.") return end
	if ns.CommLocked() then note("Im Bosskampf geht das nicht.") return end
	if r.guild and ns.Kette.Waits(r, LEAVE + i) then return end
	roll(r, LEAVE + i)
	return true
end
-- alle, deren Zeit um ist
function ns.RoundKickAll() local n = 0 for i in ipairs(ns.round and ns.round.seats or {}) do if ns.RoundIdle(i) == 0 and ns.RoundKick(i) then n = n + 1 end end return n > 0 and n or nil end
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
-- In der Gilde steht der Zug als Zahl in der Liste des Gastgebers: So kommt er bei allen an derselben Stelle an, auch wenn dazwischen einer geht
local ZUG = 800000
local function zugSign(mv)
	local cat, holds = ns.DiceMove(mv)
	local c = { 32, 32 }
	for k, h in ipairs(holds) do c[k] = tonumber(h, 2) end
	return ZUG + cat + 13 * (c[1] + 33 * c[2])
end
zug = function(max)
	local n = max - ZUG - 1
	if n < 0 or n >= 13 * 33 * 33 then return end
	local mv = tostring(n % 13 + 1)
	n = math.floor(n / 13)
	for _, h in ipairs({ n % 33, math.floor(n / 33) }) do
		if h < 32 then local s = "" for b = 4, 0, -1 do s = s .. math.floor(h / 2 ^ b) % 2 end mv = mv .. "." .. s end
	end
	return mv
end
function ns.RoundMove(mv)
	local r = ns.round
	if ns.RoundMine() and r.guild and r.game == "kniffel" then -- zählt erst, wenn er in der Liste steht
		local cat = ns.DiceMove(mv)
		if not cat or cat < 1 or cat > 13 or r.S.card[r.me][cat] then return end
		r.zug = r.S.moves
		roll(r, zugSign(mv))
		fire()
		return true
	end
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
			if e then e.left = true follow(r) if BIG[r.game] then chase(r.id, 8) end end
			if not r.guild then floor = #ns.Roll.log end
			-- Beim Kniffel reist der letzte Zug als Nachricht und kommt nach dem Chat an: erst abwarten, bis ihn alle haben
			local function bye(n)
				if n > 0 and r.game == "kniffel" then for i, s in ipairs(r.seats) do if i ~= r.me and ns.Sending(s.name) then C_Timer.After(0.5, function() bye(n - 1) end) return end end end
				roll(r, LEAVE)
				if r.guild then ns.Kette.Leave(r) end
			end
			bye(20)
			local rest = 0 for i in ipairs(r.seats) do if i ~= r.me and r.S.live[i] then rest = rest + 1 end end
			if r.guild and ns.Kette.Hosting(r.id) and rest > 1 then note("Dein Addon würfelt für die anderen weiter. Lade nicht neu, bis sie fertig sind, sonst ist ihre Runde vorbei.") end
		elseif big(r) then
			if r.guild then ns.Kette.Close(r.id) end
			if r.me == 1 then say(r, "QX", r.id, "end") else tell(r, r.seats[1].name, "QL", r.id) end
		elseif r.me == 1 then
			others(r, function(n) ns.Tell(n, "QX", r.id, "end") end)
			for n in pairs(r.asked or {}) do if not seatOf(r, n) then ns.Tell(n, "QX", r.id, "end") end end
		else ns.Tell(r.seats[1].name, "QL", r.id) end
	end
	fire()
end
function ns.RoundClose() if ns.round and ns.round.state == "over" then ns.round = nil fire() end end

---------------------------------------------------------------- Buchen
-- Jeder bucht nur, was zwischen ihm und dem Sieger liegt, bei Spielen mit Bank zwischen ihm und der Bank.
-- Beim Rennen teilen sich mehrere Sieger jeden Einsatz, auf Kupfer abgerundet.
-- e: { game, stake, seats, me, win, mode, cap }, win: Platz des Siegers oder die Stände, siehe K:Result
local function pair(id, e, i, n)
	local name = e.seats[i]
	local v = n >= 0 and math.floor(n * e.stake * 100 + 1e-6) or -math.floor(-n * e.stake * 100 + 1e-6)
	ns.Deckel.Game(name, id, e.game, v, classOf(name))
	if ns.Probe2.on and name == ns.Probe2.NAME then ns.Probe2.Owe(v) end
end
local function book(id, e, win)
	if e.win then return end
	e.win = win
	if type(win) == "string" and win:sub(1, 1) == "s" then
		local l, won = ns.RoundNets(win), {}
		for _, i in ipairs(l) do won[i] = true end
		for i in ipairs(e.seats) do if i ~= e.me and (won[i] or false) ~= (won[e.me] or false) then pair(id, e, i, (won[e.me] and 1 or -1) / #l) end end
		return
	end
	if type(win) == "string" then
		local net, bank = ns.RoundNets(win), e.bank or 1
		for i in ipairs(e.seats) do
			local v = i ~= e.me and (e.me == bank and -net[i] or i == bank and net[e.me]) or 0
			if v ~= 0 then pair(id, e, i, v / ns.RoundUnit(e.game)) end
		end
		return
	end
	for i in ipairs(e.seats) do if i ~= e.me and (i == win or win == e.me) then pair(id, e, i, win == e.me and 1 or -1) end end
end
-- Kann dieses gemeldete Ergebnis überhaupt sein? Liefert es, 0 heißt „läuft noch"
local function result(e, w)
	if w == "0" then return 0 end
	if K.SHARED[e.game] then
		if type(w) ~= "string" or not w:find("^s%d[%d.]*$") then return end
		local l = ns.RoundNets(w)
		for k, i in ipairs(l) do if i < 1 or i > #e.seats or k > 1 and i <= l[k - 1] then return end end
		return #l > 0 and w == "s" .. table.concat(l, ".") and w or nil
	end
	if not ns.RoundBank(e.game) then w = tonumber(w) return w and w >= 1 and w <= #e.seats and w % 1 == 0 and w or nil end
	if type(w) ~= "string" or not w:find("^n[%d.-]+$") then return end
	local n, black = tonumber(e.mode) or 0, e.game == "black" -- Blackjack: höchstens zwei Einsätze je Hand, gezählt in halben
	local net, sum, top, low = ns.RoundNets(w), 0, (black and 4 or 35) * n, (black and 4 or 1) * n
	for i, v in ipairs(net) do sum = sum + v if v % 1 ~= 0 or i ~= (e.bank or 1) and (v > top or -v > low) then return end end
	if e.low and (net[e.me] or 0) < e.low then return end
	if #net ~= #e.seats or sum ~= 0 or e.cap and -net[e.bank or 1] > e.cap * ns.RoundUnit(e.game) or w ~= "n" .. table.concat(net, ".") then return end
	return w
end
local knows = {} -- [Kennung][Platz]: hat mir das Ergebnis schon selbst gemeldet
settle = function(r)
	if not r.stake then return end
	if r.bots then
		local l = {} for i, s in ipairs(r.seats) do l[i] = s.name end
		book(r.id, { game = r.game, stake = r.stake, seats = l, me = r.me, bank = r.bank }, r.S:Result())
		return
	end
	local e = ns.Mine().rounds[r.id]
	if not e then return end
	book(r.id, e, r.S:Result())
	-- Wer weg ist, erfährt es gleich. Die anderen haben es wohl selbst gesehen: Sie bekommen es nacheinander und nur, wenn sie sich nicht
	-- schon gemeldet haben. Sonst stauen sich zu fünft die Nachrichten, wenn gleich die nächste Runde kommt.
	local function tell(gone) for i, s in ipairs(r.seats) do if i ~= r.me and (r.S.gone[i] or r.S.away[i] or false) == gone and not (knows[r.id] and knows[r.id][i]) then ns.Tell(s.name, "QE", r.id, e.win) end end end
	if BIG[r.game] then -- drei sagen es denen, die weg sind. Wer es sonst verpasst hat, fragt nach.
		local before = 0
		for i = 1, r.me - 1 do if not r.S.gone[i] and not r.S.away[i] then before = before + 1 end end
		if before < 3 and not r.S.gone[r.me] then tell(true) end
		return
	end
	tell(true)
	C_Timer.After(1 + 4 * r.me, function() tell(false) end)
end

-- Wer das Ende nicht gesehen hat, fragt die anderen. votes[Kennung][Platz] = Sieger, running: bis wann es bei einem anderen noch läuft
local votes, running, since = {}, {}, {}
local function among(w, i) if type(w) ~= "string" then return w == i end if w:sub(1, 1) == "s" then for _, k in ipairs(ns.RoundNets(w)) do if k == i then return true end end end return false end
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
local function count(id, e, late, mine)
	local n, lead, best, tie, self, against = #e.seats - 1, nil, 0, false, false, false
	local c = {}
	local own = {}
	for i, w in pairs(votes[id]) do
		c[w] = (c[w] or 0) + 1
		-- wer nur für sich spricht: der Sieger selbst, beim Roulette die Bank oder ein Mitspieler zu ihrem oder seinem Vorteil
		if type(w) == "string" and w:sub(1, 1) == "n" then
			local net, bank = ns.RoundNets(w), e.bank or 1
			if e.me == bank and net[i] > 0 or i == bank and net[e.me] < 0 then own[w] = true end
		elseif among(w, i) then own[w] = true end
	end
	for w, k in pairs(c) do if k > best then lead, best, tie = w, k, false elseif k == best then tie = true end end
	if not lead or tie then return end
	for _, w in pairs(votes[id]) do if w ~= lead then against = true end end
	if (running[id] or 0) > GetTime() then against = true end
	self = best == 1 and own[lead] and not (e.left and n == 1) -- wer zu zweit geht, weiß, wer gewonnen hat
	if mine and self then return end -- läuft sie bei mir noch, glaube ich keinem, der nur für sich spricht
	if among(lead, e.me) and e.left or self and e.cut then return end -- wer gegangen ist, gewinnt nicht. Wer entfernt wurde, glaubt keinem, der nur für sich spricht
	if best * 2 > n and not self then return lead end
	return late and not against and lead or nil
end
local function tellLate(e, w)
	if type(w) == "string" and w:sub(1, 1) == "s" then
		local l, win = ns.RoundNets(w), among(w, e.me)
		note("Nachgetragen: " .. ns.GAME_NAME[e.game] .. " mit der Gruppe, " .. (win and (#l > 1 and "du hast mit anderen gewonnen." or "du hast gewonnen.") or #l > 1 and #l .. " haben gewonnen." or ns.Short(e.seats[l[1]]) .. " hat gewonnen."))
		return
	end
	if type(w) == "string" then
		local v = ns.RoundNets(w)[e.me] / ns.RoundUnit(e.game)
		note("Nachgetragen: " .. ns.GAME_NAME[e.game] .. " mit der Gruppe, du hast " .. (v == 0 and "nichts gewonnen und nichts verloren." or ns.StakeText(math.abs(v) * e.stake) .. (v > 0 and " gewonnen." or " verloren.")))
		return
	end
	note("Nachgetragen: " .. ns.GAME_NAME[e.game] .. " mit der Gruppe, " .. (w == e.me and "du hast gewonnen." or ns.Short(e.seats[w]) .. " hat gewonnen."))
end
-- Ich bin aus einer Runde mit Bank gegangen: Mein Stand mit der Bank ändert sich nicht mehr, den der anderen kenne ich vielleicht nicht (part)
settled = function(r)
	local e = ns.Mine().rounds[r.id]
	if not e or e.win then return end
	e.part = r.S.phase ~= "over" or nil
	book(r.id, e, r.S:Result())
	tellLate(e, e.win)
end
local function decide(id, late)
	local e = ns.Mine().rounds[id]
	if not e or e.win or not votes[id] then return end
	local r = ns.round
	local mine = r and r.id == id and r.state == "play" and r
	local w = count(id, e, late and not mine or mine and BIG[e.game], mine)
	-- Läuft sie bei mir noch, entscheidet der Chat. Nur wenn sich eine Minute nichts rührt und alle anderen dasselbe melden, habe ich etwas verpasst.
	-- In großen Runden reichen drei, wenn keiner widerspricht: Alle zu fragen dauert zu lange.
	if mine then
		local n = 0
		for _, v in pairs(votes[id]) do if v ~= w then return end n = n + 1 end
		if n < (BIG[e.game] and math.min(3, #e.seats - 1) or #e.seats - 1) then return end
	end
	if not w or mine and GetTime() - mine.S.t < 60 then return end
	votes[id] = nil
	if mine then r.S:Finish(w) over(r) fire() return end
	book(id, e, w)
	tellLate(e, w)
end
-- die anderen fragen, wie es ausging. Zu zwanzigst nur vier auf einmal, jedes Mal andere
local turnOf = {}
local function askRound(id, e, skip)
	local l = {}
	for i, n in ipairs(e.seats) do if i ~= e.me and i ~= skip then l[#l + 1] = n end end
	local from = turnOf[id] or 0
	for k = 1, #e.seats > 5 and math.min(4, #l) or #l do ns.Tell(l[(from + k - 1) % #l + 1], "QF", id) end
	turnOf[id] = from + 4
end
-- noch einmal nachfragen, solange es bei einem anderen läuft oder meine eigene Runde klemmt
local function again(id, sec)
	C_Timer.After(sec, function()
		local e = ns.Mine().rounds[id]
		if not e or e.win then return end
		local mine = ns.round and ns.round.id == id and ns.round.state == "play"
		if not mine and (running[id] or 0) <= GetTime() + 1 then askRound(id, e) end
		C_Timer.After(5, function() decide(id, true) end)
		if mine and votes[id] then again(id, 30) end
	end)
end
-- Wer aus einer großen Runde geht, fragt selbst nach: Geht er genau am Ende, sagt es ihm sonst keiner.
chase = function(id, n)
	C_Timer.After(n == 8 and 15 or 120, function()
		local e = ns.Mine().rounds[id]
		if not e or e.win or n == 0 then return end
		again(id, 0) chase(id, n - 1)
	end)
end
-- Eine große Runde um Gold klemmt bei mir: Mir fehlt wohl eine Zeile im Chat. Von selbst meldet sich dort keiner.
ns.On("ROUNDSTART", function(r)
	local e = ns.Mine().rounds[r.id]
	if r.bots or not e or not BIG[r.game] then return end
	local t t = C_Timer.NewTicker(30, function()
		if ns.round ~= r or r.state ~= "play" then t:Cancel() return end
		if GetTime() - r.S.t >= 60 then askRound(r.id, e) end
	end)
end)
local due = {} -- [Kennung] = wann der Nächste gefragt wird: zu zwanzigst nacheinander, bis es feststeht
local function inquire(name)
	for id, e in pairs(ns.Mine().rounds) do
		if not e.win and not (ns.round and ns.round.id == id) then
			for i, n in ipairs(e.seats) do
				if i ~= e.me and n == name then
					local at = #e.seats > 5 and math.max(GetTime(), due[id] or 0) or GetTime()
					due[id] = at + 1.5
					local function go() if not e.win then ns.Tell(name, "QF", id) end end
					if at > GetTime() then C_Timer.After(at - GetTime(), go) else go() end
				end
			end
		end
	end
end
ns.On("CAMEONLINE", inquire)

---------------------------------------------------------------- Nachrichten
local on = {}
local WHY = { no = " macht nicht mit.", dnd = " möchte gerade nicht gestört werden.", busy = " spielt gerade.", nogold = " spielt nicht um Gold.", limit = ": Der Einsatz ist zu hoch.", cool = " möchte gerade keine Einladung." }
-- Einladung prüfen und zeigen. tell(Grund): Absage. risk: so viel kann ich höchstens verlieren, cap: Grenze der Bank
local function invited(from, id, game, mode, stake, cap, tell, guild)
	local mine, risk = lonely(), ns.RoundRisk(game, mode, stake)
	local same = mine and mine.guild == guild and not ns.RoundBank(game) and mine.game == game and mine.mode == mode and mine.stake == stake
	if guild and not ns.db.opts.guildRounds and not same then tell("no") return end
	local why = ns.Refuse(from, risk) or not mine and (ns.RoundLive() or not guild and ns.Rolling()) and "busy" or not guild and not ns.Roll.Together(from) and "busy" or ns.TooMany(from) and "cool"
	if why then tell(why) return end
	local inv = { id = id, game = game, mode = mode, from = from, class = classOf(from), stake = stake, cap = cap, risk = risk, round = true, guild = guild, big = BIG[game], t = GetTime() }
	-- Beide wollen dasselbe Spiel um denselben Einsatz: Der im Alphabet vordere bleibt Gastgeber, der andere kommt dazu. Mit Bank nicht: Da will jeder selbst entscheiden, ob er sie ist
	if same then
		if from < ns.me then ns.RoundJoin(inv) end
		return
	end
	ns.incoming[id] = inv
	C_Timer.After(ns.INVITE_TIME, function() if ns.incoming[id] == inv then ns.DropInvite(id) end end)
	if not guild then ns.AddLine(from, { d = 0, x = ns.Short(from) .. " lädt zur Runde: " .. ns.GameTitle(game, stake), g = game, inv = id }) end -- die Gilde fragt oft, das soll die Chats nicht füllen
	ns.Fire("INVITED", inv)
end
function on.QI(from, id, game, mode, stake)
	if not valid(game, mode) or BIG[game] or ns.incoming[id] or used[id] or ns.Mine().rounds[id] then return end
	local free = stake == nil or stake == ""
	stake = ns.StakeIn(stake)
	if not stake and not free or stake and game == "kniffel" then return end
	invited(from, id, game, mode, stake, nil, function(why) ns.Tell(from, "QN", id, why) end)
end
function on.QN(from, id, why)
	local r = ns.round
	if not r or r.id ~= id or r.me ~= 1 or not r.asked or not r.asked[from] then return end
	r.asked[from] = nil
	if big(r) then r.nope = r.nope + 1 else note(ns.Short(from) .. (WHY[why] or WHY.no)) end
	fire()
end
function on.QJ(from, id)
	local r = ns.round
	if not r or r.id ~= id or r.me ~= 1 then ns.Tell(from, "QX", id, "end") return end
	if seatOf(r, from) then if r.guild then again_(r, from) else ns.Tell(from, "QS", id, names(r)) end return end
	if r.guild and r.state == "start" then return end -- klopft gleich wieder
	local why = r.state ~= "lobby" and "run" or #r.seats >= full(r.game) and "full" or not (r.guild or r.asked[from] and ns.Roll.Together(from)) and "end"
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
	if not r or big(r) then return end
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
	if big(r) or stranger(r) or #r.seats > full(r.game) or r.stake and not ns.CanPay(r.stake) then ns.Tell(from, "QL", id) drop("Die Runde passt für dich nicht mehr, du bist draußen.") return end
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
	if not i or not n or r.guild or r.game ~= "kniffel" or r.state ~= "play" and r.state ~= "start" or r.S and n <= r.S.moves or n > 99 then return end
	r.moves = r.moves or {}
	r.moves[n] = { i = i, mv = mv }
	if r.S then moves(r) end
end
ns.On("ROUNDSTART", function(r) if r.moves then moves(r) end end)
function on.QE(from, id, w)
	local e = ns.Mine().rounds[id]
	w = e and result(e, w)
	if not w then return end
	local i for k, n in ipairs(e.seats) do if n == from then i = k end end
	if not i or i == e.me then return end
	if w ~= 0 then knows[id] = knows[id] or {} knows[id][i] = true end
	if e.win then return end
	if w == 0 then running[id] = GetTime() + 45 again(id, 45) return end
	if w == e.me and not e.left then pair(id, e, i, 1) end -- er sagt selbst, dass er mir etwas schuldet
	local first = not votes[id]
	votes[id] = votes[id] or {}
	votes[id][i] = w
	decide(id)
	if first and votes[id] then askRound(id, e, i) end
	if ns.round and ns.round.id == id then again(id, 30) else C_Timer.After(60, function() decide(id, true) end) end
end
function on.QF(from, id)
	local e = ns.Mine().rounds[id]
	if not e then return end
	local r = ns.round
	if e.part or not e.win and not (r and r.id == id) then return end -- weiß es selbst nicht
	for _, n in ipairs(e.seats) do if n == from then ns.Tell(from, "QE", id, e.win or 0) end end
end
function ns.OnRound(from, cmd, ...) if on[cmd] and (...) then on[cmd](from, ...) end end

---------------- Große Runden: dieselben Zeichen über den Gruppenkanal. Alle hören alles, darum steht dabei, wen es angeht.
local grp = {}
local origin -- Kennung der Gilde, wenn die Nachricht über sie kam, sonst nil
local seen = {} -- [Kennung] = welchen Ruf ich schon bekommen habe
function grp.QI(from, id, game, mode, stake, cap, call)
	call = tonumber(call)
	if not (BIG[game] or origin) or not valid(game, mode) or not call or (seen[id] or 0) >= call or ns.incoming[id] or used[id] or ns.Mine().rounds[id] then return end
	if ns.round and ns.round.id == id then return end
	local free = stake == nil or stake == ""
	stake, cap = ns.StakeIn(stake), ns.StakeIn(cap)
	if not free and not stake or stake and ns.RoundBank(game) and not (cap and cap >= ns.RoundBank(game) * stake) then return end
	if origin and not free then return end -- mit der Gilde nie um Gold
	seen[id] = call
	local guild = origin
	invited(from, id, game, mode, stake, stake and ns.RoundBank(game) and cap or nil, function(why) if guild then ns.Tell(from, "QN", id, why) else ns.TellGroup("QN", id, why) end end, guild)
end
grp.QN = on.QN
grp.QL = on.QL
function grp.QJ(from, id)
	if not hosted[id] then return end
	local r = ns.round
	if not r or r.id ~= id then ns.TellGroup("QX", id, "end", from) return end
	if seatOf(r, from) then post(r) return end
	if r.state == "start" then return end -- klopft gleich wieder
	local why = r.state ~= "lobby" and "run" or #r.seats >= full(r.game) and "full" or not ns.Roll.Together(from) and "end"
	if why then ns.TellGroup("QX", id, why, from) return end
	r.asked[from] = nil
	r.seats[#r.seats + 1] = { name = from, class = classOf(from) }
	post(r)
	fire()
end
-- name: nur der ist gemeint, "-": wer eingeladen ist und nicht mitmacht
function grp.QX(from, id, why, name)
	if name == "-" then local i = ns.incoming[id] if i and i.round and i.from == from then ns.DropInvite(id) end return end
	if name and name ~= ns.me then return end
	on.QX(from, id, why)
end
-- Liste vom Gastgeber, in Stücken. try > 0: Es geht los, alle bestätigen im Chat
local ghost = 0
function grp.QS(from, id, rev, try, p, n, list)
	rev, try, p, n = tonumber(rev), tonumber(try), tonumber(p), tonumber(n)
	if not rev or not try or not p or not n or not (p >= 1 and p <= n and n <= 8 and p % 1 == 0) then return end
	local r = waiting(from, id)
	if not r then -- ich bin gegangen, stehe aber noch drauf
		if not (ns.round and ns.round.id == id) and not used[id] and ("," .. (list or "") .. ","):find("," .. ns.me .. ",", 1, true) and GetTime() - ghost > 2 then ghost = GetTime() if origin then ns.Tell(from, "QL", id) else ns.TellGroup("QL", id) end end
		return
	end
	if not big(r) or r.guild ~= origin then return end
	r.word = GetTime()
	if rev < (r.rev or 0) or r.done == rev then return end
	if rev ~= r.rev then r.rev, r.parts = rev, {} end
	r.parts[p] = list or ""
	for k = 1, n do if not r.parts[k] then return end end
	r.done = rev
	local all = seated(from, table.concat(r.parts, ","))
	local me
	for i, s in ipairs(all) do if s.name == ns.me then me = i end end
	if not me then if r.state ~= "join" then drop("Du bist nicht mehr in der Runde.") end return end
	r.seats, r.me = all, me
	-- um Gold müssen sich alle kennen. Kennt sich einer nicht mit einem, der schon sitzt, geht der Neue
	if r.stake then
		for i = 1, me - 1 do
			if not ns.CanTalk(all[i].name) then
				ns.TellGroup("QL", id)
				drop(ns.Short(all[i].name) .. " ist nicht in deiner Gilde und kein Freund. Um Gold müssen sich alle kennen.")
				return
			end
		end
	end
	if try == 0 then r.state = "lobby" fire() return end
	if r.state == "start" and r.try == try then return end
	if r.stake and not ns.CanPay(ns.RoundRisk(r.game, r.mode, r.stake)) then ns.TellGroup("QL", id) drop("Du hast nicht mehr genug Gold dabei und bist raus aus der Runde.") return end
	r.state, r.try = "start", try
	if r.guild then ns.Kette.Join(r) end
	roll(r, ready(r))
	-- in der Gilde sagt der Gastgeber, wenn es nichts wird
	C_Timer.After(45, function() if not r.guild and ns.round == r and r.state == "start" and r.try == try then back(r) end end)
	pump()
	fire()
end
-- über die Gilde oder von einem aus der Gilde geflüstert
function ns.OnGuildRound(from, t)
	local fn = ns.Kette.on[t[1]] or t[1] == "QJ" and on.QJ or (t[1] == "QI" or t[1] == "QS" or t[1] == "QX") and grp[t[1]]
	if not fn or not t[2] or not ns.CanTalk(from) then return end
	origin = ns.guildKey
	local ok, err = pcall(fn, from, unpack(t, 2, 8))
	origin = nil -- auch nach einem Fehler, sonst hielte ich die nächste Nachricht aus der Gruppe für eine aus der Gilde
	if not ok and geterrorhandler then geterrorhandler()(err) end
end
-- Der Gastgeber ist weg, oder ich höre nichts mehr von ihm
function ns.RoundHostGone(r, text)
	if ns.round ~= r or r.state == "over" then return end
	ns.Kette.Close(r.id)
	drop(text or ns.Short(r.seats[1].name) .. " ist weg. Ohne Gastgeber würfelt hier niemand, die Runde ist vorbei.")
end
ns.On("RELOGGED", function(name)
	local r = ns.round
	if not r or not r.guild or r.state == "over" or r.state == "play" then return end
	if r.me ~= 1 and r.seats[1].name == name then ns.RoundHostGone(r) elseif r.me == 1 and seatOf(r, name) then out(r, name, " ist weg.") end
end)
ns.On("GUILD", function() local r = ns.round if r and r.guild and r.guild ~= ns.guildKey and r.state ~= "over" then ns.Kette.Close(r.id) drop("Du bist nicht mehr in der Gilde, die Runde ist für dich vorbei.") end end)
function ns.OnGroup(from, t) if grp[t[1]] and t[2] then grp[t[1]](from, unpack(t, 2, 8)) end end

---------------- Verschlossene Pläne, siehe Geheim.lua
-- r.vow = { nr, code, parts, mark }: mein Plan für diesen Zug. Mit dem ersten „Fertig" steht er fest.
function ns.RoundCanPlan()
	local r = ns.round
	return r ~= nil and r.state == "play" and K.SEALED[r.game] ~= nil and r.S.phase == "play" and r.S.stage == "plan" and r.S.due[r.me] == true and not (r.vow and r.vow.nr == r.S.nr)
end
local tend
function ns.RoundPlan(code)
	local r = ns.round
	if not ns.RoundCanPlan() or not r.S:Legal(r.me, code) then return end
	if r.bots then r.S:Plan(r.me, code, GetTime(), math.random(1000)) over(r) fire() return true end
	if locked(r) or r.S:PlanLeft(GetTime()) <= 0 then return end
	local v = { nr = r.S.nr, code = code, parts = K.SealParts(r.game, code) }
	v.mark = K.SealMark(r.id, v.nr, r.me, v.parts)
	r.vow = v
	tend(r)
	fire()
	return true
end
-- Lügenbecher. ns.RoundMoment: ändert sich mit jeder neuen Aufgabe. r.said = { at, max }: meine Ansage zu diesem Zeitpunkt, sie steht erst, wenn sie im Chat ankommt
local function moment(S) return S.nr .. "." .. S.bids end
function ns.RoundMoment() local S = ns.round.S return moment(S) .. S.stage end
function ns.RoundCanSay()
	local r = ns.round
	return r ~= nil and r.state == "play" and r.game == "becher" and r.S.phase == "play" and r.S.stage == "say" and r.S.due[r.me] == true and not (r.said and r.said.at == moment(r.S))
end
local function speak(max, fn)
	local r = ns.round
	if r.bots then fn(r.S) over(r) fire() return true end
	if locked(r) or r.S:PlanLeft(GetTime()) <= 0 then return end
	r.said = { at = moment(r.S), max = max }
	tend(r)
	fire()
	return true
end
function ns.RoundBid(c, f) local r = ns.round if ns.RoundCanSay() and r.S:CanBid(r.me, c, f) then return speak(r.S:BidSign(c, f), function(S) S:Bid(r.me, c, f, GetTime()) end) end end
function ns.RoundLiar() local r = ns.round if ns.RoundCanSay() and r.S.bid then return speak(r.S:LiarSign(), function(S) S:Liar(r.me, GetTime()) end) end end
-- Meine Würfel in dieser Runde. Von den anderen weiß ich nichts, bis sie aufdecken.
function ns.RoundDice()
	local r = ns.round
	local S = r and r.S
	if not S or r.game ~= "becher" or not S.inn or not S.inn[r.me] or S.stage == "plan" then return end
	local code = r.bots and S.plan[r.me] or r.vow and r.vow.nr == S.nr and r.vow.code
	return code and K.BecherDice(S, r.me, code) or nil
end
-- Mein Stand passt nicht zu dem der anderen: aufhören. Wie es ausging, sagen sie mir.
local function astray(r)
	local e = ns.Mine().rounds[r.id]
	if e then e.cut = true chase(r.id, 8) end
	if not r.guild then floor = #ns.Roll.log end
	roll(r, LEAVE)
	if r.guild then ns.Kette.Leave(r) end
	drop("Eure Stände passen nicht mehr zusammen. Die Runde ist für dich beendet." .. (r.stake and " Das Ergebnis kommt von den anderen." or ""))
end
-- Was gerade zu tun ist: verschließen, aufdecken, für Stumme weitermachen
tend = function(r)
	local S, now, me = r.S, GetTime(), r.me
	if S.broken then astray(r) return end
	if r.state ~= "play" or r.left or not S.live[me] and not next(S.live) or ns.CommLocked() then return end
	local v = r.vow and r.vow.nr == S.nr and r.vow
	-- eine Zeile in den Chat, nach fünf Sekunden noch einmal, falls sie nie ankam
	r.lined = r.lined or {}
	local function line(max) if now - (r.lined[max] or -9) > 5 and not (r.guild and ns.Kette.Waits(r, max)) then r.lined[max] = now roll(r, max) end end
	if S.due[me] then
		if S.stage == "plan" then
			if v then line(S:SealSign(S:NextNum(me, v.mark))) elseif S:PlanLeft(now) < 0 then line(S:SkipSign(me)) end
		elseif S.stage == "say" then
			if r.said and r.said.at == moment(S) then line(r.said.max) elseif S:PlanLeft(now) < 0 then line(S:SkipSign(me)) end
		elseif v then
			for k = 1, 3 do if not (S.part[me] and S.part[me][k]) then line(S:OpenSign(k, v.parts[k])) end end
		else line(S:SkipSign(me)) end -- nach dem Neuladen weiß ich meinen Plan nicht mehr
	end
	if S.gone[me] then return end
	-- der Reihe nach, damit es nicht alle zugleich tun. In der Gilde macht es der Gastgeber, bei den anderen dauert es, bis die Zeile da ist
	local rank = 0
	for i = 1, me - 1 do if not S.gone[i] and not S.away[i] and not S.due[i] then rank = rank + 1 end end
	if S:SkipIn(now) + rank * (r.guild and 5 or 0.5) < 0 and not (r.guild and ns.Kette.Behind(r)) and now - (r.skipAt or 0) > 5 then
		r.skipAt = now
		local who = {} for i in pairs(S.due) do if i ~= me then who[#who + 1] = i end end
		for _, i in ipairs(who) do local max = S:SkipSign(i) if not (r.guild and ns.Kette.Waits(r, max)) then roll(r, max) end end
	end
end
ns.On("ROUNDSTART", function(r)
	if not K.SEALED[r.game] or r.bots then return end
	local t t = C_Timer.NewTicker(0.5, function() if ns.round ~= r or r.state ~= "play" then t:Cancel() return end tend(r) end)
end)
ns.On("ROLLSEEN", function() local r = ns.round if r and K.SEALED[r.game] and not r.bots and r.state == "play" then tend(r) end end)

---------------------------------------------------------------- Chatfenster
-- Ziel, Feld, Einsatz, „bereit", „ich gehe", „raus mit Platz n" sind keine Würfe. Zu zwanzigst wäre der Chat sonst voll davon.
function ns.RoundHides(text)
	local r = ns.round
	if not r or r.bots or r.guild or not BIG[r.game] then return false end
	local who, _, lo, max = ns.Roll.Parse(text)
	if not who or lo ~= 1 or not seatOf(r, ns.Full(who)) then return false end
	return max > K.AT and max <= K.AT + 2 * K.PASS or max >= LEAVE and max <= READY + 6000 or K.SealRange(r.game, max) or false
end
local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
if addFilter then pcall(addFilter, "CHAT_MSG_SYSTEM", function(_, _, text) return ns.RoundHides(text) end) end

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
	if e then e.left = true if BIG[r.game] then chase(r.id, 8) end end
	-- in großen Runden kann bis zum Zeichen im Chat noch eine Kugel rollen: dort sagen es immer die anderen
	if #l == 1 and r.S.live[r.me] and not BIG[r.game] then finishAs(r, l[1]) fire() return end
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
	if not r or r.bots or r.guild or r.state == "over" then return end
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
			if before == 2 and r.S.live[r.me] and BIG[r.game] then -- nach den Regeln: ein offener Einsatz zählt vielleicht noch
				for _, i in ipairs(left_(r)) do if r.S.live[i] and r.S.phase == "play" then r.S:Gone(i, "gone") end end
				over(r) fire() return
			end
			if before == 2 and r.S.live[r.me] then finishAs(r, r.me) fire() return end -- alle anderen sind weg, die Gruppe hat sich aufgelöst
			local e = ns.Mine().rounds[r.id]
			if e then e.cut = true if BIG[r.game] then chase(r.id, 8) end end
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
	if not r or r.bots or r.guild or r.state ~= "play" then regroup() return end
	r.left = true
	-- vielleicht war nur die Instanzgruppe gemeint: erst nachsehen
	C_Timer.After(0.5, function()
		if ns.round ~= r or r.state ~= "play" then return end
		if alone(r) then walked(r) else r.left = nil end
	end)
end
local function throwing(who)
	local r = ns.round
	local i = r and not r.bots and not r.guild and r.state == "play" and type(who) == "string" and (seatOf(r, ns.Full(who)) or seatOf(r, ns.UnitFull(who)))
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
local PLAYER = { "Gobbo", "Gobbi", "Gobbine", "Gobbel", "Gobbert", "Gobbela", "Gobbold", "Gobbika", "Gobbinchen", "Gobbart", "Gobbolin", "Gobbette", "Gobbrian", "Gobbine II", "Gobbax", "Gobbeline", "Gobbur", "Gobbilla", "Gobbster" }
local CLASS = { "MAGE", "ROGUE", "WARLOCK", "HUNTER", "DRUID", "PALADIN", "SHAMAN", "WARRIOR" } -- nur für die Farbe ihrer Ringe
local WISH = {} -- [Platz] = Lieblingsfeld beim Roulette
local BRAIN = { arena = "ArenaPlan", spur = "SpurPlan", rallye = "RallyePlan" }
local function think(r, i)
	local S, now = r.S, GetTime()
	if r.game == "becher" then
		if S.stage == "plan" then S:Plan(i, math.random(8000) - 1, now, math.random(1000)) return end
		local c, f = K.BecherMove(S, i, r.hard, K.BecherDice(S, i, S.plan[i]))
		if c then S:Bid(i, c, f, now) else S:Liar(i, now) end
		return
	end
	if BRAIN[r.game] then S:Plan(i, K[BRAIN[r.game]](S, i, r.hard), now, math.random(1000)) return end
	if r.game == "bombe" then
		local l = {} for j = 1, S.n do if j ~= i and S.live[j] then l[#l + 1] = j end end
		S:Entry(i, 1, K.AT + l[math.random(#l)], now)
		if S.turn == i then S:Entry(i, math.random(S.cur), S.cur, now) end
		return
	end
	if r.game == "roulette" then
		if i == K.Bank(S) then S:Entry(i, math.random(37), 37, now) return end
		WISH[i] = WISH[i] and math.random(3) > 1 and WISH[i] or math.random(3) == 1 and math.random(37) or 37 + math.random(12)
		if not S:Fits(i, WISH[i]) then WISH[i] = K.PASS end
		S:Entry(i, 1, S:Spot(WISH[i]), now)
		return
	end
	if r.game == "rennen" then S:Entry(i, 1, S:Runner(math.random(K.RUNNERS)), now) return end
	if r.game == "black" then
		if i == K.Bank(S) then S:Entry(i, math.random(S:Give()), S:Give(), now) return end
		local p, d = K.Points(S.hand[i]), K.Points(S.dealer)
		if (p == 11 or p == 10 and d < 10) and S:CanDouble(i) then S:Entry(i, 1, S:Sign(2, i), now) return end -- die Karte kommt beim nächsten Mal
		if S.bet[i] == 1 and (p >= 17 or p >= 12 and d <= 6) then S:Entry(i, 1, S:Sign(1, i), now) return end
		S:Entry(i, math.random(S:Sheet(i)), S:Sheet(i), now)
		return
	end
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
-- o: { n = wie viele, hard = denken sie voraus }, nur in den Spielen mit geheimen Plänen
function ns.RoundBotsMax() return ns.Probe2.on and #ns.Probe2.NAMES or #PLAYER end
function ns.RoundBots(game, mode, stake, o)
	if not valid(game, mode) then return end
	if ns.RoundLive() then note("Du bist schon in einer Runde.") return end
	stake = ns.Probe2.on and game ~= "kniffel" and ns.ParseStake(stake) or nil
	local r = { id = ns.NewId(), game = game, mode = mode, stake = stake, bots = true, state = "start", me = 1, try = 0, seats = { { name = ns.me, class = ns.myClass } } }
	-- in Spielen mit Bank ist es einer von ihnen
	if ns.RoundBank(game) then r.bank, r.cap = 2, stake and stake * 100 or nil end
	r.opt, r.hard = o, o and o.hard
	for i = 1, o and o.n and math.min(o.n, ns.RoundBotsMax()) or BIG[game] and game ~= "black" and 7 or 3 do r.seats[i + 1] = { name = ns.Probe2.on and ns.Probe2.NAMES[i] or PLAYER[i], class = ns.Probe2.on and "WARRIOR" or CLASS[i % #CLASS + 1], bot = true } end
	ns.round = r
	local tick
	local due, lava = {}, nil
	C_Timer.After(0.6, function() if ns.round == r then begin(r, math.random(#r.seats), GetTime()) fire() end end)
	tick = C_Timer.NewTicker(0.2, function()
		if ns.round ~= r or r.state == "over" then tick:Cancel() return end
		if r.state ~= "play" or GetTime() < (r.wait or 0) then return end
		if r.S.wait then -- alle stehen, kurz zittern
			lava = lava or GetTime() + 1
			if GetTime() >= lava then lava = nil r.S:Entry(1, math.random(K.LAVA), K.LAVA, GetTime()) over(r) fire() end
			return
		end
		for i = 2, #r.seats do
			if not r.S.due[i] then due[i] = nil
			elseif not due[i] then due[i] = GetTime() + 0.5 + math.random() * (BIG[game] and game ~= "bombe" and (game == "black" and 1.5 or 3) or 0.8)
			elseif GetTime() >= due[i] then due[i] = nil think(r, i) over(r) fire() break end
		end
	end)
	fire()
	return true
end
