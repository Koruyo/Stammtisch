-- Stammtisch – Call: Anrufe mit Gruppeneinladung, abgesichert gegen Dauerklingeln
local _, ns = ...

ns.CALLS = { RING = true, RACC = true, RDEC = true, RCAN = true }
ns.REASONS = { "Komm in meine Gruppe", "Dungeon", "Quest", "Schlachtzug", "PvP" }
ns.REPLIES = { no = "hat gerade keine Zeit.", soon = "meldet sich in 5 Minuten.", dungeon = "ist im Dungeon." }
local RING = 25
ns.RING = RING
local history = {} -- [name] = { t = letzter Anruf, bad = wie oft hintereinander abgelehnt oder ignoriert }

-- Darf ich gerade einladen? Sonst Grund als Text
function ns.WhyNoInvite(name)
	if name and UnitInParty and UnitInParty(name) then return ns.Short(name) .. " ist schon in deiner Gruppe." end
	if IsInGroup() then
		if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return "Nur der Gruppenleiter kann einladen." end
		if GetNumGroupMembers() >= (IsInRaid() and 40 or 5) then return "Deine Gruppe ist voll." end
	end
end

function ns.StartCall(to, reason)
	if ns.call then return "Du telefonierst gerade schon." end
	if not ns.StatusOf(to) then return ns.Short(to) .. " ist gerade offline." end
	local why = ns.WhyNoInvite(to)
	if why then return why end
	local h = history[to] or {}
	local wait = h.out and (h.outBad or 0) >= 2 and 1800 or 120
	if h.out and GetTime() - h.out < wait then
		return "Du kannst " .. ns.Short(to) .. " in " .. math.ceil((wait - (GetTime() - h.out)) / 60) .. " Min. wieder anrufen."
	end
	h.out = GetTime()
	history[to] = h
	local c = { id = string.format("%x", math.random(65536, 16777215)), who = to, out = true, reason = reason, t = GetTime(), state = "ring" }
	ns.call = c
	ns.Tell(to, "RING", c.id, reason)
	C_Timer.After(RING + 4, function()
		if ns.call == c and c.state == "ring" then
			h.outBad = (h.outBad or 0) + 1
			ns.EndCall("Keine Antwort")
			ns.AddLine(to, { d = 0, x = "Keine Antwort auf deinen Anruf", g = "call" })
		end
	end)
	ns.Fire("CALL")
end

function ns.EndCall(text)
	local c = ns.call
	if not c then return end
	c.state, c.text = "end", text
	ns.Fire("CALL")
	C_Timer.After(2.2, function() if ns.call == c then ns.call = nil ns.Fire("CALL") end end)
end

function ns.HangUp()
	local c = ns.call
	if not c or c.state == "end" then return end
	if c.out and c.state == "ring" then ns.Tell(c.who, "RCAN", c.id) end
	ns.EndCall("Aufgelegt")
end

---------------------------------------------------------------- angerufen werden
local function refuse(name, id, why) ns.Tell(name, "RDEC", id, why) end

function ns.AnswerCall(yes, reply)
	local c = ns.call
	if not c or c.out or c.state ~= "ring" then return end
	local h = history[c.who]
	if yes then
		h.bad = 0
		c.state = "wait"
		-- Die Zusage gilt genau für die Einladung dieses Anrufers in der nächsten halben Minute
		c.expect = GetTime() + 45
		ns.expectInvite = { who = c.who, till = c.expect }
		ns.Tell(c.who, "RACC", c.id)
		C_Timer.After(45, function() if ns.call == c and c.state == "wait" then ns.EndCall("Keine Einladung angekommen") end end)
		ns.Fire("CALL")
	else
		h.bad = (h.bad or 0) + 1
		refuse(c.who, c.id, ns.REPLIES[reply or "no"] and (reply or "no"))
		ns.EndCall("Abgelehnt")
		ns.Fire("DECLINED", c.who)
	end
end

