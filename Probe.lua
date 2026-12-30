-- Stammtisch – Probe: gespielter Gegner und gespielter Handel, damit man alles allein ausprobieren kann.
-- Nachrichten an ihn verlassen den Rechner nie (siehe ns.IsTest in Net.lua). Sein Deckel lebt nur, solange der Testmodus an ist.
local _, ns = ...
local GOLD = 10000
local P = { NAME = "Testgobbo", on = false, mood = "play" } -- mood: "play" spielt mit, "no" lehnt ab, "gone" verschwindet
P.NAMES = { P.NAME, "Testgobbi", "Testgobbine", "Testgobbel", "Testgobbert", "Testgobbela", "Testgobbold" } -- die anderen spielen nur in Runden mit
P.ALL = {} for _, n in ipairs(P.NAMES) do P.ALL[n] = true end
ns.Probe2 = P -- ns.Probe ist die Anwesenheitsfrage in Net.lua

local his = 0        -- sein eigener Stand in Kupfer, aus seiner Sicht
local offers = {}    -- [id] = seine geheime Zahl, wenn er gefordert hat
local picks = {}     -- [id:runde] = { Wahl, Salz }
local turn = {}      -- [Partie] = wann er als Nächstes handelt
local gone = {}      -- [Partie] = wann er verschwindet
local session        -- läuft nach dem Schließen noch etwas nach, gehört es zur alten Sitzung

local function later(d, fn)
	local s = session
	C_Timer.After(d, function() if P.on and session == s then fn() end end)
end
local function pause() return 0.5 + math.random() * 0.7 end
local function say(...) -- er schickt etwas, über denselben Eingang wie jeder andere
	ns.OnGameMessage("WHISPER", P.NAME, ns.Split(table.concat({ ... }, ":"), ":"))
end
local function newId() return string.format("%x%x", math.random(4096, 65535), math.random(4096, 65535)) end

---------------------------------------------------------------- Was bei ihm ankommt
local on = {}
function on.GI(id)
	later(pause(), function()
		if P.mood == "no" then say("D", id, "nogold") else say("GA", id, 1000, "WARRIOR", ns.Fair.Secret()) end
	end)
end
function on.I(id) later(pause(), function() if P.mood == "no" then say("D", id, "busy") else say("A", id, 1000, "WARRIOR") end end) end
function on.GA(id) local s = offers[id] if s then offers[id] = nil later(0.3, function() say("GS", id, 1000, s) end) end end
function on.A(id) if offers[id] then offers[id] = nil later(0.3, function() say("S", id, math.random(2), 1000) end) end end
function on.C(id, round)
	later(pause(), function()
		local p = { ({ "r", "p", "s" })[math.random(3)], ns.Fair.Letters(16) }
		picks[id .. ":" .. round] = p
		say("C", id, round, ns.Commitment(id, round, p[1], p[2]))
	end)
end
function on.V(id, round)
	local p = picks[id .. ":" .. round]
	if p then later(0.3, function() say("V", id, round, p[1], p[2]) end) end
end
function on.TQ(nr, stand)
	later(0.3, function()
		local how, new = ns.Deckel.Resolve(his, -tonumber(stand))
		if how == "adopt" then his = new end
		say("TR", nr, string.format("%.0f", his))
	end)
end
local trade
function on.TC(v) if trade then trade.counts = v == "1" end end

function P.Receive(prefix, text)
	if not P.on or prefix ~= "GPHN4" then return end
	local t = ns.Split(text, ":")
	if on[t[1]] then on[t[1]](t[2], t[3]) end
end

---------------------------------------------------------------- Er spielt
local function act(m)
	local now = GetTime()
	local roll = m.roll and m.roll[2] < m.roll.round
	if P.mood == "gone" and m.moves > 0 then
		gone[m] = gone[m] or now + 3
		if now >= gone[m] then ns.Fire("OFFLINE", P.NAME) end
		return
	end
	if m.game == "ssp" and not m.roll then return end
	if not roll and (m.roll or m.turn ~= 2 or now < (m.wait or 0)) then turn[m] = nil return end
	if not turn[m] then turn[m] = now + pause() return end
	if now < turn[m] then return end
	turn[m] = nil
	if roll then say("W", m.id, m.roll.round) return end
	local level = m.level
	m.level = "e"
	local mv = tostring(ns.Rules[m.game].bot(m))
	m.level = level
	local v = {}
	if m.srv then -- sein Wurf steht nicht im Chat, für die Partie sieht es aber genauso aus
		local _, max, n = ns.Gamble.Next(m.plan, m.game, m.mode)
		for i = 1, n do v[i] = math.random(max) ns.Roll.Seen(P.NAME, v[i], max) end
	end
	say("M", m.id, m.moves + 1, mv, table.concat(v, "."))
