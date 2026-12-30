-- Gemeinsames für Runden: Gruppe aufbauen und verlassen wie im Spiel, Würfe sieht nur die eigene Gruppe.
-- Aufruf: local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local W, Client = ...
if W.gruppe then return W.gruppe end -- mehrere Testdateien laden das, eingerichtet wird nur einmal
local L = { G = 10000, NAMES = { "Anna", "Bert", "Cora", "Dora", "Emil", "Fred", "Gina", "Hugo", "Ida", "Jörn", "Karl", "Lena", "Moritz", "Nele", "Otto", "Paula", "Quirin", "Rosa", "Sven", "Tilda" } }
local function mate(w, a, b) if a == b then return true end local c = w.clients[a] for _, n in ipairs(c and c.group or {}) do if n == b then return true end end return false end
-- Wurf: nur die Gruppe des Werfers sieht ihn (wie im Spiel). Welten ohne L.group bleiben, wie sie sind.
local alone = W.Roll
function W:Roll(from, lo, hi)
	if not self.hold then return alone(self, from, lo, hi) end
	local r = { who = from.name, v = self.force and table.remove(self.force, 1) or math.random(lo, hi), hi = hi, t = self.now }
	if r.v > hi then r.v = hi end
	self.rolls[#self.rolls + 1] = r
	for name in pairs(self.clients) do
		if mate(self, from.name, name) then self.mail[#self.mail + 1] = { at = self.now + 0.1, to = name, ev = { "CHAT_MSG_SYSTEM", ("%s würfelt. Ergebnis: %d (%d-%d)"):format(from.name, r.v, lo, hi) } } end
	end
end
-- Ladebildschirm: hold[name] = bis wann, Ereignisse kommen danach in derselben Reihenfolge
local ev, up = Client.Event, Client.Update
function Client:Event(e, ...)
	local h = self.world.hold and self.world.hold[self.name]
	if h and e:find("^CHAT_MSG") then self.buf = self.buf or {} self.buf[#self.buf + 1] = { e, ... } return end
	return ev(self, e, ...)
end
function Client:Update(d)
	local w = self.world
	local h = w.hold and w.hold[self.name]
	if h and w.now >= h then w.hold[self.name] = nil local b = self.buf or {} self.buf = nil for _, x in ipairs(b) do ev(self, unpack(x)) end end
	if h and w.now < h then return end -- kein Bild, solange geladen wird
	return up(self, d)
end
function L.setgroup(w, list) for _, a in ipairs(list) do local c = w.clients[a] c.group = {} for _, b in ipairs(list) do if a ~= b then table.insert(c.group, b) end end end end
function L.group(n, o)
	local w, c = W.New(), {}
	w.hold = {}
	for i = 1, n do c[i] = Client.New(w, L.NAMES[i], o and o[i] or {}) end
	-- der Nachbau rechnet Fingerabdrücke langsam: gemeinsamer Merkzettel für alle
	local memo = {}
	for i = 1, n do local F = c[i].ns.Fair local sha = F and F.Sha if sha then F.Sha = function(s) local v = memo[s] if not v then v = sha(s) memo[s] = v end return v end end end
	local l = {} for i = 1, n do l[i] = L.NAMES[i] end
	L.setgroup(w, l) w:Run(30)
	return w, c
end
-- x geht (oder wird entfernt). Bleibt einer übrig, löst der Server die Gruppe auf.
function L.ungroup(w, x, how)
	local c = w.clients[x]
	local rest = c.group or {}
	if how == "leave" then c.env.C_PartyInfo.LeaveParty() end
	c.group = nil
	for _, n in ipairs(rest) do local g = w.clients[n].group if g then for i, m in ipairs(g) do if m == x then table.remove(g, i) break end end if #g == 0 then w.clients[n].group = nil end end end
	c:Event("GROUP_ROSTER_UPDATE")
	for _, n in ipairs(rest) do if not w.drop[n] then w.clients[n]:Event("GROUP_ROSTER_UPDATE") end end
end
function L.stand(c, name) local e = c.ns.Deckel.Get(name) return (e and e.b or 0) / L.G end
function L.lobby(w, c, game, mode, stake)
	c[1].ns.RoundOpen(game, mode, stake and stake * 100) w:Run(2)
	for i = 2, #c do local id = next(c[i].ns.incoming) if id then c[i].ns.Accept(id, true) end w:Run(1) end
	w:Run(2)
end
function L.start(w, c, ...)
	L.lobby(w, c, ...) c[1].ns.RoundStart() w:Run(4)
	for i = 1, #c do if not c[i].ns.round or c[i].ns.round.state ~= "play" then return false end end
	return true
end
W.gruppe = L
return L
