-- Stammtisch – Rallye: Regeln der Gobbo-Rallye für 2 bis 20 Leute. Alle haben dieselben neun Karten und legen zugleich eine verdeckt.
-- Kein Zufall: Es gewinnt, wer am besten einschätzt, was die anderen legen.
local _, ns = ...
local K = ns.RoundRules

ns.GAME_NAME.rallye = "Gobbo-Rallye"
ns.MODES.rallye = { { id = "n", name = "Neun Karten" } }

-- Karten: 1 bis 6 Tempo, 7 Rempler, 8 Ölfass, 9 Turbo. Der Plan im Chat ist die Karte minus eins.
local BUMP, OIL, TURBO, FULL = 7, 8, 9, 511
local GOAL, LAST = 24, 27 -- Ziel, und nach so vielen Zügen ist auf jeden Fall Schluss
local X = { codes = 9, cut = 8000, time = 12, first = 5, show = 5 }
K.Sealed("rallye", X)
K.SHARED.rallye = true
K.GOAL = GOAL
K.CARD = { "Tempo 1", "Tempo 2", "Tempo 3", "Tempo 4", "Tempo 5", "Tempo 6", "Rempler", "Ölfass", "Turbo" }
local NONE = K.NONE
local living, copy = K.Living, K.Copy
-- Kartensatz als Zahl: ein Bit je Karte
local function has(deck, c) return math.floor(deck / 2 ^ (c - 1)) % 2 == 1 end
K.RallyeHas = has
-- so viele Gleiche stoßen zusammen
local function limit(n) return n < 8 and 2 or n < 14 and 3 or 4 end
K.RallyeLimit = limit

function X.begin(s)
	s.pos, s.deck, s.turbo, s.oil = {}, {}, {}, {}
	for i = 1, s.n do s.pos[i], s.deck[i], s.val[i] = 0, FULL, 0 end
	K.NextPlan(s, s.t) s:Stamp()
	s:Push("rallye", nil, { nr = 1 })
end
function X.legal(s, i, code) return has(s.deck[i], code + 1) end

-- Ein Zug für alle: card[i] = Karte oder nil. Rechnet nur und ändert nichts.
-- pos: neue Felder. crash[i]: zusammengestoßen, hit[i]: wen er anrempelt, back[i]: wohin er dabei rutscht, slip[i]: auf diesem Öl ausgerutscht
local function run(pos, turbo, oil, card, n)
	local cnt, live = {}, 0
	for i in pairs(pos) do live = live + 1 local c = card[i] if c and c < BUMP then cnt[c] = (cnt[c] or 0) + 1 end end
	local e = { pos = {}, crash = {}, hit = {}, back = {}, slip = {}, fast = {} }
	local max, from = limit(live), {}
	for i, p in pairs(pos) do from[i] = p end
	for i = 1, n do
		if pos[i] and card[i] == BUMP then
			local near, l
			for j, p in pairs(pos) do if p > pos[i] and (not near or p < near) then near = p end end
			if near then
				l = {}
				for j = 1, n do if pos[j] == near then l[#l + 1] = j from[j] = math.max(0, near - 2) e.back[j] = from[j] end end
				e.hit[i] = l
			end
		end
	end
	for i, p in pairs(from) do
		local c = card[i]
		local d = 0
		if c and c < BUMP then
			if cnt[c] >= max then d, e.crash[i] = 1, true else d = turbo[i] and c * 2 or c e.fast[i] = turbo[i] or nil end
		elseif c and c ~= TURBO then d = 1 end
		local to = p + d
		for q = p + 1, p + d do if oil[q] then to, e.slip[i] = q, q break end end
		e.pos[i] = to
	end
	return e
end
K.RallyeRun = run

function X.resolve(s, t)
	local card, start = {}, copy(s.pos)
	for _, i in ipairs(living(s)) do
		local c = s.plan[i] or NONE
		if c ~= NONE and not s:Legal(i, c) then c = NONE end
		K.Tired(s, i, c == NONE)
		if c ~= NONE then
			card[i] = c + 1
			s.deck[i] = s.deck[i] - 2 ^ c
			if s.deck[i] == 0 then s.deck[i] = FULL end
		end
	end
	local e = run(s.pos, s.turbo, s.oil, card, s.n)
	e.nr, e.start, e.card, e.drop = s.nr, start, card, {}
	for _, q in pairs(e.slip) do s.oil[q] = nil end
	local best = -1
	for i, p in pairs(e.pos) do
		local c = card[i]
		s.pos[i], s.val[i] = p, p
		if c == TURBO then s.turbo[i] = true elseif c and c < BUMP then s.turbo[i] = nil
		elseif c == OIL then s.oil[start[i]] = true e.drop[i] = start[i] end
		if p > best then best = p end
	end
	local over = best >= GOAL or s.nr >= LAST
	if over then s.due = {} else K.NextPlan(s, t) s:Stamp() end
	s:Push("turn", nil, e)
	if over then
		local l = {} for _, i in ipairs(living(s)) do if s.pos[i] == best then l[#l + 1] = i end end
		s:Win(l)
	end
end
function X.text(s, t)
	for i = 1, s.n do t[#t + 1] = s.pos[i] and table.concat({ s.pos[i], s.deck[i], s.turbo[i] and 1 or 0 }, "-") or "-" end
	for q = 0, GOAL do t[#t + 1] = s.oil[q] and 1 or "" end
end
function X.gone(s, i) s.pos[i], s.turbo[i] = nil, nil end

---------------------------------------------------------------- Gobbos zum Üben
local function hand(deck) local l = {} for c = 1, 9 do if has(deck, c) then l[#l + 1] = c end end return l end
-- leicht: irgendeine Karte. hard: spielt jede eigene Karte gegen mögliche Karten der anderen durch. Er weiß nur, was jeder wissen kann: was schon gelegt ist.
function K.RallyePlan(s, i, hard)
	local mine = hand(s.deck[i])
	if not hard then return mine[math.random(#mine)] - 1 end
	local tries, decks = {}, {}
	for j in pairs(s.pos) do decks[j] = hand(s.deck[j]) end
	for k = 1, 24 do tries[k] = {} for j, l in pairs(decks) do
		local c = l[math.random(#l)]
		if s.turbo[j] and math.random(3) > 1 then for q = 6, 1, -1 do if has(s.deck[j], q) then c = q break end end end -- mit Turbo legt man gern die höchste
		tries[k][j] = c
	end end
	local best, top
	for _, c in ipairs(mine) do
		local v = math.random() * 0.1
		for _, t in ipairs(tries) do
			t[i] = c
			local e = run(s.pos, s.turbo, s.oil, t, s.n)
			local lead = 0
			for j, p in pairs(e.pos) do if j ~= i and p > lead then lead = p end end
			local p = e.pos[i]
			v = v + (p - lead * 0.6) / #tries
			if p >= GOAL then v = v + (p > lead and 30 or p == lead and 12 or 0) / #tries elseif lead >= GOAL then v = v - 10 / #tries end
		end
		if c == TURBO then
			local high = 0 for q = 1, 6 do if has(s.deck[i], q) then high = q end end
			v = v + (s.turbo[i] and -3 or high * 0.8) - (s.pos[i] + 6 >= GOAL and 5 or 0)
		elseif c == OIL then
			local behind = 0 for j, p in pairs(s.pos) do if j ~= i and p < s.pos[i] and p >= s.pos[i] - 6 then behind = behind + 1 end end
			v = v + math.min(behind, 3) * 0.9
		end
		if not top or v > top then best, top = c, v end
	end
	return best - 1
end
