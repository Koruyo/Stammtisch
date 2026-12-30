-- Stammtisch – Chat: Messenger wie früher, mit Status, Offline-Nachrichten und Smileys
local _, ns = ...

ns.ROOM = "*" -- der eigene Gildenraum, getrennt vom normalen Gildenchat
ns.STATUS = {
	{ id = "on", name = "Online", c = { 0.31, 0.84, 0.46 } },
	{ id = "away", name = "Abwesend", c = { 1, 0.78, 0.27 } },
	{ id = "dnd", name = "Nicht stören", c = { 1, 0.37, 0.34 } },
	{ id = "inv", name = "Unsichtbar", c = { 0.62, 0.66, 0.76 } },
}
ns.SMILEYS = { { ":)", "s1" }, { ";)", "s2" }, { ":D", "s3" }, { ":(", "s4" }, { ":P", "s5" }, { ":O", "s6" },
	{ "xD", "s7" }, { ":'(", "s8" }, { ">:(", "s9" }, { "*_*", "s10" }, { "B)", "s11" }, { "<3", "s12" } }
local KEEP = 80
ns.typing = {}

function ns.StatusInfo(id)
	for _, s in ipairs(ns.STATUS) do if s.id == id then return s end end
	return ns.STATUS[1]
end
function ns.StatusOf(name)
	if ns.IsMe(name) then return ns.db.opts.status end
	local p = ns.players[name]
	if not p or p.status == "inv" then return nil end
	return p.status or "on"
end

-- Nostalgie: jeder bekommt eine feste Nummer, berechnet aus dem Namen
function ns.Number(name)
	local h = 5381
	for i = 1, #name do h = (h * 33 + name:byte(i)) % 899999999 end
	local s = string.format("%09.0f", h + 100000000)
	return s:sub(1, 3) .. "-" .. s:sub(4, 6) .. "-" .. s:sub(7, 9)
end

---------------------------------------------------------------- Verlauf
local function book()
	return ns.Mine().chats
end
function ns.Chat(peer, create)
	if peer == ns.ROOM then -- gehört zur Gilde, nicht zum Charakter
		local g = ns.GuildData()
		if not g.room then g.room = { log = {}, unread = 0 } end
		return g.room
	end
	if ns.IsTest(peer) then return ns.Probe2.chat or create and { log = {}, unread = 0 } or nil end
	local b = book()
	if not b[peer] and create then b[peer] = { log = {}, unread = 0 } end
	return b[peer]
end
function ns.Chats() return book() end

-- Eintrag: d = 1 ich, 2 der andere, 0 Hinweis. x = Text, t = Zeit, n = Absender (Raum), ok = zugestellt
local function add(peer, e)
	local c = ns.Chat(peer, true)
	e.t = e.t or ns.Now()
	table.insert(c.log, e)
	while #c.log > KEEP do table.remove(c.log, 1) end
	c.last = e.t
	ns.Fire("CHAT", peer, e)
	return e
end
ns.AddLine = add

function ns.MarkRead(peer)
	local c = ns.Chat(peer)
	if c and c.unread > 0 then c.unread = 0 ns.Fire("UNREAD") end
end
function ns.Unread()
	local n = 0
	for peer, c in pairs(book()) do if peer ~= ns.ROOM then n = n + c.unread end end
	return n
end

