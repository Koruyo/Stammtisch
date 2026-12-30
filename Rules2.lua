-- Stammtisch – Rules2: Schiffe versenken, Kniffel, Welpen-Flug
local _, ns = ...
local R = ns.Rules

local function seedOf(id)
	local s = 7
	for i = 1, #id do s = (s * 31 + id:byte(i)) % 2147483647 end
	return s
end
local function rnd(seed, a, b, c)
	local x = (seed + a * 7919 + b * 104729 + c * 1299709) % 2147483646 + 1
	for _ = 1, 3 do x = (x * 16807) % 2147483647 end
	return math.floor(x / 1000)
end
ns.Rnd = rnd

---------------------------------------------------------------- Schiffe versenken (8 x 8)
-- Zuerst legt jeder seine Flotte fest (zwei Züge), danach wird geschossen.
local SHIPS = { 4, 3, 3, 2, 2 }
ns.SHIPS = SHIPS
local function shipCells(pos, dir, len)
	local r, c, t = math.floor((pos - 1) / 8), (pos - 1) % 8, {}
	for k = 0, len - 1 do
		local y, x = r + (dir == "v" and k or 0), c + (dir == "h" and k or 0)
		if y > 7 or x > 7 then return end
		t[#t + 1] = y * 8 + x + 1
	end
	return t
end
local function fleet(list)
	local g = { cells = {}, ships = {}, list = list }
	for k, len in ipairs(SHIPS) do
		local s = list[k]
		local cells = s and shipCells(s[1], s[2], len)
		if not cells then return end
		for _, i in ipairs(cells) do
			if g.cells[i] then return end
			g.cells[i] = k
		end
		g.ships[k] = { cells = cells, left = len }
	end
	return g
end
ns.CheckFleet = fleet
ns.ShipCells = shipCells
function ns.RandomFleet()
	while true do
		local list, used, fine = {}, {}, true
		for k, len in ipairs(SHIPS) do
			local put
			for _ = 1, 60 do
				local p, d = math.random(64), math.random(2) == 1 and "h" or "v"
				local cells = shipCells(p, d, len)
				local free = cells ~= nil
				for _, i in ipairs(cells or {}) do if used[i] then free = false end end
				if free then
					put = { p, d }
					-- rundherum ein Feld Abstand
					for _, i in ipairs(cells) do
						local r, c = math.floor((i - 1) / 8), (i - 1) % 8
						for y = math.max(0, r - 1), math.min(7, r + 1) do for x = math.max(0, c - 1), math.min(7, c + 1) do used[y * 8 + x + 1] = true end end
					end
					break
				end
			end
			if not put then fine = false break end
			list[k] = put
		end
		if fine then return list end
	end
end
-- leicht verschlüsselt, damit niemand die Flotte nebenbei mitliest
function ns.FleetMove(m, list)
	local s = seedOf(m.id)
	local t = {}
	for k, v in ipairs(list) do t[k] = string.format("%02d%s", (v[1] - 1 + rnd(s, k, 1, 1)) % 64, v[2]) end
	return "L" .. table.concat(t)
end
local function readFleet(m, mv)
	if type(mv) ~= "string" or not mv:find("^L[%dhv]+$") or #mv ~= 16 then return end
	local s, list = seedOf(m.id), {}
	for k = 1, 5 do
		local p, d = mv:sub(k * 3 - 1, k * 3), mv:sub(k * 3 + 1, k * 3 + 1)
		p = tonumber(p)
		if not p or p > 63 or (d ~= "h" and d ~= "v") then return end
		list[k] = { (p - rnd(s, k, 1, 1)) % 64 + 1, d }
	end
	return fleet(list)
end
R.schiff = {
	init = function(m) m.fleet, m.shots, m.hits = {}, { {}, {} }, { 0, 0 } end,
	check = function(m, who, mv)
		if not m.fleet[who] then return readFleet(m, mv) ~= nil end
		local i = tonumber(mv)
		return i and i % 1 == 0 and i >= 1 and i <= 64 and not m.shots[who][i]
	end,
	apply = function(m, who, mv)
		if not m.fleet[who] then
			m.fleet[who] = readFleet(m, mv)
			return { placed = true, time = 0.1 }
		end
		local i, foe = tonumber(mv), m.fleet[3 - who]
		local k = foe.cells[i]
		local info = { cell = i, hit = k ~= nil, time = 0.75 }
		m.shots[who][i] = k and 2 or 1
		if k then
			m.hits[who] = m.hits[who] + 1
			foe.ships[k].left = foe.ships[k].left - 1
			if foe.ships[k].left == 0 then
				info.sunk = foe.ships[k].cells
				for _, c in ipairs(info.sunk) do m.shots[who][c] = 3 end
			end
			if m.hits[who] >= 14 then return info, 1 end
			info.again = m.mode == "t"
		end
		return info
	end,
	bot = function(m)
		if not m.fleet[2] then return ns.FleetMove(m, ns.RandomFleet()) end
		local s = m.shots[2]
		local soft = m.level == "e"
		if soft and math.random() < 0.3 then -- schießt auch mal einfach irgendwohin
			local l = {}
			for i = 1, 64 do if not s[i] then l[#l + 1] = i end end
			return l[math.random(#l)]
		end
		local function free(r, c) return r >= 0 and r < 8 and c >= 0 and c < 8 and not s[r * 8 + c + 1] and r * 8 + c + 1 end
		local function hit(r, c) return r >= 0 and r < 8 and c >= 0 and c < 8 and s[r * 8 + c + 1] == 2 end
		local line, near = {}, {}
		for i = 1, 64 do
			if s[i] == 2 then
				local r, c = math.floor((i - 1) / 8), (i - 1) % 8
				for _, d in ipairs({ { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }) do
					local f = free(r + d[1], c + d[2])
					if f then
						near[#near + 1] = f
						if hit(r - d[1], c - d[2]) then line[#line + 1] = f end
					end
				end
			end
		end
		if #line > 0 then return line[math.random(#line)] end
		if #near > 0 and math.random() < (soft and 0.7 or 0.92) then return near[math.random(#near)] end
		local pick = {}
		for i = 1, 64 do
			local r, c = math.floor((i - 1) / 8), (i - 1) % 8
			if not s[i] and (soft or (r + c) % 2 == 0) then
				-- neben versenkten Schiffen lohnt es sich selten
				local bad = false
				for y = r - 1, r + 1 do for x = c - 1, c + 1 do if y >= 0 and y < 8 and x >= 0 and x < 8 and s[y * 8 + x + 1] == 3 then bad = true end end end
				if not bad or soft then pick[#pick + 1] = i end
			end
		end
		if #pick == 0 then for i = 1, 64 do if not s[i] then pick[#pick + 1] = i end end end
		return pick[math.random(#pick)]
	end,
}

---------------------------------------------------------------- Kniffel
-- Alle Würfe stehen durch die Partie fest, deshalb sehen beide Seiten dasselbe.
-- Zug: Feld.Behalten.Behalten, zum Beispiel 7.11001.11101 (1 = Würfel bleibt liegen)
ns.CATS = { "Einser", "Zweier", "Dreier", "Vierer", "Fünfer", "Sechser", "Dreierpasch", "Viererpasch", "Full House", "Kleine Straße", "Große Straße", "Kniffel", "Chance" }
function ns.Dice(m, n, holds)
	local d = {}
	for i = 1, 5 do d[i] = rnd(m.seed, n, 1, i) % 6 + 1 end
	for k, h in ipairs(holds) do
		for i = 1, 5 do if h:sub(i, i) ~= "1" then d[i] = rnd(m.seed, n, k + 1, i) % 6 + 1 end end
	end
	return d
end
function ns.DicePoints(d, cat)
	local n, sum, top, pair = { 0, 0, 0, 0, 0, 0 }, 0, 0, false
	for _, v in ipairs(d) do n[v] = n[v] + 1 sum = sum + v end
	for v = 1, 6 do top = math.max(top, n[v]) if n[v] == 2 then pair = true end end
	local run, best = 0, 0
	for v = 1, 6 do run = n[v] > 0 and run + 1 or 0 best = math.max(best, run) end
	if cat <= 6 then return n[cat] * cat end
	if cat == 7 then return top >= 3 and sum or 0 end
	if cat == 8 then return top >= 4 and sum or 0 end
	if cat == 9 then return (top == 3 and pair or top == 5) and 25 or 0 end
	if cat == 10 then return best >= 4 and 30 or 0 end
	if cat == 11 then return best >= 5 and 40 or 0 end
	if cat == 12 then return top == 5 and 50 or 0 end
	return sum
end
ns.DiceSeed = seedOf
local function diceMove(mv)
	local cat, rest = tostring(mv):match("^(%d+)(.*)$")
	cat = tonumber(cat)
	local holds = {}
	if not cat or not rest:find("^[%.01]*$") then return end
	for h in rest:gmatch("%.([01]+)") do if #h ~= 5 then return end holds[#holds + 1] = h end
	if #holds > 2 or #rest ~= #holds * 6 then return end
	return cat, holds
end
ns.DiceMove = diceMove
R.kniffel = {
	init = function(m)
		m.seed, m.card, m.score, m.upper = seedOf(m.rnd), { {}, {} }, { 0, 0 }, { 0, 0 }
		m.rounds = m.mode == "k" and 7 or 13
	end,
	check = function(m, who, mv)
		local cat = diceMove(mv)
		return cat and cat >= 1 and cat <= 13 and m.card[who][cat] == nil
	end,
	apply = function(m, who, mv)
		local cat, holds = diceMove(mv)
		local d = ns.Dice(m, m.moves, holds)
		local p = ns.DicePoints(d, cat)
		m.card[who][cat] = p
		local info = { dice = d, cat = cat, pts = p, time = who == 2 and 3 or 0.5 }
		if cat <= 6 then
			local old = m.upper[who]
			m.upper[who] = old + p
			if old < 63 and old + p >= 63 then p = p + 35 info.bonus = true end
		end
		m.score[who] = m.score[who] + p
		if m.moves >= m.rounds * 2 then
			local a, b = m.score[who], m.score[3 - who]
			return info, (a > b and 1) or (a < b and -1) or 0
		end
		return info
	end,
	bot = function(m)
		local n, holds = m.moves + 1, {}
		local card = m.card[2]
		local soft = m.level == "e"
		for _ = 1, soft and 1 or 2 do -- leicht: wirft nur einmal nach
			local d = ns.Dice(m, n, holds)
			local cnt, h = { 0, 0, 0, 0, 0, 0 }, {}
			for _, v in ipairs(d) do cnt[v] = cnt[v] + 1 end
			if not card[11] and ns.DicePoints(d, 11) > 0 or not card[9] and ns.DicePoints(d, 9) > 0 or not card[12] and ns.DicePoints(d, 12) > 0 then break end
			local from
			for s = 1, 3 do if cnt[s] > 0 and cnt[s + 1] > 0 and cnt[s + 2] > 0 and (s == 3 or cnt[s + 3] > 0) then from = s end end
			if from and from < 4 and cnt[from + 3] and cnt[from + 3] > 0 and (not card[10] or not card[11]) then
				if card[11] then break end
				local seen = {}
				for i, v in ipairs(d) do h[i] = v >= from and v <= from + 3 and not seen[v] and 1 or 0 if h[i] == 1 then seen[v] = true end end
			else
				local best, val = -1, 6
				for v = 1, 6 do
					local w = cnt[v] * 10 + v * 0.8 - (card[v] and 6 or 0)
					if cnt[v] > 0 and w > best then best, val = w, v end
				end
				for i, v in ipairs(d) do h[i] = v == val and 1 or 0 end
			end
			holds[#holds + 1] = table.concat(h)
		end
		local d = ns.Dice(m, n, holds)
		local MEAN = { 2, 5, 8, 12, 15, 19, 21, 14, 22, 28, 30, 25, 21 }
		local best, pick
		for c = 1, 13 do
			if card[c] == nil then
				local p = ns.DicePoints(d, c)
				local v = p - MEAN[c] * 0.75 + (soft and math.random() * 9 or 0)
				if not best or v > best then best, pick = v, c end
			end
		end
		return pick .. (#holds > 0 and "." or "") .. table.concat(holds, ".")
	end,
}

---------------------------------------------------------------- Welpen-Flug
-- Beide fliegen nacheinander dieselbe Strecke. Zug: Zahl der geschafften Säulen.
R.flug = {
	init = function(m) m.seed, m.score, m.runs = seedOf(m.id), { 0, 0 }, tonumber(m.mode) or 1 end,
	check = function(_, _, mv)
		local n = tonumber(mv)
		return n and n % 1 == 0 and n >= 0 and n <= 9999
	end,
	apply = function(m, who, mv)
		local n = tonumber(mv)
		m.score[who] = m.score[who] + n
		m.lastRun = { who = who, n = n }
		if who == 1 then ns.FlightRecord(n) end
		local info = { pts = n, time = who == 1 and 0.9 or 0.4 }
		if m.moves >= m.runs * 2 then
			local a, b = m.score[who], m.score[3 - who]
			return info, (a > b and 1) or (a < b and -1) or 0
		end
		return info
	end,
	bot = function(m) return m.level == "e" and math.floor(1 + math.random() ^ 2 * 7) or math.floor(3 + math.random() ^ 1.7 * 15) end,
}
-- Gildenrekord: der weiteste einzelne Flug, wandert mit der Bestenliste durch die Gilde
function ns.FlightRecord(n)
	local r = ns.MyRecord()
	if n <= (r.fb or 0) then return end
	local _, top = ns.BestFlight()
	r.fb = n
	r.v = math.max(ns.Now(), r.v + 1)
	ns.BroadcastMyRecord()
	ns.Fire("RECORDS")
	ns.Fire("NOTICE", n > top and ns.guildKey and "Neuer Gildenrekord: " .. n .. " Säulen!" or "Neuer eigener Rekord: " .. n .. " Säulen!")
end
function ns.BestFlight()
	local who, n = nil, 0
	for name, r in pairs(ns.GuildData().records) do
		if (r.fb or 0) > n and (not ns.rosterFull or ns.roster[name] or ns.IsMe(name)) then who, n = name, r.fb end
	end
	return who, n
end
function ns.FlightGap(m, round, i) return rnd(m.seed, round, i, 5) % 1000 / 1000 end
