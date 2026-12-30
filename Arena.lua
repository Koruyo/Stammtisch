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
local SEAL, SPAN, OPEN, SKIP = 100000, 200000, 9100, 2100
K.SEALED = SEAL
function K.ArenaSign(max) return max >= OPEN and max <= OPEN + 210 or max > SEAL and max <= SEAL + 4 * SPAN + 1 end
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
	local at, new, by, hit, px, py = {}, {}, {}, {}, {}, {}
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
			by[who] = by[who] or {} by[who][#by[who] + 1] = root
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
			for _, j in ipairs(ready[i]) do
				new[j] = new[j] + todo[i] on[new[j]] = j moved[j] = true
				if j ~= i then by[j] = by[j] or {} for _, k in ipairs(by[i]) do by[j][#by[j] + 1] = k end end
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
local function plan(s, t)
	s.nr, s.stage, s.t, s.num, s.seal, s.salt, s.asks, s.plan, s.due = s.nr + 1, "plan", t, {}, {}, {}, {}, {}, {}
	for _, i in ipairs(living(s)) do s.due[i] = true end
end
function A.begin(s)
	local n = s.n
	s.size = n <= 5 and 5 or n <= 10 and 6 or 7
	s.wide = s.size + 2
	s.nr, s.luck, s.floor, s.pos, s.score, s.grip, s.idle, s.keys, s.early, s.signs, s.later = 0, s.first, {}, {}, {}, {}, {}, {}, {}, {}, {}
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
-- der ersten. So lässt sich kein zweiter Plan finden, der auch passt. 2. open: Stehen alle, deckt jeder seinen Plan im Chat auf und schickt
-- den Schlüssel an die Gruppe. 3. check: Haben alle jeden Schlüssel, geht es los.
-- Es zählt, was im Chat steht, das sehen alle gleich. Ein Schlüssel passt oder er zählt nicht, darum darf ihn jeder weitergeben.
function K:Stamp()
	local s = self
	if s.text then return end
	local t = { s.id, s.nr, s.luck }
	for i = 1, s.n do t[#t + 1] = s.pos[i] and s.pos[i] .. (s.grip[i] and "h" or "") .. s.score[i] or "-" end
	for y = 1, s.size do for x = 1, s.size do local c = y * s.wide + x + 1 t[#t + 1] = s.floor[c] and (s.crack[c] and 2 or 1) or 0 end end
	s.text, s.stamp = table.concat(t, "."), nil
end
local function base(s) s.stamp = s.stamp or ns.Fair.Sha(s.text) return s.stamp end
function K:Print() return base(self):sub(1, 8) end -- Kurzzeichen meines Stands
function K:Num(mark, salt) return tonumber(ns.Fair.Sha(mark .. base(self) .. (salt or "")):sub(1, 8), 16) % SPAN + 1 end
function K:SealSign(num) return SEAL + self.nr % 4 * SPAN + num end
function K:OpenSign(code) return OPEN + self.nr % 2 * 110 + code end
function K:SkipSign(j) return SKIP + self.nr % 2 * 40 + (self.stage == "open" and 20 or 0) + j end
function K.ArenaMark(id, nr, i, code, key) return ns.Fair.Mark(table.concat({ id, nr, i, code, key }, ":")) end
local function slot(l, nr) l[nr] = l[nr] or {} return l[nr] end
local function proves(s, i, k)
	local c = s.plan[i]
	if not c or c == NONE or not s.seal[i] then return false end
	local m = K.ArenaMark(s.id, s.nr, i, c, k)
	return s:Num(m) == s.num[i] and s:Num(m, s.salt[i]) == s.seal[i]
end
-- Schlüssel von Platz i für Zug nr. own: kam von ihm selbst, dann hebe ich ihn auf, bis sein Plan im Chat steht. sign: sein Stand
function K:Proof(nr, i, k, own, sign)
	if type(nr) ~= "number" or nr % 1 ~= 0 or nr < self.nr or nr > self.nr + 9 then return end
	if own then slot(self.early, nr)[i], slot(self.signs, nr)[i] = k, sign end
	if nr == self.nr and not slot(self.keys, nr)[i] and proves(self, i, k) then self.keys[nr][i] = k return true end
end
local function key(s, i)
	local l, w = slot(s.keys, s.nr), slot(s.early, s.nr)
	if not l[i] and w[i] and s.stage == "check" then if proves(s, i, w[i]) then l[i] = w[i] end w[i] = nil end
	return l[i]
end
-- Von wem fehlt mir noch der Schlüssel?
function K:Missing()
	local l = {}
	if self.phase ~= "play" or self.stage ~= "check" then return l end
	for _, i in ipairs(living(self)) do if self.seal[i] and self.plan[i] ~= NONE and not key(self, i) then l[#l + 1] = i end end
	return l
end
-- Sekunden, bis die eigene Zeit zum Planen um ist
function K:PlanLeft(t) return self.stage == "plan" and PLAN + (self.nr == 1 and 3 or SHOW) - (t - self.t) or 0 end
-- Sekunden, bis die anderen für einen Stummen weitermachen. Die Uhren laufen nicht ganz gleich, darum gilt es schon fünf Sekunden früher
function K:SkipIn(t) if self.stage == "plan" then return GRACE + self:PlanLeft(t) end return SHUT - (t - math.max(self.t, self.shut or 0)) end
local function silent(s, t, more) return (s.stage == "plan" and GRACE + s:PlanLeft(t) or SHUT - (t - s.t)) + more <= 5 end
-- Stimmen gegen Platz j. Gezählt wird, was im Chat steht, darum kommen alle auf dasselbe. Liefert Stimmen und wie viele es höchstens sein können
local function vote(s, what, i, j)
	local l, n, all = s.asks[what .. j] or {}, 0, 0
	s.asks[what .. j] = l l[i] = true
	for k = 1, s.n do if k ~= j and not s.gone[k] then all = all + 1 if l[k] then n = n + 1 end end end
	return n, all
end

-- Alles beisammen? Dann auflösen. me: mein Platz. Liefert true, wenn es weitergeht
function K:Check(me, t)
	if self.phase ~= "play" or self.stage ~= "check" or self.broken then return end
	local n, off, sign = 0, 0, slot(self.signs, self.nr)
	for _, i in ipairs(living(self)) do
		if i ~= me and self.seal[i] and self.plan[i] ~= NONE then n = n + 1 if sign[i] and sign[i] ~= self:Print() then off = off + 1 end end
	end
	if off >= 2 and off * 2 > n then self.broken = true return end -- Die meisten sehen einen anderen Stand als ich. Einem allein glaube ich das nicht.
	if #self:Missing() > 0 then return end
	resolve(self, self.t)
	local l = self.later self.later = {}
	for _, e in ipairs(l) do self:Entry(unpack(e, 1, 5)) end
	return true
end
local function opened(s, t) s.stage, s.t, s.due = "open", t, {} for _, i in ipairs(living(s)) do if s.seal[i] then s.due[i] = true end end
	if not next(s.due) then s.stage = "check" end
end
local function settled(s, t) if next(s.due) then return end if s.stage == "plan" then opened(s, t) elseif s.stage == "open" then s.stage, s.t = "check", t end end
function A.entry(s, i, v, max, t)
	if s.opt.open then return end
	if max > SKIP and max <= SKIP + 80 then
		local j = max - s:SkipSign(0)
		if j < 1 or j > s.n or not s.due[j] or s.gone[i] then return end -- auch Ausgeschiedene dürfen, sonst hängt es, wenn die Letzten weg sind
		if i ~= j then -- zu zweit entscheidet die Uhr, sonst braucht es zwei Stimmen. Findet sich keine zweite, reicht nach langem Warten eine.
			local n, all = vote(s, s.stage, i, j)
			if n < 2 and not silent(s, t, all < 2 and 0 or 12) then return end
		end
		s.plan[j], s.due[j], s.shut = NONE, nil, t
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
	elseif s.stage == "open" then
		local c = max - s:OpenSign(0)
		if c < 0 or c > NONE then return end
		s.plan[i], s.due[i] = c, nil
		stir(s, v)
	else return end
	settled(s, t)
	return true
end
-- Fehlt mir noch ein Nachweis, sind andere vielleicht schon weiter: Was jetzt im Chat steht, kommt danach dran.
-- Nur wenn er gar nicht mehr kommt, zählt, dass sein Besitzer gegangen ist oder rausgeworfen wurde.
local function stuck(s, j, t) if s.stage ~= "check" or t - s.t < 12 then return false end for _, i in ipairs(s:Missing()) do if i == j then return true end end return false end
function A.hold(s, i, v, max, t, late)
	if s.stage ~= "check" or s.broken then return false end
	if max == K.LEAVE and stuck(s, i, t) or max > K.LEAVE and max <= K.LEAVE + s.n and stuck(s, max - K.LEAVE, t) then return false end
	s.later[#s.later + 1] = { i, v, max, t, late }
	return true
end
-- Rauswurf: wer zwei Züge lang nichts geplant hat oder seinen Nachweis schuldig bleibt
-- Bei allen gilt dasselbe: Die meisten müssen es sagen. Sind zu viele nicht mehr da, reicht nach langem Warten einer.
function A.kick(s, j, t, i)
	if (s.idle[j] or 0) >= 2 then return true end
	local n, all = vote(s, "kick", i, j)
	return n >= 2 and n * 2 > all or stuck(s, j, t) and (all < 2 or t - s.t > 40)
end
function A.gone(s, i)
	s.pos[i], s.num[i], s.seal[i], s.plan[i] = nil, nil, nil, nil
	if K.Last(s) or s.phase ~= "play" then return end
	if s.opt.open then if not next(s.due) then resolve(s, s.t) end else settled(s, s.t) end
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
