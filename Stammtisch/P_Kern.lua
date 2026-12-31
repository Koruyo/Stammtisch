-- Stammtisch – Gruppenspiele – Kern: Signale, Namen, Gruppe, Nachrichten und Würfe
-- Alles für die Gruppenspiele liegt in ns.P, damit sich nichts mit den Zweierspielen beißt.
local _, main = ...
main.P = {}
local ns = main.P
ns.main = main
local PREFIX = "GRSP1"

local listeners = {}
function ns.On(name, fn) listeners[name] = listeners[name] or {} table.insert(listeners[name], fn) end
function ns.Fire(name, ...)
	for _, fn in ipairs(listeners[name] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end
ns.Event, ns.Secret, ns.Split = main.Event, main.Secret, main.Split
function ns.Say(t) main.Fire("NOTICE", t) end
local frame = CreateFrame("Frame")

---------------------------------------------------------------- Namen. In Forever „Vorname Nachname“, je nach Stelle mit Strich oder Realm dahinter
ns.forever = WOW_PROJECT_ID == 18 or math.floor((select(4, GetBuildInfo()) or 0) / 1000) == 16
function ns.Full(name, last)
	if not name or name == "" then return end
	if last and last ~= "" then name = name .. (ns.forever and " " or "-") .. last end
	if not ns.forever then
		if name:find("-", 1, true) or (ns.realm or "") == "" then return name end
		return name .. "-" .. ns.realm
	end
	local t = {}
	for w in name:gmatch("[^%s%-]+") do t[#t + 1] = w end
	return t[2] and t[1] .. " " .. t[2] or t[1]
end
function ns.Short(name) return (name:gsub("%-.*$", "")) end
function ns.First(name) return name:sub(1, 6) == "Gobbo " and name:sub(7) or name:match("^[^%s%-]+") or name end

---------------------------------------------------------------- Gruppe
-- Alle in der Gruppe: { name, class, unit, online }, dazu Verzeichnis nach Namen
function ns.Group()
	local list, by = {}, {}
	local function add(unit)
		local n, l = UnitName(unit)
		if ns.Secret(n, l) then return end
		n = ns.Full(n, l)
		if n and not by[n] then
			local e = { name = n, unit = unit, class = select(2, UnitClass(unit)) }
			list[#list + 1], by[n] = e, e
		end
	end
	add("player")
	if IsInRaid() then for i = 1, 40 do if UnitExists("raid" .. i) then add("raid" .. i) end end
	elseif IsInGroup() then for i = 1, 4 do if UnitExists("party" .. i) then add("party" .. i) end end end
	return list, by
end
local function channel()
	if IsInGroup(2) then return "INSTANCE_CHAT" end
	if IsInRaid() then return "RAID" end
	if IsInGroup() then return "PARTY" end
end
ns.Channel = channel
function ns.Locked()
	local f = C_ChatInfo.InChatMessagingLockdown
	if not f then return false end
	local l = f()
	return ns.Secret(l) or (l and true or false)
end

---------------------------------------------------------------- Nachrichten: kurz 8 auf einmal, danach etwa eine je Sekunde
local queue, tokens = {}, 8
function ns.Send(...)
	local text = table.concat({ ... }, ";")
	if #text > 255 then error("Nachricht zu lang") end
	queue[#queue + 1] = { text = text, t = GetTime() }
end
function ns.Forget(start)
	for i = #queue, 1, -1 do if queue[i].text:sub(1, #start) == start then table.remove(queue, i) end end
end
local hold = 0
local function pump(dt)
	tokens = math.min(8, tokens + dt * 0.9)
	if not queue[1] or tokens < 1 or GetTime() < hold then return end
	local m, ch = queue[1], channel()
	if not ch or GetTime() - m.t > 60 then table.remove(queue, 1) return end
	if ns.Locked() then hold = GetTime() + 1 return end
	local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, ch)
	-- 0 oder true: unterwegs. 3, 8: gedrosselt, später noch einmal. Alles andere: aufgeben
	if ok and (res == 3 or res == 8 or res == 11) then hold, tokens = GetTime() + 1.5, 0 return end
	table.remove(queue, 1)
	tokens = tokens - 1
end
ns.commands = {}
main.Event("CHAT_MSG_ADDON", function(prefix, text, _, sender)
	if ns.Secret(prefix, text, sender) or prefix ~= PREFIX then return end
	sender = ns.Full(sender)
	if not sender or sender == ns.me then return end
	local t = ns.Split(text, ";")
	local fn = ns.commands[t[1]]
	if fn then fn(sender, unpack(t, 2)) end
end)

---------------------------------------------------------------- Würfe aus dem Chat
-- Muster aus dem Spieltext, in jeder Sprache und auch mit %1$s
local pattern, order
local function build()
	local fmt = RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
	local auto, out, i = 0, "", 1
	order = {}
	while i <= #fmt do
		local num, kind, stop = fmt:match("^%%(%d*)%$?([sd])()", i)
		if kind then
			auto = auto + 1
			order[#order + 1] = tonumber(num) or auto
			out = out .. (kind == "s" and "(.+)" or "(%d+)")
			i = stop
		else
			out = out .. fmt:sub(i, i):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
			i = i + 1
		end
	end
	pattern = "^" .. out .. "$"
end
function ns.ParseRoll(text)
	if not pattern then build() end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
	local r = { text:match(pattern) }
	if not r[1] then return end
	local v = {}
	for k, slot in ipairs(order) do v[slot] = r[k] end
	local who, val, low, max = v[1], tonumber(v[2]), tonumber(v[3]), tonumber(v[4])
	if not val or low ~= 1 then return end
	who = who:gsub("^%[", ""):gsub("%]$", "")
	return ns.Full(who), val, max
end
ns.log = {} -- { who, v, max, t }
ns.logBase = 0 -- so viele Zeilen sind vorn schon weggeworfen
main.Event("CHAT_MSG_SYSTEM", function(text)
	if ns.Secret(text) or not IsInGroup() then return end -- allein gewürfelt sehen die anderen nicht
	local who, v, max = ns.ParseRoll(text)
	if not who then return end
	ns.log[#ns.log + 1] = { who, v, max, GetTime() }
	if #ns.log > 3000 then for _ = 1, 1000 do table.remove(ns.log, 1) end ns.logBase = ns.logBase + 1000 end
	ns.Fire("ROLL")
end)

local ticks = {}
function ns.Tick(fn) ticks[#ticks + 1] = fn end
frame:SetScript("OnUpdate", function(_, dt)
	pump(dt)
	for _, fn in ipairs(ticks) do fn(dt) end
end)

---------------------------------------------------------------- Start
main.Event("ADDON_LOADED", function(name)
	if name ~= "Stammtisch" then return end
	local o = main.db.opts
	o.party = o.party or {}
	ns.db = o.party
	for k, v in pairs({ level = 1, count = 3, modes = {} }) do if ns.db[k] == nil then ns.db[k] = v end end
	C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end)
main.Event("PLAYER_LOGIN", function()
	if not ns.forever then ns.realm = GetNormalizedRealmName and GetNormalizedRealmName() or "" end
	ns.me = ns.Full(UnitName("player"))
	ns.myClass = select(2, UnitClass("player"))
	ns.Fire("LOGIN")
end)
