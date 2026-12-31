-- Stammtisch – Gruppenspiele – Regeln: Gobbo-Rallye, Drachenspur, Lava-Arena
local _, main = ...
local ns = main.P
local E = ns.E
local S = E.S
E.DX, E.DY = { 0, 1, 0, -1 }, { -1, 0, 1, 0 } -- oben, rechts, unten, links
local DX, DY = E.DX, E.DY

---------------------------------------------------------------- Gobbo-Rallye
local G = { id = "rallye", name = "Gobbo-Rallye", min = 2, max = 20, codes = 9, cut = 8000, time = 12, first = 5, later = 5, GOAL = 24, TURNS = 27 }
E.games.rallye = G
function G.stand(R)
	local t = {}
	for i = 1, R.n do
		local h = {}
		for c = 1, 9 do h[c] = R.used[i][c] and 1 or 0 end
		t[i] = (R.alive[i] and "a" or "-") .. R.pos[i] .. (R.turbo[i] and "t" or "") .. table.concat(h)
	end
	for f = 1, G.GOAL do if R.oil[f] then t[#t + 1] = "o" .. f end end
	return table.concat(t, ",")
end
function G.start(R)
	R.pos, R.used, R.turbo, R.oil = {}, {}, {}, {}
	for i = 1, R.n do R.pos[i], R.used[i] = 0, {} end
	S.Begin(R, S.Alive(R))
	E.Ev(R, "plan", { nr = R.nr })
end
function G.Limit(n) return n >= 14 and 4 or n >= 8 and 3 or 2 end
-- Ein Zug ohne Nebenwirkung auf R: Ergebnis pos, oil, used, turbo und was geschah
function G.Move(R, plan)
	local pos, used, turbo, oil = {}, {}, {}, {}
	local card, info = {}, { card = {}, crash = {}, hit = {}, slip = {}, from = {}, boost = {}, ram = {} }
	for f in pairs(R.oil) do oil[f] = true end
	local racers, same = 0, {}
	for i = 1, R.n do
		pos[i], turbo[i], used[i] = R.pos[i], R.turbo[i], {}
		for c in pairs(R.used[i]) do used[i][c] = true end
		if R.alive[i] then
			racers = racers + 1
			local c = plan[i] and plan[i] + 1
			if c and c >= 1 and c <= 9 and not used[i][c] then
				card[i], used[i][c] = c, true
				if c <= 6 then same[c] = (same[c] or 0) + 1 end
			end
		end
	end
	info.card = card
	-- Rempler, alle nach den Positionen vom Zugbeginn
	for i = 1, R.n do
		if card[i] == 7 then
			local near
			for k = 1, R.n do if R.alive[k] and R.pos[k] > R.pos[i] and (not near or R.pos[k] < near) then near = R.pos[k] end end
			if near then
				info.ram[i] = near
				for k = 1, R.n do if R.alive[k] and R.pos[k] == near then info.hit[k] = true end end
			end
		end
	end
	for k in pairs(info.hit) do pos[k] = math.max(0, pos[k] - 2) end
	local limit, spill, gone = G.Limit(racers), {}, {}
	for i = 1, R.n do
		info.from[i] = pos[i]
		local c = card[i]
		if c then
			local go = 1
			if c <= 6 then
				go = c
				if turbo[i] then go, turbo[i], info.boost[i] = go * 2, nil, true end
				if same[c] >= limit then go, info.crash[i] = 1, true end
			elseif c == 8 then if pos[i] > 0 then spill[pos[i]] = true end
			elseif c == 9 then go, turbo[i] = 0, true end
			local at = pos[i]
			for _ = 1, go do
				at = at + 1
				if oil[at] then info.slip[i], gone[at] = at, true break end
			end
			pos[i] = at
		end
		local n = 0
		for _ in pairs(used[i]) do n = n + 1 end
		if n == 9 then used[i] = {} end
	end
	for f in pairs(gone) do oil[f] = nil end
	for f in pairs(spill) do if f < G.GOAL then oil[f] = true end end
	return pos, oil, used, turbo, info
end
function G.Best(R, any)
	local top, w = -1, {}
	for i = 1, R.n do
		if R.alive[i] then
			if R.pos[i] > top then top, w = R.pos[i], {} end
			if R.pos[i] == top then w[#w + 1] = i end
		end
	end
	if top >= G.GOAL or any then return w end
end
function G.resolve(R, plan)
	local info
	local was = R.pos
	R.pos, R.oil, R.used, R.turbo, info = G.Move(R, plan)
	info.was = was
	E.Ev(R, "drive", info)
	local w = G.Best(R, R.nr >= G.TURNS)
	if w then return E.Finish(R, w) end
	S.Begin(R, S.Alive(R))
	E.Ev(R, "plan", { nr = R.nr })
end
G.line = S.Line
function G.gone(R, s)
	S.Gone(R, s)
	local c, last = E.Count(R)
	if c <= 1 then return E.Finish(R, { last }) end
	S.Check(R)
end

---------------------------------------------------------------- Drachenspur
local F = { id = "spur", name = "Drachenspur", min = 2, max = 20, codes = 108, cut = 700, time = 12, first = 4, later = 5 }
E.games.spur = F
function F.Size(n) return n <= 2 and 11 or n <= 4 and 13 or n <= 8 and 15 or n <= 12 and 17 or 19 end
function F.stand(R)
	local t = {}
	for i = 1, R.n do t[i] = R.alive[i] and (R.x[i] .. "." .. R.y[i] .. "." .. R.face[i] .. (R.jumped[i] and "j" or "") .. "p" .. R.pts[i]) or "-" end
	for c = 1, R.size * R.size do t[#t + 1] = R.fire[c] or "" end
	return table.concat(t, ",")
end
function F.start(R)
	local size = F.Size(R.n)
	R.size, R.x, R.y, R.face, R.jumped, R.fire = size, {}, {}, {}, {}, {}
	local ring, a, b = {}, 3, size - 2
	for k = a + 1, b - 1 do ring[#ring + 1] = { k, a, 3 } end
	for k = a + 1, b - 1 do ring[#ring + 1] = { b, k, 4 } end
	for k = b - 1, a + 1, -1 do ring[#ring + 1] = { k, b, 1 } end
	for k = b - 1, a + 1, -1 do ring[#ring + 1] = { a, k, 2 } end
	local pick, order = E.Lots(R.id, "start", 0, R.luck), S.Alive(R)
	local off = pick(#ring) - 1
	E.Shuffle(order, pick)
	for k, s in ipairs(order) do
		local p = ring[(off + math.floor((k - 1) * #ring / #order)) % #ring + 1]
		R.x[s], R.y[s], R.face[s] = p[1], p[2], p[3]
		R.fire[(p[2] - 1) * size + p[1]] = s
	end
	S.Begin(R, S.Alive(R))
	E.Ev(R, "plan", { nr = R.nr })
end
-- Drei Schritte aus dem Code: Drehung je Schritt und Sprungschritt
function F.Read(code)
	if not code then return { 0, 0, 0 }, 0 end
	local r = code % 27
	return { math.floor(r / 9), math.floor(r / 3) % 3, r % 3 }, math.floor(code / 27)
end
function F.Code(turns, jump) return jump * 27 + turns[1] * 9 + turns[2] * 3 + turns[3] end
F.TURN = { [0] = 0, 3, 1 } -- links: drei Viertel weiter, rechts: eins
function F.Face(f, t) return (f - 1 + F.TURN[t]) % 4 + 1 end
function F.Valid(R, s, code) return code ~= nil and code >= 0 and code < 108 and not (code >= 27 and R.jumped[s]) end
function F.Ring(R) return R.nr >= 4 and R.nr - 3 or 0 end -- dieser Ring brennt am Ende des Zuges
-- Ein Schritt. T: { size, x, y, face, fire, alive, pts }
function F.Step(T, n, turn, jump)
	local size, aim, want, info = T.size, {}, {}, { from = {}, to = {}, out = {}, why = {}, jump = {} }
	for i = 1, n do
		if T.alive[i] then
			T.face[i] = F.Face(T.face[i], turn[i] or 0)
			local d = jump[i] and 2 or 1
			local x, y = T.x[i] + DX[T.face[i]] * d, T.y[i] + DY[T.face[i]] * d
			info.from[i], info.to[i], info.jump[i] = { T.x[i], T.y[i] }, { x, y }, jump[i]
			if x < 1 or y < 1 or x > size or y > size then info.out[i], info.why[i] = true, "rand"
			else
				local c = (y - 1) * size + x
				if T.fire[c] then
					info.out[i], info.why[i] = true, "feuer"
					local o = T.fire[c]
					if o > 0 and o ~= i then info.by = info.by or {} info.by[i] = o end
				else aim[i], want[c] = c, (want[c] or 0) + 1 end
			end
		end
	end
	for i = 1, n do
		local c = aim[i]
		if c then
			if want[c] > 1 then info.out[i], info.why[i] = true, "krach" else
				T.x[i], T.y[i] = info.to[i][1], info.to[i][2]
			end
		end
	end
	for i = 1, n do if aim[i] and not info.out[i] then T.fire[aim[i]] = i end end
	for i in pairs(info.out) do T.alive[i] = false end
	for _, o in pairs(info.by or {}) do T.pts[o] = T.pts[o] + 1 end
	return info
end
function F.Burn(T, n, ring)
	local size, out = T.size, {}
	for y = 1, size do for x = 1, size do
		if math.min(x, y, size + 1 - x, size + 1 - y) == ring then T.fire[(y - 1) * size + x] = 0 end
	end end
	for i = 1, n do
		if T.alive[i] and math.min(T.x[i], T.y[i], size + 1 - T.x[i], size + 1 - T.y[i]) <= ring then out[i] = true T.alive[i] = false end
	end
	return out
end
function F.resolve(R, plan)
	local turns, jumps = {}, {}
	for i = 1, R.n do
		if R.alive[i] then
			local code = plan[i]
			turns[i], jumps[i] = F.Read(F.Valid(R, i, code) and code or nil)
			if jumps[i] > 0 then R.jumped[i] = true end
		end
	end
	for k = 1, 3 do
		local t, j = {}, {}
		for i = 1, R.n do if R.alive[i] then t[i], j[i] = turns[i][k], jumps[i] == k end end
		local info = F.Step(R, R.n, t, j)
		info.k = k
		E.Ev(R, "step", info)
		if E.LastMen(R, info.out) then return end
	end
	local ring = F.Ring(R)
	if ring > 0 then
		local out = F.Burn(R, R.n, ring)
		E.Ev(R, "burn", { ring = ring, out = out })
		if E.LastMen(R, out) then return end
	end
	S.Begin(R, S.Alive(R))
	E.Ev(R, "plan", { nr = R.nr })
end
F.line, F.gone = S.Line, G.gone

---------------------------------------------------------------- Lava-Arena
local A = { id = "arena", name = "Lava-Arena", min = 2, max = 20, codes = 100, cut = 792, time = 15, first = 3, later = 6 }
E.games.arena = A
function A.Size(n) return n <= 5 and 5 or n <= 10 and 6 or 7 end
function A.stand(R)
	local t = {}
	for i = 1, R.n do t[i] = R.alive[i] and (R.x[i] .. "." .. R.y[i] .. "." .. (R.act[i] or 0) .. "p" .. R.pts[i]) or "-" end
	for c = 1, R.size * R.size do t[#t + 1] = (R.sunk[c] and "x" or "") .. (R.glow[c] and "g" or "") end
	return table.concat(t, ",")
end
local function glow(R)
	local size, rings, pick = R.size, {}, E.Lots(R.id, "glut", R.nr + 1, R.luck)
	for y = 1, size do for x = 1, size do
		local c, r = (y - 1) * size + x, math.min(x, y, size + 1 - x, size + 1 - y)
		if not R.sunk[c] then rings[r] = rings[r] or {} table.insert(rings[r], c) end
	end end
	R.glow = {}
	local need = size - 2
	for r = 1, math.ceil(size / 2) do
		for _, c in ipairs(E.Shuffle(rings[r] or {}, pick)) do if need > 0 then R.glow[c] = true need = need - 1 end end
	end
end
function A.start(R)
	local size = A.Size(R.n)
	R.size, R.x, R.y, R.act, R.sunk = size, {}, {}, {}, {}
	local ring = {}
	for x = 1, size - 1 do ring[#ring + 1] = { x, 1 } end
	for y = 1, size - 1 do ring[#ring + 1] = { size, y } end
	for x = size, 2, -1 do ring[#ring + 1] = { x, size } end
	for y = size, 2, -1 do ring[#ring + 1] = { 1, y } end
	local pick, order = E.Lots(R.id, "start", 0, R.luck), S.Alive(R)
	local off = pick(#ring) - 1
	E.Shuffle(order, pick)
	for k, s in ipairs(order) do
		local p = ring[(off + math.floor((k - 1) * #ring / #order)) % #ring + 1]
		R.x[s], R.y[s] = p[1], p[2]
	end
	glow(R)
	S.Begin(R, S.Alive(R))
	E.Ev(R, "plan", { nr = R.nr })
end
function A.Valid(R, s, code)
	if not code or code < 0 or code > 99 then return false end
	local a, b = math.floor(code / 10), code % 10
	return not (a == 9 and (b == 9 or R.act[s] == 9))
end
local function sign(v) return v > 0 and 1 or v < 0 and -1 or 0 end
-- Wer sich bewegen will, bleibt stehen, wenn das Ziel besetzt bleibt, wenn zwei dasselbe Ziel haben oder wenn
-- zwei die Plätze tauschen würden. Alle Prüfungen eines Durchgangs zugleich, damit die Platznummer nichts ändert.
local function settle(T, mv, at, land, cause)
	while true do
		local want, stop = {}, {}
		for i, m in pairs(mv) do
			local k = land(T.x[i] + m[1], T.y[i] + m[2])
			if k then want[k] = (want[k] or 0) + 1 end
		end
		for i, m in pairs(mv) do
			local k = land(T.x[i] + m[1], T.y[i] + m[2])
			if k then
				local o = at[k]
				local om = o and mv[o]
				if want[k] > 1 or (o and not om) or (om and om[1] == -m[1] and om[2] == -m[2]) then stop[#stop + 1] = i end
			end
			if cause and cause[i] and not mv[cause[i]] then stop[#stop + 1] = i end
		end
		if #stop == 0 then return end
		for _, i in ipairs(stop) do mv[i] = nil end
	end
end
-- Ein Schritt für alle zugleich. T: { size, x, y, alive, sunk, pts }, act: Handlung je Platz
function A.Step(T, n, act)
	local size, at = T.size, {}
	local info = { act = act, from = {}, to = {}, out = {}, bounce = {}, pushed = {}, ran = {}, why = {}, by = {} }
	local function land(x, y) -- Nummer der Platte, nil für Lava
		if x < 1 or y < 1 or x > size or y > size then return end
		local c = (y - 1) * size + x
		if T.sunk[c] then return end
		return c
	end
	for i = 1, n do if T.alive[i] then at[land(T.x[i], T.y[i])] = i info.from[i] = { T.x[i], T.y[i] } end end
	-- Kräfte sammeln
	local fx, fy, who = {}, {}, {}
	local function force(j, d, by)
		fx[j], fy[j] = (fx[j] or 0) + DX[d], (fy[j] or 0) + DY[d]
		who[j] = who[j] or {}
		table.insert(who[j], { by, d })
		info.pushed[j] = true
	end
	for i = 1, n do
		local a = T.alive[i] and act[i]
		if a and a >= 5 and a <= 8 then
			local d = a - 4
			local c = land(T.x[i] + DX[d], T.y[i] + DY[d])
			local j = c and at[c]
			if j then
				if act[j] == 9 then info.bounce[i] = j force(i, (d + 1) % 4 + 1, j) else force(j, d, i) end
			end
		end
	end
	local mv, cause, root = {}, {}, {}
	local front = {}
	for j in pairs(fx) do
		local m = { sign(fx[j]), sign(fy[j]) }
		if m[1] ~= 0 or m[2] ~= 0 then mv[j], root[j], front[#front + 1] = m, j, j end
	end
	-- Reihen mitnehmen, Schicht für Schicht
	local fixed = {}
	while #front > 0 do
		local ask, nextf = {}, {}
		for _, j in ipairs(front) do
			local c = land(T.x[j] + mv[j][1], T.y[j] + mv[j][2])
			local k = c and at[c]
			if k and not mv[k] and not info.pushed[k] and act[k] ~= 9 and not fixed[k] then
				if ask[k] then ask[k] = -1 else ask[k] = j end
			end
		end
		for k, j in pairs(ask) do
			if j == -1 then fixed[k] = true else
				mv[k], cause[k], root[k], nextf[#nextf + 1] = { mv[j][1], mv[j][2] }, j, root[j], k
			end
		end
		front = nextf
	end
	for k in pairs(cause) do info.pushed[k] = true end
	settle(T, mv, at, land, cause)
	for i, m in pairs(mv) do T.x[i], T.y[i] = T.x[i] + m[1], T.y[i] + m[2] end
	for i, m in pairs(mv) do
		if not land(T.x[i], T.y[i]) then
			info.out[i], info.why[i] = true, "schub"
			local got = {}
			for _, w in ipairs(who[root[i]]) do
				if (DX[w[2]] ~= 0 and DX[w[2]] == m[1]) or (DY[w[2]] ~= 0 and DY[w[2]] == m[2]) then got[w[1]] = true end
			end
			for b in pairs(got) do if b ~= i then T.pts[b] = T.pts[b] + 1 info.by[b] = (info.by[b] or 0) + 1 end end
		end
	end
	for i in pairs(info.from) do info.to[i] = { T.x[i], T.y[i] } end
	-- Laufen, wer nicht geschubst wurde
	at = {}
	for i = 1, n do if T.alive[i] and not info.out[i] then at[land(T.x[i], T.y[i])] = i end end
	local run = {}
	for i = 1, n do
		local a = T.alive[i] and not info.pushed[i] and act[i]
		if a and a >= 1 and a <= 4 then run[i] = { DX[a], DY[a] } end
	end
	settle(T, run, at, land)
	for i, m in pairs(run) do
		T.x[i], T.y[i] = T.x[i] + m[1], T.y[i] + m[2]
		info.ran[i] = { T.x[i], T.y[i] }
		if not land(T.x[i], T.y[i]) then info.out[i], info.why[i] = true, "lauf" end
	end
	for i in pairs(info.out) do T.alive[i] = false end
	return info
end
function A.Sink(T, n, glowing)
	local out = {}
	for i = 1, n do if T.alive[i] and glowing[(T.y[i] - 1) * T.size + T.x[i]] then out[i] = true T.alive[i] = false end end
	for c in pairs(glowing) do T.sunk[c] = true end
	return out
end
function A.resolve(R, plan)
	local do1, do2 = {}, {}
	for i = 1, R.n do
		if R.alive[i] then
			local c = A.Valid(R, i, plan[i]) and plan[i] or 0
			do1[i], do2[i] = math.floor(c / 10), c % 10
			R.act[i] = do2[i]
		end
	end
	for k, act in ipairs({ do1, do2 }) do
		local now = {}
		for i = 1, R.n do if R.alive[i] then now[i] = act[i] end end
		local info = A.Step(R, R.n, now)
		info.k = k
		E.Ev(R, "step", info)
		if E.LastMen(R, info.out) then return end
	end
	local g = R.glow
	local out = A.Sink(R, R.n, g)
	E.Ev(R, "sink", { glow = E.Copy(g), out = out })
	if E.LastMen(R, out) then return end
	glow(R)
	S.Begin(R, S.Alive(R))
	E.Ev(R, "plan", { nr = R.nr })
end
A.line, A.gone = S.Line, G.gone
