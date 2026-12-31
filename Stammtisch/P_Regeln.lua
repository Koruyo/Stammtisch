-- Stammtisch – Gruppenspiele – Regeln: der gemeinsame Kern. Keine WoW-API, kein math.random, keine Uhr.
-- Eine Runde R entsteht nur aus den Würfen der Liste, der Reihe nach. Gleiche Zeilen ergeben überall denselben Stand.
local _, main = ...
local ns = main.P
local E = { games = {} }
ns.E = E
E.ORDER = { "death", "meier", "arena", "spur", "rallye", "roul" }

---------------------------------------------------------------- Zufall, den alle gleich ausrechnen
local function DiceSeed(id)
	local s = 7
	for i = 1, #id do s = (s * 31 + id:byte(i)) % 2147483647 end
	return s
end
local function Lots(id, what, nr, luck)
	local h = (DiceSeed(id .. "." .. what .. "." .. nr) * 50021 + luck) % 2147483646 + 1
	local function step() h = (h * 48271 + math.floor(h / 4099)) % 2147483647 return h end
	for _ = 1, 4 do step() end
	return function(n) return math.floor(step() / 2147483647 * n) + 1 end
end
local function Stir(luck, v) return (luck * 48271 + v) % 2147483647 end
E.DiceSeed, E.Lots, E.Stir = DiceSeed, Lots, Stir
function E.Shuffle(list, pick)
	for i = #list, 2, -1 do local k = pick(i) list[i], list[k] = list[k], list[i] end
	return list
end

---------------------------------------------------------------- Runde
local function copy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = copy(v) end
	return c
