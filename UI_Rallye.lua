-- Stammtisch – UI_Rallye: Tisch der Gobbo-Rallye. Aufbau wie in UI_Arena.lua.
-- Planen: eine der neun Karten antippen oder auf die Piste ziehen, „Fertig" legt sie verdeckt. Von selbst wird nichts gewählt.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local V = UI.RoundView
local K = ns.RoundRules
local H = V.help
local nameOf, show, mouse = H.nameOf, H.show, H.mouse
local FX = UI.FX
local SUN = UI.hex("ffd65c")
local PW, PH, CROWD = 264, 186, 20 -- Piste und Tribüne darüber
local LEFT, CELL = 32, (264 - 32 - 32) / 24 -- Startlinie und Breite eines Felds, rechts bleibt Platz für die Wagen im Ziel
local BUMP, OIL, TURBO = 7, 8, 9
local OPENING, HIT, DRIVE, REST = 1.1, 0.5, 1.1, 0.5 -- Sekunden: Karten zeigen, rempeln, fahren, stehen
local function pick(t, c) local k = c - 1 t:SetTexCoord(k % 5 * 204 / 1024, (k % 5 * 204 + 204) / 1024, math.floor(k / 5) / 2, (math.floor(k / 5) + 1) / 2) end
local function clock(t) return math.max(0, math.min(1, t)) end

