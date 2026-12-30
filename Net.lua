-- Stammtisch – Net: Nachrichten in der Gilde, Anwesenheit, Abgleich der Bestenliste
local _, ns = ...

local GAME, SYNC, CHAT, RUND = "GPHN4", "GPHN4S", "GPHN4C", "GPHN4R" -- getrennte Kanäle, damit nichts ein Spiel bremst
ns.players = {} -- online mit Addon: [name] = { class, version }
ns.roster = {}  -- Gildenliste
ns.heard = {}   -- hat über den Gildenkanal gesendet, ist also sicher Mitglied
local guildTag  -- Kennung der aktuellen Gilde, steht in jeder Gildennachricht
local token = string.format("%04x%04x", math.random(0, 65535), ns.Now() % 65536) -- Kennung für diese Sitzung

---------------------------------------------------------------- Sende-Warteschlange
-- Der Server erlaubt pro Kanal kurz etwa 10 Nachrichten, danach etwa eine pro Sekunde.
local CAP = { [GAME] = 8, [SYNC] = 6, [CHAT] = 8, [RUND] = 8 }
local queues = {}
for p, c in pairs(CAP) do queues[p] = { tokens = c, q = {} } end
local ticker

-- In manchen Kämpfen (Bosse, Instanzen) hält WoW alle Addon-Nachrichten an.
function ns.CommLocked()
	local f = C_ChatInfo.InChatMessagingLockdown
	if not f then return false end
	local locked = f()
	if ns.Secret(locked) then return true end
	return locked and true or false
end

-- der Kanal, den alle in meiner Gruppe hören
local GROUPS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local function groupChan() return IsInGroup(2) and "INSTANCE_CHAT" or IsInRaid() and "RAID" or "PARTY" end

local function pump(elapsed)
	local busy = false
	local locked = ns.CommLocked()
	for prefix, Q in pairs(queues) do
		Q.tokens = math.min(CAP[prefix], Q.tokens + elapsed)
		while not locked and Q.q[1] and Q.tokens >= 1 do
			local m = Q.q[1]
			-- frei geschriebener Text geht über den dafür vorgesehenen protokollierten Weg
			local fn = m.logged and C_ChatInfo.SendAddonMessageLogged or C_ChatInfo.SendAddonMessage
			local text = m.build and m.build() or m.text
			local res = text and fn(prefix, text, m.chan == "GROUP" and groupChan() or m.chan, m.to)
			if res == 3 or res == 8 or res == 11 then -- gedrosselt oder gesperrt: später nochmal
				Q.tokens = 0
				break
			end
			table.remove(Q.q, 1)
			Q.tokens = Q.tokens - 1
			if m.sent then m.sent(res) end
		end
		if Q.q[1] or Q.tokens < CAP[prefix] then busy = true end
	end
	if not busy and ticker then ticker:Cancel(); ticker = nil end
end

local function enqueue(prefix, m, first)
	if m.chan == "GUILD" and not IsInGuild() then return end
	local q = queues[prefix].q
	if first or m.chan == "GROUP" then -- vor alles, was wartet, aber hinter die anderen an die Gruppe, auch Bestätigungen: Von neunzehn hören sie nie auf
		local at = 1 for i, o in ipairs(q) do if o.chan == "GROUP" then at = i + 1 end end
		table.insert(q, at, m)
	else table.insert(q, m) end
	pump(0)
	if not ticker then ticker = C_Timer.NewTicker(0.25, function() pump(0.25) end) end
end
local function shout(prefix, ...)
	if guildTag then enqueue(prefix, { chan = "GUILD", text = guildTag .. ":" .. table.concat({ ... }, ":") }) end
end
-- Beim Gildenwechsel: nichts mehr losschicken, was noch für die alte Gilde gedacht war
local function dropGuildQueue()
	for _, Q in pairs(queues) do
		for i = #Q.q, 1, -1 do
			if Q.q[i].chan == "GUILD" then
				local m = table.remove(Q.q, i)
				if m.sent then m.sent(11) end
			end
		end
	end
end
function ns.Shout(...) shout(GAME, ...) end
-- Ruf an die Gilde auf dem Chatkanal (Wochenliste, Gruppensuche). logged: enthält frei geschriebenen Text
function ns.ShoutChat(text, logged) if guildTag then enqueue(CHAT, { chan = "GUILD", logged = logged, text = guildTag .. ":" .. text }) end end

-- An alle in der Gruppe, für große Runden: eine Nachricht statt neunzehn. Sie geht vor, sonst wartet nach einer Runde um Gold
-- die nächste, bis alle Deckel verglichen sind. Ohne Bestätigung, darum wiederholt Round.lua, was wichtig ist.
function ns.TellGroup(...)
	local text = table.concat({ ... }, ":")
	enqueue(GAME, { chan = "GROUP", build = function() return IsInGroup() and text or nil end })
