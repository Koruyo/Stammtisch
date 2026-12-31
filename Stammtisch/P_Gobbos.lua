-- Stammtisch – Gruppenspiele – Gobbos zum Üben. Sie bekommen nur den offenen Stand R und bei Meiern die eigenen Würfel.
local _, main = ...
local ns = main.P
local E = ns.E
local S = E.S
local B = {}
ns.Bot = B
B.NAMES = { "Gobbo Zink", "Gobbo Rostbart", "Gobbo Funki", "Gobbo Klemme", "Gobbo Schraub", "Gobbo Pfusch", "Gobbo Knete", "Gobbo Zisch", "Gobbo Dampf", "Gobbo Ratsch",
	"Gobbo Bolzen", "Gobbo Krümel", "Gobbo Lunte", "Gobbo Nietz", "Gobbo Qualm", "Gobbo Spule", "Gobbo Tröte", "Gobbo Wumms", "Gobbo Zunder" }

---------------------------------------------------------------- Lava-Arena
local A = E.games.arena
local function arenaCopy(R)
	local T = { size = R.size, x = {}, y = {}, alive = {}, pts = {}, sunk = R.sunk }
	for i = 1, R.n do T.x[i], T.y[i], T.alive[i], T.pts[i] = R.x[i], R.y[i], R.alive[i], 0 end
	return T
end
local function safe(R, x, y)
	if x < 1 or y < 1 or x > R.size or y > R.size then return false end
	local c = (y - 1) * R.size + x
	return not R.sunk[c], R.glow[c]
end
local function sit(R)
	local at = {}
	for i = 1, R.n do if R.alive[i] then at[(R.y[i] - 1) * R.size + R.x[i]] = i end end
	return at
