-- Stammtisch – UI_Spur: Tisch der Drachenspur. Aufbau wie in UI_Arena.lua.
-- Planen: vom eigenen Drachen aus mit der Maus ziehen, der Weg folgt ihr bis zu drei Felder, zurück löscht. Oder mit den vier Knöpfen.
-- Nichts wird von selbst gewählt, erst „Fertig" schickt den Plan ab.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local V = UI.RoundView
local K = ns.RoundRules
local H = V.help
local nameOf, says, show, mouse, lit = H.nameOf, H.says, H.show, H.mouse, H.lit
local FX = UI.FX
local BLUE, RED, SUN = { 0.35, 0.8, 1 }, { 1, 0.22, 0.18 }, UI.hex("ffd65c")
local PIT = 264
local TURN = { math.pi / 2, 0, -math.pi / 2, math.pi } -- Drache und Pfeil zeigen im Bild nach rechts
local DX, DY = { 0, 1, 0, -1 }, { 1, 0, -1, 0 } -- auf dem Bildschirm zählt y nach oben
local STEP, REST, BURN = 0.42, 0.4, 0.6 -- Sekunden: ein Feld, Pause nach einem Absturz, Rand verbrennt
-- Die Kurve im Bild verbindet links und unten. So weit muss sie gedreht werden: [von]*10+[nach], von und nach sind Seiten der Zelle
local BEND = { [43] = 0, [34] = 0, [32] = math.pi / 2, [23] = math.pi / 2, [21] = math.pi, [12] = math.pi, [14] = -math.pi / 2, [41] = -math.pi / 2 }