---------------------------------------------------------------- Darstellung: Smileys einsetzen
local function plain(s) return (s:gsub("(%W)", "%%%1")) end
local order = {}
for _, s in ipairs(ns.SMILEYS) do order[#order + 1] = s end
table.sort(order, function(a, b) return #a[1] > #b[1] end)
function ns.Pretty(text, size)
	for _, s in ipairs(order) do
		local tex = "|T" .. (ns.PATH .. "Textures\\" .. s[2]) .. ":" .. size .. ":" .. size .. "|t"
		-- nur als eigenes Wort, damit z. B. Links heil bleiben
		text = (" " .. text .. " "):gsub("(%s)" .. plain(s[1]) .. "%f[%s]", function(a) return a .. tex end):sub(2, -2)
	end
	return text
end
-- Text von Mitspielern: Steuerzeichen entschärfen, damit niemand falsche Links oder Bilder einbaut
local function clean(text)
	return (text:gsub("[%c]", " "):gsub("|", "||"))
end
ns.CleanText = clean

---------------------------------------------------------------- Senden
function ns.SendChat(peer, text)
	text = text:gsub("[%c]", " "):match("^%s*(.-)%s*$")
	if text == "" then return end
	if peer == ns.ROOM then
		if not ns.guildKey then return end
		local id, t = string.format("%x", math.random(65536, 16777215)), ns.Now()
		add(peer, { d = 1, x = clean(text), id = id, t = t, who = ns.me, ok = true })
		ns.ShoutRoom(id, t, text)
		ns.MarkRead(peer)
		ns.Sound("send")
		return true
	end
	if not ns.CanTalk(peer) then
		ns.Fire("NOTICE", ns.Short(peer) .. " ist nicht in deiner Gilde. Füge ihn als Freund hinzu.")
		return
	end
	local e = add(peer, { d = 1, x = clean(text), raw = text, id = string.format("%x", math.random(1, 1048575)) })
	if ns.StatusOf(peer) then
		e.sentAt = ns.Now()
		ns.SendText(peer, "T", e.id, text)
	end
	ns.Sound("send")
	return true
end

-- Zurückgehaltene Nachrichten zustellen, sobald der andere online ist
function ns.FlushChat(peer)
	local c = ns.Chat(peer)
	if not c then return end
	for _, e in ipairs(c.log) do
		if e.d == 1 and not e.ok and e.raw and ns.Now() - (e.sentAt or 0) > 600 then
			e.sentAt = ns.Now()
			ns.SendText(peer, "T", e.id, e.raw)
		end
	end
end

local lastTyping = {}
function ns.IAmTyping(peer)
	if peer == ns.ROOM or not ns.StatusOf(peer) then return end
	if GetTime() - (lastTyping[peer] or -99) < 5 then return end
	lastTyping[peer] = GetTime()
	ns.SendCtl(peer, "Y")
end

-- minutes: nach dieser Zeit geht „Nicht stören“ von selbst wieder aus. Ohne Angabe bleibt der Status.
function ns.SetStatus(id, text, minutes)
	local o = ns.db.opts
	if id then
		if id == "dnd" and o.status ~= "dnd" then o.dndBack = o.status end
		o.dndUntil = id == "dnd" and minutes and ns.Now() + minutes * 60 or nil
		o.status = id
		if id == "dnd" and ns.DeclineAll then ns.DeclineAll() end
	end
	if text then ns.db.opts.statusText = clean(text) end
	ns.BroadcastStatus()
	ns.Fire("PLAYERS")
end

ns.QUIET = { { 15, "15 Min" }, { 30, "30 Min" }, { 60, "1 Std" }, { 180, "3 Std" }, { 0, "Dauerhaft" } }
function ns.Quiet(minutes) ns.SetStatus("dnd", nil, minutes > 0 and minutes or nil) end
local function wake()
	local o = ns.db.opts
	if o.status == "dnd" and o.dndUntil and ns.Now() >= o.dndUntil then
		ns.SetStatus(o.dndBack or "on")
		ns.Fire("NOTICE", "Die Ruhe ist vorbei, du bist wieder erreichbar.")
	end
end
ns.Event("PLAYER_LOGIN", function() wake() C_Timer.NewTicker(5, wake) end)

---------------------------------------------------------------- Empfang
function ns.OnChatMessage(sender, cmd, rest)
	if not ns.CanTalk(sender) then return end
	if C_FriendList and C_FriendList.IsIgnored and C_FriendList.IsIgnored(ns.forever and sender or ns.Short(sender)) then return end
	if cmd == "T" then
		local id, text = rest:match("^(%x+):(.+)$")
		if not id then return end
		ns.SendCtl(sender, "K", id)
		local c = ns.Chat(sender, true)
		for i = #c.log, math.max(1, #c.log - 40), -1 do
			if c.log[i].d == 2 and c.log[i].id == id then return end -- schon da
		end
		c.unread = c.unread + 1
		ns.typing[sender] = nil
		local e = add(sender, { d = 2, x = clean(text), id = id })
		ns.Fire("NEWCHAT", sender, e)
		ns.Fire("UNREAD")
	elseif cmd == "K" then
		local c = ns.Chat(sender)
		if not c then return end
		for i = #c.log, 1, -1 do
			local e = c.log[i]
			if e.d == 1 and e.id == rest then
				e.ok, e.raw = true, nil
				ns.Fire("CHAT", sender)
				return
			end
		end
	elseif cmd == "Y" then
		ns.typing[sender] = GetTime()
		ns.Fire("TYPING", sender)
	end
end

---------------------------------------------------------------- Gildenraum
local function has(log, id)
	for i = #log, 1, -1 do if log[i].id == id then return true end end
end
local answered, asked = {}, {}
function ns.OnRoom(sender, cmd, rest)
	local c = ns.Chat(ns.ROOM)
	if cmd == "C" then
		local id, t, text = rest:match("^(%x+):(%d+):(.+)$")
		if not id or has(c.log, id) then return end
		t = tonumber(t)
		if t > ns.Now() + 60 or t < ns.Now() - 900 then t = ns.Now() end
		if ns.IsMine(sender) then -- eigener Twink
			add(ns.ROOM, { d = 1, x = clean(text), who = sender, id = id, t = t, ok = true })
			return
		end
		c.unread = math.min(99, c.unread + 1)
		local e = add(ns.ROOM, { d = 2, x = clean(text), n = ns.Short(sender), who = sender, id = id, t = t, ok = true })
		ns.Fire("NEWCHAT", ns.ROOM, e)
		ns.Fire("UNREAD")
	elseif cmd == "L" then -- jemand hat etwas verpasst und fragt danach
		if GetTime() - (answered[sender] or -999) < 60 then return end
		answered[sender] = GetTime()
		local since = tonumber(rest) or 0
		local from = math.max(1, #c.log - 24)
		for i = from, #c.log do
			local e = c.log[i]
			if e.t > since and e.id and e.who then ns.TellRoom(sender, "B", e.id, e.t, e.who .. ";" .. e.x:gsub("||", "|")) end
		end
	elseif cmd == "B" then
		if not asked[sender] then return end -- nur Antworten auf unsere eigene Frage
		local id, t, who, text = rest:match("^(%x+):(%d+):([^;]+);(.+)$")
		t = tonumber(t)
		if not id or has(c.log, id) or t > ns.Now() + 60 then return end
		local mine = ns.IsMine(who)
		local at = #c.log + 1
		while at > 1 and c.log[at - 1].t > t do at = at - 1 end
		table.insert(c.log, at, { d = mine and 1 or 2, x = clean(text), n = not mine and ns.Short(who) or nil, who = who, id = id, t = t, ok = true })
		while #c.log > KEEP do table.remove(c.log, 1) end
		c.last = c.log[#c.log].t
		if not mine then c.unread = math.min(99, c.unread + 1) end
		ns.Fire("CHAT", ns.ROOM)
		ns.Fire("UNREAD")
		ns.Fire("CAUGHTUP") -- wer den Raum gerade offen hat, hat es schon gelesen
	end
end
-- Nach dem Einloggen zwei Mitspieler fragen, was im Raum los war
local askCount = 0
function ns.CatchUp(name)
	if askCount >= 2 or asked[name] or not ns.IsMember(name) then return end
	askCount = askCount + 1
	asked[name] = true
	local tag = ns.GuildTag()
	C_Timer.After(askCount == 1 and 2 or 14, function()
		if ns.GuildTag() ~= tag then return end
		local log = ns.Chat(ns.ROOM).log
		ns.TellRoom(name, "L", log[#log] and math.max(0, log[#log].t - 600) or 0)
	end)
end
ns.On("GUILD", function()
	askCount, asked, answered = 0, {}, {}
	ns.Fire("CHAT", ns.ROOM)
	ns.Fire("UNREAD")
end)

---------------------------------------------------------------- Spiele im Verlauf festhalten
ns.On("OVER", function(m)
	if m.bot then return end
	local t = m.result == 1 and "Du gewinnst" or m.result == -1 and (m.oppName .. " gewinnt") or m.result == 0 and "Unentschieden" or "Ohne Wertung"
	add(m.opp, { d = 0, x = ns.GameTitle(m.game, m.stake, m.srv) .. ": " .. t, g = m.game })
end)
