-- Stammtisch – Search: Gruppensuche für Gilde und Freunde
local _, ns = ...

ns.ROLES = { { id = "T", name = "Tank", icon = "tank" }, { id = "H", name = "Heiler", icon = "heal" }, { id = "D", name = "Schaden", icon = "dps" } }
-- Reihenfolge nie ändern, die Nummer wandert zu den anderen. max: Obergrenze je Rolle, need: Vorschlag
ns.KINDS = {
	{ name = "Dungeon", max = { 1, 1, 3 }, need = { 1, 1, 2 }, from = 2, to = 26 },
	{ name = "Wochenquest", max = { 1, 1, 3 }, need = { 1, 1, 2 }, week = true },
	{ name = "Schlachtzug", max = { 4, 8, 25 }, need = { 2, 3, 10 }, from = 27, to = 29, raid = true },
	{ name = "Quest", max = { 1, 1, 4 }, need = { 0, 0, 2 } },
	{ name = "PvP", max = { 1, 4, 10 }, need = { 0, 1, 3 } },
	{ name = "Sonstiges", max = { 1, 4, 10 }, need = { 0, 0, 2 } },
}
ns.SEARCH_TIME = 1800
ns.searches = {} -- von anderen: [Name] = Suche

function ns.PlacesOf(kind)
	local k, l = ns.KINDS[kind], {}
	if k.week then
		local cur = ns.WeekQuest()
		for i, q in ipairs(ns.WEEKLY) do
			if cur == 0 or cur == i then for _, g in ipairs(q.goals) do l[#l + 1] = g.place end end
		end
		return l
	end
	if k.from then for i = k.from, k.to do l[#l + 1] = i end l[#l + 1] = 1 end
	return l
end
function ns.SearchTitle(s)
	local k = ns.KINDS[s.kind]
	if (s.place or 0) > 1 then return ns.PLACES[s.place] end
	return k.name
end

---------------------------------------------------------------- eigene Suche
local function audience(name)
	local s = ns.search
	if not s then return false end
	return (s.to ~= "friends" and ns.IsMember(name)) or (s.to ~= "guild" and ns.IsFriend(name))
end
local function line(s)
	return table.concat({ "new", s.id, s.kind, s.place, s.need[1], s.need[2], s.need[3], math.max(0, ns.Now() - s.t), s.note or "" }, ":")
end
local function publish()
	local s = ns.search
	if s.to ~= "friends" then ns.ShoutChat("S:" .. line(s), true) end
	local n = 0
	for _, p in ipairs(ns.OnlinePlayers(true)) do
		-- der Gildenruf erreicht nicht immer jeden, deshalb gehen die ersten zusätzlich bestätigt raus
		if audience(p.name) and (not p.member or n < 10) then
			n = n + 1
			ns.SendText(p.name, "S", line(s))
		end
	end
end
local later
local function republish() -- mehrere schnelle Änderungen zusammenfassen
	if later then return end
	later = true
	C_Timer.After(2, function() later = nil if ns.search then publish() end end)
end

local lastStart = -999
function ns.StartSearch(kind, place, need, note, to)
	if ns.search then return "Du suchst schon eine Gruppe." end
	if need[1] + need[2] + need[3] == 0 then return "Wähl mindestens eine Rolle, die noch fehlt." end
	if to ~= "friends" and not ns.guildKey then
		if to == "guild" then return "Du bist in keiner Gilde. Such bei deinen Freunden." end
		to = "friends"
	end
	local wait = 60 - (GetTime() - lastStart)
	if wait > 0 then return "Du kannst in " .. math.ceil(wait) .. " Sekunden wieder suchen." end
	lastStart = GetTime()
	ns.search = { id = string.format("%x", math.random(65536, 16777215)), kind = kind, place = place or 0, need = { need[1], need[2], need[3] },
		note = (note or ""):gsub("[%c]", " "):match("^%s*(.-)%s*$"), to = to, t = ns.Now(), apps = {}, tag = ns.guildKey }
	ns.Mine().search = ns.search
	publish()
	ns.Fire("SEARCH")
end
function ns.StopSearch(text)
	local s = ns.search
	if not s then return end
	if s.to ~= "friends" then ns.ShoutChat("S:end:" .. s.id) end
	local n = 0
	for _, p in ipairs(ns.OnlinePlayers(true)) do
		if audience(p.name) and (not p.member or n < 10 or s.apps[p.name]) then n = n + 1 ns.SendCtl(p.name, "S", "end", s.id) end
	end
	ns.search, ns.Mine().search = nil, nil
	if text then ns.Fire("NOTICE", text) end
	ns.Fire("SEARCH")
end
function ns.Applicants()
	local l = {}
	for name, a in pairs(ns.search and ns.search.apps or {}) do if a.st ~= "no" and a.st ~= "in" then l[#l + 1] = { name = name, role = a.role, class = a.c, st = a.st, t = a.t } end end
	table.sort(l, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.name < b.name end)
	return l
end
local function inGroup(name) return (UnitInParty and UnitInParty(name)) or (UnitInRaid and UnitInRaid(name)) and true or false end
function ns.AcceptApplicant(name)
	local s = ns.search
	local a = s and s.apps[name]
	if not a then return end
	if ns.KINDS[s.kind].raid and IsInGroup() and not IsInRaid() and GetNumGroupMembers() >= 5 then
		local f = C_PartyInfo and C_PartyInfo.ConvertToRaid
		if f and UnitIsGroupLeader("player") then pcall(f) end
	end
	local why = ns.WhyNoInvite(name)
	if why then ns.Fire("NOTICE", why) return end
	a.st = "asked"
	ns.SendCtl(name, "S", "ok", s.id)
	ns.SendInvite(name)
	ns.Fire("SEARCH")
end
function ns.RefuseApplicant(name)
	local s = ns.search
	if not s or not s.apps[name] then return end
	s.apps[name].st = "no"
	ns.SendCtl(name, "S", "no", s.id)
	ns.Fire("SEARCH")
end
-- Ist jemand in der Gruppe angekommen, braucht es seine Rolle nicht mehr
ns.Event("GROUP_ROSTER_UPDATE", function()
	local s = ns.search
	if not s then return end
	local hit
	for name, a in pairs(s.apps) do
		if a.st == "asked" and inGroup(name) then
			a.st, hit = "in", true
			for i, r in ipairs(ns.ROLES) do if r.id == a.role then s.need[i] = math.max(0, s.need[i] - 1) end end
		end
	end
	if not hit then return end
	if s.need[1] + s.need[2] + s.need[3] == 0 then ns.StopSearch("Deine Gruppe ist komplett. Viel Spaß!") return end
	republish()
	ns.Fire("SEARCH")
end)

---------------------------------------------------------------- Suchen der anderen
local function wanted(name)
	local o = ns.db.opts.lfgShow
	if ns.Mine().mute[name] or o == "none" then return false end
	if o == "friends" then return ns.IsFriend(name) elseif o == "guild" then return ns.IsMember(name) end
	return true
end
function ns.SearchList()
	local l = {}
	for name, s in pairs(ns.searches) do if wanted(name) then l[#l + 1] = s end end
	table.sort(l, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.from < b.from end)
	return l
end
function ns.NewSearches()
	local n = 0
	for _, s in ipairs(ns.SearchList()) do if s.new then n = n + 1 end end
	return n
end
function ns.SearchesSeen()
	for _, s in pairs(ns.searches) do s.new = nil end
	ns.Fire("SEARCH")
end
local function forget(name) if ns.expectInvite and ns.expectInvite.who == name then ns.expectInvite = nil end end
function ns.JoinSearch(name, role)
	local s = ns.searches[name]
	if not s then return end
	s.role, s.answer = role, nil
	-- Wer gerade zugesagt hat, kommt in den nächsten drei Minuten direkt in die Gruppe. Danach fragt das normale WoW-Fenster.
	ns.expectInvite = { who = name, till = GetTime() + 180 }
	ns.SendCtl(name, "S", "join", s.id, role)
	ns.Fire("SEARCH")
end
function ns.LeaveSearch(name)
	local s = ns.searches[name]
	if not s or not s.role then return end
	ns.SendCtl(name, "S", "out", s.id)
	s.role, s.answer = nil, nil
	forget(name)
	ns.Fire("SEARCH")
end

local ended = {}
function ns.OnSearch(sender, text)
	local cmd, id, rest = text:match("^(%a+):(%x+):?(.*)$")
	if not cmd then return end
	if cmd == "new" then
		local kind, place, a, b, c, age, note = rest:match("^(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(.*)$")
		kind, place, a, b, c, age = tonumber(kind), tonumber(place), tonumber(a), tonumber(b), tonumber(c), tonumber(age)
		if not kind or not ns.KINDS[kind] or place > #ns.PLACES or a > 40 or b > 40 or c > 40 or age > ns.SEARCH_TIME or ended[sender] == id then return end
		local old = ns.searches[sender]
		local same = old and old.id == id
		-- jeder hat höchstens eine Suche. Wer ständig neu sucht, bekommt keinen neuen Punkt
		local quiet = old and not same and GetTime() - old.got < 60
		ns.searches[sender] = { from = sender, id = id, kind = kind, place = place, need = { a, b, c }, note = ns.CleanText(note:sub(1, 120)), t = same and old.t or ns.Now() - age,
			got = same and old.got or GetTime(), role = same and old.role or nil, answer = same and old.answer or nil,
			new = (same and old.new) or (not same and not quiet and ns.db.opts.status ~= "dnd") or nil }
	elseif cmd == "end" then
		ended[sender] = id
		local s = ns.searches[sender]
		if s and s.id == id then
			if s.role and s.answer ~= "ok" then ns.Fire("NOTICE", ns.Short(sender) .. " sucht nicht mehr.") end
			ns.searches[sender] = nil
			if s.answer ~= "ok" then forget(sender) end
		end
	elseif cmd == "join" or cmd == "out" then
		local s = ns.search
		if not s or s.id ~= id or not audience(sender) then
			if cmd == "join" then ns.SendCtl(sender, "S", "end", id) end
			return
		end
		if cmd == "out" then s.apps[sender] = nil
		elseif rest == "T" or rest == "H" or rest == "D" then
			local a = s.apps[sender]
			local p = ns.players[sender]
			if a and a.st == "no" then ns.SendCtl(sender, "S", "no", id) return end
			s.apps[sender] = { role = rest, c = p and p.class, st = a and a.st == "in" and "in" or "wait", t = a and a.t or ns.Now() }
			if not a then
				ns.Fire("NOTICE", ns.Short(sender) .. " möchte mit: " .. ns.SearchTitle(s) .. ".")
				if not ns.Muted(sender) then ns.Sound("notify") end
			end
		end
	elseif cmd == "ok" or cmd == "no" then
		local s = ns.searches[sender]
		if not s or s.id ~= id or not s.role then return end
		s.answer = cmd
		if cmd == "ok" then ns.Fire("NOTICE", ns.Short(sender) .. " nimmt dich mit!")
		else
			s.role = nil
			forget(sender)
			ns.Fire("NOTICE", ns.Short(sender) .. " hat schon genug Leute.")
		end
	end
	ns.Fire("SEARCH")
end

---------------------------------------------------------------- Ablauf, Kommen und Gehen
ns.Event("PLAYER_LOGIN", function()
	local s = ns.Mine().search
	-- nach einem Neuladen geht die eigene Suche weiter
	if s and s.apps and ns.KINDS[s.kind] and (s.to ~= "guild" or not ns.guildKey or s.tag == ns.guildKey) and ns.Now() - s.t < ns.SEARCH_TIME then ns.search = s else ns.Mine().search = nil end
	C_Timer.NewTicker(10, function()
		local change
		if ns.search and ns.Now() - ns.search.t >= ns.SEARCH_TIME then ns.StopSearch("Deine Gruppensuche ist abgelaufen.") end
		for name, q in pairs(ns.searches) do if ns.Now() - q.t >= ns.SEARCH_TIME then ns.searches[name] = nil change = true end end
		if change then ns.Fire("SEARCH") end
	end)
end)
local function greet(name) if audience(name) then ns.SendText(name, "S", line(ns.search)) end end
ns.On("CAMEONLINE", greet)
ns.On("RELOGGED", greet) -- hat neu geladen und damit alle Suchen vergessen
ns.On("OFFLINE", function(name)
	if ns.searches[name] then ns.searches[name] = nil ns.Fire("SEARCH") end
	if ns.search and ns.search.apps[name] and ns.search.apps[name].st == "wait" then ns.search.apps[name] = nil ns.Fire("SEARCH") end
end)
ns.On("LEFTGUILD", function(name) ns.searches[name] = nil end)
ns.On("GUILD", function()
	-- die Suche galt der alten Gilde
	if ns.search and ns.search.to == "guild" and ns.search.tag and ns.search.tag ~= ns.guildKey then ns.search, ns.Mine().search = nil, nil end
	if ns.search then ns.search.tag = ns.guildKey end
	ns.Fire("SEARCH")
end)