function V.big.spur(tab)
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -70)
	local heads, layout = H.heads(bd)
	bd.big, bd.main, bd.slow, bd.heads, bd.men = true, true, 12, heads, {}
	local run, stale, time = 0, false, 0
	local size, wide, cw, n = 11, 13, 24, 2
	local way = {} -- Wege, wie sie gerade zu sehen sind
	local acts, armed, nr, grab = {}, false, 0, nil -- mein Plan: { { Kurve, springt }, ... }
	H.ticks(heads)
	local pit = UI.Frame(bd, PIT, PIT) pit:SetPoint("TOP", 0, -62) pit.ground = "dark" pit:EnableMouse(true)
	bd.pit = pit
	UI.Tex(pit, "gr_asche", "BACKGROUND", 0):SetAllPoints()
	local grid = {}
	for k = 1, 36 do grid[k] = UI.Tex(pit, nil, "BACKGROUND", 1, 1, 1, 1, 0.07) end
	local haze = UI.Tex(pit, "glow", "BACKGROUND", 2, 0.35, 0.3, 0.9, 0.16) haze:SetBlendMode("ADD") haze:SetSize(330, 330) haze:SetPoint("CENTER")
	local L0 = pit:GetFrameLevel()
	local rim = UI.Frame(pit, 286, 286) rim:SetPoint("CENTER") rim:SetFrameLevel(L0 + 20) rim:EnableMouse(false)
	UI.Tex(rim, "gr_grube", "ARTWORK"):SetAllPoints()
	local floor = UI.Frame(pit, PIT, PIT) floor:SetPoint("CENTER") floor:SetFrameLevel(L0 + 1) floor:EnableMouse(false)
	local bits = UI.Flying(pit, L0 + 14)

	local function place(c) local x, y = K.ArenaXY({ wide = wide }, c) return (x - (size + 1) / 2) * cw, ((size + 1) / 2 - y) * cw end
	bd.At = place

	---------------- Feuer: je Zelle Schein in der Farbe des Drachen, heller Kern, oder Glut am Rand
	local cells = {}
	local function cell(c)
		local t = cells[c]
		if t then return t end
		t = { glow = UI.Tex(floor, "gr_spurg", "ARTWORK", 0), core = UI.Tex(floor, "gr_kerng", "ARTWORK", 1), coal = UI.Tex(floor, "gr_glutfeld", "BORDER", 0) }
		t.glow:SetBlendMode("ADD") t.core:SetBlendMode("ADD") t.beat = c * 0.73
		cells[c] = t
		return t
	end
	local function dark(t) t.glow:Hide() t.core:Hide() t.coal:Hide() t.on = nil end
	-- way: Blick hinein mal zehn plus Blick hinaus, 0: noch keiner
	local function burn(r, c, i, way)
		local t = cell(c)
		local x, y = place(c)
		if i == 0 then
			t.coal:SetSize(cw + 2, cw + 2) t.coal:SetPoint("CENTER", floor, "CENTER", x, y) t.coal:SetAlpha(0.95) t.coal:Show()
			t.on = "coal"
			return
		end
		local a, b = math.floor(way / 10), way % 10
		if b == 0 then b = a end
		local bent = a ~= b
		local rot = bent and BEND[((a + 1) % 4 + 1) * 10 + b] or a % 2 == 1 and math.pi / 2 or 0
		local p, q, z = 1, 1, 1
		if i == r.me then p, q, z = SUN[1], SUN[2], SUN[3] else p, q, z = UI.ClassColor(r.seats[i].class) end
		t.glow:SetTexture(ns.PATH .. "Textures\\" .. (bent and "gr_spurk" or "gr_spurg")) t.core:SetTexture(ns.PATH .. "Textures\\" .. (bent and "gr_kernk" or "gr_kerng"))
		t.glow:SetVertexColor(p, q, z, 1) t.glow:SetRotation(rot) t.core:SetRotation(rot)
		for _, k in ipairs({ t.glow, t.core }) do k:SetSize(cw + 0.5, cw + 0.5) k:SetPoint("CENTER", floor, "CENTER", x, y) k:SetAlpha(k == t.core and 0.5 or 1) k:Show() end
		t.on = "fire"
	end
	bd.cells = cells
	local warm = {} -- Felder des Rings, der nach diesem Zug abbrennt
	local function glowing(s)
		for _, t in ipairs(warm) do if t.on ~= "coal" then t.coal:Hide() end end
		warm = {}
		if s.phase ~= "play" or not s.warn then return end
		for y = 1, size do for x = 1, size do
			if math.min(x, y, size + 1 - x, size + 1 - y) == s.warn then
				local c = y * wide + x + 1
				local t = cell(c)
				if t.on ~= "coal" then local a, b = place(c) t.coal:SetSize(cw + 2, cw + 2) t.coal:SetPoint("CENTER", floor, "CENTER", a, b) t.coal:SetAlpha(0.3) t.coal:Show() warm[#warm + 1] = t end
			end
		end end
	end
	local function ground(r, fire, way) for _, t in pairs(cells) do dark(t) end for c, i in pairs(fire or {}) do burn(r, c, i, way[c] or 20) end end

	---------------- Drachen
	local function wing(m, k) m.pic:SetTexCoord(k / 4, (k + 1) / 4, 0, 1) end
	for i = 1, 20 do
		local m = UI.Frame(pit, 40, 40) m:EnableMouse(false) m:Hide() m:SetFrameLevel(L0 + 5 + (i % 3))
		m.glow = UI.Tex(m, "glow", "BACKGROUND", 0) m.glow:SetBlendMode("ADD") m.glow:SetPoint("CENTER")
		m.shade = UI.Tex(m, "gr_drache", "BACKGROUND", 1, 0, 0, 0, 0.45) m.shade:SetTexCoord(0, 0.25, 0, 1)
		m.pic = UI.Tex(m, "gr_drache", "ARTWORK", 0) m.pic:SetAllPoints() wing(m, 0)
		m.tag = UI.Frame(m, 30, 12) m.tag:EnableMouse(false) m.tag:SetFrameLevel(L0 + 12)
		UI.Slice(m.tag, 5, C.black, 0.68)
		m.tag.t = UI.Text(m.tag, 9, "", C.white) m.tag.t:SetPoint("CENTER")
		m.beat = i * 0.9
		bd.men[i] = m
	end
	-- high: wie weit er im Sprung über dem Boden ist, 0 bis 1
	local function put(m, x, y, rot, k, a, high)
		k, high = (k or 1) * (1 + 0.35 * (high or 0)), high or 0
		m.x, m.y, m.rot = x, y, rot
		-- das Schild bleibt im Feld
		local edge = PIT / 2 - m.tag:GetWidth() / 2 - 2
		m.tag:SetPoint("BOTTOM", m, "TOP", (math.max(-edge, math.min(edge, x)) - x) / k, m.tag.up or 0)
		m:SetScale(k) m:SetPoint("CENTER", pit, "CENTER", x / k, (y + high * cw * 0.35) / k) m:SetAlpha(a or 1)
		m.pic:SetRotation(rot) m.shade:SetRotation(rot) m.shade:SetPoint("CENTER", m, "CENTER", 2 + high * 5, -3 - high * 12)
	end
	local function dress(m, r, i)
		local z = cw * (n > 8 and 2.05 or 1.75)
		local a, b, c = UI.ClassColor(r.seats[i].class)
		if i == r.me then a, b, c = SUN[1], SUN[2], SUN[3] end
		m:SetSize(z, z) m.shade:SetSize(z, z) m.pic:SetVertexColor(0.18 + a * 0.82, 0.18 + b * 0.82, 0.18 + c * 0.82, 1)
		m.glow:SetSize(z * 1.7, z * 1.7) m.glow:SetVertexColor(a, b, c, i == r.me and 0.9 or 0.45) m.glow:Show()
		m.tag.t:SetText(nameOf(r, i)) UI.Fit(m.tag.t, 44, 9, nil, 7)
		local g = i == r.me and SUN or C.white m.tag.t:SetTextColor(g[1], g[2], g[3], 1)
		m.tag:SetWidth(math.min(52, m.tag.t:GetStringWidth() + 8)) m.tag.up = -z * 0.16 m.tag:SetShown(n <= 8 or i == r.me)
	end

	---------------- Plan
	local marks = {}
	local top = UI.Frame(pit, PIT, PIT) top:SetPoint("CENTER") top:SetFrameLevel(L0 + 10) top:EnableMouse(false)
	for k = 1, 3 do
		local b = { glow = UI.Tex(top, "glow", "ARTWORK", 0), pic = UI.Tex(top, "gr_pfeil", "ARTWORK", 1), cross = UI.Tex(top, "i_close", "ARTWORK", 2, 1, 0.3, 0.25, 1) }
		b.glow:SetBlendMode("ADD")
		function b:Show(on) for _, t in pairs(self) do if type(t) == "table" then t:SetShown(on) end end self.on = on end
		b:Show(false) marks[k] = b
	end
	bd.marks = marks
	local bar = UI.Frame(bd, W - 32, 34) bar:SetPoint("TOP", 0, -334)
	local w4 = (W - 32 - 18) / 4
	bd.tools = {}
	for k, d in ipairs({ { "left", "Links", 1 }, { "ahead", "Gerade", 0 }, { "right", "Rechts", 2 }, { "hop", "Sprung" } }) do
		local b = UI.Button(bar, w4, 34, d[2], "glass", nil, function() bd:Tool(d[1], d[3]) end, 12.5)
		b:SetPoint("LEFT", (k - 1) * (w4 + 6), 0)
		b.lit = UI.Tex(b, "glow", "BACKGROUND", -1, SUN[1], SUN[2], SUN[3], 0.9) b.lit:SetBlendMode("ADD") b.lit:SetSize(w4 + 34, 74) b.lit:SetPoint("CENTER") b.lit:Hide()
		bd.tools[d[1]] = b
	end
	local info = UI.Panel(bd, W - 32, 34, 12) info:SetPoint("TOP", 0, -334) info:Hide()
	info.t = UI.Text(info, 13, "", C.white) info.t:SetPoint("CENTER")
	bd.info = info.t
	local over = UI.Frame(bd, PIT, 40) over:SetPoint("TOP", 0, 39) over:SetFrameLevel(L0 + 30)
	local cap = H.caption(over, "rundespur")
	bd.cap, bd.over = cap, over

	local function me() local r = ns.round return r and r.S and r.S.pos and r.S.pos[r.me], r end
	local function can() return V:Ready() and ns.RoundCanPlan() end
	local function code()
		local v, hop = 0, 0
		for k = 1, 3 do local a = acts[k] v = v * 3 + (a and a[1] or 0) if a and a[2] then hop = k end end
		return hop * 27 + v
	end
	bd.Code = code
	-- Mein Weg, wenn mich keiner stört: { { Zelle, Blick, Feuer }, ... }
	local function path(r)
		local s, l, mine = r.S, {}, {}
		local c, d = s.pos[r.me], s.head[r.me]
		for k, a in ipairs(acts) do
			d = K.SpurVeer(d, a[1])
			local x, y = K.ArenaXY(s, c)
			local far = a[2] and 2 or 1
			local q = K.SpurAhead(s, c, d, far)
			l[k] = { c = q, d = d, bad = not q or s.fire[q] ~= nil or mine[q] ~= nil, x = (x - (size + 1) / 2) * cw + DX[d] * cw * far, y = ((size + 1) / 2 - y) * cw + DY[d] * cw * far }
			if l[k].bad then break end
			mine[q] = true c = q
		end
		return l, c, d
	end
	local function jumped() for _, a in ipairs(acts) do if a[2] then return true end end return false end
	function bd:Add(turn)
		local _, r = me()
		if not can() then return end
		if #acts >= 3 then cap:Say("Tippe auf deinen Drachen, um neu zu planen") return end
		local l = path(r)
		if l[#l] and l[#l].bad then cap:Say("Da endet dein Flug schon") return end
		acts[#acts + 1] = { turn, armed or nil }
		armed = false
		ns.Sound("place") self:Plan()
		return true
	end
	function bd:Tool(t, turn)
		if not can() then return end
		if t ~= "hop" then self:Add(turn) return end
		local _, r = me()
		if not r.S.hop[r.me] or jumped() then cap:Say("Springen geht nur einmal je Runde") return end
		if #acts >= 3 then cap:Say("Tippe auf deinen Drachen, um neu zu planen") return end
		ns.Sound("tap") armed = not armed self:Plan()
	end
	function bd:Plan()
		local pos, r = me()
		local on = r and r.state == "play" and pos and nr == r.S.nr and r.S.stage == "plan"
		local l = on and path(r) or {}
		for k, b in ipairs(marks) do
			local p, a = l[k], acts[k]
			b:Show(p ~= nil)
			if p then
				local c = p.bad and RED or a[2] and SUN or BLUE
				local z = math.max(cw * 0.95, 15)
				b.pic:SetSize(z, z) b.glow:SetSize(z * 2.1, z * 2.1) b.cross:SetSize(z * 0.8, z * 0.8)
				b.pic:SetRotation(TURN[p.d]) b.pic:SetVertexColor(c[1], c[2], c[3], 1) b.glow:SetVertexColor(c[1], c[2], c[3], 0.8)
				local m = PIT / 2 - 5
				for _, t in pairs({ b.pic, b.glow, b.cross }) do t:SetPoint("CENTER", top, "CENTER", math.max(-m, math.min(m, p.x)), math.max(-m, math.min(m, p.y))) end
				b.pic:SetShown(not p.bad) b.cross:SetShown(p.bad)
			end
		end
		local free = can()
		bar:SetShown(free) info:SetShown(not free)
		local more = #acts < 3 and not (l[#l] and l[#l].bad)
		for k, b in pairs(self.tools) do b.lit:SetShown(k == "hop" and armed) b:Enable2(more and (k ~= "hop" or r ~= nil and r.S.hop and r.S.hop[r.me] and not jumped()) or false) end
		self:Info(r)
	end
	-- nur was schon gezeigt wurde, sonst verrät die Zeile das Ergebnis vor dem Zug
	function bd:Info(r)
		local v = r and (self.seen or r.S)
		if v and v.score then
			local s = v.score[r.me] or 0
			info.t:SetText(not v.live[r.me] and "Du bist raus, sieh den anderen zu. Abgedrängt: " .. s or v.hop[r.me] and "Abgedrängt: " .. s .. ", Sprung noch da" or "Abgedrängt: " .. s) UI.Fit(info.t, W - 50, 13)
		end
	end
	-- Der Weg läuft der Maus nach, Feld für Feld
	local function chase()
		for _ = 1, 4 do
			local pos, r = me()
			if not pos or not can() then grab = nil return end
			local x, y = mouse(pit)
			local l, c, d = path(r)
			if l[#l] and l[#l].bad then -- am Feuer geht es nur zurück
				local p = l[#l]
				local a, b = place(c)
				if (x - a) ^ 2 + (y - b) ^ 2 < (x - p.x) ^ 2 + (y - p.y) ^ 2 then acts[#acts] = nil bd:Plan() end
				return
			end
			local a, b = place(c)
			local dx, dy = x - a, y - b
			local far = math.max(math.abs(dx), math.abs(dy)) / cw
			local w = math.abs(dx) > math.abs(dy) and (dx > 0 and 2 or 4) or dy > 0 and 1 or 3
			if far < (armed and 1.4 or 0.7) then return end
			if (w + 1) % 4 + 1 == d then
				if #acts == 0 then return end
				acts[#acts] = nil ns.Sound("tap") bd:Plan()
			else
				if #acts >= 3 then return end
				if not bd:Add(w == d and 0 or w == d % 4 + 1 and 2 or 1) then return end
			end
		end
	end
	pit:SetScript("OnMouseDown", function(_, key)
		if key and key ~= "LeftButton" or not can() then return end
		local pos = me()
		local x, y = mouse(pit)
		local a, b = place(pos)
		if math.max(math.abs(x - a), math.abs(y - b)) < math.max(cw * 0.8, 12) or #acts >= 3 then acts, armed = {}, armed and #acts < 3 bd:Plan() end -- von vorn
		grab = true
		chase()
	end)
	pit:SetScript("OnMouseUp", function() grab = nil end)
	pit:SetScript("OnHide", function() grab = nil end)
	function bd:Main()
		if not can() then return end
		return #acts == 0 and "Geradeaus fliegen" or "Fertig", true, function()
			if not can() then return end
			if ns.RoundPlan(code()) then armed, grab = false, nil ns.Sound("gem") bd:Plan() end
		end
	end

	---------------- Stand zeigen
	local function people(r, s)
		for i, m in ipairs(bd.men) do
			local c = s.pos and r.seats[i] and s.pos[i]
			m:SetShown(c and true or false)
			if c then dress(m, r, i) local x, y = place(c) put(m, x, y, TURN[s.head[i]]) end
		end
	end
	local function field(r)
		n = #r.seats
		size = r.S.size or 11
		wide = size + 2
		cw = (PIT - 6) / size
		for _, t in pairs(cells) do dark(t) end
		for k, t in ipairs(grid) do
			local up = k <= 18
			local q = up and k or k - 18
			t:SetShown(q < size)
			if q < size then
				local p = (q - size / 2) * cw
				t:SetSize(up and 1 or PIT - 6, up and PIT - 6 or 1) t:SetPoint("CENTER", pit, "CENTER", up and p or 0, up and 0 or p)
			end
		end
	end
	local function halt() for _, k in ipairs({ "spur1", "spur2", "spur3" }) do UI.Stop(k) end end
	function bd:Reset(r)
		run, stale, nr, acts, armed, grab = run + 1, false, 0, {}, false, nil
		halt() warm = {}
		self.seen = nil layout(r) field(r)
		for _, m in ipairs(self.men) do m:Hide() end
		self:Plan() cap:Say("")
	end
	function bd:Strip(r, s) self.seen = s self:Info(r) H.ticked(r, s, heads) end
	function bd:Idle(r)
		local new = stale
		if stale then stale = false way = K.Copy(r.S.way or {}) field(r) ground(r, r.S.fire, r.S.way) people(r, r.S) glowing(r.S) end
		if r.S.phase ~= "play" then return end
		for i, m in ipairs(self.men) do if m:IsShown() and not r.S.pos[i] then m:Hide() end end -- gegangen
		if cap.at and GetTime() - cap.at > 2 then cap:Say("") end
		if nr ~= r.S.nr then nr, acts, armed, grab = r.S.nr, {}, false, nil cap:Say("") self:Plan() end
		if new or bar:IsShown() ~= can() then self:Plan() end
	end
	function bd:Line(r)
		local S = r.S
		if cap.at then return "" end
		if ns.RoundCanPlan() then
			local text = S.warn and "Der Rand brennt gleich ab" or "Zeichne drei Felder"
			if r.bots then return text end
			return text .. ": noch " .. math.max(0, math.min(S:PlanTime(), math.ceil(S:PlanLeft(GetTime())))) .. " s"
		end
		if S.stage ~= "plan" then return "Alle decken auf ..." end
		return H.missing(r, "%s noch planen", r.me)
	end

	---------------- Ein Zug: drei Schritte, dann brennt der Rand
	local function tell(r, l, by)
		if #l == 0 then return end
		local mine = false for _, i in ipairs(l) do mine = mine or i == r.me end
		local text
		if #l == 1 then
			local i, k = l[1], by and by[l[1]] or 0
			if k == r.me and i ~= k then text = ns.Short(r.seats[i].name) .. " fliegt in deine Spur!"
			elseif k > 0 and k ~= i then text = says(r, i, "fliegst in die Spur von " .. ns.Short(r.seats[k].name), "fliegt in die Spur von " .. ns.Short(r.seats[k].name))
			elseif k == i then text = says(r, i, "fliegst in deine eigene Spur!", "fliegt in die eigene Spur!")
			else text = says(r, i, "verbrennst am Rand!", "verbrennt am Rand!") end
		elseif #l == 2 and by and by[l[1]] == -1 and by[l[2]] == -1 then
			local a, b = l[1], l[2] if b == r.me then a, b = b, a end
			text = a == r.me and "Du und " .. ns.Short(r.seats[b].name) .. " stoßt zusammen!" or ns.Short(r.seats[a].name) .. " und " .. ns.Short(r.seats[b].name) .. " stoßen zusammen!"
		else text = H.out(r, l) end
		cap:Say(text, mine and "lose" or "draw")
	end
	local function crash(l)
		if show() then ns.Sound("fall") if ns.db.opts.fx then UI.Shake() end end
		for _, i in ipairs(l) do local m = bd.men[i] bits:Burst(m.x, m.y, 16, FX.star) bits:Burst(m.x, m.y, 9, FX.splash) bits:Burst(m.x, m.y, 2, FX.fume) end
	end
	local function sink(l, p) for _, i in ipairs(l) do local m = bd.men[i] m.tag:Hide() m.glow:Hide() m:SetAlpha(math.max(0, 1 - p * 1.3)) m.pic:SetRotation((m.rot or 0) + p * 5) end end
	local function clear(l) for _, i in ipairs(l) do bd.men[i]:Hide() end end
	local function step(r, e, id, k, at, look, done)
		local x = e.steps[k]
		if not x then done() return end
		local from, to, rot, was = {}, {}, {}, {}
		for i, c in pairs(at) do
			from[i] = { place(c) }
			local d = x.head[i]
			local far = x.hop[i] and 2 or 1
			local t = x.to[i] and 1 or 0.62
			to[i] = { from[i][1] + DX[d] * cw * far * t, from[i][2] + DY[d] * cw * far * t }
			was[i] = TURN[look[i]]
			local q = TURN[d] - was[i]
			if q > math.pi + 0.1 then q = q - 2 * math.pi elseif q < -math.pi - 0.1 then q = q + 2 * math.pi end
			rot[i] = q
			-- was man verlässt, brennt gleich mit dem richtigen Bogen
			if way[c] then way[c] = way[c] - way[c] % 10 + d burn(r, c, i, way[c]) end
			if x.hop[i] and show() then ns.Sound("clack") end
		end
		UI.Tween("spur1", STEP, 0, 1, function(p)
			if id ~= run then return end
			for i in pairs(at) do
				local a, b, m = from[i], to[i], bd.men[i]
				local q = math.min(1, p * 2.2)
				put(m, a[1] + (b[1] - a[1]) * p, a[2] + (b[2] - a[2]) * p, was[i] + rot[i] * q, 1, 1, x.hop[i] and math.sin(p * math.pi) or 0)
			end
		end, "linear", function()
			if id ~= run then return end
			local nxt, head = {}, {}
			for i, c in pairs(x.to) do nxt[i], head[i], way[c] = c, x.head[i], x.head[i] * 10 burn(r, c, i, way[c]) end
			tell(r, x.fell, x.by)
			local function go() if id == run then clear(x.fell) step(r, e, id, k + 1, nxt, head, done) end end
			if #x.fell == 0 then go() return end
			crash(x.fell)
			UI.Tween("spur2", REST, 0, 1, function(p) if id == run then sink(x.fell, p) end end, "linear", go)
		end)
	end
	function bd:Play(r, e, done)
		local id = run
		if e.k == "ready" then return 0
		elseif e.k == "spur" then
			way = K.Copy(e.way)
			field(r) ground(r, e.fire, e.way) people(r, e.snap) glowing(e.snap)
			cap:Say("Schneid ihnen den Weg ab!", "place")
			UI.Tween("spur3", 0.4, 0.2, 1, function(k) if id == run then for i, m in ipairs(self.men) do if m:IsShown() and e.snap.pos[i] then local x, y = place(e.snap.pos[i]) put(m, x, y, TURN[e.snap.head[i]], k) end end end end, "back")
			return 1.1
		elseif e.k == "turn" then
			acts, armed, grab = {}, false, nil
			self:Plan() cap:Say("")
			for _, a in ipairs(heads) do a.ok:Hide() end
			for i, m in ipairs(self.men) do if not e.start[i] then m:Hide() end end
			for i, c in pairs(e.start) do dress(self.men[i], r, i) local x, y = place(c) put(self.men[i], x, y, TURN[e.head[i]]) self.men[i]:Show() end
			step(r, e, id, 1, e.start, e.head, function()
				local function fin() if id == run then way = K.Copy(e.way) ground(r, e.fire, e.way) people(r, e.snap) glowing(e.snap) self:Plan() done() end end
				if #e.burnt == 0 and #e.drown == 0 then fin() return end
				if show() then ns.Sound("fall") end
				for _, c in ipairs(e.burnt) do burn(r, c, 0, 0) local x, y = place(c) if math.random() < 0.4 then bits:Burst(x, y, 2, FX.splash) end end
				if #e.drown > 0 then tell(r, e.drown) crash(e.drown) end
				UI.Tween("spur3", BURN, 0, 1, function(p)
					if id ~= run then return end
					for _, c in ipairs(e.burnt) do cell(c).coal:SetAlpha(0.3 + 0.65 * p) end
					sink(e.drown, p)
				end, "linear", function() if id == run then clear(e.drown) if #e.drown > 0 then C_Timer.After(0.6, fin) else fin() end end end)
			end)
			return
		end
		return 0
	end
	function bd:Win(_, i) heads[i]:Halo(true) self.men[i].cheer = true end
	function bd:Stop()
		run, stale, grab = run + 1, true, nil
		halt() bits:Clear()
		for _, m in ipairs(self.men) do m.cheer = nil m:Hide() end
		for _, b in ipairs(marks) do b:Show(false) end
	end
	function bd:Hand() return pit end
	function bd:Held() return grab ~= nil end
	function bd.Wiggle(dt)
		dt = dt or 0
		time = time + dt
		if math.random() < dt * 7 then bits:Burst(0, 0, 1, FX.ember) end
		haze:SetAlpha(0.13 + 0.06 * math.sin(time * 0.8))
		for _, t in pairs(cells) do if t.on == "fire" then t.glow:SetAlpha(0.72 + 0.28 * math.sin(time * 5 + t.beat)) end end
		local a = 0.32 + 0.24 * math.sin(time * 4)
		for _, t in ipairs(warm) do if t.on ~= "coal" then t.coal:SetAlpha(a) end end
		for _, m in ipairs(bd.men) do if m:IsShown() then wing(m, math.floor(time * 9 + m.beat) % 4) if m.cheer then m.pic:SetRotation((m.rot or 0) + time * 4) end end end
		if grab then
			if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then grab = nil else chase() end
		end
	end
	return bd
end
