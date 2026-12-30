-- Stammtisch – Spur: Regeln der Drachenspur für 2 bis 20 Leute, die Zug-Fassung von „Achtung, die Kurve".
-- Alle planen geheim drei Felder, dann fliegen alle zugleich. Jedes besuchte Feld brennt. Zufällig sind nur die Startplätze.
local _, ns = ...
local K = ns.RoundRules

ns.GAME_NAME.spur = "Drachenspur"
ns.MODES.spur = { { id = "n", name = "Drei Felder" } }

-- Ein Plan ist eine Zahl: Sprung mal 27, dazu drei Ziffern zur Basis 3. Ziffer: 0 geradeaus, 1 links, 2 rechts. Sprung: bei welchem Schritt, 0 keiner
local X = { codes = 108, cut = 700, time = 12, first = 4, show = 5 }
K.Sealed("spur", X)
K.SHARED.spur = true
local NONE, HOPS = K.NONE, 27
local RISK = 40 -- so viele Felder ist es einem Gobbo wert, keinem in die Quere zu kommen
local SHUTS = 4 -- ab diesem Zug brennt nach jedem Zug ein Ring vom Rand ab
local living, XY = K.Living, K.ArenaXY
function K.SpurSteps(code) local c = code % HOPS return { math.floor(c / 9), math.floor(c / 3) % 3, c % 3 }, math.floor(code / HOPS) end
local TURN = { [0] = 0, -1, 1 }
local function veer(d, a) return (d - 1 + TURN[a]) % 4 + 1 end
K.SpurVeer = veer
local DX, DY = { 0, 1, 0, -1 }, { -1, 0, 1, 0 }
-- Zelle in Richtung d, weit: 1 oder 2 Felder. nil: über den Rand
local function ahead(s, c, d, far)
	local x, y = XY(s, c)
	x, y = x + DX[d] * far, y + DY[d] * far
	if x >= 1 and x <= s.size and y >= 1 and y <= s.size then return y * s.wide + x + 1 end
end
K.SpurAhead = ahead
local function ring(s, c) local x, y = XY(s, c) return math.min(x, y, s.size + 1 - x, s.size + 1 - y) end
K.SpurRing = ring

-- Ein Schritt für alle. turn[i]: Kurve, hop[i]: springt. Liefert neue Zellen und Blicke, out[i]: woran Platz i gescheitert ist
-- (0: Rand oder Randfeuer, Platz: dessen Spur, -1: mit einem anderen zusammengestoßen), was[i]: wohin er wollte
local function fly(s, pos, head, turn, hop)
	local to, dir, out, cnt, was = {}, {}, {}, {}, {}
	for i, c in pairs(pos) do
		dir[i] = veer(head[i], turn[i] or 0)
		local t = ahead(s, c, dir[i], hop[i] and 2 or 1)
		was[i] = t
		if not t then out[i] = 0 elseif s.fire[t] then out[i] = s.fire[t] else to[i] = t cnt[t] = (cnt[t] or 0) + 1 end
	end
	for i, t in pairs(to) do if cnt[t] > 1 then out[i] = -1 end end
	for i in pairs(out) do to[i] = nil end
	return to, dir, out, was
end
K.SpurFly = fly