end
local ticker
local function tick()
	for _, g in ipairs(ns.PLAY) do
		local m = ns.matches[g]
		if m and m.opp == P.NAME and m.state == "play" then act(m) end
	end
end
-- Glücksspiele bucht auch er sofort
ns.On("START", function(m) if P.on and m.opp == P.NAME and m.fate then m.hisDone = true his = his - m.fate * ns.StakeCopper(m.stake) end end)
ns.On("OVER", function(m)
	if P.on and m.opp == P.NAME and m.stake and not m.hisDone and (m.result == 1 or m.result == -1) then his = his - m.result * ns.StakeCopper(m.stake) end
end)

-- Er fordert mich
function P.Challenge(game, mode, stake)
	if not P.on or ns.Busy(game) then return end
	if stake and not ns.db.opts.goldOn then ns.Fire("NOTICE", "Goldspiele sind bei dir ausgeschaltet.") return end
	if stake and stake > ns.db.opts.goldMax * 100 then ns.Fire("NOTICE", "Abgelehnt: Das ist über deinem Höchsteinsatz von " .. ns.db.opts.goldMax .. " Gold.") return end
	ns.Forgive(P.NAME)
	local id, s = newId(), ns.Fair.Secret()
	offers[id] = s
	mode = (mode or ns.db.opts.mode[game]) .. (ns.GAMBLE[game] and ns.db.opts.srvRoll and "r" or "")
	if stake then say("GI", id, game, mode, 1000, "WARRIOR", ns.StakeOut(stake), ns.Fair.Commit(id, s)) else say("I", id, game, mode, 1000, "WARRIOR") end
end
-- Welchen Stand nennt er beim Vergleich? In Kupfer aus seiner Sicht: positiv heißt, ich schulde ihm.
function P.Say(v)
	if not P.on then return end
	his = v
	ns.Deckel.Entry(P.NAME)
	ns.Deckel.Compare(P.NAME)
end
function P.His() return his end
function P.Owe(v) his = his - v end -- Runden bucht er mit

---------------------------------------------------------------- Gespielter Handel
local api = { who = function() return P.NAME end, give = function() return trade and trade.me or 0 end, get = function() return trade and trade.he or 0 end }
local function mine() return trade and ns.Trade.api == api end
function P.TradeOpen()
	if not P.on then return end
	if TradeFrame and TradeFrame:IsShown() then ns.Fire("NOTICE", "Schließ erst den echten Handel.") return end
	trade = { he = 0, me = 0, counts = true }
	ns.Trade.api = api
	ns.Trade.Feed("TRADE_SHOW")
	return true
end
function P.TradeSet(he, me)
	if not mine() then return end
	trade.he, trade.me = he, me
	ns.Trade.Feed("TRADE_MONEY_CHANGED")
end
function P.TradeClose(done)
	local t = trade
	if not mine() then trade = nil return end
	if done then
		ns.Trade.Feed("TRADE_ACCEPT_UPDATE", 1, 1)
		ns.Trade.Feed("UI_INFO_MESSAGE", 0, ERR_TRADE_COMPLETE)
	end
	ns.Trade.Feed("TRADE_CLOSED")
	trade = nil
	ns.Trade.api = ns.Trade.real
	if done then
		later(1.5, function() -- er zählt genauso mit
			if not t.counts then return end
			if his < 0 then his = math.min(0, his + t.he) elseif his > 0 then his = math.max(0, his - t.me) end
		end)
	end
end

---------------------------------------------------------------- An und aus
function P.Start()
	if P.on then return end
	P.on, P.mood, session, his = true, "play", {}, 0
	P.tab, P.chat = {}, { log = {}, unread = 0 }
	ns.players[P.NAME] = { class = "WARRIOR", version = "1.6.0", uid = "test", status = "on", text = "Nur zum Testen", pic = 0, test = true }
	ticker = C_Timer.NewTicker(0.25, tick)
	ns.Fire("PLAYERS")
	ns.Fire("DECKEL", P.NAME)
end
function P.Stop()
	if not P.on then return end
	P.TradeClose(false)
	if ns.Trade.now and ns.Trade.now.who == P.NAME then ns.Trade.now = nil ns.Fire("TRADE") end
	ns.Fire("OFFLINE", P.NAME) -- laufende Partien, Einladungen und Anrufe enden
	for _, g in ipairs(ns.PLAY) do if ns.matches[g] and ns.matches[g].opp == P.NAME then ns.CloseMatch(g) end end
	if ns.round and ns.round.bots then ns.round = nil ns.Fire("ROUND") end
	ticker:Cancel()
	P.on, P.tab, P.chat, session = false, nil, nil, nil
	offers, picks, turn, gone = {}, {}, {}, {}
	ns.players[P.NAME] = nil
	ns.Fire("PLAYERS") ns.Fire("DECKEL", P.NAME) ns.Fire("CHAT", P.NAME)
end
