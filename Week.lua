-- Stammtisch – Week: die Wochenquest „In Demand“ aus Booty Bay, Stand von Gilde und Freunden
local _, ns = ...

-- Orte, die auch die Gruppensuche benutzt. Reihenfolge nie ändern, die Nummer wandert zu den anderen.
ns.PLACES = {
	"Anderer Ort", "Der Flammenschlund", "Die Höhlen des Wehklagens", "Die Todesminen", "Burg Schattenfang", "Tiefschwarze Grotte", "Das Verlies", "Gnomeregan",
	"Kral der Klingenhauer", "Das Scharlachrote Kloster", "Hügel der Klingenhauer", "Uldaman", "Zul'Farrak", "Maraudon", "Versunkener Tempel",
	"Schwarzfelstiefen", "Untere Schwarzfelsspitze", "Obere Schwarzfelsspitze", "Düsterbruch Ost", "Düsterbruch West", "Düsterbruch Nord",
	"Scholomance", "Stratholme: Kreuzzug", "Stratholme: Untote", "Blackmaw Hold", "Shaper's Terrace",
	"Onyxias Hort", "Barrow Deeps", "Hyjal Summit",
}
-- key: Wortteile, an denen das Ziel im Questlog erkannt wird (englischer und deutscher Client)
ns.WEEKLY = {
	{ id = 96087, name = "Plague Records", goals = {
		{ place = 22, boss = "Dunkelmeister Gandling", key = { "headmaster", "schulleiter", "rektor", "direktor" } },
		{ place = 23, boss = "Dathrohan", key = { "dathrohan" } },
		{ place = 24, boss = "Baron Rivendare", key = { "grain", "getreide", "korn" } } } },
	{ id = 96088, name = "Titan Relics", goals = {
		{ place = 15, boss = "Eranikus' Schemen", key = { "ysera" } },
		{ place = 25, boss = "Varrox Bleakhoof", key = { "xavius" } },
		{ place = 26, boss = "Nanaya", key = { "freya" } } } },
	{ id = 96076, name = "Ancient Elven Curiosities", goals = {
		{ place = 19, boss = "Alzzin der Wildformer", key = { "felvine", "teufelsr" } },
		{ place = 20, boss = "Prinz Tortheldrin", key = { "memento", "andenken" } },
		{ place = 21, boss = "König Gordok", key = { "earthstone", "erdstein", "pinky" } } } },
	{ id = 96075, name = "Blackrock Legal Records", goals = {
		{ place = 16, boss = "Dagran Thaurissan", key = { "bronzeb", "wedding", "hochzeit", "ehevertrag" } },
		{ place = 17, boss = "Oberanführer Wyrmthalak", key = { "overseer", "aufseher" } },
		{ place = 18, boss = "General Drakkisath", key = { "nefari" } } } },
}
ns.WEEK_LEVEL = 60
local BYID = {}
for i, q in ipairs(ns.WEEKLY) do BYID[q.id] = i end

---------------------------------------------------------------- Woche
-- Sekunden bis zum Reset. Kennt der Client die Zeit nicht: Mittwoch 04:00 Uhr Weltzeit.
function ns.ResetIn()
	local f = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
	local s = f and f()
	if s and not ns.Secret(s) and s > 0 and s <= 604800 then return s end
	return 604800 - (ns.Now() - 532800) % 604800 -- 532800: Mittwoch, der 7. Januar 1970, 04:00
end
-- Nummer der Woche, bei allen im selben Gebiet gleich
function ns.WeekNo() return math.floor((ns.Now() + ns.ResetIn() - 259200) / 604800) end

local function mine()
	local m = ns.Mine()
	m.week = m.week or { done = {}, friends = {} }
	return m.week
end
local function guildBook()
	local g = ns.GuildData()
	local w = ns.WeekNo()
	if not g.week or g.week.no ~= w then g.week = { no = w, who = {} } end
	return g.week.who
end
local function friendBook()
	local m, w = mine(), ns.WeekNo()
	if m.no ~= w then m.no, m.friends = w, {} end
	return m.friends
end

