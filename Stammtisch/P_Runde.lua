-- Stammtisch – Gruppenspiele – Runde: einladen, starten, mitschreiben, beenden. Platz 1 ist der Gastgeber.
local _, main = ...
local ns = main.P
local E = ns.E
local S = E.S
local rnd = math.random
local cmd = ns.commands
ns.round = nil    -- { id, state, game, mode, names, host, me, R, ... }
ns.pics = {}      -- [Name] = Nummer des Profilbilds, auch von Leuten außerhalb der Gilde
ns.invites = {}   -- [Kennung] = Einladung
local function changed() ns.Fire("ROUND") end
local function state(r, s) r.state, r.since = s, GetTime() end
local function game(r) return E.games[r.game] end
ns.Game = game

---------------------------------------------------------------- Eigene Würfe: immer nur einer unterwegs, nach 5 Sekunden noch einmal
local flying
function ns.CanRoll() return not flying end
local function roll(max)
	if ns.Locked() then return false end
	if flying and GetTime() - flying.t < 5 then return false end
	local ok = pcall(RandomRoll, 1, max)
	if ok then flying = { max = max, t = GetTime() } end
	return ok
end
local later = {} -- Würfe außerhalb des normalen Ablaufs, z. B. „Ich gehe“
local function rollSoon(max) later[#later + 1] = { max = max, t = GetTime() } end

---------------------------------------------------------------- Lobby
local function newId() return ("%06x%04x"):format(rnd(0, 16777215), (GetServerTime() + rnd(0, 65535)) % 65536) end
local function listOut(r, try)
	r.serial, r.relist = (r.serial or 0) + 1, nil
	ns.Forget("L;") -- eine noch wartende ältere Liste ist überholt
	local parts, buf = {}, ""
	for _, n in ipairs(r.names) do
		if #buf + #n + 1 > 180 then parts[#parts + 1] = buf buf = "" end
		buf = buf == "" and n or buf .. "," .. n
	end
	parts[#parts + 1] = buf
	for i, p in ipairs(parts) do ns.Send("L", r.id, r.serial, try or 0, i, #parts, p) end
end
local function seatOf(r, name)
	for i, n in ipairs(r.names) do if n == name then return i end end
	-- manche Stellen liefern nur den Vornamen
	if name and not name:find(" ", 1, true) and ns.forever then
		local hit
		for i, n in ipairs(r.names) do if ns.First(n) == name then if hit then return end hit = i end end
		return hit
	end
end
ns.SeatOf = seatOf
local function readyMax(r)
	return 3001 + E.DiceSeed(table.concat({ r.id, r.try, r.game, r.mode or 0, 0, table.concat(r.names, ","), 0 }, "|")) % 6000
end
local function quit(r, text)
	if ns.round ~= r then return end
	ns.round = nil
	ns.db.open = nil
	if text then ns.Say(text) end
	changed()
end
-- Wer mitten in einer Runde neu geladen hat, meldet sich dort zuerst ab
local function tidy()
	if ns.db.open then ns.db.open = nil if IsInGroup() then rollSoon(2000) end end
end
function ns.Busy(quiet)
	local r = ns.round
	if r and r.state ~= "over" then if not quiet then ns.Say("Du bist schon in einer Runde.") end return true end
end
function ns.Open(gameId, mode)
	if ns.Busy() then return end
	if not ns.Channel() then ns.Say("Dafür brauchst du eine Gruppe.") return end
	if ns.Locked() then ns.Say("WoW sperrt gerade Nachrichten. Versuch es nach dem Kampf.") return end
	tidy()
	local r = { id = newId(), game = gameId, mode = mode, names = { ns.me }, host = true, me = 1, try = 0, from = ns.logBase + #ns.log }
	ns.round = r
	state(r, "lobby")
	r.calls = { 0, 4, 10, 18 }
	changed()
	return r
end
local function mayJoin(sender) local _, by = ns.Group() return by[sender] ~= nil end
function cmd.I(sender, id, gameId, mode)
	mode = tonumber(mode)
	if not E.games[gameId] or not id or not mayJoin(sender) then return end
	if ns.round and ns.round.id == id then return end
	local known = ns.invites[id]
	ns.invites[id] = { id = id, from = sender, game = gameId, mode = mode ~= 0 and mode or nil, t = GetTime(), no = known and known.no }
	if not known and not ns.Busy(true) then ns.Fire("INVITE", ns.invites[id]) end
	changed()
end
function ns.Join(id)
	local v = ns.invites[id]
	if not v or ns.Busy() then return end
	if ns.Locked() then ns.Say("WoW sperrt gerade Nachrichten. Versuch es nach dem Kampf.") return end
	tidy()
	local r = { id = id, game = v.game, mode = v.mode, names = { v.from, ns.me }, hostName = v.from, me = 2, try = 0, from = ns.logBase + #ns.log, ask = 0 }
	ns.round = r
	ns.invites[id] = nil
	state(r, "join")
	changed()
end
function ns.Decline(id)
	local v = ns.invites[id]
	if not v then return end
	v.no = true
	ns.Send("X", id, "nein")
	changed()
end
function cmd.J(sender, id)
	local r = ns.round
	if not r or r.id ~= id or not r.host then return end
	if r.state ~= "lobby" then if not seatOf(r, sender) then ns.Send("E", id, "voll", sender) end return end
	if not seatOf(r, sender) then
		if #r.names >= game(r).max then ns.Send("E", id, "voll", sender) return end
		if not mayJoin(sender) then return end
		r.names[#r.names + 1] = sender
		ns.Fire("SOUND", "join")
	end
	r.relist = r.relist or GetTime() + 1.2 -- mehrere Beitritte auf einmal beantworten
	changed()
end
function cmd.X(sender, id)
	local r = ns.round
	if r and r.id == id and r.host then ns.Say(ns.First(sender) .. " möchte nicht mitspielen.") end
end
-- Bild an alle in der Runde, beim Beitreten und beim Start
local function showPic(r) ns.Send("P", r.id, main.db.opts.pic or 0) end
function cmd.P(sender, id, pic)
	local r = ns.round
	pic = tonumber(pic)
	if not r or r.id ~= id or not pic or pic < 0 or pic > 9999 or pic % 1 ~= 0 then return end
	ns.pics[main.Full(sender) or sender] = pic
	ns.Fire("PICS", r)
	changed()
end
local function drop(r, name) for i = #r.names, 2, -1 do if r.names[i] == name then table.remove(r.names, i) return true end end end
local function backToLobby(r, text)
	state(r, "lobby")
	r.ready = nil
	listOut(r)
	if text then ns.Say(text) end
	changed()
end
function cmd.G(sender, id)
	local r = ns.round
	if not r or r.id ~= id or not r.host or (r.state ~= "lobby" and r.state ~= "start") then return end
	if drop(r, sender) then backToLobby(r, ns.First(sender) .. " ist gegangen.") end
end
function cmd.E(sender, id, why, whom)
	ns.invites[id] = nil
	local r = ns.round
	if r and r.id == id and r.hostName == sender and r.state ~= "play" and r.state ~= "over" and (not whom or whom == "" or whom == ns.me) then
		quit(r, why == "voll" and "Die Runde ist voll oder läuft schon." or "Der Gastgeber hat die Runde aufgelöst.")
	end
	changed()
end
function cmd.L(sender, id, serial, try, part, parts, names)
	local r = ns.round
	serial, try, part, parts = tonumber(serial), tonumber(try), tonumber(part), tonumber(parts)
	if not r or r.id ~= id or r.hostName ~= sender or not parts or parts > 8 or part < 1 or part > parts or r.state == "play" or r.state == "over" then return end
	if serial <= (r.serial or 0) then return end
	if not r.puzzle or r.puzzle.serial < serial then r.puzzle = { serial = serial, got = 0 } end
	local z = r.puzzle
	if z.serial ~= serial or z[part] then return end
	z[part], z.got = names or "", z.got + 1
	if z.got < parts then return end
	r.serial, r.puzzle = serial, nil
	local list = ns.Split(table.concat(z, ",", 1, parts), ",")
	local me
	for i, n in ipairs(list) do if n == ns.me then me = i end end
	if not me then
		if r.state == "lobby" or r.state == "start" then quit(r, "Du bist nicht mehr in der Runde.") end
		return
	end
	r.names, r.me, r.try, r.ready = list, me, try, {}
	if try > 0 then
		state(r, "start")
		r.at, r.sent = r.from, false
		showPic(r)
	else
		if r.state == "join" then showPic(r) end
		state(r, "lobby")
	end
	changed()
	ns.Pump()
end
function ns.Start()
	local r = ns.round
	if not r or not r.host or r.state ~= "lobby" then return end
	if #r.names < game(r).min then ns.Say("Es fehlen noch Mitspieler.") return end
	if ns.Locked() then ns.Say("WoW sperrt gerade Nachrichten. Versuch es nach dem Kampf.") return end
	r.try, r.ready, r.at = r.try + 1, {}, r.from
	state(r, "start")
	listOut(r, r.try)
	showPic(r)
	changed()
end
function ns.Remove(name) -- Gastgeber nimmt jemanden von der Liste
	local r = ns.round
	if r and r.host and r.state == "lobby" and drop(r, name) then listOut(r) changed() end
end
function ns.Leave()
	local r = ns.round
	if not r then return end
	if r.practice or r.state == "over" then quit(r) return end
	if r.state == "play" then
		if not r.R.gone[r.me] then rollSoon(2000) end
	elseif r.host then ns.Send("E", r.id, "zu")
	else
		if r.state == "start" and r.sent then rollSoon(2000) end
		ns.Send("G", r.id)
	end
	quit(r)
end

---------------------------------------------------------------- Mitschreiben: alles aus der Liste, der Reihe nach
local function begin(r)
	r.R = E.New(r.id, r.game, r.mode, #r.names)
	r.shown, r.key, r.secret, r.votes, r.kicked = 0, nil, nil, {}, {}
	state(r, "play")
	ns.db.open = not r.practice and r.id or nil
	ns.Fire("PLAY", r)
end
local function after(r)
	local R = r.R
	if R.desync and not r.lost then
		r.lost = true
		if not R.gone[r.me] and not r.practice then rollSoon(2000) end
		quit(r, "Dein Stand passt nicht zu dem der anderen. Die Runde ist für dich vorbei.")
		return
	end
	if R.over and r.state == "play" then state(r, "over") ns.db.open = nil end
	ns.Fire("EVENTS", r)
end
function ns.Pump()
	local r = ns.round
	if not r or r.practice or not r.at or (r.state ~= "start" and r.state ~= "play" and r.state ~= "over") then return end
	r.at = math.max(r.at, ns.logBase)
	local dirty
	while ns.round == r and r.at < ns.logBase + #ns.log do
		r.at = r.at + 1
		local z = ns.log[r.at - ns.logBase]
		local seat = seatOf(r, z[1])
		if seat then
			if seat == r.me and flying and flying.max == z[3] then flying = nil end
			if r.state == "start" then
				if z[3] == readyMax(r) and seat > 1 then
					r.ready[seat], dirty = true, true
				elseif z[3] == 2000 and seat > 1 and r.ready[seat] then
					if r.host then drop(r, z[1]) backToLobby(r, ns.First(z[1]) .. " ist gegangen.") return end
				elseif seat == 1 and z[3] == #r.names then
					local all = true
					for i = 2, #r.names do all = all and r.ready[i] end
					if all then begin(r) E.Line(r.R, 1, z[2], z[3]) dirty = true end
				end
			elseif r.state == "play" then
				if E.Line(r.R, seat, z[2], z[3]) then dirty = true end
				if r.R.over then break end
			end
		end
	end
	if dirty then
		if r.R then after(r) end
		changed()
	end
end
ns.On("ROLL", ns.Pump)

---------------------------------------------------------------- Zeit
-- Schlüssel der Lage, in der gerade jemand handeln muss. Wechselt er, läuft die Zeit neu.
local function key(R)
	if R.game == "death" then return R.turn .. ":" .. R.cur .. ":" .. (R.last and R.last.v or 0) .. ":" .. E.Count(R) end
	if R.game == "roul" then return R.nr .. ":" .. (select(2, E.games.roul.State(R)) == 0 and "dreh" or "setz") end
	return R.nr .. ":" .. R.phase .. ":" .. (R.actor or 0)
end
local function limit(R)
	local G = R.G()
	if R.phase == "seal" then return G.time + (R.nr == 1 and G.first or G.later) end
	if R.phase == "act" then return G.act + 3 end
	return 0
end
-- Restzeit für die Anzeige, nil ohne Uhr
function ns.TimeLeft()
	local r = ns.round
	if not r or r.practice or r.state ~= "play" or not r.keyT then return end
	local R = r.R
	if R.phase == "seal" or R.phase == "act" then return math.max(0, r.keyT + limit(R) - GetTime()) end
end
function ns.CanKick(seat)
	local r = ns.round
	if not r or r.practice or r.state ~= "play" or seat == r.me then return false end
	local R, G = r.R, game(r)
	if R.gone[seat] or not R.alive[seat] then return false end
	local wait = GetTime() - (r.keyT or GetTime())
	if r.game == "death" then return R.turn == seat and wait >= G.idle end
	if r.game == "roul" then
		if wait < G.idle then return false end
		local _, open = G.State(R)
		if seat == 1 then return open == 0 end
		return not R.bet[seat]
	end
	return R.miss[seat] >= 2
end
function ns.Kick(seat)
	if ns.CanKick(seat) then rollSoon(2000 + seat) end
end

---------------------------------------------------------------- Handeln
-- Ein einfacher Zug: Deathroll, Einsatz, Drehen, Ansage, Antwort. Ergebnis: angenommen?
function ns.Act(max)
	local r = ns.round
	if not r or r.state ~= "play" or not max then return false end
	if r.practice then ns.LocalLine(r.me, max) return true end
	if ns.Locked() then ns.Say("WoW sperrt in diesem Kampf Nachrichten. Warte, bis er vorbei ist.") return false end
	if flying and GetTime() - flying.t < 5 then return false end
	return roll(max)
end
-- Plan verschließen, code nil: nur schütteln (Meiern)
function ns.Seal(code)
	local r = ns.round
	if not r or r.state ~= "play" or r.R.phase ~= "seal" or not S.Needs(r.R, r.me) then return false end
	if r.secret and r.secret.nr == r.R.nr then return false end
	if not r.practice and ns.Locked() then ns.Say("WoW sperrt in diesem Kampf Nachrichten. Warte, bis er vorbei ist.") return false end
	r.secret = S.Secret(r.R, r.me, code or rnd(r.R.G().codes) - 1, rnd)
	r.secret.plan = code
	changed()
	return true
end
function ns.Sealing() local r = ns.round return r and r.secret and r.R and r.secret.nr == r.R.nr or false end

local jitter = 0
local function vote(r, now)
	local R = r.R
	if not S.SECT[R.phase] then return end
	local over = now - (r.keyT + limit(R))
	-- eigene Zeit verpasst
	if S.Needs(R, r.me) and over > 0 and R.phase ~= "open" and not (R.phase == "seal" and ns.Sealing()) then
		return S.SkipMax(R, r.me)
	end
	local need = R.phase == "open" and 14 or 8
	local pos, count = 0, 0
	for i = 1, R.n do if not R.gone[i] then count = count + 1 if i == r.me then pos = count end end end
	if over < need + ((pos + R.nr) % count) * 0.8 then return end
	for s = 1, R.n do
		if s ~= r.me and S.Needs(R, s) then
			local n, mine = 0, R.votes[s] and R.votes[s][r.me] or 0
			for _ in pairs(R.votes[s] or {}) do n = n + 1 end
			if mine == 0 or (n == 1 and mine < 3 and over > need + 5 + mine) then return S.SkipMax(R, s) end
		end
	end
end
local function away(r, now) -- nicht mehr in der Gruppe
	if now < (r.calm or 0) then return end
	local _, by = ns.Group()
	local R, pos = r.R, 0
	for i = 1, r.me - 1 do if not R.gone[i] and by[r.names[i]] then pos = pos + 1 end end
	for s = 1, R.n do
		if not R.gone[s] and not by[r.names[s]] then
			r.missing = r.missing or {}
			r.missing[s] = r.missing[s] or now
			if now - r.missing[s] > 1.5 + pos * 1.5 then return 2000 + s end
		elseif r.missing then r.missing[s] = nil end
	end
end
ns.Tick(function()
	local now = GetTime()
	for id, v in pairs(ns.invites) do if now - v.t > 90 then ns.invites[id] = nil changed() end end
	if flying and now - flying.t >= 5 then flying = nil end
	if later[1] and not flying then
		if now - later[1].t > 30 or not IsInGroup() then table.remove(later, 1)
		elseif roll(later[1].max) then
			table.remove(later, 1)
			if not ns.round then flying.t = now - 4 end
		end
	end
	local r = ns.round
	if not r or r.practice then return end
	if not IsInGroup() and r.state ~= "over" then quit(r, "Du bist nicht mehr in der Gruppe.") return end
	if r.state == "lobby" and r.host then
		if r.calls[1] and now - r.since >= r.calls[1] then table.remove(r.calls, 1) ns.Send("I", r.id, r.game, r.mode or 0) end
		if r.relist and now >= r.relist then listOut(r) end
		local _, by = ns.Group()
		for i = #r.names, 2, -1 do if not by[r.names[i]] then table.remove(r.names, i) listOut(r) changed() end end
	elseif r.state == "join" then
		if now - r.since > 30 then quit(r, "Der Gastgeber antwortet nicht.") return end
		if now >= r.ask then r.ask = now + 3 ns.Send("J", r.id) end
	elseif r.state == "start" then
		if r.host then
			local all = true
			for i = 2, #r.names do all = all and r.ready[i] end
			if all then if not flying then roll(#r.names) end
			elseif now - r.since > 30 then
				local out = {}
				for i = #r.names, 2, -1 do if not r.ready[i] then out[#out + 1] = ns.First(r.names[i]) table.remove(r.names, i) end end
				backToLobby(r, "Nicht bestätigt: " .. table.concat(out, ", "))
			end
		elseif not r.ready[r.me] and not flying and roll(readyMax(r)) then r.sent = true end
	elseif r.state == "play" then
		local R = r.R
		local k = key(R)
		if k ~= r.key then r.key, r.keyT = k, now end
		if ns.Locked() then return end
		if flying then return end
		local max = S.NextMax(R, r.me, r.secret) or (now > (r.calm or 0) and vote(r, now)) or away(r, now)
		if max then roll(max) end
	end
end)
-- Nach einem Ladebildschirm kommt alles auf einmal. Erst einmal nichts nach der Uhr entscheiden.
ns.Event("PLAYER_ENTERING_WORLD", function()
	local r = ns.round
	if r then r.calm, r.key = GetTime() + 8, nil end
end)

---------------------------------------------------------------- Hilfszeichen im Chat ausblenden
local function hidden(max, r)
	if r.game == "roul" and max >= 101 and max <= 200 then return true end
	return max >= 2000 and max <= 2180 or max >= 3001 and max <= 9000 or max >= 12001 and max <= 12500 or max >= 100001 and max <= 980000
end
local lastRound, lastT
local function filter(_, _, text)
	local r = ns.round
	if r and not r.practice then lastRound, lastT = r, GetTime()
	elseif lastRound and GetTime() - lastT < 10 then r = lastRound
	else return false end
	if ns.Secret(text) then return false end
	local who, _, max = ns.ParseRoll(text)
	return who ~= nil and hidden(max, r) and seatOf(r, who) ~= nil
end
ns.Filter = filter
ns.On("LOGIN", function()
	local add = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
	if add then add("CHAT_MSG_SYSTEM", filter) end
end)

---------------------------------------------------------------- Üben: alles auf dem eigenen Rechner
function ns.LocalLine(seat, max)
	local r = ns.round
	if E.Line(r.R, seat, rnd(max), max) then after(r) changed() end
end
function ns.Practice(gameId, mode, hard, count)
	if ns.Busy() then return end
	local G = E.games[gameId]
	count = math.max(G.min - 1, math.min(G.max - 1, count))
	local bots = E.Shuffle({ unpack(ns.Bot.NAMES) }, rnd)
	local names = {}
	-- beim Roulette ist ein Gobbo die Bank
	if gameId == "roul" then names[1], names[2] = bots[1], ns.me for i = 2, count do names[i + 1] = bots[i] end
	else names[1] = ns.me for i = 1, count do names[i + 1] = bots[i] end end
	local r = { id = newId(), game = gameId, mode = mode, names = names, practice = true, hard = hard, me = gameId == "roul" and 2 or 1, host = true, think = {}, secrets = {} }
	ns.round = r
	begin(r)
	r.count = count
	E.Line(r.R, 1, rnd(#names), #names)
	after(r)
	changed()
	return r
end
local function brain(r, s)
	local R, G = r.R, game(r)
	if r.game == "death" then return R.turn == s and R.cur end
	if r.game == "roul" then
		if s == 1 then local real, open = G.State(R) return real > 0 and open == 0 and G.SPIN end
		return R.alive[s] and not R.bet[s] and G.BetMax(R, ns.Bot.Bet(R, s, r.hard, rnd))
	end
	if R.phase == "act" and R.actor == s then
		if R.what == "say" then return G.Max(R, ns.Bot.Say(R, s, r.hard, rnd, G.Rank(G.Mine(R, s, r.secrets[s])))) end
		return G.Max(R, ns.Bot.Doubt(R, s, r.hard, rnd) and G.DOUBT or G.TRUST)
	end
	if R.phase == "seal" and S.Needs(R, s) then
		local sec = r.secrets[s]
		if not sec or sec.nr ~= R.nr then
			local plan = ns.Bot[r.game]
			r.secrets[s] = S.Secret(R, s, plan and plan(R, s, r.hard, rnd) or rnd(G.codes) - 1, rnd)
		end
		return "seal"
	end
end
local function wants(r, s) -- muss s gerade handeln?
	local R = r.R
	if r.game == "death" then return R.turn == s end
	if r.game == "roul" then
		if s == 1 then local real, open = game(r).State(R) return real > 0 and open == 0 end
		return R.alive[s] and not R.bet[s]
	end
	return R.phase ~= "open" and S.Needs(R, s)
end
ns.Tick(function()
	local r = ns.round
	if not r or not r.practice or r.state ~= "play" then return end
	local R, now = r.R, GetTime()
	-- Siegel und Aufdecken gehen beim Üben ohne Warten
	local function run(s, sec)
		local max = S.NextMax(R, s, sec)
		while max and not R.over do ns.LocalLine(s, max) max = S.NextMax(R, s, sec) end
	end
	run(r.me, r.secret)
	if R.phase == "open" then for s = 1, R.n do if not R.over and s ~= r.me then run(s, r.secrets[s]) end end return end
	if ns.Showing and ns.Showing() then r.think = {} return end -- erst zu Ende zeigen
	for s = 1, R.n do
		if s ~= r.me and not R.over then
			if not wants(r, s) then r.think[s] = nil
			elseif not r.think[s] then r.think[s] = now + 0.5 + rnd() * 3
			elseif now >= r.think[s] then
				r.think[s] = nil
				local max = brain(r, s)
				if max == "seal" then run(s, r.secrets[s]) elseif max then ns.LocalLine(s, max) end
				return -- höchstens einer je Bild, damit nichts ruckelt
			end
		end
	end
end)
