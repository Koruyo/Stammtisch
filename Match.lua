-- Stammtisch – Match: Einladungen, Spielregeln, Trainingsbot, Wertung
local _, ns = ...

ns.matches = {}  -- [spiel] = laufende Partie (je Spiel eine, beide gleichzeitig möglich)
ns.pending = {}  -- [spiel] = eigene Einladung, die noch offen ist
ns.accepting = {} -- [spiel] = angenommen, warte auf Start
ns.incoming = {} -- [id] = eingehende Einladung
local done = {}  -- beendete Partien
local INVITE_TIME = 90
ns.INVITE_TIME = INVITE_TIME

-- Um Gold geht alles, was sich nicht mit einem umgeschriebenen Addon sicher gewinnen lässt
ns.GOLD = { ttt = true, ssp = true, vier = true, dame = true, murmel = true, schub = true, schach = true, raub = true, kniffel = true, hoch = true, tod = true, muenze = true }
function ns.GameTitle(game, stake, srv) return ns.GAME_NAME[game] .. (srv and " mit /roll" or "") .. (stake and " um " .. ns.StakeText(stake) or "") end

-- Glücksspiele haben keine Punkte
function ns.MyRating(game) local s = ns.MyRecord()[game] return s and s.r or 1000 end

local function newId() return string.format("%x%x", math.random(4096, 65535), math.random(4096, 65535)) end

local function validMode(game, mode)
	for _, m in ipairs(ns.MODES[game] or {}) do if m.id == mode then return true end end
end
function ns.ModeName(game, mode)
	for _, m in ipairs(ns.MODES[game]) do if m.id == mode then return m.name end end
	return ""
end

---------------------------------------------------------------- Wertung (Elo)
local function elo(mine, theirs, res)
	local expected = 1 / (1 + 10 ^ ((theirs - mine) / 400))
	local score = (res + 1) / 2
	local d = 28 * (score - expected)
	d = (d >= 0) and math.floor(d + 0.5) or -math.floor(-d + 0.5)
	if res > 0 and d < 1 then d = 1 end
	return d
end

local function finish(m, res, reason)
	if m.state == "over" then return end
	if m.fate then -- steht schon fest und ist gebucht, egal wie es endet: Glücksspiele, und Schere Stein Papier um Gold nach dem letzten Zug
		if res ~= m.fate then reason = "Das Ergebnis stand schon fest." end
		res = m.fate
	end
	m.state, m.result, m.reason = "over", res, reason
	m.overAt = GetTime()
	done[m.id] = true
	m.asked = nil
	ns.Mine().live[m.id] = nil
	if not m.bot and res and not ns.GAMBLE[m.game] and not ns.IsTest(m.opp) then ns.AddDuel(m.opp, m.game, res, m.oppClass) end
	if m.stake and not m.fate then
		-- ohne Ergebnis schuldet keiner etwas, es wird nur gezählt
		if res == 1 or res == -1 then ns.Deckel.Game(m.opp, m.id, m.game, res * m.stake * 100, m.oppClass)
		elseif not res and (m.moves > 0 or m.fell) then ns.Deckel.Void(m.opp) end
	end
	-- Bestenliste: nur Partien innerhalb derselben Gilde
	if m.rated and res and m.guild == ns.guildKey then
		local rec = ns.MyRecord()
		local s = rec[m.game]
		m.delta = elo(m.myRating, m.oppRating, res)
		m.delta = math.max(m.delta, 100 - s.r)
		s.r = s.r + m.delta
		if res > 0 then
			s.w, s.s = s.w + 1, s.s + 1
			if s.s > s.b then s.b = s.s end
		elseif res < 0 then s.l, s.s = s.l + 1, 0
		else s.d = s.d + 1 end
		rec.v = math.max(ns.Now(), rec.v + 1)
		m.streak = s.s
		ns.BroadcastMyRecord()
		ns.Fire("RECORDS")
	end
	ns.Fire("OVER", m)
	ns.Fire("MATCH", m.game)
end

function ns.CloseMatch(game)
	local m = ns.matches[game]
	if m and m.state == "over" then
		ns.matches[game] = nil
		ns.Fire("MATCH", game)
	end
end

