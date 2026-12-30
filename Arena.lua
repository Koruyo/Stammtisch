-- Stammtisch – Arena: Regeln der Lava-Arena für 2 bis 20 Leute. Alle planen geheim zwei Schritte, dann passiert alles zugleich.
-- Über das Ausscheiden entscheidet nie ein Wurf. Zufällig sind nur Startplätze und Risse, und die Risse sieht jeder einen Zug vorher.
local _, ns = ...
local K = ns.RoundRules
local A = {}
K.MORE.arena = A

ns.GAME_NAME.arena = "Lava-Arena"
ns.MODES.arena = { { id = "n", name = "Zwei Schritte" } }

-- Ein Plan ist eine Zahl: erster Schritt mal zehn plus zweiter. 0 stehen, 1 bis 4 laufen (oben, rechts, unten, links), 5 bis 8 schubsen, 9 festhalten
local HOLD, NONE = 9, 100 -- NONE: nichts geplant
K.HOLD, K.NONE = HOLD, NONE
local DX, DY = { 0, 1, 0, -1 }, { -1, 0, 1, 0 }
local PLAN, SHOW, GRACE, SHUT = 15, 6, 8, 14 -- Sekunden: planen, dazu das Ansehen des letzten Zugs. So lange nach Ablauf und nach dem Aufdecken der anderen warten sie auf einen Stummen
K.PLANTIME = PLAN
-- Zeichen im Chat. Jeder Zug hat andere Zahlen, damit eine verspätete Zeile nicht im nächsten zählt.
local SEAL, SPAN, OPEN, PART, SKIP = 100000, 200000, 500000, 80000, 2100
local CUT = 792 -- im dritten Teil steckt auch der Plan: PART reicht für 101 mal CUT
function K.ArenaSign(max) return max > SEAL and max <= OPEN + 6 * PART end
local living = K.Living
local function sign(x) return x > 0 and 1 or x < 0 and -1 or 0 end

-- Das Feld liegt in einem Rahmen aus Lava. So ist jede Zelle eine Zahl, auch die, in die man fällt.
function K.ArenaXY(s, c) return (c - 1) % s.wide, math.floor((c - 1) / s.wide) end
local XY = K.ArenaXY
local function ring(s, c) local x, y = XY(s, c) local m = (s.size + 1) / 2 return math.max(math.abs(x - m), math.abs(y - m)) end

-- Zufall aus den Zahlen des Servers
local function dice(s, what)
	local h = (ns.DiceSeed(table.concat({ s.id, what, s.nr }, ".")) * 50021 + s.luck) % 2147483646 + 1
	local function step() h = (h * 48271 + math.floor(h / 4099)) % 2147483647 return h end
	for _ = 1, 4 do step() end
	return function(n) return math.floor(step() / 2147483647 * n) + 1 end
end
local function mix(l, roll) for k = #l, 2, -1 do local q = roll(k) l[k], l[q] = l[q], l[k] end return l end
local function stir(s, v) s.luck = (s.luck * 48271 + v) % 2147483647 end

