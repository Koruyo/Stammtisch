-- Stammtisch – UI_Arena: Tisch der Lava-Arena. Aufbau wie in UI_Round2.lua.
-- Planen: die eigene Figur auf eine Platte daneben ziehen läuft, auf einen Nachbarn ziehen schubst, antippen hält fest. Oder mit den drei
-- Knöpfen. Nichts wird von selbst gewählt, erst „Fertig" schickt den Plan ab.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local V = UI.RoundView
local K = ns.RoundRules
local H = V.help
local nameOf, says, show, mouse, lit = H.nameOf, H.says, H.show, H.mouse, H.lit
local FX = UI.FX
local BLUE, ORANGE, RED, SUN = { 0.25, 0.68, 1 }, { 1, 0.58, 0.12 }, { 1, 0.22, 0.18 }, UI.hex("ffd65c")
local PIT = 264 -- Kante des Felds
local TURN = { math.pi / 2, 0, -math.pi / 2, math.pi } -- der Pfeil zeigt im Bild nach rechts
local DX, DY = { 0, 1, 0, -1 }, { 1, 0, -1, 0 } -- auf dem Bildschirm zählt y nach oben
local WALK, SHOVE, HOLD = "walk", "shove", "hold"
-- Dauer der Teile eines Zugs in Sekunden
local MOVE, FALL, REST, SINK = 0.5, 0.6, 0.35, 0.7