---------------------------------------------------------------- Auswürfeln, wer anfängt (nur gegen echte Spieler)
-- Wer beginnt, wird beim Start ausgelost und steht in m.beg. Die Augen entstehen auf beiden Seiten aus der
-- Nummer der Partie (um Gold: aus dem gemeinsamen Schlüssel), deshalb sehen beide dieselben Würfel und müssen nichts abgleichen. Es wird nur
-- mitgeteilt, wer schon geklickt hat.
local ROLL_TIME, SHOW_TIME = 1.45, 1.7
ns.AUTO_ROLL = 12 -- wer nicht klickt, hält den anderen nicht auf
local later = {}
local function pips(m)
	local h = 7
	for i = 1, #m.rnd do h = (h * 31 + m.rnd:byte(i)) % 1000003 end
	local function pick(n) h = (h * 1103 + 12345) % 1000003 return math.floor(h / 7) % n end
	local rounds = {}
	if pick(6) == 0 then local t = pick(6) + 1 rounds[1] = { t, t } end
	local lo = pick(5) + 1
	local hi = lo + 1 + pick(6 - lo)
	rounds[#rounds + 1] = m.beg == 1 and { hi, lo } or { lo, hi }
	return rounds
end
local function endRoll(m)
	if m.roll ~= nil and m.state == "play" then
		m.roll, m.wait, m.lastAction = nil, 0, GetTime()
		ns.Fire("ROLLEND", m)
		ns.Fire("MATCH", m.game)
		if m.early then later.moves(m) elseif m.turn == 1 then ns.Fire("YOURTURN", m) end
	end
end
local both
both = function(m, n)
	local r = m.roll
	if not r or m.state ~= "play" or r.round ~= n or r.fell[1] < n or r.fell[2] < n or r.done == n then return end
	-- erst wenn beide Würfel liegen
	local left = math.max(r.busy[1], r.busy[2]) - GetTime()
	if left > 0 then C_Timer.After(left, function() if m.roll == r then both(m, n) end end) return end
	r.done = n
	if n < #r.dice then
		ns.Fire("ROLLTIE", m)
		C_Timer.After(1.1, function() if m.roll == r and m.state == "play" then later.round(m, n + 1) end end)
	else
		ns.Fire("ROLLED", m)
		C_Timer.After(SHOW_TIME, function() if m.roll == r then endRoll(m) end end)
	end
end
-- aim: Richtung, wenn der Würfel aus der Hand geworfen wurde. Dann dauert der Flug, bis die Oberfläche Landed meldet.
local function thrown(m, who, aim)
	local r = m.roll
	r.fell[who] = r.round
	r.busy[who] = GetTime() + (aim and ns.TOSS_MAX or ROLL_TIME)
	ns.Fire("THROW", m, who, r.dice[r.round][who], aim)
	both(m, r.round)
end
function ns.Landed(m, who)
	local r = m.roll
	if not r or r.fell[who] < r.round then return end
	r.busy[who] = math.min(r.busy[who], GetTime())
	both(m, r.round)
end
later.round = function(m, n)
	local r = m.roll
	r.round = n
	ns.Fire("ROLLROUND", m)
	if r[2] >= n then thrown(m, 2, r.aim) end
	C_Timer.After(ns.AUTO_ROLL + 3, function() if m.roll == r and m.state == "play" and r.round == n and r[2] < n then r[2] = n thrown(m, 2) end end)
	C_Timer.After(ns.AUTO_ROLL, function() if m.roll == r and r.round == n then ns.Throw(m, ns.HandAim and ns.HandAim(m)) end end)
end
function ns.RollOff(m)
	m.wait = math.huge -- bis dahin zieht niemand
	m.roll = { 0, 0, dice = pips(m), round = 1, fell = { 0, 0 }, busy = { 0, 0 } }
	C_Timer.After(0.05, function() if m.roll and m.state == "play" then later.round(m, 1) end end)
end
-- aim: Richtung aus der Hand, nil beim kurzen Klick. 1.0 übergeht das zusätzliche Feld.
function ns.Throw(m, aim)
	local r = m.roll
	if not r or m.state ~= "play" or r[1] >= r.round then return end
	r[1] = r.round
	ns.Tell(m.opp, "W", m.id, r.round, aim)
	thrown(m, 1, aim)
	return true
end

---------------------------------------------------------------- Partie starten
-- gold: { stake = Einsatz, key = gemeinsamer Zufall, host = ich habe eingeladen }, stake und key nur um Gold
local function myFate(plan, host) return (plan.win == "h") == (host or false) and 1 or -1 end
local agree -- Startabsprache mit /roll, steht weiter unten
local function start(game, mode, id, opp, iBegin, myRating, oppRating, class, level, gold)
	local m = {
		id = id, rnd = gold and gold.key or id, stake = gold and gold.stake, host = gold and gold.host, game = game, mode = mode, state = "play", opp = opp, bot = (opp == "BOT"), level = opp == "BOT" and (level or "h") or nil,
		oppName = opp == "BOT" and "Gobbo" or ns.Short(opp),
		oppClass = class, myRating = myRating or 1000, oppRating = oppRating or 1000,
		rated = opp ~= "BOT" and not ns.GAMBLE[game] and ns.IsMember(opp), guild = ns.guildKey, moves = 0, startedAt = GetTime(), lastAction = GetTime(),
	}
	if ns.GAMBLE[game] then
		m.host = m.bot or m.host or false
		m.srv = gold and gold.srv or nil
		m.plan = ns.Gamble.Plan(game, mode, m.rnd, m.srv)
		iBegin = (m.plan.first == "h") == m.host
		if m.srv then
			m.at = #ns.Roll.log -- ab hier zählen die Würfe im Chat
			m.sync = not m.bot and not ns.IsTest(opp) or nil -- erst müssen sich beide über den Anfang einig sein
		elseif m.stake then
			m.fate = myFate(m.plan, m.host)
			ns.Deckel.Game(opp, id, game, m.fate * m.stake * 100, class)
		end
	end
	if game ~= "ssp" then
		m.turn = iBegin and 1 or 2
		m.beg = m.turn
		m.myMark, m.oppMark = iBegin and "x" or "o", iBegin and "o" or "x"
		ns.Rules[game].init(m)
	else
		m.round, m.score, m.phase = 1, { 0, 0 }, "pick"
		m.hashes, m.reveals, m.history = {}, {}, {}
		m.target = tonumber(mode)
	end
	ns.matches[game] = m
	ns.pending[game], ns.accepting[game] = nil, nil
	if not m.bot and game ~= "ssp" and not ns.GAMBLE[game] then ns.RollOff(m) end
	ns.Fire("START", m)
	ns.Fire("MATCH", game)
	if m.plan and not m.bot and m.turn == 1 and not m.sync then ns.Fire("YOURTURN", m) end
	if m.sync then agree(m) end
	if m.bot then ns.BotThink(m) end
	return m
end

-- Mit /roll geht nur eine Partie auf einmal, sonst zählte ein Wurf doppelt
local function rolling(game)
	if ns.RoundRolls() then return true end -- eine Runde mit der Gruppe, siehe Round.lua
	for _, g in ipairs(ns.PLAY) do
		local m = ns.matches[g]
		if g ~= game and (m and m.srv and m.state == "play" or ns.accepting[g] and ns.accepting[g].srv) then return true end
	end
end
local function stopRolls(game) for _, g in ipairs(ns.PLAY) do if g ~= game and ns.pending[g] and ns.pending[g].srv then ns.CancelInvite(g) end end end
ns.NewId, ns.Rolling, ns.StopRolls = newId, rolling, stopRolls
local ONE = "Mit /roll geht nur eine Partie auf einmal."
-- srv nil: wie eingestellt
local function wants(game, srv) if srv == nil then srv = ns.db.opts.srvRoll end return ns.GAMBLE[game] and srv and true or nil end

ns.LEVELS = { e = "Leicht", h = "Schwer" }
function ns.StartBot(game, level)
	if ns.matches[game] and ns.matches[game].state == "play" then return end
	local srv = wants(game)
	if srv and rolling(game) then ns.Fire("NOTICE", ONE) return end
	if ns.pending[game] then ns.CancelInvite(game) end
	if srv then stopRolls(game) end
	start(game, ns.db.opts.mode[game], newId(), "BOT", math.random(2) == 1, nil, nil, nil, level, { srv = srv })
end

---------------------------------------------------------------- Einladungen
function ns.Busy(game)
	local m = ns.matches[game]
	return (m and m.state == "play") or ns.accepting[game] ~= nil
end

local paused = {} -- [Name] oder "*" für alle: bis wann nicht wieder fragen
-- Einsatz prüfen, bevor etwas rausgeht. Liefert den Einsatz oder nil und den Grund.
local function checkStake(game, to, stake)
	stake = ns.ParseStake(stake)
	if not stake or not ns.GOLD[game] then return nil, "Das geht nicht um Gold." end
	if not ns.db.opts.goldOn then return nil, "Goldspiele sind bei dir ausgeschaltet." end
	if to and not ns.Supports(to) then return nil, ns.Short(to) .. " braucht dafür Stammtisch 1.1." end
	if not ns.IsTest(to) and not ns.CanPay(stake) then return nil, "So viel Gold hast du nicht dabei." end
	return stake
end
-- to = nil: offene Herausforderung an alle, wer zuerst annimmt, spielt. stake: Einsatz in Silber, srv: mit /roll
function ns.Invite(game, to, mode, stake, srv)
	srv = wants(game, srv)
	if not to and not ns.guildKey then
		ns.Fire("NOTICE", "Du bist in keiner Gilde. Lade einen Freund ein oder übe gegen den Bot.")
		return
	end
	if to and not ns.CanTalk(to) then
		ns.Fire("NOTICE", ns.Short(to) .. " ist nicht in deiner Gilde. Füge ihn als Freund hinzu.")
		return
	end
	if ns.Busy(game) then
		ns.Fire("NOTICE", "Beende erst deine laufende Partie.")
		return
	end
	local asked
	if to and ns.GAMBLE[game] and not ns.Supports(to) then ns.Fire("NOTICE", ns.Short(to) .. " braucht dafür Stammtisch 1.1.") return end
	if stake then
		local why
		stake, why = checkStake(game, to, stake)
		if not stake then ns.Fire("NOTICE", why) return end
	end
	if srv then
		if rolling(game) then ns.Fire("NOTICE", ONE) return end
		if to and not ns.Roll.CanSee(to, stake) then ns.Fire("NOTICE", stake and ns.Roll.FARGOLD or ns.Roll.FAR) return end
		if not to and not IsInGroup() then ns.Fire("NOTICE", "Mit /roll kannst du nur deine Gruppe fragen, oder jemanden direkt fordern, der neben dir steht.") return end
	end
	if stake or ns.GAMBLE[game] then
		if not to then -- nie in den Gildenkanal, nur an die, die es können
			asked = {}
			for _, q in ipairs(ns.OnlinePlayers()) do if q.member and ns.Supports(q.name) and #asked < 15 and (not srv or ns.Roll.Together(q.name)) then asked[#asked + 1] = q.name end end
			if #asked == 0 then ns.Fire("NOTICE", srv and "In deiner Gruppe ist niemand aus der Gilde mit Stammtisch 1.1." or stake and "Gerade ist niemand da, der um Gold spielen kann." or "Gerade ist niemand mit Stammtisch 1.1 da.") return end
		end
	end
	-- auch die eigene Seite bremst, damit niemand aus Versehen nervt
	local wait = (to and (paused[to] or 0) or (paused["*"] or 0)) - GetTime()
	if wait > 0 then
		ns.Fire("NOTICE", to and ns.Short(to) .. " hat abgelehnt. Frag in " .. math.ceil(wait / 60) .. " Min. wieder." or "Du kannst in " .. math.ceil(wait) .. " Sekunden wieder alle fragen.")
		return
	end
	if ns.CommLocked() then
		ns.Fire("NOTICE", "WoW sperrt in diesem Kampf Nachrichten. Die Einladung geht danach raus.")
	end
	if ns.pending[game] then ns.CancelInvite(game) end
	mode = mode or ns.db.opts.mode[game]
	if to then ns.Forgive(to) end -- wer selbst fragt, will auch eine Antwort
	local p = { id = newId(), game = game, mode = mode, to = to, t = GetTime(), stake = stake, srv = srv }
	local wire = mode .. (srv and "r" or "")
	local mark
	if stake then
		p.secret = ns.Fair.Secret()
		mark = ns.Fair.Commit(p.id, p.secret)
	end
	ns.pending[game] = p
	local rating = ns.MyRating(game)
	if to then
		if stake then ns.Tell(to, "GI", p.id, game, wire, rating, ns.myClass, ns.StakeOut(stake), mark)
		else ns.Tell(to, "I", p.id, game, wire, rating, ns.myClass) end
		ns.AddLine(to, { d = 0, x = "Du forderst " .. ns.Short(to) .. ": " .. ns.GameTitle(game, stake, srv), g = game })
	elseif stake then
		p.asked = asked
		for _, name in ipairs(asked) do ns.Tell(name, "GO", p.id, game, wire, rating, ns.myClass, ns.StakeOut(stake), mark) end
	elseif asked then
		p.asked = asked
		for _, name in ipairs(asked) do ns.Tell(name, "O", p.id, game, wire, rating, ns.myClass) end
	else
		-- Ruf an die ganze Gilde, dazu einzeln und mit Bestätigung an alle, die gerade online sind
		ns.Shout("O", p.id, game, mode, rating, ns.myClass)
		p.asked = {}
		for _, q in ipairs(ns.OnlinePlayers()) do
			if q.member and #p.asked < 15 then
				p.asked[#p.asked + 1] = q.name
				ns.Tell(q.name, "O", p.id, game, mode, rating, ns.myClass)
			end
		end
	end
	C_Timer.After(INVITE_TIME, function()
		if ns.pending[game] == p then
			ns.pending[game] = nil
			ns.Fire("NOTICE", to and (ns.Short(to) .. " hat nicht geantwortet.") or "Gerade hat niemand Zeit. Versuch es später nochmal.")
			ns.Fire("MATCH", game)
		end
	end)
	ns.Fire("MATCH", game)
end

function ns.CloseOpen(p, except)
	if not p.stake and not ns.GAMBLE[p.game] then ns.Shout("X", p.id) end
	for _, name in ipairs(p.asked or {}) do if name ~= except then ns.Tell(name, "X", p.id) end end
end

function ns.CancelInvite(game)
	local p = ns.pending[game]
	if not p then return end
	ns.pending[game] = nil
	if p.to then ns.Tell(p.to, "X", p.id) else ns.CloseOpen(p) paused["*"] = GetTime() + 20 end
	ns.Fire("MATCH", game)
end

local function dropIncoming(id)
	if ns.incoming[id] then
		ns.incoming[id] = nil
		ns.Fire("INVITES", id)
	end
end

ns.DropInvite = dropIncoming

---------------------------------------------------------------- Glücksspiele um Gold: kein Entkommen durch Trennen
-- Der Gast merkt sich vor der Zusage alles, was er zum Nachrechnen braucht (late), der Einladende seine geheime Zahl, bis der
-- andere sie bestätigt (tell). Reißt dazwischen die Verbindung ab, geht der Start beim nächsten Treffen noch einmal raus.
local KEEP = 14 * 86400
-- aus der Zusage wurde keine Partie: zählt als Spiel ohne Ergebnis, außer der Start kommt doch noch
local function unstarted(id)
	local l = ns.Mine().late[id]
	if l and not l.void then l.void = true ns.Deckel.Void(l.from) end
end
-- alles noch einmal schicken, was dieser Spieler nicht bestätigt hat. Muss vor jedem Vergleich der Deckel raus.
function ns.Remind(name)
	for id, t in pairs(ns.Mine().tell) do if t.to == name then ns.Tell(name, "GS", id, 1000, t.secret) end end
end
-- ist zwischen uns noch ein Start offen?
function ns.Unsettled(name)
	local my = ns.Mine()
	for _, t in pairs(my.tell) do if t.to == name then return true end end
	for _, l in pairs(my.late) do if l.from == name then return true end end
	return false
end
-- Start kam erst nach dem Abbruch: nachrechnen und buchen
local function bookLate(id, l)
	local fate = myFate(ns.Gamble.Plan(l.game, l.mode, ns.Fair.Key(id, l.secret, l.num)), false)
	ns.Mine().late[id] = nil
	done[id] = true
	if l.void then ns.Deckel.Void(l.from, -1) end
	ns.Deckel.Game(l.from, id, l.game, fate * l.stake * 100, l.class)
	ns.Fire("NOTICE", "Nachgetragen: " .. ns.GAME_NAME[l.game] .. " gegen " .. ns.Short(l.from) .. ", " .. ns.StakeText(l.stake) .. " " .. (fate == 1 and "gewonnen." or "verloren."))
end
ns.Event("PLAYER_LOGIN", function()
	local my, old = ns.Mine(), ns.Now() - KEEP
	for id, l in pairs(my.late) do if l.t < old then unstarted(id) my.late[id] = nil end end
	for id, t in pairs(my.tell) do if t.t < old then my.tell[id] = nil end end
	for id, l in pairs(my.live) do
		my.live[id] = nil
		done[id] = true
		if not l.srv then ns.Deckel.Void(l.to) else
		ns.Deckel.Game(l.to, id, l.game, -l.stake * 100, l.class)
		C_Timer.After(5, function() ns.Print("Du warst mitten in " .. ns.GameTitle(l.game, l.stake, true) .. " gegen " .. ns.Short(l.to) .. " weg. Das zählt als verloren.") end)
		end
	end
end)

-- seen: der Spieler hat den Einsatz gesehen und zugestimmt. Ohne das wird bei Gold nur gefragt.
function ns.Accept(id, seen)
	local i = ns.incoming[id]
	if not i then return end
	if i.stake and not seen then ns.Fire("ASKGOLD", i) return end
	if i.round then return ns.RoundJoin(i) end
	if ns.Busy(i.game) then
		ns.Fire("NOTICE", "Beende erst deine laufende Partie " .. ns.GAME_NAME[i.game] .. ".")
		return
	end
	if i.stake and not ns.IsTest(i.from) and not ns.CanPay(i.stake) then ns.Fire("NOTICE", "So viel Gold hast du nicht dabei.") return end
	if i.srv then
		if rolling(i.game) then ns.Fire("NOTICE", ONE) return end
		if not ns.Roll.CanSee(i.from, i.stake) then ns.Fire("NOTICE", i.stake and ns.Roll.FARGOLD or ns.Roll.FAR) return end
		stopRolls(i.game)
	end
	if ns.pending[i.game] then ns.CancelInvite(i.game) end
	dropIncoming(id)
	ns.Forgive(i.from)
	local a = { id = id, from = i.from, game = i.game, mode = i.mode, class = i.class, stake = i.stake, hash = i.hash, open = i.open, srv = i.srv }
	ns.accepting[i.game] = a
	if a.stake then
		a.num = ns.Fair.Secret()
		if ns.GAMBLE[i.game] and not i.srv and not ns.IsTest(i.from) then
			ns.Mine().late[id] = { from = i.from, game = i.game, mode = i.mode, stake = i.stake, hash = i.hash, num = a.num, class = i.class, t = ns.Now() }
		end
		ns.Tell(i.from, "GA", id, ns.MyRating(i.game), ns.myClass, a.num)
	else ns.Tell(i.from, "A", id, ns.MyRating(i.game), ns.myClass) end
	C_Timer.After(75, function()
		if ns.accepting[a.game] == a then
			ns.accepting[a.game] = nil
			unstarted(a.id)
			-- Falls der Start doch noch unterwegs ist, soll der andere nicht ins Leere spielen
			ns.Tell(a.from, "G", a.id)
			ns.Fire("NOTICE", ns.Short(a.from) .. " ist nicht mehr bereit.")
			ns.Fire("MATCH", a.game)
		end
	end)
	ns.Fire("MATCH", i.game)
	return true
end

---------------------------------------------------------------- Schutz vor Dauereinladungen
-- Geprüft wird beim Eingeladenen, der Absender kann es also nicht umgehen.
-- Abgelehnt: 5 Minuten Pause für diese Person, ab dem zweiten Mal 30 Minuten.
-- Nicht beantwortet: höchstens drei Einladungen in 5 Minuten.
local guard = {} -- [Name] = { till, no, t = Zeiten offener Einladungen }
local function guardOf(name) local g = guard[name] if not g then g = { till = 0, no = 0, t = {} } guard[name] = g end return g end
local function tooMany(name)
	local g, now = guardOf(name), GetTime()
	if now < g.till then return true end
	while g.t[1] and now - g.t[1] > 300 do table.remove(g.t, 1) end
	if #g.t >= 3 then return true end
	g.t[#g.t + 1] = now
end
ns.TooMany = tooMany
-- Darf mich gerade jemand fragen? Liefert sonst den Grund
function ns.Refuse(_, stake)
	local o = ns.db.opts
	return o.status == "dnd" and "dnd" or stake and (not o.goldOn and "nogold" or stake > o.goldMax * 100 and "limit") or nil
end
-- wer spielt oder zusagt, ist kein Störer
function ns.Forgive(name) guard[name] = nil end

function ns.Decline(id, quiet)
	local i = ns.incoming[id]
	if not i then return end
	if i.big and not i.guild then ns.TellGroup("QN", id, quiet and "dnd" or "no")
	elseif not i.open then ns.Tell(i.from, i.round and "QN" or "D", id, quiet and "dnd" or "no") end
	dropIncoming(id)
	if quiet then return end
	local g = guardOf(i.from)
	if g.last and GetTime() - g.last > 3600 then g.no = 0 end
	g.last = GetTime()
	if not i.open then g.no = g.no + 1 end
	g.till = GetTime() + (g.no >= 2 and 1800 or 300)
	ns.Fire("DECLINED", i.from)
end
-- Nicht stören ist an: alles, was gerade noch fragt, leise ablehnen
function ns.DeclineAll()
	local l = {}
	for id in pairs(ns.incoming) do l[#l + 1] = id end
	for _, id in ipairs(l) do ns.Decline(id, true) end
end

function ns.FindInvite(game, from)
	for id, i in pairs(ns.incoming) do
		if i.game == game and i.from == from and not i.round then return id end
	end
end

function ns.Rematch(game)
	local m = ns.matches[game]
	if not m or m.state ~= "over" then return end
	if m.bot then
		start(game, m.mode, newId(), "BOT", m.beg == 2, nil, nil, nil, m.level, { srv = m.srv })
		return
	end
	local id = ns.FindInvite(game, m.opp)
	if id then ns.Accept(id) elseif not ns.pending[game] then ns.Invite(game, m.opp, m.mode, m.stake, m.srv or false) end
end

---------------------------------------------------------------- Brettspiele (Regeln stehen in Rules.lua)
-- Läuft ein Goldspiel, steht es in den gespeicherten Daten: Nach einem Neuladen zählt es als ohne Ergebnis, mit /roll als verloren
local function keep(m)
	if m.stake and not m.fate and not ns.IsTest(m.opp) then ns.Mine().live[m.id] = { to = m.opp, game = m.game, stake = m.stake, class = m.oppClass, srv = m.srv } end
end
local pump
local function play(m, who, mv)
	m.moves = m.moves + 1
	keep(m)
	m.sum = nil
	local n = m.moves
	local info, res = ns.Rules[m.game].apply(m, who, mv)
	m.lastAction = GetTime()
	m.turn = info.again and not res and who or 3 - who
	if who == 1 and not m.bot then ns.Tell(m.opp, "M", m.id, m.moves, mv, m.sum or "") end
	m.wait = GetTime() + (info.time or 0.3) -- so lange läuft die Animation
	ns.Fire("PLACED", m, who, info)
	if res then
		if who == 2 then res = -res end
		m.hold = info.time
		finish(m, res, m.why)
	else
		ns.Fire("MATCH", m.game)
		if m.srv then pump(m) if m.state ~= "play" or m.moves ~= n then return end end
		if m.turn == 1 then if who == 2 then ns.Fire("YOURTURN", m) end elseif m.bot then ns.BotThink(m) end
	end
end

---------------- mit /roll
-- Was der Server gewürfelt hat, gilt: Der erste passende Wurf im Chat zählt, ob ihn jemand meldet oder nicht.
-- Um Gold verliert deshalb auch, wer nach dem ersten Wurf verschwindet.
local function deserted(m) return m.srv and m.stake and m.fell or false end
local function void(m, why, text) ns.Tell(m.opp, "G", m.id, why) finish(m, nil, text) end
-- Alle Würfe im Voraus lesen. Steht damit der Sieger fest, wird sofort gebucht, auch wenn der Würfel auf dem Tisch noch rollt.
local function foresee(m)
	if not m.srv or m.bot or m.sync or m.fate or m.state ~= "play" then return end
	local s = m.ahead or { at = m.at, plan = { first = m.plan.first, steps = {} } }
	m.ahead = s
	while not s.plan.win do
		local who, max, n = ns.Gamble.Next(s.plan, m.game, m.mode)
		local v, at = ns.Roll.Take(s.at, (who == "h") == m.host and ns.me or m.opp, max, n)
		-- Hat der andere „du wirfst nicht mehr" in den Chat gesetzt, bevor dieser Wurf fiel? Die Zeit läuft ab dem letzten Wurf, beim
		-- allerersten ab dem ersten Würfel. Vorher gibt es nichts zu verlieren.
		local since = s.t
		if not since then local _, k = ns.Roll.Take(s.at, (who == "h") == m.host and ns.me or m.opp, max, 1) since = v == nil and at > 0 and ns.Roll.log[k].t end
		local q = m.stake and since and ns.Roll.Quit(s.at, v and at or #ns.Roll.log, (who == "h") == m.host and m.opp or ns.me, since + 120)
		if q then
			local res = (who == "h") == m.host and -1 or 1
			m.fate = res
			ns.Deckel.Game(m.opp, m.id, m.game, res * m.stake * 100, m.oppClass)
			finish(m, res, res == 1 and m.oppName .. " hat nicht mehr gewürfelt und verliert." or "Du hast nicht mehr gewürfelt.")
			return
		end
		if v or at > 0 then m.fell = true end
		if not v then break end
		s.at, s.t = at, ns.Roll.log[at].t
		ns.Gamble.Add(s.plan, m.game, m.mode, v[1], v[2])
	end
	if not m.fell then return end
	keep(m)
	if s.plan.win then
		m.fate = myFate(s.plan, m.host)
		if m.stake then ns.Deckel.Game(m.opp, m.id, m.game, m.fate * m.stake * 100, m.oppClass) end
		ns.Mine().live[m.id] = nil
	end
end

-- Wo im Chat geht es los? Wer beginnt, meldet sich bereit (R), dann gibt der andere mit einem /roll von 1 bis 1 frei. Diese Zeile sehen
-- beide an derselben Stelle, erst danach zählen Würfe. So kann niemand vorwürfeln oder die Freigabe vom Wurf abhängig machen.
local function open(m)
	m.sync, m.lastAction = nil, GetTime()
	pump(m)
	if m.state ~= "play" then return end
	if m.turn == 1 then ns.Fire("YOURTURN", m) end
	ns.Fire("MATCH", m.game)
end
local function release(m, tries)
	if not m.sync or m.state ~= "play" then return end
	m.free = true
	pcall(RandomRoll, 1, 1)
	if tries < 3 then C_Timer.After(5, function() release(m, tries + 1) end) end
end
local function seek(m)
	if m.turn == 2 and not m.free then return end
	local v, at = ns.Roll.Take(m.at, m.turn == 1 and m.opp or ns.me, 1, 1)
	if v then m.at = at open(m) end
end
-- Die Freigabe kommt nicht an: Er sieht unsere Würfe nicht oder wir seine nicht. Hängt die Meldung noch, weiter warten.
local function patience(m)
	C_Timer.After(12, function()
		if not m.sync or m.state ~= "play" then return end
		if ns.Waiting(m.opp) or ns.CommLocked() then patience(m) return end
		void(m, "far", "Du hast den Wurf von " .. m.oppName .. " nicht gesehen. Bleibt in einer Gruppe oder nah beieinander.")
	end)
end
agree = function(m)
	m.at = #ns.Roll.log
	if m.turn == 2 then if not m.host then release(m, 1) end return end
	if not m.host then ns.Tell(m.opp, "R", m.id) end
	patience(m)
end
later.mark = function(m) if m.sync and m.turn == 2 and m.host and not m.free then m.at = #ns.Roll.log release(m, 1) end end

local GRACE = 3 -- so lange darf seine Meldung (mit der Wurfrichtung) nach dem Wurf kommen
pump = function(m)
	if not m.srv or m.state ~= "play" then return end
	if m.sync then seek(m) return end
	foresee(m)
	if m.state ~= "play" then return end
	local _, max, n = ns.Gamble.Next(m.plan, m.game, m.mode)
	if m.turn == 1 then
		local v, at = ns.Roll.Take(m.at, ns.me, max, n)
		if not v then return end
		local left = (m.wait or 0) - GetTime()
		if left > 0 then -- der letzte Wurf rollt noch
			if not m.pumping then m.pumping = true C_Timer.After(math.min(left, 0.2), function() m.pumping = nil pump(m) end) end
			return
		end
		local mv = m.asked and m.asked.mv or "w"
		m.at, m.got, m.asked = at, v, nil
		play(m, 1, mv)
	elseif not m.bot then
		local c = m.claim and m.claim[m.moves + 1]
		local v, at = ns.Roll.Take(m.at, m.opp, max, n)
		if v then
			if not c then
				if not m.grace then m.grace = GetTime() + GRACE C_Timer.After(GRACE + 0.05, function() pump(m) end) end
				if GetTime() < m.grace then return end
			end
			m.grace, m.at, m.got = nil, at, v
			play(m, 2, c and c.mv or "w")
		elseif c and GetTime() >= c.till then
			-- in einer Gruppe sieht man jeden Wurf: Dann gab es keinen, und er ist weiter dran
			if m.stake and ns.Roll.Together(m.opp) then m.claim[m.moves + 1] = nil return end
			void(m, "far", "Du hast den Wurf von " .. m.oppName .. " nicht gesehen. Bleibt in einer Gruppe oder nah beieinander.")
		end
	end
end
ns.On("ROLLSEEN", function() for _, g in ipairs(ns.PLAY) do local m = ns.matches[g] if m and m.srv then pump(m) end end end)
-- den Server würfeln lassen, bis genug Würfe von mir da sind
local function ask(m, mv)
	if m.asked then return end
	local _, max, n = ns.Gamble.Next(m.plan, m.game, m.mode)
	local v, have = ns.Roll.Take(m.at, ns.me, max, n)
	if v then pump(m) return end
	local a = { mv = mv }
	m.asked = a
	for _ = have + 1, n do pcall(RandomRoll, 1, max) end
	C_Timer.After(5, function()
		if m.asked ~= a then return end
		m.asked = nil
		if m.state ~= "play" then return end
		ns.Fire("NOTICE", "WoW hat deinen Wurf nicht gemeldet. Versuch es noch einmal.")
		ns.Fire("MATCH", m.game)
	end)
	return true
end

function ns.Play(game, mv)
	local m = ns.matches[game]
	if not m or m.state ~= "play" or m.sync or m.turn ~= 1 or GetTime() < (m.wait or 0) then return end
	if not ns.Rules[game].check(m, 1, mv) then return end
	if m.srv then return ask(m, mv) end
	play(m, 1, mv)
	return true
end

---------------------------------------------------------------- Schere Stein Papier
-- Damit niemand schummeln kann: erst tauschen beide einen Fingerabdruck ihrer Wahl aus,
-- die Wahl selbst wird erst verraten, wenn beide sich festgelegt haben.
local BEATS = { r = "s", s = "p", p = "r" }
local function salt() return ns.Fair.Letters(16) end
-- old: Fingerabdruck von 1.0, nur ohne Gold und nur mit Leuten, die den neuen nicht kennen
local function commitment(id, round, pick, s, old)
	if old then return (ns.Fair.Hash(s .. id .. round .. pick .. s)) end
	return ns.Fair.Mark(table.concat({ s, id, round, pick }, ":"))
end
local function fits(m, round, pick, s)
	local h = m.hashes[round]
	if ns.Fair.IsMark(h) then return #s == 16 and commitment(m.id, round, pick, s) == h end
	return not m.stake and commitment(m.id, round, pick, s, true) == h
end
ns.Commitment = commitment

local advance
local function resolve(m)
	local r = m.reveals[m.round]
	if not (r and m.myPick) or m.phase ~= "pick" then return end
	m.phase = "reveal"
	m.oppPick = r
	local res = 0
	if BEATS[m.myPick] == r then res = 1 elseif BEATS[r] == m.myPick then res = -1 end
	m.roundResult = res
	if res == 1 then m.score[1] = m.score[1] + 1 elseif res == -1 then m.score[2] = m.score[2] + 1 end
	m.moves = m.moves + 1
	m.lastAction = GetTime()
	table.insert(m.history, m.myPick)
	keep(m)
	-- entschieden ist entschieden: gebucht wird gleich, nicht erst nach dem Zeigen der Hände
	local won = m.score[1] >= m.target and 1 or m.score[2] >= m.target and -1
	if won and m.stake then
		ns.Deckel.Game(m.opp, m.id, m.game, won * m.stake * 100, m.oppClass)
		m.fate = won
		ns.Mine().live[m.id] = nil
	end
	ns.Fire("REVEAL", m)
	ns.Fire("MATCH", m.game)
	C_Timer.After(3.1, function()
		if m.state ~= "play" then return end
		if m.score[1] >= m.target then finish(m, 1)
		elseif m.score[2] >= m.target then finish(m, -1)
		else
			m.round, m.phase = m.round + 1, "pick"
			m.myPick, m.mySalt, m.oppPick, m.sentReveal = nil, nil, nil, nil
			ns.Fire("NEXTROUND", m)
			ns.Fire("MATCH", m.game)
			if m.bot then ns.BotThink(m) else ns.Fire("YOURTURN", m) end
			advance(m)
		end
	end)
end

advance = function(m)
	if m.phase == "pick" and m.myPick and m.hashes[m.round] and not m.sentReveal and not m.bot then
		m.sentReveal = true
		ns.Tell(m.opp, "V", m.id, m.round, m.myPick, m.mySalt)
	end
	resolve(m)
end

function ns.Pick(pick)
	local m = ns.matches.ssp
	if not m or m.state ~= "play" or m.phase ~= "pick" or m.myPick or not BEATS[pick] then return end
	m.myPick, m.mySalt = pick, salt()
	m.lastAction = GetTime()
	if not m.bot then ns.Tell(m.opp, "C", m.id, m.round, commitment(m.id, m.round, pick, m.mySalt, not m.stake and not ns.Supports(m.opp))) end
	ns.Fire("MATCH", m.game)
	advance(m)
	return true
end

function ns.OppReady(m) return m.hashes[m.round] ~= nil end

---------------------------------------------------------------- Trainingsbot
function ns.BotThink(m)
	if m.game ~= "ssp" then
		if m.turn ~= 2 then return end
		local pause = 0.6 + math.random() * 0.8
		local function act()
			if m.state == "play" and m.turn == 2 then play(m, 2, tostring(ns.Rules[m.game].bot(m))) end
		end
		if not m.plan then C_Timer.After(math.max(0, (m.wait or 0) - GetTime()) + pause, act) return end
		-- Glücksspiele: sobald der letzte Wurf liegt, das kann früher sein als gedacht
		local function rest()
			local left = (m.wait or 0) - GetTime()
			if left > 0 then C_Timer.After(math.min(left, 0.2), rest) else C_Timer.After(pause, act) end
		end
		rest()
	else
		local round = m.round
		C_Timer.After(0.6 + math.random() * 1.2, function()
			if m.state ~= "play" or m.round ~= round then return end
			local opts = { "r", "p", "s" }
			local pick = opts[math.random(3)]
			-- merkt sich die letzte Wahl des Spielers und kontert sie manchmal
			local last = m.history[#m.history]
			if m.level == "e" then
				-- leicht: verrät sich, weil Gobbo gern bei seiner letzten Wahl bleibt
				local mine = m.reveals[round - 1]
				if mine and math.random() < 0.55 then pick = mine end
			elseif last and math.random() < 0.3 then
				for k, v in pairs(BEATS) do if v == last then pick = k end end
			end
			m.hashes[round], m.reveals[round] = "bot", pick
			ns.Fire("MATCH", m.game)
			advance(m)
		end)
	end
end

---------------------------------------------------------------- Aufgeben, Anstupsen, Sprüche
function ns.Forfeit(game)
	local m = ns.matches[game]
	if not m or m.state ~= "play" then return end
	local rated = m.moves > 0 or m.fell
	if not m.bot then ns.Tell(m.opp, "F", m.id, rated and 1 or 0) end
	if rated then finish(m, -1, "Du hast aufgegeben.") else finish(m, nil, "Partie abgebrochen.") end
end

function ns.MyTurn(m)
	if m.state ~= "play" or m.roll or m.sync then return false end
	if m.game ~= "ssp" then return m.turn == 1 end
	return m.phase == "pick" and not m.myPick
end

-- Nach 3 Minuten ohne Reaktion darf man ohne Punktverlust gehen. Um Gold mit /roll verliert dann, wer nicht mehr wirft.
function ns.CanLeave(m)
	return not m.bot and m.state == "play" and not ns.MyTurn(m) and GetTime() - m.lastAction > 180
end
-- Sein letzter Zug kann noch unterwegs gewesen sein. Entscheidet er die Partie, gilt er auch nach dem Verlassen.
local left = {}
function ns.LeaveIdle(game)
	local m = ns.matches[game]
	if m and ns.CanLeave(m) then
		if deserted(m) then
			-- als Zeile im Chat, damit beide gleich entscheiden, ob vorher noch ein Wurf kam
			if not m.quit or GetTime() - m.quit > 5 then m.quit = GetTime() pcall(RandomRoll, 1, ns.Roll.QUIT) end
			return
		end
		ns.Tell(m.opp, "G", m.id)
		finish(m, nil, "Ohne Wertung beendet.")
		if m.stake and not m.fate and not m.srv and m.game ~= "ssp" and not ns.IsTest(m.opp) then left[m.id] = m end
	end
end

function ns.Nudge(game)
	local m = ns.matches[game]
	if not m or m.bot or m.state ~= "play" or ns.MyTurn(m) then return end
	if GetTime() - (m.lastNudge or -99) < 15 then
		ns.Fire("NOTICE", "Einmal alle 15 Sekunden reicht.")
		return
	end
	m.lastNudge = GetTime()
	ns.Tell(m.opp, "N", m.id)
	ns.Fire("NOTICE", m.oppName .. " wurde angestupst.")
end

function ns.Emote(game, n)
	local m = ns.matches[game]
	if not m or not ns.EMOTES[n] or GetTime() - (m.lastEmote or -99) < 2.5 then return end
	m.lastEmote = GetTime()
	ns.Fire("EMOTE", m, 1, ns.EMOTES[n])
	if m.bot then
		C_Timer.After(1.2, function() ns.Fire("EMOTE", m, 2, ns.EMOTES[math.random(#ns.EMOTES)]) end)
	else ns.Tell(m.opp, "E", m.id, n) end
end

---------------------------------------------------------------- Nachrichten der Mitspieler
local function byId(id, sender)
	for _, g in ipairs(ns.PLAY) do
		local m = ns.matches[g]
		if m and m.id == id and m.opp == sender then return m end
	end
end
local function rating(v)
	v = tonumber(v) or 1000
	if v ~= v then v = 1000 end
	return math.max(100, math.min(4000, math.floor(v)))
end

local on, handled = {}, {}

local function invited(sender, open, id, game, mode, rate, class, stake, mark)
	local srv = ns.GAMBLE[game] and mode and mode:match("^(%d+)r$") -- „100r": mit /roll
	mode = srv or mode
	srv = srv and true or nil
	if not ns.MODES[game] or not validMode(game, mode) or handled[id] then return end
	handled[id] = true -- dieselbe Einladung kann auf zwei Wegen ankommen
	local p = ns.pending[game]
	local o = ns.db.opts
	local refuse = stake and (not o.goldOn and "nogold" or stake > o.goldMax * 100 and "limit")
	if not open and p and p.to == sender then
		-- Beide haben sich gleichzeitig eingeladen: eine der Einladungen gewinnt
		if ns.me < sender then return end
		ns.pending[game] = nil
	end
	if not open and p and p.to == sender and not (stake or p.stake) then
		ns.incoming[id] = { id = id, game = game, mode = mode, from = sender, rating = rating(rate), class = class, t = GetTime(), srv = srv }
		ns.Accept(id)
		return
	end
	if ns.db.opts.status == "dnd" or ns.Busy(game) then
		if not open then ns.Tell(sender, "D", id, ns.db.opts.status == "dnd" and "dnd" or "busy") end
		return
	end
	if refuse then
		if not open then ns.Tell(sender, "D", id, refuse) ns.Fire("MATCH", game) end
		return
	end
	if open and p then return end
	if tooMany(sender) then
		if not open then ns.Tell(sender, "D", id, "cool") end
		return
	end
	local old = ns.FindInvite(game, sender)
	if old then dropIncoming(old) end
	local inv = { id = id, game = game, mode = mode, from = sender, rating = rating(rate), class = class, open = open, t = GetTime(), stake = stake, hash = mark, srv = srv }
	ns.incoming[id] = inv
	C_Timer.After(INVITE_TIME, function() if ns.incoming[id] == inv then dropIncoming(id) end end)
	if not open then ns.AddLine(sender, { d = 0, x = ns.Short(sender) .. " fordert dich: " .. ns.GameTitle(game, stake, srv), g = game, inv = id }) end
	ns.Fire("INVITED", inv)
	ns.Fire("MATCH", game)
end
function on.I(sender, _, id, game, mode, rate, class) invited(sender, false, id, game, mode, rate, class) end
function on.O(sender, _, id, game, mode, rate, class) invited(sender, true, id, game, mode, rate, class) end
-- um Gold: einzeln (GI) oder an alle, die es können (GO)
local function goldInvite(sender, open, id, game, mode, rate, class, stake, mark)
	stake = ns.StakeIn(stake)
	if stake and ns.GOLD[game] and mark and ns.Fair.IsMark(mark) then invited(sender, open, id, game, mode, rate, class, stake, mark) end
end
function on.GI(sender, _, ...) goldInvite(sender, false, ...) end
function on.GO(sender, _, ...) goldInvite(sender, true, ...) end

local function accepted(sender, id, rate, class, num)
	for _, g in ipairs(ns.PLAY) do
		local p = ns.pending[g]
		if p and p.id == id and (not p.to or p.to == sender) then
			if (p.stake ~= nil) ~= (num ~= nil) then return end
			if p.srv and rolling(g) then break end
			local mine = ns.MyRating(g)
			local iBegin, gold
			if num then
				gold = { stake = p.stake, key = ns.Fair.Key(id, p.secret, num), host = true, srv = p.srv }
				iBegin = ns.Fair.Int(gold.key, 1, 2) == 1
				if ns.GAMBLE[g] and not p.srv and not ns.IsTest(sender) then ns.Mine().tell[id] = { to = sender, secret = p.secret, t = ns.Now() } end
				ns.Tell(sender, "GS", id, mine, p.secret)
			else
				iBegin = math.random(2) == 1
				if ns.GAMBLE[g] then gold = { host = true, srv = p.srv } end
				ns.Tell(sender, "S", id, iBegin and 2 or 1, mine)
			end
			if not p.to then ns.CloseOpen(p, sender) end
			ns.Forgive(sender)
			if p.srv then stopRolls(g) end
			start(g, p.mode, id, sender, iBegin, mine, rating(rate), class, nil, gold)
			return
		end
	end
	ns.Tell(sender, "D", id, "taken")
end

function on.A(sender, _, id, rate, class) accepted(sender, id, rate, class) end
function on.GA(sender, _, id, rate, class, num)
	if ns.Fair.IsSecret(num) then accepted(sender, id, rate, class, num) end
end

function on.GS(sender, _, id, rate, secret)
	for _, g in ipairs(ns.PLAY) do
		local a = ns.accepting[g]
		if a and a.id == id and a.from == sender and a.stake then
			if not ns.Fair.IsSecret(secret) or ns.Fair.Commit(id, secret) ~= a.hash then
				ns.accepting[g] = nil
				unstarted(id)
				ns.Tell(sender, "G", id)
				ns.Fire("NOTICE", "Unstimmiger Start, kein Spiel.")
				ns.Fire("MATCH", g)
				return
			end
			local key = ns.Fair.Key(id, secret, a.num)
			if ns.Mine().late[id] then ns.Mine().late[id] = nil ns.Tell(sender, "GK", id) end
			start(g, a.mode, id, sender, ns.Fair.Int(key, 1, 2) == 2, ns.MyRating(g), rating(rate), a.class, nil, { stake = a.stake, key = key, srv = a.srv })
			return
		end
	end
	local l = ns.Mine().late[id]
	if l and l.from == sender then
		if not ns.Fair.IsSecret(secret) or ns.Fair.Commit(id, secret) ~= l.hash then return end
		l.secret = secret
		bookLate(id, l)
		ns.Tell(sender, "GK", id)
		ns.Tell(sender, "G", id)
		return
	end
	-- schon erledigt oder gar nicht bekannt: Er muss es nicht noch einmal schicken
	ns.Tell(sender, "GK", id)
	if not byId(id, sender) and not done[id] then ns.Tell(sender, "G", id) end
end
function on.GK(sender, _, id)
	local my = ns.Mine()
	if not my.tell[id] or my.tell[id].to ~= sender then return end
	my.tell[id] = nil
	if ns.Deckel.Get(sender) then ns.Deckel.Soon(sender) end
end
function on.S(sender, _, id, first, rate)
	for _, g in ipairs(ns.PLAY) do
		local a = ns.accepting[g]
		if a and a.id == id and a.from == sender then
			if a.stake then return end
			start(g, a.mode, id, sender, first == "1", ns.MyRating(g), rating(rate), a.class, nil, { srv = a.srv })
			return
		end
	end
	ns.Tell(sender, "G", id)
end

function on.D(sender, _, id, why)
	for _, g in ipairs(ns.PLAY) do
		local p, a = ns.pending[g], ns.accepting[g]
		if p and p.id == id and p.to == sender then
			ns.pending[g] = nil
			if why == "no" or why == "cool" then paused[sender] = GetTime() + 300 end
			local t = { busy = " spielt gerade schon.", dnd = " möchte nicht gestört werden.", cool = " möchte gerade nicht. Versuch es später wieder.", no = " hat gerade keine Zeit.", nogold = " spielt nicht um Gold." }
			ns.Fire("NOTICE", why == "limit" and "Das ist " .. ns.Short(sender) .. " zu viel." or ns.Short(sender) .. (t[why] or t.no))
			ns.Fire("MATCH", g)
		elseif a and a.id == id and a.from == sender then
			ns.accepting[g] = nil
			-- wer mich selbst gefordert hat, kann nicht vergeben sein: Er will nicht mehr
			if not a.open then unstarted(id) end
			ns.Mine().late[id] = nil
			ns.Fire("NOTICE", "Da war jemand schneller.")
			ns.Fire("MATCH", g)
		end
	end
end

function on.X(sender, _, id)
	handled[id] = true
	local i = ns.incoming[id]
	if i and i.from == sender then dropIncoming(id); ns.Fire("MATCH", i.game) end
end

function on.M(sender, m, _, n, mv, sum)
	-- er ist schon fertig mit Würfeln und zieht: merken, bis der Würfel hier auch liegt
	if m.roll or m.early then
		m.early = m.early or {}
		if #m.early < 20 then table.insert(m.early, { n, mv, sum }) end
		return
	end
	if m.game == "ssp" or m.state ~= "play" or not mv then return end
	n = tonumber(n)
	if m.srv then -- nur eine Ankündigung, es zählt der Chat. Der kann einen Moment später kommen, oder hier rollt noch der letzte Wurf.
		if m.sync or not n or n <= m.moves or n > m.moves + 3 or not ns.Rules[m.game].check(m, 2, mv) then return end
		m.claim = m.claim or {}
		if m.claim[n] then return end
		m.claim[n] = { mv = mv, till = GetTime() + 6 }
		C_Timer.After(6.05, function() pump(m) end)
		pump(m)
		return
	end
	if m.turn ~= 2 or n ~= m.moves + 1 or not ns.Rules[m.game].check(m, 2, mv) then return end
	play(m, 2, mv)
	if m.sum and m.sum ~= sum and not ns.IsTest(sender) and m.state == "play" then
		ns.Tell(m.opp, "G", m.id)
		finish(m, nil, "Nicht mehr synchron, ohne Wertung.")
	end
end

local function lateMove(sender, id, n, mv)
	local m = left[id]
	if not m or m.opp ~= sender or GetTime() - m.overAt > 1200 or tonumber(n) ~= m.moves + 1 or not mv or not ns.Rules[m.game].check(m, 2, mv) then return end
	m.moves = m.moves + 1
	local info, res = ns.Rules[m.game].apply(m, 2, mv)
	if not res and info.again then return end -- er durfte weiterziehen, der entscheidende Zug kommt noch
	left[id] = nil
	if not res then return end
	if m.moves > 1 then ns.Deckel.Void(sender, -1) end
	if res == 0 then return end
	ns.Deckel.Game(sender, id, m.game, -res * m.stake * 100, m.oppClass)
	ns.Fire("NOTICE", "Der letzte Zug von " .. m.oppName .. " kam erst jetzt an: " .. ns.GameTitle(m.game, m.stake) .. (res > 0 and " verloren." or " gewonnen."))
end

function on.C(sender, m, _, round, h)
	round = tonumber(round)
	if m.game ~= "ssp" or m.state ~= "play" or not round or not h or m.hashes[round] then return end
	if round ~= m.round and round ~= m.round + 1 then return end
	m.hashes[round] = h
	if round == m.round then
		m.lastAction = GetTime()
		ns.Fire("MATCH", m.game)
	end
	advance(m)
end

function on.V(sender, m, _, round, pick, s)
	round = tonumber(round)
	if m.game ~= "ssp" or m.state ~= "play" or round ~= m.round or m.reveals[round] then return end
	if not m.myPick or not BEATS[pick] or not s then return end
	if not fits(m, round, pick, s) then
		ns.Tell(m.opp, "G", m.id)
		finish(m, nil, "Unstimmige Wahl, Partie ohne Wertung.")
		return
	end
	m.reveals[round] = pick
	advance(m)
end

function on.F(sender, m, _, rated)
	if m.state ~= "play" then return end
	if rated == "1" or deserted(m) then finish(m, 1, m.oppName .. " hat aufgegeben.")
	else finish(m, nil, m.oppName .. " hat abgebrochen.") end
end
later.moves = function(m)
	local list = m.early
	m.early = nil
	local e = list and table.remove(list, 1)
	if not e or m.state ~= "play" then return end
	on.M(m.opp, m, nil, e[1], e[2], e[3])
	if #list > 0 and m.state == "play" then
		m.early = list
		C_Timer.After(math.max(0, (m.wait or 0) - GetTime()) + 0.05, function() later.moves(m) end)
	end
end
function on.W(_, m, _, n, aim)
	local r = m.roll
	n = tonumber(n)
	if not r or not n or n ~= math.floor(n) or n > #r.dice or n <= r[2] then return end
	r[2], r.aim = n, ns.Phys.ParseAim(aim) and aim or nil
	if n == r.round and r.fell[2] < n then thrown(m, 2, r.aim) end
end
-- Gewonnen, weil der andere weg war. Er meldet sich, war also nur getrennt: zurücknehmen
local goneWins = {}
local function takeBack(sender, id)
	local m = goneWins[id]
	if not m or m.opp ~= sender then return end
	goneWins[id] = nil
	if m.sid ~= ns.Session(sender) then return end -- er war doch ausgeloggt
	ns.Deckel.Game(sender, id .. "z", m.game, -m.stake * 100, m.oppClass)
	ns.Deckel.Void(sender)
	m.result, m.reason = nil, "Ihr wart getrennt, ohne Wertung."
	ns.Fire("NOTICE", ns.GameTitle(m.game, m.stake, true) .. " gegen " .. m.oppName .. ": Ihr wart nur getrennt, das zählt nicht.")
	ns.Fire("MATCH", m.game)
end
-- Um Gold mit /roll: Wer nach dem ersten Wurf geht, verliert, egal welchen Grund er nennt. Glauben muss ich ihm nur, was ich selbst sehe.
local function quits(sender, m, why)
	if why == "far" and not ns.IsTest(sender) and not ns.Roll.Together(sender) then
		finish(m, nil, m.oppName .. " hat deinen Wurf nicht gesehen. Bleibt in einer Gruppe.")
	elseif why == "away" and ns.MyTurn(m) and ns.WasGone(sender) then
		ns.Tell(sender, "G", m.id, "away")
		finish(m, nil, "Ihr wart getrennt, ohne Wertung.")
	else finish(m, 1, m.oppName .. " ist weg und verliert.") end
end
function on.G(sender, m, _, why)
	if m.state ~= "play" then return end
	if deserted(m) then quits(sender, m, why)
	elseif why == "far" then finish(m, nil, m.oppName .. " hat deinen Wurf nicht gesehen. Bleibt in einer Gruppe oder nah beieinander.")
	else finish(m, nil, "Verbindung verloren, ohne Wertung.") end
end
function on.R(_, m) later.mark(m) end
function on.N(sender, m)
	if ns.MyTurn(m) then ns.Fire("NUDGED", m) end
end
function on.E(sender, m, _, n)
	local e = ns.EMOTES[tonumber(n) or 0]
	if e then ns.Fire("EMOTE", m, 2, e) end
end

function ns.Joining(id)
	for _, a in pairs(ns.accepting) do if a.id == id then return true end end
end
local INGAME = { R = true, M = true, C = true, V = true, F = true, G = true, N = true, E = true, W = true }
function ns.OnGameMessage(chan, sender, t)
	local cmd, id = t[1], t[2]
	if ns.OnCall and ns.CALLS[cmd] then if chan == "WHISPER" then ns.OnCall(sender, cmd, id, t[3], t[4]) end return end
	if cmd == "TQ" or cmd == "TR" then if chan == "WHISPER" then ns.OnDeckel(sender, cmd, id, t[3]) end return end
	if cmd == "TC" then if chan == "WHISPER" then ns.Trade.OnCount(sender, id, t[3]) end return end
	if cmd:find("^Q%u$") then if chan == "WHISPER" then ns.OnRound(sender, cmd, id, t[3], t[4], t[5]) end return end
	if not on[cmd] or not id then return end
	if INGAME[cmd] then
		if chan ~= "WHISPER" then return end
		local m = byId(id, sender)
		if cmd == "G" and t[3] == "away" and goneWins[id] then takeBack(sender, id) return end
		if m and m.state ~= "play" and cmd == "M" and left[id] then lateMove(sender, id, t[3], t[4])
		elseif m then on[cmd](sender, m, id, t[3], t[4], t[5])
		elseif cmd == "M" and left[id] then lateMove(sender, id, t[3], t[4])
		elseif not done[id] and not ns.Joining(id) and (cmd == "M" or cmd == "C" or cmd == "V" or cmd == "N") then
			ns.Tell(sender, "G", id, "gone") -- Partie kennen wir nicht (z. B. nach /reload)
		end
	else
		if (cmd == "I" or cmd:find("^G")) and chan ~= "WHISPER" then return end
		on[cmd](sender, chan, id, t[3], t[4], t[5], t[6], t[7], t[8])
	end
end

-- sure: er hat neu geladen, seine Partie ist sicher weg. Sonst bekommt er bei Gold mit /roll eine Minute, sich wieder zu melden.
local function lost(name, sure)
	for _, g in ipairs(ns.PLAY) do
		local m, p, a = ns.matches[g], ns.pending[g], ns.accepting[g]
		if m and m.opp == name and m.state == "play" and deserted(m) then
			local since = GetTime()
			local function out() if m.state == "play" then finish(m, 1, m.oppName .. " ist weg und verliert.") end end
			-- bin ich dran, kann ich auch ohne ihn werfen
			local function check()
				if m.state ~= "play" or ns.LastHeard(name) > since or ns.Roll.Online(name) then m.away = nil return end
				if m.turn == 1 then C_Timer.After(10, check) return end
				if not m.fate then goneWins[m.id], m.sid = m, ns.Session(name) end
				ns.Tell(name, "G", m.id, "away")
				out()
			end
			if ns.Mine().block[name] then ns.Forfeit(g)
			elseif sure or ns.IsTest(name) then out()
			elseif not m.away and not ns.Roll.Online(name) then -- im Bosskampf kann er nicht antworten, ist aber da
				m.away = true
				ns.Fire("NOTICE", m.oppName .. " ist nicht erreichbar. Nach einer Minute ist die Partie für dich gewonnen.")
				C_Timer.After(60, check)
			end
		elseif m and m.opp == name and m.state == "play" then finish(m, nil, m.oppName .. " ist offline, ohne Wertung.") end
		if p and p.to == name then
			ns.pending[g] = nil
			ns.Fire("NOTICE", ns.Short(name) .. " ist nicht erreichbar.")
			ns.Fire("MATCH", g)
		end
		if a and a.from == name then ns.accepting[g] = nil unstarted(a.id) ns.Fire("MATCH", g) end
	end
	for id, i in pairs(ns.incoming) do if i.from == name then dropIncoming(id) end end
end
ns.On("OFFLINE", function(name) lost(name) end)
ns.On("RELOGGED", function(name) for id, m in pairs(goneWins) do if m.opp == name then goneWins[id] = nil end end lost(name, true) end)
ns.On("RELOGGED", ns.Remind)
ns.On("CAMEONLINE", ns.Remind)
-- Gilde gewechselt: Partien mit alten Gildenkameraden enden ohne Wertung, außer man ist befreundet
ns.On("LEFTGUILD", function(name)
	for _, g in ipairs(ns.PLAY) do
		local m = ns.matches[g]
		-- um Gold mit /roll geht es weiter, dafür reicht der Chat
		if m and m.opp == name and m.state == "play" and not deserted(m) then finish(m, nil, "Ihr seid nicht mehr in derselben Gilde.") end
	end
	lost(name)
end)
ns.On("GUILD", function()
	for _, g in ipairs(ns.PLAY) do
		local p = ns.pending[g]
		if p and not p.to then ns.pending[g] = nil ns.Fire("MATCH", g) end
	end
end)
-- Wer die Gruppe verlässt oder den anderen rauswirft, sieht die Würfe nicht mehr: um Gold ist das aufgeben. who nil: ich gehe
local function split(who)
	for _, g in ipairs(ns.PLAY) do
		local m = ns.matches[g]
		if m and m.state == "play" and deserted(m) and not ns.IsTest(m.opp) and (not who or type(who) == "string" and ns.Full(who) == m.opp) then
			-- vielleicht war nur die Instanzgruppe gemeint: erst nachsehen
			C_Timer.After(0.5, function() if ns.matches[g] == m and m.state == "play" and not ns.Roll.Together(m.opp) then ns.Forfeit(g) end end)
		end
	end
end
if hooksecurefunc then
	local P = C_PartyInfo or {}
	if P.LeaveParty then hooksecurefunc(P, "LeaveParty", function() split() end) elseif LeaveParty then hooksecurefunc("LeaveParty", function() split() end) end
	if P.UninviteUnit then hooksecurefunc(P, "UninviteUnit", split) end
	if UninviteUnit then hooksecurefunc("UninviteUnit", split) end
end
