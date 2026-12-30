-- Stammtisch – UI_Round3: Tische für Gobbo-Rennen und Blackjack. Aufbau wie in UI_Round2.lua.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local V = UI.RoundView
local K = ns.RoundRules
local H = V.help
local nameOf, says, show, missing, mouse = H.nameOf, H.says, H.show, H.missing, H.mouse
local SAND, SUN = UI.hex("e8d8b8"), UI.hex("ffd65c") -- auf Bahn und Filz immer warmes Gelb, in jedem Style
local FX = UI.FX

-- Kleine dunkle Marke mit Schrift
function UI.Badge3(f)
	local b = UI.Frame(f, 24, 15) b:SetPoint("BOTTOM", f, "TOP", 0, -7) b:EnableMouse(false) b:Hide()
	UI.Slice(b, 7, C.black, 0.75)
	b.t = UI.Text(b, 11, "", SUN, UI.DISPLAY) b.t:SetPoint("CENTER")
	function b:Set(text) self:SetShown(text ~= "") self.t:SetText(text) self:SetWidth(self.t:GetStringWidth() + 12) end
	return b
end
-- Große Ansage auf dunklem Schild
local function plate(over, key, w)
	local cap = UI.Captions(over, key) cap.game, cap.plain, cap.width, cap.size = "runde", true, w, 21 cap:Tip("")
	local bg = UI.Frame(over, 100, 34) bg:SetPoint("CENTER", over, "TOP", 0, -28) bg:SetFrameLevel(math.max(0, over:GetFrameLevel() - 1)) bg:EnableMouse(false) bg:Hide()
	UI.Slice(bg, 13, C.black, 0.78)
	local say = cap.Say
	function cap:Say(text, sound)
		UI.Stop(key) cap.title:SetText(text) UI.Fit(cap.title, w, 21, UI.DISPLAY)
		bg:SetWidth(math.min(w, cap.title:GetStringWidth()) + 30) bg:SetShown(text ~= "") -- messen, bevor die Schrift klein anfängt und aufspringt
		say(cap, text, sound) cap.title:SetTextColor(SUN[1], SUN[2], SUN[3], 1)
		if cap.told then cap.told(text) end
	end
	return cap
end

---------------------------------------------------------------- Gobbo-Rennen: erst sechs Gobbos zur Wahl, dann die Bahn
local RUN = { { "Zisch", "ff6a50" }, { "Knall", "5fb0ff" }, { "Flitz", "ffe05a" }, { "Murks", "c98cff" }, { "Rumms", "ffa348" }, { "Schmier", "5ff0d8" } }
for _, r in ipairs(RUN) do r[2] = UI.hex(r[2]) end
UI.RUNNERS = RUN
local PW, PH, CROWD = 284, 304, 71 -- Größe der Bahn, davon oben die Tribüne
local LANE = (PH - CROWD) / 6
local COUNT, RACE = 1.6, 8.6 -- Sekunden: anzählen, laufen
-- Bild col, row aus dem Bogen mit 8 x 8 Bildern
local function cell(t, col, row) t:SetTexCoord(col / 8, (col + 1) / 8, row / 8, (row + 1) / 8) end
-- Der Lauf steht mit dem Wurf des Servers fest: Wer wann ankommt, wer stolpert, wer aufholt. Liefert je Gobbo eine Funktion Zeit -> Strecke
local function plan(e)
	local h = e.seed
	local function rnd() h = (h * 1103 + 12345) % 1000003 return h / 1000003 end
	local l = {}
	for p, g in ipairs(e.order) do
		local r = { place = p, T = 0.8 + 0.03 * (p - 1) + rnd() * 0.02, w = {}, fall = rnd() < 0.4 and 0.2 + rnd() * 0.4 or nil, turbo = rnd() < 0.5 and 0.6 + rnd() * 0.25 or nil }
		for k = 1, 3 do r.w[k] = { 0.05 + rnd() * 0.09, k + rnd() * 0.6, rnd() * 6.28 } end
		l[g] = r
	end
	return l
end
local function way(r, u)
	local s = u / r.T
	if s >= 1 then return 1 + (s - 1) * 0.75 end
	local x = 0
	for _, w in ipairs(r.w) do x = x + w[1] / w[2] * math.sin(6.28 * w[2] * s + w[3]) end
	x = x * s * (1 - s) * 2.2
	if r.fall then x = x - 0.04 * math.exp(-((s - r.fall) / 0.07) ^ 2) * math.min(1, s * 5, (1 - s) * 5) end
	if r.turbo then x = x + 0.03 * math.exp(-((s - r.turbo) / 0.08) ^ 2) * math.min(1, (1 - s) * 5) end
	return s + x
end
UI.RacePlan, UI.RaceWay = plan, way -- für die Tests