function V.big.arena(tab)
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -70)
	local heads, layout = H.heads(bd)
	bd.big, bd.main, bd.slow, bd.heads, bd.tiles, bd.men = true, true, 10, heads, {}, {}
	local run, stale, time = 0, false, 0
	local size, wide, cw, n = 5, 7, 50, 2 -- Platten je Seite, dasselbe mit Rahmen, Kante einer Platte, Leute
	local acts, tool, nr, grab = {}, nil, 0, nil -- mein Plan: { { "walk", 2 }, ... }
	local hot = {} -- glühende Platten

	for _, a in ipairs(heads) do
		a.ok = UI.Frame(a, 13, 13) a.ok:SetPoint("BOTTOMRIGHT", 3, -3) a.ok:SetFrameLevel(a:GetFrameLevel() + 3) a.ok:EnableMouse(false) a.ok:Hide()
		UI.Tex(a.ok, "round", "ARTWORK", 0, 0.18, 0.75, 0.32, 1):SetAllPoints()
		local t = UI.Tex(a.ok, "i_check", "ARTWORK", 1) t:SetSize(9, 9) t:SetPoint("CENTER")
	end
	local pit = UI.Frame(bd, PIT, PIT) pit:SetPoint("TOP", 0, -62) pit.ground = "dark" pit:EnableMouse(true)
	local lava = UI.Tex(pit, "gr_lava", "BACKGROUND", 0) lava:SetPoint("TOPLEFT", 1, -1) lava:SetPoint("BOTTOMRIGHT", -1, 1)
	local flow = UI.Tex(pit, "gr_lavaglut", "BACKGROUND", 1) flow:SetBlendMode("ADD") flow:SetAllPoints(lava)
	local heat = UI.Tex(pit, "glow", "BACKGROUND", 2, 1, 0.45, 0.05, 0.3) heat:SetBlendMode("ADD") heat:SetSize(300, 300) heat:SetPoint("CENTER")
	local rim = UI.Frame(pit, 286, 286) rim:SetPoint("CENTER") rim:SetFrameLevel(pit:GetFrameLevel() + 2) rim:EnableMouse(false)
	UI.Tex(rim, "gr_grube", "ARTWORK"):SetAllPoints()
	local L0 = pit:GetFrameLevel()
	local bits = UI.Flying(pit, L0 + 24)

	local function place(c) local x, y = K.ArenaXY({ wide = wide }, c) local m = PIT / 2 - 2 return math.max(-m, math.min(m, (x - (size + 1) / 2) * cw)), math.max(-m, math.min(m, ((size + 1) / 2 - y) * cw)) end -- in der Lava nicht ganz bis an den Rand des Handys
	local function at(x, y) -- Bildschirm -> Zelle, auch eine in der Lava
		local a, b = math.floor(x / cw + (size + 1) / 2 + 0.5), math.floor((size + 1) / 2 - y / cw + 0.5)
		if a >= 0 and a <= size + 1 and b >= 0 and b <= size + 1 then return b * wide + a + 1 end
	end
	bd.At = place
	local function stone(t, k, a, dx) t:SetScale(k) t:SetPoint("CENTER", pit, "CENTER", (t.x + (dx or 0)) / k, t.y / k) t:SetAlpha(a) end
	for f = 1, 49 do
		local t = UI.Frame(pit, 50, 50) t:EnableMouse(false) t:SetFrameLevel(L0 + 1)
		local u, v = (f * 5 + math.floor((f - 1) / 7)) % 2 / 2, math.floor((f * 7 + 3) / 4) % 2 / 2
		local p = UI.Tex(t, "gr_platten", "ARTWORK", 0) p:SetAllPoints() p:SetTexCoord(u, u + 0.5, v, v + 0.5)
		t.crack = UI.Tex(t, "gr_risse", "ARTWORK", 2) t.crack:SetBlendMode("ADD") t.crack:SetAllPoints() t.crack:SetTexCoord(u, u + 0.5, v, v + 0.5) t.crack:SetAlpha(0)
		t.warm = UI.Tex(t, "glow", "ARTWORK", 1, 1, 0.35, 0.05, 1) t.warm:SetBlendMode("ADD") t.warm:SetPoint("CENTER") t.warm:SetAlpha(0)
		bd.tiles[f] = t
	end
	local tile = {} -- [Zelle] = Platte

	-- Figuren
	local function pose(m, col, row) m.pic:SetTexCoord((m.left and col + 1 or col) / 8, (m.left and col or col + 1) / 8, row / 8, (row + 1) / 8) end
	local function man(level)
		local m = UI.Frame(pit, 40, 40) m:EnableMouse(false) m:Hide()
		m.glow = UI.Tex(m, "glow", "BACKGROUND", 0, 0.3, 0.7, 1, 0.85) m.glow:SetBlendMode("ADD") m.glow:SetPoint("CENTER", 0, -2)
		m.ring = UI.Tex(m, "gr_bodenring", "BACKGROUND", 1)
		m.pic = UI.Tex(m, "gr_gobbos", "ARTWORK", 0) m.pic:SetAllPoints()
		m.guard = UI.Tex(m, "gr_schild", "OVERLAY", 1) m.guard:SetPoint("CENTER", 0, -4) m.guard:SetAlpha(0)
		m.lvl = level
		return m
	end
	local ghost = man() ghost.glow:Hide()
	for i = 1, 20 do
		local m = man()
		m.tag = UI.Frame(m, 30, 12) m.tag:SetPoint("BOTTOM", m, "TOP", 0, -5) m.tag:EnableMouse(false)
		UI.Slice(m.tag, 5, C.black, 0.68)
		m.tag.t = UI.Text(m.tag, 9, "", C.white) m.tag.t:SetPoint("CENTER")
		m.beat = i * 0.7
		bd.men[i] = m
	end
	local function put(m, x, y, k, a)
		k = k or 1
		m.x, m.y = x, y
		m:SetScale(k) m:SetPoint("CENTER", pit, "CENTER", x / k, (y + cw * 0.12) / k) m:SetAlpha(a or 1)
		m:SetFrameLevel(L0 + 4 + math.max(0, math.min(9, math.floor((PIT / 2 - y) / cw + 1)))) -- weiter unten steht weiter vorn
	end
	local function dress(m, r, i)
		local z = cw * 1.12
		local s = r.seats[i]
		local a, b, c = UI.ClassColor(s.class)
		m:SetSize(z, z) m.row, m.left = (i - 1) % 6, false
		m.ring:SetSize(z * 0.78, z * 0.36) m.ring:SetPoint("CENTER", m, "CENTER", 0, -z * 0.37) m.ring:SetVertexColor(a, b, c, 1)
		m.glow:SetSize(z * 1.5, z * 1.5) m.glow:SetShown(i == r.me) m.guard:SetSize(z * 0.42, z * 0.42) m.guard:SetAlpha(0)
		m.pic:SetRotation(0) pose(m, 0, m.row)
		if m.tag then
			m.tag.t:SetText(nameOf(r, i)) UI.Fit(m.tag.t, cw + 2, n > 10 and 8 or 9.5, nil, 7)
			local g = i == r.me and SUN or C.white m.tag.t:SetTextColor(g[1], g[2], g[3], 1)
			m.tag:SetWidth(math.min(cw + 6, m.tag.t:GetStringWidth() + 8)) m.tag:Show()
		end
	end

	-- Pfeile und Marken meines Plans: antippen löscht
	local top = UI.Frame(pit, PIT, PIT) top:SetPoint("CENTER") top:SetFrameLevel(L0 + 16) top:EnableMouse(false)
	local marks = {}
	for k = 1, 2 do
		local b = UI.Frame(pit, 34, 34, "Button") b:SetFrameLevel(L0 + 17 + k) b:Hide()
		b.glow = UI.Tex(b, "glow", "BACKGROUND", 0) b.glow:SetBlendMode("ADD") b.glow:SetSize(60, 60) b.glow:SetPoint("CENTER")
		b.pic = UI.Tex(b, "gr_pfeil", "ARTWORK", 0) b.pic:SetSize(34, 34) b.pic:SetPoint("CENTER")
		b.dot = UI.Tex(b, "round", "ARTWORK", 1, 0.04, 0.06, 0.1, 1) b.dot:SetSize(14, 14)
		b.num = UI.Text(b, 10, k, C.white, UI.DISPLAY) b.num:SetPoint("CENTER", b.dot, "CENTER")
		b:SetScript("OnClick", function() if ns.RoundCanPlan() then ns.Sound("tap") for q = 2, k, -1 do acts[q] = nil end bd:Plan() end end)
		marks[k] = b
	end
	bd.marks = marks
	local aim = UI.Tex(top, "gr_pfeil", "OVERLAY", 0) aim:SetSize(30, 30) aim:Hide()

	-- Knöpfe
	local bar = UI.Frame(bd, W - 32, 34) bar:SetPoint("TOP", 0, -334)
	local w3 = (W - 32 - 12) / 3
	bd.tools = {}
	for k, d in ipairs({ { WALK, "Laufen", BLUE }, { SHOVE, "Schubsen", ORANGE }, { HOLD, "Festhalten", SUN } }) do
		local b = UI.Button(bar, w3, 34, d[2], "glass", nil, function() bd:Tool(d[1]) end, 13)
		b:SetPoint("LEFT", (k - 1) * (w3 + 6), 0)
		b.lit = UI.Tex(b, "glow", "BACKGROUND", -1, d[3][1], d[3][2], d[3][3], 0.9) b.lit:SetBlendMode("ADD") b.lit:SetSize(w3 + 34, 74) b.lit:SetPoint("CENTER") b.lit:Hide()
		bd.tools[d[1]] = b
	end
	local info = UI.Panel(bd, W - 32, 34, 12) info:SetPoint("TOP", 0, -334) info:Hide()
	info.t = UI.Text(info, 13, "", C.white) info.t:SetPoint("CENTER")
	bd.info = info.t

	local over = UI.Frame(bd, PIT, 40) over:SetPoint("TOP", 0, 39) over:SetFrameLevel(L0 + 30)
	local cap = UI.Captions(over, "rundearena") cap.game, cap.plain = "runde", true cap:Tip("")
	local say = cap.Say
	function cap:Say(text, sound) cap.at = text ~= "" and GetTime() or nil say(cap, text, sound) UI.Fit(cap.title, W - 24, 17, UI.DISPLAY) end
	bd.cap, bd.over = cap, over

	---------------- Planen
	local function me() local r = ns.round return r and r.S and r.S.pos and r.S.pos[r.me], r end
	local function can() return V:Ready() and ns.RoundCanPlan() end
	local function code() local v = 0 for k = 1, 2 do local a = acts[k] v = v * 10 + (not a and 0 or a[1] == HOLD and K.HOLD or a[1] == WALK and a[2] or a[2] + 4) end return v end
	local STEP = function(d) return ({ -wide, 1, wide, -1 })[d] end
	-- wo ich nach k Schritten stehe, wenn mich keiner stört. Zweiter Wert: in der Lava
	local function stand(k, r)
		local c = r.S.pos[r.me]
		for q = 1, k do local a = acts[q] if a and a[1] == WALK and r.S.floor[c] then c = c + STEP(a[2]) end end
		return c, not r.S.floor[c]
	end
	bd.Code = code
	-- Einen Schritt anhängen. Verboten ist nur zweimal Festhalten hintereinander.
	function bd:Add(kind, d)
		local _, r = me()
		if not can() then return end
		if #acts >= 2 then cap:Say("Tippe auf 1 oder 2 zum Ändern") return end
		local _, burnt = stand(#acts, r)
		if burnt then cap:Say("Da liegst du schon in der Lava") return end
		acts[#acts + 1] = { kind, d }
		if not r.S:Legal(r.me, code()) then
			acts[#acts] = nil
			cap:Say("Nicht zweimal hintereinander festhalten")
			return
		end
		tool = nil
		ns.Sound("place") self:Plan()
		return true
	end
	function bd:Tool(t)
		if not can() then return end
		if t == HOLD then self:Add(HOLD) return end
		ns.Sound("tap")
		tool = tool ~= t and t or nil
		self:Plan()
	end
	-- Schritt in Richtung d: steht dort jetzt jemand, schubsen, sonst laufen. Der gewählte Knopf geht vor.
	local function go(d)
		local _, r = me()
		local c = stand(#acts, r) + STEP(d)
		local there
		for i, p in pairs(r.S.pos) do if p == c and i ~= r.me then there = true end end
		return bd:Add(tool or there and SHOVE or WALK, d)
	end
	local function toward(dx, dy) if math.abs(dx) > math.abs(dy) then return dx > 0 and 2 or 4 end return dy > 0 and 1 or 3 end
	function bd:Plan() -- zeigt Pfeile, Geist und Knöpfe
		local pos, r = me()
		local on = r and r.state == "play" and pos and nr == r.S.nr and r.S.stage == "plan"
		for k, b in ipairs(marks) do
			local a = on and acts[k]
			b:SetShown(a and true or false)
			if a then
				local x, y = place((stand(k - 1, r)))
				local _, bad = stand(k, r)
				local c = bad and a[1] == WALK and RED or a[1] == HOLD and SUN or a[1] == SHOVE and ORANGE or BLUE
				local d = a[2]
				local z = cw * 0.66
				b:SetSize(z, z) b.pic:SetSize(z, z) b.glow:SetSize(z * 2, z * 2)
				b.pic:SetTexture(ns.PATH .. "Textures\\" .. (d and "gr_pfeil" or "gr_schild")) b.pic:SetRotation(d and TURN[d] or 0)
				b.pic:SetVertexColor(c[1], c[2], c[3], 1) b.glow:SetVertexColor(c[1], c[2], c[3], 0.6)
				-- das Schild sitzt klein in der Ecke, sonst verdeckt es die Figur, die man gerade ziehen will
				if not d then z = cw * 0.46 b:SetSize(z, z) b.pic:SetSize(z, z) b.glow:SetSize(z * 2, z * 2) end
				b:SetPoint("CENTER", pit, "CENTER", x + (d and DX[d] * cw * 0.52 or (k == 1 and -1 or 1) * cw * 0.42), y + (d and DY[d] * cw * 0.52 or cw * 0.42))
				b.dot:SetPoint("CENTER", d and -DX[d] * z * 0.42 or 0, d and -DY[d] * z * 0.42 or -z * 0.3)
			end
		end
		local c = on and stand(#acts, r)
		ghost:SetShown(on and c ~= pos or false)
		if on and c ~= pos then
			dress(ghost, r, r.me) ghost.glow:Hide()
			local x, y = place(c) put(ghost, x, y, 1, 0.45)
		end
		local free = can()
		bar:SetShown(free) info:SetShown(not free)
		for k, b in pairs(self.tools) do b.lit:SetShown(tool == k) b:Enable2(#acts < 2 and (k ~= HOLD or r ~= nil and r.S.pos and not (acts[1] and acts[1][1] == HOLD or not acts[1] and r.S.grip[r.me]))) end
		self:Info(r)
	end
	-- nur was schon gezeigt wurde, sonst verrät die Zeile das Ergebnis vor dem Zug
	function bd:Info(r)
		local v = r and (self.seen or r.S)
		if v and v.score then
			local s = v.score[r.me] or 0
			info.t:SetText(v.live[r.me] and "Du: " .. s .. " rausgeschubst" or "Du bist raus, sieh den anderen zu. Rausgeschubst: " .. s) UI.Fit(info.t, W - 50, 13)
		end
	end
	pit:SetScript("OnMouseDown", function(_, key)
		if key and key ~= "LeftButton" or not can() then return end
		local _, r = me()
		local x, y = mouse(pit)
		local c = at(x, y)
		if not c then return end
		local here = stand(#acts, r)
		local a, b = K.ArenaXY(r.S, here)
		local p, q = K.ArenaXY(r.S, c)
		local near = math.abs(a - p) + math.abs(b - q) == 1
		if c ~= here and c == r.S.pos[r.me] and #acts > 0 and not (tool and near and #acts < 2) then for k = 2, 1, -1 do acts[k] = nil end here = c bd:Plan() end -- von vorn
		if c == here then
			if #acts < 2 then grab = { x = x, y = y } end
			return
		end
		if near then go(toward(p - a, b - q)) end
	end)
	local function let()
		if not grab then return end
		local g = grab grab = nil aim:Hide()
		if not can() then return end
		local x, y = mouse(pit)
		local dx, dy = x - g.x, y - g.y
		if math.max(math.abs(dx), math.abs(dy)) < cw * 0.4 then if not tool then bd:Add(HOLD) end else go(toward(dx, dy)) end
	end
	pit:SetScript("OnMouseUp", let)
	pit:SetScript("OnHide", function() grab = nil aim:Hide() end) -- Handy zu beim Ziehen: nichts planen
	function bd:Main(r)
		if not can() then return end
		return #acts == 0 and "Stehen bleiben" or "Fertig", true, function()
			if not can() then return end
			if ns.RoundPlan(code()) then tool = nil ns.Sound("gem") bd:Plan() end
		end
	end

	---------------- Stand zeigen
	local function ground(s)
		hot = {}
		for c, t in pairs(tile) do
			local on = s.floor and s.floor[c]
			t:SetShown(on and true or false) stone(t, 1, 1)
			local h = on and s.crack and s.crack[c]
			t.crack:SetAlpha(h and 1 or 0) t.warm:SetAlpha(h and 0.5 or 0)
			if h then hot[#hot + 1] = t end
		end
	end
	local function people(r, s)
		for i, m in ipairs(bd.men) do
			local c = s.pos and r.seats[i] and s.pos[i]
			m:SetShown(c and true or false)
			if c then dress(m, r, i) local x, y = place(c) m.left = x > 0 pose(m, 0, m.row) put(m, x, y) end
		end
	end
	local function field(r)
		n = #r.seats
		local s = r.S
		size, wide = s.size or (n <= 5 and 5 or n <= 10 and 6 or 7), s.wide or (n <= 5 and 7 or n <= 10 and 8 or 9)
		cw = (PIT - 14) / size
		tile = {}
		for _, t in ipairs(bd.tiles) do t:Hide() end
		for y = 1, size do for x = 1, size do
			local t, c = bd.tiles[(y - 1) * size + x], y * wide + x + 1
			t.x, t.y = place(c) t:SetSize(cw + 1, cw + 1) t.warm:SetSize(cw * 1.3, cw * 1.3) tile[c] = t stone(t, 1, 1) t.crack:SetAlpha(0) t.warm:SetAlpha(0) t:Show()
		end end
	end
	local function halt() for _, k in ipairs({ "arena1", "arena2", "arena3" }) do UI.Stop(k) end end
	function bd:Reset(r)
		run, stale, nr, acts, tool, grab = run + 1, false, 0, {}, nil, nil
		halt() aim:Hide()
		self.seen = nil layout(r) field(r) hot = {}
		for _, m in ipairs(self.men) do m:Hide() end
		self:Plan() cap:Say("")
	end
	function bd:Strip(r, s)
		self.seen = s self:Info(r)
		for i, a in ipairs(heads) do
			if r.seats[i] then
				a:SetAlpha(s.live[i] and 1 or 0.25) a:Halo(s.phase == "over" and lit(s, i))
				a.ok:SetShown(s.phase == "play" and s.live[i] and (s.stage ~= "plan" or not s.due[i]) and s.stage ~= nil or false)
			end
		end
	end
	function bd:Idle(r)
		local new = stale
		if stale then stale = false field(r) ground(r.S) people(r, r.S) end
		if r.S.phase ~= "play" then return end
		for i, m in ipairs(self.men) do if m:IsShown() and not r.S.pos[i] then m:Hide() end end -- gegangen
		if cap.at and GetTime() - cap.at > 2 then cap:Say("") end
		if nr ~= r.S.nr then nr, acts, tool, grab = r.S.nr, {}, nil, nil cap:Say("") self:Plan() end
		if new or bar:IsShown() ~= can() then self:Plan() end
	end
	function bd:Line(r)
		local S = r.S
		if cap.at then return "" end -- der Hinweis steht an derselben Stelle
		if ns.RoundCanPlan() then
			if r.bots then return "Plane zwei Schritte" end
			return "Plane zwei Schritte: noch " .. math.max(0, math.min(S:PlanTime(), math.ceil(S:PlanLeft(GetTime())))) .. " s"
		end
		if S.stage ~= "plan" then return "Alle decken auf ..." end
		return H.missing(r, "%s noch planen", r.me)
	end

	---------------- Ein Zug: Schubser, Läufer, Stürze, dann versinken die Platten
	local function tell(r, e, x)
		local f = x.fell
		if #f == 0 then
			for i, j in pairs(x.hit) do if x.act[j] == K.HOLD and (i == r.me or j == r.me) then cap:Say(i == r.me and "Abgeprallt! " .. ns.Short(r.seats[j].name) .. " hält sich fest" or ns.Short(r.seats[i].name) .. " prallt an dir ab", "place") return end end
			return
		end
		local mine = false for _, i in ipairs(f) do mine = mine or i == r.me end
		local text = #f > 1 and H.out(r, f):gsub("raus(!?)$", "in der Lava%1") or says(r, f[1], "fällst in die Lava!", "fällt in die Lava!")
		if #f == 1 then
			for _, b in ipairs(x.by[f[1]] or {}) do
				if b ~= f[1] and x.hit[b] and x.hit[b] ~= f[1] then text = "Domino! " .. text break
				elseif b == r.me then text = "Du schubst " .. ns.Short(r.seats[f[1]].name) .. " in die Lava!" break end
			end
		end
		cap:Say(text, mine and "lose" or "draw")
	end
	local function splash(m) bits:Burst(m.x, m.y, 14, FX.splash) bits:Burst(m.x, m.y, 2, FX.fume) end
	-- fallen: drehen, kleiner werden, weg
	local function sinkmen(l, p)
		for _, i in ipairs(l) do
			local m = bd.men[i]
			m.tag:Hide() m.glow:Hide() m.ring:SetAlpha(1 - p) pose(m, math.min(7, math.floor(p * 8)), 7)
			local x, y = m.x, m.y
			put(m, x, y, 1 - 0.55 * p, math.min(1, (1 - p) * 1.6)) m.pic:SetRotation(p * 2.5)
		end
	end
	local function clear(l) for _, i in ipairs(l) do local m = bd.men[i] m:Hide() m.pic:SetRotation(0) m.ring:SetAlpha(1) end end
	local function walk(r, e, id, k, done)
		local x = e.steps[k]
		if not x then done() return end
		local from = k == 1 and e.start or e.steps[k - 1].to
		local pushed, busy = {}, false
		for i, j in pairs(x.hit) do pushed[x.act[j] == K.HOLD and i or j] = true end
		for i, a in pairs(x.act) do
			local m = bd.men[i]
			local d = a >= 1 and a <= 4 and a or a >= 5 and a <= 8 and a - 4
			if d and d % 2 == 0 then m.left = d == 4 end
			m.guard:SetAlpha(a == K.HOLD and 1 or 0)
			busy = busy or a ~= 0
		end
		local hitdone = false
		UI.Tween("arena1", busy and MOVE + 0.25 or 0.15, 0, 1, function(q)
			if id ~= run then return end
			local t = q * (MOVE + 0.25)
			local u = math.max(0, math.min(1, (t - 0.15) / MOVE)) -- 0.15 s holt der Schubser aus
			local soft = 1 - (1 - u) * (1 - u)
			if t >= 0.15 and not hitdone then
				hitdone = true
				local any
				for i, j in pairs(x.hit) do
					any = true
					local ax, ay = place(from[i]) local bx, by = place(from[j])
					bits:Burst((ax + bx) / 2, (ay + by) / 2, 9, FX.star) bits:Burst(bx, by, 3, FX.dust)
				end
				if any and show() then ns.Sound("clack") end
			end
			for i, c in pairs(x.to) do
				local m, a = bd.men[i], x.act[i]
				local ax, ay = place(from[i]) local bx, by = place(c)
				local px, py = ax + (bx - ax) * soft, ay + (by - ay) * soft
				local d = a >= 1 and a <= 8 and (a - 1) % 4 + 1
				if d and c == from[i] then -- Ausfallschritt oder angestoßen
					local s = math.sin(math.min(1, t / 0.4) * math.pi) * cw * (a > 4 and 0.32 or 0.16)
					px, py = px + DX[d] * s, py + DY[d] * s
				end
				if a >= 1 and a <= 4 and c ~= from[i] and not pushed[i] and u < 1 then pose(m, math.floor(t * 14) % 8, m.row) else pose(m, a > 4 and a < 9 and t < 0.4 and 2 or 0, m.row) end
				put(m, px, py) m.pic:SetRotation(c ~= from[i] and pushed[i] and math.sin(u * math.pi) * 0.35 or 0)
			end
		end, "linear", function()
			if id ~= run then return end
			for _, m in ipairs(bd.men) do m.guard:SetAlpha(0) end
			tell(r, e, x)
			local function nxt() if id ~= run then return end clear(x.fell) C_Timer.After(REST, function() if id == run then walk(r, e, id, k + 1, done) end end) end
			if #x.fell == 0 then nxt() return end
			if show() then ns.Sound("fall") if ns.db.opts.fx then UI.Shake() end end
			for _, i in ipairs(x.fell) do splash(bd.men[i]) end
			UI.Tween("arena2", FALL, 0, 1, function(p) if id == run then sinkmen(x.fell, p) end end, "linear", nxt)
		end)
	end
	function bd:Play(r, e, done)
		local id = run
		if e.k == "ready" then return 0
		elseif e.k == "arena" then
			field(r) ground(e.snap) people(r, e.snap)
			cap:Say("Schubs sie in die Lava!", "place")
			UI.Tween("arena3", 0.4, 0.2, 1, function(k) if id == run then for i, m in ipairs(self.men) do if m:IsShown() then local x, y = place(e.snap.pos[i]) put(m, x, y, k) end end end end, "back")
			return 1.1
		elseif e.k == "turn" then
			acts, tool, grab = {}, nil, nil
			self:Plan() cap:Say("") aim:Hide()
			for _, a in ipairs(heads) do a.ok:Hide() end
			for i, m in ipairs(self.men) do if not e.start[i] then m:Hide() end end
			for i, c in pairs(e.start) do dress(self.men[i], r, i) local x, y = place(c) put(self.men[i], x, y) self.men[i]:Show() end
			walk(r, e, id, 1, function()
				local function fin() if id == run then ground(e.snap) people(r, e.snap) self:Plan() done() end end
				if #e.sunk == 0 then fin() return end
				if show() then ns.Sound("fall") end
				for _, c in ipairs(e.sunk) do local x, y = place(c) bits:Burst(x, y, 6, FX.splash) bits:Burst(x, y, 1, FX.fume) end
				if #e.drown > 0 then
					tell(r, e, { fell = e.drown, hit = {}, by = {}, act = {} })
					for _, i in ipairs(e.drown) do splash(self.men[i]) end
				end
				UI.Tween("arena3", SINK, 0, 1, function(p)
					if id ~= run then return end
					for _, c in ipairs(e.sunk) do stone(tile[c], 1 - 0.5 * p, 1 - p, math.sin(p * 40) * 2 * (1 - p)) end
					sinkmen(e.drown, p)
				end, "linear", function() if id == run then clear(e.drown) if #e.drown > 0 then C_Timer.After(0.7, fin) else fin() end end end)
			end)
			return
		end
		return 0
	end
	function bd:Win(_, i) heads[i]:Halo(true) self.men[i].cheer = true end
	function bd:Stop()
		run, stale, grab = run + 1, true, nil
		halt() bits:Clear() aim:Hide()
		for _, m in ipairs(self.men) do m.cheer = nil m:Hide() m.pic:SetRotation(0) m.ring:SetAlpha(1) end
		for _, b in ipairs(marks) do b:Hide() end
		ghost:Hide()
	end
	function bd:Hand() return pit end
	function bd:Held() return grab ~= nil end
	function bd.Wiggle(dt)
		time = time + (dt or 0)
		local x, y = 0.2 + 0.19 * math.sin(time * 0.13), 0.2 + 0.19 * math.cos(time * 0.1)
		lava:SetTexCoord(x, x + 0.58, y, y + 0.58)
		x, y = 0.2 + 0.19 * math.sin(time * 0.13 + 0.25), 0.2 + 0.19 * math.cos(time * 0.1 + 0.2)
		flow:SetTexCoord(x, x + 0.58, y, y + 0.58) flow:SetAlpha(0.35 + 0.3 * math.sin(time * 1.9)) heat:SetAlpha(0.14 + 0.1 * math.sin(time * 1.3))
		if math.random() < (dt or 0) * 9 then bits:Burst(0, 0, 1, FX.ember) end
		local a = 0.65 + 0.35 * math.sin(time * 4)
		for _, t in ipairs(hot) do t.crack:SetAlpha(a) t.warm:SetAlpha(a * 0.55) end
		for _, m in ipairs(bd.men) do if m.cheer then pose(m, math.floor(time * 10 + m.beat) % 8, 6) end end
		if grab then
			local mx, my = mouse(pit)
			local dx, dy = mx - grab.x, my - grab.y
			local far = math.max(math.abs(dx), math.abs(dy)) >= cw * 0.4
			local _, r = me()
			if not can() then grab = nil aim:Hide() return end
			aim:SetShown(far)
			if far then
				local d = toward(dx, dy)
				local px, py = place((stand(#acts, r)))
				aim:SetPoint("CENTER", px + DX[d] * cw * 0.55, py + DY[d] * cw * 0.55) aim:SetRotation(TURN[d]) aim:SetVertexColor(1, 1, 1, 0.85)
			end
			if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then let() end -- außerhalb losgelassen
		end
	end
	return bd
end
