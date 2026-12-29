-- Stammtisch – Deckel: wer wem wie viel Gold schuldet. Zählt nur mit, bewegt nie Gold.
local _, ns = ...
local D = {}
ns.Deckel = D

local GOLD = 10000 -- ein Goldstück in Kupfer
local MAXSTAKE = 200000
local KEEP = 20

---------------------------------------------------------------- Beträge
-- Einsatz aus dem Eingabefeld: ganze Goldstücke, sonst nil
function ns.ParseStake(text)
	local s = tostring(text or ""):match("^%s*(%d+)%s*$")
	local n = s and #s <= 9 and tonumber(s)
	return n and n >= 1 and n <= MAXSTAKE and n or nil
end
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
	return ns.Secret(have) or have >= stake * GOLD
end

---------------------------------------------------------------- Einträge
-- [Name] = { b = mein Stand in Kupfer (positiv: der andere schuldet mir), o = zuletzt gehörter Stand des anderen aus
-- meiner Sicht, ok = seit der letzten Änderung verglichen, void = Goldspiele ohne Ergebnis, c = Klasse, log = Verlauf }
function D.Store() return ns.Mine().tab end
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
function D.Void(name)
	local e = entry(name)
	e.void = e.void + 1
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
	return l, get, owe
end