function V.big.rallye(tab)
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -70)
	local heads, layout = H.heads(bd)
	bd.big, bd.main, bd.slow, bd.heads, bd.cars = true, true, 10, heads, {}
	H.ticks(heads)
	local run, stale, time, n, lane = 0, false, 0, 2, 98
	local chosen, nr, grab, peek = nil, 0, nil, nil

	local track = UI.Frame(bd, PW, PH) track:SetPoint("TOP", 0, -62 - CROWD) track.ground = "dark" track:EnableMouse(true)
	bd.track = track
	local L0 = track:GetFrameLevel()
	UI.Tex(track, "gr_piste", "BACKGROUND", 0):SetAllPoints()
	local crowd = UI.Tex(track, "gr_tribuene", "BACKGROUND", 0) crowd:SetSize(PW, CROWD) crowd:SetPoint("BOTTOM", track, "TOP") crowd:SetTexCoord(0, 0.62, 0, 1)
	local marks = {}
	for k = 0, 23 do marks[k] = UI.Tex(track, nil, "BACKGROUND", 1, 1, 1, 1, k % 6 == 0 and 0.22 or 0.07) marks[k]:SetSize(k == 0 and 2 or 1, PH) marks[k]:SetPoint("LEFT", LEFT + k * CELL, 0) end
	for k = 1, 3 do local t = UI.Text(track, 8, k * 6, C.white) t:SetPoint("BOTTOM", track, "BOTTOMLEFT", LEFT + k * 6 * CELL, 1) t:SetAlpha(0.4) end
	local goal = UI.Tex(track, "gr_ziel", "BACKGROUND", 2) goal:SetSize(16, PH) goal:SetTexCoord(0, 1, 22 / 256, 1) goal:SetPoint("LEFT", LEFT + 24 * CELL - 8, 0)
	local rows, own = {}, UI.Tex(track, nil, "BACKGROUND", 2, SUN[1], SUN[2], SUN[3], 0.16)
	for k = 1, 19 do rows[k] = UI.Tex(track, nil, "BACKGROUND", 3, 1, 1, 1, 0.13) rows[k]:SetSize(PW, 1) end
	local frame = UI.Frame(track, PW + 4, PH + 4) frame:SetPoint("CENTER") frame:SetFrameLevel(L0 + 24) frame:EnableMouse(false)
	for k, p in ipairs({ { "TOP", PW + 4, 2 }, { "BOTTOM", PW + 4, 2 }, { "LEFT", 2, PH + 4 }, { "RIGHT", 2, PH + 4 } }) do local t = UI.Tex(frame, nil, "ARTWORK", 0, 0.12, 0.09, 0.08, 1) t:SetSize(p[2], p[3]) t:SetPoint(p[1]) end
	local bits = UI.Flying(track, L0 + 22)

	-- Bahn i von oben, Feld p. Koordinaten von der Mitte der Piste
	local function spot(i, p) return -PW / 2 + LEFT + (p > 24 and 24 + math.min(1, (p - 24) * 0.1) or p) * CELL, PH / 2 - (i - 0.5) * lane end
	bd.At = spot
	local oils = {}
	local function oil(s)
		for _, t in pairs(oils) do t:Hide() end
		for q in pairs(s.oil or {}) do
			local t = oils[q] or UI.Tex(track, "gr_oel", "BORDER", 0) oils[q] = t
			t:SetSize(CELL * 1.2, PH) t:SetPoint("CENTER", track, "CENTER", -PW / 2 + LEFT + q * CELL, 0) t:SetAlpha(0.85) t:Show() -- quer über alle Bahnen, damit jeder sieht, dass es ihn trifft
		end
	end
	for i = 1, 20 do
		local m = UI.Frame(track, 48, 24) m:EnableMouse(false) m:Hide()
		m.glow = UI.Tex(m, "glow", "BACKGROUND", 0) m.glow:SetBlendMode("ADD") m.glow:SetPoint("CENTER", 0, -2)
		m.fire = UI.Tex(m, "gr_funke", "BACKGROUND", 1, 1, 0.6, 0.2, 1) m.fire:SetBlendMode("ADD") m.fire:Hide()
		m.body = UI.Tex(m, "gr_kart", "ARTWORK", 0) m.body:SetAllPoints()
		m.crew = UI.Tex(m, "gr_fahrer", "ARTWORK", 1) m.crew:SetAllPoints()
		m.card = UI.Tex(m, "gr_rallyekarten", "OVERLAY", 2) m.card:Hide()
		m.name = UI.Text(track, 8.5, "", C.white, UI.TEXT, "LEFT")
		m.beat = i * 0.8
		bd.cars[i] = m
	end
	local size = 40
	local function put(m, x, y, rot)
		m.x, m.y = x, y
		-- die Karte steht vor dem Wagen, nahe am Ziel dahinter. Bei schmalen Bahnen abwechselnd versetzt, damit man alle lesen kann
		local w = m.card.w or 0
		local d = size / 2 + 1 + w / 2 + (m.far and w + 1 or 0)
		m.card:SetPoint("CENTER", m, "CENTER", x + d + w / 2 > PW / 2 and -d or d, 0)
		m:SetPoint("CENTER", track, "CENTER", x, y + size * 0.06) m.body:SetRotation(rot or 0) m.crew:SetRotation(rot or 0)
	end
	local function dress(m, r, i)
		local a, b, c = UI.ClassColor(r.seats[i].class)
		m.far = lane < 17 and i % 2 == 0
		m:SetSize(size, size / 2) m:SetFrameLevel(L0 + 2 + math.min(18, i)) m:SetAlpha(1)
		m.body:SetVertexColor(a, b, c, 1)
		if i == r.me then a, b, c = SUN[1], SUN[2], SUN[3] end
		m.glow:SetSize(size * 1.5, size * 1.1) m.glow:SetVertexColor(a, b, c, i == r.me and 0.85 or 0.3)
		m.fire:SetSize(size * 0.45, size * 0.45) m.fire:SetPoint("CENTER", m, "LEFT", 0, -size * 0.06)
		local z = math.max(17, math.min(30, lane * 0.8)) m.card:SetSize(z * 0.8, z) m.card.w = z * 0.8 m.card:Hide()
		m.name:SetShown(lane >= 22) m.name:SetText(nameOf(r, i)) UI.Fit(m.name, 70, 8.5, nil, 7)
		m.name:SetPoint("TOPLEFT", track, "TOPLEFT", 3, -(i - 1) * lane - 2) m.name:SetAlpha(i == r.me and 1 or 0.6)
	end

	---------------- Karten
	local hand = {}
	local cw = (W - 32 - 8 * 3) / 9
	local ch = cw * 1.255
	bd.hand = hand
	local shelf = UI.Frame(bd, W - 32, 52) shelf:SetPoint("TOP", 0, -274)
	for c = 1, 9 do
		local b = UI.Frame(shelf, cw, ch, "Button") b:SetPoint("TOPLEFT", (c - 1) * (cw + 3), -6)
		b.glow = UI.Tex(b, "glow", "BACKGROUND", 0, SUN[1], SUN[2], SUN[3], 1) b.glow:SetBlendMode("ADD") b.glow:SetSize(cw * 2.1, ch * 1.9) b.glow:SetPoint("CENTER") b.glow:Hide()
		b.pic = UI.Tex(b, "gr_rallyekarten", "ARTWORK", 0) b.pic:SetAllPoints() pick(b.pic, c)
		b.left = UI.Text(b, 9, "", C.white) b.left:SetPoint("TOP", b, "BOTTOM", 0, -1)
		b:SetScript("OnMouseDown", function(_, key) if (not key or key == "LeftButton") and bd:Can(c) then local x, y = mouse(bd) grab = { c = c, x = x, y = y } end end)
		b:SetScript("OnMouseUp", function() bd:Let() end)
		b:SetScript("OnClick", function() bd:Pick(c) end)
		hand[c] = b
	end
	local fly = UI.Tex(frame, "gr_rallyekarten", "OVERLAY", 7) fly:SetSize(cw * 1.5, ch * 1.5) fly:Hide()
	local info = UI.Text(bd, 12.5, "", C.white) info:SetPoint("CENTER", bd, "TOP", 0, -352)
	bd.info = info
	local over = UI.Frame(bd, PW, 40) over:SetPoint("TOP", 0, 39) over:SetFrameLevel(L0 + 30)
	local cap = H.caption(over, "runderallye")
	bd.cap, bd.over = cap, over

	local HELP = { [BUMP] = "Rempler: Alle auf dem nächsten Feld vor dir rutschen zwei zurück, du fährst eins", [OIL] = "Ölfass: Wer später über dein Feld fährt, rutscht aus. Du fährst eins", [TURBO] = "Turbo: Du stehst, deine nächste Tempokarte zählt doppelt" }
	local function can() return V:Ready() and ns.RoundCanPlan() end
	function bd:Can(c) local r = ns.round return can() and r.S:Legal(r.me, c - 1) end
	function bd:Pick(c)
		if not can() then return end
		if not self:Can(c) then cap:Say("Die hast du schon gelegt") return end
		ns.Sound("place") chosen, peek = c, nil
		self:Plan()
		return true
	end
	function bd:Chosen() return chosen end
	local function let()
		if not grab then return end
		local g = grab grab = nil fly:Hide()
		local x, y = mouse(track)
		if math.abs(x) <= PW / 2 and math.abs(y) <= PH / 2 then bd:Pick(g.c) end
	end
	function bd:Let() let() end
	-- was die anderen noch haben. deck: nur das, was schon zu sehen war
	local function names(deck) local t = {} for c = 1, 9 do if K.RallyeHas(deck, c) then t[#t + 1] = c < 7 and c or K.CARD[c] end end return table.concat(t, " ") end
	function bd:Plan()
		local r = ns.round
		if not r or not r.S or not r.S.deck then return end
		local s = self.seen or r.S
		local free, me = can(), r.me
		if not s.deck then s = r.S end
		for c, b in ipairs(hand) do
			local mine = s.pos[me] and K.RallyeHas(s.deck[me], c)
			local k = 0 for i in pairs(s.pos) do if i ~= me and K.RallyeHas(s.deck[i], c) then k = k + 1 end end
			b.pic:SetVertexColor(mine and 1 or 0.3, mine and 1 or 0.3, mine and 1 or 0.34, 1)
			b.glow:SetShown(chosen == c) b.left:SetText(k .. "x") b.left:SetAlpha(k > 0 and 0.8 or 0.35)
			b:SetPoint("TOPLEFT", (c - 1) * (cw + 3), chosen == c and 0 or -6)
			b:SetAlpha(free and 1 or 0.6)
		end
		local text
		if peek and s.pos[peek] then text = nameOf(r, peek) .. (peek == me and " hast noch: " or " hat noch: ") .. names(s.deck[peek])
		elseif not s.pos[me] then text = "Du bist raus, sieh den anderen zu"
		elseif chosen then
			local d = chosen < BUMP and chosen * (s.turbo[me] and 2 or 1)
			text = chosen == OIL and s.pos[me] == 0 and "Am Start bringt das Ölfass nichts, du fährst nur ein Feld" or HELP[chosen] or (d == 1 and "Fährt sicher ein Feld" or "Fährt " .. d .. " Felder" .. (s.turbo[me] and " mit Turbo" or "") .. ". Ab " .. K.RallyeLimit(r.S.phase == "play" and #K.Living(r.S) or #r.seats) .. " Gleichen kracht es")
		elseif s.turbo[me] then text = "Turbo ist an: Deine nächste Tempokarte zählt doppelt"
		else text = "Feld " .. s.pos[me] .. " von " .. K.GOAL .. ". Zahl unter der Karte: so viele Gegner haben sie noch" end
		info:SetText(text) UI.Fit(info, W - 28, 12.5, nil, 8)
	end
	-- Antippen einer Bahn zeigt, was dieser Fahrer noch hat
	track:SetScript("OnMouseDown", function()
		local r = ns.round
		if not r or not r.S or not r.S.pos then return end
		local _, y = mouse(track)
		local i = math.floor((PH / 2 - y) / lane) + 1
		if r.seats[i] then ns.Sound("tap") peek = peek ~= i and i or nil bd:Plan() end
	end)
	bd:SetScript("OnHide", function() grab = nil fly:Hide() end)
	function bd:Main()
		if not can() then return end
		return chosen and "Fertig" or "Such dir eine Karte aus", chosen ~= nil, function()
			if not chosen or not can() then return end
			if ns.RoundPlan(chosen - 1) then ns.Sound("gem") bd:Plan() end
		end
	end

	---------------- Stand zeigen
	local function people(r, s)
		for i, m in ipairs(bd.cars) do
			local p = s.pos and r.seats[i] and s.pos[i]
			m:SetShown(p and true or false) m.name:SetShown(r.seats[i] ~= nil and lane >= 22)
			if p then dress(m, r, i) put(m, spot(i, p)) m.fire:SetShown(s.turbo[i] or false) elseif r.seats[i] then m.name:SetAlpha(0.25) end
		end
	end
	local function field(r)
		n = #r.seats
		lane = PH / n
		size = math.max(23, math.min(58, lane * 1.7))
		for k, t in ipairs(rows) do t:SetShown(k < n) t:SetPoint("TOP", 0, -k * lane) end
		own:SetSize(PW, lane) own:SetPoint("TOP", 0, -(r.me - 1) * lane)
		for i, m in ipairs(bd.cars) do if r.seats[i] then dress(m, r, i) else m.name:Hide() end m:Hide() end
	end
	local function halt() for _, k in ipairs({ "rallye1", "rallye2", "rallye3" }) do UI.Stop(k) end end
	function bd:Reset(r)
		run, stale, nr, chosen, grab, peek = run + 1, false, 0, nil, nil, nil
		halt() fly:Hide()
		self.seen = nil layout(r) field(r) oil({})
		cap:Say("") self:Plan()
	end
	function bd:Strip(r, s) self.seen = s H.ticked(r, s, heads) self:Plan() end
	function bd:Idle(r)
		if stale then stale = false field(r) oil(r.S) people(r, r.S) self:Plan() end
		if r.S.phase ~= "play" then return end
		for i, m in ipairs(self.cars) do if m:IsShown() and not r.S.pos[i] then m:Hide() end end -- gegangen
		if cap.at and GetTime() - cap.at > 2 then cap:Say("") end
		if nr ~= r.S.nr then nr, chosen, grab = r.S.nr, nil, nil cap:Say("") self:Plan() end
		if self.free ~= can() then self.free = can() self:Plan() end
	end
	function bd:Line(r)
		local S = r.S
		if cap.at then return "" end
		if ns.RoundCanPlan() then
			if r.bots then return "Leg eine Karte" end
			return "Leg eine Karte: noch " .. math.max(0, math.min(S:PlanTime(), math.ceil(S:PlanLeft(GetTime())))) .. " s"
		end
		if S.stage ~= "plan" then return "Alle decken auf ..." end
		return H.missing(r, "%s noch legen", r.me)
	end

	---------------- Ein Zug
	local function tell(r, e)
		local me = r.me
		local function name(i) return ns.Short(r.seats[i].name) end
		if e.crash[me] then
			local o, k = nil, 0 for i in pairs(e.crash) do if i ~= me and e.card[i] == e.card[me] then o, k = i, k + 1 end end
			cap:Say(k == 1 and "Du krachst mit " .. name(o) .. " zusammen!" or "Tempo " .. e.card[me] .. ": Du krachst mit " .. k .. " anderen zusammen!", "lose") return
		end
		if e.back[me] then for i, l in pairs(e.hit) do for _, j in ipairs(l) do if j == me then cap:Say(name(i) .. " rempelt dich an!", "lose") return end end end end
		if e.slip[me] then cap:Say("Du rutschst auf dem Öl aus!", "lose") return end
		if e.hit[me] then cap:Say(#e.hit[me] == 1 and "Du rempelst " .. name(e.hit[me][1]) .. " an!" or "Du rempelst " .. #e.hit[me] .. " Leute an!", "place") return end
		if e.fast[me] then cap:Say("Turbo! " .. e.card[me] * 2 .. " Felder!", "place") return end
		local by, top, cnt = {}, nil, 0
		for i in pairs(e.crash) do local c = e.card[i] by[c] = (by[c] or 0) + 1 if by[c] > cnt then top, cnt = c, by[c] end end
		if top then cap:Say("Tempo " .. top .. ": " .. cnt .. " krachen zusammen!", "draw") end
	end
	local function drive(r, e, id, done)
		local from = {}
		for i in pairs(e.pos) do from[i] = e.back[i] or e.start[i] end
		local any = false for i, p in pairs(e.pos) do any = any or p ~= from[i] end
		UI.Tween("rallye3", any and DRIVE or 0.2, 0, 1, function(p)
			if id ~= run then return end
			local q = p * p * (3 - 2 * p)
			for i, to in pairs(e.pos) do
				local m = bd.cars[i]
				local x, y = spot(i, from[i] + (to - from[i]) * q)
				local slip = e.slip[i] and clock((p - 0.75) * 4) or 0
				local crash = e.crash[i] and math.sin(clock(p * 2.5) * math.pi * 3) * 0.3 * (1 - clock(p * 2.5)) or 0
				put(m, x, y + (to > from[i] and p < 1 and math.sin(p * 40 + m.beat) * 0.8 or 0), slip * math.pi * 4 + crash)
				if e.fast[i] and show() and math.random() < 0.3 then bits:Burst(x - size * 0.5, y, 1, FX.pop) elseif to > from[i] and p < 0.7 and math.random() < 0.08 then bits:Burst(x - size * 0.45, y - 4, 1, FX.dust) end
			end
		end, "linear", function() if id == run then for _, m in ipairs(bd.cars) do m.card:Hide() end done() end end)
	end
	local function shove(r, e, id, done)
		if not next(e.back) then done() return end
		if show() then ns.Sound("clack") end
		for i, l in pairs(e.hit) do for _, j in ipairs(l) do local x, y = spot(j, e.start[j]) bits:Burst(x, y, 7, FX.star) end end
		UI.Tween("rallye2", HIT, 0, 1, function(p)
			if id ~= run then return end
			for i, to in pairs(e.back) do if bd.cars[i]:IsShown() then local a = e.start[i] local x, y = spot(i, a + (to - a) * p) put(bd.cars[i], x, y, math.sin(p * math.pi) * 0.45) end end
			for i in pairs(e.hit) do local x, y = spot(i, e.start[i]) put(bd.cars[i], x + math.sin(p * math.pi) * CELL * 1.2, y) end
		end, "linear", function() if id == run then done() end end)
	end
	function bd:Play(r, e, done)
		local id = run
		if e.k == "ready" then return 0
		elseif e.k == "rallye" then
			field(r) oil({}) people(r, e.snap)
			cap:Say("Bis Feld " .. K.GOAL .. ", wer ist zuerst im Ziel?", "place")
			UI.Tween("rallye1", 0.6, 0, 1, function(k) if id == run then for i, m in ipairs(self.cars) do if m:IsShown() then local x, y = spot(i, 0) put(m, x - (1 - k) * 60, y) end end end end, "out")
			return 1.2
		elseif e.k == "turn" then
			grab = nil fly:Hide() cap:Say("")
			for _, a in ipairs(heads) do a.ok:Hide() end
			for i, m in ipairs(self.cars) do if not e.start[i] then m:Hide() end end
			for i, p in pairs(e.start) do
				local m = self.cars[i]
				dress(m, r, i) put(m, spot(i, p)) m:Show()
				if e.card[i] then pick(m.card, e.card[i]) m.card:Show() m.card:SetAlpha(0) m.card:SetVertexColor(1, 1, 1, 1) end
				m.fire:SetShown(e.fast[i] or e.card[i] == TURBO or false)
			end
			if show() then ns.Sound("tap") end
			local boom = false
			UI.Tween("rallye1", OPENING, 0, 1, function(p)
				if id ~= run then return end
				for i in pairs(e.start) do
					local m = self.cars[i]
					m.card:SetAlpha(clock(p * 5 - (i - 1) / n))
					if e.crash[i] and p > 0.5 then m.card:SetVertexColor(1, 0.45, 0.4, 1) end
				end
				if p > 0.5 and not boom then
					boom = true
					tell(r, e)
					if next(e.crash) then
						if show() then ns.Sound("fall") if ns.db.opts.fx and e.crash[r.me] then UI.Shake() end end
						for i in pairs(e.crash) do local x, y = spot(i, e.start[i]) bits:Burst(x + size * 0.4, y, n > 10 and 4 or 8, FX.star) bits:Burst(x, y, 1, FX.fume) end
					end
				end
			end, "linear", function()
				if id ~= run then return end
				shove(r, e, id, function() drive(r, e, id, function()
					chosen = nil
					oil(e.snap)
					for i in pairs(e.slip) do local m = self.cars[i] bits:Burst(m.x, m.y, 6, FX.dust) end
					C_Timer.After(REST, function() if id == run then people(r, e.snap) done() end end)
				end) end)
			end)
			return
		end
		return 0
	end
	function bd:Win(_, i) heads[i]:Halo(true) self.cars[i].cheer = true end
	function bd:Stop()
		run, stale, grab = run + 1, true, nil
		halt() bits:Clear() fly:Hide()
		for _, m in ipairs(self.cars) do m.cheer = nil m:Hide() end
	end
	function bd:Hand() return track end
	function bd:Held() return grab ~= nil end
	function bd.Wiggle(dt)
		time = time + (dt or 0)
		for _, m in ipairs(bd.cars) do if m:IsShown() then
			if m.fire:IsShown() then m.fire:SetAlpha(0.6 + 0.4 * math.sin(time * 18 + m.beat)) end
			if m.cheer then m.body:SetRotation(math.sin(time * 6) * 0.25 + 0.2) m.crew:SetRotation(math.sin(time * 6) * 0.25 + 0.2) end
		end end
		if grab then
			local x, y = mouse(bd)
			local far = math.abs(x - grab.x) + math.abs(y - grab.y) > 8
			fly:SetShown(far)
			if far then pick(fly, grab.c) local a, b = mouse(track) fly:SetPoint("CENTER", track, "CENTER", a, b) end
			if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then let() end
		end
	end
	return bd
end