-- Ein Schritt für alle. pos[i]: Zelle, act[i]: was Platz i tut, wide: Breite samt Rahmen, floor: heile Platten.
-- Liefert die neuen Zellen und, wer wen geschubst hat: by[i] = Liste. hit[i]: wen Platz i getroffen hat
local function step(pos, act, floor, wide, n)
	local D = { -wide, 1, wide, -1 }
	local at, new, by, hit, px, py, from = {}, {}, {}, {}, {}, {}, {}
	for i, c in pairs(pos) do at[c], new[i] = i, c end
	for i = 1, n do
		local a = pos[i] and act[i] or 0
		local j = a >= 5 and a <= 8 and at[pos[i] + D[a - 4]]
		if j then
			local d, who, back = a - 4, j, 1
			hit[i] = j
			local root = i
			if act[j] == HOLD then who, back, root = i, -1, j end
			px[who], py[who] = (px[who] or 0) + DX[d] * back, (py[who] or 0) + DY[d] * back
			from[who] = from[who] or {} from[who][#from[who] + 1] = { root, DX[d] * back, DY[d] * back }
		end
	end
	-- Alle Schubser wirken zugleich, und jeder rutscht höchstens eine Platte. Wer auf eine Platte rutscht, die ein anderer erst räumt, wartet auf ihn.
	-- Rutschen zwei auf dieselbe Platte oder genau gegeneinander, bleiben beide stehen. So ist egal, wer welchen Platz hat.
	local on = {} for c, i in pairs(at) do on[c] = i end
	local todo, moved, pushed = {}, {}, {}
	for i in pairs(px) do
		local d = sign(px[i]) + sign(py[i]) * wide
		pushed[i] = true
		if d ~= 0 then todo[i] = d end
	end
	-- Den Punkt bekommt nur, wer in die Richtung geschoben hat, in die es dann ging
	local function pushers(i)
		local l, x, y = {}, sign(px[i]), sign(py[i])
		for _, f in ipairs(from[i]) do if f[2] * x > 0 or f[3] * y > 0 then l[#l + 1] = f[1] end end
		return l
	end
	-- die ganze Reihe vor i. Leer: Da geht nichts. nil: erst muss ein anderer weg
	local function row(i, d)
		local l, c = { i }, new[i] + d
		while floor[c] and on[c] do
			local j = on[c]
			if todo[j] then return end
			if act[j] == HOLD or moved[j] then return {} end
			l[#l + 1] = j c = c + d
		end
		return l
	end
	while next(todo) do
		local ready, who, cell = {}, {}, {}
		for i, d in pairs(todo) do
			local l = row(i, d)
			ready[i] = l
			for _, j in ipairs(l or {}) do who[j] = (who[j] or 0) + 1 local c = new[j] + d if floor[c] then cell[c] = (cell[c] or 0) + 1 end end
		end
		if not next(ready) then break end
		local go = {}
		for i, l in pairs(ready) do
			local ok = #l > 0
			for _, j in ipairs(l) do if who[j] > 1 or (cell[new[j] + todo[i]] or 0) > 1 then ok = false end end
			if ok then go[#go + 1] = i end
		end
		for _, i in ipairs(go) do for _, j in ipairs(ready[i]) do on[new[j]] = nil end end
		for _, i in ipairs(go) do
			local l = pushers(i)
			for _, j in ipairs(ready[i]) do
				new[j] = new[j] + todo[i] on[new[j]] = j moved[j] = true
				by[j] = l
			end
		end
		for i in pairs(ready) do todo[i] = nil end
	end
	for i, c in pairs(new) do if c ~= pos[i] then pushed[i] = true end end
	-- laufen: nur auf freie Platten oder hinter einem her, der selbst weitergeht
	local want, cnt = {}, {}
	for i, c in pairs(new) do local a = act[i] or 0 if a >= 1 and a <= 4 and not pushed[i] then want[i] = c + D[a] cnt[want[i]] = (cnt[want[i]] or 0) + 1 end end
	for i, c in pairs(want) do if cnt[c] > 1 and floor[c] then want[i] = nil end end
	repeat
		local bad = {}
		for i, c in pairs(want) do local j = on[c] if j and floor[c] and (not want[j] or want[j] == new[i]) then bad[#bad + 1] = i end end
		for _, i in ipairs(bad) do want[i] = nil end
	until #bad == 0
	for i, c in pairs(want) do new[i] = c end
	return new, by, hit
end
K.ArenaStep = step

-- Diese Platten versinken nach dem nächsten Zug: die äußersten zuerst, innerhalb eines Rings gelost
local function crack(s)
	local l = {}
	for c in pairs(s.floor) do l[#l + 1] = c end
	table.sort(l) mix(l, dice(s, "r"))
	local by = {} for k, c in ipairs(l) do by[c] = ring(s, c) * 100 - k / 10 end
	table.sort(l, function(a, b) return by[a] > by[b] end)
	s.crack = {}
	for k = 1, math.min(#l, s.size - 2) do s.crack[l[k]] = true end
	s.text = nil s:Stamp() -- im Lauf des Zugs ändert sich manches, verglichen wird der Anfang
end
-- Nach einem Ladebildschirm kommt alles Verpasste auf einmal an. Dann weiß ich nur, wann der Abschnitt frühestens (t) und spätestens (seen) begann.
-- Meine eigene Zeit rechne ich ab dem frühesten, für andere weiter mache ich erst ab dem spätesten Zeitpunkt.
local function stage(s, what, t)
	s.stage, s.seen, s.shut = what, t, nil
	s.least = math.max(s.least or 0, t - (s.lag or 0)) s.t = s.least
end
local function plan(s, t)
	s.nr, s.num, s.seal, s.salt, s.part, s.asks, s.plan, s.due = s.nr + 1, {}, {}, {}, {}, {}, {}, {}
	stage(s, "plan", t)
	for _, i in ipairs(living(s)) do s.due[i] = true end
end
function A.begin(s)
	local n = s.n
	s.size = n <= 5 and 5 or n <= 10 and 6 or 7
	s.wide = s.size + 2
	s.nr, s.luck, s.floor, s.pos, s.score, s.grip, s.idle = 0, s.first, {}, {}, {}, {}, {}
	local N, w = s.size, s.wide
	for y = 1, N do for x = 1, N do s.floor[y * w + x + 1] = true end end
	-- einmal außen herum, alle mit gleichem Abstand
	local edge = {}
	for x = 1, N do edge[#edge + 1] = w + x + 1 end
	for y = 2, N do edge[#edge + 1] = y * w + N + 1 end
	for x = N - 1, 1, -1 do edge[#edge + 1] = N * w + x + 1 end
	for y = N - 1, 2, -1 do edge[#edge + 1] = y * w + 2 end
	local roll, l = dice(s, "s"), {}
	for i = 1, n do l[i] = i s.score[i], s.idle[i] = 0, 0 end
	mix(l, roll)
	local off = roll(#edge)
	for k, i in ipairs(l) do s.pos[i] = edge[(off + math.floor((k - 1) * #edge / n)) % #edge + 1] end
	plan(s, s.t) crack(s)
	s:Push("arena", nil, { nr = 1 })
end

-- Darf Platz i das planen?
function K:Legal(i, code)
	if type(code) ~= "number" or code % 1 ~= 0 or code < 0 or code > 99 then return false end
	local a, b = math.floor(code / 10), code % 10
	return not (a == HOLD and (b == HOLD or self.grip[i]))
end
local function finish(s, l)
	local best, list = -1, {}
	for _, i in ipairs(l) do if s.score[i] > best then best, list = s.score[i], { i } elseif s.score[i] == best then list[#list + 1] = i end end
	table.sort(list)
	s:Win(list)
end
local function resolve(s, t)
	local e = { nr = s.nr, plan = {}, steps = {}, drown = {}, sunk = {}, start = {} }
	local before -- wer vor dem letzten Fallen noch da war
	for i, c in pairs(s.pos) do e.start[i] = c end
	for _, i in ipairs(living(s)) do
		local c = s.plan[i] or NONE
		s.idle[i] = c == NONE and s.idle[i] + 1 or 0
		if not s:Legal(i, c) then c = 0 end
		e.plan[i] = c s.grip[i] = c % 10 == HOLD or nil
	end
	local function drop(i, list) s.pos[i], s.live[i], s.out[i], s.due[i] = nil, false, "lava", nil list[#list + 1] = i end
	for k = 1, 2 do
		local act = {} for i in pairs(s.pos) do act[i] = k == 1 and math.floor(e.plan[i] / 10) or e.plan[i] % 10 end
		before = living(s)
		local new, by, hit = step(s.pos, act, s.floor, s.wide, s.n)
		local x = { act = act, hit = hit, to = new, fell = {}, by = by }
		s.pos = {} for i, c in pairs(new) do s.pos[i] = c end
		for _, i in ipairs(before) do
			if not s.floor[new[i]] then
				local had = {}
				for _, j in ipairs(by[i] or {}) do if j ~= i and not had[j] then had[j] = true s.score[j] = s.score[j] + 1 end end
				drop(i, x.fell)
			end
		end
		e.steps[k] = x
		if #living(s) <= 1 then break end
	end
	if #living(s) > 1 then
		before = living(s)
		for c in pairs(s.crack) do s.floor[c] = nil e.sunk[#e.sunk + 1] = c end
		table.sort(e.sunk)
		for _, i in ipairs(before) do if not s.floor[s.pos[i]] then drop(i, e.drown) end end
	end
	local l = living(s)
	if #l > 1 then plan(s, t) crack(s) else s.due, s.crack = {}, {} end
	s:Push("turn", nil, e)
	if #l <= 1 then finish(s, #l == 1 and l or before) return end
end

-- Beim Üben liegt alles offen: Plan direkt eintragen
function K:Plan(i, code, t, v)
	if self.phase ~= "play" or self.stage ~= "plan" or not self.due[i] or code ~= NONE and not self:Legal(i, code) then return end
	self.plan[i], self.due[i] = code, nil
	stir(self, v or 1)
	self:Push("ready", i)
	if not next(self.due) then resolve(self, t) end
	return true
end

---------------------------------------------------------------- Geheime Pläne
-- 1. plan: Jeder versiegelt seinen Plan mit zwei Zahlen im Chat. Beide folgen aus Plan, geheimem Schlüssel und Stand, die zweite auch aus dem Wurf
-- der ersten. So lässt sich kein zweiter Plan finden, der auch passt. 2. open: Stehen alle, deckt jeder mit drei Zeilen Schlüssel und Plan auf.
-- Steht die letzte, geht es los. Passt der Schlüssel nicht, zählt der Plan nicht.
-- Alles, was zählt, steht im Chat. Den sehen alle gleich und in derselben Reihenfolge, darum kommen auch alle zum selben Ergebnis.
function K:Stamp()
	local s = self
	if s.text then return end
	local t = { s.id, s.nr, s.luck }
	for i = 1, s.n do t[#t + 1] = s.pos[i] and s.pos[i] .. (s.grip[i] and "h" or "") .. s.score[i] or "-" end
	for y = 1, s.size do for x = 1, s.size do local c = y * s.wide + x + 1 t[#t + 1] = s.floor[c] and (s.crack[c] and 2 or 1) or 0 end end
	s.text, s.stamp = table.concat(t, "."), nil
end
local function base(s) s.stamp = s.stamp or ns.Fair.Sha(s.text) return s.stamp end
function K:Num(mark, salt) return tonumber(ns.Fair.Sha(mark .. base(self) .. (salt or "")):sub(1, 8), 16) % SPAN + 1 end
function K:SealSign(num) return SEAL + self.nr % 2 * SPAN + num end
function K:OpenSign(k, q) return OPEN + (self.nr % 2 * 3 + k - 1) * PART + q end
function K:SkipSign(j) return SKIP + self.nr % 2 * 40 + (self.stage == "open" and 20 or 0) + j end
function K.ArenaMark(id, nr, i, parts) return ns.Fair.Mark(table.concat({ id, nr, i, parts[1], parts[2], parts[3] }, ":")) end
-- Schlüssel in drei Teilen, im dritten steckt der Plan
function K.ArenaParts(code)
	local h = ns.Fair.Sha(ns.Fair.Secret())
	local function n(k, max) return tonumber(h:sub(k * 8 - 7, k * 8), 16) % max end
	return { n(1, PART) + 1, n(2, PART) + 1, code * CUT + n(3, CUT) + 1 }
end
local function proves(s, i)
	local m = K.ArenaMark(s.id, s.nr, i, s.part[i])
	return s:Num(m) == s.num[i] and s:Num(m, s.salt[i]) == s.seal[i]
end
-- Sekunden, bis die eigene Zeit zum Planen um ist
function K:PlanLeft(t) return self.stage == "plan" and PLAN + (self.nr == 1 and 3 or SHOW) - (t - self.t) or 0 end
-- So lange darf ein Abschnitt dauern, dann machen die anderen für einen Stummen weiter
local function limit(s) return s.stage == "plan" and PLAN + (s.nr == 1 and 3 or SHOW) + GRACE or SHUT end
function K:SkipIn(t) return limit(self) - (t - math.max(self.seen, self.shut or 0)) end
-- Darf Platz i den Platz j überspringen? Sich selbst immer. Sonst braucht es zwei verschiedene Stimmen, dann ist keine Uhr im Spiel.
-- Ist außer den beiden keiner mehr dabei, entscheidet die Uhr, fünf Sekunden früher, weil sie nicht ganz gleich läuft.
-- Meldet sich kein Zweiter, reicht einer, der es dreimal sagt und lange genug gewartet hat.
local function allowed(s, i, j, t)
	if i == j then return true end
	local l, n, all = s.asks[j] or {}, 0, 0
	s.asks[j] = l l[i] = (l[i] or 0) + 1
	for k = 1, s.n do if k ~= j and not s.gone[k] then all = all + 1 if l[k] then n = n + 1 end end end
	if n >= 2 then return true end
	if all >= 2 then return l[i] >= 3 and t - (s.lag or 0) - s.seen >= limit(s) + 5 end
	if t - s.t < limit(s) - 5 then return false end
	s.least = math.max(s.least, s.t + limit(s) - 5) -- früher kann der nächste Abschnitt nicht begonnen haben
	return true
end

local function reveal(s, t)
	local n, off = 0, {}
	for _, i in ipairs(living(s)) do if s.plan[i] and s.plan[i] ~= NONE then n = n + 1 if not proves(s, i) then off[#off + 1] = i end end end
	-- Passt es bei den meisten nicht, liegt es an mir: Mein Stand ist ein anderer. Bei einem oder zweien glaube ich das nicht.
	if #off >= 2 and #off * 2 > n then s.broken = true return end
	for _, i in ipairs(off) do s.plan[i] = NONE end
	resolve(s, t)
end
local function settled(s, t)
	if next(s.due) or s.broken then return end
	if s.stage == "plan" then
		stage(s, "open", t) s.asks = {}
		for _, i in ipairs(living(s)) do if s.seal[i] then s.due[i] = true end end
		if next(s.due) then return end
	end
	reveal(s, t)
end
-- Eine einzelne Stimme gilt erst nach langem Warten. Wer gerade geladen hat, weiß nicht, wie lange die anderen schon warten.
-- Schickt der Abstimmende aber schon Zeichen aus dem nächsten Abschnitt, hat sie bei ihm gegolten. Dann gilt sie auch hier.
local function follow(s, i, max, t)
	local p, there = s.nr % 2, nil
	local function within(from, n) return max > from and max <= from + n end
	if s.stage == "plan" then there = within(OPEN + p * 3 * PART, 3 * PART) or within(SKIP + p * 40 + 20, 20)
	else there = within(SEAL + (1 - p) * SPAN, SPAN) or within(SKIP + (1 - p) * 40, 20) end
	if not there or s.gone[i] or t - s.t < limit(s) + 5 or not next(s.due) then return end
	for j in pairs(s.due) do if j == i or ((s.asks[j] or {})[i] or 0) < 3 then return end end
	for _, j in ipairs(living(s)) do if s.due[j] then s.plan[j], s.due[j] = NONE, nil end end
	s.least = math.max(s.least, s.t + limit(s) + 5)
	settled(s, t)
end
function A.entry(s, i, v, max, t)
	if s.opt.open or s.broken then return end
	follow(s, i, max, t)
	if s.phase == "over" or s.broken then return end
	if max > SKIP and max <= SKIP + 80 then
		local j = max - s:SkipSign(0)
		if j < 1 or j > s.n or not s.due[j] or s.gone[i] then return end -- auch Ausgeschiedene dürfen, sonst hängt es, wenn die Letzten weg sind
		if not allowed(s, i, j, t) then return end
		s.plan[j], s.due[j] = NONE, nil
		if s.stage == "open" then s.shut = t end
		settled(s, t)
		return true
	end
	if not s.due[i] then return end
	if s.stage == "plan" then
		local q = max - s:SealSign(0)
		if q < 1 or q > SPAN then return end
		if q == s.num[i] then return end -- dieselbe Zeile noch einmal
		stir(s, v)
		if not s.num[i] then s.num[i], s.salt[i] = q, v return true end
		s.seal[i], s.due[i] = q, nil
		s:Push("ready", i)
	else
		local q = max - s:OpenSign(1, 0)
		if q < 1 or q > 3 * PART then return end
		local k = math.ceil(q / PART) q = q - (k - 1) * PART
		local l = s.part[i] or {} s.part[i] = l
		if l[k] or k == 3 and q > NONE * CUT then return end
		l[k] = q
		stir(s, v)
		if not (l[1] and l[2] and l[3]) then return true end
		s.plan[i], s.due[i] = math.floor((l[3] - 1) / CUT), nil
	end
	settled(s, t)
	return true
end
-- Rauswurf: wer zwei Züge lang nichts geplant oder nicht richtig aufgedeckt hat
function A.kick(s, j) return (s.idle[j] or 0) >= 2 end
function A.gone(s, i)
	s.pos[i], s.num[i], s.seal[i], s.part[i], s.plan[i] = nil, nil, nil, nil, nil
	if K.Last(s) or s.phase ~= "play" then return end
	if s.opt.open then if not next(s.due) then resolve(s, s.t) end else settled(s, s.clock or s.t) end
end

---------------------------------------------------------------- Gobbos zum Üben
local function plans(s, i)
	local l = {}
	for c = 0, 99 do if s:Legal(i, c) then l[#l + 1] = c end end
	return l
end
-- läuft nicht von selbst in die Lava und bleibt nicht auf einer glühenden Platte
local function calm(s, i)
	local D, l, d = { -s.wide, 1, s.wide, -1 }, {}, {}
	for _, c in ipairs(plans(s, i)) do
		local p, ok = s.pos[i], true
		for k = 1, 2 do
			local a = k == 1 and math.floor(c / 10) or c % 10
			if a >= 1 and a <= 4 then p = p + D[a] ok = ok and s.floor[p] end
		end
		if ok then d[#d + 1] = c if not s.crack[p] then l[#l + 1] = c end end
	end
	return #l > 0 and l or #d > 0 and d or { 0 }
end
-- hard: probiert jeden eigenen Plan gegen ein paar mögliche Pläne der Nachbarn aus und nimmt den besten.
-- Er sieht dabei nur, was jeder sieht, nie die echten Pläne.
function K.ArenaPlan(s, i, hard)
	local mine = calm(s, i)
	if not hard then return mine[math.random(#mine)] end
	local x, y = XY(s, s.pos[i])
	local near, all = {}, {}
	local many = #living(s) > 10 -- dann weniger weit und weniger oft, sonst ruckelt es
	for j, c in pairs(s.pos) do local a, b = XY(s, c) if math.abs(a - x) + math.abs(b - y) <= (many and 3 or 4) then near[j] = c if j ~= i then all[j] = calm(s, j) end end end
	local tries = {}
	for k = 1, many and 4 or 7 do tries[k] = {} for j, l in pairs(all) do tries[k][j] = l[math.random(#l)] end end
	local best, top
	for _, c in ipairs(mine) do
		local v = math.random() * 0.05
		for _, t in ipairs(tries) do
			local p = near
			for k = 1, 2 do
				local act = {}
				for j in pairs(p) do local q = j == i and c or t[j] act[j] = k == 1 and math.floor(q / 10) or q % 10 end
				local new, by = step(p, act, s.floor, s.wide, s.n)
				p = {}
				for j, z in pairs(new) do
					if s.floor[z] then p[j] = z elseif j ~= i then for _, b in ipairs(by[j] or {}) do if b == i then v = v + 1.2 break end end end
				end
			end
			if not p[i] or s.crack[p[i]] then v = v - 10 else v = v - ring(s, p[i]) * 0.25 end
			for j, z in pairs(p) do if j ~= i and s.crack[z] then v = v + 0.8 end end
		end
		if not top or v > top then best, top = c, v end
	end
	return best
end