end
E.Copy = copy
-- Jede Änderung schreibt ein Ereignis mit einer Kopie des Standes. Die Anzeige läuft hinterher.
function E.Ev(R, name, d)
	local ev = R.ev
	R.ev = nil
	local s = copy(R)
	R.ev = ev
	d = d or {}
	d.name, d.s = name, s
	ev[#ev + 1] = d
end
function E.New(id, game, mode, n)
	local R = { id = id, game = game, mode = mode, n = n, phase = "los", alive = {}, gone = {}, pts = {}, miss = {}, nr = 0, luck = 0, ev = {} }
	for i = 1, n do R.alive[i], R.pts[i], R.miss[i] = true, 0, 0 end
	return R
end
function E.Count(R)
	local c, last = 0, nil
	for i = 1, R.n do if R.alive[i] then c, last = c + 1, i end end
	return c, last
end
function E.Next(R, s)
	for i = 1, R.n do
		local k = (s + i - 1) % R.n + 1
		if R.alive[k] then return k end
	end
end
function E.Finish(R, winners, why)
	if R.over then return end
	R.over, R.phase, R.winners, R.why = true, "over", winners, why
	E.Ev(R, "over", { winners = winners, why = why })
end
-- Lava-Arena und Drachenspur: Ende, sobald höchstens einer übrig ist. fell: wer gerade zugleich ausschied
function E.LastMen(R, fell)
	local c, last = E.Count(R)
	if c > 1 then return false end
	if c == 1 then E.Finish(R, { last }) return true end
	local best, w = -1, {}
	for i = 1, R.n do
		if fell[i] then
			if R.pts[i] > best then best, w = R.pts[i], {} end
			if R.pts[i] == best then w[#w + 1] = i end
		end
	end
	E.Finish(R, w)
	return true
end
local function gone(R, s)
	local was = R.alive[s]
	R.gone[s], R.alive[s] = true, false
	E.Ev(R, "gone", { seat = s })
	if R.phase == "los" then
		local c, last = E.Count(R)
		if c <= 1 then E.Finish(R, { last }) end
	elseif was then
		R.G().gone(R, s)
	end
end

-- Eine Zeile der Liste. who: Platz, v: Ergebnis, max: obere Grenze. Ergebnis: hat sie gewirkt?
function E.Line(R, who, v, max)
	if R.over or not who or who > R.n or R.gone[who] or v < 1 or v > max then return false end
	if max == 2000 then gone(R, who) return true end
	if max > 2000 and max <= 2000 + R.n then
		local s = max - 2000
		if s == who or R.gone[s] then return false end
		gone(R, s)
		return true
	end
	if R.phase == "los" then
		if who ~= 1 or max ~= R.n then return false end
		local s = R.alive[v] and v or E.Next(R, v)
		R.luck, R.first = v, s
		E.Ev(R, "los", { seat = s })
		R.G().start(R, s)
		return true
	end
	return R.G().line(R, who, v, max) or false
end

---------------------------------------------------------------- Verschlossene Pläne
local S = {}
E.S = S
-- Neuer Zug. seats: wer planen muss
function S.Begin(R, seats)
	R.nr, R.phase = R.nr + 1, "seal"
	R.seal, R.votes, R.skip, R.plan, R.bad, R.shown = {}, {}, {}, {}, 0, 0
	for _, s in ipairs(seats) do R.seal[s] = { q = {}, v = {}, t = {} } end
	-- der Stand vom Beginn des Zuges, luck ändert sich danach mit jeder Zeile
	R.base = ns.SHA(table.concat({ R.id, R.nr, R.luck, R.G().stand(R) }, "|"))
end
-- last: die vorige Siegelzahl. Zwei gleiche hintereinander gibt es nicht, sonst sähe die zweite wie ein doppelter Wurf aus
local function hash(mark, base, v, k, last)
	local q = tonumber(ns.SHA(mark .. base .. table.concat(v, ":", 1, k)):sub(1, 8), 16) % 200000 + 1
	return q == last and q % 200000 + 1 or q
end
local function markOf(R, seat, t)
	return ns.SHA(table.concat({ R.id, R.nr, seat, t[1], t[2], t[3] }, ":")):sub(1, 40)
end
-- Geheimer Schlüssel zu einem Plan. rnd(n): Zufall des eigenen Rechners
function S.Secret(R, seat, code, rnd)
	local t = { rnd(80000), rnd(80000), code * R.G().cut + rnd(R.G().cut) }
	return { nr = R.nr, code = code, t = t, mark = markOf(R, seat, t) }
end
-- Obergrenze der nächsten eigenen Zeile, nil: gerade nichts zu tun
function S.NextMax(R, seat, sec)
	local p = R.seal and R.seal[seat]
	if not p or not sec or sec.nr ~= R.nr or R.skip[seat] then return end
	if R.phase == "seal" and #p.v < 3 then return 100000 + R.nr % 2 * 200000 + hash(sec.mark, R.base, p.v, #p.v, p.q[#p.q]) end
	if R.phase == "open" and #p.t < 3 then return 500000 + (R.nr % 2 * 3 + #p.t) * 80000 + sec.t[#p.t + 1] end
end
S.SECT = { seal = 0, act = 10, open = 20 }
-- Fehlt von s gerade etwas?
function S.Needs(R, s)
	if R.phase == "act" then return R.actor == s end
	local p = R.seal and R.seal[s]
	if not p or R.skip[s] then return false end
	if R.phase == "seal" then return #p.v < 3 elseif R.phase == "open" then return #p.t < 3 end
	return false
end
function S.SkipMax(R, s) return 2100 + R.nr % 2 * 40 + S.SECT[R.phase] + s end
function S.Check(R)
	if R.over or (R.phase ~= "seal" and R.phase ~= "open") then return end
	local any = false
	for s in pairs(R.seal) do
		if S.Needs(R, s) then return end
		if not R.skip[s] then any = true end
	end
	if R.phase == "seal" and R.G().sealed then return R.G().sealed(R) end
	if R.phase == "seal" and any then
		R.phase, R.votes = "open", {}
		E.Ev(R, "open")
		return
	end
	if R.bad >= 2 and R.bad * 2 > R.shown then
		R.desync = true
		E.Ev(R, "desync")
	end
	R.G().resolve(R, R.plan)
end
function S.Missed(R, s)
	R.miss[s] = R.miss[s] + 1
	E.Ev(R, "miss", { seat = s })
end
local function skip(R, s)
	if R.phase == "act" then S.Missed(R, s) R.G().silent(R, s) return end
	R.skip[s] = true
	S.Missed(R, s)
	if R.G().silent and R.G().silent(R, s) then return end
	S.Check(R)
end
local function vote(R, who, s)
	if who == s then skip(R, s) return true end
	local others = 0
	for i = 1, R.n do if i ~= s and not R.gone[i] then others = others + 1 end end
	local v = R.votes[s] or {}
	R.votes[s] = v
	v[who] = (v[who] or 0) + 1
	local n = 0
	for _ in pairs(v) do n = n + 1 end
	if n >= 2 or others == 1 or v[who] >= 3 then skip(R, s) end
	return true
end
function S.Line(R, who, v, max)
	if max >= 2101 and max <= 2180 then
		if math.floor((max - 2101) / 40) ~= R.nr % 2 then return false end
		local s = (max - 2101) % 40 + 1 - (S.SECT[R.phase] or 99)
		if s < 1 or s > R.n or not S.Needs(R, s) then return false end
		return vote(R, who, s)
	end
	local p = R.seal and R.seal[who]
	if not p or not S.Needs(R, who) or R.phase == "act" then return false end
	if R.phase == "seal" then
		local q = max - 100000 - R.nr % 2 * 200000
		if q < 1 or q > 200000 or q == p.q[#p.q] then return false end -- zweimal dieselbe Zahl: doppelt gewürfelt
		p.q[#p.q + 1], p.v[#p.v + 1] = q, v
		R.luck = Stir(R.luck, v)
		if #p.v == 3 then
			p.cast = R.luck
			E.Ev(R, "sealed", { seat = who })
			S.Check(R)
		end
		return true
	end
	local t = max - 500000 - (R.nr % 2 * 3 + #p.t) * 80000
	if t < 1 or t > 80000 then return false end
	p.t[#p.t + 1] = t
	R.luck = Stir(R.luck, v)
	if #p.t == 3 then
		local mark, ok = markOf(R, who, p.t), true
		for k = 1, 3 do if hash(mark, R.base, p.v, k - 1, p.q[k - 1]) ~= p.q[k] then ok = false end end
		local code = math.floor((p.t[3] - 1) / R.G().cut)
		ok = ok and code < R.G().codes
		R.shown = R.shown + 1
		if ok then R.plan[who], R.miss[who] = code, 0 else R.bad = R.bad + 1 R.plan[who] = nil E.Ev(R, "cheat", { seat = who }) end
		S.Check(R)
	end
	return true
end
-- Wer geht, fehlt sofort im laufenden Zug
function S.Gone(R, s)
	if R.seal then R.seal[s] = nil end
	if R.plan then R.plan[s] = nil end
end
function S.Alive(R)
	local l = {}
	for i = 1, R.n do if R.alive[i] then l[#l + 1] = i end end
	return l
end
-- G() statt eines Feldes, damit Kopien des Standes nicht das ganze Spiel mitkopieren
local mk = E.New
function E.New(id, game, mode, n)
	local R = mk(id, game, mode, n)
	R.G = function() return E.games[game] end
	return R
end
