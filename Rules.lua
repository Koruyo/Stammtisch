-- Stammtisch – Rules: Regeln und Bots der Brettspiele
-- Jedes Spiel: init(m), check(m, wer, zug), apply(m, wer, zug) -> info, ergebnis, bot(m) -> zug
-- wer: 1 = ich, 2 = Gegner. ergebnis aus Sicht von "wer": 1 Sieg, 0 Remis, -1 Niederlage, nil läuft weiter.
-- m.beg ist, wer angefangen hat. Koordinaten zählen immer aus Sicht des Beginners.
local _, ns = ...
local R = {}
ns.Rules = R
-- Stärke des Bots: "e" leicht, sonst schwer. Leicht übersieht viel und denkt kaum voraus, damit man gewinnen kann.
local function easy(m) return m.level == "e" end
local function chance(p) return math.random() < p end

---------------------------------------------------------------- Tic Tac Toe
local LINES = { { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 }, { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 }, { 1, 5, 9 }, { 3, 5, 7 } }
local function winner(b)
	for _, l in ipairs(LINES) do
		local a = b[l[1]]
		if a and a == b[l[2]] and a == b[l[3]] then return a, l end
	end
end
local function freeCells(b)
	local f = {}
	for i = 1, 9 do if not b[i] then f[#f + 1] = i end end
	return f
end
local function minimax(b, who)
	local w = winner(b)
	if w then return w == 2 and 1 or -1 end
	local f = freeCells(b)
	if #f == 0 then return 0 end
	local best, cell
	for _, c in ipairs(f) do
		b[c] = who
		local v = minimax(b, 3 - who)
		b[c] = nil
		if not best or (who == 2 and v > best) or (who == 1 and v < best) then best, cell = v, c end
	end
	return best, cell
end
local function finds(m, who)
	for _, c in ipairs(freeCells(m.board)) do
		local gone = (m.mode == "e" and #m.order[who] >= 3) and m.order[who][1]
		if gone then m.board[gone] = nil end
		m.board[c] = who
		local w = winner(m.board)
		m.board[c] = nil
		if gone then m.board[gone] = who end
		if w then return c end
	end
end
R.ttt = {
	init = function(m) m.board, m.order = {}, { {}, {} } end,
	check = function(m, _, mv)
		local c = tonumber(mv)
		return c and c >= 1 and c <= 9 and c % 1 == 0 and not m.board[c]
	end,
	apply = function(m, who, mv)
		local cell, info = tonumber(mv), {}
		if m.mode == "e" and #m.order[who] >= 3 then -- Endlos: der älteste Stein verschwindet
			info.gone = table.remove(m.order[who], 1)
			m.board[info.gone] = nil
		end
		m.board[cell] = who
		table.insert(m.order[who], cell)
		info.cell = cell
		local w, line = winner(m.board)
		if w then m.line = line return info, 1 end
		if (m.mode == "c" and m.moves >= 9) or m.moves >= 80 then return info, 0 end
		return info
	end,
	bot = function(m)
		local free = freeCells(m.board)
		if easy(m) then
			local c = chance(0.6) and finds(m, 2) or chance(0.45) and finds(m, 1)
			return c or free[math.random(#free)]
		end
		local c = finds(m, 2)
		if not c and math.random() < 0.8 then c = finds(m, 1) end
		if not c and m.mode == "c" and #free < 9 and math.random() < 0.35 then
			local _, best = minimax(m.board, 2)
			c = best
		end
		if not c and not m.board[5] and math.random() < 0.6 then c = 5 end
		return c or free[math.random(#free)]
	end,
}
function ns.Fading(m)
	if m.game == "ttt" and m.mode == "e" and m.state == "play" and #m.order[m.turn] >= 3 then return m.order[m.turn][1] end
end

---------------------------------------------------------------- Vier gewinnt (Zeile 1 = unten)
local function vRow(m, c)
	for r = 1, m.rows do if not m.board[(r - 1) * m.cols + c] then return r end end
end
local function vLine(m, c, r)
	local who = m.board[(r - 1) * m.cols + c]
	for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }) do
		local line = { (r - 1) * m.cols + c }
		for s = -1, 1, 2 do
			local x, y = c + d[1] * s, r + d[2] * s
			while x >= 1 and x <= m.cols and y >= 1 and y <= m.rows and m.board[(y - 1) * m.cols + x] == who do
				line[#line + 1] = (y - 1) * m.cols + x
				x, y = x + d[1] * s, y + d[2] * s
			end
		end
		if #line >= 4 then return line end
	end
end
local function vScore(m, depth, who, alpha, beta)
	local best = -1e9
	local any
	for k = 1, m.cols do
		local c = math.floor((m.cols + 1) / 2) + (k % 2 == 0 and 1 or -1) * math.floor(k / 2)
		local r = vRow(m, c)
		if r then
			any = true
			local i = (r - 1) * m.cols + c
			m.board[i] = who
			local v
			if vLine(m, c, r) then v = 1000 + depth
			elseif depth <= 1 then v = 3 - math.abs(c - (m.cols + 1) / 2)
			else v = -vScore(m, depth - 1, 3 - who, -beta, -alpha) end
			m.board[i] = nil
			if v > best then best = v end
			if v > alpha then alpha = v end
			if alpha >= beta then break end
		end
	end
	return any and best or 0
end
R.vier = {
	init = function(m)
		m.cols, m.rows = m.mode == "g" and 9 or 7, m.mode == "g" and 7 or 6
		m.board = {}
	end,
	check = function(m, _, mv)
		local c = tonumber(mv)
		return c and c >= 1 and c <= m.cols and c % 1 == 0 and vRow(m, c) ~= nil
	end,
	apply = function(m, who, mv)
		local c = tonumber(mv)
		local r = vRow(m, c)
		m.board[(r - 1) * m.cols + c] = who
		local info = { col = c, row = r }
		m.line = vLine(m, c, r)
		if m.line then return info, 1 end
		if m.moves >= m.cols * m.rows then return info, 0 end
		return info
	end,
	bot = function(m)
		local best, pick
		if easy(m) then -- sieht nur den nächsten Zug, und den nicht immer
			local see, stop = chance(0.85), chance(0.6)
			for c = 1, m.cols do
				local r = vRow(m, c)
				if r then
					local i = (r - 1) * m.cols + c
					local v = math.random() * 4 - math.abs(c - (m.cols + 1) / 2) * 0.5
					m.board[i] = 2 if see and vLine(m, c, r) then v = v + 100 end
					m.board[i] = 1 if stop and vLine(m, c, r) then v = v + 50 end
					m.board[i] = nil
					if not best or v > best then best, pick = v, c end
				end
			end
			return pick
		end
		for c = 1, m.cols do
			local r = vRow(m, c)
			if r then
				local i = (r - 1) * m.cols + c
				m.board[i] = 2
				local v = vLine(m, c, r) and 9999 or -vScore(m, m.cols > 7 and 2 or 3, 1, -1e9, 1e9)
				m.board[i] = nil
				v = v + math.random() * 2.2
				if not best or v > best then best, pick = v, c end
			end
		end
		return pick
	end,
}

---------------------------------------------------------------- Dame (deutsche Regeln: fliegende Dame, Steine schlagen vorwärts)
-- Werte: 1, 2 = Stein von wem, 3, 4 = Dame von wem
local function own(v) return v and ((v - 1) % 2 + 1) end
ns.DameOwner = own
local DIAG = { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }
local function at(b, r, c) if r >= 1 and r <= 8 and c >= 1 and c <= 8 then return b[(r - 1) * 8 + c], (r - 1) * 8 + c end end
local function dameMoves(b, who, fwd, free)
	local quiet, caps = {}, {}
	local last = fwd == -1 and 1 or 8
	local function jump(r, c, king, path, taken)
		if #caps > 300 then return end
		local more = false
		for _, d in ipairs(DIAG) do
			if king or d[1] == fwd then
				local x, y = r + d[1], c + d[2]
				local v, i = at(b, x, y)
				while king and i and not v do x, y = x + d[1], y + d[2] v, i = at(b, x, y) end
				if v and own(v) ~= who and not taken[i] then
					local x2, y2 = x + d[1], y + d[2]
					local v2, i2 = at(b, x2, y2)
					while i2 and not v2 do
						more = true
						local p, t = {}, { [i] = true }
						for k = 1, #path do p[k] = path[k] end
						for k in pairs(taken) do t[k] = true end
						p[#p + 1] = i2
						if not king and x2 == last then caps[#caps + 1] = { path = p, taken = t }
						elseif not jump(x2, y2, king, p, t) then caps[#caps + 1] = { path = p, taken = t } end
						if not king then break end
						x2, y2 = x2 + d[1], y2 + d[2]
						v2, i2 = at(b, x2, y2)
					end
				end
			end
		end
		return more
	end
	for i = 1, 64 do
		local v = b[i]
		if v and own(v) == who then
			local r, c, king = math.floor((i - 1) / 8) + 1, (i - 1) % 8 + 1, v > 2
			b[i] = nil
			jump(r, c, king, { i }, {})
			b[i] = v
			for _, d in ipairs(DIAG) do
				if king or d[1] == fwd then
					local x, y = r + d[1], c + d[2]
					local w, j = at(b, x, y)
					while j and not w do
						quiet[#quiet + 1] = { path = { i, j } }
						if not king then break end
						x, y = x + d[1], y + d[2]
						w, j = at(b, x, y)
					end
				end
			end
		end
	end
	if #caps > 0 and not free then return caps, true end
	for _, q in ipairs(quiet) do caps[#caps + 1] = q end
	return caps, false
end
local function fwdOf(m, who) return who == m.beg and -1 or 1 end
function ns.DameMoves(m, who) return dameMoves(m.board, who, fwdOf(m, who), m.mode == "f") end
local function dameDo(b, mv, fwd)
	local undo = {}
	local from, to = mv.path[1], mv.path[#mv.path]
	local v = b[from]
	undo[from] = v
	b[from] = nil
	if mv.taken then for i in pairs(mv.taken) do undo[i] = b[i] b[i] = nil end end
	local king = false
	local r = math.floor((to - 1) / 8) + 1
	if v <= 2 and r == (fwd == -1 and 1 or 8) then v, king = v + 2, true end
	b[to] = v
	return undo, king, to
end
local function dameEval(b, beg)
	local s = 0
	for i = 1, 64 do
		local v = b[i]
		if v then
			local r = math.floor((i - 1) / 8) + 1
			local adv = own(v) == beg and (8 - r) or (r - 1)
			local w = v > 2 and 32 or (10 + adv * 0.4)
			s = s + (own(v) == 2 and w or -w)
		end
	end
	return s
end
local function dameSearch(m, b, who, depth, alpha, beta)
	if depth == 0 then return dameEval(b, m.beg) * (who == 2 and 1 or -1) end
	local list = dameMoves(b, who, fwdOf(m, who), m.mode == "f")
	if #list == 0 then return -900 - depth end
	local best = -1e9
	for _, mv in ipairs(list) do
		local undo, _, to = dameDo(b, mv, fwdOf(m, who))
		local v = -dameSearch(m, b, 3 - who, depth - 1, -beta, -alpha)
		b[to] = nil
		for i, o in pairs(undo) do b[i] = o end
		if v > best then best = v end
		if v > alpha then alpha = v end
		if alpha >= beta then break end
	end
	return best
end
R.dame = {
	init = function(m)
		m.board, m.calm = {}, 0
		for i = 1, 64 do
			local r, c = math.floor((i - 1) / 8) + 1, (i - 1) % 8 + 1
			if (r + c) % 2 == 1 then
				if r <= 3 then m.board[i] = 3 - m.beg elseif r >= 6 then m.board[i] = m.beg end
			end
		end
	end,
	check = function(m, who, mv)
		for _, l in ipairs((ns.DameMoves(m, who))) do
			if table.concat(l.path, "-") == mv then return true end
		end
	end,
	apply = function(m, who, mv)
		local move
		for _, l in ipairs((ns.DameMoves(m, who))) do
			if table.concat(l.path, "-") == mv then move = l break end
		end
		local man = m.board[move.path[1]] <= 2
		local _, king = dameDo(m.board, move, fwdOf(m, who))
		m.calm = (man or move.taken) and 0 or m.calm + 1
		m.lastPath = move.path
		local info = { path = move.path, taken = move.taken, king = king }
		if #(ns.DameMoves(m, 3 - who)) == 0 then return info, 1 end
		if m.calm >= 30 then return info, 0 end
		return info
	end,
	bot = function(m)
		local list = ns.DameMoves(m, 2)
		local lazy = chance(0.26) -- auch auf Schwer passt Gobbo mal kurz nicht auf
		local best, pick
		for _, mv in ipairs(list) do
			local undo, _, to = dameDo(m.board, mv, fwdOf(m, 2))
			local v = (easy(m) or lazy) and dameEval(m.board, m.beg) + math.random() * (easy(m) and 26 or 6) or -dameSearch(m, m.board, 1, 2, -1e9, 1e9) + math.random() * 7
			m.board[to] = nil
			for i, o in pairs(undo) do m.board[i] = o end
			if not best or v > best then best, pick = v, mv end
		end
		return table.concat(pick.path, "-")
	end,
}

---------------------------------------------------------------- Murmelrempler
-- Die Physik rechnet nur mit + - * / und Wurzel und beginnt nach jedem Schuss mit
-- gerundeten Werten, damit beide Rechner exakt dasselbe Ergebnis bekommen.
local ISLE, RAD, ROCK, FRICTION, DT = 118, 13, 17, 210, 1 / 120
-- Hindernisse: Fels { x, y, Radius } oder Mauer { x, y, Dicke, x2, y2 }. Immer punktgleich gespiegelt, damit es fair ist.
local MAPS = {
	-- Eine Murmel ist 26 breit. Zwischen zwei Hindernissen bleiben überall mindestens 40, sonst klemmt sie.
	m = { { 34, -8, 7, 62, 20 }, { -34, 8, 7, -62, -20 }, { 100, -26, 9 }, { -100, 26, 9 } },
	g = { { 101, -24, 7, 101, 24 }, { -101, 24, 7, -101, -24 }, { -36, 100, 7, 36, 100 }, { 36, -100, 7, -36, -100 }, { 34, 0, 9 }, { -34, 0, 9 } },
	r = { { 0, 0, 10 }, { 52, 28, 9 }, { -52, -28, 9 }, { 54, -31, 9 }, { -54, 31, 9 } },
	-- frühere Inseln, nur noch für Partien, die damit angefangen haben
	s = { { 0, 0, ROCK } },
	w = { { -30, 0, 7, 30, 0 }, { 58, 34, 7, 58, 8 }, { -58, -34, 7, -58, -8 }, { 99, -34, 7, 99, 30 }, { -99, 34, 7, -99, -30 } },
	f = { { 0, 0, 14 }, { 44, 26, 10 }, { -44, -26, 10 }, { 46, -28, 10 }, { -46, 28, 10 }, { 90, 0, 11 }, { -90, 0, 11 } },
	b = { { 101, -24, 7, 101, 24 }, { -101, 24, 7, -101, -24 }, { -36, 100, 7, 36, 100 }, { 36, -100, 7, -36, -100 }, { 0, -20, 7, 0, 20 }, { 48, 0, 9 }, { -48, 0, 9 } },
}
local MAXV = 420
ns.MURMEL = { isle = ISLE, rad = RAD, rock = ROCK, max = MAXV }
-- nächster Punkt eines Hindernisses zu (x, y)
local function nearest(o, x, y)
	if not o[4] then return o[1], o[2] end
	local dx, dy = o[4] - o[1], o[5] - o[2]
	local t = ((x - o[1]) * dx + (y - o[2]) * dy) / (dx * dx + dy * dy)
	if t < 0 then t = 0 elseif t > 1 then t = 1 end
	return o[1] + t * dx, o[2] + t * dy
end
-- Wildnis: jede Partie eine andere Insel, aus der Partienummer gewürfelt und deshalb auf beiden Seiten gleich
local function wild(id, room)
	local s = 11
	for i = 1, #id do s = (s * 131 + id:byte(i)) % 2147483646 end
	s = s + 1
	local function rnd(a, b) s = (s * 16807) % 2147483647 return a + math.floor(s / 1000) % (b - a + 1) end
	local obs = {}
	if rnd(1, 2) == 1 then obs[1] = { 0, 0, rnd(11, 16) } else local x, y = rnd(-26, 26), rnd(8, 24) obs[1] = { -x, -y, 7, x, y } end
	local function gap(a, b) -- grober Abstand zweier Hindernisse über ein paar Punkte
		local best = 1e9
		for i = 0, 4 do
			local x, y = a[1], a[2]
			if a[4] then x, y = a[1] + (a[4] - a[1]) * i / 4, a[2] + (a[5] - a[2]) * i / 4 end
			local u, v = nearest(b, x, y)
			local d = math.sqrt((x - u) * (x - u) + (y - v) * (y - v)) - a[3] - b[3]
			if d < best then best = d end
		end
		return best
	end
	local want = rnd(2, 3)
	for _ = 1, 60 do
		if #obs >= 1 + want * 2 then break end
		local x, y, o = rnd(24, 100), rnd(-40, 40), nil
		if rnd(1, 3) == 1 then o = { x, y, rnd(9, 13) }
		else
			local u, v = rnd(-26, 26), rnd(-26, 26)
			o = { x, y, 7, x + u, y + v }
			if u * u + v * v < 400 or y + v > 42 or y + v < -42 or x + u < 10 then o = nil end
		end
		if o then
			local fine = true
			local e = o[4] or x
			local f = o[5] or y
			if x * x + y * y > 101 * 101 or e * e + f * f > 101 * 101 then fine = false end
			local twin = { -o[1], -o[2], o[3], o[4] and -o[4], o[5] and -o[5] }
			-- zwischen zwei Hindernissen muss eine Murmel durchpassen
			if gap(o, twin) < room then fine = false end
			for _, p in ipairs(obs) do if gap(o, p) < room or gap(p, o) < room then fine = false end end
			-- den Murmeln nicht auf die Füße bauen
			for _, p in ipairs({ { 54, 62 }, { 18, 78 }, { -18, 78 }, { -54, 62 } }) do
				for _, q in ipairs({ o, twin }) do
					local u, v = nearest(q, p[1], p[2])
					if (p[1] - u) * (p[1] - u) + (p[2] - v) * (p[2] - v) < (RAD + q[3] + 3) * (RAD + q[3] + 3) then fine = false end
				end
			end
			if fine then obs[#obs + 1] = o obs[#obs + 1] = twin end
		end
	end
	return obs
end
ns.MurmelWild, ns.MurmelMaps, ns.MurmelNearest = wild, MAPS, nearest
local function simulate(balls, obs, idx, vx, vy, record)
	local n = #balls
	local X, Y, VX, VY, on = {}, {}, {}, {}, {}
	for i = 1, n do X[i], Y[i], VX[i], VY[i], on[i] = balls[i].x, balls[i].y, 0, 0, balls[i].on end
	VX[idx], VY[idx] = vx, vy
	local frames, hits, falls = {}, {}, {}
	local step = 0
	local moving = true
	while moving and step < 1200 do
		step = step + 1
		moving = false
		for i = 1, n do
			if on[i] and (VX[i] ~= 0 or VY[i] ~= 0) then
				moving = true
				X[i], Y[i] = X[i] + VX[i] * DT, Y[i] + VY[i] * DT
				local s = math.sqrt(VX[i] * VX[i] + VY[i] * VY[i])
				local s2 = s - FRICTION * DT
				if s2 <= 1 then VX[i], VY[i] = 0, 0 else VX[i], VY[i] = VX[i] * s2 / s, VY[i] * s2 / s end
				if X[i] * X[i] + Y[i] * Y[i] > ISLE * ISLE then
					on[i] = false
					falls[i] = { step = step, x = X[i], y = Y[i], vx = VX[i], vy = VY[i] }
				end
				if on[i] then for _, o in ipairs(obs) do
					local ox, oy = nearest(o, X[i], Y[i])
					local ux, uy, R0 = X[i] - ox, Y[i] - oy, RAD + o[3]
					local d2 = ux * ux + uy * uy
					if d2 < R0 * R0 and d2 > 0 then
						local d = math.sqrt(d2)
						local nx, ny = ux / d, uy / d
						local p = VX[i] * nx + VY[i] * ny
						if p < 0 then
							VX[i], VY[i] = VX[i] - 1.9 * p * nx, VY[i] - 1.9 * p * ny
							hits[#hits + 1] = step
						end
						X[i], Y[i] = ox + nx * R0, oy + ny * R0
					end
				end end
			end
		end
		for i = 1, n - 1 do
			if on[i] then
				for j = i + 1, n do
					if on[j] then
						local dx, dy = X[j] - X[i], Y[j] - Y[i]
						local d2 = dx * dx + dy * dy
						if d2 < 4 * RAD * RAD and d2 > 0 then
							local d = math.sqrt(d2)
							local nx, ny = dx / d, dy / d
							local p = (VX[i] - VX[j]) * nx + (VY[i] - VY[j]) * ny
							if p > 0 then
								p = p * 0.97
								VX[i], VY[i] = VX[i] - p * nx, VY[i] - p * ny
								VX[j], VY[j] = VX[j] + p * nx, VY[j] + p * ny
								hits[#hits + 1] = step
							end
							local o = (2 * RAD - d) / 2
							X[i], Y[i] = X[i] - nx * o, Y[i] - ny * o
							X[j], Y[j] = X[j] + nx * o, Y[j] + ny * o
						end
					end
				end
			end
		end
		if #obs > 1 then -- wer von einer Murmel in eine Mauer gedrückt wird, bleibt davor liegen
			for i = 1, n do
				if on[i] then
					for _, o in ipairs(obs) do
						local ox, oy = nearest(o, X[i], Y[i])
						local ux, uy, R0 = X[i] - ox, Y[i] - oy, RAD + o[3]
						local d2 = ux * ux + uy * uy
						if d2 < R0 * R0 and d2 > 0 then
							local d = math.sqrt(d2)
							X[i], Y[i] = ox + ux / d * R0, oy + uy / d * R0
						end
					end
				end
			end
		end
		if record and step % 2 == 0 then
			local f = {}
			for i = 1, n do f[i * 2 - 1], f[i * 2] = on[i] and X[i] or false, Y[i] end
			frames[#frames + 1] = f
		end
	end
	for i = 1, n do X[i], Y[i] = math.floor(X[i] * 8 + 0.5) / 8, math.floor(Y[i] * 8 + 0.5) / 8 end
	return X, Y, on, frames, hits, falls
end
local function parseShot(mv)
	local i, x, y = tostring(mv):match("^(%d+),(%-?%d+),(%-?%d+)$")
	return tonumber(i), tonumber(x), tonumber(y)
end
local function count(m)
	local c = { 0, 0 }
	for _, b in ipairs(m.balls) do if b.on then c[b.o] = c[b.o] + 1 end end
	return c
end
R.murmel = {
	init = function(m)
		m.balls = {}
		for side = 1, 2 do
			local o = side == 1 and m.beg or 3 - m.beg
			local s = side == 1 and -1 or 1
			for _, p in ipairs({ { -54, 62 }, { -18, 78 }, { 18, 78 }, { 54, 62 } }) do
				table.insert(m.balls, { x = p[1] * -s, y = p[2] * s, o = o, on = true })
			end
		end
		m.obs = m.mode == "y" and wild(m.rnd, 40) or m.mode == "z" and wild(m.rnd, 2 * RAD + 3) or MAPS[m.mode] or {}
		m.score = { 4, 4 }
	end,
	check = function(m, who, mv)
		local i, x, y = parseShot(mv)
		local b = i and m.balls[i]
		return b and b.on and b.o == who and x * x + y * y <= (MAXV + 2) * (MAXV + 2) and x * x + y * y > 100
	end,
	apply = function(m, who, mv)
		local i, x, y = parseShot(mv)
		local X, Y, on, frames, hits, falls = simulate(m.balls, m.obs, i, x, y, true)
		local sum = 0
		for k, b in ipairs(m.balls) do
			b.x, b.y, b.on = X[k], Y[k], on[k]
			if b.on then sum = (sum * 31 + b.x * 8 + b.y * 64 + 99991) % 1000003 end
		end
		m.sum = string.format("%.0f", sum)
		local info = { frames = frames, hits = hits, falls = falls, time = #frames / 60 + 0.4 }
		local c = count(m)
		m.score = c
		local me, op = c[who], c[3 - who]
		if me == 0 and op == 0 then return info, 0 end
		if op == 0 then return info, 1 end
		if me == 0 then return info, -1 end
		if m.moves >= 40 then return info, (me > op and 1) or (me < op and -1) or 0 end
		return info
	end,
	bot = function(m)
		local mine, theirs = {}, {}
		for i, b in ipairs(m.balls) do if b.on then table.insert(b.o == 2 and mine or theirs, i) end end
		local best, pick
		local soft = easy(m)
		for k = 1, soft and 2 or 7 do
			local i, j = mine[math.random(#mine)], theirs[math.random(#theirs)]
			local a, b = m.balls[i], m.balls[j]
			local miss = soft and 46 or 18
			local dx, dy = b.x - a.x + (math.random() - 0.5) * miss, b.y - a.y + (math.random() - 0.5) * miss
			-- auch mal über die Bande versuchen
			if #m.obs > 0 and k % 3 == 0 then dx, dy = math.random() - 0.5, math.random() - 0.5 end
			local d = math.sqrt(dx * dx + dy * dy)
			local v = MAXV * (soft and 0.45 + math.random() * 0.4 or 0.6 + math.random() * 0.38)
			local x, y = math.floor(dx / d * v), math.floor(dy / d * v)
			local _, _, on = simulate(m.balls, m.obs, i, x, y)
			local s = math.random() * 0.9
			for k, q in ipairs(m.balls) do if q.on and not on[k] then s = s + (q.o == 1 and 1 or -1.3) end end
			if not best or s > best then best, pick = s, i .. "," .. x .. "," .. y end
		end
		return pick
	end,
}

---------------------------------------------------------------- Schiebekiste (5 x 5, Zeile 1 = oben)
local function nextRand(m) m.seed = (m.seed * 16807) % 2147483647 return m.seed end
local function newTile(m)
	m.tid = m.tid + 1
	return { id = m.tid, s = math.floor(nextRand(m) / 1000) % 6 + 1 }
end
local function copy(g) local c = {} for i = 1, 25 do c[i] = g[i] end return c end
local function gravity(g)
	local moved = false
	for c = 1, 5 do
		local w = 5
		for r = 5, 1, -1 do
			local t = g[(r - 1) * 5 + c]
			if t then
				if r ~= w then g[(w - 1) * 5 + c], g[(r - 1) * 5 + c] = t, nil moved = true end
				w = w - 1
			end
		end
	end
	return moved
end
local function matches(g)
	local hit, pts = {}, 0
	local function run(cells)
		if #cells >= 3 then
			pts = pts + (#cells == 3 and 10 or #cells == 4 and 20 or 40)
			for _, i in ipairs(cells) do hit[i] = true end
		end
	end
	for a = 1, 5 do
		for dir = 1, 2 do
			local cur = {}
			for b = 1, 5 do
				local i = dir == 1 and (a - 1) * 5 + b or (b - 1) * 5 + a
				if g[i] and cur[1] and g[cur[1]].s == g[i].s then cur[#cur + 1] = i
				else run(cur) cur = g[i] and { i } or {} end
			end
			run(cur)
		end
	end
	return pts, hit
end
local function push(g, tile, mv)
	local side, k = mv:sub(1, 1), tonumber(mv:sub(2))
	local carry, out = tile, nil
	for n = 1, 5 do
		local i
		if side == "L" then i = (k - 1) * 5 + n elseif side == "R" then i = (k - 1) * 5 + 6 - n else i = (n - 1) * 5 + k end
		local old = g[i]
		g[i] = carry
		carry = old
		if not carry then break end
	end
	out = carry
	return out
end
-- steps: Momentaufnahmen für die Animation
local function settle(g, steps)
	local total, chain = 0, 0
	if gravity(g) and steps then steps[#steps + 1] = { g = copy(g) } end
	while true do
		local pts, hit = matches(g)
		if pts == 0 then return total, chain end
		chain = chain + 1
		total = total + pts * chain
		if steps then steps[#steps + 1] = { g = copy(g), hit = hit, pts = pts * chain, chain = chain } end
		for i in pairs(hit) do g[i] = nil end
		gravity(g)
		if steps then steps[#steps + 1] = { g = copy(g) } end
	end
end
R.schub = {
	init = function(m)
		local s = 7
		for i = 1, #m.rnd do s = (s * 131 + m.rnd:byte(i)) % 2147483646 end
		m.seed, m.tid, m.g, m.queue, m.score = s + 1, 0, {}, {}, { 0, 0 }
		for i = 16, 25 do
			repeat
				m.g[i] = newTile(m)
			until matches(m.g) == 0
		end
		for i = 1, 3 do m.queue[i] = newTile(m) end
		m.goal = m.mode == "l" and 120 or 60
	end,
	check = function(_, _, mv) return tostring(mv):match("^[LRT][1-5]$") ~= nil end,
	apply = function(m, who, mv)
		local tile = table.remove(m.queue, 1)
		m.queue[3] = newTile(m)
		local out = push(m.g, tile, mv)
		local steps = { { g = copy(m.g), out = out, enter = tile, side = mv } }
		local pts = settle(m.g, steps)
		m.score[who] = m.score[who] + pts
		local info = { steps = steps, pts = pts, time = #steps * 0.27 + 0.2 }
		if m.score[who] >= m.goal then return info, 1 end
		if m.moves >= 100 then
			local a, b = m.score[who], m.score[3 - who]
			return info, (a > b and 1) or (a < b and -1) or 0
		end
		return info
	end,
	bot = function(m)
		local best, pick
		for _, s in ipairs({ "L", "R", "T" }) do
			for k = 1, 5 do
				local g = copy(m.g)
				push(g, m.queue[1], s .. k)
				local v = settle(g) + math.random() * (easy(m) and 34 or 15)
				-- nichts für den Gegner vorbereiten
				if not easy(m) and math.random() < 0.5 then
					local top = 0
					for _, s2 in ipairs({ "L", "R", "T" }) do
						for k2 = 1, 5 do
							local h = copy(g)
							push(h, m.queue[2], s2 .. k2)
							top = math.max(top, (settle(h)))
						end
					end
					v = v - top * 0.7
				end
				if not best or v > best then best, pick = v, s .. k end
			end
		end
		return pick
	end,
}

---------------------------------------------------------------- Schach
-- 1 bis 6: Bauer, Springer, Läufer, Turm, Dame, König von Weiß (= Beginner), 7 bis 12: Schwarz.
-- Feld 1 = a8, Feld 64 = h1.
local function sideOf(v) return v <= 6 and 1 or 2 end
ns.ChessSide = sideOf
local KNIGHT = { { -2, -1 }, { -2, 1 }, { -1, -2 }, { -1, 2 }, { 1, -2 }, { 1, 2 }, { 2, -1 }, { 2, 1 } }
local STRAIGHT = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
local ALL = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }
local function sq(r, c) if r >= 1 and r <= 8 and c >= 1 and c <= 8 then return (r - 1) * 8 + c end end

local function attacked(b, i, by)
	local r, c = math.floor((i - 1) / 8) + 1, (i - 1) % 8 + 1
	local o = by == 1 and 0 or 6
	local pr = by == 1 and 1 or -1 -- weiße Bauern schlagen nach oben, stehen also eine Zeile tiefer
	for dc = -1, 1, 2 do
		local s = sq(r + pr, c + dc)
		if s and b[s] == 1 + o then return true end
	end
	for _, d in ipairs(KNIGHT) do
		local s = sq(r + d[1], c + d[2])
		if s and b[s] == 2 + o then return true end
	end
	for k, d in ipairs(ALL) do
		local x, y, n = r + d[1], c + d[2], 1
		local s = sq(x, y)
		while s do
			local v = b[s]
			if v then
				if sideOf(v) == by then
					local t = v - o
					if t == 5 or (t == 4 and k <= 4) or (t == 3 and k > 4) or (t == 6 and n == 1) then return true end
				end
				break
			end
			x, y, n = x + d[1], y + d[2], n + 1
			s = sq(x, y)
		end
	end
	return false
end
local function kingAt(b, side)
	local k = side == 1 and 6 or 12
	for i = 1, 64 do if b[i] == k then return i end end
end

local function chessGen(S, side, capsOnly)
	local b, list = S.b, {}
	local o = side == 1 and 0 or 6
	local function add(f, t, x) x = x or {} x.f, x.t = f, t list[#list + 1] = x end
	for i = 1, 64 do
		local v = b[i]
		if v and sideOf(v) == side then
			local t = v - o
			local r, c = math.floor((i - 1) / 8) + 1, (i - 1) % 8 + 1
			if t == 1 then
				local d = side == 1 and -1 or 1
				local last = side == 1 and 1 or 8
				local function pawn(to, x)
					if math.floor((to - 1) / 8) + 1 == last then
						for _, p in ipairs({ "q", "r", "b", "n", S.anti and "k" }) do if p then add(i, to, { p = p }) end end
					else add(i, to, x) end
				end
				local s = sq(r + d, c)
				if s and not b[s] and not capsOnly then
					pawn(s)
					local s2 = r == (side == 1 and 7 or 2) and sq(r + 2 * d, c)
					if s2 and not b[s2] then add(i, s2, { dbl = s }) end
				end
				for dc = -1, 1, 2 do
					local q = sq(r + d, c + dc)
					if q then
						if b[q] and sideOf(b[q]) ~= side then pawn(q)
						elseif q == S.ep then add(i, q, { ep = sq(r, c + dc) }) end
					end
				end
			elseif t == 2 or t == 6 then
				for _, d in ipairs(t == 2 and KNIGHT or ALL) do
					local s = sq(r + d[1], c + d[2])
					if s and ((b[s] and sideOf(b[s]) ~= side) or (not b[s] and not capsOnly)) then add(i, s) end
				end
				if t == 6 and not S.anti and not capsOnly and i == (side == 1 and 61 or 5) then
					local e = 3 - side
					if S.cr[side * 2 - 1] and b[i + 3] == 4 + o and not b[i + 1] and not b[i + 2]
						and not attacked(b, i, e) and not attacked(b, i + 1, e) then add(i, i + 2, { rf = i + 3, rt = i + 1 }) end
					if S.cr[side * 2] and b[i - 4] == 4 + o and not b[i - 1] and not b[i - 2] and not b[i - 3]
						and not attacked(b, i, e) and not attacked(b, i - 1, e) then add(i, i - 2, { rf = i - 4, rt = i - 1 }) end
				end
			else
				local from, to = t == 3 and 5 or 1, t == 4 and 4 or 8
				for k = from, to do
					local d = ALL[k]
					local x, y = r + d[1], c + d[2]
					local s = sq(x, y)
					while s do
						if b[s] then
							if sideOf(b[s]) ~= side then add(i, s) end
							break
						end
						if not capsOnly then add(i, s) end
						x, y = x + d[1], y + d[2]
						s = sq(x, y)
					end
				end
			end
		end
	end
	return list
end
local PROMO = { q = 5, r = 4, b = 3, n = 2, k = 6 }
local CORNER = { [61] = { 1, 2 }, [64] = { 1 }, [57] = { 2 }, [5] = { 3, 4 }, [8] = { 3 }, [1] = { 4 } }
local function chessDo(S, m)
	local b = S.b
	local u = { v = b[m.f], cap = b[m.t], ep = S.ep, cr = S.cr }
	b[m.f] = nil
	b[m.t] = m.p and PROMO[m.p] + (u.v > 6 and 6 or 0) or u.v
	if m.ep then u.epv = b[m.ep] b[m.ep] = nil end
	if m.rf then b[m.rt], b[m.rf] = b[m.rf], nil end
	S.ep = m.dbl
	if CORNER[m.f] or CORNER[m.t] then
		S.cr = { u.cr[1], u.cr[2], u.cr[3], u.cr[4] }
		for _, i in ipairs({ m.f, m.t }) do for _, k in ipairs(CORNER[i] or {}) do S.cr[k] = false end end
	end
	return u
end
local function chessUndo(S, m, u)
	local b = S.b
	b[m.f], b[m.t] = u.v, u.cap
	if m.ep then b[m.ep] = u.epv end
	if m.rf then b[m.rf], b[m.rt] = b[m.rt], nil end
	S.ep, S.cr = u.ep, u.cr
end
local function chessLegal(S, side)
	if S.anti then -- Räuberschach: Schlagen ist Pflicht, der König ist eine normale Figur
		local caps = chessGen(S, side, true)
		local must = {}
		for _, m in ipairs(caps) do if S.b[m.t] or m.ep then must[#must + 1] = m end end
		return #must > 0 and must or chessGen(S, side)
	end
	local out = {}
	for _, m in ipairs(chessGen(S, side)) do
		local u = chessDo(S, m)
		if not attacked(S.b, kingAt(S.b, side), 3 - side) then out[#out + 1] = m end
		chessUndo(S, m, u)
	end
	return out
end
local function chessName(m) return m.f .. "-" .. m.t .. (m.p or "") end
local function mySide(m, who) return who == m.beg and 1 or 2 end
function ns.ChessMoves(m, who) return chessLegal(m.S, mySide(m, who)) end

local VALUE = { 100, 320, 330, 500, 900, 20000 }
local HILL = { [28] = true, [29] = true, [36] = true, [37] = true }
local BONUS = {} -- je Figur und Feld: Mitte und Entwicklung belohnen
for t = 1, 6 do
	BONUS[t] = {}
	for i = 1, 64 do
		local r, c = math.floor((i - 1) / 8) + 1, (i - 1) % 8 + 1
		local mid = 7 - math.abs(r - 4.5) - math.abs(c - 4.5)
		BONUS[t][i] = t == 1 and ((7 - r) * 5 + (c >= 4 and c <= 5 and (7 - r) * 6 or 0)) or t == 2 and mid * 8 or t == 3 and mid * 5
			or t == 4 and (r == 2 and 20 or 0) or t == 5 and mid * 1.5 or -mid * 7
	end
end
local function chessEval(b, side)
	local s = 0
	for i = 1, 64 do
		local v = b[i]
		if v then
			if v <= 6 then s = s + VALUE[v] + BONUS[v][i]
			else
				local r, c = math.floor((i - 1) / 8), (i - 1) % 8
				s = s - VALUE[v - 6] - BONUS[v - 6][(7 - r) * 8 + c + 1]
			end
		end
	end
	return side == 1 and s or -s
end
local function byCapture(b)
	return function(x, y) return (b[x.t] and VALUE[(b[x.t] - 1) % 6 + 1] - VALUE[(b[x.f] - 1) % 6 + 1] / 100 or 0) > (b[y.t] and VALUE[(b[y.t] - 1) % 6 + 1] - VALUE[(b[y.f] - 1) % 6 + 1] / 100 or 0) end
end
local function chessSearch(S, side, depth, alpha, beta)
	local quiet = depth <= 0
	if quiet then
		local v = chessEval(S.b, side)
		if v >= beta or depth <= -3 then return v end
		if v > alpha then alpha = v end
	end
	local list = chessGen(S, side, quiet)
	table.sort(list, byCapture(S.b))
	for _, m in ipairs(list) do
		if S.b[m.t] and (S.b[m.t] - 1) % 6 == 5 then return 19000 + depth end
		local u = chessDo(S, m)
		local v = (S.hill and (u.v == 6 or u.v == 12) and HILL[m.t]) and 15000 or -chessSearch(S, 3 - side, depth - 1, -beta, -alpha)
		chessUndo(S, m, u)
		if v > alpha then alpha = v end
		if alpha >= beta then return alpha end
	end
	return alpha
end
R.schach = {
	init = function(m)
		local b = {}
		for c, t in ipairs({ 4, 2, 3, 5, 6, 3, 2, 4 }) do
			b[c], b[8 + c], b[48 + c], b[56 + c] = t + 6, 7, 1, t
		end
		m.S = { b = b, cr = { true, true, true, true } }
		m.calm, m.seen = 0, {}
	end,
	check = function(m, who, mv)
		for _, l in ipairs(ns.ChessMoves(m, who)) do if chessName(l) == mv then return true end end
	end,
	apply = function(m, who, mv)
		local S, side, move = m.S, mySide(m, who), nil
		for _, l in ipairs(ns.ChessMoves(m, who)) do if chessName(l) == mv then move = l break end end
		local u = chessDo(S, move)
		local info = { from = move.f, to = move.t, taken = move.ep or (u.cap and move.t), rf = move.rf, rt = move.rt, piece = move.p and S.b[move.t] }
		m.last = { move.f, move.t }
		m.calm = ((u.v == 1 or u.v == 7) or u.cap) and 0 or m.calm + 1
		m.check = attacked(S.b, kingAt(S.b, 3 - side), side) and kingAt(S.b, 3 - side) or nil
		info.check = m.check ~= nil
		if m.mode == "h" and (u.v == 6 or u.v == 12) and HILL[move.t] then m.why = "König auf dem Hügel" return info, 1 end
		if #chessLegal(S, 3 - side) == 0 then
			m.why = m.check and "Schachmatt" or "Patt"
			return info, m.check and 1 or 0
		end
		-- Remis: 50 Züge, dreimal dieselbe Stellung, zu wenig Material
		local pos, heavy, minor = { 3 - side, S.ep or 0, tostring(S.cr[1]), tostring(S.cr[2]), tostring(S.cr[3]), tostring(S.cr[4]) }, false, 0
		for i = 1, 64 do
			local v = S.b[i]
			pos[#pos + 1] = v or "."
			local t = v and (v - 1) % 6 + 1
			if t == 1 or t == 4 or t == 5 then heavy = true elseif t == 2 or t == 3 then minor = minor + 1 end
		end
		local k = table.concat(pos, ",")
		m.seen[k] = (m.seen[k] or 0) + 1
		if m.seen[k] >= 3 then m.why = "Dreimal dieselbe Stellung" return info, 0 end
		if m.calm >= 100 then m.why = "50 Züge ohne Schlagen" return info, 0 end
		if not heavy and minor <= 1 and m.mode ~= "h" then m.why = "Zu wenig Figuren zum Matt" return info, 0 end
		return info
	end,
	bot = function(m)
		local side = mySide(m, 2)
		local S = { b = {}, cr = m.S.cr, ep = m.S.ep, hill = m.mode == "h" }
		for i = 1, 64 do S.b[i] = m.S.b[i] end
		local list = chessLegal(S, side)
		table.sort(list, byCapture(S.b))
		local best, pick = -1e9, list[1]
		local lazy = chance(0.25)
		for _, mv in ipairs(list) do
			local u = chessDo(S, mv)
			local v
			if S.hill and (u.v == 6 or u.v == 12) and HILL[mv.t] and not (easy(m) and chance(0.5)) then v = 1e6
			elseif attacked(S.b, kingAt(S.b, 3 - side), side) and #chessLegal(S, 3 - side) == 0 then v = 1e6
			elseif easy(m) or lazy then v = chessEval(S.b, side) + math.random() * (easy(m) and 260 or 60) -- schlägt gern, sieht aber die Antwort nicht
			else v = -chessSearch(S, 3 - side, 1, -1e9, -(best - 90)) + math.random() * 90 end
			chessUndo(S, mv, u)
			if v > best then best, pick = v, mv end
		end
		return chessName(pick)
	end,
	_test = function() return chessLegal, chessDo, chessUndo end,
}

---------------------------------------------------------------- Räuberschach
local LOAD = { 100, 260, 240, 420, 520, 300 }
local function antiEval(b, side)
	local s = 0
	for i = 1, 64 do
		local v = b[i]
		if v then local w = LOAD[(v - 1) % 6 + 1] s = s + (sideOf(v) == side and -w or w) end
	end
	return s
end
local budget = 0 -- begrenzt die Rechenzeit, damit das Spiel nie ruckelt
local function antiSearch(S, side, depth, alpha, beta)
	budget = budget - 1
	if budget < 0 then return antiEval(S.b, side) end
	local list = chessLegal(S, side)
	if #list == 0 then return 9000 + depth end -- nichts mehr da oder festgesetzt: gewonnen
	if depth <= 0 and (depth <= -4 or not S.b[list[1].t]) then return antiEval(S.b, side) + #list end
	for _, m in ipairs(list) do
		local u = chessDo(S, m)
		local v = -antiSearch(S, 3 - side, depth - 1, -beta, -alpha)
		chessUndo(S, m, u)
		if v > alpha then alpha = v end
		if alpha >= beta then return alpha end
	end
	return alpha
end
R.raub = {
	init = function(m) R.schach.init(m) m.S.anti = true end,
	check = R.schach.check,
	apply = function(m, who, mv)
		local S, side, move = m.S, mySide(m, who), nil
		for _, l in ipairs(ns.ChessMoves(m, who)) do if chessName(l) == mv then move = l break end end
		local u = chessDo(S, move)
		local info = { from = move.f, to = move.t, taken = move.ep or (u.cap and move.t), piece = move.p and S.b[move.t] }
		m.last = { move.f, move.t }
		m.calm = ((u.v == 1 or u.v == 7) or u.cap) and 0 or m.calm + 1
		local left = { 0, 0 }
		for i = 1, 64 do if S.b[i] then local s = sideOf(S.b[i]) left[s] = left[s] + 1 end end
		m.score = { left[mySide(m, 1)], left[mySide(m, 2)] }
		if left[side] == 0 then m.why = "Alle Figuren losgeworden" return info, 1 end
		if #chessLegal(S, 3 - side) == 0 then -- der Nächste kann nicht mehr ziehen und gewinnt damit
			m.why = left[3 - side] == 0 and "Alle Figuren losgeworden" or "Festgesetzt, das zählt als Sieg"
			return info, -1
		end
		if m.calm >= 80 then m.why = "40 Züge ohne Schlagen" return info, 0 end
		return info
	end,
	bot = function(m)
		local side = mySide(m, 2)
		local S = { b = {}, cr = m.S.cr, ep = m.S.ep, anti = true }
		for i = 1, 64 do S.b[i] = m.S.b[i] end
		local best, pick = -1e9, nil
		local list = chessLegal(S, side)
		if chance(easy(m) and 0.65 or 0.3) then return chessName(list[math.random(#list)]) end
		for _, mv in ipairs(list) do
			budget = (easy(m) and 200 or 900) / #list
			local u = chessDo(S, mv)
			local v = -antiSearch(S, 3 - side, easy(m) and 0 or 2, -1e9, 1e9) + math.random() * (easy(m) and 200 or 60)
			chessUndo(S, mv, u)
			if v > best then best, pick = v, mv end
		end
		return chessName(pick)
	end,
}
