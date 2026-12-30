-- Stammtisch – Friends: Nummern, Freunde, Stummschalten und Blockieren
local _, ns = ...

-- Die Nummer wird aus dem Charakternamen berechnet (siehe Chat.lua). Deshalb kann jeder
-- nachrechnen, ob Name und Nummer zusammenpassen, und niemand kann eine fremde Nummer benutzen.
local function digits(s) return (s or ""):gsub("%D", "") end
local function known(nr)
	local pools = { ns.roster, ns.players, ns.Mine().friends, ns.Chats() }
	for _, pool in ipairs(pools) do
		for name in pairs(pool) do if name ~= ns.ROOM and digits(ns.Number(name)) == nr then return name end end
	end
end

function ns.FriendRequests()
	local l = {}
	for name, f in pairs(ns.Mine().friends) do if f.state == "in" then l[#l + 1] = { name = name, class = f.c, pic = f.pic } end end
	table.sort(l, function(a, b) return a.name < b.name end)
	return l
end

-- number: Ziffern, name: nur nötig bei Leuten außerhalb der Gilde
-- Ergebnis: true oder ein Text, was fehlt
function ns.AddFriend(number, name)
	local nr = digits(number)
	name = name and name:match("^%s*(.-)%s*$")
	if name == "" then name = nil end
	if name then
		name = ns.Full(name)
		if nr ~= "" and digits(ns.Number(name)) ~= nr then return "Name und Nummer passen nicht zusammen." end
	else
		if #nr ~= 9 then return "Eine Nummer hat neun Ziffern." end
		name = known(nr)
		if not name then return "Diese Nummer kenne ich nicht aus deiner Gilde. Trag bitte auch den Charakternamen ein." end
	end
	if ns.IsMe(name) then return "Das bist du selbst." end
	if ns.IsTest(name) then return "Das ist nur der Testgegner." end
	local fr = ns.Mine().friends
	local f = fr[name]
	if f and f.state == "ok" then return ns.Short(name) .. " ist schon dein Freund." end
	if f and f.state == "in" then ns.AnswerFriend(name, true) return true end
	if f and f.t and ns.Now() - f.t < 60 then return "Die Anfrage läuft schon." end
	fr[name] = { state = "out", t = ns.Now(), c = ns.players[name] and ns.players[name].class }
	ns.Mine().block[name] = nil
	ns.SendCtl(name, "F", "req", ns.Number(ns.me), ns.myClass, ns.db.opts.pic or 0)
	ns.Fire("FRIENDS")
	return true
end

function ns.AnswerFriend(name, yes)
	local fr = ns.Mine().friends
	if not fr[name] then return end
	if yes then
		fr[name].state = "ok"
		ns.SendCtl(name, "F", "yes", ns.Number(ns.me), ns.myClass, ns.db.opts.pic or 0)
		ns.SendCtl(name, "Q", ns.Card())
		ns.AddLine(name, { d = 0, x = "Ihr seid jetzt Freunde." })
	else
		fr[name] = nil
		ns.SendCtl(name, "F", "no")
	end
	ns.Fire("FRIENDS")
end

function ns.RemoveFriend(name)
	if not ns.Mine().friends[name] then return end
	ns.SendCtl(name, "F", "del")
	ns.Mine().friends[name] = nil
	if not ns.IsMember(name) then ns.players[name] = nil end
	ns.Fire("FRIENDS")
	ns.Fire("PLAYERS")
end

local last = {}
function ns.OnFriend(sender, text)
	local what, _, class, pic = strsplit(":", text)
	local fr = ns.Mine().friends
	local f = fr[sender]
	if what == "req" then
		if not ns.IsMember(sender) and not ns.db.opts.strangers then return end
		if f and (f.state == "ok" or f.state == "out") then -- schon befreundet oder beide haben gefragt
			f.state, f.c, f.pic = "ok", class, tonumber(pic)
			ns.SendCtl(sender, "F", "yes", ns.Number(ns.me), ns.myClass, ns.db.opts.pic or 0)
		else
			if f or #ns.FriendRequests() >= 10 or GetTime() - (last[sender] or -9999) < 600 then return end
			last[sender] = GetTime()
			fr[sender] = { state = "in", c = class, pic = tonumber(pic), t = ns.Now() }
			ns.Fire("NOTICE", ns.Short(sender) .. " möchte dein Freund sein. Schau in die Kontakte.")
			ns.Sound("notify")
		end
	elseif what == "yes" and f and f.state == "out" then
		f.state, f.c, f.pic = "ok", class, tonumber(pic)
		ns.SendCtl(sender, "Q", ns.Card())
		ns.AddLine(sender, { d = 0, x = "Ihr seid jetzt Freunde." })
		ns.Fire("NOTICE", ns.Short(sender) .. " ist jetzt dein Freund.")
		ns.Sound("online")
	elseif what == "no" and f and f.state == "out" then
		fr[sender] = nil
		ns.Fire("NOTICE", ns.Short(sender) .. " hat die Anfrage abgelehnt.")
	elseif what == "del" and f then
		fr[sender] = nil
		if not ns.IsMember(sender) then ns.players[sender] = nil end
	end
	ns.Fire("FRIENDS")
	ns.Fire("PLAYERS")
end

function ns.Toggle(kind, name) -- "mute" oder "block"
	if ns.IsTest(name) then return end
	local t = ns.Mine()[kind]
	t[name] = not t[name] or nil
	if kind == "block" and t[name] then ns.Fire("OFFLINE", name) end
	ns.Fire("FRIENDS")
	ns.Fire("PLAYERS")
	return t[name]
end
function ns.Muted(name) return ns.Mine().mute[name] or ns.db.opts.status == "dnd" end

-- Bild eines Spielers: Nummer aus der Galerie
function ns.PicOf(name)
	if ns.IsMe(name) then return ns.db.opts.pic end
	local p, f = ns.players[name], ns.Mine().friends[name]
	return (p and p.pic) or (f and f.pic) or 0
end
