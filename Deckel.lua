-- Stammtisch – Deckel: wer wem wie viel Gold schuldet. Zählt nur mit, bewegt nie Gold.
local _, ns = ...
local D = {}
ns.Deckel = D

local GOLD = 10000 -- ein Goldstück in Kupfer
local SILVER = 100
local MAXSTAKE = 200000 * SILVER
local KEEP = 20

---------------------------------------------------------------- Beträge
-- Einsätze sind überall ganze Silberstücke. Etwas anderes ist nil.
function ns.ParseStake(text)
	local s = tostring(text or ""):match("^%s*(%d+)%s*$")
	local n = s and #s <= 9 and tonumber(s)
	return n and n >= 1 and n <= MAXSTAKE and n or nil
end
-- In Nachrichten steht ein „s" dahinter: Der erste Stand von 1.1.0 rechnete in Gold. So liest keiner beim anderen das Hundertfache.
function ns.StakeOut(stake) return stake and string.format("%.0fs", stake) or "" end
function ns.StakeIn(text) return ns.ParseStake(tostring(text or ""):match("^(%d+)s$")) end
-- Plus und Minus am Einsatz: Gold um 1, Silber um 10. Unter 10 Silber geht es damit nicht.
local LEAST = 10
function ns.StakeStep(stake, what, dir)
	local v
	if what == "gold" then
		if dir < 0 and stake < SILVER then return stake end
		v = math.max(LEAST, stake + dir * SILVER)
	else
		v = dir > 0 and math.floor(stake / 10) * 10 + 10 or math.ceil(stake / 10) * 10 - 10
		if v < LEAST then return stake end
	end
	return v <= MAXSTAKE and v or stake
