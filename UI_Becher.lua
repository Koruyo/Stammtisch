-- Stammtisch – UI_Becher: Tisch des Lügenbechers. Oben die Becher der anderen, unten meiner.
-- Schütteln: Becher mit der Maus nehmen, halten, wackeln, loslassen. Erst das Loslassen zählt, und nur, wenn wirklich geschüttelt wurde.
-- Ansagen: Anzahl mit minus und plus, Zahl antippen, dann „Ansagen". Von selbst wird nichts angesagt.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local V = UI.RoundView
local K = ns.RoundRules
local H = V.help
local nameOf, says, show, mouse = H.nameOf, H.says, H.show, H.mouse
local FX = UI.FX
local SUN, RED = UI.hex("ffd65c"), { 1, 0.35, 0.3 }
local TW, TH = 264, 204 -- Tisch
local MY = -58 -- Mitte meines Bechers, von der Mitte des Tischs
local FACE = { "Einsen", "Zweien", "Dreien", "Vieren", "Fünfen", "Sechsen" }
local ONE = { "eine Eins", "eine Zwei", "eine Drei", "eine Vier", "eine Fünf", "eine Sechs" }
local LIFT, COUNT, VERDICT = 0.5, 0.26, 2 -- Sekunden: Becher hoch, je gezähltem Würfel, Urteil
local NEED = 0.35 -- so viel muss geschüttelt sein
-- Würfel von oben, damit jeder auf einen Blick sieht, was er zeigt
local function Die(parent, size)
	local d = UI.Frame(parent, size, size) d:EnableMouse(false)
	d.pic = UI.Tex(d, "gr_augen", "ARTWORK", 1) d.pic:SetAllPoints()
	function d:Set(v) self.v = v self.pic:SetTexCoord((v - 1) / 8, v / 8, 0, 1) end
	function d:Look(k) if k == "hit" then self.pic:SetVertexColor(1, 0.8, 0.25, 1) elseif k == "miss" then self.pic:SetVertexColor(0.5, 0.45, 0.42, 1) else self.pic:SetVertexColor(1, 1, 1, 1) end end
	d:Set(1)
	return d
end
local function words(c, f) return c == 1 and ONE[f] or c .. " " .. FACE[f] end

