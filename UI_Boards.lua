-- Stammtisch – UI_Boards: Vier gewinnt, Dame, Murmelrempler, Schiebekiste
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local PATH = ns.PATH .. "Textures\\"

---------------------------------------------------------------- Vier gewinnt
function UI.Boards.vier(tab)
	local bd = UI.Frame(tab, 264, 264)
	bd:SetPoint("TOP", 0, -146)
	local body = UI.Frame(bd, 10, 10)
	UI.Slice(body, 11, C.white, 1, "BACKGROUND", -1, -9, -9, -9, -9, "panel2")
	local back = UI.Tex(body, nil, "BACKGROUND", 0, UI.hex("140c08"), 1)
	back:SetAllPoints()
	local pit = UI.Frame(body, 10, 10)
	pit:SetAllPoints()
	pit:SetClipsChildren(true)
	local front = UI.Frame(body, 10, 10)
	front:SetAllPoints()
	front:SetFrameLevel(pit:GetFrameLevel() + 4)
	local cells, discs, wins, cols = {}, {}, {}, {}
	for i = 1, 63 do
		cells[i] = UI.Tex(front, "cell", "ARTWORK")
		discs[i] = UI.Piece(pit, 30, "disc1")
		discs[i]:Hide()
		wins[i] = UI.Tex(front, "ring", "OVERLAY", 0, C.white, 1)
	end
	local ghost = UI.Piece(bd, 30, "disc1")
	local bits = UI.Flying(front, front:GetFrameLevel() + 5) bits:SetPoint("CENTER", body, "BOTTOMLEFT")
	local S, n = 37, 7
	local hover
	local function mine() local m = ns.matches.vier return m and m.state == "play" and m.turn == 1 and m or nil end
	local function showGhost()
		local on = mine() and hover and hover <= n
		ghost:SetShown(on and true or false)
		if on then ghost:ClearAllPoints() ghost:SetPoint("BOTTOMLEFT", body, "TOPLEFT", (hover - 1) * S + 1, 10) end
	end
	for c = 1, 9 do
		local b = UI.Frame(bd, 10, 10, "Button")
		b:SetFrameLevel(front:GetFrameLevel() + 3)
		b:SetScript("OnEnter", function() hover = c showGhost() end)
		b:SetScript("OnLeave", function() hover = nil showGhost() end)
		b:SetScript("OnClick", function() ns.Play("vier", tostring(c)) showGhost() end)
		cols[c] = b
	end
	local function put(t, r, c, y) t:ClearAllPoints() t:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", (c - 1) * S, (r - 1) * S + (y or 0)) end
	function bd:Reset(m)
		n, S = m.cols, m.cols > 7 and 28.5 or 36
		body:SetSize(m.cols * S, m.rows * S)
		body:ClearAllPoints()
		body:SetPoint("BOTTOM", bd, "BOTTOM", 0, m.cols > 7 and 14 or 8)
		ghost:SetSize(S - 2, S - 2)
		for i = 1, 63 do
			local on = i <= m.cols * m.rows
			local r, c = math.floor((i - 1) / m.cols) + 1, (i - 1) % m.cols + 1
			cells[i]:SetShown(on)
			cells[i]:SetSize(S, S)
			if on then put(cells[i], r, c) end
			UI.Stop("vier" .. i) UI.Stop("vwin" .. i)
			discs[i]:Hide() wins[i]:Hide()
			discs[i]:SetSize(S, S)
		end
		for c = 1, 9 do
			cols[c]:SetShown(c <= n)
			cols[c]:SetSize(S, m.rows * S + 40)
			cols[c]:ClearAllPoints()
			cols[c]:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", (c - 1) * S, 0)
		end
		showGhost()
	end
	function bd:Place(m, who, info)
		local i = (info.row - 1) * m.cols + info.col
		local d = discs[i]
		d:Set(who == 1 and "disc1" or "disc2")
		d:Show()
		local h = (m.rows - info.row + 1) * S
		local dur = 0.26 + 0.045 * (m.rows - info.row)
		UI.Tween("vier" .. i, dur, h, 0, function(v) put(d, info.row, info.col, v) end, "bounce")
		if UI.Visible("vier") then C_Timer.After(dur * 0.58, function() ns.Sound("clack") bits:Burst((info.col - 0.5) * S, (info.row - 0.9) * S, 5, UI.FX.dust) bits:Burst((info.col - 0.5) * S, (info.row - 0.9) * S, 8, UI.FX.pop) end) end
		showGhost()
	end
	function bd:Win(line)
		for k, i in ipairs(line) do
			local w = wins[i]
			local r, c = math.floor((i - 1) / n) + 1, (i - 1) % n + 1
			UI.Tween("vwin" .. i, 0.3, 0.3, 1, function(v)
				w:Show()
				w:SetSize(S * v, S * v)
				w:ClearAllPoints()
				w:SetPoint("CENTER", body, "BOTTOMLEFT", (c - 0.5) * S, (r - 0.5) * S)
			end, "back", nil, 0.45 + k * 0.1)
			C_Timer.After(0.45 + k * 0.1, function() bits:Burst((c - 0.5) * S, (r - 0.5) * S, 9, UI.FX.star) end)
		end
	end
	function bd:Refresh() showGhost() end
	return bd
