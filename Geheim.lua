-- Stammtisch – Geheim: Spiele, in denen alle zugleich geheim planen. Hier steht nur das Verschließen und Aufdecken, die Regeln stehen in
-- Arena.lua, Spur.lua, Rallye.lua und Becher.lua.
-- 1. plan: Jeder versiegelt seinen Plan mit drei Zahlen im Chat (Lava-Arena zwei, damit 1.4 noch mitspielen kann). Alle folgen aus Plan, geheimem
-- Schlüssel und Stand, jede weitere auch aus den Würfen der vorigen. Einen zweiten Plan, der zu allen dreien passt, findet in der Zeit auch ein
-- schneller Rechner nicht. Bei zweien wäre das mit einem Programm außerhalb des Spiels denkbar. 2. open: Stehen alle, deckt jeder mit drei Zeilen Schlüssel und Plan auf.
-- Steht die letzte, geht es los. Passt der Schlüssel nicht, zählt der Plan nicht.
-- Alles, was zählt, steht im Chat. Den sehen alle gleich und in derselben Reihenfolge, darum kommen auch alle zum selben Ergebnis.
local _, ns = ...
local K = ns.RoundRules
local NONE = 1000 -- nichts geplant
K.NONE = NONE
local GRACE, SHUT = 8, 14 -- so viele Sekunden nach Ablauf und nach dem Aufdecken der anderen warten sie auf einen Stummen
-- Zeichen im Chat. Jeder Zug hat andere Zahlen, damit eine verspätete Zeile nicht im nächsten zählt.
local SEAL, SPAN, OPEN, PART, SKIP = 100000, 200000, 500000, 80000, 2100
local living = K.Living

-- [Spiel] = X. X.codes: Pläne sind die Zahlen 0 bis codes - 1. X.cut: So viele Schlüssel je Plan passen in den dritten Teil.
-- X.seals: wie viele Siegelzeilen, ohne Angabe drei.
-- X.time, X.first, X.show: Sekunden zum Planen, dazu im ersten Zug und danach zum Ansehen des letzten.
-- X.begin(s), X.text(s, t): Stand als Liste, X.legal(s, i, code), X.resolve(s, t): Zug ausrechnen, X.gone(s, i)
-- Wer nach dem Verschließen noch etwas anderes macht (Lügenbecher): X.sealed(s, t), X.line(s, i, v, max, t), X.skip(s, j, t), X.span: Sekunden dafür, X.later(s, i, max, within), X.left(s, t), X.sign(max)
K.SEALED = {}
local function rules(s) return K.SEALED[s.game] end

-- Zufall aus den Zahlen des Servers
function K.Lots(s, what)
	local h = (ns.DiceSeed(table.concat({ s.id, what, s.nr }, ".")) * 50021 + s.luck) % 2147483646 + 1
	local function step() h = (h * 48271 + math.floor(h / 4099)) % 2147483647 return h end
	for _ = 1, 4 do step() end
	return function(n) return math.floor(step() / 2147483647 * n) + 1 end
end
function K.Mix(l, roll) for k = #l, 2, -1 do local q = roll(k) l[k], l[q] = l[q], l[k] end return l end
local function stir(s, v) s.luck = (s.luck * 48271 + v) % 2147483647 end
K.Stir = stir

-- Nach einem Ladebildschirm kommt alles Verpasste auf einmal an. Dann weiß ich nur, wann der Abschnitt frühestens (t) und spätestens (seen) begann.
-- Meine eigene Zeit rechne ich ab dem frühesten, für andere weiter mache ich erst ab dem spätesten Zeitpunkt.
local function stage(s, what, t)
	s.stage, s.seen, s.shut, s.asks = what, t, nil, {}
	s.least = math.max(s.least or 0, t - (s.lag or 0)) s.t = s.least
end
K.Stage = stage
function K.NextPlan(s, t)
	s.nr, s.num, s.seal, s.salt, s.part, s.plan, s.due, s.text = s.nr + 1, {}, {}, {}, {}, {}, {}, nil
	stage(s, "plan", t)
	for _, i in ipairs(living(s)) do s.due[i] = true end
end
-- Im Lauf des Zugs ändert sich manches, verglichen wird der Anfang
function K:Stamp()
	if self.text then return end
	local t = { self.id, self.nr, self.luck }
	rules(self).text(self, t)
	self.text, self.stamp = table.concat(t, "."), nil
end
local function base(s) s.stamp = s.stamp or ns.Fair.Sha(s.text) return s.stamp end

-- Darf Platz i das planen?
function K:Legal(i, code)
	local X = rules(self)
	if type(code) ~= "number" or code % 1 ~= 0 or code < 0 or code >= X.codes then return false end
	return not X.legal or X.legal(self, i, code)
