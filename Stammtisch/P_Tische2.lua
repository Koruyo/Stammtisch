-- Stammtisch – Gruppenspiele – Tische: Lava-Arena, Drachenspur, Gobbo-Rallye
local _, main = ...
local ns, M = main.P, main.UI
local UI, E = ns.UI, ns.E
local S = E.S
-- Haken, sobald jemand verschlossen hat
local function chipline(s) UI.ShowChips(s, function(i) local p = s.phase == "seal" and s.seal and s.seal[i] return p and #p.v >= 3 or s.phase == "open" end) end
local function waiting(s) local n = 0 for i = 1, s.n do if S.Needs(s, i) then n = n + 1 end end return n end
local function common(e, r, fast)
	if e.name == "sealed" then if not fast then ns.Sound("seal") end chipline(e.s) return true, 0 end
	if e.name == "open" then UI.Status("Alle Pläne liegen", "Sie werden aufgedeckt") chipline(e.s) return true, 0 end
	if e.name == "miss" then return true, 0 end
	if e.name == "cheat" then UI.Status(UI.Name(r, e.seat, true) .. ": Plan passt nicht", "Er zählt nicht", "schlecht") return true, fast and 0 or 1.2 end
	if e.name == "gone" then UI.Status(UI.Name(r, e.seat, true) .. " ist gegangen", "") chipline(e.s) return true, fast and 0 or 0.8 end
end
local function idleStatus(r, plan)
	local s = r.R
	if s.phase ~= "seal" then return end
	if S.Needs(s, r.me) and not ns.Sealing() then UI.Status("Plane deinen Zug", plan, "akzent")
	else local n = waiting(s) UI.Status(s.alive[r.me] and "Verschlossen" or "Du schaust zu", n == 1 and "Einer plant noch" or n .. " planen noch") end
end
local function canPlan(r) return r and r.R and r.state == "play" and r.R.phase == "seal" and S.Needs(r.R, r.me) and not ns.Sealing() and not ns.Showing() end
-- Gobbo auf der Platte, mit dem gerade ausgeführten Schritt in der Ecke
local function token(parent, size, level)
	local f = UI.Gobbo(parent, level)
	f.act = UI.Frame(f, size * 0.5, size * 0.5) f.act:SetPoint("CENTER", f, "RIGHT", -3, 2) f.act:SetFrameLevel(level + 1)
	local ab = UI.Tex(f.act, "kreis", "ink", "BACKGROUND") ab:SetAllPoints()
	f.act.i = UI.Icon(f.act, "pfeil", size * 0.32, "weiss") f.act.i:SetPoint("CENTER")
	f.act:Hide()
	return f
end
local DIR = { 0, -math.pi / 2, math.pi, math.pi / 2 }

---------------------------------------------------------------- Lava-Arena
function UI.Views.arena(f)
	local A = E.games.arena
	local v, plan, mode = {}, {}, nil
	local B = 252
	local board = UI.Frame(f, B, B, "Button") board:SetPoint("TOP", 0, -4)
	-- fließende Lava, darüber ihre Glut, außen herum Stein
	local lava, embers = UI.Gr(board, "lava", "BACKGROUND", 0), UI.Gr(board, "lavaglut", "BACKGROUND", 1)
	for _, t in ipairs({ lava, embers }) do t:SetPoint("TOPLEFT", 9, -9) t:SetPoint("BOTTOMRIGHT", -9, 9) end
	embers:SetBlendMode("ADD")
	local haze = UI.Shine(board, 290, "BACKGROUND", 2, 1, 0.45, 0.05, 0.25) haze:SetPoint("CENTER")
	local rim = UI.Frame(board, B, B) rim:SetPoint("CENTER") rim:SetFrameLevel(board:GetFrameLevel() + 2) rim:EnableMouse(false)
	UI.Gr(rim, "grube", "ARTWORK"):SetAllPoints()
	local bits = UI.Flying(board, board:GetFrameLevel() + 36)
	local time = 0
	local function flow()
		local u, w = 0.2 + 0.19 * math.sin(time * 0.13), 0.2 + 0.19 * math.cos(time * 0.10) lava:SetTexCoord(u, u + 0.58, w, w + 0.58)
		u, w = 0.2 + 0.19 * math.sin(time * 0.13 + 0.25), 0.2 + 0.19 * math.cos(time * 0.10 + 0.2) embers:SetTexCoord(u, u + 0.58, w, w + 0.58)
		embers:SetAlpha(0.35 + 0.3 * math.sin(time * 1.9))
	end
	flow()
	local tiles, toks, size, cell = {}, {}, 5, 50
	local pulse
	board:SetScript("OnUpdate", function(_, dt)
		time = time + dt
		if UI.FxOn() then flow() if math.random() < dt * 9 then bits:Burst(20 + math.random() * (B - 40), -30 - math.random() * (B - 50), 1, UI.FX.ember) end end
		pulse()
		local r = ns.round
		local won = r and r.state == "over" and not ns.Showing()
		for _, t in pairs(toks) do if t:IsShown() then if t.run then t:Run(time) elseif won then t:Cheer(time) end end end
	end)
	for i = 1, 49 do
		local t = UI.Frame(board, 40, 40)
		t:EnableMouse(false)
		local u, w = (i * 5 + math.floor((i - 1) / 7)) % 2 / 2, math.floor((i * 7 + 3) / 4) % 2 / 2 -- vier verschiedene Platten
		t.bg = UI.Gr(t, "platten", "ARTWORK", 0) t.bg:SetAllPoints() t.bg:SetTexCoord(u, u + 0.5, w, w + 0.5)
		t.heat = UI.Shine(t, 50, "ARTWORK", 1, 1, 0.35, 0.05, 1) t.heat:SetPoint("CENTER")
		t.crack = UI.Gr(t, "risse", "ARTWORK", 2) t.crack:SetBlendMode("ADD") t.crack:SetAllPoints() t.crack:SetTexCoord(u, u + 0.5, w, w + 0.5)
		-- hot: nil, 1 versinkt nach diesem Zug, 2 gleich
		function t:Look(hot) t.hot = hot t.bg:SetVertexColor(1, hot and 0.74 or 1, hot and 0.58 or 1, 1) t.heat:SetShown(hot ~= nil) t.crack:SetShown(hot ~= nil) end
		t:Look()
		tiles[i] = t
	end
	function pulse()
		local a, b = 0.65 + 0.35 * math.sin(time * 4), 0.75 + 0.25 * math.sin(time * 11)
		for _, t in ipairs(tiles) do if t.hot and t:IsShown() then local q = t.hot == 2 and b or a t.crack:SetAlpha(q) t.heat:SetAlpha(q * (t.hot == 2 and 1 or 0.85)) end end
	end
	local function ignite(s) for i, t in ipairs(tiles) do if t:IsShown() and s.glow and s.glow[i] then t:Look(2) end end end
	local top = UI.Frame(board, B, B) top:SetPoint("CENTER") top:SetFrameLevel(board:GetFrameLevel() + 10)
	local ghost = {}
	for i = 1, 2 do local g = UI.Frame(top, 30, 30) g.bg = UI.Tex(g, "kreis", "ink") g.bg:SetAllPoints() UI.Paint(g.bg, "ink", 0.72) g.i = UI.Icon(g, "pfeil", 17, "weiss", "OVERLAY") g.i:SetPoint("CENTER", 0, 3) g.n = UI.Text(g, 8.5, i, "weiss", true) g.n:SetPoint("BOTTOM", 0, 2) g:SetFrameLevel(top:GetFrameLevel() + 30) ghost[i] = g end
	local function xy(x, y) return (x - 0.5) * cell + (B - size * cell) / 2, -((y - 0.5) * cell + (B - size * cell) / 2) end
	local function put(t, x, y) local a, b = xy(x, y) t:SetPoint("CENTER", board, "TOPLEFT", a, b) end
	-- Figur auf ihre Platte: weiter unten steht weiter vorn
	local function stand(t, x, y) t.x, t.y = x, y local a, b = xy(x, y) t:SetPoint("CENTER", board, "TOPLEFT", a, b + cell * 0.12) t:SetFrameLevel(top:GetFrameLevel() + 1 + math.max(0, math.min(9, math.floor(y + 0.5)))) end
	local function field(s)
		for i, t in ipairs(tiles) do
			local on = i <= s.size * s.size and not s.sunk[i]
			t:SetShown(on)
			if on then
				local x, y = (i - 1) % s.size + 1, math.floor((i - 1) / s.size) + 1
				t:SetSize(cell + 1, cell + 1) t.heat:SetSize(cell * 1.3, cell * 1.3) put(t, x, y) t:SetAlpha(1)
				t:Look(s.glow and s.glow[i] and 1 or nil)
			end
		end
	end
	local function people(s, r)
		for i = 1, 20 do
			local t = toks[i]
			if i <= s.n and s.alive[i] then
				if not t then t = token(top, 40, top:GetFrameLevel() + 14) toks[i] = t end
				t.run, t.left = nil, s.x[i] > (s.size + 1) / 2
				t:SetAlpha(1) t:Show() t.act:Hide() stand(t, s.x[i], s.y[i])
				t:Set(r, i, cell * 1.14)
			elseif t then t:Hide() end
		end
	end
	-- Knöpfe
	local cards = {}
	for i = 1, 2 do
		local c = UI.Card(f, 125, 34, 17, "karte2", "Button")
		c.n = UI.Text(c, 11, "Schritt " .. i, "neben", false, "LEFT") c.n:SetPoint("LEFT", 13, 0)
		c.i = UI.Icon(c, "pfeil", 16, "akzent") c.i:SetPoint("RIGHT", -13, 0)
		c.t = UI.Text(c, 11.5, "", "titel", true, "RIGHT") c.t:SetPoint("RIGHT", -34, 0)
		c:SetScript("OnClick", function() if canPlan(ns.round) then if i == 1 then plan = {} else plan[2] = nil end ns.Sound("tap") v:Live(ns.round) end end)
		cards[i] = c
	end
	local tools = {}
	for i, d in ipairs({ { "lauf", "Laufen", "p_lauf" }, { "schub", "Schubsen", "p_schub" }, { "halt", "Halten", "p_halt" } }) do
		local b = UI.Card(f, 82, 54, 16, "karte", "Button")
		b.i = UI.Wow(b, 33, d[3]) b.i:SetPoint("TOP", 0, -4)
		b.t = UI.Text(b, 11, "", "titel") b.t:SetPoint("BOTTOM", 0, 5) UI.Fit(b.t, d[2], 74)
		b:SetScript("OnClick", function() if not canPlan(ns.round) then return end ns.Sound("tap") if d[1] == "halt" then v:Add(9) else mode = mode ~= d[1] and d[1] or nil v:Live(ns.round) end end)
		b.id = d[1]
		tools[i] = b
	end
	local go = UI.Button(f, 258, 44, "Fertig", "blau", function()
		local r = ns.round
		if canPlan(r) and ns.Seal((plan[1] or 0) * 10 + (plan[2] or 0)) then v:Live(r) end
	end, "ok", 16)
	local function origin(r) -- wo stehe ich, wenn mein erster Schritt klappt
		local s = r.R
		local x, y = s.x[r.me], s.y[r.me]
		if plan[1] and plan[1] >= 1 and plan[1] <= 4 then x, y = x + E.DX[plan[1]], y + E.DY[plan[1]] end
		return x, y
	end
	function v:Add(a)
		local r = ns.round
		if not canPlan(r) then return end
		local k = not plan[1] and 1 or not plan[2] and 2
		if not k then ns.Say("Beide Schritte sind geplant. Tippe auf einen, um ihn zu ändern.") return end
		if a == 9 and (k == 1 and r.R.act[r.me] == 9 or k == 2 and plan[1] == 9) then ns.Say("Zweimal hintereinander festhalten geht nicht.") return end
		plan[k], mode = a, nil
		ns.Sound("tap")
		self:Live(r)
	end
	local function hit(r, cx, cy) -- Tipp oder Zug auf eine Platte
		local s = r.R
		local x, y = origin(r)
		local dx, dy = cx - x, cy - y
		if dx == 0 and dy == 0 then v:Add(9) return end
		if math.abs(dx) + math.abs(dy) ~= 1 then ns.Say("Nur auf eine Platte direkt daneben.") return end
		local d for k = 1, 4 do if E.DX[k] == dx and E.DY[k] == dy then d = k end end
		local who
		for i = 1, s.n do if i ~= r.me and s.alive[i] and s.x[i] == cx and s.y[i] == cy then who = true end end
		v:Add(((mode == "schub" or (who and mode ~= "lauf")) and 4 or 0) + d)
	end
	local function cellAt() local x, y = UI.Cursor(board) local off = (B - size * cell) / 2 return math.floor((x - off) / cell) + 1, math.floor((y - off) / cell) + 1 end
	board:SetScript("OnMouseDown", function() v.down = { cellAt() } end)
	board:SetScript("OnMouseUp", function()
		local r, d = ns.round, v.down
		v.down = nil
		if not d or not canPlan(r) then return end
		local x, y = cellAt()
		local ox, oy = origin(r)
		if (d[1] ~= ox or d[2] ~= oy) and (d[1] ~= x or d[2] ~= y) then return end -- gezogen wird von der eigenen Figur aus
		hit(r, x, y)
	end)
	local NAME = { [0] = "Stehen", "Laufen", "Laufen", "Laufen", "Laufen", "Schubsen", "Schubsen", "Schubsen", "Schubsen", "Halten" }
	local function face(i, a) UI.SetIcon(i, a == 9 and "halt" or a >= 5 and "schub" or a >= 1 and "pfeil" or "uhr") i:SetRotation(a >= 1 and a <= 8 and DIR[(a - 1) % 4 + 1] or 0) end
	function v:Reset(r, h)
		plan, mode, self.down = {}, nil, nil
		size = r.R.size or A.Size(r.R.n) cell = math.floor((B - 34) / size)
		for i = 1, 2 do ghost[i]:Hide() cards[i]:SetPoint("TOPLEFT", f, "TOPLEFT", 15 + (i - 1) * 133, -262) end
		for i, b in ipairs(tools) do b:SetPoint("TOPLEFT", f, "TOPLEFT", 15 + (i - 1) * 88, -300) end
		go:SetPoint("TOP", f, "TOP", 0, -math.min(360, h - 60))
		for _, t in pairs(toks) do t:Hide() end
		bits:Clear()
	end
	local function splash(t) local a, b = xy(t.x, t.y) bits:Burst(a, b, 14, UI.FX.splash) bits:Burst(a, b, 2, UI.FX.fume) end
	function v:Play(e, r, fast)
		local known, d = common(e, r, fast)
		if known then return d end
		local s = e.s
		if e.name == "plan" then plan, mode = {}, nil field(s) people(s, r) chipline(s) if not fast and s.alive[r.me] then ns.Sound("turn") end return 0
		elseif e.name == "step" then
			for i = 1, 2 do ghost[i]:Hide() end
			if fast then field(s) people(s, r) return 0 end
			UI.Status("Schritt " .. e.k, "")
			ignite(s)
			for i, p in pairs(e.from) do
				local t, a = toks[i], e.act[i] or 0
				stand(t, p[1], p[2])
				t.act:SetShown(a > 0) if a > 0 then face(t.act.i, a) end
				t.guard:SetShown(a == 9)
				local dir = a >= 1 and a <= 8 and (a - 1) % 4 + 1
				if dir and dir % 2 == 0 then t.left = dir == 4 t:Stand() end
				local to, run = e.to[i], e.ran[i]
				if to[1] ~= p[1] or to[2] ~= p[2] then UI.Tween("arena" .. i, 0.3, function(k) stand(t, p[1] + (to[1] - p[1]) * k, p[2] + (to[2] - p[2]) * k) end, nil, 0.6)
				elseif a >= 5 and a <= 8 then UI.Tween("arena" .. i, 0.3, function(k) local w = math.sin(k * math.pi) * 0.3 stand(t, p[1] + E.DX[dir] * w, p[2] + E.DY[dir] * w) t:Pose(k > 0 and k < 1 and 2 or 0, t.look) end, nil, 0.55, true) end
				if run then UI.Tween("arenal" .. i, 0.3, function(k) t.run = k < 1 stand(t, to[1] + (run[1] - to[1]) * k, to[2] + (run[2] - to[2]) * k) if k >= 1 then t:Stand() end end, nil, 0.95) end
				if a >= 5 and a <= 8 then -- steht dort jemand, sprühen Sterne
					for _, q in pairs(e.from) do if q[1] == p[1] + E.DX[dir] and q[2] == p[2] + E.DY[dir] then
						UI.Tween("arenah" .. i, 0.05, function() end, function() local x, y = xy(p[1] + E.DX[dir] * 0.5, p[2] + E.DY[dir] * 0.5) bits:Burst(x, y, 9, UI.FX.star) x, y = xy(q[1], q[2]) bits:Burst(x, y - cell * 0.3, 3, UI.FX.dust) end, 0.58)
					end end
				end
				if e.out[i] then
					UI.Tween("arenas" .. i, 0.05, function() end, function() splash(t) end, 1.25)
					UI.Tween("arenao" .. i, 0.5, function(k) t.run = nil t:Fall() t:SetAlpha(math.min(1, (1 - k) * 1.6)) t:Scale(cell * 1.14 * (1 - 0.55 * k)) end, function() t:Hide() end, 1.3)
				end
			end
			if next(e.out) then UI.Tween("arenab", 0.05, function() end, UI.Bump, 1.25) end
			UI.Tween("arenas", 0.05, function() end, function() ns.Sound(next(e.out) and "out" or "hit") for _, t in pairs(toks) do t.act:Hide() t.guard:Hide() end end, 1.25)
			local names = {}
			for i in pairs(e.out) do names[#names + 1] = i end
			table.sort(names)
			if #names > 0 then UI.Status(#names == 1 and UI.Name(r, names[1], true) .. (names[1] == r.me and " fällst in die Lava" or " fällt in die Lava") or #names .. " fallen in die Lava", "", "schlecht") end
			return #names > 0 and 1.9 or 1.5
		elseif e.name == "sink" then
			if fast then field(s) people(s, r) return 0 end
			UI.Status("Die Glut versinkt", "")
			ns.Sound("hit")
			for c in pairs(e.glow) do local x, y = xy((c - 1) % s.size + 1, math.floor((c - 1) / s.size) + 1) bits:Burst(x, y, 6, UI.FX.splash) bits:Burst(x, y, 1, UI.FX.fume) end
			for i in pairs(e.out) do if toks[i] then splash(toks[i]) end end
			if next(e.out) then UI.Bump() end
			UI.Tween("sink", 0.6, function(k)
				for c in pairs(e.glow) do
					local t = tiles[c]
					local z = (cell + 1) * (1 - 0.5 * k)
					t:SetAlpha(1 - k) t:SetSize(z, z) put(t, (c - 1) % s.size + 1 + math.sin(k * 40) * 0.05 * (1 - k), math.floor((c - 1) / s.size) + 1)
				end
				for i in pairs(e.out) do local t = toks[i] if t and t.look then t:Fall() t:SetAlpha(1 - k) t:Scale(cell * 1.14 * (1 - 0.55 * k)) end end
			end, function() field(s) people(s, r) end)
			return 0.9
		end
	end
	function v:Live(r)
		local s = r.R
		chipline(s)
		local can = canPlan(r)
		if s.phase ~= "seal" and s.phase ~= "open" then return end
		local x, y = s.x[r.me], s.y[r.me]
		if not can and not ns.Sealing() then plan = {} end
		for i = 1, 2 do
			local a = plan[i]
			local show = a ~= nil and a > 0 and s.alive[r.me]
			ghost[i]:SetShown(show)
			if show then
				local gx, gy = x, y
				if a <= 8 then local d = (a - 1) % 4 + 1 gx, gy = x + E.DX[d], y + E.DY[d] if a <= 4 then x, y = gx, gy end end
				local ax, ay = xy(gx, gy)
				ghost[i]:SetPoint("CENTER", board, "TOPLEFT", ax + (i == 1 and -7 or 7), ay + (i == 1 and 7 or -7)) face(ghost[i].i, a)
			end
			cards[i].i:SetShown(a ~= nil) cards[i].n:SetText(a and i .. "." or "Schritt " .. i) cards[i].t:SetText(a and NAME[a] or "") if a then face(cards[i].i, a) end
			cards[i]:SetAlpha(can and 1 or 0.55)
		end
		for _, b in ipairs(tools) do b.box:Paint(mode == b.id and "wahl" or "karte") b:SetAlpha(can and 1 or 0.42) end
		go:On(can and ns.CanRoll()) go:Text(ns.Sealing() and "Verschlossen" or (plan[1] or not can) and "Fertig" or "Stehen bleiben")
		idleStatus(r, "Tippe auf eine Platte neben dir. Dich selbst: halten")
	end
	return v
end

---------------------------------------------------------------- Drachenspur: kleine Drachen, gelenkt mit der Maus
function UI.Views.spur(f)
	local F = E.games.spur
	local v, plan, jump = {}, { 0, 0, 0 }, 0
	local B = 266
	local RT = main.PATH .. "Textures\\Runde\\"
	local board = UI.Frame(f, B, B, "Button") board:SetPoint("TOP", 0, -6)
	-- verbrannter Boden in jedem Style, sonst leuchtet das Feuer nicht. Außen herum Stein
	local ash = UI.Gr(board, "asche", "BACKGROUND", 0) ash:SetPoint("TOPLEFT", 3, -3) ash:SetPoint("BOTTOMRIGHT", -3, 3)
	local haze = UI.Shine(board, 330, "BACKGROUND", 1, 0.35, 0.3, 0.9, 0.16) haze:SetPoint("CENTER")
	local rim = UI.Frame(board, B + 16, B + 16) rim:SetPoint("CENTER") rim:SetFrameLevel(board:GetFrameLevel() + 6) rim:EnableMouse(false)
	UI.Gr(rim, "grube", "ARTWORK"):SetAllPoints()
	local bits = UI.Flying(board, board:GetFrameLevel() + 30)
	local grid, cells, heads, size, cell = {}, {}, {}, 11, 24
	local layer = UI.Frame(board, B, B) layer:SetPoint("CENTER")
	local flames = UI.Frame(board, B, B) flames:SetPoint("CENTER") flames:SetFrameLevel(board:GetFrameLevel() + 4)
	local top = UI.Frame(board, B, B) top:SetPoint("CENTER") top:SetFrameLevel(board:GetFrameLevel() + 12)
	local time = 0
	local function xy(x, y) local o = (B - size * cell) / 2 return (x - 0.5) * cell + o, -((y - 0.5) * cell + o) end
	local function put(t, x, y, up) local a, b = xy(x, y) t:SetPoint("CENTER", board, "TOPLEFT", a, b + (up or 0)) end
	local function line(i) local t = grid[i] if not t then t = UI.Tex(layer, nil, { 1, 1, 1, 0.07 }, "BACKGROUND", 2) grid[i] = t end t:Show() return t end
	-- Spur: je Feld ein Stück glühender Weg mit hellem Kern, gerade oder als Bogen. Am Rand Glut mit lodernden Flammen, acht Bilder
	local function frame(t, k) t:SetTexCoord(k / 8 + 0.004, (k + 1) / 8 - 0.004, 0.02, 0.98) end
	local function newflame(parent, core) local t = parent:CreateTexture(nil, "ARTWORK", nil, core and 2 or 1) t:SetTexture(RT .. (core and "feuer2" or "feuer")) frame(t, 0) return t end
	-- way[Feld] = Blick hinein mal zehn plus Blick hinaus, 0: noch keiner
	local way = {}
	-- Der Bogen im Bild verbindet links und unten. So weit muss er gedreht werden: [Seite]*10+[Seite]
	local BEND = { [43] = 0, [34] = 0, [32] = math.pi / 2, [23] = math.pi / 2, [21] = math.pi, [12] = math.pi, [14] = -math.pi / 2, [41] = -math.pi / 2 }
	local function trace(t, c, x, y, o)
		local w = way[c] or 20
		local a, b = math.floor(w / 10), w % 10
		if b == 0 then b = a end
		local bent = (a + b) % 2 == 1
		local rot = bent and BEND[((a + 1) % 4 + 1) * 10 + b] or a % 2 == 1 and math.pi / 2 or 0
		if t.bent ~= bent then t.bent = bent t.s:SetTexture(RT .. (bent and "gr_spurk" or "gr_spurg")) t.m:SetTexture(RT .. (bent and "gr_kernk" or "gr_kerng")) end
		local q = UI.SEAT[o]
		t.s:SetVertexColor(math.min(1, q[1] * 1.1 + 0.06), math.min(1, q[2] * 1.1 + 0.06), math.min(1, q[3] * 1.1 + 0.06), 1)
		for _, k in ipairs({ t.s, t.m }) do k:SetSize(cell + 0.5, cell + 0.5) k:SetRotation(rot) put(k, x, y) k:Show() end
		t.m:SetAlpha(0.5)
	end
	local function fire(s, warn)
		for y = 1, s.size do for x = 1, s.size do
			local c = (y - 1) * s.size + x
			local o, t = s.fire[c], cells[c]
			local hot = not o and warn > 0 and math.min(x, y, s.size + 1 - x, s.size + 1 - y) == warn
			if o or hot then
				if not t then
					t = { g = UI.Gr(layer, "glutfeld", "BORDER"), s = UI.Gr(layer, "spurg", "ARTWORK", 0), m = UI.Gr(layer, "kerng", "ARTWORK", 1), f = newflame(flames), c = newflame(flames, true), k = (x * 5 + y * 3) % 8, bent = false }
					t.s:SetBlendMode("ADD") t.m:SetBlendMode("ADD")
					cells[c] = t
				end
				local burnt = o == 0
				t.hot, t.on, t.glow = hot, burnt, o and o > 0
				t.g:SetShown(hot or burnt) t.f:SetShown(burnt) t.c:SetShown(burnt)
				if t.glow then trace(t, c, x, y, o) else t.s:Hide() t.m:Hide() end
				if hot or burnt then t.g:SetSize(cell + 2, cell + 2) put(t.g, x, y) t.g:SetAlpha(hot and 0.35 or 0.95) end
				if burnt then
					t.f:SetSize(cell * 1.2, cell * 1.3) put(t.f, x, y, cell * 0.2) t.c:SetSize(cell * 1.2, cell * 1.3) put(t.c, x, y, cell * 0.2)
					t.f:SetVertexColor(1, 0.45, 0.12, 0.8) t.c:SetVertexColor(1, 0.76, 0.52, 0.45)
				end
			elseif t then t.g:Hide() t.f:Hide() t.c:Hide() t.s:Hide() t.m:Hide() t.on, t.hot, t.glow = false, false, false end
		end end
	end
	-- Drachen
	local DW = { "gr_drache0", "gr_drache1", "gr_drache2", "gr_drache3" }
	local function turnto(h, a) h.a = a h.t:SetRotation(a) h.sh:SetRotation(a) end
	local function dsize(h, k) local z = h.z * (k or 1) h.t:SetSize(z, z) h.sh:SetSize(z, z) end
	local function height(h, u) h.sh:SetPoint("CENTER", 2 + u * 7, -3 - u * 10) h.sh:SetAlpha(0.45 - u * 0.15) end
	local function newdragon(parent)
		local h = UI.Frame(parent, 20, 20)
		h.halo = M.Tex(h, "wolke", "BACKGROUND", -3, 1, 0.95, 0.75, 0.75) h.halo:SetPoint("CENTER")
		h.sh = h:CreateTexture(nil, "BACKGROUND", nil, 1) h.sh:SetTexture(RT .. DW[1]) h.sh:SetVertexColor(0, 0, 0, 0.45)
		h.t = h:CreateTexture(nil, "ARTWORK", nil, 1) h.t:SetTexture(RT .. DW[1]) h.t:SetPoint("CENTER")
		h.wing = 1
		return h
	end
	local function flap(h, k)
		k = k % 4 + 1
		if h.wing == k then return end
		h.wing = k
		h.t:SetTexture(RT .. DW[k]) h.sh:SetTexture(RT .. DW[k])
		h.t:SetRotation(h.a or 0) h.sh:SetRotation(h.a or 0)
	end
	local function dragons(s, r)
		for i = 1, 20 do
			local h = heads[i]
			if i <= s.n and s.alive[i] then
				if not h then
					h = newdragon(top)
					h.lab = UI.Plate(top, top:GetFrameLevel() + 12)
					heads[i] = h
				end
				h.z = math.max(cell * 1.8, 28)
				local c = UI.SEAT[i]
				h.t:SetVertexColor(math.min(1, c[1] * 1.15 + 0.08), math.min(1, c[2] * 1.15 + 0.08), math.min(1, c[3] * 1.15 + 0.08), 1)
				h.halo:SetShown(i == r.me) h.halo:SetSize(h.z * 1.5, h.z * 1.5)
				dsize(h) height(h, 0) turnto(h, DIR[s.face[i]])
				h.lab:Set(r, i, s.n <= 8 and 42 or 20)
				local a = xy(s.x[i], s.y[i]) -- das Schild bleibt im Feld
				local w = h.lab:GetWidth() / 2 + 4
				h.lab:SetPoint("CENTER", h, "CENTER", math.max(w, math.min(B - w, a)) - a, s.y[i] <= 1 and -h.z * 0.5 or h.z * 0.5)
				h:SetAlpha(1) h:Show() h.lab:Show() put(h, s.x[i], s.y[i])
			elseif h then h:Hide() h.lab:Hide() end
		end
	end
	-- Stichflammen, wenn einer ausscheidet
	local burst = {}
	for i = 1, 6 do local b = UI.Frame(top, 10, 10) b:SetFrameLevel(top:GetFrameLevel() + 14) b.f = newflame(b) b.f:SetPoint("BOTTOM") b.g = M.Tex(b, "wolke", "BACKGROUND", 0, 1, 0.5, 0.1, 1) b.g:SetBlendMode("ADD") b.g:SetPoint("CENTER") b:Hide() burst[i] = b end
	local bn = 0
	local function flare(x, y, wait)
		bn = bn % 6 + 1
		local b = burst[bn]
		UI.Tween("knall" .. bn, 0.05, function() end, function()
			local a, d = xy(x, y)
			bits:Burst(a, d, 14, UI.FX.blast) bits:Burst(a, d, 8, UI.FX.splash) bits:Burst(a, d, 2, UI.FX.smoke) UI.Bump()
		end, wait or 0.001)
		UI.Tween("stich" .. bn, 0.7, function(k)
			b:Show() put(b, x, y)
			local z = cell * (1.6 + 2.6 * math.sin(math.min(1, k * 1.4) * math.pi / 2))
			b.f:SetSize(z, z * 1.5) b.f:SetPoint("BOTTOM", b, "CENTER", 0, -cell * 0.5) frame(b.f, math.floor(k * 15) % 8) b.f:SetVertexColor(1, 0.72 - 0.35 * k, 0.25 - 0.2 * k, 1 - k * k)
			b.g:SetSize(z * 1.9, z * 1.9) b.g:SetAlpha(0.9 * (1 - k))
		end, function() b:Hide() end, wait or 0.001)
	end

	---------------- Lenken
	local marks, ghost = {}, nil
	for i = 1, 3 do
		local w = UI.Frame(top, 20, 20) w:SetFrameLevel(top:GetFrameLevel() + 1)
		w.bg = UI.Tex(w, "pfad", "weiss", "BACKGROUND") w.bg:SetAllPoints()
		w.g = UI.Shine(w, 30, "BACKGROUND", 1, 1, 1, 1, 1) w.g:SetPoint("CENTER")
		w.x = UI.Icon(w, "kreuz", 16, "weiss", "OVERLAY", 2) w.x:SetPoint("CENTER")
		w.j = UI.Icon(w, "sprung", 13, "weiss", "OVERLAY", 3) w.j:SetPoint("CENTER")
		marks[i] = w
	end
	ghost = newdragon(top) ghost:SetFrameLevel(top:GetFrameLevel() + 2) ghost.halo:Hide() ghost.sh:Hide() ghost:SetAlpha(0.6) ghost:Hide()
	-- Weg eines Plans über das Feuer von jetzt: { x, y, Blick, verbrannt }
	local function path(r, p, jp)
		local s, out, own = r.R, {}, {}
		local x, y, fc, dead = s.x[r.me], s.y[r.me], s.face[r.me], false
		for k = 1, 3 do
			fc = F.Face(fc, p[k])
			local d = jp == k and 2 or 1
			x, y = x + E.DX[fc] * d, y + E.DY[fc] * d
			local c = (y - 1) * s.size + x
			dead = dead or x < 1 or y < 1 or x > s.size or y > s.size or s.fire[c] ~= nil or own[c] == true
			own[c] = true
			out[k] = { x, y, fc, dead }
		end
		return out
	end
	local trail = {}
	-- Der Plan, der am besten zur Maus passt: möglichst nah heran, dort wo sie langfuhr, danach geradeaus weiter
	local function steer(r, cx, cy)
		local s = r.R
		local ix, iy = math.floor(cx + 0.5), math.floor(cy + 0.5)
		local mx, my = s.x[r.me], s.y[r.me]
		if ix == mx and iy == my then trail = {} else
			local key = (iy - 1) * s.size + ix
			if trail[#trail] ~= key then trail[#trail + 1] = key if #trail > 6 then table.remove(trail, 1) end end
		end
		local seen = {}
		for _, c in ipairs(trail) do seen[c] = true end
		local best, bp, bj
		local from, to = 0, 0
		if v.hop and not s.jumped[r.me] then from, to = 1, 3 end
		for jp = from, to do for a = 0, 2 do for b = 0, 2 do for c = 0, 2 do
			local p = { a, b, c }
			local out = path(r, p, jp)
			local bonus = 0
			for k = 1, 3 do
				local q = out[k]
				if seen[(q[2] - 1) * s.size + q[1]] then bonus = bonus + 0.30 end
				local score = math.sqrt((q[1] - cx) ^ 2 + (q[2] - cy) ^ 2) - bonus + (q[4] and 1.1 or 0) + (not q[4] and out[3][4] and 0.8 or 0)
				for z = 1, 3 do if p[z] ~= 0 then score = score + (z > k and 0.6 or 0.03) end end
				if jp > k then score = score + 0.3 end
				if not best or score < best - 0.0001 then best, bp, bj = score, p, jp end
			end
		end end end end
		if ix == mx and iy == my and not v.hop then bp, bj = { 0, 0, 0 }, 0 end
		if bp[1] ~= plan[1] or bp[2] ~= plan[2] or bp[3] ~= plan[3] or bj ~= jump then plan, jump, v.sure = bp, bj, nil return true end
	end
	local function cursor() local x, y = UI.Cursor(board) local o = (B - size * cell) / 2 return (x - o) / cell + 0.5, (y - o) / cell + 0.5, x >= 0 and y >= 0 and x <= B and y <= B end
	local function showplan(r)
		local s = r.R
		local on = v.aim and s.alive[r.me] and (s.phase == "seal" or s.phase == "open")
		local out = on and path(r, plan, jump) or {}
		local last
		for i = 1, 3 do
			local w, p = marks[i], out[i]
			local inside = p and p[1] >= 1 and p[2] >= 1 and p[1] <= s.size and p[2] <= s.size
			local first = p and p[4] and (i == 1 or not out[i - 1][4])
			w:SetShown(inside and (not p[4] or first) or false)
			if inside then
				w:SetSize(cell - 1, cell - 1) put(w, p[1], p[2])
				local q = p[4] and UI.Color("rot") or UI.SEAT[r.me]
				UI.Paint(w.bg, { q[1] * 0.75 + 0.25, q[2] * 0.75 + 0.25, q[3] * 0.75 + 0.25, 1 }, 0.9)
				w.g:SetVertexColor(q[1], q[2], q[3], 0.75) w.g:SetSize(cell * 2.1, cell * 2.1)
				w.x:SetShown(p[4]) w.x:SetSize(cell * 0.7, cell * 0.7) w.j:SetShown(jump == i and not p[4]) w.j:SetSize(cell * 0.62, cell * 0.62)
			end
			if p and not p[4] then last = p end
		end
		local h = heads[r.me]
		if on and h and h:IsShown() then turnto(h, DIR[F.Face(s.face[r.me], plan[1])]) end
		ghost:SetShown(last ~= nil)
		if last then
			ghost.z = h and h.z or cell * 2 dsize(ghost) turnto(ghost, DIR[last[3]]) put(ghost, last[1], last[2])
			local c = UI.SEAT[r.me] ghost.t:SetVertexColor(math.min(1, c[1] + 0.2), math.min(1, c[2] + 0.2), math.min(1, c[3] + 0.2), 1)
		end
		return on and out[3][4] or false
	end
	local function hop(on)
		local r = ns.round
		if not canPlan(r) then return end
		if r.R.jumped[r.me] then ns.Say("Du bist in dieser Runde schon gesprungen.") return end
		if on == nil then on = not v.hop end
		if v.hop == on then return end
		v.hop, v.aim, trail = on, true, {}
		if not on then jump = 0 end
		ns.Sound("tap")
		v.fresh = true
		v:Live(r)
	end
	board:SetScript("OnMouseDown", function(_, btn) if btn == "RightButton" then v.rt = GetTime() v.was = v.hop hop() end end)
	board:SetScript("OnMouseUp", function(_, btn)
		local r = ns.round
		if btn == "RightButton" then if v.rt and GetTime() - v.rt > 0.4 and not v.was then hop(false) end v.rt = nil return end
		if not canPlan(r) then return end
		local cx, cy, inside = cursor()
		if not inside then return end
		v.aim = true
		steer(r, cx, cy)
		local dead = showplan(r)
		local code = F.Code(plan, jump)
		if dead and v.sure ~= code then v.sure = code ns.Say("Dieser Weg führt ins Feuer. Klick noch einmal, wenn du das willst.") v:Live(r) return end
		if ns.CanRoll() and ns.Seal(code) then v.rt = nil v:Live(r) end
	end)
	local ft, fk = 0, 0
	board:SetScript("OnUpdate", function(_, dt)
		time, ft = time + dt, ft + dt
		if ft > 0.045 then -- jedes Mal die Hälfte der Flammen weiterschalten
			ft, fk = 0, fk + 1
			for c, t in pairs(cells) do
				if t.on and (c + fk) % 2 == 0 then t.k = (t.k + 1) % 8 frame(t.f, t.k) frame(t.c, t.k)
				elseif t.hot then t.g:SetAlpha(0.42 + 0.26 * math.sin(time * 5))
				elseif t.glow and UI.FxOn() then t.s:SetAlpha(0.76 + 0.24 * math.sin(time * 5 + c * 0.73)) end
			end
			if math.random() < 0.3 then bits:Burst(20 + math.random() * (B - 40), -40 - math.random() * (B - 60), 1, UI.FX.ember) end
		end
		for i, h in pairs(heads) do if h:IsShown() then flap(h, math.floor(time * (h.fast and 15 or 8) + i * 1.7)) end end
		if ghost:IsShown() then flap(ghost, math.floor(time * 8)) end
		local r = ns.round
		if not canPlan(r) or not board:IsMouseOver() then return end
		local cx, cy, inside = cursor()
		if not inside then return end
		if not v.aim or v.fresh or math.abs(cx - (v.cx or -9)) + math.abs(cy - (v.cy or -9)) > 0.08 then
			local new = not v.aim or v.fresh
			v.aim, v.fresh, v.cx, v.cy = true, nil, cx, cy
			if steer(r, cx, cy) or new then v:Live(r) end
		end
	end)
	-- kurze Bedienhilfe unter dem Feld
	local help = {}
	for i, d in ipairs({ { "Maus", "lenken" }, { "Linksklick", "losfliegen" }, { "Rechtsklick", "Sprung" } }) do
		local b = UI.Card(f, 84, 46, 14, "karte", "Button")
		b.a = UI.Text(b, 12, d[1], "titel") b.a:SetPoint("TOP", 0, -8)
		b.b = UI.Text(b, 11, d[2], "neben") b.b:SetPoint("BOTTOM", 0, 8)
		b:SetPoint("TOPLEFT", f, "TOPLEFT", 11 + (i - 1) * 91, -284)
		help[i] = b
	end
	help[3]:SetScript("OnClick", function() hop() end)

	local function fresh() plan, jump, trail = { 0, 0, 0 }, 0, {} v.hop, v.aim, v.sure, v.cx = false, false, nil, nil end
	function v:Reset(r, h)
		fresh() v.rt = nil
		size = F.Size(r.R.n) cell = math.floor((B - 8) / size * 2) / 2
		way = {} bits:Clear()
		for _, c in pairs(cells) do c.g:Hide() c.f:Hide() c.c:Hide() c.s:Hide() c.m:Hide() c.on, c.hot, c.glow = false, false, false end
		for _, g in pairs(grid) do g:Hide() end
		for _, d in pairs(heads) do d:Hide() d.lab:Hide() end
		for i = 1, 3 do marks[i]:Hide() end
		for _, b in ipairs(burst) do b:Hide() end
		ghost:Hide()
		local n, o = 0, (B - size * cell) / 2
		for i = 1, size - 1 do
			local a, b = line(n + 1), line(n + 2)
			n = n + 2
			a:ClearAllPoints() a:SetSize(size * cell, 1) a:SetPoint("TOPLEFT", board, "TOPLEFT", o, -o - i * cell)
			b:ClearAllPoints() b:SetSize(1, size * cell) b:SetPoint("TOPLEFT", board, "TOPLEFT", o + i * cell, -o)
		end
	end
	function v:Play(e, r, fast)
		local known, d = common(e, r, fast)
		if known then return d end
		local s = e.s
		if e.name == "plan" then
			for i = 1, s.n do if s.alive[i] then local c = (s.y[i] - 1) * s.size + s.x[i] way[c] = way[c] or s.face[i] * 10 end end
			fresh() showplan(r) fire(s, F.Ring(s)) dragons(s, r) chipline(s) if not fast and s.alive[r.me] then ns.Sound("turn") end return 0
		elseif e.name == "step" then
			for i = 1, 3 do marks[i]:Hide() end
			ghost:Hide()
			-- den Weg mitzeichnen: was man verlässt, bekommt den richtigen Bogen
			for i, p in pairs(e.from) do
				local c, d = (p[2] - 1) * s.size + p[1], s.face[i]
				way[c] = math.floor((way[c] or d * 10) / 10) * 10 + d
				if not e.out[i] then way[(e.to[i][2] - 1) * s.size + e.to[i][1]] = d * 10 end
			end
			if fast then fire(s, F.Ring(s)) dragons(s, r) return 0 end
			UI.Status("Schritt " .. e.k .. " von 3", "")
			local gone = {}
			for i, p in pairs(e.from) do
				local h, to = heads[i], e.to[i]
				local a0, a1 = h.a or 0, DIR[s.face[i]]
				local da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
				h.fast = true
				UI.Tween("spur" .. i, 0.46, function(k)
					turnto(h, a0 + da * math.min(1, k * 1.8))
					local u = e.jump[i] and math.sin(k * math.pi) or 0
					put(h, p[1] + (to[1] - p[1]) * k, p[2] + (to[2] - p[2]) * k, u * cell * 0.3)
					dsize(h, 1 + u * 0.45) height(h, u * 1.6)
				end, function() h.fast = nil end)
				if e.out[i] then
					gone[#gone + 1] = i
					h.lab:Hide()
					UI.Tween("spuro" .. i, 0.3, function(k) h:SetAlpha(1 - k) end, function() h:Hide() end, 0.42)
					flare(math.max(0.4, math.min(s.size + 0.6, to[1])), math.max(0.4, math.min(s.size + 0.6, to[2])), 0.36)
				end
			end
			UI.Tween("spurf", 0.05, function() end, function() fire(s, F.Ring(s)) ns.Sound(#gone > 0 and "out" or "tap") end, 0.36)
			if #gone > 0 then
				table.sort(gone)
				local i = gone[1]
				UI.Status(#gone == 1 and UI.Name(r, i, true) .. (i == r.me and " bist raus" or " ist raus") or #gone .. " Drachen sind raus", #gone == 1 and ({ rand = "Über den Rand", feuer = "Ins Feuer geflogen", krach = "Zusammengestoßen" })[e.why[i]] or "", "schlecht")
				return 1.35
			end
			return 0.62
		elseif e.name == "burn" then
			fire(s, 0)
			if fast then dragons(s, r) return 0 end
			UI.Status("Der Rand brennt", "") ns.Sound("hit")
			for i in pairs(e.out) do local h = heads[i] if h then h.lab:Hide() flare(s.x[i], s.y[i]) UI.Tween("spuro" .. i, 0.4, function(k) h:SetAlpha(1 - k) end, function() h:Hide() end) end end
			return 0.9
		end
	end
	function v:Live(r)
		local s = r.R
		if s.phase ~= "seal" and s.phase ~= "open" then return end
		chipline(s)
		local can = canPlan(r)
		if not can and not ns.Sealing() then v.aim = false end
		local dead = showplan(r)
		for i, b in ipairs(help) do b:SetAlpha(can and not (i == 3 and s.jumped[r.me]) and 1 or 0.42) end
		help[3].box:Paint((v.hop or jump > 0) and "wahl" or "karte")
		help[3].b:SetText(s.jumped[r.me] and "verbraucht" or v.hop and "springt" or "Sprung")
		local ring = F.Ring(s)
		idleStatus(r, dead and "Dieser Weg führt ins Feuer!" or v.hop and "Sprung: ein Feld wird übersprungen" or ring > 0 and "Der glühende Ring brennt nach diesem Zug" or "Lenk mit der Maus, Linksklick fliegt los")
	end
	return v
end

---------------------------------------------------------------- Gobbo-Rallye
function UI.Views.rallye(f)
	local G = E.games.rallye
	local v, pick, look = {}, nil, nil
	local BW, BH = 258, 226
	local board = UI.Frame(f, BW, BH, "Button") board:SetPoint("TOP", 0, -4)
	local TOP, LOW = 22, 11 -- Tribüne oben, Feldnummern unten
	local X0, STEP = 34, 8.65
	local function fx(p) return X0 + math.min(24.3, p) * STEP end
	local L0 = board:GetFrameLevel()
	local crowd = UI.Gr(board, "tribuene", "BACKGROUND", 1) crowd:SetSize(BW, TOP) crowd:SetPoint("TOP") crowd:SetTexCoord(0, 0.6, 0, 1)
	local road = UI.Gr(board, "piste", "BACKGROUND", 0) road:SetPoint("TOPLEFT", 0, -TOP) road:SetPoint("BOTTOMRIGHT")
	for p = 0, 23 do local t = UI.Tex(board, nil, { 1, 1, 1, p % 6 == 0 and 0.24 or 0.07 }, "BACKGROUND", 3) t:SetSize(p == 0 and 2 or 1, BH - TOP) t:SetPoint("TOP", board, "TOPLEFT", fx(p) + (p == 0 and 0 or -STEP / 2), -TOP) end
	for p = 6, 18, 6 do local t = UI.Text(board, 8.5, p, { 1, 1, 1, 0.6 }, true) t:SetPoint("CENTER", board, "BOTTOMLEFT", fx(p), 6) end
	local goal = UI.Gr(board, "ziel", "BACKGROUND", 4) goal:SetSize(14, BH - TOP) goal:SetTexCoord(0, 1, 22 / 256, 1) goal:SetPoint("TOP", board, "TOPLEFT", fx(24), -TOP)
	local frame = UI.Frame(board, BW, BH) frame:SetPoint("CENTER") frame:SetFrameLevel(L0 + 34) frame:EnableMouse(false)
	for _, p in ipairs({ { "TOP", BW + 4, 3 }, { "BOTTOM", BW + 4, 3 }, { "LEFT", 3, BH + 4 }, { "RIGHT", 3, BH + 4 } }) do local t = UI.Tex(frame, nil, { 0.13, 0.10, 0.09, 1 }, "ARTWORK") t:SetSize(p[2], p[3]) t:SetPoint("CENTER", frame, p[1]) end
	local bits = UI.Flying(board, L0 + 32)
	local oils, lanes = {}, {}
	-- Öl liegt quer über alle Bahnen, damit jeder sieht, dass es ihn trifft
	for p = 1, 23 do local o = UI.Frame(board, STEP * 1.4, BH - TOP) o:EnableMouse(false) o:SetFrameLevel(L0 + 1) o:SetPoint("TOP", board, "TOPLEFT", fx(p), -TOP) o.bg = UI.Gr(o, "oel", "ARTWORK") o.bg:SetAllPoints() oils[p] = o end
	for i = 1, 20 do
		local l = UI.Frame(board, BW, 20) l:EnableMouse(false) l:SetFrameLevel(L0 + 2)
		l.hi = UI.Tex(l, nil, { 1, 0.86, 0.4, 0.2 }, "BACKGROUND", 3) l.hi:SetAllPoints()
		l.own = UI.Tex(l, nil, { 1, 0.86, 0.4, 0.12 }, "BACKGROUND", 2) l.own:SetAllPoints()
		l.sep = UI.Tex(l, nil, { 1, 1, 1, 0.13 }, "BACKGROUND", 4) l.sep:SetHeight(1) l.sep:SetPoint("BOTTOMLEFT") l.sep:SetPoint("BOTTOMRIGHT")
		l.t = UI.Text(l, 9, "", "weiss", true, "LEFT")
		l.car = UI.Kart(l) l.car:SetFrameLevel(L0 + 4 + math.min(20, i))
		l.card = UI.Frame(l, 20, 25) l.card:EnableMouse(false) l.card:SetFrameLevel(L0 + 26) UI.RaceCard(l.card, "ARTWORK"):SetAllPoints() l.card:Hide()
		lanes[i] = l
	end
	local info = UI.Text(f, 11.5, "", "neben") info:SetPoint("TOP", 0, -235)
	local NAME = { "Tempo 1", "Tempo 2", "Tempo 3", "Tempo 4", "Tempo 5", "Tempo 6", "Rempler", "Ölfass", "Turbo" }
	local TEXT = { [7] = "Schubst alle auf dem nächsten besetzten Feld 2 zurück", [8] = "Lässt Öl auf deinem Feld liegen. Du fährst 1", [9] = "Du stehst. Das nächste Tempo zählt doppelt" }
	local cards = {}
	for c = 1, 9 do
		local b = UI.Card(f, 48, 52, 12, "karte", "Button")
		local pic = UI.RaceCard(b, "ARTWORK", 1) pic:SetSize(29, 36.4) pic:SetPoint("TOP", 0, -3) b:Card(c)
		b.s = UI.Text(b, 8.5, "", "text") b.s:SetPoint("BOTTOM", 0, 3)
		b:SetScript("OnMouseDown", function() v.hold = c end)
		b:SetScript("OnMouseUp", function()
			local r = ns.round
			local x, y = UI.Cursor(board)
			local onBoard = v.hold == c and x >= 0 and y >= 0 and x <= BW and y <= BH
			v.hold = nil
			if not canPlan(r) then return end
			if r.R.used[r.me][c] then ns.Say("Diese Karte ist schon weg.") return end
			if onBoard then pick = c v:Live(r) end
		end)
		b:SetScript("OnClick", function()
			local r = ns.round
			if not canPlan(r) then return end
			if r.R.used[r.me][c] then ns.Say("Diese Karte ist schon weg.") return end
			pick = pick ~= c and c or nil ns.Sound("tap") v:Live(r)
		end)
		cards[c] = b
	end
	local go = UI.Button(f, 258, 44, "Fertig", "blau", function() local r = ns.round if pick and canPlan(r) and ns.Seal(pick - 1) then v:Live(r) end end, "ok", 16)
	board:SetScript("OnClick", function() local _, y = UI.Cursor(board) local r = ns.round local i = math.floor((y - TOP) / (v.lane or 20)) + 1 look = r and i >= 1 and i <= r.R.n and look ~= i and i or nil if r then v:Live(r) end end)
	function v:OnSeat(i) look = look ~= i and i or nil v:Live(ns.round) end
	local function park(l, p, dy)
		l.at = p l.car:SetPoint("CENTER", l, "LEFT", fx(p), (dy or 0) + l.car.z * 0.04)
		if l.big then -- der Name fährt neben dem Wagen mit
			local w = l.t:GetStringWidth() + 5
			local right = fx(p) + l.car.z / 2 + w < BW - 22
			l.t:SetPoint("LEFT", l, "LEFT", fx(p) + (right and l.car.z / 2 + 4 or -l.car.z / 2 - w), 0)
		end
	end
	local function spot(i, p) return fx(p), -TOP - (i - 0.5) * v.lane end
	local time = 0
	board:SetScript("OnUpdate", function(_, dt)
		time = time + dt
		local r = ns.round
		local won = r and r.state == "over" and r.R and not ns.Showing() and r.R.winners
		for _, l in ipairs(lanes) do if l:IsShown() and l.car.fire:IsShown() then l.car.fire:SetAlpha(0.6 + 0.4 * math.sin(time * 18 + l.car.beat)) end end
		if won and UI.FxOn() then for _, w in ipairs(won) do if lanes[w] then lanes[w].car:Tilt(0.2 + 0.25 * math.sin(time * 6)) end end end
	end)
	local function cars(s, r, pos)
		for i, l in ipairs(lanes) do
			l:SetShown(i <= s.n)
			if i <= s.n then
				l:SetAlpha(s.alive[i] and 1 or 0.35)
				l.car:Tilt(0) park(l, (pos or s.pos)[i])
				l.car.fire:SetShown(s.turbo[i] == true)
			end
		end
	end
	local function oil(s) for p, o in ipairs(oils) do o:SetShown(s.oil[p] == true) end end
	function v:Reset(r, h)
		pick, look, self.hold = nil, nil, nil
		local n = r.R.n
		self.lane = (BH - TOP - LOW) / n
		bits:Clear()
		for i, l in ipairs(lanes) do
			l:SetSize(BW, self.lane) l:SetPoint("TOPLEFT", board, "TOPLEFT", 0, -TOP - (i - 1) * self.lane)
			local h = math.max(17, math.min(30, self.lane * 0.85)) -- Karte neben dem Wagen, bei schmalen Bahnen abwechselnd versetzt
			l.card:SetSize(h * 0.8, h) l.card.w = h * 0.8 l.card.far = self.lane < 17 and i % 2 == 0 l.card:Hide()
			if i <= n then
				local big = self.lane >= 20
				l.big = big
				l.car:Set(r, i, math.max(22, math.min(40, self.lane * 1.5)))
				l.own:SetShown(i == r.me)
				l.t:SetPoint("LEFT", 5, 0) l.t:SetAlpha(1)
				UI.Resize(l.t, big and 9 or math.min(9, math.max(7.5, self.lane * 0.75)))
				UI.Fit(l.t, i == r.me and "Du" or big and ns.First(r.names[i]) or UI.Letters(r, i), big and 90 or 18, 7) UI.Ink(l.t, i == r.me and "gold" or "weiss")
			end
		end
		for c, b in ipairs(cards) do local row = c <= 5 and 0 or 1 b:SetPoint("TOPLEFT", f, "TOPLEFT", (row == 0 and 15 or 41) + (row == 0 and c - 1 or c - 6) * 52.5, -254 - row * 57) end
		go:SetPoint("TOP", f, "TOP", 0, -math.min(376, h - 54))
		for _, o in ipairs(oils) do o:Hide() end
	end
	function v:Play(e, r, fast)
		local known, d = common(e, r, fast)
		if known then return d end
		local s = e.s
		if e.name == "plan" then pick = nil cars(s, r) oil(s) chipline(s) for _, l in ipairs(lanes) do l.card:Hide() end if not fast and s.alive[r.me] then ns.Sound("turn") end return 0
		elseif e.name == "drive" then
			if fast then cars(s, r) oil(s) return 0 end
			UI.Status("Karten auf den Tisch", "")
			local crash = {}
			for i, l in ipairs(lanes) do
				local c = e.card[i]
				if i <= s.n and c then
					l.card:Show() l.card:Card(c) l.card:SetAlpha(0)
					local at = fx(e.was[i])
					local d = l.car.z / 2 + 1 + l.card.w / 2 + (l.card.far and l.card.w + 1 or 0)
					l.card:SetPoint("CENTER", l, "LEFT", at + d + l.card.w / 2 > BW - 3 and at - d or at + d, 0)
					UI.Tween("rkarte" .. i, 0.25, function(k) l.card:SetAlpha(k) if l.big then l.t:SetAlpha(1 - k) end end, nil, i * 0.4 / s.n)
					if c == 9 or e.boost[i] then l.car.fire:Show() end
				end
				if e.crash[i] then crash[#crash + 1] = i end
			end
			ns.Sound("seal")
			local ram = next(e.hit) ~= nil
			local t1 = 1.1
			if ram then for i in pairs(e.hit) do local a, b = e.was[i], e.from[i] UI.Tween("rem" .. i, 0.35, function(k) park(lanes[i], a + (b - a) * k) lanes[i].car:Tilt(math.sin(k * math.pi) * 0.45) end, nil, t1) end
				UI.Tween("remt", 0.05, function() end, function()
					UI.Status("Rempler!", "Zwei Felder zurück") ns.Sound("hit")
					for i in pairs(e.hit) do local x, y = spot(i, e.was[i]) bits:Burst(x, y, 8, UI.FX.star) end
				end, t1) t1 = t1 + 0.6 end
			UI.Tween("fahr", 0.05, function() end, function()
				for _, l in ipairs(lanes) do l.card:Hide() l.t:SetAlpha(1) end
				if #crash > 0 then table.sort(crash) local n = {} for k = 1, math.min(3, #crash) do n[k] = UI.Name(r, crash[k], k == 1) end UI.Status("Krach! Nur 1 Feld", #crash > 3 and #crash .. " mit gleichem Tempo" or table.concat(n, ", ") .. " mit gleichem Tempo", "schlecht") ns.Sound("hit")
					for _, i in ipairs(crash) do local x, y = spot(i, e.from[i]) bits:Burst(x + lanes[i].car.z * 0.4, y, #crash > 5 and 4 or 9, UI.FX.blast) bits:Burst(x, y, 1, UI.FX.smoke) end
					if e.crash[r.me] then UI.Bump() end
				else UI.Status("Gas!", "") end
			end, t1)
			for i = 1, s.n do local a, b = e.from[i], s.pos[i] if a ~= b and s.alive[i] then UI.Tween("auto" .. i, 0.75, function(k)
				local l = lanes[i]
				local z = l.car.z
				park(l, a + (b - a) * k, k > 0 and k < 1 and math.sin(k * 40 + l.car.beat) * 0.7 or 0)
				-- beim Krachen wackeln, auf dem Öl kreiseln
				l.car:Tilt(e.slip[i] and k > 0.7 and (k - 0.7) / 0.3 * 4 * math.pi or e.crash[i] and math.sin(k * 3 * math.pi) * 0.3 * (1 - k) or 0)
				if k > 0 and k < 0.95 then local x, y = spot(i, l.at) if e.boost[i] and math.random() < 0.4 then bits:Burst(x - z * 0.5, y, 1, UI.FX.splash) elseif math.random() < 0.1 then bits:Burst(x - z * 0.45, y - z * 0.1, 1, UI.FX.dust) end end
			end, nil, t1 + 0.05) end end
			UI.Tween("oelt", 0.05, function() end, function() cars(s, r) oil(s) for i in pairs(e.slip) do local x, y = spot(i, s.pos[i]) bits:Burst(x, y, 6, UI.FX.dust) end if next(e.slip) then ns.Sound("out") end end, t1 + 0.85)
			return t1 + (#crash > 0 and 1.7 or 1.1)
		end
	end
	function v:Live(r)
		local s = r.R
		if s.phase ~= "seal" and s.phase ~= "open" then return end
		chipline(s)
		local can = canPlan(r)
		local mine = s.used[r.me]
		if not can and not ns.Sealing() then pick = nil end
		for c, b in ipairs(cards) do
			local n = 0
			for i = 1, s.n do if i ~= r.me and s.alive[i] and not s.used[i][c] then n = n + 1 end end
			b.s:SetText(mine[c] and "weg" or "Gegner " .. n) UI.Fit(b.s, b.s:GetText(), 44, 7)
			b.box:Paint(pick == c and "wahl" or "karte")
			b:SetAlpha(mine[c] and 0.28 or can and 1 or pick == c and 1 or 0.5)
		end
		for i, l in ipairs(lanes) do l.hi:SetShown(i <= s.n and look == i) end
		if look then
			local t = {}
			for c = 1, 9 do if not s.used[look][c] then t[#t + 1] = c <= 6 and tostring(c) or NAME[c] end end
			UI.Fit(info, UI.Name(r, look, true) .. (look == r.me and " hast noch: " or " hat noch: ") .. table.concat(t, ", "), 262)
		else UI.Fit(info, pick and (TEXT[pick] or (s.turbo[r.me] and "Mit Turbo: " .. pick * 2 .. " Felder" or "Fährt " .. pick .. (pick == 1 and " Feld" or " Felder")) .. ", wenn es sonst " .. (G.Limit(#S.Alive(s)) == 2 and "keiner legt" or "kaum einer legt")) or "Tippe auf eine Bahn, um die Karten zu sehen", 262) end
		go:On(can and pick ~= nil and ns.CanRoll()) go:Text(ns.Sealing() and "Verschlossen" or pick and NAME[pick] .. " legen" or "Karte wählen")
		idleStatus(r, "Zug " .. s.nr .. ". Krach ab " .. G.Limit(#S.Alive(s)) .. " gleichen Tempokarten")
	end
	return v
end
