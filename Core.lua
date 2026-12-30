-- Stammtisch – Core: Datenbank, Events, Hilfsfunktionen
local ADDON, ns = ...

ns.VERSION = "1.6.0"
ns.PATH = "Interface\\AddOns\\Stammtisch\\"
ns.GAMES = { "ttt", "ssp", "vier", "dame", "murmel", "schub", "schach", "raub", "schiff", "kniffel", "flug" } -- neue Spiele nur hinten anhängen, die Reihenfolge steckt in der Bestenliste
ns.PLAY = {} -- alles, was man spielen kann: dazu die Glücksspiele, die nicht für die Bestenliste zählen
for i, g in ipairs(ns.GAMES) do ns.PLAY[i] = g end
for _, g in ipairs({ "hoch", "tod", "muenze" }) do ns.PLAY[#ns.PLAY + 1] = g end
ns.GAME_NAME = {
	ttt = "Tic Tac Toe", ssp = "Schere Stein Papier", vier = "Vier gewinnt",
	dame = "Dame", murmel = "Murmelrempler", schub = "Schiebekiste", schach = "Schach", raub = "Räuberschach",
	schiff = "Schiffe versenken", kniffel = "Kniffel", flug = "Welpen-Flug",
	hoch = "Hoher Wurf", tod = "Todeswurf", muenze = "Münzwurf",
}
ns.GAME_ICON = { ttt = "grid", ssp = "scis", vier = "four", dame = "crown", murmel = "marble", schub = "gem", schach = "knight", raub = "flag", schiff = "flag", kniffel = "grid", flug = "gem" }
ns.MODES = {
	ttt = { { id = "c", name = "Klassisch" }, { id = "e", name = "Endlos" } },
	ssp = { { id = "2", name = "Kurz: 2 Siege" }, { id = "3", name = "Lang: 3 Siege" } },
	vier = { { id = "c", name = "Klassisch" }, { id = "g", name = "Groß: 9 x 7" } },
	dame = { { id = "c", name = "Schlagzwang" }, { id = "f", name = "Freies Spiel" } },
	murmel = { { id = "m", name = "Windmühle" }, { id = "g", name = "Festung" }, { id = "r", name = "Felsengarten" }, { id = "y", name = "Wildnis" }, { id = "s", name = "Ein Fels" }, { id = "c", name = "Freie Insel" } },
	schub = { { id = "k", name = "Bis 60" }, { id = "l", name = "Bis 120" } },
	schach = { { id = "c", name = "Klassisch" }, { id = "h", name = "König des Hügels" } },
	raub = { { id = "c", name = "Klassisch" } },
	schiff = { { id = "c", name = "Klassisch" }, { id = "t", name = "Treffer: nochmal" } },
	kniffel = { { id = "k", name = "Kurz: 7 Runden" }, { id = "l", name = "Ganz: 13" } },
	flug = { { id = "1", name = "Ein Flug" }, { id = "3", name = "Drei Flüge" } },
	hoch = { { id = "1", name = "Ein Würfel" }, { id = "2", name = "Zwei Würfel" } },
	tod = { { id = "100", name = "Ab 100" }, { id = "1000", name = "Ab 1000" } },
	muenze = { { id = "1", name = "Ein Wurf" }, { id = "3", name = "Bester aus drei" } },
}
ns.EMOTES = { "Gut gespielt!", "Haha!", "Ups ...", "Viel Glück!", "Zu leicht!", "Für die Gilde!" }

ns.defaults = {
	status = "on", statusText = "", combatHide = false, bubble = false, minimap = true, mmAngle = 205,
	scale = 0.9, mode = {}, level = "e", style = "on", bg = "style", dim = 0.45, fx = true, dragons = true, dragonFrame = true, bigGames = false, gameScale = 1.2,
	vol = 2, snd = {}, calls = "all", strangers = true, pic = 0,
	askQuiet = true, weekShare = "both", weekRemind = true, lfgShow = "both", lfgTo = "both",
	guildRounds = true, -- Einladungen zu Runden mit der Gilde
	goldOn = true, goldMax = 100, goldTold = false, -- Spielen um Gold, Höchsteinsatz in Gold
	srvRoll = false, -- Glücksspiele mit dem /roll des Servers
}

_G.BINDING_HEADER_STAMMTISCH = "Stammtisch"
_G.BINDING_NAME_STAMMTISCH_TOGGLE = "Stammtisch öffnen/schließen"

---------------------------------------------------------------- interne Signale
local listeners = {}
function ns.On(signal, fn)
	listeners[signal] = listeners[signal] or {}
	table.insert(listeners[signal], fn)
end
function ns.Fire(signal, ...)
	local l = listeners[signal]
	if not l then return end
	for i = 1, #l do
		-- ein Fehler an einer Stelle darf den Rest (z. B. den Spielstart) nicht aufhalten
		local ok, err = pcall(l[i], ...)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end

---------------------------------------------------------------- Spiel-Events
local frame = CreateFrame("Frame")
local handlers = {}
function ns.Event(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		pcall(frame.RegisterEvent, frame, event)
	end
	table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
	local l = handlers[event]
	if l then for i = 1, #l do l[i](...) end end
end)

---------------------------------------------------------------- Helfer
-- Der moderne Client kann "geheime" Werte liefern, die man nicht vergleichen darf.
function ns.Secret(...)
	if not issecretvalue then return false end
	for i = 1, select("#", ...) do
		if issecretvalue((select(i, ...))) then return true end
	end
	return false
end

function ns.Now()
	return (GetServerTime and GetServerTime()) or time()
end

-- In WoW Forever heißen Charaktere "Vorname Nachname", ohne Realm. Je nach Stelle liefert
-- der Client aber "Vorname Nachname", "Vorname-Nachname" oder noch einen Realm dahinter.
-- Full macht daraus immer dieselbe Schreibweise, und nur diese kann man anflüstern.
ns.forever = WOW_PROJECT_ID == 18 or math.floor((select(4, GetBuildInfo()) or 0) / 1000) == 16
function ns.Full(name)
	if not name or name == "" then return nil end
	if not ns.forever then
		if name:find("-", 1, true) or (ns.realm or "") == "" then return name end
		return name .. "-" .. ns.realm
	end
	local t = {}
	for w in name:gmatch("[^%s%-]+") do t[#t + 1] = w end
	local one, two = t[1], t[2] and (t[1] .. " " .. t[2])
	if not one then return nil end
	if two and (two == ns.me or ns.roster[two]) then return two end
	if one == ns.me or ns.roster[one] then return one end
	if two then return two end
	if ns.me and ns.me:match("^%S+") == one then return ns.me end
	return ns.firstNames and ns.firstNames[one] or one
end

function ns.Short(name)
	return (name and name:match("^[^%s%-]+")) or name or "?"
end
-- Voller Name für Listen
function ns.Long(name)
	return ns.forever and name or ns.Short(name)
end

function ns.IsMe(name)
	return name == ns.me or (ns.myAliases and ns.myAliases[name]) or false
end

-- auch die anderen Charaktere auf diesem Account
function ns.IsMine(name)
	return ns.IsMe(name) or (name ~= nil and ns.db.chars[name] ~= nil)
end

function ns.Split(s, sep)
	local t = {}
	for part in (s .. sep):gmatch("(.-)%" .. sep) do t[#t + 1] = part end
	return t
end

function ns.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffc845Stammtisch|r: " .. msg)
end

function ns.InCombat()
	return InCombatLockdown() and true or false
end

---------------------------------------------------------------- Datenbank
-- Alles, was zum Charakter gehört und einen Gildenwechsel übersteht
function ns.Mine()
	local all = ns.db.chars
	local m = all[ns.me]
	if not m then
		m = { friends = {}, chats = {}, duel = {}, block = {}, mute = {} }
		all[ns.me] = m
	end
	m.tab = m.tab or {} -- Deckel, siehe Deckel.lua
	-- Glücksspiele um Gold, deren Start noch nicht bestätigt ist, siehe Match.lua: late beim Gast, tell beim Einladenden
	m.late, m.tell = m.late or {}, m.tell or {}
	m.rounds = m.rounds or {} -- Runden um Gold, siehe Round.lua
	m.live = m.live or {} -- laufende Goldspiele mit /roll: Wer mittendrin verschwindet, hat verloren
	-- Einsätze standen hier zuerst in Gold, jetzt in Silber
	if m.unit ~= "s" then
		for _, l in ipairs({ m.late, m.live, m.rounds }) do for _, e in pairs(l) do if e.stake then e.stake = e.stake * 100 end end end
		m.unit = "s"
	end
	return m
end
-- Bis Version 3 lagen Chats und Bilanz bei der Gilde
function ns.Adopt()
	local m = ns.Mine()
	for _, g in pairs(ns.db.guilds) do
		for what, into in pairs({ chats = m.chats, duel = m.duel }) do
			local old = g[what] and g[what][ns.me]
			if old then
				for who, v in pairs(old) do if who ~= "*" and not into[who] then into[who] = v end end
				g[what][ns.me] = nil
			end
		end
	end
end

-- Bilanz gegen einzelne Gegner, für die persönliche Rangliste
function ns.Duels()
	return ns.Mine().duel
end
function ns.AddDuel(opp, game, res, class)
	local all = ns.Duels()
	local d = all[opp] or { g = {}, s = 0 }
	all[opp] = d
	d.g[game] = d.g[game] or { w = 0, l = 0, d = 0 }
	local k = res > 0 and "w" or res < 0 and "l" or "d"
	d.g[game][k] = d.g[game][k] + 1
	-- laufende Serie gegen diesen Gegner: positiv Siege, negativ Niederlagen
	if res > 0 then d.s = math.max(0, d.s) + 1 elseif res < 0 then d.s = math.min(0, d.s) - 1 else d.s = 0 end
	d.t, d.c = ns.Now(), class or d.c
end
-- game: ein Spiel oder "all". Sortiert nach eigener Bilanz.
function ns.PersonalRanking(game)
	local list = {}
	for name, d in pairs(ns.Duels()) do
		local e = { name = name, class = d.c, w = 0, l = 0, d = 0, s = d.s }
		for g, q in pairs(d.g) do
			if game == "all" or game == g then e.w, e.l, e.d = e.w + q.w, e.l + q.l, e.d + q.d end
		end
		e.n = e.w + e.l + e.d
		e.diff = e.w - e.l
		if e.n > 0 then list[#list + 1] = e end
	end
	table.sort(list, function(a, b)
		if a.diff ~= b.diff then return a.diff > b.diff end
		if a.w ~= b.w then return a.w > b.w end
		return a.name < b.name
	end)
	for i, e in ipairs(list) do e.rank = i end
	return list
end

local function newStats() return { r = 1000, w = 0, l = 0, d = 0, s = 0, b = 0 } end
ns.NewStats = newStats

function ns.GuildData()
	local key = ns.guildKey or "-"
	local g = ns.db.guilds[key]
	if not g then g = { records = {} }; ns.db.guilds[key] = g end
	return g
end

function ns.Record(name, create)
	local recs = ns.GuildData().records
	if not recs[name] and create then
		recs[name] = { c = "?", v = 0 }
	end
	local r = recs[name]
	if r then for _, g in ipairs(ns.GAMES) do r[g] = r[g] or newStats() end end
	return r
end

function ns.MyRecord()
	local r = ns.Record(ns.me, true)
	r.c = ns.myClass or r.c
	return r
end

function ns.Rating(name, game)
	local r = ns.Record(name)
	return r and r[game].r or 1000
end

-- Gesamtpunkte über alle Spiele
function ns.Total(name)
	local r, p = ns.Record(name), 1000
	if r then for _, g in ipairs(ns.GAMES) do p = p + r[g].r - 1000 end end
	return p
end

-- Sortierte Bestenliste. game: ein Spiel oder "all"
function ns.Ranking(game)
	local list = {}
	for name, r in pairs(ns.GuildData().records) do
		local member = not ns.rosterFull or ns.roster[name] or ns.IsMe(name)
		if member then
			local e = { name = name, class = r.c }
			if game == "all" then
				e.points, e.w, e.l, e.d, e.s = 1000, 0, 0, 0, 0
				for _, g in ipairs(ns.GAMES) do
					local s = r[g]
					if s then
						e.points = e.points + s.r - 1000
						e.w, e.l, e.d, e.s = e.w + s.w, e.l + s.l, e.d + s.d, math.max(e.s, s.b)
					end
				end
			else
				local g = r[game] or newStats()
				e.points, e.w, e.l, e.d, e.s = g.r, g.w, g.l, g.d, g.b
			end
			if e.w + e.l + e.d > 0 then list[#list + 1] = e end
		end
	end
	table.sort(list, function(a, b)
		if a.points ~= b.points then return a.points > b.points end
		if a.w ~= b.w then return a.w > b.w end
		return a.name < b.name
	end)
	for i, e in ipairs(list) do e.rank = i end
	return list
end

function ns.DeepCopy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = ns.DeepCopy(v) end
	return c
end
ns.Event("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	StammtischDB = StammtischDB or {}
	local db = StammtischDB
	db.guilds = db.guilds or {}
	db.chars = db.chars or {}
	db.opts = db.opts or {}
	for k, v in pairs(ns.defaults) do
		if db.opts[k] == nil then
			if type(v) == "table" then
				local c = {}
				for a, b in pairs(v) do c[a] = b end
				v = c
			end
			db.opts[k] = v
		end
	end
	for _, g in ipairs(ns.PLAY) do db.opts.mode[g] = db.opts.mode[g] or ns.MODES[g][1].id end
	for _, g in ipairs(ns.ROUNDS) do db.opts.mode[g] = db.opts.mode[g] or ns.MODES[g][1].id end -- manche gibt es nur als Runde
	if db.opts.dnd ~= nil then -- aus Version 1
		if db.opts.dnd then db.opts.status = "dnd" end
		db.opts.dnd = nil
	end
	if (db.version or 1) < 3 then -- ab Version 3 bleibt das Handy im Kampf offen, wenn man es nicht anders will
		db.version = 3
		db.opts.combatHide = false
	end
	if (db.version or 1) < 4 then db.version = 4 db.opts.bubble = false end -- dafür gibt es jetzt den Minimap-Knopf
	if (db.version or 1) < 5 then db.version = 5 if (tonumber(db.opts.pic) or 0) > 100 then db.opts.pic = 111 end db.opts.style, db.opts.bg = "on", tostring(db.opts.bg):sub(1, 4) == "bild" and db.opts.bg or "style" end
	if (db.version or 1) < 8 then db.version = 8 db.opts.mode.murmel = "m" end -- neue Inseln mit Mauern
	db.opts.mode.murmel = ({ w = "m", b = "g", f = "r", z = "y" })[db.opts.mode.murmel] or db.opts.mode.murmel
	-- entfernte Styles: auf einen ähnlichen wechseln
	db.opts.style = ({ wo = "on", ei = "ma" })[db.opts.style] or db.opts.style
	ns.db = db
end)

ns.Event("PLAYER_LOGIN", function()
	ns.myAliases = {}
	if ns.forever then
		local first, last = UnitName("player")
		ns.realm = ""
		if last and last ~= "" and not first:find("[%s%-]") then first = first .. " " .. last end
		ns.me = ns.Full(first)
	else
		local name, realm = UnitFullName("player")
		if not realm or realm == "" then
			realm = (GetNormalizedRealmName and GetNormalizedRealmName())
				or (GetRealmName() or ""):gsub("[%s%-]", "")
		end
		ns.realm = realm
		ns.me = realm ~= "" and (name .. "-" .. realm) or name
	end
	ns.myClass = select(2, UnitClass("player"))
	ns.Adopt()
	ns.CreateUI()
	ns.StartNet()
end)

---------------------------------------------------------------- Öffentliche Schnittstelle
-- Andere Addons (z. B. ein bestehendes Gildenaddon) können das hier aufrufen:
--   Stammtisch_Toggle()            Handy auf/zu
--   Stammtisch.Open("ttt")         direkt auf eine Seite: "chat", "spiele", "rank" oder ein Spiel wie "vier"
--   Stammtisch.GetRanking("all")   Bestenliste als Tabelle
function Stammtisch_Toggle() ns.TogglePhone() end
Stammtisch = {
	Toggle = function() ns.TogglePhone() end,
	Open = function(page) ns.OpenPhone(page) end,
	GetRanking = function(game) return ns.Ranking(game or "all") end,
	version = ns.VERSION,
}

SLASH_STAMMTISCH1 = "/handy"
SLASH_STAMMTISCH2 = "/stammtisch"
SlashCmdList.STAMMTISCH = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "reset" then
		ns.db.opts.pos, ns.db.opts.bubblePos = nil, nil
		ns.db.opts.bubble = true
		ns.ResetPositions()
	elseif ns.IsPage(msg) then
		ns.OpenPhone(msg)
	elseif msg == "" then
		ns.TogglePhone()
	elseif msg == "start" then
		ns.OpenWelcome()
	elseif msg == "test" then
		ns.OpenGraphicTest()
	elseif msg == "goldtest" then -- Spielen um Gold allein ausprobieren
		ns.OpenGoldTest()
	elseif msg == "wochentest" then -- zeigt, was der Client zur Wochenquest liefert
		ns.WeekInfo()
	elseif msg == "info" then -- zum Weitergeben, falls bei jemandem etwas klemmt
		ns.Print("Version " .. ns.VERSION .. ", ich: " .. tostring(ns.me) .. ", Gilde: " .. tostring(ns.guildKey) .. ", Nachrichten gesperrt: " .. (ns.CommLocked() and "ja" or "nein"))
		for name, q in pairs(ns.players) do ns.Print(name .. ": Version " .. tostring(q.version) .. ", " .. ns.RouteInfo(name)) end
	else
		ns.Print("/handy öffnet das Handy. Dazu: apps, chat, spiele, gruppe, woche, deckel, rank, der Name eines Spiels, goldtest (Spielen um Gold allein ausprobieren) oder reset (Position zurücksetzen).")
	end
end