end
-- Unter denen in l gewinnt, wer die meisten Punkte hat, bei gleich vielen teilen sie
function K.Top(s, l)
	local best, list = -1, {}
	for _, i in ipairs(l) do if s.score[i] > best then best, list = s.score[i], { i } elseif s.score[i] == best then list[#list + 1] = i end end
	table.sort(list)
	s:Win(list)
end
function K.Tired(s, i, asleep) s.idle[i] = asleep and s.idle[i] + 1 or 0 end

-- Beim Üben liegt alles offen: Plan direkt eintragen
function K:Plan(i, code, t, v)
	if self.phase ~= "play" or self.stage ~= "plan" or not self.due[i] or code ~= NONE and not self:Legal(i, code) then return end
	self.plan[i], self.due[i] = code, nil
	stir(self, v or 1)
	self:Push("ready", i)
	if not next(self.due) then local X = rules(self) if X.sealed then X.sealed(self, t) else X.resolve(self, t) end end
	return true
end

---------------------------------------------------------------- Zeichen
-- k-te Siegelzahl von Platz i. s.num[i]: seine bisherigen, s.salt[i]: was der Server dazu gewürfelt hat
function K:Num(i, mark, k)
	local salt = table.concat(self.salt[i] or {}, ":", 1, k - 1)
	return tonumber(ns.Fair.Sha(mark .. base(self) .. salt):sub(1, 8), 16) % SPAN + 1
end
-- die nächste, die noch fehlt
function K:NextNum(i, mark) return self:Num(i, mark, #(self.num[i] or {}) + 1) end
function K:SealSign(num) return SEAL + self.nr % 2 * SPAN + num end
function K:OpenSign(k, q) return OPEN + (self.nr % 2 * 3 + k - 1) * PART + q end
-- plan, dann in der Mitte (nur Lügenbecher, höchstens acht), dann open
function K:SkipSign(j) return SKIP + self.nr % 2 * 40 + (self.stage == "open" and 20 or self.stage ~= "plan" and 10 or 0) + j end
function K.SealMark(id, nr, i, parts) return ns.Fair.Mark(table.concat({ id, nr, i, parts[1], parts[2], parts[3] }, ":")) end
-- Schlüssel in drei Teilen, im dritten steckt der Plan
function K.SealParts(game, code)
	local X = K.SEALED[game]
	local h = ns.Fair.Sha(ns.Fair.Secret())
	local function n(k, max) return tonumber(h:sub(k * 8 - 7, k * 8), 16) % max end
	return { n(1, PART) + 1, n(2, PART) + 1, code * X.cut + n(3, X.cut) + 1 }
end
function K.SealRange(game, max)
	local X = K.SEALED[game]
	return X ~= nil and (max > SEAL and max <= OPEN + 6 * PART or X.sign ~= nil and X.sign(max))
end
local function proves(s, i)
	if s.opt.open then return true end
	local m = K.SealMark(s.id, s.nr, i, s.part[i])
	for k, q in ipairs(s.num[i]) do if s:Num(i, m, k) ~= q then return false end end
	return true
end

---------------------------------------------------------------- Uhr und Stimmen
-- So lange hat jeder selbst Zeit
local function span(s) local X = rules(s) return s.stage ~= "plan" and X.span or X.time + (s.nr == 1 and X.first or X.show) end
function K:PlanTime() return self.stage ~= "plan" and rules(self).span or rules(self).time end
-- Sekunden, bis die eigene Zeit um ist. Wer gerade geladen hat, bekommt noch zehn: Die anderen warten auch länger.
local BACK = 10
function K:PlanLeft(t) return self.stage ~= "open" and math.max(span(self) - (t - self.t), math.min(span(self), BACK) - (t - self.seen)) or 0 end
-- So lange darf ein Abschnitt dauern, dann machen die anderen für einen Stummen weiter
local function limit(s) return (s.stage ~= "open" and span(s) + GRACE or SHUT) + (s.opt.one and 6 or 0) end -- über die Gilde brauchen Zeilen länger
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
	if s.opt.one then return t - s.t >= limit(s) - 5 end -- Gilde: Alle lesen dieselbe Uhr aus der Liste, eine Stimme reicht
	if all >= 2 then return l[i] >= 3 and t - (s.lag or 0) - s.seen >= limit(s) + 5 end
	if t - s.t < limit(s) - 5 then return false end
	s.least = math.max(s.least, s.t + limit(s) - 5) -- früher kann der nächste Abschnitt nicht begonnen haben
	return true
end

---------------------------------------------------------------- Ablauf
local function reveal(s, t)
	local n, off = 0, {}
	for _, i in ipairs(living(s)) do if s.plan[i] and s.plan[i] ~= NONE then n = n + 1 if not proves(s, i) then off[#off + 1] = i end end end
	-- Passt es bei den meisten nicht, liegt es an mir: Mein Stand ist ein anderer. Bei einem oder zweien glaube ich das nicht.
	if #off >= 2 and #off * 2 > n then s.broken = true return end
	for _, i in ipairs(off) do s.plan[i] = NONE end
	rules(s).resolve(s, t)
end
-- Alle, die etwas verschlossen haben, decken auf
function K.OpenAll(s, t)
	stage(s, "open", t)
	for _, i in ipairs(living(s)) do if s.seal[i] then s.due[i] = true end end
	if not next(s.due) then reveal(s, t) end
end
local function settled(s, t)
	if next(s.due) or s.broken then return end
	local X = rules(s)
	if s.stage == "open" then reveal(s, t) elseif s.stage ~= "plan" then X.left(s, t) elseif X.sealed then X.sealed(s, t) else K.OpenAll(s, t) end
end
local function pass(s, j, t)
	if s.stage ~= "plan" and s.stage ~= "open" then rules(s).skip(s, j, t) return end
	s.plan[j], s.due[j] = NONE, nil
	if s.stage == "open" then s.shut = t end
	settled(s, t)
end
-- Steht dieses Zeichen für einen späteren Abschnitt als den, in dem ich bin?
local function later(s, i, max)
	local p = s.nr % 2
	local function within(from, n) return max > from and max <= from + n end
	local X = rules(s)
	if X.later then return X.later(s, i, max, within) end
	if s.stage == "plan" then return within(OPEN + p * 3 * PART, 3 * PART) or within(SKIP + p * 40 + 20, 20) end
	return within(SEAL + (1 - p) * SPAN, SPAN) or within(SKIP + (1 - p) * 40, 20)
end
K.SEALS = { SEAL = SEAL, SPAN = SPAN, OPEN = OPEN, PART = PART, SKIP = SKIP }
-- Eine einzelne Stimme gilt erst nach langem Warten. Wer gerade geladen hat, weiß nicht, wie lange die anderen schon warten.
-- Schickt der Abstimmende aber schon Zeichen aus dem nächsten Abschnitt, hat sie bei ihm gegolten. Dann gilt sie auch hier.
local function follow(s, i, max, t)
	if s.gone[i] or t - s.t < limit(s) + 5 or not next(s.due) or not later(s, i, max) then return end
	for j in pairs(s.due) do if j == i or ((s.asks[j] or {})[i] or 0) < 3 then return end end
	s.least = math.max(s.least, s.t + limit(s) + 5)
	if s.stage ~= "plan" and s.stage ~= "open" then rules(s).skip(s, next(s.due), t) return end
	for _, j in ipairs(living(s)) do if s.due[j] then s.plan[j], s.due[j] = NONE, nil end end
	settled(s, t)
end
local function entry(s, i, v, max, t)
	if s.opt.open or s.broken then return end
	follow(s, i, max, t)
	if s.phase == "over" or s.broken then return end
	if max > SKIP and max <= SKIP + 80 then
		local j = max - s:SkipSign(0)
		if j < 1 or j > s.n or not s.due[j] or s.gone[i] then return end -- auch Ausgeschiedene dürfen, sonst hängt es, wenn die Letzten weg sind
		if not allowed(s, i, j, t) then return end
		pass(s, j, t)
		return true
	end
	if not s.due[i] then return end
	if s.stage == "plan" then
		local q = max - s:SealSign(0)
		if q < 1 or q > SPAN then return end
		local l, z = s.num[i] or {}, s.salt[i] or {}
		for _, old in ipairs(l) do if q == old then return end end -- dieselbe Zeile noch einmal
		stir(s, v)
		s.num[i], s.salt[i] = l, z
		l[#l + 1], z[#z + 1] = q, v
		if #l < (s.opt.one and 1 or rules(s).seals or 3) then return true end -- Gilde: nur zum Spaß, dafür geht es schneller
		s.seal[i], s.due[i] = true, nil
		s:Push("ready", i)
	elseif s.stage == "open" then
		local X = rules(s)
		local q = max - s:OpenSign(1, 0)
		if q < 1 or q > 3 * PART then return end
		local k = math.ceil(q / PART) q = q - (k - 1) * PART
		local l = s.part[i] or {} s.part[i] = l
		if l[k] or k == 3 and q > X.codes * X.cut then return end
		l[k] = q
		stir(s, v)
		if not (l[1] and l[2] and l[3]) then return true end
		s.plan[i], s.due[i] = math.floor((l[3] - 1) / X.cut), nil
	else return rules(s).line(s, i, v, max, t) end
	settled(s, t)
	return true
end
function K.Sealed(game, X)
	K.SEALED[game] = X
	K.MORE[game] = {
		begin = function(s) s.idle = {} for i = 1, s.n do s.idle[i] = 0 end s.nr, s.luck = 0, s.first X.begin(s) end,
		entry = entry,
		-- Rauswurf: wer zwei Züge lang nichts geplant oder nicht richtig aufgedeckt hat
		kick = function(s, j) return (s.idle[j] or 0) >= 2 end,
		gone = function(s, i)
			X.gone(s, i)
			s.num[i], s.salt[i], s.seal[i], s.part[i], s.plan[i] = nil, nil, nil, nil, nil
			if K.Last(s) or s.phase ~= "play" then return end
			local t = s.opt.open and s.t or s.clock or s.t
			if X.left and s.stage ~= "plan" then X.left(s, t) return end
			if not s.opt.open then settled(s, t) elseif not next(s.due) then if X.sealed then X.sealed(s, t) else X.resolve(s, t) end end
		end,
	}
end