function V.big.rennen(tab)
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -70)
	bd.big, bd.slow, bd.pens = true, COUNT + RACE + 6, {}
	local heads, layout = H.heads(bd)
	bd.heads = heads
	local run, mine, stale, racing = 0, nil, false, nil

	-- Wahl
	local pen = UI.Frame(bd, PW, PH) pen:SetPoint("TOP", 0, -62)
	for g = 1, 6 do
		local b = UI.Frame(pen, 92, 146, "Button") b:SetPoint("TOPLEFT", (g - 1) % 3 * 96, -math.floor((g - 1) / 3) * 150)
		local c = RUN[g][2]
		UI.Slice(b, 11, C.black, 0.42)
		b.on = UI.Tex(b, "glow", "BACKGROUND", 1, c[1], c[2], c[3], 0.9) b.on:SetBlendMode("ADD") b.on:SetSize(150, 190) b.on:SetPoint("CENTER") b.on:Hide()
		local spot = UI.Tex(b, "glow", "BORDER", 0, c[1], c[2], c[3], 0.5) spot:SetBlendMode("ADD") spot:SetSize(104, 60) spot:SetPoint("BOTTOM", 0, 4)
		b.pic = UI.Tex(b, "gr_gobbos", "ARTWORK", 1) b.pic:SetSize(106, 106) b.pic:SetPoint("BOTTOM", 0, 24)
		b.n = UI.Text(b, 14, RUN[g][1], C.white, UI.DISPLAY) b.n:SetPoint("BOTTOM", 0, 8)
		b.beat = g * 0.7
		b:SetScript("OnClick", function() if V:Ready() and ns.RoundRunner(g) then mine = g ns.Sound("place") bd:Mark() bd.bits:Burst((g - 1) % 3 * 96 - 96, 75 - math.floor((g - 1) / 3) * 150, 10, FX.star) end end)
		bd.pens[g] = b
	end
	bd.bits = UI.Flying(pen, pen:GetFrameLevel() + 12)

	-- Bahn
	local track = UI.Frame(bd, PW, PH) track:SetPoint("TOP", 0, -62) track.ground = "dark" track:Hide()
	if track.SetClipsChildren then track:SetClipsChildren(true) end
	bd.track = track
	local crowd = UI.Tex(track, "gr_tribuene", "BACKGROUND", 0) crowd:SetSize(PW, CROWD) crowd:SetPoint("TOP")
	local ground = UI.Tex(track, "gr_bahn", "BACKGROUND", 1) ground:SetSize(PW, PH - CROWD) ground:SetPoint("BOTTOM")
	local flood = UI.Tex(track, "glow", "BACKGROUND", 2, 1, 0.85, 0.5, 0.25) flood:SetBlendMode("ADD") flood:SetSize(420, 260) flood:SetPoint("TOP", 0, 60)
	local goal = UI.Tex(track, "gr_ziel", "BORDER", 0) goal:SetSize(26, PH - CROWD + 8) goal:Hide()
	local runners = {}
	for g = 1, 6 do
		local f = UI.Frame(track, 66, 66) f:SetFrameLevel(track:GetFrameLevel() + 1 + g) f:EnableMouse(false)
		f.lit = UI.Tex(f, "glow", "BACKGROUND", 0, C.gold, 0.9) f.lit:SetBlendMode("ADD") f.lit:SetSize(92, 50) f.lit:SetPoint("BOTTOM", 0, -8)
		local shade = UI.Tex(f, "round", "BACKGROUND", 1, 0, 0, 0, 0.4) shade:SetSize(38, 9) shade:SetPoint("BOTTOM", 0, 2)
		f.fire = UI.Tex(f, "gr_funke", "ARTWORK", 0) f.fire:SetBlendMode("ADD") f.fire:SetSize(34, 34) f.fire:SetPoint("CENTER", -23, -4)
		f.pic = UI.Tex(f, "gr_gobbos", "ARTWORK", 1) f.pic:SetAllPoints()
		f.tag = UI.Badge3(f) f.tag:SetFrameLevel(track:GetFrameLevel() + 16) -- vor allen Gobbos
		-- wer auf ihn gesetzt hat: kleine Bilder am linken Rand seiner Bahn
		local y = -CROWD - LANE * (g - 0.5)
		f.fans = {}
		for k = 1, 3 do local a = UI.Avatar(track, 15):Face() a:SetPoint("LEFT", track, "TOPLEFT", 3 + (k - 1) * 12, y) a:SetFrameLevel(track:GetFrameLevel() + 9 + k) f.fans[k] = a end
		f.more = UI.Text(track, 9.5, "", C.white, UI.DISPLAY, "LEFT") f.more:SetPoint("LEFT", track, "TOPLEFT", 44, y)
		runners[g] = f
	end
	bd.runners = runners
	local dust = UI.Flying(track, track:GetFrameLevel() + 8)
	local over = UI.Frame(bd, PW, 60) over:SetPoint("TOP", 0, -54) over:SetFrameLevel(track:GetFrameLevel() + 20) over.ground = "dark"
	local cap = plate(over, "runderennen", 262)
	bd.cap, bd.over = cap, over

	function bd:Mark() for g, b in ipairs(self.pens) do b.on:SetShown(g == mine) b:SetAlpha(mine and g ~= mine and 0.55 or 1) end end
	local function stage(on) racing = on pen:SetShown(not on) track:SetShown(on and true or false) end
	-- Kamera folgt dem Ersten und bleibt am Ziel stehen
	local function place(p, u)
		local lead = 0
		local x = {}
		for g = 1, 6 do x[g] = way(p[g], u) lead = math.max(lead, x[g]) end
		local cam = math.min(lead, 1)
		for g, f in ipairs(runners) do
			f.x = math.max(-104, 58 + (x[g] - cam) * 760)
			if x[g] > 1 then f.x = math.min(f.x, 104 - p[g].place * 3) end
			f:SetPoint("CENTER", track, "TOP", f.x, -CROWD - LANE * g + 30)
		end
		local a = (cam * 5.2) % 1 * 0.5 ground:SetTexCoord(a, a + 0.5, 0, 1)
		a = (cam * 1.3) % 1 * 0.5 crowd:SetTexCoord(a, a + 0.5, 0, 1)
		local z = 58 + (1 - cam) * 760
		goal:SetShown(z < 160) goal:SetPoint("BOTTOM", track, "BOTTOM", z + 6, -2)
	end
	local function lineUp(r, e)
		for g, f in ipairs(runners) do
			local l = {} for i = 1, #r.seats do if e.pick[i] == g then if i == r.me then table.insert(l, 1, i) else l[#l + 1] = i end end end
			for k, a in ipairs(f.fans) do local s = r.seats[l[k] or 0] a:SetShown(s ~= nil) if s then a:Set(s.name, s.class, s.bot) end end
			f.more:SetText(#l > 3 and "+" .. #l - 3 or "")
			f.lit:SetShown(e.pick[r.me] == g) f.tag:Set(e.pick[r.me] == g and "Du" or "") f.tag:ClearAllPoints() f.tag:SetPoint("BOTTOM", f, "TOP", 0, -7) f.fire:Hide() f.done = nil
			cell(f.pic, g % 8, g - 1)
		end
	end
	function bd:Reset(r)
		run, mine, stale = run + 1, nil, false
		UI.Stop("rennen") stage(false) dust:Clear() bd.bits:Clear()
		layout(r) self:Mark() cap:Say("")
	end
	function bd:Strip(r, s) for i, a in ipairs(heads) do if r.seats[i] then a:SetAlpha(s.live[i] and 1 or 0.25) a:Halo(H.lit(s, i)) end end end
	function bd:Idle(r)
		if stale then stale = false stage(false) end
		if r.S.phase ~= "play" then return end
		if cap.title:GetText() ~= "" then cap:Say("") end
		local g = r.S.pick[r.me]
		if g ~= mine and (g or not r.asked) then mine = g self:Mark() end
	end
	function bd:Line(r)
		local S = r.S
		local cup = tonumber(r.mode) > 1 and "Rennen " .. S.nr .. " von " .. r.mode .. (S.nr > 1 and ", du " .. (S.val[r.me] or 0) .. " Punkte" or "") .. ": " or ""
		if S.wait then return cup .. "gleich geht es los" end
		if S.due[r.me] then return cup .. (cup == "" and "Auf wen setzt du?" or "auf wen setzt du?") end
		return missing(r, "%s noch wählen")
	end
	function bd:Play(r, e, done)
		local id = run
		if e.k == "pick" then return 0
		elseif e.k == "choose" then mine = nil self:Mark() stage(false) dust:Clear() return 0
		elseif e.k ~= "race" then return 0 end
		local p = plan(e)
		lineUp(r, e) stage(true) place(p, 0) cap:Say("")
		local last, count, winner = 0, nil, nil
		UI.Tween("rennen", COUNT + RACE, 0, 1, function(k)
			if id ~= run then return end
			local t = k * (COUNT + RACE) - COUNT
			local dt = math.max(0, math.min(0.1, t - last)) last = t
			if t < 0 then
				local n = math.ceil(-t / COUNT * 3)
				if n ~= count then count = n cap:Say(tostring(n)) if show() then ns.Sound("count") end end
				return
			end
			if count then count = nil cap:Say("Los!") if show() then ns.Sound("swoosh") end for g, f in ipairs(runners) do dust:Burst(f.x - 14, PH / 2 - CROWD - LANE * g + 6, 3, FX.dust) end end
			if t > 1 and not winner and cap.title:GetText() == "Los!" then cap:Say("") end
			local u = t / RACE
			place(p, u)
			for g, f in ipairs(runners) do
				local q = p[g]
				local s = u / q.T
				local fallen = q.fall and s > q.fall - 0.055 and s < q.fall + 0.005
				local y = PH / 2 - CROWD - LANE * g
				if s >= 1 then
					if not f.done then
						f.done = true
						f.tag:Set(q.place .. ".") f.tag:ClearAllPoints() f.tag:SetPoint("BOTTOMRIGHT", track, "TOPRIGHT", -3, -CROWD - LANE * g + 4) f.fire:Hide()
						if q.place == 1 then
							winner = g cap:Say(RUN[g][1] .. " gewinnt!", "gem") dust:Burst(f.x, y + 24, 26, FX.star) dust:Burst(0, 60, 24, FX.pop)
							if e.pick[r.me] == g and show() then UI.Blaze() end
						end
					end
					cell(f.pic, g - 1, 6)
					f.pic:SetPoint("TOPLEFT", 0, math.abs(math.sin(t * 9 + g)) * 5) f.pic:SetPoint("BOTTOMRIGHT", 0, math.abs(math.sin(t * 9 + g)) * 5)
				elseif fallen then
					if not f.down then f.down = true dust:Burst(f.x, y + 14, 7, FX.dust) dust:Burst(f.x + 10, y + 34, 5, FX.star) end
					cell(f.pic, g - 1, 7)
				else
					f.down = nil
					cell(f.pic, math.floor(t * 15 + g * 1.7) % 8, g - 1)
					local boost = q.turbo and math.abs(s - q.turbo) < 0.07
					f.fire:SetShown(boost and ns.db.opts.fx or false)
					if boost then f.fire:SetRotation(t * 20) if math.random() < dt * 30 then dust:Burst(f.x - 24, y + 22, 1, FX.splash) end end
					if math.random() < dt * 5 then dust:Burst(f.x - 16, y + 5, 1, FX.dust) end
				end
			end
		end, "linear", function()
			if id ~= run then return end
			local g = e.pick[r.me]
			if g and p[g] then
				local n = p[g].place
				cap:Say(RUN[g][1] .. " wird " .. n .. ".: " .. K.POINTS[n] .. (K.POINTS[n] == 1 and " Punkt" or " Punkte"), n == 1 and "gem" or "place")
			end
			C_Timer.After(1.8, function() if id == run then done() end end)
		end)
	end
	function bd:Win(r, i) heads[i]:Halo(true) end
	function bd:Stop() run = run + 1 stale = true UI.Stop("rennen") for _, f in ipairs(runners) do f.pic:SetAllPoints() end dust:Clear() bd.bits:Clear() end
	function bd:Hand() return pen end
	function bd:Held() return false end
	function bd:Racing() return racing or false end
	local time = 0
	function bd.Wiggle(dt)
		time = time + (dt or 0)
		if racing then return end
		for g, b in ipairs(bd.pens) do -- wer gewählt ist, läuft sich warm, die anderen treten auf der Stelle
			if g == mine then cell(b.pic, math.floor(time * 14) % 8, g - 1) b.pic:SetPoint("BOTTOM", 0, 24 + math.abs(math.sin(time * 9)) * 5)
			else cell(b.pic, g - 1, 6) b.pic:SetPoint("BOTTOM", 0, 24 + math.max(0, math.sin(time * 5 + b.beat * 3)) * 3) end
		end
	end
	return bd
end

---------------------------------------------------------------- Blackjack
-- Alle Karten eines Tisches: jede läuft zu ihrem Platz und dreht sich unterwegs um
local BACK = 53
local function face(t, c) local k = c - 1 local col, row = k % 8, math.floor(k / 8) t:SetTexCoord((col * 128 + 12) / 1024, (col * 128 + 116) / 1024, row * 146 / 1024, (row + 1) * 146 / 1024) end
function V.big.black(tab)
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -70)
	bd.big, bd.main, bd.seats, bd.hands = true, true, {}, {}
	local run, held, stale, from = 0, false, false, nil
	local seen -- der Stand, den der Tisch gerade zeigt. Er hinkt den Regeln nach, bis die Karten offen liegen.
	local felt = UI.Frame(bd, 290, 372) felt:SetPoint("CENTER") felt.ground = "dark" felt:EnableMouse(false)
	UI.Tex(felt, "gr_feld", "BACKGROUND", 0, 0.85, 0.62, 0.25, 1):SetAllPoints()
	local cloth = UI.Tex(felt, "gr_filz", "BACKGROUND", 1) cloth:SetPoint("TOPLEFT", 2, -2) cloth:SetPoint("BOTTOMRIGHT", -2, 2)
	local lamp = UI.Tex(felt, "glow", "BACKGROUND", 2, 1, 0.9, 0.6, 0.28) lamp:SetBlendMode("ADD") lamp:SetSize(420, 330) lamp:SetPoint("CENTER", 0, 60)
	local pays = UI.Text(felt, 10.5, "Blackjack zahlt 3 zu 2, die Bank zieht bis 17", SUN) pays:SetAlpha(0.6)
	local info = UI.Text(felt, 11, "", SAND, UI.TEXT, "LEFT") info:SetPoint("LEFT", felt, "CENTER", -134, 88)
	local net = UI.Text(felt, 13, "", SUN, UI.DISPLAY, "RIGHT") net:SetPoint("RIGHT", felt, "CENTER", 134, 88)

	local top = UI.Frame(felt, 10, 10) top:SetPoint("CENTER") top:EnableMouse(false)
	local base = top:GetFrameLevel()
	-- Eine Hand: Karten nebeneinander um x, y, dazu die Summe
	local function hand(w, step)
		local h = { cards = {}, w = w, h = w * 1.4, step = step, x = 0, y = 0, n = 0 }
		h.sum = UI.Frame(felt, 30, w < 45 and 15 or 18) h.sum:SetFrameLevel(base + 24) h.sum:EnableMouse(false)
		UI.Slice(h.sum, 8, C.black, 0.72)
		h.t = UI.Text(h.sum, 13, "", C.white, UI.DISPLAY) h.t:SetPoint("CENTER") h.sum:Hide()
		local function spots()
			local step = math.min(h.step, h.n > 1 and h.room and (h.room - h.w) / (h.n - 1) or h.step)
			for k = 1, h.n do h.cards[k].tx, h.cards[k].ty = h.x + (k - (h.n + 1) / 2) * step, h.y end
			if h.w < 45 then h.sum:SetPoint("CENTER", felt, "CENTER", h.x, h.y + h.h / 2 + 7) else h.sum:SetPoint("CENTER", felt, "CENTER", h.x + (h.n - 1) / 2 * step + h.w / 2 - 2, h.y + h.h / 2 - 4) end
		end
		-- list zeigen. new: ab dieser Karte kommen sie aus dem Kasten geflogen, jede gap Sekunden später
		function h:Show(list, new, wait, gap, fx, fy)
			self.n, self.list = #list, list
			for k, c in ipairs(list) do
				local d = self.cards[k]
				if not d then d = UI.Frame(felt, 10, 10) d:SetFrameLevel(base + 2 + k) d:EnableMouse(false) d.t = UI.Tex(d, "gr_karten", "ARTWORK") d.t:SetPoint("CENTER") self.cards[k] = d end
				d.c, d.wait = c, nil
				if new and k >= new then d.x, d.y, d.flip, d.wait = fx or 112, fy or 138, 0, (wait or 0) + (k - new) * (gap or 0) d:Hide() else d.flip = 1 d:Show() end
			end
			for k = #list + 1, #self.cards do self.cards[k]:Hide() self.cards[k].wait = nil end
			spots()
			for k = 1, #list do local d = self.cards[k] if not d.wait then d.x, d.y = d.x or d.tx, d.y or d.ty if not new then d.x, d.y = d.tx, d.ty end end end
			self:Step(0) self:Sum()
		end
		function h:Sum()
			local l = {} for k = 1, self.n do if self.cards[k].flip >= 1 then l[#l + 1] = self.list[k] end end
			local p, soft = K.Points(l)
			self.sum:SetShown(#l > 0)
			self.t:SetText(p > 21 and p or K.Natural(l) and "BJ" or soft and p < 21 and p - 10 .. "/" .. p or p) UI.Fit(self.t, 38, self.w < 45 and 11 or 13, UI.DISPLAY)
			self.sum:SetWidth(math.max(24, self.t:GetStringWidth() + 12))
			local c = p > 21 and UI.C.red or p == 21 and SUN or C.white self.t:SetTextColor(c[1], c[2], c[3], 1)
		end
		function h:Step(dt)
			local turned
			for k = 1, self.n do
				local d = self.cards[k]
				if d.wait then d.wait = d.wait - dt if d.wait <= 0 then d.wait = nil d:Show() if show() then ns.Sound("place") end end end
				if not d.wait then
					local q = 1 - math.exp(-dt * 11)
					d.x, d.y = d.x + (d.tx - d.x) * q, d.y + (d.ty - d.y) * q
					if d.flip < 1 then d.flip = math.min(1, d.flip + dt * 2.6) turned = d.flip >= 1 or turned end
					d:SetPoint("CENTER", felt, "CENTER", d.x, d.y + math.sin(d.flip * math.pi) * 8)
					face(d.t, d.flip > 0.5 and d.c or BACK)
					d.t:SetSize(math.max(1, self.w * math.abs(math.cos(d.flip * math.pi))), self.h)
				end
			end
			if turned then self:Sum() end
		end
		function h:Clear() self.n, self.list = 0, {} for _, d in ipairs(self.cards) do d:Hide() d.wait = nil d.x = nil end self.sum:Hide() end
		function h:Busy() for k = 1, self.n do if self.cards[k].wait or self.cards[k].flip < 1 then return true end end return false end
		return h
	end
	local dealer, own = hand(46, 27), hand(60, 34)
	dealer.x, dealer.y, dealer.room = -6, 137, 128 own.x, own.y, own.room = 0, -82, 190
	bd.dealer, bd.own = dealer, own
	local boss = UI.Avatar(felt, 34):Face() boss:SetPoint("CENTER", -112, 146)
	local bossName = UI.Text(felt, 9.5, "", C.white) bossName:SetPoint("CENTER", -112, 120)
	-- Plätze der anderen
	for k = 1, 6 do
		local s = UI.Frame(felt, 50, 40) s:EnableMouse(false)
		s.av = UI.Avatar(s, 22):Face() s.av:SetPoint("CENTER", 0, 4)
		s.n = UI.Text(s, 9.5, "", C.white) s.n:SetPoint("CENTER", 0, -13)
		s.v = UI.Text(s, 11, "", SUN, UI.DISPLAY) s.v:SetPoint("CENTER", 0, -25)
		s.hand = hand(26, 11) s.hand.room = 46
		bd.seats[k] = s
	end
	local chips = {} for k = 1, 2 do local t = UI.Tex(top, "gr_chip", "ARTWORK", k, 1, 0.78, 0.25, 1) t:SetSize(30, 30) t:SetPoint("CENTER", felt, "CENTER", -118, -96 + k * 7) t:Hide() chips[k] = t end
	local wager = UI.Text(felt, 10.5, "", C.white) wager:SetPoint("CENTER", -114, -118)
	local twice = UI.Button(bd, 160, 32, "Verdoppeln", "glass", nil, function() if V:Ready() and ns.RoundDouble() then ns.Sound("gem") end end, 14) twice:SetPoint("CENTER", felt, "CENTER", 0, -157) twice:SetFrameLevel(base + 30)
	bd.twice = twice
	-- Kartenkasten: Karte herausziehen oder antippen
	local box = UI.Frame(felt, 66, 66) box:SetPoint("CENTER", 108, 140) box:EnableMouse(true) box:SetFrameLevel(base + 26)
	local lure = UI.Tex(box, "glow", "BACKGROUND", 0, 1, 0.8, 0.35, 0.9) lure:SetBlendMode("ADD") lure:SetSize(130, 130) lure:SetPoint("CENTER") lure:Hide()
	UI.Tex(box, "gr_schlitten", "ARTWORK"):SetAllPoints()
	local what = UI.Text(box, 11, "", SUN, UI.DISPLAY) what:SetPoint("TOP", box, "BOTTOM", 0, 9)
	local carry = UI.Frame(felt, 60, 84) carry:SetFrameLevel(base + 40) carry:EnableMouse(false) carry:Hide()
	local ghost = UI.Tex(carry, "gr_karten", "ARTWORK") ghost:SetAllPoints() face(ghost, BACK)
	local bits = UI.Flying(felt, base + 34)
	local over = UI.Frame(bd, 290, 40) over:SetPoint("CENTER", 0, -4) over:SetFrameLevel(base + 36) over.ground = "dark" over:EnableMouse(false)
	local cap = plate(over, "runderblack", 262)
	bd.cap, bd.over = cap, over
	-- Als Bank steht die Ansage dort, wo sonst Hand und Stand stehen
	function cap.told(text) local r = ns.round local free = text == "" or not (r and r.game == "black" and r.me == K.Bank(r.S)) info:SetShown(free) net:SetShown(free) end

	local function bank(r) return K.Bank(r.S) end
	local function isBank(r) return r.me == bank(r) end
	local function turn() local r = ns.round return V:Ready() and r.game == "black" and r or nil end
	local grip = UI.Grab(box, function() return turn() ~= nil end, function(on) held = on carry:SetShown(on) end, function()
		local r = ns.round
		if not V:May() then return end
		local x, y = mouse(felt) from = { x, y }
		if isBank(r) then ns.RoundDeal() else ns.RoundCard() end
	end)
	-- Hand von Platz i: der Bank, meine oder die eines anderen
	local function handOf(r, i) if i == bank(r) then return dealer elseif i == r.me then return own end local s = bd.hands[i] return s and s.hand end
	local function label(i, text, col) local s = bd.hands[i] if s then s.v:SetText(text) UI.Fit(s.v, s.room or 50, 11, UI.DISPLAY, 7) local c = col or SUN s.v:SetTextColor(c[1], c[2], c[3], 1) end end
	local function bet(n) for k, t in ipairs(chips) do t:SetShown(k <= n) end local r = ns.round wager:SetText(n > 0 and r and (r.stake and ns.StakeText(r.stake * n) or n == 2 and "doppelt" or "") or "") UI.Fit(wager, 62, 10.5, nil, 7) end
	-- alles so hinlegen, wie es in s steht
	local function lay(r, s)
		for i = 1, #r.seats do
			local h, l = handOf(r, i), i == bank(r) and s.dealer or s.hand and s.hand[i]
			if h then if l and #l > 0 then h:Show(l) else h:Clear() end end
		end
		bet(s.bet and s.hand[r.me] and s.bet[r.me] or 0)
	end
	-- was unter Platz i steht, wenn man erst jetzt wieder hinsieht
	local function state(S, i)
		local l = S.hand and S.hand[i]
		if not l then return "" end
		local p = K.Points(l)
		if K.Natural(l) then return "Blackjack" elseif p > 21 then return "über 21", C.red elseif S.bet[i] == 2 then return "doppelt" end
		if S.due[i] or S.stage == "deal" then return "" end
		return p == 21 and "21" or "hält", p < 21 and C.white or nil
	end
	function bd:Reset(r)
		seen = nil
		run = run + 1 grip:Cancel() held, stale, from = false, false, nil bits:Clear() carry:Hide()
		local b, others = bank(r), {}
		self.hands = {}
		for i = 1, #r.seats do if i ~= b and i ~= r.me then others[#others + 1] = i end end
		local big = r.me == b
		local per = big and math.min(3, #others) or #others
		for k, s in ipairs(self.seats) do
			local i = others[k]
			s:SetShown(i ~= nil) s.hand:Clear()
			if i then
				local row = big and math.floor((k - 1) / 3) or 0
				local cnt = big and (row == 0 and per or #others - 3) or per
				local col = big and (k - 1) % 3 or k - 1
				local gap = big and 92 or math.min(62, 280 / per)
				local z = big and 1.35 or 1
				local x, y = (col - (cnt - 1) / 2) * gap, big and 36 - row * 124 or 40
				s.hand.w, s.hand.h, s.hand.step, s.hand.room = 26 * z, 36.4 * z, 11 * z, gap - 6
				s.hand.x, s.hand.y = x, y
				local q = big and 1.1 or 1 s:SetScale(q) s.room = gap / q - 2
				s:SetPoint("CENTER", felt, "CENTER", x / q, (y - 18.2 * z - 14 * q) / q)
				self.hands[i] = s
				local p = r.seats[i] s.av:Set(p.name, p.class, p.bot) s.av:Halo(false)
				s.n:SetText(nameOf(r, i)) UI.Fit(s.n, gap / q - 4, 9.5, nil, 6) s.v:SetText("")
			end
		end
		dealer:Clear() own:Clear() bet(0) twice:Hide() net:SetText("") info:SetText("")
		pays:SetPoint("CENTER", felt, "CENTER", 0, big and -174 or -134)
		local p = r.seats[b] boss:Set(p.name, p.class, p.bot) bossName:SetText(big and "Du, die Bank" or ns.Short(p.name) .. ", Bank") UI.Fit(bossName, 60, 9.5, nil, 6)
		over:SetPoint("CENTER", 0, big and 96 or -149) -- die Bank braucht unten Platz für alle
		cap:Say("")
	end
	function bd:Strip(r, s)
		if not s.net then return end
		seen = s
		if s.gone[r.me] then own:Clear() bet(0) end
		for i, w in pairs(self.hands) do w:SetAlpha(s.gone[i] and 0.3 or 1) w.av:Halo(s.phase == "play" and s.due[i] == true) if s.gone[i] then w.hand:Clear() end end
		boss:Halo(s.phase == "play" and s.due[bank(r)] == true) boss:SetAlpha(s.gone[bank(r)] and 0.3 or 1)
		local left = r.S.opt.cap and isBank(r) and math.max(0, r.S.opt.cap * 2 + s.net[r.me]) / 2
		info:SetText("Hand " .. math.max(1, s.nr) .. " von " .. r.mode .. (left and r.stake and ", noch " .. ns.StakeText(left * r.stake) or "")) UI.Fit(info, 150, 11)
		net:SetText(s.net[r.me] == 0 and "Stand: 0" or V.Amount(r, s.net[r.me])) UI.Fit(net, 110, 13, UI.DISPLAY)
	end
	function bd:Idle(r)
		if stale then stale = false lay(r, r.S) for i in pairs(self.hands) do label(i, state(r.S, i)) end end
		if r.S.phase ~= "play" then return end
		if cap.title:GetText() ~= "" then cap:Say("") end
	end
	function bd:Line(r)
		local S = r.S
		if isBank(r) and S.due[r.me] then return S.stage == "deal" and "Zieh eine Karte aus dem Kasten: Du gibst" or "Alle fertig: Zieh für die Bank" end
		if S.due[r.me] then return S.bet[r.me] == 2 and "Zieh deine letzte Karte" or "Noch eine Karte?" end
		if S.due[bank(r)] then return ns.Short(r.seats[bank(r)].name) .. (S.stage == "deal" and " gibt gleich" or " zieht gleich") end
		return missing(r, "%s noch spielen")
	end
	function bd:Main(r)
		if isBank(r) or not (seen and seen.due[r.me] and seen.bet) or seen.bet[r.me] == 2 then return end
		return "Halten", V:Ready() and not r.asked, function() if V:Ready() and ns.RoundStay() then ns.Sound("tap") end end
	end
	local function amount(r, v) return v == 0 and "gleich" or (V.Amount(r, v):gsub("Gold", "G"):gsub("Silber", "S"):gsub(" Chips?", "")) end
	function bd:Play(r, e, done)
		local id, i = run, e.i
		if e.k == "hand" then
			dealer:Clear() own:Clear() bet(0) for _, s in pairs(self.hands) do s.hand:Clear() s.v:SetText("") end
			return 0.2
		elseif e.k == "deal" then
			cap:Say("")
			local n = 0
			local t = 0.11 -- reihum, zwei Runden, zuletzt die Bank
			local cnt = 0 for _ in pairs(e.snap.hand) do cnt = cnt + 1 end
			for k = 1, #r.seats do
				local l = e.snap.hand[k]
				if l then handOf(r, k):Show(l, 1, n * t, cnt * t) n = n + 1 end
			end
			dealer:Show(e.snap.dealer, 1, cnt * 2 * t)
			bet(e.snap.hand[r.me] and 1 or 0) from = nil
			C_Timer.After(cnt * 2 * t + 0.6, function()
				if id ~= run then return end
				for k, l in pairs(e.snap.hand) do if K.Natural(l) then
					label(k, "Blackjack")
					if k == r.me then cap:Say("Blackjack!", "win") bits:Burst(0, -82, 30, FX.star) bits:Burst(0, -70, 16, FX.coin) if show() then UI.Blaze() end end
				end end
				if not K.Natural(e.snap.hand[r.me] or {}) then done() return end
				C_Timer.After(1.3, function() if id == run then done() end end)
			end)
			return
		elseif e.k == "card" then
			local h, l = handOf(r, i), e.snap.hand[i]
			local mine = i == r.me
			h:Show(l, #l, 0, 0, mine and from and from[1] or nil, mine and from and from[2] or nil)
			if mine then from = nil end
			local bust = e.sum > 21
			C_Timer.After(0.45, function()
				if id ~= run then return end
				if bust then
					label(i, "über 21", C.red)
					if mine then cap:Say(e.sum .. ", über 21!", "lose") if show() then UI.Shake() end end
					bits:Burst(h.x, h.y, mine and 14 or 5, FX.dust)
				elseif e.sum == 21 then label(i, "21") bits:Burst(h.x, h.y, mine and 18 or 6, FX.star) if mine then cap:Say("21!", "gem") end end
			end)
			-- Nach der letzten Karte wird abgerechnet: erst muss sie offen liegen. Auch mein Knopf wartet, sonst verriete er sie.
			local rest = mine and ((bust or e.sum == 21) and 1.4 or 0.6) or not next(e.snap.due) and 0.9
			if not rest then return 0 end
			C_Timer.After(rest, function() if id == run then done() end end)
			return
		elseif e.k == "stay" then label(i, "hält", C.white) return i == r.me and 0.2 or 0
		elseif e.k == "double" then
			label(i, "doppelt") if i == r.me then bet(2) cap:Say("Verdoppelt!", "gem") bits:Burst(-118, -88, 8, FX.star) end
			return i == r.me and 0.3 or 0
		elseif e.k == "full" then if i == r.me then ns.Fire("NOTICE", "Das kann die Bank nicht mehr decken.") end return 0
		elseif e.k == "bank" then
			local n, gap = #e.dealer, 0.62
			dealer:Show(e.dealer, 2, 0.15, gap) from = nil
			local p = K.Points(e.dealer)
			C_Timer.After(0.15 + (n - 1) * gap + 0.25, function()
				if id ~= run then return end
				if p > 21 then cap:Say("Die Bank ist über 21!", isBank(r) and "lose" or "gem") bits:Burst(dealer.x, dealer.y, 20, FX.pop) if show() then UI.Shake() end
				else cap:Say(K.Natural(e.dealer) and "Blackjack für die Bank" or "Die Bank hat " .. p, "place") end
				C_Timer.After(1, function() if id == run then done() end end)
			end)
			return
		elseif e.k == "pay" then
			local sum = 0
			for k, v in pairs(e.won) do sum = sum - v label(k, amount(r, v), v > 0 and SUN or v < 0 and C.red or C.white) end
			local v = isBank(r) and sum or e.won[r.me]
			if v then
				cap:Say(v == 0 and "Gleich, nichts verloren" or V.Amount(r, v), v > 0 and "gem" or v < 0 and "draw" or "place")
				if v > 0 then bits:Burst(0, isBank(r) and 110 or -70, math.min(34, 8 + v * 5), FX.coin) end
			end
			return 2.1
		elseif e.k == "broke" then cap:Say("Die Bank ist gesprengt!", i == r.me and "lose" or "gem") return 1.8 end
		return 0
	end
	function bd:Win() end
	function bd:Stop() run = run + 1 stale = true held, from = false, nil grip:Cancel() carry:Hide() bits:Clear() dealer:Clear() own:Clear() for _, s in ipairs(self.seats) do s.hand:Clear() end end
	function bd:Hand() return box end
	function bd:Held() return held end
	local time = 0
	function bd.Wiggle(dt)
		dt = dt or 0
		time = time + dt
		grip:Step()
		dealer:Step(dt) own:Step(dt) for _, s in pairs(bd.hands) do s.hand:Step(dt) end
		local r = turn()
		local on = r ~= nil and not held
		lure:SetShown(on) if on then lure:SetAlpha(0.55 + 0.35 * math.sin(time * 5)) end
		what:SetText(r and (isBank(r) and (r.S.stage == "deal" and "Geben" or "Ziehen") or "Karte") or "")
		twice:SetShown(r ~= nil and ns.RoundCanDouble())
		if held then local x, y = mouse(felt) carry:SetPoint("CENTER", felt, "CENTER", x + math.sin(time * 23) * 1.5, y + math.cos(time * 19) * 1.5) end
	end
	return bd
end