function V.big.becher(tab)
	local bd = UI.Frame(tab, W, 372) bd:SetPoint("TOP", 0, -70)
	local heads, layout = H.heads(bd)
	bd.big, bd.main, bd.slow, bd.heads, bd.cups = true, true, 20, heads, {}
	H.ticks(heads)
	local run, stale, time, moment = 0, false, 0, nil
	local grab, far, turned = nil, 0, 0 -- grab: { x, y } der Hand. far: wie viel geschüttelt
	local cnt, face = 1, nil -- meine Ansage, solange ich wähle

	local felt = UI.Frame(bd, TW, TH) felt:SetPoint("TOP", 0, -50) felt.ground = "dark" felt:EnableMouse(true)
	bd.felt = felt
	local L0 = felt:GetFrameLevel()
	UI.Tex(felt, "gr_tavernentisch", "BACKGROUND", 0):SetAllPoints()
	local candle = UI.Tex(felt, "glow", "BACKGROUND", 1, 1, 0.65, 0.25, 0.22) candle:SetBlendMode("ADD") candle:SetSize(300, 260) candle:SetPoint("CENTER", 0, 10)
	for _, p in ipairs({ { "TOP", TW, 3 }, { "BOTTOM", TW, 3 }, { "LEFT", 3, TH }, { "RIGHT", 3, TH } }) do local t = UI.Tex(felt, nil, "BORDER", 0, 0.10, 0.05, 0.03, 1) t:SetSize(p[2], p[3]) t:SetPoint(p[1]) end
	local bits = UI.Flying(felt, L0 + 26)

	---------------- Plätze: Becher, Name, Punkte für die Würfel, Sprechblase, aufgedeckte Würfel
	for i = 1, 8 do
		local m = UI.Frame(felt, 60, 60) m:EnableMouse(false) m:Hide() m:SetFrameLevel(L0 + 2)
		m.glow = UI.Tex(m, "glow", "BACKGROUND", 0) m.glow:SetBlendMode("ADD") m.glow:SetPoint("CENTER")
		m.shade = UI.Tex(m, "shadow", "BACKGROUND", 1, 0, 0, 0, 0.7)
		m.cup = UI.Frame(m, 60, 60) m.cup:EnableMouse(false) m.cup:SetFrameLevel(L0 + 8)
		m.pic = UI.Tex(m.cup, "gr_becher", "ARTWORK", 0) m.pic:SetAllPoints()
		m.name = UI.Text(m, 9, "", C.white)
		m.dots = {} for k = 1, 5 do m.dots[k] = UI.Tex(m, "round", "ARTWORK", 0, 1, 0.94, 0.8, 1) m.dots[k]:SetSize(5, 5) end
		m.dice = {}
		for k = 1, 5 do
			local d = Die(m, 20) d:SetFrameLevel(L0 + 5) d:Hide()
			d.lit = UI.Tex(d, "glow", "BACKGROUND", 0, SUN[1], SUN[2], SUN[3], 1) d.lit:SetBlendMode("ADD") d.lit:SetPoint("CENTER") d.lit:Hide()
			m.dice[k] = d
		end
		local b = UI.Frame(m, 46, 20) b:EnableMouse(false) b:SetFrameLevel(L0 + 14) b:Hide()
		b.back = UI.Frame(b, 46, 20) b.back:SetPoint("CENTER") b.back:EnableMouse(false) b.back:SetFrameLevel(L0 + 13)
		UI.Slice(b.back, 7, C.white, 0.96)
		b.t = UI.Text(b, 12, "", { 0.12, 0.08, 0.06 }, UI.DISPLAY) b.die = Die(b, 16)
		m.say = b
		bd.cups[i] = m
	end
	local spots, size = {}, 44
	-- Wer sitzt wo: ich unten, die anderen ab links oben reihum. Zu acht vier und drei.
	local function seat(r)
		local n, l = #r.seats, {}
		for k = 1, n - 1 do l[k] = (r.me + k - 1) % n + 1 end
		local rows = #l > 4 and { math.ceil(#l / 2), math.floor(#l / 2) } or { #l }
		size = #l > 4 and 34 or 46
		local q = 0
		for row, c in ipairs(rows) do for k = 1, c do
			q = q + 1
			spots[l[q]] = { x = (k - (c + 1) / 2) * math.min(88, 256 / c), y = #rows == 1 and 50 or row == 1 and 74 or 18, z = size }
		end end
		spots[r.me] = { x = 0, y = MY, z = 74 }
	end
	function bd.At(i) local p = spots[i] return p.x, p.y end
	-- high: wie weit der Becher hochgehoben ist, 0 bis 1. Meiner geht zur Seite, damit die Würfel zu sehen sind.
	local function cup(i, me, high, rot, x, y)
		local m, p = bd.cups[i], spots[i]
		high = high or 0
		local dx, dy = x or 0, y or 0
		if me then dx, dy, rot = dx - high * 98, dy + high * 4, (rot or 0) + high * 0.35 else dy = dy + high * p.z * 0.75 end
		m.high = high
		m.cup:SetPoint("CENTER", m, "CENTER", dx, dy) m.pic:SetRotation(rot or 0) m.cup:SetAlpha(me and 1 or 1 - high * 0.75)
		m.shade:SetPoint("CENTER", m, "CENTER", dx, -p.z * 0.4) m.shade:SetAlpha(0.75 - 0.5 * math.min(1, math.abs(y or 0) / 60 + (me and 0 or high)))
	end
	local function dress(r, i, s)
		local m, p = bd.cups[i], spots[i]
		local me = i == r.me
		local a, b, c = UI.ClassColor(r.seats[i].class)
		if me then a, b, c = SUN[1], SUN[2], SUN[3] end
		m:SetSize(p.z, p.z) m:SetPoint("CENTER", felt, "CENTER", p.x, p.y)
		m.cup:SetSize(p.z, p.z) m.shade:SetSize(p.z * 1.25, p.z * 0.5)
		m.glow:SetSize(p.z * 1.9, p.z * 1.9) m.glow:SetVertexColor(a, b, c, 0.5)
		m.name:SetText(me and "" or nameOf(r, i)) UI.Fit(m.name, 62, 9, nil, 7) m.name:SetPoint("CENTER", m, "CENTER", 0, -p.z * 0.5 - 6)
		m.name:SetTextColor(0.55 + a * 0.45, 0.55 + b * 0.45, 0.55 + c * 0.45, 1)
		local left = s.val and s.val[i] or 0
		for k, d in ipairs(m.dots) do d:SetShown(not me and k <= left) d:SetPoint("CENTER", m, "CENTER", (k - (left + 1) / 2) * 7, -p.z * 0.5 - 15) end
		local on = s.live[i] and s.val[i] > 0
		m:SetShown(on or false)
		m:SetAlpha((s.phase ~= "play" or s.stage == "plan" or not s.inn or s.inn[i]) and 1 or 0.4)
		m.glow:SetShown(s.phase == "play" and s.stage == "say" and s.turn == i)
	end
	local function people(r, s) for i, m in ipairs(bd.cups) do if r.seats[i] then dress(r, i, s) else m:Hide() end end end
	local function hide(i) for _, d in ipairs(bd.cups[i].dice) do d:Hide() d.lit:Hide() end end
	local function reveal(r, i, l)
		local m, me = bd.cups[i], i == r.me
		hide(i)
		local z = me and 29 or #r.seats > 4 and 11 or 14
		for k, v in ipairs(l) do
			local d = m.dice[k]
			d:SetScale(z / 20) d:SetPoint("CENTER", m, "CENTER", ((k - (#l + 1) / 2) * z * 1.1 + (me and 22 or 0)) / (z / 20), (me and 2 or -2) / (z / 20))
			d:Set(v) d:Look() d.lit:SetSize(38, 38) d:Show()
		end
	end
	-- Sprechblase: „3 ×" und der Würfel, oder nur Text
	local function talk(i, bid, text)
		local b = bd.cups[i].say
		local p = spots[i]
		b.die:SetShown(bid ~= nil)
		b.t:SetText(bid and bid.c .. " ×" or text)
		local c = bid and { 0.12, 0.08, 0.06 } or { 0.8, 0.1, 0.08 } b.t:SetTextColor(c[1], c[2], c[3], 1)
		local w = b.t:GetStringWidth()
		if bid then b.die:Set(bid.f) b.die:SetPoint("CENTER", b, "CENTER", w / 2 + 2, 0) end
		b.t:SetPoint("CENTER", b, "CENTER", bid and -9 or 0, 0)
		local x = w + (bid and 30 or 14)
		b.back:SetSize(x, 20) b:SetSize(x, 20)
		local m = TW / 2 - x / 2 - 3
		b:SetPoint("CENTER", bd.cups[i], "CENTER", math.max(-m, math.min(m, p.x)) - p.x, i == (ns.round and ns.round.me) and 38 or p.z * 0.5 + 3) b:Show()
	end
	local function quiet() for _, m in ipairs(bd.cups) do m.say:Hide() end end
	bd.Talk = talk

	---------------- Ansagen
	local bar = UI.Frame(bd, W - 32, 34) bar:SetPoint("TOP", 0, -264)
	local less = UI.Button(bar, 30, 32, nil, "glass", "minus", function() bd:Count(-1) end) less:SetPoint("LEFT", 0, 0)
	local num = UI.Text(bar, 20, "1", C.white, UI.DISPLAY) num:SetPoint("CENTER", bar, "LEFT", 46, 0)
	local more = UI.Button(bar, 30, 32, nil, "glass", "plus", function() bd:Count(1) end) more:SetPoint("LEFT", 62, 0)
	bd.less, bd.more, bd.num, bd.faces = less, more, num, {}
	for f = 1, 6 do
		local b = UI.Frame(bar, 26, 32, "Button") b:SetPoint("LEFT", 99 + (f - 1) * 26.8, 0)
		b.lit = UI.Tex(b, "glow", "BACKGROUND", 0, SUN[1], SUN[2], SUN[3], 1) b.lit:SetBlendMode("ADD") b.lit:SetSize(58, 58) b.lit:SetPoint("CENTER") b.lit:Hide()
		b.die = Die(b, 25) b.die:SetPoint("CENTER") b.die:Set(f)
		b:SetScript("OnClick", function() bd:Face(f) end)
		bd.faces[f] = b
	end
	local liar = UI.Button(bd, W - 32, 36, "Lügner!", "red", nil, function() bd:Liar() end, 16) liar:SetPoint("TOP", 0, -302)
	local info = UI.Text(bd, 13, "", C.white) info:SetPoint("CENTER", bd, "TOP", 0, -354)
	bd.liar, bd.info, bd.bar = liar, info, bar
	local over = UI.Frame(bd, TW, 40) over:SetPoint("TOP", 0, 39) over:SetFrameLevel(L0 + 30)
	local cap = H.caption(over, "rundebecher")
	bd.cap, bd.over = cap, over

	local function canShake() return V:Ready() and ns.RoundCanPlan() end
	local function canSay() return V:Ready() and ns.RoundCanSay() end
	-- die kleinste Anzahl, mit der die Zahl f noch höher ist
	local function lowest(S, f) local b = S.bid if not b then return 1 end return f and f > b.f and b.c or not f and b.f < 6 and b.c or b.c + 1 end
	function bd:Count(d)
		local r = ns.round
		if not canSay() then return end
		local lo, hi = lowest(r.S, face), r.S:BecherTotal()
		local v = math.max(lo, math.min(hi, cnt + d))
		if v == cnt then cap:Say(d < 0 and (r.S.bid and "Weniger ist nicht höher als die letzte Ansage" or "Einer muss es mindestens sein") or "Mehr Würfel sind nicht im Spiel") return end
		cnt = v ns.Sound("tap") self:Plan()
	end
	function bd:Face(f)
		local r = ns.round
		if not canSay() then return end
		local lo = lowest(r.S, f)
		if lo > r.S:BecherTotal() then cap:Say("Höher geht es damit nicht mehr") return end
		face, cnt = f, math.max(cnt, lo) ns.Sound("place") self:Plan()
	end
	function bd:Chosen() return cnt, face end
	function bd:Liar()
		if not canSay() or not ns.round.S.bid then return end
		if ns.RoundLiar() then self:Plan() end
	end
	function bd:Plan()
		local r = ns.round
		local on = r and r.state == "play" and canSay()
		if on then
			local lo = lowest(r.S, face)
			if cnt < lo then cnt = math.min(lo, r.S:BecherTotal()) end
		end
		num:SetText(cnt) UI.Fit(num, 30, 20, UI.DISPLAY)
		for f, b in ipairs(self.faces) do b.lit:SetShown(on and face == f or false) b.die:SetAlpha(on and lowest(r.S, f) <= r.S:BecherTotal() and 1 or 0.3) end
		less:Enable2(on or false) more:Enable2(on or false) liar:Enable2(on and r.S.bid ~= nil or false)
		local playing = r and r.state == "play" and r.S.stage ~= "plan" and r.S.live[r.me] or false
		bar:SetShown(playing) liar:SetShown(playing)
		self:Info(r)
	end
	function bd:Info(r)
		local s = r and (self.seen or r.S)
		local text = ""
		if s and s.val and r.state == "play" then
			if not s.live[r.me] then text = "Du bist raus, sieh den anderen zu"
			elseif s.stage == "plan" then text = "Du hast noch " .. (s.val[r.me] == 1 and "einen Würfel" or s.val[r.me] .. " Würfel")
			elseif not (s.inn and s.inn[r.me]) then text = "Du setzt diese Runde aus"
			else
				local all = 0 for i in pairs(s.inn) do all = all + s.val[i] end
				text = all .. " Würfel im Spiel" .. (s.bid and ", angesagt: " .. words(s.bid.c, s.bid.f) or ", noch nichts angesagt")
			end
		end
		info:SetText(text) UI.Fit(info, W - 28, 13, nil, 8)
	end
	function bd:Main()
		if not canSay() then return end
		if not face then return "Such dir eine Zahl aus", false end
		return "Ansagen: " .. words(cnt, face), true, function()
			if not canSay() or not face then return end
			if ns.RoundBid(cnt, face) then ns.Sound("gem") self:Plan() end
		end
	end

	---------------- Schütteln
	local function drop()
		if not grab then return end
		local g = grab grab = nil
		local r = ns.round
		if not r or not spots[r.me] then return end
		local x, y, rot = g.cx, g.cy, g.rot
		local can = canShake() and show() -- bei zugeklapptem Handy fällt er nur zurück
		local ok = far >= NEED and can
		if far < NEED and can then cap:Say("Halten und wackeln, dann loslassen") end
		-- der Becher knallt auf den Tisch
		local id = run
		UI.Tween("becher1", 0.13, 1, 0, function(p) if id == run then cup(r.me, true, 0, rot * p, x * p, y * p) end end, "linear", function()
			if id ~= run then return end
			cup(r.me, true, 0)
			if ok then
				if show() then ns.Sound("clack") end
				bits:Burst(0, MY - 30, 9, FX.dust)
			end
		end)
		if ok then ns.RoundPlan(math.random(8000) - 1) end
	end
	felt:SetScript("OnMouseDown", function(_, key)
		if key and key ~= "LeftButton" or not canShake() then return end
		local x, y = mouse(felt)
		if math.abs(x) > 60 or math.abs(y - MY) > 50 then return end
		UI.Stop("becher1")
		grab = { x = x, y = y, cx = 0, cy = 0, vx = 0, vy = 0, rot = 0, dir = 0 }
		far, turned = 0, 0
		ns.Sound("tap") cap:Say("")
	end)
	felt:SetScript("OnMouseUp", drop)
	felt:SetScript("OnHide", function() grab = nil end)
	-- Der Becher hängt an einer Feder an der Hand, die Würfel klappern, wenn er die Richtung wechselt
	local function swing(dt)
		if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then drop() return end
		if not canShake() then grab = nil cup(ns.round.me, true, 0) return end
		local x, y = mouse(felt)
		local g = grab
		local tx, ty = math.max(-92, math.min(92, x - g.x)), math.max(-16, math.min(130, y - g.y + 14))
		for _ = 1, 3 do
			local h = dt / 3
			g.vx = (g.vx + (tx - g.cx) * 420 * h) * math.exp(-13 * h) g.vy = (g.vy + (ty - g.cy) * 420 * h) * math.exp(-13 * h)
			g.cx, g.cy = g.cx + g.vx * h, g.cy + g.vy * h
		end
		g.rot = g.rot + (math.max(-0.7, math.min(0.7, -g.vx / 700)) - g.rot) * math.min(1, dt * 14)
		local speed = math.sqrt(g.vx ^ 2 + g.vy ^ 2)
		far = math.min(1, far + speed * dt / 420)
		local dir = g.vx > 60 and 1 or g.vx < -60 and -1 or g.vy > 60 and 2 or g.vy < -60 and -2 or g.dir
		if dir ~= g.dir then
			g.dir = dir
			if time - turned > 0.07 then turned = time if show() then ns.Sound("clack") end bits:Burst(g.cx, MY + g.cy - 26, 1, FX.dust) end
		end
		local jit = math.min(1, speed / 500)
		cup(ns.round.me, true, 0, g.rot + math.sin(time * 60) * 0.05 * jit, g.cx + math.sin(time * 71) * 1.6 * jit, g.cy)
	end

	---------------- Stand zeigen
	local function halt() for _, k in ipairs({ "becher1", "becher2", "becher3" }) do UI.Stop(k) end end
	-- alles so hinstellen, wie es im Stand s ist
	local function set(r, s)
		people(r, s) quiet()
		for i in ipairs(r.seats) do hide(i) cup(i, i == r.me, 0) end
		if s.phase == "play" and s.stage ~= "plan" then
			if s.bid then talk(s.bid.i, s.bid) end
			local l = s.inn and s.inn[r.me] and ns.RoundDice()
			if l then reveal(r, r.me, l) cup(r.me, true, 1) end
		end
	end
	function bd:Reset(r)
		run, stale, grab, moment, cnt, face = run + 1, false, nil, nil, 1, nil
		halt()
		self.seen = nil layout(r) seat(r)
		for _, m in ipairs(self.cups) do m.cheer = nil m:Hide() end
		cap:Say("") self:Plan()
	end
	function bd:Strip(r, s)
		self.seen = s
		for i, a in ipairs(heads) do if r.seats[i] then
			a:SetAlpha(s.live[i] and 1 or 0.25) a:Halo(s.phase == "over" and H.lit(s, i) or s.phase == "play" and s.stage == "say" and s.turn == i)
			a.ok:SetShown(s.phase == "play" and s.live[i] and s.stage == "plan" and not s.due[i] or false)
		end end
		if s.stage == "plan" then people(r, s) end
		self:Plan()
	end
	function bd:Idle(r)
		local S = r.S
		if stale then stale = false seat(r) set(r, S) self:Plan() end
		if S.phase ~= "play" then return end
		if cap.at and GetTime() - cap.at > 2 then cap:Say("") end
		local now = S.nr .. "." .. (S.stage or "") .. "." .. (S.bids or 0)
		if moment ~= now then
			moment = now cap:Say("")
			if S.stage ~= "say" or S.due[r.me] then cnt, face = lowest(S), nil end
			self:Plan()
		end
		local free = canSay()
		if self.free ~= free then self.free = free self:Plan() end
	end
	function bd:Line(r)
		local S = r.S
		if cap.at then return "" end
		local function left() return r.bots and "" or ": noch " .. math.max(0, math.min(S:PlanTime(), math.ceil(S:PlanLeft(GetTime())))) .. " s" end
		if ns.RoundCanPlan() then return "Nimm den Becher und schüttle" .. left() end
		if ns.RoundCanSay() then return (S.bid and "Höher ansagen oder Lügner rufen" or "Du beginnst, sag etwas an") .. left() end
		if S.stage == "plan" then return H.missing(r, "%s noch schütteln", r.me) end
		if S.stage == "open" then return "Alle decken auf ..." end
		return S.turn and S.turn ~= r.me and ns.Short(r.seats[S.turn].name) .. " überlegt ..." or ""
	end

	---------------- Ereignisse
	local function count(r, e, id, done)
		local l = {}
		for q = 0, #r.seats - 1 do local i = (r.me + q - 1) % #r.seats + 1 for k, v in ipairs(e.dice[i] or {}) do if v == e.bid.f then l[#l + 1] = { i, k } end end end
		for i, q in pairs(e.dice) do for k, v in ipairs(q) do if v ~= e.bid.f then bd.cups[i].dice[k]:Look("miss") end end end
		local at = 0
		local step = math.min(COUNT, 2.4 / math.max(1, #l))
		UI.Tween("becher2", step * #l + 0.25, 0, 1, function(p)
			if id ~= run then return end
			while at < #l and p * (step * #l + 0.25) >= at * step + 0.1 do
				at = at + 1
				local m = bd.cups[l[at][1]]
				local d = m.dice[l[at][2]]
				d.lit:Show() d:Look("hit")
				local x, y = bd.At(l[at][1]) bits:Burst(x, y, 2, FX.star)
				if show() then ns.Sound("tap") end
				cap:Say("Gezählt: " .. at .. ", angesagt: " .. words(e.bid.c, e.bid.f))
			end
		end, "linear", function() if id == run then done() end end)
	end
	local function verdict(r, e, id, done)
		local l = e.loser and { e.loser } or e.bad
		local text
		if not e.loser then text = #l == 1 and says(r, l[1], "hast nicht aufgedeckt: ein Würfel weg", "hat nicht aufgedeckt: ein Würfel weg") or #l .. " haben nicht aufgedeckt: je ein Würfel weg"
		else
			local lied = e.loser == e.bid.i
			text = (lied and "Gelogen, " .. (e.count == 0 and "keine einzige" or "nur " .. e.count) or "Stimmt, es sind " .. e.count) .. "! " .. says(r, e.loser, "verlierst einen Würfel", "verliert einen Würfel")
		end
		local mine = false for _, i in ipairs(l) do mine = mine or i == r.me end
		cap:Say(text, mine and "lose" or "gem")
		if mine and show() and ns.db.opts.fx then UI.Shake() end
		for _, i in ipairs(l) do
			local m = bd.cups[i]
			local x, y = bd.At(i)
			for k = 5, 1, -1 do if m.dice[k]:IsShown() then m.dice[k]:Hide() m.dice[k].lit:Hide() break end end
			bits:Burst(x, y, 14, FX.star) bits:Burst(x, y, 2, FX.fume)
			for k = 5, 1, -1 do if m.dots[k]:IsShown() then m.dots[k]:Hide() break end end
		end
		C_Timer.After(VERDICT, function() if id == run then quiet() for i in ipairs(r.seats) do hide(i) end done() end end)
	end
	function bd:Play(r, e, done)
		local id = run
		if e.k == "ready" then
			if e.i ~= r.me and show() then ns.Sound("clack") local x, y = self.At(e.i) bits:Burst(x, y - 14, 4, FX.dust) end
			return 0
		elseif e.k == "shake" then
			seat(r) set(r, e.snap)
			UI.Tween("becher3", 0.35, 0.3, 1, function(p) if id == run then for i in ipairs(r.seats) do cup(i, false, 0, 0, 0, (1 - p) * 40) end end end, "back")
			if e.nr == 1 then cap:Say("Wer lügt am besten?", "place") return 1 end
			return 0.4
		elseif e.k == "cast" then
			set(r, e.snap)
			local l = e.snap.inn and e.snap.inn[r.me] and ns.RoundDice()
			if l then
				reveal(r, r.me, l) cup(r.me, true, 0)
				UI.Tween("becher3", 0.35, 0, 1, function(p) if id == run then cup(r.me, true, p) end end, "out")
			end
			if #e.asleep > 0 then cap:Say(#e.asleep == 1 and says(r, e.asleep[1], "hast nicht geschüttelt: ein Würfel weg", "hat nicht geschüttelt: ein Würfel weg") or #e.asleep .. " haben nicht geschüttelt: je ein Würfel weg", "draw") return 2 end
			return 0.5
		elseif e.k == "bid" then
			quiet() people(r, e.snap) talk(e.i, e)
			if show() then ns.Sound("place") end
			local x, y = self.At(e.i) bits:Burst(x, y + 10, 3, FX.star)
			cap:Say(says(r, e.i, "sagst " .. words(e.c, e.f), "sagt " .. words(e.c, e.f)))
			return 0.7
		elseif e.k == "liar" then
			talk(e.i, nil, "Lügner!") talk(e.bid.i, e.bid)
			if show() then ns.Sound("fall") if ns.db.opts.fx then UI.Shake() end end
			cap:Say(e.bid.i == r.me and ns.Short(r.seats[e.i].name) .. " nennt dich Lügner!" or says(r, e.i, "rufst: Lügner!", "ruft: Lügner!"), "draw")
			return 1.2
		elseif e.k == "show" then
			self:Plan()
			for i, l in pairs(e.dice) do reveal(r, i, l) end
			for i in ipairs(r.seats) do if e.dice[i] and i ~= r.me then self.cups[i].name:SetAlpha(1) end end
			if show() then ns.Sound("clack") end
			UI.Tween("becher3", LIFT, 0, 1, function(p) if id == run then for i in pairs(e.dice) do if i ~= r.me then cup(i, false, p) end end end end, "out", function()
				if id ~= run then return end
				if e.loser then count(r, e, id, function() verdict(r, e, id, done) end) else verdict(r, e, id, done) end
			end)
			return
		elseif e.k == "skip" then
			cap:Say(says(r, e.i, "hast nichts gesagt: ein Würfel weg", "hat nichts gesagt: ein Würfel weg"), e.i == r.me and "lose" or "draw") return 2
		elseif e.k == "void" then cap:Say("Einer fehlt, alle schütteln neu", "draw") return 1.6 end
		return 0
	end
	function bd:Win(r, i) heads[i]:Halo(true) people(r, r.S) self.cups[i].cheer = true end
	function bd:Stop()
		run, stale, grab = run + 1, true, nil
		halt() bits:Clear() quiet()
		for i, m in ipairs(self.cups) do m.cheer = nil hide(i) m:Hide() end
	end
	function bd:Hand() return felt end
	function bd:Held() return grab ~= nil end
	function bd.Wiggle(dt)
		dt = dt or 0
		time = time + dt
		candle:SetAlpha(0.2 + 0.05 * math.sin(time * 7) + 0.03 * math.sin(time * 17.3))
		for _, m in ipairs(bd.cups) do if m:IsShown() then
			if m.glow:IsShown() then m.glow:SetAlpha(0.45 + 0.35 * math.sin(time * 5)) end
			if m.cheer then m.pic:SetRotation(math.sin(time * 9) * 0.22) end
		end end
		if grab and ns.round and ns.round.S then swing(math.min(dt, 0.05)) end
	end
	return bd
end