end

-- Runden mit der Gilde ohne Gruppe, eigener Kanal. Ohne Bestätigung, Kette.lua und Round.lua fragen selbst nach.
local whispered = {} -- wen wir gerade angeflüstert haben, für den Filter der Systemmeldung
function ns.TellGuild(...) shout(RUND, ...) end
function ns.TellOne(name, ...) whispered[name] = GetTime() enqueue(RUND, { chan = "WHISPER", to = name, text = table.concat({ ... }, ":") }) end
function ns.RoundQueue() return #queues[RUND].q end

---------------------------------------------------------------- Zuverlässige Nachrichten an einen Spieler
-- Jede Nachricht hat eine laufende Nummer und wird wiederholt, bis der andere sie bestätigt.
-- Erst per Flüsternachricht, dann über den Gildenkanal mit Adresse, danach im Wechsel. Der Weg,
-- der funktioniert hat, wird gemerkt. So kommen Züge auch nach Kämpfen und Ladebildschirmen an.
local streams, recv, peers = {}, {}, {}
local resend
local function peer(name)
	local p = peers[name]
	if not p then p = { noWhisper = -1 } peers[name] = p end
	return p
end
local function hear(name) -- back: wann er sich zuletzt nach langer Stille wieder gemeldet hat
	local p, now = peer(name), GetTime()
	if p.heard and now - p.heard > 50 then p.back = now end
	p.heard = now
end
local function key(name) -- kurze Adresse aus dem Namen, falls wir die Kennung noch nicht kennen
	local h = 5381
	for i = 1, #name do h = (h * 33 + name:byte(i)) % 4294967296 end
	return string.format("%08x", h)
end
local function address(name) return (ns.players[name] and ns.players[name].uid) or key(name) end
local function forMe(addr)
	if addr == token or addr == key(ns.me) then return true end
	for alias in pairs(ns.myAliases) do if addr == key(alias) then return true end end
	return false
end

function ns.IsMember(name) return ns.guildKey ~= nil and (ns.heard[name] or ns.roster[name] ~= nil) or false end
function ns.IsFriend(name) local f = ns.Mine().friends[name] return f ~= nil and f.state == "ok" end
-- der gespielte Gegner des Testmodus, siehe Probe.lua. Nachrichten an ihn gehen nie raus.
function ns.IsTest(name) return ns.Probe2 ~= nil and ns.Probe2.ALL[name] == true end
function ns.CanTalk(name) return ns.IsTest(name) and ns.Probe2.on or not ns.IsTest(name) and (ns.IsMember(name) or ns.IsFriend(name)) and not ns.Mine().block[name] end

local function transmit(s, seq)
	local e = s.wait[seq]
	if not e or e.queued then return end
	local p = peer(s.to)
	local now = GetTime()
	local route = p.route or "W"
	if e.tries % 2 == 1 then route = route == "W" and "G" or "W" end
	if not ns.IsMember(s.to) then -- Freunde außerhalb der Gilde erreicht nur eine Flüsternachricht
		route = "W"
		if p.noWhisper > now then e.nextTry = p.noWhisper return end
	elseif route == "W" and p.noWhisper > now then route = "G" end
	if route == "W" then whispered[s.to] = now end
	e.queued, e.route = true, route
	enqueue(s.prefix, {
		chan = route == "W" and "WHISPER" or "GUILD", to = route == "W" and s.to or nil, logged = e.logged,
		build = function()
			if s.wait[seq] ~= e then return nil end -- inzwischen bestätigt
			local low = seq
			for n in pairs(s.wait) do if n < low then low = n end end
			local text = table.concat({ "E", token, seq, low, address(s.to), e.text }, ":")
			if route == "G" then return guildTag and (guildTag .. ":" .. text) end
			return text
		end,
		sent = function(res)
			e.queued = nil
			e.tries = e.tries + 1
			if res == 12 then p.noWhisper = GetTime() + 300 end
			local pause = (res == 12 and 0.1) or (e.tries <= 2 and 2.5) or (e.tries <= 4 and 5) or 10
			e.nextTry = GetTime() + pause
		end,
	})