end
-- Was ein anderer wahrscheinlich tut: Nachbarn schubsen, von Glut weglaufen, manchmal festhalten
local function guess(R, s, rnd, at)
	local x, y, hold, out = R.x[s], R.y[s], R.act[s] == 9, {}
	for k = 1, 2 do
		local a, r = 0, rnd(10)
		local push, run = {}, {}
		for d = 1, 4 do
			local nx, ny = x + E.DX[d], y + E.DY[d]
			local ok, hot = safe(R, nx, ny)
			if ok then
				if at[(ny - 1) * R.size + nx] then push[#push + 1] = 4 + d elseif not hot or r > 8 then run[#run + 1] = d end
			end
		end
		if #push > 0 and r <= 6 then a = push[rnd(#push)]
		elseif not hold and r == 7 then a = 9
		elseif #run > 0 and (r <= 9) then a = run[rnd(#run)] x, y = x + E.DX[a], y + E.DY[a] end
		hold = a == 9
		out[k] = a
	end
	return out
end
local function alone(R, s, code) -- überlebt der Plan, wenn alle anderen stehen bleiben?
	local T = arenaCopy(R)
	A.Step(T, R.n, { [s] = math.floor(code / 10) })
	if T.alive[s] then A.Step(T, R.n, { [s] = code % 10 }) end
	return T.alive[s] and not R.glow[(T.y[s] - 1) * R.size + T.x[s]], T
end
function B.arena(R, s, hard, rnd)
	local good = {}
	for c = 0, 99 do if A.Valid(R, s, c) and alone(R, s, c) then good[#good + 1] = c end end
	if #good == 0 then
		local c repeat c = rnd(100) - 1 until A.Valid(R, s, c)
		return c
	end
	if not hard then return good[rnd(#good)] end
	E.Shuffle(good, rnd)
	local at, tries = sit(R), 5
	local worlds = {}
	for w = 1, tries do
		worlds[w] = {}
		for i = 1, R.n do if R.alive[i] and i ~= s then worlds[w][i] = guess(R, i, rnd, at) end end
	end
	local best, top
	for k = 1, math.min(#good, 45) do
		local c, score = good[k], 0
		for w = 1, tries do
			local T = arenaCopy(R)
			for step = 1, 2 do
				local act = {}
				for i = 1, R.n do if T.alive[i] then if i == s then act[i] = step == 1 and math.floor(c / 10) or c % 10 else act[i] = worlds[w][i][step] end end end
				if T.alive[s] then A.Step(T, R.n, act) end
			end
			if not T.alive[s] or R.glow[(T.y[s] - 1) * R.size + T.x[s]] then score = score - 20
			else score = score - math.max(math.abs(T.x[s] - (R.size + 1) / 2), math.abs(T.y[s] - (R.size + 1) / 2)) end
			score = score + T.pts[s] * 6
			for i = 1, R.n do if R.alive[i] and i ~= s and not T.alive[i] then score = score + 1 end end
		end
		if not top or score > top then best, top = c, score end
	end
	return best
end

---------------------------------------------------------------- Drachenspur
local F = E.games.spur
local function fly(R, s, code) -- Weg über das Feuer von jetzt, nil: verbrannt
	local turns, jump = F.Read(code)
	local x, y, f, mine = R.x[s], R.y[s], R.face[s], {}
	for k = 1, 3 do
		f = F.Face(f, turns[k])
		local d = jump == k and 2 or 1
		x, y = x + E.DX[f] * d, y + E.DY[f] * d
		if x < 1 or y < 1 or x > R.size or y > R.size then return end
		local c = (y - 1) * R.size + x
		if R.fire[c] or mine[c] then return end
		mine[c] = true
	end
	local ring = F.Ring(R)
	if ring > 0 and math.min(x, y, R.size + 1 - x, R.size + 1 - y) <= ring then return end
	return x, y, mine
end
local function room(R, s, x, y, mine) -- Felder, die ich vor allen anderen erreiche
	local size, seen, q, h, count = R.size, {}, {}, 1, 0
	for i = 1, R.n do if R.alive[i] and i ~= s then q[#q + 1] = { R.x[i], R.y[i], i } end end
	table.insert(q, { x, y, s }) -- die anderen kommen zuerst dran, vorsichtig gerechnet
	local ring = math.max(0, R.nr - 2)
	while q[h] do
		local p = q[h]
		h = h + 1
		for d = 1, 4 do
			local nx, ny = p[1] + E.DX[d], p[2] + E.DY[d]
			if nx > ring and ny > ring and nx <= size - ring and ny <= size - ring then
				local c = (ny - 1) * size + nx
				if not seen[c] and not R.fire[c] and not mine[c] then
					seen[c] = true
					if p[3] == s then count = count + 1 end
					q[#q + 1] = { nx, ny, p[3] }
				end
			end
		end
	end
	return count
end
function B.spur(R, s, hard, rnd)
	local good, jump = {}, {}
	for c = 0, 26 do if fly(R, s, c) then good[#good + 1] = c end end
	if not R.jumped[s] then for c = 27, 107 do if fly(R, s, c) then jump[#jump + 1] = c end end end
	local list = #good > 0 and good or jump
	if #list == 0 then return rnd(27) - 1 end
	E.Shuffle(list, rnd)
	if not hard then return list[1] end
	local best, top
	for _, c in ipairs(list) do
		local x, y, mine = fly(R, s, c)
		local v = room(R, s, x, y, mine)
		if not top or v > top then best, top = c, v end
	end
	if top < 6 and list == good then -- eingesperrt: springen, wenn dort mehr Platz ist
		for _, c in ipairs(jump) do
			local x, y, mine = fly(R, s, c)
			local v = room(R, s, x, y, mine)
			if v > top + 4 then best, top = c, v end
		end
	end
	return best
end

---------------------------------------------------------------- Gobbo-Rallye
local G = E.games.rallye
local function hand(R, s)
	local h = {}
	for c = 1, 9 do if not R.used[s][c] then h[#h + 1] = c - 1 end end
	return h
end
function B.rallye(R, s, hard, rnd)
	local h = hand(R, s)
	if not hard then return h[rnd(#h)] end
	local worlds = {}
	for w = 1, 14 do
		worlds[w] = {}
		for i = 1, R.n do if R.alive[i] and i ~= s then local o = hand(R, i) worlds[w][i] = o[rnd(#o)] end end
	end
	local best, top
	for _, c in ipairs(h) do
		local score = 0
		for w = 1, #worlds do
			worlds[w][s] = c
			local pos, _, _, turbo = G.Move(R, worlds[w])
			local ahead = 0
			for i = 1, R.n do if R.alive[i] and i ~= s and pos[i] > ahead then ahead = pos[i] end end
			score = score + pos[s] - ahead * 0.6 + (turbo[s] and 3.2 or 0)
			if pos[s] >= G.GOAL and pos[s] >= ahead then score = score + 30 end
			if ahead >= G.GOAL and pos[s] < ahead then score = score - 10 end
			worlds[w][s] = nil
		end
		-- hohe Karten sind mit Turbo mehr wert, also nicht ohne Not verheizen
		if c >= 3 and c <= 5 and not R.turbo[s] and not R.used[s][9] then score = score - #worlds * 1.2 end
		if not top or score > top then best, top = c, score end
	end
	return best
end

---------------------------------------------------------------- Meiern: rank ist der eigene Wurf
local M = E.games.meier
function B.Say(R, s, hard, rnd, rank)
	local min = (R.said or 0) + 1
	if rank >= min then
		if hard and rank < 12 and rnd(4) == 1 then return math.min(20, rank + rnd(4)) end
		return rank
	end
	if min >= 20 then return min end
	if hard then return math.min(20, min + (rnd(3) == 1 and rnd(3) or rnd(2) - 1)) end
	return math.min(21, min + rnd(3) - 1)
end
function B.Doubt(R, s, hard, rnd)
	if R.said == 21 then return hard or rnd(2) == 1 end
	if not hard then return rnd(100) <= 12 + R.said * 3 end
	-- Musste der andere viel überbieten, ist es eher gelogen
	return M.Chance(R.said) * 100 < 14 + rnd(26)
end

---------------------------------------------------------------- Roulette
function B.Bet(R, s, hard, rnd)
	local r = rnd(10)
	if r <= 6 then return 37 + rnd(6) elseif r <= 8 then return 43 + rnd(6) elseif r == 9 then return rnd(37) end
	return hard and 38 or 50
end