---------------------------------------------------------------- eigener Stand aus dem Questlog
-- Ordnet die Ziele der Quest unseren drei Orten zu. Unerkannte Texte füllen die freien Plätze der Reihe nach.
function ns.MapGoals(q, objectives)
	local bits, used, rest = { false, false, false }, {}, {}
	for _, o in ipairs(objectives or {}) do
		local text, hit = o.text, nil
		if text and not ns.Secret(text) then
			text = text:lower()
			for i, g in ipairs(q.goals) do
				for _, k in ipairs(g.key) do if not hit and not used[i] and text:find(k, 1, true) then hit = i end end
			end
		end
		if hit then used[hit] = true bits[hit] = o.finished and true or false else rest[#rest + 1] = o end
	end
	for _, o in ipairs(rest) do
		for i = 1, 3 do if not used[i] then used[i] = true bits[i] = o.finished and true or false break end end
	end
	return bits
end

local own = { q = 0, st = 0, b = { false, false, false } }
ns.week = own -- st: 0 offen, 1 angenommen, 2 fertig
local function read()
	local L = C_QuestLog
	if not L or not L.IsOnQuest then return 0, 0, { false, false, false } end
	local w, done = ns.WeekNo(), mine().done
	local q, st, bits = 0, 0, { false, false, false }
	for i, x in ipairs(ns.WEEKLY) do
		local on, flag = L.IsOnQuest(x.id), L.IsQuestFlaggedCompleted and L.IsQuestFlaggedCompleted(x.id)
		if not ns.Secret(on, flag) then
			if not flag then
				-- nur die Abgabe von eben behalten, falls der Client einen Moment braucht
				if done[x.id] ~= w then done[x.id] = nil end
			elseif not done[x.id] then done[x.id] = w end
			if on then q, st, bits = i, 1, ns.MapGoals(x, L.GetQuestObjectives and L.GetQuestObjectives(x.id))
			elseif done[x.id] == w and st == 0 then q, st, bits = i, 2, { true, true, true } end
		end
	end
	return q, st, bits
end
local function level()
	local l = UnitLevel and UnitLevel("player")
	return l and not ns.Secret(l) and l or 0
end

-- Welche Quest läuft diese Woche? Eigener Stand oder was die anderen melden.
function ns.WeekQuest()
	if own.q > 0 then return own.q end
	local n, best = {}, nil
	for _, book in ipairs({ guildBook(), friendBook() }) do
		for _, e in pairs(book) do if (e.q or 0) > 0 then n[e.q] = (n[e.q] or 0) + 1 end end
	end
	for q, k in pairs(n) do if not best or k > n[best] then best = q end end
	return best or 0
end

---------------------------------------------------------------- Mitteilen
local function shares(kind) local o = ns.db.opts.weekShare return o == "both" or o == kind end
local function line()
	return table.concat({ "V", ns.WeekNo(), own.lvl or 0, own.q, own.st, (own.b[1] and 1 or 0) .. (own.b[2] and 1 or 0) .. (own.b[3] and 1 or 0), ns.myClass or "NONE" }, ":")
end
local HIDE = "V:x"
-- Der Gildenruf erreicht in Forever nicht immer jeden, deshalb zusätzlich bestätigt an bis zu zehn, die online sind
local function toGuild(text)
	ns.ShoutChat(text)
	local n = 0
	for _, p in ipairs(ns.OnlinePlayers(true)) do
		if p.member and n < 10 then n = n + 1 ns.SendCtl(p.name, "V", "g" .. text:sub(3)) end
	end
end
function ns.TellWeek(name) -- an einen Freund, der gerade gekommen ist
	if own.lvl and ns.IsFriend(name) and shares("friends") then ns.SendCtl(name, "V", line():sub(3)) end
end
local timer
function ns.ShareWeek(now)
	if timer then return end
	timer = true
	C_Timer.After(now and 1 or 6, function()
		timer = nil
		if own.lvl and shares("guild") then toGuild(line()) end
		for _, p in ipairs(ns.OnlinePlayers(true)) do ns.TellWeek(p.name) end
	end)
end
-- Einstellung geändert: wer den Stand nicht mehr sehen soll, vergisst ihn
function ns.WeekPrivacy()
	if not shares("guild") then toGuild(HIDE) end
	if not shares("friends") then
		for _, p in ipairs(ns.OnlinePlayers(true)) do if p.friend then ns.SendCtl(p.name, "V", "x") end end
	end
	ns.ShareWeek(true)
end

local last = ""
function ns.CheckWeek()
	own.q, own.st, own.b = read()
	own.lvl = level()
	local l = line()
	if l ~= last then
		last = l
		ns.ShareWeek()
		ns.Fire("WEEK")
	end
end

---------------------------------------------------------------- Empfang
local function parse(text)
	local w, lvl, q, st, b, class = text:match("^(%d+):(%d+):(%d):(%d):([01][01][01]):(%a+)$")
	q, st, lvl = tonumber(q), tonumber(st), tonumber(lvl)
	if not q or tonumber(w) ~= ns.WeekNo() or q > #ns.WEEKLY or st > 2 or lvl > 99 then return end
	return { l = lvl, q = q, st = st, b = b, c = class, t = ns.Now() }
end
function ns.OnWeek(sender, chan, text)
	if text:sub(1, 1) == "g" and ns.IsMember(sender) then chan, text = "GUILD", text:sub(2) end
	if chan == "GUILD" then
		local book = guildBook()
		if text == "x" then book[sender] = { hide = true, t = ns.Now() }
		else book[sender] = parse(text) or book[sender] end
	elseif text == "?" then -- fragt, was in der Gilde schon bekannt ist
		if ns.IsMember(sender) then ns.SendWeekBook(sender) end
		return
	elseif text:sub(1, 1) == "+" then ns.TakeWeekBook(sender, text:sub(2)) return
	elseif ns.IsFriend(sender) then
		local book = friendBook()
		if text == "x" then book[sender] = nil else book[sender] = parse(text) or book[sender] end
	end
	ns.Fire("WEEK")
end

-- Wer später online kommt, lässt sich den Stand der Gilde von zwei Mitspielern geben
local gave, asked, askCount = {}, {}, 0
function ns.SendWeekBook(to)
	if GetTime() - (gave[to] or -999) < 60 then return end
	gave[to] = GetTime()
	local buf, w = "", ns.WeekNo()
	local function out(s)
		if #buf + #s + 1 > 190 then ns.SendCtl(to, "V", "+" .. w .. ";" .. buf) buf = "" end
		buf = buf == "" and s or buf .. ";" .. s
	end
	local n = 0
	if own.lvl and shares("guild") then
		local v = ns.Split(line(), ":")
		out(table.concat({ ns.me, v[3], v[4], v[5], v[6], v[7], ns.Now() }, ","))
	end
	for name, e in pairs(guildBook()) do
		if name ~= to and n < 150 then
			n = n + 1
			out(name .. "," .. (e.hide and "x" or table.concat({ e.l, e.q, e.st, e.b, e.c }, ",")) .. "," .. math.floor(e.t))
		end
	end
	if buf ~= "" then ns.SendCtl(to, "V", "+" .. w .. ";" .. buf) end
end
function ns.TakeWeekBook(sender, text)
	if not ns.IsMember(sender) or not asked[sender] then return end
	local w, rest = text:match("^(%d+);(.+)$")
	if tonumber(w) ~= ns.WeekNo() then return end
	local book = guildBook()
	for _, s in ipairs(ns.Split(rest, ";")) do
		local t = ns.Split(s, ",")
		local name, at = t[1], tonumber(t[#t])
		local old = book[name]
		if at and at <= ns.Now() + 60 and #name > 1 and #name < 60 and not ns.IsMe(name) and (not old or old.t < at) then
			if t[2] == "x" then book[name] = { hide = true, t = at }
			elseif #t == 7 then
				local e = parse(table.concat({ w, t[2], t[3], t[4], t[5], t[6] }, ":"))
				if e then e.t = at book[name] = e end
			end
		end
	end
	ns.Fire("WEEK")
end
local function meet(name)
	ns.TellWeek(name)
	if askCount < 2 and not asked[name] and ns.IsMember(name) then
		askCount = askCount + 1
		asked[name] = true
		local tag = ns.GuildTag()
		C_Timer.After(askCount == 1 and 5 or 20, function() if ns.GuildTag() == tag then ns.SendCtl(name, "V", "?") end end)
	end
end

---------------------------------------------------------------- Auswertung für die Seite
-- kind: "guild" oder "friends". Liste mit { name, class, lvl, st, b, open }, dazu Zahlen
local function entries(kind)
	local out = {}
	if kind == "guild" then
		for name, e in pairs(guildBook()) do
			if not e.hide and (not ns.rosterFull or ns.roster[name] or ns.IsMember(name)) then out[name] = e end
		end
	else
		local fb, gb = friendBook(), guildBook()
		for name, f in pairs(ns.Mine().friends) do
			if f.state == "ok" then
				local e = fb[name] or (ns.IsMember(name) and gb[name])
				if e and not e.hide then out[name] = e end
			end
		end
	end
	return out
end
function ns.WeekList(kind)
	local cur = ns.WeekQuest()
	local l, n = {}, { [0] = 0, 0, 0 }
	for name, e in pairs(entries(kind)) do
		if not ns.IsMe(name) then l[#l + 1] = { name = name, class = e.c, lvl = e.l, st = e.st, b = e.b, low = e.l < ns.WEEK_LEVEL } end
	end
	if kind == "guild" and ns.guildKey then
		l[#l + 1] = { name = ns.me, class = ns.myClass, lvl = own.lvl or 0, st = own.st, b = line():match(":([01]+):%a+$"), low = (own.lvl or 0) < ns.WEEK_LEVEL, me = true }
	end
	for _, e in ipairs(l) do if not e.low then n[e.st] = n[e.st] + 1 end end
	local order = { [1] = 1, [0] = 2, [2] = 3 }
	table.sort(l, function(a, b)
		if a.low ~= b.low then return b.low end
		if not a.low and a.st ~= b.st then return order[a.st] < order[b.st] end
		return a.name < b.name
	end)
	return l, n, cur
end
-- Welcher der drei Orte fehlt den meisten? Ergebnis: Platz in goals, Anzahl
function ns.WeekNeed()
	local cur = ns.WeekQuest()
	if cur == 0 then return end
	local need, seen = { 0, 0, 0 }, {}
	for _, kind in ipairs({ "guild", "friends" }) do
		for name, e in pairs(entries(kind)) do
			if not seen[name] and not ns.IsMe(name) and e.l >= ns.WEEK_LEVEL and e.st < 2 then
				seen[name] = true
				for i = 1, 3 do if e.st == 0 or e.b:sub(i, i) == "0" then need[i] = need[i] + 1 end end
			end
		end
	end
	local best
	for i = 1, 3 do
		-- wo man selbst schon fertig ist, zählt nur, wenn man mit der ganzen Quest durch ist
		local want = own.st == 2 or not own.b[i]
		if want and (not best or need[i] > need[best]) then best = i end
	end
	return best, best and need[best] or 0
end

---------------------------------------------------------------- Erinnerung am Abend vor dem Reset
function ns.WeekDue()
	return ns.db.opts.weekRemind and own.st < 2 and (own.lvl or 0) >= ns.WEEK_LEVEL and ns.WeekQuest() > 0 and ns.ResetIn() < 12 * 3600 or false
end
local function remind()
	ns.CheckWeek()
	local m = mine()
	if not ns.WeekDue() or m.reminded == ns.WeekNo() or ns.InCombat() then return end
	m.reminded = ns.WeekNo()
	local open = 0
	for i = 1, 3 do if not own.b[i] then open = open + 1 end end
	ns.Fire("NOTICE", own.st == 1 and open == 0 and "Denk an die Wochenquest: nur noch abgeben bei Pix Xizzix, bald ist Reset."
		or "Denk an die Wochenquest in Booty Bay, in " .. math.ceil(ns.ResetIn() / 3600) .. " Stunden ist Reset.")
	ns.Sound("notify")
	ns.Fire("WEEK")
end

---------------------------------------------------------------- Ereignisse
local soon
local function changed()
	if soon then return end
	soon = true
	C_Timer.After(1, function() soon = nil if ns.me then ns.CheckWeek() end end)
end
ns.Event("QUEST_LOG_UPDATE", changed)
ns.Event("PLAYER_LEVEL_UP", changed)
ns.Event("QUEST_TURNED_IN", function(id)
	if ns.Secret(id) or not BYID[id] then return end
	mine().done[id] = ns.WeekNo()
	changed()
end)
ns.Event("PLAYER_LOGIN", function()
	C_Timer.After(12, function() ns.CheckWeek() end)
	C_Timer.After(40, remind)
	C_Timer.NewTicker(300, remind)
end)
ns.On("CAMEONLINE", meet)
ns.On("GUILD", function()
	asked, askCount, gave = {}, 0, {}
	if ns.guildKey then C_Timer.After(15, function() ns.ShareWeek() end) end
	ns.Fire("WEEK")
end)

-- Zeilen für /handy woche, damit man im Spiel nachsehen kann, was der Client liefert
function ns.WeekInfo()
	ns.CheckWeek()
	ns.Print("Woche " .. ns.WeekNo() .. ", Reset in " .. math.floor(ns.ResetIn() / 3600) .. " Std, Quest " .. own.q .. ", Stand " .. own.st)
	for _, x in ipairs(ns.WEEKLY) do
		local L = C_QuestLog
		ns.Print(x.id .. " " .. x.name .. ": angenommen " .. tostring(L and L.IsOnQuest and L.IsOnQuest(x.id)) .. ", fertig " .. tostring(L and L.IsQuestFlaggedCompleted and L.IsQuestFlaggedCompleted(x.id)))
		for i, o in ipairs(L and L.IsOnQuest and L.IsOnQuest(x.id) and L.GetQuestObjectives and L.GetQuestObjectives(x.id) or {}) do
			ns.Print("   Ziel " .. i .. ": " .. tostring(o.text) .. " " .. tostring(o.finished))
		end
	end
end