end
local function checkResend()
	local now, any = GetTime(), false
	for _, s in pairs(streams) do
		local due = {}
		for seq, e in pairs(s.wait) do
			if now > e.expires then
				s.wait[seq] = nil
				if e.fail then e.fail() end
			else
				any = true
				if not e.queued and now >= (e.nextTry or 0) then due[#due + 1] = seq end
			end
		end
		table.sort(due)
		for i = 1, math.min(4, #due) do transmit(s, due[i]) end
	end
	if not any and resend then resend:Cancel() resend = nil end
end
local function reliable(prefix, to, logged, life, text, fail)
	if ns.IsTest(to) then ns.Probe2.Receive(prefix, text) return end
	local id = prefix .. to
	local s = streams[id]
	if not s then s = { prefix = prefix, to = to, seq = 0, wait = {} } streams[id] = s end
	s.seq = s.seq + 1
	s.wait[s.seq] = { text = text, logged = logged, tries = 0, expires = GetTime() + life, fail = fail }
	transmit(s, s.seq)
	if not resend then resend = C_Timer.NewTicker(0.5, checkResend) end
end
local LIFE = { RING = 25, RCAN = 25, RACC = 40, RDEC = 40, I = 80, O = 80, X = 80, D = 80, A = 80, GI = 80, GO = 80, GA = 80, QI = 80, QJ = 25, QL = 80, QN = 80, QS = 80, QR = 29, QX = 80, TQ = 120, TR = 120, E = 20, N = 30 }
function ns.Tell(to, cmd, ...) reliable(GAME, to, false, LIFE[cmd] or 1200, table.concat({ cmd, ... }, ":")) end
function ns.SendText(to, ...) reliable(CHAT, to, true, 600, table.concat({ ... }, ":")) end
function ns.SendCtl(to, cmd, ...)
	if ns.IsTest(to) then return end
	if cmd == "Y" then -- "schreibt gerade" darf verloren gehen
		if peer(to).noWhisper < GetTime() then enqueue(CHAT, { chan = "WHISPER", to = to, text = "Y" }) end
		return
	end
	-- Freundschaftsanfragen haben ihre eigene Leitung, damit nichts anderes sie aufhalten kann
	reliable(cmd == "F" and SYNC or CHAT, to, false, 600, table.concat({ cmd, ... }, ":"))
end
-- Ist noch etwas unterwegs, das er nicht bestätigt hat?
function ns.Sending(to) local s = streams[GAME .. to] return s ~= nil and next(s.wait) ~= nil end
-- Wartet gerade etwas länger auf Bestätigung? (für die Anzeige im Spiel)
function ns.Waiting(to)
	local s = streams[GAME .. to]
	if s then for _, e in pairs(s.wait) do if e.tries >= 2 or (e.queued and ns.CommLocked()) then return true end end end
	return false
end
function ns.RouteInfo(name)
	local p = peer(name)
	local open = 0
	for _, s in pairs(streams) do if s.to == name then for _ in pairs(s.wait) do open = open + 1 end end end
	return "Weg: " .. (p.route == "W" and "Flüstern" or p.route == "G" and "Gildenkanal" or "noch offen") .. ", unbestätigt: " .. open
end
-- Ist jemand noch da? Ohne Bestätigung gilt er als offline.
function ns.Ping(name)
	local p = peer(name)
	if p.ping and GetTime() - p.ping < 20 then return end
	p.ping = GetTime()
	reliable(CHAT, name, false, 14, "W", function()
		if GetTime() - (p.heard or -999) > 14 and not ns.CommLocked() then ns.Offline(name) end
	end)
end
-- War es bis eben fast eine Minute still, waren wir wohl getrennt
function ns.WasGone(name) return GetTime() - (peer(name).back or -999) < 60 end
function ns.Session(name) return peer(name).sid end -- Kennung seiner Sitzung, nach dem Einloggen eine neue
function ns.LastHeard(name) return peer(name).heard or -999 end

-- Der Server meldet "Kein Spieler mit dem Namen ...": sofort auf den Gildenkanal wechseln
ns.Event("CHAT_MSG_SYSTEM", function(text)
	if ns.Secret(text) or not ERR_CHAT_PLAYER_NOT_FOUND_S then return end
	for _, s in pairs(streams) do
		if next(s.wait) and text == ERR_CHAT_PLAYER_NOT_FOUND_S:format(s.to) then
			local p = peer(s.to)
			p.noWhisper = GetTime() + (ns.IsMember(s.to) and 300 or 45)
			if p.route == "W" then p.route = nil end
			if not ns.IsMember(s.to) and GetTime() - (p.heard or -999) > 10 then C_Timer.After(0, function() ns.Offline(s.to) end) end
			for _, e in pairs(s.wait) do if e.route == "W" and not e.queued then e.nextTry = 0 end end
		end
	end
end)

-- Diese gelben Zeilen will niemand sehen, wenn das Addon nur nach Freunden schaut
local function quietFilter(_, _, text)
	if ns.Secret(text) or not ERR_CHAT_PLAYER_NOT_FOUND_S then return false end
	for name, t in pairs(whispered) do
		if GetTime() - t < 15 and text == ERR_CHAT_PLAYER_NOT_FOUND_S:format(name) then return true end
	end
	return false
end
local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
if addFilter then pcall(addFilter, "CHAT_MSG_SYSTEM", quietFilter) end

local deliver -- (prefix, sender, text), siehe Empfang
local function onEnvelope(prefix, chan, sender, text)
	local sid, seq, low, addr, body = text:match("^E:(%w+):(%d+):(%d+):(%w+):(.*)$")
	if not sid or (chan ~= "WHISPER" and not forMe(addr)) then return end
	seq, low = tonumber(seq), tonumber(low)
	enqueue(prefix, { chan = chan == "WHISPER" and "WHISPER" or "GUILD", to = chan == "WHISPER" and sender or nil,
		text = (chan == "WHISPER" and "" or guildTag .. ":") .. "K:" .. sid .. ":" .. seq }, true)
	local id = prefix .. sender
	local r = recv[id]
	if not r or r.sid ~= sid then r = { sid = sid, expect = low, buf = {} } recv[id] = r end
	if ns.CanTalk(sender) then ns.Heard(sender, sid) end
	if seq >= r.expect then r.buf[seq] = body end
	while r.buf[r.expect] or r.expect < low do
		local b = r.buf[r.expect]
		r.buf[r.expect] = nil
		r.expect = r.expect + 1
		if b then deliver(prefix, sender, b) end
	end
end
local function onAck(prefix, chan, sender, text)
	local sid, seq = text:match("^K:(%w+):(%d+)$")
	if sid ~= token then return end
	local s = streams[prefix .. sender]
	seq = tonumber(seq)
	if s and s.wait[seq] then
		s.wait[seq] = nil
		peer(sender).route = chan == "WHISPER" and "W" or "G"
	end
	hear(sender)
end

---------------------------------------------------------------- Datensätze
local function pack(name, r)
	local t = { name, r.c, string.format("%.0f", r.v) }
	for _, g in ipairs(ns.GAMES) do
		local s = r[g]
		if s and s.w + s.l + s.d > 0 then t[#t + 1] = table.concat({ s.r, s.w, s.l, s.d, s.s, s.b }, ".")
		else t[#t + 1] = "-" end
	end
	while t[#t] == "-" and #t > 4 do t[#t] = nil end
	if r.fb then t[#t + 1] = "f" .. r.fb end -- weitester Welpen-Flug
	return table.concat(t, ",")
end

local function unpackRecord(str)
	local t = ns.Split(str, ",")
	if #t < 4 or #t[1] < 2 then return end -- fehlende Spiele (ältere Version) sind erlaubt
	local v = tonumber(t[3])
	if not v or v ~= v or v < 0 or v > 1e11 then return end
	local rec = { c = t[2], v = math.floor(v) }
	for i, g in ipairs(ns.GAMES) do
		local s = ns.NewStats()
		if t[3 + i] and t[3 + i] ~= "-" and not t[3 + i]:find("^f") then
			local p = ns.Split(t[3 + i], ".")
			for k, key in ipairs({ "r", "w", "l", "d", "s", "b" }) do
				local n = tonumber(p[k])
				if not n or n ~= n or n < 0 or n > 1e6 then return end
				s[key] = math.floor(n)
			end
		end
		rec[g] = s
	end
	rec.fb = tonumber(t[#t]:match("^f(%d+)$"))
	return t[1], rec
end

local function digest()
	local sum = 0
	for _, r in pairs(ns.GuildData().records) do sum = sum + r.v end
	return sum
end

local function merge(str)
	local name, r = unpackRecord(str)
	if not name or r.v == 0 or r.v > ns.Now() + 86400 then return end
	local old = ns.Record(name)
	if ns.IsMe(name) then
		-- Eigene Daten nur aus der Gilde zurückholen, wenn lokal nichts mehr da ist (Neuinstallation)
		if old and old.v > 0 then return end
		name = ns.me
	end
	-- ältere Versionen reichen Daten ohne die neuen Spiele weiter: bei gleichem Stand gewinnt der vollständigere
	local function size(q)
		local n = q.fb or 0
		for _, g in ipairs(ns.GAMES) do local s = q[g] n = n + (s and s.w + s.l + s.d or 0) end
		return n
	end
	if not old or r.v > old.v or (r.v == old.v and size(r) > size(old)) then
		ns.GuildData().records[name] = r
		return true
	end
end

function ns.BroadcastMyRecord()
	if ns.guildKey then shout(SYNC, "T", pack(ns.me, ns.MyRecord())) end
end

local lastFull = -999
local fullTimer, sendAll
sendAll = function()
	local left = 60 - (GetTime() - lastFull)
	if left > 0 then -- gerade erst gesendet: nachholen statt vergessen
		if not fullTimer then
			fullTimer = true
			C_Timer.After(left + 0.5, function() fullTimer = nil sendAll() end)
		end
		return
	end
	lastFull = GetTime()
	local buf = ""
	for name, r in pairs(ns.GuildData().records) do
		if r.v > 0 then
			local p = pack(name, r)
			if #buf + #p + 3 > 250 then
				shout(SYNC, "T", buf)
				buf = ""
			end
			buf = (buf == "" and p) or (buf .. ";" .. p)
		end
	end
	if buf ~= "" then shout(SYNC, "T", buf) end
end

local want, wanting = nil, false
local function considerSync(from, theirs)
	theirs = tonumber(theirs) or 0
	if not ns.IsMember(from) or theirs <= digest() then return end
	if not want or theirs > want.sum then want = { from = from, sum = theirs, tag = guildTag } end
	if wanting then return end
	wanting = true
	C_Timer.After(4 + math.random() * 8, function()
		wanting = false
		if want and want.tag == guildTag and want.sum > digest() then ns.SendCtl(want.from, "R") end
		want = nil
	end)
end

---------------------------------------------------------------- Anwesenheit
local lastHello = -999
function ns.Hello(fresh)
	if not ns.guildKey then return end
	if not fresh and GetTime() - lastHello < 120 then return end
	lastHello = GetTime()
	shout(SYNC, "H", ns.Card(fresh))
	if fresh then C_Timer.After(15, ns.Probe) end
end

-- Visitenkarte: Version, Kennung, Klasse, Stand der Bestenliste, Status
function ns.Card(fresh)
	return table.concat({ ns.VERSION, token, ns.myClass or "?", string.format("%.0f", digest()), fresh and 1 or 0,
		ns.db.opts.status, ns.db.opts.pic or 0, ns.db.opts.statusText }, ":")
end

-- Bei manchen Spielern verschluckt Forever Nachrichten im Gildenkanal. Deshalb bekannte
-- Mitspieler, von denen noch nichts kam, einmal direkt ansprechen.
function ns.Probe()
	local n, asked = 0, {}
	local function ask(name)
		local m = ns.roster[name]
		if n < 25 and m and m.online and not ns.players[name] and not asked[name] and not ns.IsMe(name) then
			n = n + 1
			asked[name] = true
			reliable(CHAT, name, false, 40, "Q:" .. ns.Card())
		end
	end
	for name in pairs(ns.GuildData().records) do ask(name) end
	for name in pairs(ns.Chats()) do ask(name) end
	for name, f in pairs(ns.Mine().friends) do if f.state == "ok" then ask(name) end end
end

function ns.Offline(name)
	if ns.players[name] then
		ns.players[name] = nil
		ns.Fire("PLAYERS")
	end
	ns.Fire("OFFLINE", name)
end

local function setStatus(p, status, pic, text)
	pic = tonumber(pic) or 0
	p.pic = pic >= 0 and pic < 1000 and math.floor(pic) or 0
	p.status = ns.StatusInfo(status).id
	p.text = ns.CleanText((text or ""):sub(1, 120))
end
local told
local function newer(v) -- gibt es in der Gilde schon eine neuere Version?
	local a, b = ns.Split(v or "", "."), ns.Split(ns.VERSION, ".")
	if (tonumber(a[1]) or 0) >= 6 then return false end -- Nummern von vor dem Neustart bei 1.0
	for i = 1, 3 do
		local x, y = tonumber(a[i]) or 0, tonumber(b[i]) or 0
		if x ~= y then return x > y end
	end
end
local function seen(name, class, version, status, text, uid, pic)
	local was = ns.players[name]
	-- neue Kennung heißt: der andere hat neu geladen, seine Partien sind weg
	if was and was.uid and uid and was.uid ~= uid then ns.Fire("RELOGGED", name) end
	local p = { class = class or "?", version = version, uid = uid }
	if not told and newer(version) then
		told = true
		ns.Print(ns.Short(name) .. " hat schon Version " .. version .. ". Hol dir das Update, damit alles zusammenpasst.")
	end
	setStatus(p, status, pic or (was and was.pic), text)
	p.member = ns.IsMember(name)
	local f = ns.Mine().friends[name]
	if f then f.c, f.pic = class ~= "?" and class or f.c, p.pic end
	ns.players[name] = p
	ns.Fire("PLAYERS")
	if not was and p.status ~= "inv" then ns.Fire("CAMEONLINE", name) end
	ns.FlushChat(name)
end
-- Irgendeine Nachricht kam an: Der Spieler ist da, auch wenn seine Visitenkarte fehlt
function ns.Heard(name, uid)
	hear(name)
	peer(name).sid = uid or peer(name).sid
	local p = ns.players[name]
	if p then
		if p.uid and p.uid ~= uid then ns.Fire("RELOGGED", name) end
		p.uid = uid
	else
		local m = ns.roster[name]
		seen(name, m and m.class, nil, "on", "", uid)
	end
end
-- Kann der andere um Gold spielen? Ab 1.1.0, nil: Version noch unbekannt. Nummern ab 6 sind von vor dem Neustart.
-- minor: ab dieser zweiten Stelle, 2 für die großen Runden
function ns.Supports(name, minor)
	local p = ns.players[name]
	if not p or not p.version then return nil end
	local a, b = p.version:match("^(%d+)%.(%d+)")
	a, b = tonumber(a), tonumber(b)
	return a ~= nil and a < 6 and (a > 1 or a == 1 and b >= (minor or 1))
end
local statusTimer
function ns.BroadcastStatus()
	if statusTimer then return end -- schnelles Durchklicken zusammenfassen
	statusTimer = true
	C_Timer.After(1.5, function()
		statusTimer = nil
		for name, p in pairs(ns.players) do
			if not ns.IsMember(name) then ns.SendCtl(name, "Z", ns.db.opts.status, ns.db.opts.pic or 0, ns.db.opts.statusText) end
		end
		if ns.guildKey then shout(SYNC, "Z", ns.db.opts.status, ns.db.opts.pic or 0, ns.db.opts.statusText) end
	end)
end

function ns.OnlinePlayers(hidden)
	local l = {}
	for name, p in pairs(ns.players) do
		if hidden or p.status ~= "inv" then l[#l + 1] = { name = name, class = p.class, member = ns.IsMember(name), friend = ns.IsFriend(name) } end
	end
	table.sort(l, function(a, b)
		return a.name < b.name
	end)
	return l
end

local function readRoster()
	if not GetGuildRosterInfo or not GetNumGuildMembers then return end
	local total = GetNumGuildMembers() or 0
	if ns.Secret(total) or total == 0 then return end
	local r, n = {}, 0
	local first = {}
	local myGuid = UnitGUID("player")
	if ns.Secret(myGuid) then myGuid = nil end
	for i = 1, total do
		local name, _, _, _, _, _, _, _, online, _, class, _, _, _, _, _, guid = GetGuildRosterInfo(i)
		if name and not ns.Secret(name, online, class) then
			local full = name
			if ns.forever then
				local t = {}
				for w in name:gmatch("[^%s%-]+") do t[#t + 1] = w end
				full = t[2] and (t[1] .. " " .. t[2]) or t[1]
				first[t[1]] = first[t[1]] == nil and full or false
			else full = ns.Full(name) end
			r[full] = { online = online, class = class }
			n = n + 1
			if myGuid and guid and not ns.Secret(guid) and guid == myGuid and full ~= ns.me then ns.myAliases[full] = true end
		end
	end
	ns.roster, ns.firstNames = r, first
	-- Nur wenn auch Offline-Mitglieder gelistet sind, taugt die Liste zum Aussortieren
	local anyOffline = false
	for _, m in pairs(r) do if not m.online then anyOffline = true break end end
	ns.rosterFull = anyOffline and n == total
	for name in pairs(ns.players) do
		if r[name] and not r[name].online and GetTime() - ns.LastHeard(name) > 20 then ns.Ping(name) end
	end
end

function ns.IsGuildie(name)
	return ns.heard[name] or ns.roster[name] ~= nil or next(ns.roster) == nil
end

function ns.RequestRoster()
	if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
end

-- Daten aus Version 1 und 2 lagen unter falschen Namen ("Gilde-", "Vorname-Nachname")
function ns.Migrate(guild)
	local target = ns.GuildData()
	for k, g in pairs(ns.db.guilds) do
		if k ~= guild and k:sub(1, #guild + 1) == guild .. "-" then
			for name, rec in pairs(g.records or {}) do
				local full = ns.Full(name)
				local old = target.records[full]
				if not old or rec.v > old.v then target.records[full] = rec end
			end
			target.chats = target.chats or {}
			for me, book in pairs(g.chats or {}) do
				local mine = ns.Full(me)
				local t = target.chats[mine] or {}
				target.chats[mine] = t
				for who, c in pairs(book) do
					local full = who == ns.ROOM and who or ns.Full(who)
					if not t[full] then t[full] = c end
				end
			end
			ns.db.guilds[k] = nil
		end
	end
end

local function checkGuild()
	local guild, _, _, realm = GetGuildInfo("player")
	if ns.Secret(guild) then return end
	local gkey = guild and (ns.forever and guild or guild .. "-" .. (realm or ns.realm)) or nil
	if IsInGuild() and not gkey then return end -- Daten noch nicht da
	if gkey == ns.guildKey then return end
	ns.guildKey = gkey
	if gkey and ns.forever then ns.Migrate(guild) ns.Adopt() end
	ns.guildName = guild
	guildTag = gkey and key(gkey) or nil
	-- sauberer Schnitt: alles der alten Gilde vergessen, Freunde bleiben
	dropGuildQueue()
	want = nil
	local keep = {}
	for name, p in pairs(ns.players) do if ns.IsFriend(name) then keep[name] = p end end
	local before = ns.players
	ns.players, ns.heard, ns.roster, ns.firstNames, ns.rosterFull = keep, {}, {}, {}, nil
	for name in pairs(before) do if not keep[name] then ns.Fire("LEFTGUILD", name) end end
	ns.Fire("GUILD")
	if gkey then ns.RequestRoster() end
	if gkey then C_Timer.After(2 + math.random() * 4, function() ns.Hello(true) end) end
	ns.Fire("PLAYERS")
	ns.Fire("RECORDS")
end

function ns.InviteGuildChat()
	local text = "Messenger wie früher, mit Dame, Vier gewinnt und mehr: Holt euch das Addon Stammtisch und tippt /handy!"
	if C_ChatInfo.SendChatMessage then C_ChatInfo.SendChatMessage(text, "GUILD")
	else SendChatMessage(text, "GUILD") end
end

---------------------------------------------------------------- Empfang
local function onCard(sender, text)
	local t = ns.Split(text, ":")
	local ver, tok, class, sum, status, pic = t[2], t[3], t[4], t[5], t[7], t[8]
	if ns.IsMe(sender) then return end
	seen(sender, class, ver, status, table.concat(t, ":", math.min(9, #t + 1)), tok, pic)
	ns.CatchUp(sender)
	considerSync(sender, sum)
end
local function onStatus(sender, text)
	local p = ns.players[sender]
	if not p then return end
	local status, pic, words = text:match("^Z:(%a+):(%d+):(.*)$")
	local hidden = p.status == "inv"
	setStatus(p, status, pic, words)
	ns.Fire("PLAYERS")
	if hidden and p.status ~= "inv" then ns.Fire("CAMEONLINE", sender) end
end
local function onSync(sender, text)
	local cmd = text:sub(1, 1)
	if cmd == "H" then
		if text:match("^H:[^:]*:(%w+)") == token then ns.myAliases[sender] = true return end
		if ns.IsMe(sender) then return end
		onCard(sender, text)
		C_Timer.After(0.3 + math.random() * 3, function() ns.SendCtl(sender, "P", ns.Card()) end)
	elseif ns.IsMe(sender) then
		return
	elseif cmd == "Z" then onStatus(sender, text)
	elseif cmd == "T" then
		local changed = false
		for _, rec in ipairs(ns.Split(text:sub(3), ";")) do
			if merge(rec) then changed = true end
		end
		if changed then ns.Fire("RECORDS") end
	end
end

-- bestätigte Nachrichten, die nur an uns gingen
deliver = function(prefix, sender, text)
	if prefix == GAME then
		ns.OnGameMessage("WHISPER", sender, ns.Split(text, ":"))
		return
	end
	if prefix == SYNC then
		if text:sub(1, 2) == "F:" then ns.OnFriend(sender, text:sub(3)) end
		return
	end
	local cmd = text:sub(1, 1)
	if cmd == "P" or cmd == "Q" then
		onCard(sender, text)
		if cmd == "Q" then ns.SendCtl(sender, "P", ns.Card()) end
	elseif cmd == "R" then if ns.IsMember(sender) then sendAll() end
	elseif cmd == "Z" then onStatus(sender, text)
	elseif cmd == "W" then return
	elseif cmd == "V" then ns.OnWeek(sender, "WHISPER", text:sub(3))
	elseif cmd == "S" then ns.OnSearch(sender, text:sub(3))
	elseif cmd == "C" or cmd == "B" or cmd == "L" then
		local tag, rest = text:match("^%a:(%x+):(.*)$")
		if tag and tag == guildTag and ns.IsMember(sender) then ns.OnRoom(sender, cmd, rest) end
	else ns.OnChatMessage(sender, cmd, text:sub(3)) end
end

local function onMessage(prefix, text, chan, sender)
	-- Während mancher Kämpfe ist der Inhalt gesperrt. Der Absender wiederholt ihn dann später.
	if ns.Secret(prefix, text, chan, sender) then return end
	if not CAP[prefix] or (chan ~= "GUILD" and chan ~= "WHISPER" and not GROUPS[chan]) then return end
	sender = ns.Full(sender)
	if not sender then return end
	if GROUPS[chan] then
		if chan ~= groupChan() then return end -- im Schlachtzug hört PARTY nur die eigene Untergruppe
		if prefix == GAME and not ns.IsMe(sender) and ns.CanTalk(sender) then ns.OnGroup(sender, ns.Split(text, ":")) end
		return
	end
	if chan == "GUILD" then
		-- Nur Nachrichten der Gilde, in der wir jetzt gerade sind. Nachzügler der alten Gilde fallen hier raus.
		local tag, rest = text:match("^(%x+):(.*)$")
		if not guildTag or tag ~= guildTag then return end
		text = rest
		if not ns.IsMe(sender) then ns.heard[sender] = true end
	end
	if ns.Mine().block[sender] then return end
	local cmd = text:sub(1, 2)
	if chan == "WHISPER" and not ns.CanTalk(sender) then
		-- Fremde dürfen nur eine Freundschaftsanfrage schicken oder eine von uns beantworten.
		-- Solange zwischen uns etwas offen ist, dazu die Nachrichten des Deckels und der Start eines Glücksspiels.
		local ask = prefix == SYNC and (cmd == "K:" or text:match("^E:%w+:%d+:%d+:%w+:F:"))
			or prefix == GAME and (ns.Deckel.Open(sender) or ns.Unsettled(sender)) and (cmd == "K:" or text:match("^E:%w+:%d+:%d+:%w+:T[QRC]:") or text:match("^E:%w+:%d+:%d+:%w+:G[SK]:"))
		if not ask then return end
	end
	if prefix == SYNC then
		if cmd == "E:" and not ns.IsMe(sender) then onEnvelope(prefix, chan, sender, text)
		elseif cmd == "K:" and not ns.IsMe(sender) then onAck(prefix, chan, sender, text)
		elseif chan == "GUILD" then onSync(sender, text) end
		return
	end
	if ns.IsMe(sender) then return end
	if prefix == RUND then if ns.IsMember(sender) then ns.OnGuildRound(sender, ns.Split(text, ":")) end return end
	if cmd == "E:" then onEnvelope(prefix, chan, sender, text)
	elseif cmd == "K:" then onAck(prefix, chan, sender, text)
	elseif prefix == GAME and chan == "GUILD" then ns.OnGameMessage(chan, sender, ns.Split(text, ":"))
	elseif prefix == CHAT and chan == "GUILD" and cmd == "C:" then ns.OnRoom(sender, "C", text:sub(3))
	elseif prefix == CHAT and chan == "GUILD" and cmd == "V:" then ns.OnWeek(sender, chan, text:sub(3))
	elseif prefix == CHAT and chan == "GUILD" and cmd == "S:" then ns.OnSearch(sender, text:sub(3))
	elseif prefix == CHAT and text == "Y" then ns.OnChatMessage(sender, "Y", "") end
end
-- Zeile an den Gildenraum: Ruf an alle, dazu bestätigt an bis zu zehn, die online sind
function ns.ShoutRoom(id, t, text)
	if not guildTag then return end
	enqueue(CHAT, { chan = "GUILD", logged = true, text = table.concat({ guildTag, "C", id, t, text }, ":") })
	local n = 0
	for _, p in ipairs(ns.OnlinePlayers(true)) do
		if p.member and n < 10 then
			n = n + 1
			reliable(CHAT, p.name, true, 300, table.concat({ "C", guildTag, id, t, text }, ":"))
		end
	end
end
function ns.TellRoom(to, cmd, ...) if guildTag then reliable(CHAT, to, cmd == "B", 60, table.concat({ cmd, guildTag, ... }, ":")) end end
function ns.GuildTag() return guildTag end
ns.Event("CHAT_MSG_ADDON", onMessage)
ns.Event("CHAT_MSG_ADDON_LOGGED", onMessage)

ns.Event("GUILD_ROSTER_UPDATE", function() checkGuild(); if IsInGuild() then readRoster() end end)
ns.Event("PLAYER_GUILD_UPDATE", function() checkGuild() end)

function ns.StartNet()
	C_ChatInfo.RegisterAddonMessagePrefix(GAME)
	C_ChatInfo.RegisterAddonMessagePrefix(SYNC)
	C_ChatInfo.RegisterAddonMessagePrefix(CHAT)
	C_ChatInfo.RegisterAddonMessagePrefix(RUND)
	checkGuild()
	ns.RequestRoster()
	C_Timer.After(4, ns.GreetFriends)
	-- Freunde außerhalb der Gilde: regelmäßig schauen, ob sie noch da sind
	C_Timer.NewTicker(150, function()
		for name in pairs(ns.players) do
			if not ns.IsMember(name) and GetTime() - ns.LastHeard(name) > 120 then ns.Ping(name) end
		end
	end)
end
function ns.GreetFriends()
	ns.Deckel.Greet()
	for name, f in pairs(ns.Mine().friends) do
		if f.state == "ok" and not ns.players[name] then reliable(CHAT, name, false, 12, "Q:" .. ns.Card()) end
		if f.state == "out" then ns.SendCtl(name, "F", "req", ns.Number(ns.me), ns.myClass, ns.db.opts.pic or 0) end
	end
end
