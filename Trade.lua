-- Stammtisch – Trade: schaut beim Handeln zu und bucht auf den Deckel. Legt nie Gold ins Fenster und nimmt nie an.
local _, ns = ...
local T = {}
ns.Trade = T
-- now: der Handel, der gerade läuft oder eben zuging
--   who, give, get (Kupfer, live), iPay (ich schulde), counts, deal = { give, get } bei der letzten Annahme, shut, done

function ns.UnitFull(unit)
	local a, b = UnitName(unit)
	if not a or ns.Secret(a, b) or a == "" then return end
	if ns.forever and b and b ~= "" and not a:find("[%s%-]") then a = a .. " " .. b
	elseif not ns.forever and b and b ~= "" then a = a .. "-" .. b end
	return ns.Full(a)
end

local real = {
	give = function() return GetPlayerTradeMoney() end,
	get = function() return GetTargetTradeMoney() end,
	who = function() return ns.UnitFull("NPC") end,
}
T.real, T.api = real, real

local WAIT, BOOK = 5, 2 -- so lange darf „abgeschlossen" nach dem Schließen kommen; so lange warten beide mit dem Buchen
local AHEAD = 10
local ahead = {} -- [Name] = { on, t }: Häkchen des Zahlenden, bevor bei uns das Fenster offen ist

-- Ab der ersten Annahme kann eine Seite schon gebucht haben und die andere noch nicht: dann nichts vergleichen
function T.Busy(name) return T.now ~= nil and T.now.who == name and T.now.deal ~= nil end
ns.On("DECKEL", function(name)
	local n = T.now
	if n and n.who == name then n.iPay = ns.Deckel.Due(name) < 0 ns.Fire("TRADE") end
end)

local function read(n)
	local give, get = T.api.give(), T.api.get()
	n.hidden = ns.Secret(give, get) or give == nil or get == nil
	n.give, n.get = n.hidden and 0 or give, n.hidden and 0 or get
end
local function drop(n) if T.now == n then T.now = nil ns.Fire("TRADE") end end

local booked = {} -- [Name] = { v, t, iPay }: die letzte gezählte Zahlung
local function book(n)
	if n.booked then return end
	n.booked = true
	if T.now == n then T.now = nil end
	local due = ns.Deckel.Due(n.who)
	if due ~= 0 and n.counts then
		if n.deal.hidden then ns.Fire("NOTICE", "WoW zeigt die Beträge gerade nicht. Dieser Handel wurde nicht gezählt.")
		else
			local v = ns.Deckel.Pay(n.who, due < 0 and n.deal.give or n.deal.get, due < 0)
			if v > 0 then booked[n.who] = { v = v, from = n.t, t = ns.Now(), get = due > 0 } end
		end
	end
	ns.Fire("TRADE")
end

local on = {}
function on.TRADE_SHOW()
	local who = T.api.who()
	local old = T.now
	T.now = nil
	if old and old.done then book(old) end -- der nächste Handel kam schneller als das Buchen
	if who and not ns.IsMe(who) then
		local n = { who = who, t = ns.Now(), counts = true, iPay = ns.Deckel.Due(who) < 0 }
		local a = ahead[who]
		if a and not n.iPay and GetTime() - a.t <= AHEAD then n.counts = a.on end
		ahead[who] = nil
		read(n)
		T.now = n
		if ns.Deckel.Open(who) then ns.Deckel.Compare(who) end
	end
	ns.Fire("TRADE")
end
local function money()
	local n = T.now
	if not n or n.shut or n.done then return end
	read(n)
	ns.Fire("TRADE")
end
on.TRADE_MONEY_CHANGED, on.PLAYER_TRADE_MONEY = money, money
-- Der Zweite sieht nie „beide angenommen", deshalb zählt der Stand, sobald einer annimmt
function on.TRADE_ACCEPT_UPDATE(mine, theirs)
	local n = T.now
	if not n or n.shut or n.done or not (mine == 1 or theirs == 1) then return end
	read(n)
	n.deal = { give = n.give, get = n.get, hidden = n.hidden }
	ns.Fire("TRADE")
end
function on.TRADE_CLOSED()
	local n = T.now
	if not n or n.shut then return end
	n.shut = true
	ns.Fire("TRADE")
	if n.done then return end
	if not n.deal then drop(n) return end
	C_Timer.After(WAIT, function() if not n.done then drop(n) end end)
end
local FAILS = { "ERR_TRADE_CANCELLED", "ERR_TRADE_BAG_FULL", "ERR_TRADE_TARGET_BAG_FULL", "ERR_TRADE_TOO_FAR", "ERR_TRADE_TARGET_DEAD",
	"ERR_TRADE_MAX_COUNT_EXCEEDED", "ERR_TRADE_TARGET_MAX_COUNT_EXCEEDED", "ERR_TRADE_QUEST_ITEM", "ERR_TRADE_BOUND_ITEM" }
-- Meldungen kommen als (Art, Text)
function on.UI_INFO_MESSAGE(kind, text)
	local n = T.now
	if not n or ns.Secret(kind, text) then return end
	text = text or kind
	if text == ERR_TRADE_COMPLETE then
		if n.done or not n.deal then return end
		n.done = true
		C_Timer.After(BOOK, function() book(n) end)
		return
	end
	if n.done then return end
	for _, k in ipairs(FAILS) do
		if _G[k] and text == _G[k] then n.deal = nil if n.shut then drop(n) end return end
	end
end
on.UI_ERROR_MESSAGE = on.UI_INFO_MESSAGE

-- Eingang für alle Ereignisse, auch für den gespielten Handel des Testmodus
function T.Feed(event, ...) on[event](...) end
for event in pairs(on) do
	ns.Event(event, function(...)
		if event == "TRADE_SHOW" then T.api = real end -- ein echter Handel geht immer vor
		if T.api == real then on[event](...) end
	end)
end

---------------------------------------------------------------- Zählt dieser Handel? Das entscheidet, wer zahlt.
function T.Count(yes)
	local n = T.now
	if not n or not n.iPay or n.counts == yes then return end
	n.counts = yes
	ns.Tell(n.who, "TC", yes and 1 or 0, string.format("%.0f", ns.Now()))
	ns.Fire("TRADE")
end
-- stamp: wann er das Häkchen gesetzt hat. Hing es im Kampf fest, kann der Handel schon gebucht sein, dann nehmen wir das zurück.
function T.OnCount(sender, v, stamp)
	if v ~= "0" and v ~= "1" then return end
	local b, at = booked[sender], tonumber(stamp)
	if b and at and at < b.t then
		if at < b.from - 5 or not b.get then return end -- gehört zu einem früheren Handel (beide öffnen nicht auf die Sekunde gleich)
		if v == "0" and not b.back then b.back = true ns.Deckel.Unpay(sender, b.v)
		elseif v == "1" and b.back then b.back = nil ns.Deckel.Pay(sender, b.v) end
		return
	end
	local n = T.now
	if n and n.who == sender and at and at < n.t - 5 then return end -- aus einem abgebrochenen Handel davor
	local yes = v == "1"
	if not n or n.who ~= sender or n.shut then ahead[sender] = { on = yes, t = GetTime() } end
	if n and n.who == sender and not n.iPay then
		n.counts = yes
		ns.Fire("TRADE")
	end
end