end

---------------------------------------------------------------- Dame
function UI.Boards.dame(tab)
	local T = 276
	local SQ, IN = T * 56 / 512, T * 32 / 512
	local bd = UI.Frame(tab, T, T)
	bd:SetPoint("TOP", 0, -148)
	
	local wood = UI.Tex(bd, "board", "BORDER")
	wood:SetAllPoints()
	local squares, pieces, at = {}, {}, {}
	local flip, path, options = false, nil, nil
	local bits = UI.Flying(bd, bd:GetFrameLevel() + 12) bits:SetPoint("CENTER", bd, "TOPLEFT")
	local function xy(i)
		if flip then i = 65 - i end
		return IN + ((i - 1) % 8 + 0.5) * SQ, -(IN + (math.floor((i - 1) / 8) + 0.5) * SQ)
	end
	local function setXY(p, x, y) p:ClearAllPoints() p:SetPoint("CENTER", bd, "TOPLEFT", x, y + 1) end
	local function mark()
		local m = ns.matches.dame
		local on = m and m.state == "play" and m.turn == 1
		options = on and ns.DameMoves(m, 1) or {}
		local forced = options[1] and options[1].taken and m.mode == "c"
		local can, goal = {}, {}
		for _, o in ipairs(options) do
			can[o.path[1]] = true
			if path and #o.path > #path then
				local ok = true
				for k = 1, #path do if o.path[k] ~= path[k] then ok = false end end
				if ok then goal[o.path[#path + 1]] = true end
			end
		end
		for i = 1, 64 do
			local s = squares[flip and 65 - i or i]
			local last = false
			if m and m.lastPath and not path then for _, l in ipairs(m.lastPath) do last = last or l == i end end
			local sel = path and path[#path] == i
			s.tint:SetShown((sel or last) and true or false)
			s.tint:SetVertexColor(1, 0.85, 0.35, sel and 0.65 or 0.3)
			s.dot:SetShown(goal[i] or false)
			s.ring:SetShown((forced and can[i] and not path) or false)
		end
	end
	for s = 1, 64 do
		local b = UI.Frame(bd, SQ, SQ, "Button")
		b:SetPoint("CENTER", bd, "TOPLEFT", IN + ((s - 1) % 8 + 0.5) * SQ, -(IN + (math.floor((s - 1) / 8) + 0.5) * SQ))
		b:SetFrameLevel(bd:GetFrameLevel() + 1)
		b.tint = UI.Tex(b, nil, "BACKGROUND", 0, C.gold, 0.5) b.tint:SetAllPoints() b.tint:Hide()
		local top = UI.Frame(b, SQ, SQ)
		top:SetPoint("CENTER")
		top:SetFrameLevel(bd:GetFrameLevel() + 8)
		b.dot = UI.Tex(top, "round", "ARTWORK", 0, C.green, 0.95) b.dot:SetSize(13, 13) b.dot:SetPoint("CENTER") b.dot:Hide()
		b.ring = UI.Tex(top, "ring", "ARTWORK", 0, C.gold, 1) b.ring:SetSize(SQ + 1, SQ + 1) b.ring:SetPoint("CENTER", 0, 1) b.ring:Hide()
		b:SetScript("OnClick", function()
			local i = flip and 65 - s or s
			local m = ns.matches.dame
			if not m or m.state ~= "play" or m.turn ~= 1 or GetTime() < (m.wait or 0) then return end
			if path then
				local next_, full = false, nil
				for _, o in ipairs(options) do
					local ok = #o.path > #path
					for k = 1, #path do if ok and o.path[k] ~= path[k] then ok = false end end
					if ok and o.path[#path + 1] == i then
						next_ = true
						if #o.path == #path + 1 then full = o end
					end
				end
				if next_ then
					path[#path + 1] = i
					if full then
						local mv = table.concat(path, "-")
						path = nil
						ns.Play("dame", mv)
					else -- Mehrfachschlag: Stein schon mal mitnehmen, nächstes Ziel wählen
						local p = at[path[1]]
						setXY(p, xy(i))
						ns.Sound("clack")
						mark()
					end
					return
				end
				if #path > 1 then setXY(at[path[1]], xy(path[1])) end
			end
			path = nil
			for _, o in ipairs(options) do if o.path[1] == i then path = { i } break end end
			if path then ns.Sound("tap")
			elseif ns.DameOwner(m.board[i]) == 1 and options[1] and options[1].taken and m.mode == "c" then
				ns.Fire("NOTICE", "Schlagzwang: Einer der markierten Steine muss schlagen.")
			end
			mark()
		end)
		squares[s] = b
	end
	for k = 1, 24 do
		local p = UI.Frame(bd, SQ, SQ)
		p.lv = bd:GetFrameLevel() + 3
		p:SetFrameLevel(p.lv)
		p.t = UI.Piece(p, SQ * 0.96, "man1")
		p.t:SetPoint("CENTER")
		pieces[k] = p
	end
	function bd:Reset(m)
		flip, path, at = m.beg == 2, nil, {}
		local n = 0
		for i = 1, 64 do
			local v = m.board[i]
			if v then
				n = n + 1
				local p = pieces[n]
				at[i] = p
				UI.Stop("man" .. n) UI.Stop("die" .. n)
				p.n = n
				p.side = ns.DameOwner(v)
				p.t:Set((v > 2 and "king" or "man") .. p.side)
				p:SetAlpha(1) p:SetSize(SQ, SQ) p:Show()
				setXY(p, xy(i))
			end
		end
		for k = n + 1, 24 do pieces[k]:Hide() end
		mark()
	end
	function bd:Place(m, who, info)
		path = nil
		local list = info.path
		local p = at[list[1]]
		at[list[1]] = nil
		at[list[#list]] = p
		local segs = #list - 1
		p:SetFrameLevel(p.lv + 2)
		UI.Tween("man" .. p.n, 0.22 * segs, 0, segs, function(v)
			local k = math.min(segs, math.floor(v) + 1)
			local x1, y1 = xy(list[k])
			local x2, y2 = xy(list[k + 1])
			local f = math.min(1, v - (k - 1))
			setXY(p, UI.lerp(x1, x2, f), UI.lerp(y1, y2, f) + math.sin(f * math.pi) * (info.taken and 9 or 3))
		end, "linear", function()
			p:SetFrameLevel(p.lv)
			local x, y = xy(list[#list])
			if info.king then
				p.t:Set("king" .. p.side)
				UI.Tween("man" .. p.n, 0.35, 0.2, 1, function(v) p.t:SetSize(SQ * 0.96 * v, SQ * 0.96 * v) end, "back")
				ns.Sound("gem") bits:Burst(x, y, 16, UI.FX.star)
			elseif UI.Visible("dame") then ns.Sound("clack") end
		end)
		for i in pairs(info.taken or {}) do
			local q = at[i]
			at[i] = nil
			if q then
				local x, y = xy(i)
				C_Timer.After(0.16 * segs, function() bits:Burst(x, y, 12, UI.FX.pop) bits:Burst(x, y, 7, UI.FX.chip) bits:Burst(x, y, 2, UI.FX.dust) end)
				UI.Tween("die" .. q.n, 0.3, 1, 0, function(v) q:SetAlpha(v) end, "out", function() q:Hide() end, 0.16 * segs)
			end
		end
		mark()
	end
	function bd:Refresh() mark() end
	function bd:Prompt(m)
		local o = ns.DameMoves(m, 1)
		return o[1] and o[1].taken and m.mode == "c" and "Du musst schlagen!" or "Du bist dran"
	end
	return bd
end

---------------------------------------------------------------- Murmelrempler
function UI.Boards.murmel(tab)
	local P = ns.MURMEL
	local K = 1.1 -- Bildschirmgröße je Spieleinheit
	local bd = UI.Frame(tab, W, 280)
	bd:SetPoint("TOP", 0, -146)
	local sh = UI.Tex(bd, "shadow", "BACKGROUND", 0, C.black, 0.4)
	sh:SetSize(370, 330)
	sh:SetPoint("CENTER", 0, -14)
	local isle = UI.Tex(bd, "island", "BORDER")
	local T = P.isle * K * 512 / 238
	isle:SetSize(T, T)
	isle:SetPoint("CENTER", 0, -T * 11.5 / 512)
	local flip, anim, aim = 1, nil, nil
	-- Felsen und Mauern: Steine aus dem Spiel, eine Mauer ist eine dichte Reihe davon
	local stones, used = {}, 0
	local function stone(x, y, r)
		used = used + 1
		local s = stones[used]
		if not s then
			s = UI.Frame(bd, 10, 10)
			s.s = UI.Tex(s, "shadow", "BACKGROUND", 0, C.black, 0.5) s.s:SetPoint("CENTER", 1, -4)
			s.p = UI.Piece(s, 20, "stone") s.p:SetPoint("CENTER")
			stones[used] = s
		end
		local d = r * 2.12 * K
		s:SetSize(d, d) s.p:SetSize(d) s.s:SetSize(d * 1.7, d * 1.5)
		s:SetFrameLevel(bd:GetFrameLevel() + 2)
		s:ClearAllPoints() s:SetPoint("CENTER", bd, "CENTER", x * K * flip, y * K * flip)
		s:Show()
	end
	local function build(obs)
		used = 0
		for _, o in ipairs(obs) do
			if o[4] then
				local dx, dy = o[4] - o[1], o[5] - o[2]
				local n = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy) / (o[3] * 1.6)))
				for i = 0, n do stone(o[1] + dx * i / n, o[2] + dy * i / n, o[3]) end
			else stone(o[1], o[2], o[3]) end
		end
		for i = used + 1, #stones do stones[i]:Hide() end
	end
	local balls, dots = {}, {}
	local bits = UI.Flying(bd, bd:GetFrameLevel() + 11) bits:SetPoint("CENTER")
	local over = UI.Frame(bd, 10, 10)
	over:SetPoint("CENTER")
	over:SetFrameLevel(bd:GetFrameLevel() + 12)
	for i = 1, 9 do dots[i] = UI.Tex(over, "round", "ARTWORK", 0, C.white, 1) dots[i]:Hide() end
	local function setBall(b, x, y)
		if b.x then
			b.rot = (b.rot + ((x - b.x) + (y - b.y)) * 0.045) % (2 * math.pi)
			b.t:Rotate(b.rot)
		end
		b.x, b.y = x, y
		b:ClearAllPoints()
		b:SetPoint("CENTER", bd, "CENTER", x * K * flip, y * K * flip)
	end
	local function hideAim() for i = 1, 9 do dots[i]:Hide() end aim = nil end
	local function vector()
		local x, y = GetCursorPosition()
		local s = bd:GetEffectiveScale() * K
		local dx, dy = (aim.x - x) / s, (aim.y - y) / s
		local d = math.sqrt(dx * dx + dy * dy)
		if d < 7 then return end
		local f = math.min(1, d / 85)
		return dx / d, dy / d, f
	end
	for i = 1, 8 do
		local b = UI.Frame(bd, P.rad * 2 * K, P.rad * 2 * K, "Button")
		b:SetFrameLevel(bd:GetFrameLevel() + 5)
		b.rot = i
		b.s = UI.Tex(b, "shadow", "BACKGROUND", 0, C.black, 0.55) b.s:SetSize(P.rad * 3.5 * K, P.rad * 3.1 * K) b.s:SetPoint("CENTER", 2, -5)
		b.halo = UI.Tex(b, "glow", "BACKGROUND", 1, C.white, 0) b.halo:SetSize(P.rad * 4.4 * K, P.rad * 4.4 * K) b.halo:SetPoint("CENTER")
		b.t = UI.Piece(b, P.rad * 2 * K, "marble1") b.t:SetPoint("CENTER")
		b:SetScript("OnMouseDown", function(_, btn)
			local m = ns.matches.murmel
			if btn ~= "LeftButton" or anim or not m or m.state ~= "play" or m.turn ~= 1 or m.balls[i].o ~= 1 then return end
			local x, y = GetCursorPosition()
			aim = { i = i, x = x, y = y }
		end)
		balls[i] = b
	end
	local function release()
		local a = aim
		local dx, dy, f = vector()
		hideAim()
		if dx and a then
			local v = P.max * f * flip
			ns.Play("murmel", a.i .. "," .. math.floor(dx * v + 0.5) .. "," .. math.floor(dy * v + 0.5))
		end
	end
	local time = 0
	bd:SetScript("OnUpdate", function(_, dt)
		time = time + dt
		local m = ns.matches.murmel
		if not m then return end
		local ready = m.state == "play" and m.turn == 1 and not anim
		for i, b in ipairs(balls) do
			b.halo:SetVertexColor(1, 1, 0.75, ready and m.balls[i].o == 1 and (0.55 + 0.25 * math.sin(time * 4)) or 0)
		end
		if aim then
			if not ready or not IsMouseButtonDown("LeftButton") then
				if ready then release() else hideAim() end
			else
				local dx, dy, f = vector()
				local b = balls[aim.i]
				for k = 1, 9 do
					local on = dx and k <= math.ceil(f * 9)
					dots[k]:SetShown(on and true or false)
					if on then
						local r = P.rad * K + 4 + k * 10
						dots[k]:ClearAllPoints()
						dots[k]:SetPoint("CENTER", bd, "CENTER", b.x * K * flip + dx * r, b.y * K * flip + dy * r)
						dots[k]:SetSize(10 - k * 0.6, 10 - k * 0.6)
						dots[k]:SetVertexColor(1, 1 - f * k / 9 * 0.75, 1 - f * k / 9, 1)
					end
				end
			end
		end
		if anim then
			anim.t = anim.t + dt
			local n = math.min(#anim.frames, math.floor(anim.t * 60) + 1)
			local fr = anim.frames[n]
			for i, b in ipairs(balls) do
				local fall = anim.falls[i]
				if fr[i * 2 - 1] then setBall(b, fr[i * 2 - 1], fr[i * 2])
				elseif fall then
					local since = math.max(0, anim.t - fall.step / 120)
					local v = math.max(0, 1 - since / 0.4)
					if not fall.done then
						fall.done = true
						b:SetFrameLevel(bd:GetFrameLevel() + 1)
						if UI.Visible("murmel") then ns.Sound("fall") UI.Shake() end
						bits:Burst(fall.x * K * flip, fall.y * K * flip, 14, UI.FX.splash) bits:Burst(fall.x * K * flip, fall.y * K * flip, 3, UI.FX.fume)
					end
					setBall(b, fall.x + fall.vx * math.min(since, 0.4) * 0.5, fall.y + fall.vy * math.min(since, 0.4) * 0.5)
					local s = math.max(1, P.rad * 2 * K * (0.3 + 0.7 * v))
					b:SetSize(s, s) b.t:SetSize(s)
					b:SetAlpha(v)
					if v == 0 then b:Hide() end
				end
			end
			local h = anim.hits[anim.h]
			if h and anim.t >= h / 120 then
				if UI.Visible("murmel") and anim.t - (anim.lastHit or -1) > 0.05 then ns.Sound("clack") anim.lastHit = anim.t end
				-- Funken, wo sich gerade zwei am nächsten sind
				local best, px, py
				for i = 1, #balls do for j = i + 1, #balls do
					local x1, y1, x2, y2 = fr[i * 2 - 1], fr[i * 2], fr[j * 2 - 1], fr[j * 2]
					if x1 and x2 then local d = (x1 - x2) ^ 2 + (y1 - y2) ^ 2 if not best or d < best then best, px, py = d, (x1 + x2) / 2, (y1 + y2) / 2 end end
				end end
				if best and best < (P.rad * 2.6) ^ 2 then bits:Burst(px * K * flip, py * K * flip, 9, UI.FX.pop) end
				anim.h = anim.h + 1
			end
			if anim.t > #anim.frames / 60 + 0.4 then anim = nil end
		end
	end)
	function bd:Reset(m)
		flip, anim = m.beg == 2 and -1 or 1, nil
		hideAim()
		build(m.obs)
		for i, b in ipairs(balls) do
			b.x = nil
			b.t:Set(m.balls[i].o == 1 and "marble1" or "marble2")
			b:SetSize(P.rad * 2 * K, P.rad * 2 * K) b.t:SetSize(P.rad * 2 * K)
			b:SetFrameLevel(bd:GetFrameLevel() + 5)
			b:SetAlpha(1) b:Show()
			setBall(b, m.balls[i].x, m.balls[i].y)
		end
	end
	function bd:Place(_, _, info)
		hideAim()
		for i, b in ipairs(balls) do if not info.frames[1][i * 2 - 1] and not info.falls[i] then b:Hide() end end
		anim = { t = 0, h = 1, frames = info.frames, hits = info.hits, falls = info.falls }
	end
	function bd:Prompt() return "Murmel ziehen und loslassen" end
	return bd
end

---------------------------------------------------------------- Schiebekiste
function UI.Boards.schub(tab)
	local S, A = 41, 26
	local bd = UI.Frame(tab, 5 * S + 2 * A, 5 * S + A + 48)
	bd:SetPoint("TOP", 0, -146)
	local grid = UI.Frame(bd, 5 * S, 5 * S)
	grid:SetPoint("TOP", 0, -A - 2)
	UI.Slice(grid, 11, C.white, 1, "BACKGROUND", -1, -7, -7, -7, -7, "panel2")
	for i = 1, 25 do
		local r, c = math.floor((i - 1) / 5), (i - 1) % 5
		local f = UI.Frame(grid, S - 4, S - 4)
		f:SetPoint("TOPLEFT", c * S + 2, -r * S - 2)
		UI.Slice(f, 6, UI.hex("241a22"), 0.85)
	end
	local pit = UI.Frame(grid, 5 * S, 5 * S)
	pit:SetPoint("CENTER")
	pit:SetClipsChildren(true)
	pit:SetFrameLevel(grid:GetFrameLevel() + 3)
	local obj, pool, gen = {}, {}, 0
	local function get(tile)
		local o = obj[tile.id]
		if o then return o end
		o = table.remove(pool)
		if not o then
			o = { t = UI.Piece(pit, S - 7, "g1") }
			pool.n = (pool.n or 0) + 1
			o.key = "gem" .. pool.n
		end
		UI.Stop(o.key) UI.Stop(o.key .. "z")
		o.t:Set("g" .. tile.s)
		o.t:SetAlpha(1)
		o.x, o.z = nil, 1
		o.t:SetSize(S - 7, S - 7)
		o.t:Show()
		obj[tile.id] = o
		return o
	end
	local function free(id) local o = obj[id] if o then obj[id] = nil o.t:Hide() pool[#pool + 1] = o end end
	local function put(o, x, y) o.x, o.y = x, y o.t:ClearAllPoints() o.t:SetPoint("CENTER", pit, "TOPLEFT", (x - 0.5) * S, -(y - 0.5) * S) end
	local function slide(o, x, y)
		if not o.x then put(o, x, y) return end
		if o.x == x and o.y == y then return end
		local x0, y0 = o.x, o.y
		UI.Tween(o.key, 0.2, 0, 1, function(v) put(o, UI.lerp(x0, x, v), UI.lerp(y0, y, v)) end, "out")
	end
	local bits = UI.Flying(grid, grid:GetFrameLevel() + 7) bits:SetPoint("CENTER", grid, "TOPLEFT")
	local HUE = { { 1, 0.25, 0.3 }, { 0.35, 0.65, 1 }, { 0.3, 1, 0.5 }, { 0.85, 0.95, 1 }, { 1, 0.75, 0.2 }, { 0.8, 0.4, 1 } }
	local SHARD = {} for i, c in ipairs(HUE) do SHARD[i] = { tex = "gr_funke", add = true, size = 15, speed = 150, up = 25, grav = 190, life = 0.8, spin = 10, col = c } end
	local plus = UI.Text(UI.Frame(bd, 10, 10), 34, "", C.gold, UI.DISPLAY)
	plus:GetParent():SetPoint("CENTER", grid, "CENTER")
	plus:GetParent():SetFrameLevel(pit:GetFrameLevel() + 5)
	plus:SetPoint("CENTER")

	-- Pfeile zum Einschieben
	local arrows = {}
	local ROT = { L = math.pi, R = 0, T = math.pi / 2 }
	for _, side in ipairs({ "L", "R", "T" }) do
		for k = 1, 5 do
			local b = UI.Frame(bd, side == "T" and S or A, side == "T" and A or S, "Button")
			local d = (k - 0.5) * S
			if side == "L" then b:SetPoint("RIGHT", grid, "TOPLEFT", -4, -d)
			elseif side == "R" then b:SetPoint("LEFT", grid, "TOPRIGHT", 4, -d)
			else b:SetPoint("BOTTOM", grid, "TOPLEFT", d, 4) end
			b.t = UI.Tex(b, "i_back", "ARTWORK", 0, C.gold, 1)
			b.t:SetSize(18, 18)
			b.t:SetPoint("CENTER")
			b.t:SetRotation(ROT[side])
			b:SetScript("OnEnter", function() b.t:SetSize(25, 25) end)
			b:SetScript("OnLeave", function() b.t:SetSize(18, 18) end)
			b:SetScript("OnClick", function() ns.Play("schub", side .. k) end)
			arrows[#arrows + 1] = b
		end
	end
	-- Vorschau
	local bar = UI.Panel(bd, 186, 40, 18, 0.3)
	bar:SetPoint("TOP", grid, "BOTTOM", 0, -10)
	local lab = UI.Text(bar, 12, "Nächste", C.white, UI.TEXT, "LEFT")
	lab:SetPoint("LEFT", 14, 0)
	local nextT = {}
	for i = 1, 3 do
		nextT[i] = UI.Piece(bar, 20, "g1")
		nextT[i]:SetSize(i == 1 and 32 or 21)
		nextT[i]:SetPoint("CENTER", bar, "LEFT", ({ 116, 146, 168 })[i], 0)
		if i > 1 then nextT[i]:SetAlpha(0.75) end
	end
	local function preview(m) for i = 1, 3 do nextT[i]:Set("g" .. m.queue[i].s) end end
	local function sync(g)
		local keep = {}
		for i = 1, 25 do
			local t = g[i]
			if t then keep[t.id] = true slide(get(t), (i - 1) % 5 + 1, math.floor((i - 1) / 5) + 1) end
		end
		return keep
	end
	function bd:Reset(m)
		gen = gen + 1
		for id in pairs(obj) do free(id) end
		plus:SetText("")
		sync(m.g)
		preview(m)
	end
	function bd:Place(m, _, info)
		gen = gen + 1
		local my, vis = gen, UI.Visible("schub")
		local first = info.steps[1]
		local side, k = first.side:sub(1, 1), tonumber(first.side:sub(2))
		local e = get(first.enter)
		put(e, side == "L" and 0 or side == "R" and 6 or k, side == "T" and 0 or k)
		if vis then ns.Sound("swoosh") end
		local function run(n)
			if my ~= gen then return end
			local s = info.steps[n]
			if not s then return end
			local keep = sync(s.g)
			for id, o in pairs(obj) do
				if not keep[id] then
					if s.out and s.out.id == id then -- fällt auf der anderen Seite heraus
						slide(o, side == "L" and 6 or side == "R" and 0 or k, side == "T" and 6 or k)
						C_Timer.After(0.22, function() if obj[id] == o then free(id) end end)
					elseif not o.dying then
						o.dying = true
						UI.Tween(o.key .. "z", 0.18, 1, 0, function(v) o.t:SetSize(math.max(1, (S - 7) * v), math.max(1, (S - 7) * v)) end, "out", function() o.dying = nil if obj[id] == o then free(id) end end)
					end
				end
			end
			if s.hit then
				for i in pairs(s.hit) do
					local o = obj[s.g[i].id]
					if vis then bits:Burst(((i - 1) % 5 + 0.5) * S, -(math.floor((i - 1) / 5) + 0.5) * S, 6, SHARD[s.g[i].s] or UI.FX.star) end
					if o then UI.Tween(o.key .. "z", 0.25, 0, 1, function(v) local z = (S - 7) * (1 + 0.28 * math.sin(v * math.pi * 0.7)) o.t:SetSize(z, z) end) end
				end
				plus:SetText("+" .. s.pts .. (s.chain > 1 and "  x" .. s.chain or ""))
				UI.Tween("plus", 0.9, 0, 1, function(v) plus:SetPoint("CENTER", 0, v * 46) plus:SetAlpha(math.max(0, math.min(1, (1 - v) * 3))) end, "out", function() plus:SetText("") end)
				if vis then ns.Sound("gem") if s.chain > 1 then UI.Shake() end end
			end
			C_Timer.After(0.27, function() run(n + 1) end)
		end
		run(1)
		C_Timer.After(0.25, function() if ns.matches.schub == m then preview(m) end end)
	end
	function bd:Refresh(m)
		local on = m.state == "play" and m.turn == 1
		for _, b in ipairs(arrows) do b:SetAlpha(on and 1 or 0.3) if on then b:Enable() else b:Disable() end end
	end
	function bd:Prompt() return "Schieb deinen Schatz hinein" end
	return bd
end

---------------------------------------------------------------- Schach
local function chessBoard(tab, GAME)
	local T = 276
	local SQ, IN = T * 56 / 512, T * 32 / 512
	local LETTER = { "P", "N", "B", "R", "Q", "K" }
	local bd = UI.Frame(tab, T, T)
	bd:SetPoint("TOP", 0, -152)
	
	local wood = UI.Tex(bd, "board", "BORDER")
	wood:SetAllPoints()
	local squares, pool, at = {}, {}, {}
	local flip, sel, moves, ask = false, nil, {}, nil
	local bits = UI.Flying(bd, bd:GetFrameLevel() + 12) bits:SetPoint("CENTER", bd, "TOPLEFT")
	local function file(v) return "c" .. (v <= 6 and "w" or "b") .. LETTER[(v - 1) % 6 + 1] end
	local function xy(i)
		if flip then i = 65 - i end
		return IN + ((i - 1) % 8 + 0.5) * SQ, -(IN + (math.floor((i - 1) / 8) + 0.5) * SQ)
	end
	local function setXY(p, x, y) p:ClearAllPoints() p:SetPoint("CENTER", bd, "TOPLEFT", x, y + 2) end
	local function mark()
		local m = ns.matches[GAME]
		if not m then return end
		moves = m.state == "play" and m.turn == 1 and ns.ChessMoves(m, 1) or {}
		local goal = {}
		for _, o in ipairs(moves) do if o.f == sel then goal[o.t] = true end end
		for i = 1, 64 do
			local s = squares[flip and 65 - i or i]
			local last = m.last and (m.last[1] == i or m.last[2] == i)
			local on = i == sel or last or m.check == i
			s.tint:SetShown(on and true or false)
			if m.check == i then s.tint:SetVertexColor(1, 0.2, 0.15, 0.7)
			else s.tint:SetVertexColor(1, 0.8, 0.25, i == sel and 0.75 or 0.42) end
			local hit = goal[i] and at[i] ~= nil
			s.dot:SetShown((goal[i] and not hit) or false)
			s.ring:SetShown(hit or false)
		end
	end
	-- Umwandlung: Figur aussuchen
	local choose = UI.Frame(bd, (GAME == "raub" and 5 or 4) * 46 + 12, 58)
	choose:SetPoint("CENTER")
	choose:SetFrameLevel(bd:GetFrameLevel() + 14)
	choose:EnableMouse(true)
	UI.Back(choose, -2)
	UI.Slice(choose, 20, UI.hex("1b1d2a"), 0.97)
	choose:Hide()
	local opts = {}
	for k, p in ipairs(GAME == "raub" and { "q", "r", "b", "n", "k" } or { "q", "r", "b", "n" }) do
		local b = UI.Frame(choose, 44, 46, "Button")
		b:SetPoint("LEFT", 7 + (k - 1) * 46, 0)
		b.bg = UI.Hex(b, "d", 44, 46)
		b.t = UI.Piece(b, 38, "cwQ") b.t:SetPoint("CENTER")
		b:SetScript("OnClick", function()
			choose:Hide()
			if ask then local mv = ask .. p ask, sel = nil, nil ns.Play(GAME, mv) end
		end)
		opts[k] = b
	end
	for s = 1, 64 do
		local b = UI.Frame(bd, SQ, SQ, "Button")
		b:SetPoint("CENTER", bd, "TOPLEFT", IN + ((s - 1) % 8 + 0.5) * SQ, -(IN + (math.floor((s - 1) / 8) + 0.5) * SQ))
		b:SetFrameLevel(bd:GetFrameLevel() + 1)
		b.tint = UI.Tex(b, nil, "BACKGROUND") b.tint:SetAllPoints() b.tint:Hide()
		local top = UI.Frame(b, SQ, SQ)
		top:SetPoint("CENTER")
		top:SetFrameLevel(bd:GetFrameLevel() + 8)
		b.dot = UI.Tex(top, "round", "ARTWORK", 0, UI.hex("2fa65a"), 0.9) b.dot:SetSize(12, 12) b.dot:SetPoint("CENTER") b.dot:Hide()
		b.ring = UI.Tex(top, "ring", "ARTWORK", 0, UI.hex("2fa65a"), 1) b.ring:SetSize(SQ, SQ) b.ring:SetPoint("CENTER") b.ring:Hide()
		b:SetScript("OnClick", function()
			local i = flip and 65 - s or s
			local m = ns.matches[GAME]
			if not m or m.state ~= "play" or m.turn ~= 1 or GetTime() < (m.wait or 0) then return end
			choose:Hide()
			ask = nil
			if sel then
				for _, o in ipairs(moves) do
					if o.f == sel and o.t == i then
						local mv = o.f .. "-" .. o.t
						if o.p then
							ask = mv
							local white = m.beg == 1
							for k, l in ipairs(GAME == "raub" and { "Q", "R", "B", "N", "K" } or { "Q", "R", "B", "N" }) do opts[k].t:Set("c" .. (white and "w" or "b") .. l) end
							choose:Show()
						else
							sel = nil
							ns.Play(GAME, mv)
						end
						return
					end
				end
			end
			local v = m.S.b[i]
			local mine = v and ns.ChessSide(v) == (m.beg == 1 and 1 or 2)
			sel = mine and sel ~= i and i or nil
			if sel then ns.Sound("tap") end
			mark()
		end)
		squares[s] = b
	end
	for k = 1, 32 do
		local p = UI.Frame(bd, SQ, SQ)
		p.lv = bd:GetFrameLevel() + 3
		p:SetFrameLevel(p.lv)
		p.n = k
		p.sh = UI.Tex(p, "shadow", "BACKGROUND", 0, C.black, 0.45) p.sh:SetSize(SQ * 1.25, SQ * 0.6) p.sh:SetPoint("CENTER", 0, -SQ * 0.33)
		p.t = UI.Piece(p, SQ * 0.99, "cwP") p.t:SetPoint("CENTER", 0, -2)
		pool[k] = p
	end
	local function move(p, a, b, hop)
		local x1, y1 = xy(a)
		local x2, y2 = xy(b)
		p:SetFrameLevel(p.lv + 3)
		UI.Tween(GAME .. p.n, 0.26, 0, 1, function(v) setXY(p, UI.lerp(x1, x2, v), UI.lerp(y1, y2, v) + math.sin(v * math.pi) * hop) end, "inOut", function() p:SetFrameLevel(p.lv) end)
	end
	function bd:Reset(m)
		flip, sel, ask, at = m.beg == 2, nil, nil, {}
		choose:Hide()
		local n = 0
		for i = 1, 64 do
			local v = m.S.b[i]
			if v then
				n = n + 1
				local p = pool[n]
				UI.Stop(GAME .. n) UI.Stop(GAME .. "die" .. n)
				at[i] = p
				p.v = v
				p.t:Set(file(v))
				p:SetAlpha(1) p:Show()
				setXY(p, xy(i))
			end
		end
		for k = n + 1, 32 do pool[k]:Hide() end
		mark()
	end
	function bd:Place(_, _, info)
		sel, ask = nil, nil
		choose:Hide()
		local q = info.taken and at[info.taken]
		if q then
			at[info.taken] = nil
			local x, y = xy(info.taken)
			C_Timer.After(0.2, function() bits:Burst(x, y, 14, UI.FX.pop) bits:Burst(x, y, 8, UI.FX.chip) bits:Burst(x, y, 2, UI.FX.fume) if UI.Visible(GAME) and (q.v - 1) % 6 >= 3 then UI.Shake() end end)
			UI.Tween(GAME .. "die" .. q.n, 0.22, 1, 0, function(v) q:SetAlpha(v) end, "out", function() q:Hide() end, 0.14)
		end
		local p = at[info.from]
		at[info.from], at[info.to] = nil, p
		move(p, info.from, info.to, 6)
		if info.piece then C_Timer.After(0.27, function() if at[info.to] == p then p.v = info.piece p.t:Set(file(info.piece)) local x, y = xy(info.to) bits:Burst(x, y, 16, UI.FX.star) end end) end
		if info.rf then
			local k = at[info.rf]
			at[info.rf], at[info.rt] = nil, k
			move(k, info.rf, info.rt, 14)
		end
		if UI.Visible(GAME) then
			C_Timer.After(0.2, function() ns.Sound("clack") end)
			if info.check then C_Timer.After(0.35, function() ns.Sound("turn") end) end
		end
		mark()
	end
	function bd:Refresh() mark() end
	function bd:Prompt(m)
		if GAME == "raub" then return moves[1] and at[moves[1].t] and "Du musst schlagen!" or "Du bist dran" end
		return m.check and "Schach! Du bist dran" or m.beg == 1 and m.moves == 0 and "Du beginnst mit Rot" or "Du bist dran"
	end
	return bd
end
function UI.Boards.schach(tab) return chessBoard(tab, "schach") end
function UI.Boards.raub(tab) return chessBoard(tab, "raub") end