local function plan(s, t) K.NextPlan(s, t) s.warn = s.nr >= SHUTS and s.nr - SHUTS + 1 or nil s:Stamp() end
function X.begin(s)
	local n = s.n
	s.size = n <= 2 and 11 or n <= 4 and 13 or n <= 8 and 15 or n <= 12 and 17 or 19
	s.wide = s.size + 2
	s.fire, s.way, s.pos, s.head, s.score, s.hop = {}, {}, {}, {}, {}, {} -- way[Zelle]: Blick beim Hineinfliegen mal zehn plus Blick beim Verlassen, nur für die Anzeige
	-- ein Ring zwei Felder vom Rand, ohne Ecken, Blick nach innen
	local N, w, l = s.size, s.wide, {}
	for x = 4, N - 3 do l[#l + 1] = { 3 * w + x + 1, 3 } end
	for y = 4, N - 3 do l[#l + 1] = { y * w + N - 1, 4 } end
	for x = N - 3, 4, -1 do l[#l + 1] = { (N - 2) * w + x + 1, 1 } end
	for y = N - 3, 4, -1 do l[#l + 1] = { y * w + 4, 2 } end
	local roll, seat = K.Lots(s, "s"), {}
	for i = 1, n do seat[i], s.score[i], s.hop[i] = i, 0, true end
	K.Mix(seat, roll)
	local off = roll(#l)
	for k, i in ipairs(seat) do
		local p = l[(off + math.floor((k - 1) * #l / n)) % #l + 1]
		s.pos[i], s.head[i] = p[1], p[2]
		s.fire[p[1]], s.way[p[1]] = i, p[2] * 10
	end
	plan(s, s.t)
	s:Push("spur", nil, { nr = 1, fire = K.Copy(s.fire), way = K.Copy(s.way) })
end
function K.Copy(t) local o = {} for a, b in pairs(t) do o[a] = b end return o end
-- springen kann man nur einmal je Runde
function X.legal(s, i, code) return code < HOPS or s.hop[i] == true end

function X.resolve(s, t)
	local e = { nr = s.nr, start = K.Copy(s.pos), head = K.Copy(s.head), steps = {}, drown = {}, burnt = {}, plan = {} }
	local turn, hop, before = {}, {}, nil
	for _, i in ipairs(living(s)) do
		local c = s.plan[i] or NONE
		K.Tired(s, i, c == NONE)
		if not s:Legal(i, c) then c = 0 end
		e.plan[i] = c
		turn[i], hop[i] = K.SpurSteps(c)
		if hop[i] > 0 then s.hop[i] = false end
	end
	local function drop(i, list) s.pos[i], s.live[i], s.out[i], s.due[i] = nil, false, "feuer", nil list[#list + 1] = i end
	for k = 1, 3 do
		local a, h = {}, {}
		for i in pairs(s.pos) do a[i], h[i] = turn[i][k], hop[i] == k end
		before = living(s)
		local to, dir, out, was = fly(s, s.pos, s.head, a, h)
		local x = { to = to, head = dir, hop = h, by = out, was = was, fell = {} }
		for i, c in pairs(s.pos) do if s.way[c] then s.way[c] = s.way[c] - s.way[c] % 10 + dir[i] end end
		for i, c in pairs(to) do s.pos[i], s.fire[c], s.way[c] = c, i, dir[i] * 10 end
		for i, d in pairs(dir) do s.head[i] = d end
		for _, i in ipairs(before) do
			if out[i] then
				if out[i] > 0 and out[i] ~= i then s.score[out[i]] = s.score[out[i]] + 1 end
				drop(i, x.fell)
			end
		end
		e.steps[k] = x
		if #living(s) <= 1 then break end
	end
	if #living(s) > 1 and s.warn then
		before = living(s)
		for y = 1, s.size do for x = 1, s.size do
			local c = y * s.wide + x + 1
			if ring(s, c) == s.warn then if not s.fire[c] then s.fire[c] = 0 e.burnt[#e.burnt + 1] = c end end
		end end
		for _, i in ipairs(before) do if ring(s, s.pos[i]) == s.warn then drop(i, e.drown) end end
	end
	local l = living(s)
	if #l > 1 then plan(s, t) else s.due, s.warn = {}, nil end
	e.fire, e.way = K.Copy(s.fire), K.Copy(s.way)
	s:Push("turn", nil, e)
	if #l <= 1 then K.Top(s, #l == 1 and l or before) end
end
function X.text(s, t)
	for i = 1, s.n do t[#t + 1] = s.pos[i] and table.concat({ s.pos[i], s.head[i], s.hop[i] and 1 or 0, s.score[i] }, "-") or "-" end
	for y = 1, s.size do for x = 1, s.size do t[#t + 1] = s.fire[y * s.wide + x + 1] or "" end end
end
function X.gone(s, i) s.pos[i] = nil end

---------------------------------------------------------------- Gobbos zum Üben
-- Wohin führt dieser Plan, wenn mich keiner stört? Liefert die Felder oder nil, wenn es im Feuer endet
local function path(s, i, code)
	local l, hop = K.SpurSteps(code)
	local c, d, cells, mine = s.pos[i], s.head[i], {}, {}
	for k = 1, 3 do
		d = veer(d, l[k])
		c = ahead(s, c, d, hop == k and 2 or 1)
		if not c or s.fire[c] or mine[c] then return nil, cells end
		mine[c] = true cells[k] = c
	end
	return cells
end
K.SpurPath = path
-- Wie viele Felder erreiche ich vor allen anderen? cells: mein Weg in diesem Zug. Zweiter Wert: wie oft mir dabei einer in die Quere kommen kann
-- Felder, die bald verbrennen, zählen wenig
local function worth(s, c) local r = ring(s, c) - (s.warn or math.max(0, s.nr - SHUTS + 2)) return r <= 0 and 0 or r == 1 and 0.4 or 1 end
local function room(s, i, cells, limit)
	local own, now, risk, mine = {}, {}, 0, 0
	local at = {} for k, c in ipairs(cells) do at[c] = k end
	for j, c in pairs(s.pos) do if j ~= i then now[#now + 1] = c own[c] = j end end
	local me = { cells[3] }
	own[cells[3]] = i
	local w = s.wide
	local t = 0
	while (#now > 0 or #me > 0) and mine < limit do
		t = t + 1
		local nxt, more = {}, {}
		for _, c in ipairs(now) do for d = 1, 4 do
			local q = ahead(s, c, d, 1)
			if q and at[q] and t <= at[q] then risk = risk + 1 end
			if q and not own[q] and not s.fire[q] and not at[q] then own[q] = 0 nxt[#nxt + 1] = q end
		end end
		now = nxt
		if t > 3 then
			for _, c in ipairs(me) do for d = 1, 4 do
				local q = ahead(s, c, d, 1)
				if q and not own[q] and not s.fire[q] and not at[q] and ring(s, q) ~= s.warn then own[q] = i more[#more + 1] = q mine = mine + worth(s, q) end
			end end
			me = more
		end
	end
	return mine, risk
end
-- So viele Schritte komme ich danach noch weit, höchstens deep
local function run(s, c, d, used, deep)
	if deep == 0 then return 0 end
	local best = 0
	for a = 0, 2 do
		local e = veer(d, a)
		local q = ahead(s, c, e, 1)
		if q and not s.fire[q] and not used[q] and ring(s, q) ~= s.warn then
			used[q] = true
			local v = 1 + run(s, q, e, used, deep - 1)
			used[q] = nil
			if v > best then best = v if best == deep then return best end end
		end
	end
	return best
end
-- leicht: fliegt irgendwohin, wo Platz ist. hard: sucht den Weg, auf dem ihm am meisten Platz vor den anderen bleibt.
function K.SpurPlan(s, i, hard)
	local best, top, any
	for _, from in ipairs({ 0, HOPS }) do -- gesprungen wird nur, wenn es sonst nicht weitergeht
		if from > 0 and (not s.hop[i] or top and (not hard or top > 6)) then break end
		for c = from, from == 0 and HOPS - 1 or X.codes - 1 do
			local cells = path(s, i, c)
			if cells then
				any = any or c
				local free, risk = room(s, i, cells, hard and 400 or 6)
				local v = hard and free - risk * RISK + math.random() or math.min(free, 4) + math.random() * 6 + (c == 0 and 1 or 0)
				if hard then
					local l, d, used = K.SpurSteps(c), s.head[i], {}
					for k = 1, 3 do d = veer(d, l[k]) used[cells[k]] = true end
					v = v - (6 - run(s, cells[3], d, used, 6)) * 20
				end
				if ring(s, cells[3]) == s.warn then v = v - 200 end
				if from > 0 then v = v - 4 end
				if not top or v > top then best, top = c, v end
			end
		end
	end
	if best then return best end
	-- kein Ausweg: so weit wie möglich
	local far = -1
	for c = 0, s.hop[i] and X.codes - 1 or HOPS - 1 do local _, l = path(s, i, c) if l and #l > far then best, far = c, #l end end
	return best or 0
end