local function onRing(sender, id, reason)
	local n = tonumber(reason)
	if not ns.REASONS[n or 0] then return end
	local o = ns.db.opts
	local h = history[sender] or {}
	history[sender] = h
	-- alle Regeln prüft das Handy des Angerufenen, der Anrufer kann sie nicht umgehen
	if o.calls == "none" or (o.calls == "friends" and not ns.IsFriend(sender)) then refuse(sender, id, "off") return end
	if ns.Muted(sender) then refuse(sender, id, "dnd") return end
	local pause = (h.bad or 0) >= 2 and 1800 or 110
	if h.t and GetTime() - h.t < pause then refuse(sender, id, "cool") return end
	h.t = GetTime()
	if ns.call then
		refuse(sender, id, "busy")
		ns.AddLine(sender, { d = 0, x = "Verpasster Anruf: " .. ns.REASONS[n], g = "call", call = true })
		return
	end
	local c = { id = id, who = sender, reason = n, t = GetTime(), state = "ring", quiet = ns.InCombat() or (IsInInstance() and true or false) }
	ns.call = c
	C_Timer.After(RING, function()
		if ns.call == c and c.state == "ring" then
			h.bad = (h.bad or 0) + 1
			refuse(sender, id, "miss")
			ns.AddLine(sender, { d = 0, x = "Verpasster Anruf: " .. ns.REASONS[n], g = "call", call = true })
			local ch = ns.Chat(sender, true)
			ch.unread = ch.unread + 1
			ns.Fire("UNREAD")
			ns.EndCall("Verpasst")
		end
	end)
	ns.Fire("CALL")
end

---------------------------------------------------------------- Einladung schicken
-- Manche Clients erlauben die Einladung nur nach einem Klick. Dann erscheint ein Knopf.
local trying
function ns.SendInvite(name)
	trying = GetTime()
	local c = ns.call
	if c and c.out and c.who == name and c.state == "blocked" then c.state = "sent" ns.Fire("CALL") end
	local fn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
	if fn then pcall(fn, name) end
end
local function blocked(addon, func)
	if ns.Secret(addon, func) or addon ~= "Stammtisch" or not trying or GetTime() - trying > 1 then return end
	local c = ns.call
	if c and c.out then c.state = "blocked" ns.Fire("CALL") end
end
ns.Event("ADDON_ACTION_BLOCKED", blocked)
ns.Event("ADDON_ACTION_FORBIDDEN", blocked)

ns.Event("PARTY_INVITE_REQUEST", function(from)
	local e = ns.expectInvite
	if not e or ns.Secret(from) or GetTime() > e.till or ns.Full(from) ~= e.who then return end
	ns.expectInvite = nil
	AcceptGroup()
	if StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
	if ns.call and ns.call.who == e.who then ns.EndCall("Du bist in der Gruppe") end
end)
ns.Event("GROUP_ROSTER_UPDATE", function()
	local c = ns.call
	if c and c.out and c.state ~= "end" and c.state ~= "ring" and UnitInParty and UnitInParty(c.who) then ns.EndCall(ns.Short(c.who) .. " ist dabei!") end
end)

function ns.OnCall(sender, cmd, id, arg)
	if cmd == "RING" then onRing(sender, id, arg) return end
	local c = ns.call
	if not c or c.id ~= id or c.who ~= sender then return end
	if cmd == "RCAN" and not c.out and c.state == "ring" then
		ns.AddLine(sender, { d = 0, x = "Verpasster Anruf: " .. ns.REASONS[c.reason], g = "call", call = true })
		ns.EndCall("Aufgelegt")
	elseif cmd == "RACC" and c.out and c.state == "ring" then
		history[sender].outBad = 0
		local why = ns.WhyNoInvite(sender)
		if why then ns.EndCall(why) return end
		c.state = "sent"
		ns.Fire("CALL")
		ns.SendInvite(sender)
		C_Timer.After(30, function() if ns.call == c and c.state ~= "end" then ns.EndCall("Beendet") end end)
	elseif cmd == "RDEC" and c.out and c.state == "ring" then
		local h = history[sender]
		local text = ({ busy = "Besetzt", dnd = "Möchte nicht gestört werden", off = "Nimmt keine Anrufe an", cool = "Bitte etwas warten", miss = "Keine Antwort" })[arg]
		if not text then text = ns.Short(sender) .. " " .. (ns.REPLIES[arg] or ns.REPLIES.no) end
		if arg == "no" or arg == "miss" then h.outBad = (h.outBad or 0) + 1 end
		ns.AddLine(sender, { d = 0, x = "Anruf: " .. text, g = "call" })
		ns.EndCall(text)
	end
end
ns.On("OFFLINE", function(name) if ns.call and ns.call.who == name and ns.call.state ~= "end" then ns.EndCall("Nicht erreichbar") end end)