end
-- Einsatz in Kupfer und als Text
function ns.StakeCopper(stake) return stake * SILVER end
function ns.StakeText(stake) return ns.GoldText(stake * SILVER) end
-- Betrag in Kupfer als Text, ohne Vorzeichen
function ns.GoldText(v)
	v = math.abs(v)
	local g, s, c = math.floor(v / GOLD), math.floor(v / 100) % 100, v % 100
	local t = {}
	if g > 0 or v == 0 then t[1] = string.format("%.0f Gold", g) end
	if s > 0 then t[#t + 1] = s .. " Silber" end
	if c > 0 then t[#t + 1] = c .. " Kupfer" end
	return table.concat(t, " ")
end
function ns.CanPay(stake)
	local have = GetMoney()
	return ns.Secret(have) or have >= stake * SILVER
end

---------------------------------------------------------------- Einträge
-- [Name] = { b = mein Stand in Kupfer (positiv: der andere schuldet mir), o = zuletzt gehörter Stand des anderen aus
-- meiner Sicht, ok = seit der letzten Änderung verglichen, void = Goldspiele ohne Ergebnis, c = Klasse, log = Verlauf }
function D.Store(name) if ns.IsTest(name) then return ns.Probe2.tab or {} end return ns.Mine().tab end
function D.Get(name) return D.Store(name)[name] end
local function entry(name)
	local s = D.Store(name)
	if not s[name] then s[name] = { b = 0, o = 0, ok = false, void = 0, log = {} } end
	return s[name]
end
D.Entry = entry

local function change(name, e, k, v, game, id)
	e.b, e.ok = e.b + v, false
	table.insert(e.log, { t = ns.Now(), k = k, v = v, game = game, id = id })
	while #e.log > KEEP do table.remove(e.log, 1) end
	ns.Fire("DECKEL", name)
end

function D.Game(name, id, game, v, class)
	local e = entry(name)
	for _, l in ipairs(e.log) do if l.k == "g" and l.id == id then return end end
	e.c = class or e.c
	change(name, e, "g", v, game, id)
end
function D.Void(name, n)
	local e = entry(name)
	e.void = math.max(0, e.void + (n or 1))
	ns.Fire("DECKEL", name)
end
-- Es zählt nur, was der Schuldner gibt, und höchstens bis null
function D.Pay(name, v, iPay)
	local e = D.Get(name)
	if not e or v <= 0 then return 0 end
	local n = math.min(v, iPay and -e.b or not iPay and e.b or 0)
	if n <= 0 then return 0 end
	change(name, e, "p", iPay and n or -n)
	return n
end
-- Er sagt nachträglich, dass sein Gold für etwas anderes war
function D.Unpay(name, v) local e = D.Get(name) if e then change(name, e, "p", v) end end
-- Streichen darf nur, wer das Gold bekommt. k: "b" bezahlt, "e" erlassen
function D.Settle(name, v, k)
	local e = D.Get(name)
	local n = e and math.min(v, e.b) or 0
	if n <= 0 then return 0 end
	change(name, e, k, -n)
	return n
end

---------------------------------------------------------------- Zwei Zahlen, eine Wahrheit
-- Von selbst wird eine Schuld nur kleiner. Alles andere muss der bestätigen, zu dessen Lasten es geht.
function D.Resolve(b, o)
	if b == o then return "same" end
	if b < 0 and o > b then return "adopt", math.min(o, 0) end
	return "differ"
end
function D.Due(name)
	local e = D.Get(name)
	if not e then return 0 end
	if not e.ok then return e.b end
	if e.b > 0 and e.o > 0 then return math.min(e.b, e.o) end
	if e.b < 0 and e.o < 0 then return math.max(e.b, e.o) end
	return 0
end
function D.Differs(name)
	local e = D.Get(name)
	return e and e.ok and e.b ~= e.o and e.o or nil
end
function D.CanAccept(name)
	local e = D.Get(name)
	return e and e.ok and e.o < e.b or false
end
function D.Accept(name)
	if not D.CanAccept(name) then return end
	local e = D.Get(name)
	change(name, e, "a", e.o - e.b)
	return true
end
function D.Open(name)
	local e = D.Get(name)
	return e and (e.b ~= 0 or e.o ~= 0) or false
end

-- Alle mit offenem Betrag, größte zuerst, dazu die Summen: was ich bekomme, was ich schulde
function D.List()
	local l, get, owe = {}, 0, 0
	for name, e in pairs(ns.Mine().tab) do
		if e.b ~= 0 or D.Differs(name) then
			l[#l + 1] = { name = name, class = e.c, b = e.b, o = D.Differs(name) }
			if e.b > 0 then get = get + e.b else owe = owe - e.b end
		end
	end
	table.sort(l, function(a, b)
		if math.abs(a.b) ~= math.abs(b.b) then return math.abs(a.b) > math.abs(b.b) end
		return a.name < b.name
	end)
	-- die gespielten Gegner stehen zum Ansehen darunter, zählen aber nicht zur Summe
	for _, n in ipairs(ns.Probe2 and ns.Probe2.NAMES or {}) do
		local e = D.Get(n)
		if e and (e.b ~= 0 or D.Differs(n)) then l[#l + 1] = { name = n, class = e.c, b = e.b, o = D.Differs(n), test = true } end
	end
	return l, get, owe
end

---------------------------------------------------------------- Vergleich mit dem anderen
-- TQ:nr:stand fragt, TR:nr:stand antwortet, jeder nennt seine eigene Zahl. Übernommen wird nur nach einer Antwort auf die
-- eigene Frage: Dann hat der andere alles verarbeitet, was vorher rausging, etwa ein Aufgeben, das im Kampf festhing.
local asked = {} -- [Name] = { nr, b, t }, die offene Frage
local soon, nr = {}, 0
local function busy(name) return ns.Trade ~= nil and ns.Trade.Busy(name) end
-- Schere Stein Papier zeigt nach der Entscheidung noch die Hände und bucht erst danach
local function deciding(name)
	local m = ns.matches and ns.matches.ssp
	return m and m.opp == name and m.stake and m.state == "play" and m.phase == "reveal"
end

local tries = {} -- [Name] = wie oft schon ohne Antwort gefragt
function D.Compare(name)
	local e = D.Get(name)
	if not e or ns.Mine().block[name] then return end
	if ns.CanTalk(name) and not ns.players[name] then return end -- offline: beim nächsten Treffen
	if busy(name) or ns.RoundPending(name) then D.Soon(name) return end
	local a = asked[name]
	if a and a.b == e.b and GetTime() - a.t < 20 then return end
	nr = nr + 1
	local q = { nr = nr, b = e.b, t = GetTime() }
	asked[name] = q
	-- Nach zwei Minuten verfällt die Frage. Hing sie so lange fest, noch einmal fragen, solange er da ist, nach dem dritten Mal
	-- nur noch jede halbe Stunde. Im Bosskampf kann nichts ankommen, das zählt nicht mit.
	C_Timer.After((tries[name] or 0) < 2 and 130 or 1800, function()
		if asked[name] ~= q then return end
		asked[name] = nil
		if not ns.CommLocked() then tries[name] = (tries[name] or 0) + 1 end
		if not e.ok and (ns.players[name] or GetTime() - ns.LastHeard(name) < 600) then D.Compare(name) end
	end)
	ns.Remind(name) -- was er noch nicht gebucht hat, muss vor der Frage ankommen
	ns.Tell(name, "TQ", nr, string.format("%.0f", e.b))
end
-- 15 Sekunden nach der letzten Änderung, damit beide fertig gebucht haben
function D.Soon(name)
	tries[name] = nil
	local mark = {}
	soon[name] = mark
	C_Timer.After(15, function() if soon[name] == mark then soon[name] = nil D.Compare(name) end end)
end
ns.On("DECKEL", function(name) local e = D.Get(name) if e and not e.ok and (e.b ~= 0 or e.o ~= 0 or #e.log > 0) then D.Soon(name) end end)

local function settle(name, e)
	local how, new = D.Resolve(e.b, e.o)
	if how == "adopt" and (busy(name) or ns.RoundPending(name)) then D.Soon(name) return end -- erst der Handel oder die Runde, dann die Zahl
	if how == "adopt" then change(name, e, "a", new - e.b) else ns.Fire("DECKEL", name) end
end
function ns.OnDeckel(sender, cmd, n, stand)
	n = n and n:find("^%d+$") and #n < 10 and tonumber(n)
	local v = stand and stand:find("^%-?%d+$") and #stand <= 13 and tonumber(stand)
	if not n or not v then return end
	if cmd == "TQ" and ns.RoundPending(sender) then C_Timer.After(5, function() ns.OnDeckel(sender, cmd, tostring(n), stand) end) return end
	if deciding(sender) then C_Timer.After(1, function() ns.OnDeckel(sender, cmd, tostring(n), stand) end) return end
	local e = D.Get(sender)
	if cmd == "TQ" then
		if not e then if v == 0 then return end e = entry(sender) end
		ns.Remind(sender)
		ns.Tell(sender, "TR", n, string.format("%.0f", e.b))
		if e.ok and e.o == 0 - v then return end -- kennen wir schon
		e.o = 0 - v
		e.ok = e.b == e.o
		if e.ok then ns.Fire("DECKEL", sender) else D.Compare(sender) end
	elseif e then
		local a = asked[sender]
		if not a or a.nr ~= n then return end
		asked[sender], tries[sender] = nil, nil
		if a.b ~= e.b then return end -- inzwischen geändert, dann wird ohnehin neu gefragt
		e.o, e.ok = 0 - v, true
		settle(sender, e)
	end
end

local function meet(name) tries[name] = nil if D.Open(name) then C_Timer.After(2 + math.random() * 2, function() D.Compare(name) end) end end
ns.On("CAMEONLINE", meet)
ns.On("RELOGGED", function(name) asked[name] = nil meet(name) end)
-- Nach dem Einloggen: alle, die weder in der Gilde noch Freunde sind. Die anderen melden sich von selbst.
function D.Greet() for name in pairs(ns.Mine().tab) do if (D.Open(name) or ns.Unsettled(name)) and not ns.CanTalk(name) then D.Compare(name) end end end
function D.CompareAll() for _, e in ipairs((D.List())) do D.Compare(e.name) end end
