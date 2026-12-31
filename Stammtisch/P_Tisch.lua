-- Stammtisch – Gruppenspiele – Tisch: spielt die Ereignisse der Regeln nacheinander ab. Die Regeln sind immer voraus.
local _, main = ...
local ns, M = main.P, main.UI
local UI, E = ns.UI, ns.E
local H = 600
local S = E.S
UI.Views = {}
local page, status, small, pill, content, chips, over, ask
local views, view, shownRound, wait = {}, nil, nil, 0

function UI.Status(big, sub, key)
	UI.Ink(status, key or "titel")
	UI.Fit(status, big, 236)
	UI.Fit(small, sub or "", 236)
	status:SetPoint("TOP", 0, (sub or "") == "" and -14 or -7)
end
function UI.Name(r, seat, start)
	if seat == r.me then return start and "Du" or "du" end
	return ns.First(r.names[seat])
end
-- zwei Buchstaben, damit man Figuren nicht nur an der Farbe erkennt. Doppelte bekommen einen anderen zweiten.
local function letters(n)
	local out, i = "", 1
	while i <= #n and #out < 4 do
		local b = n:byte(i)
		local len = b >= 224 and 3 or b >= 192 and 2 or 1
		out = out .. n:sub(i, i + len - 1)
		i = i + len
		if select(2, out:gsub("[^\128-\191]", "")) >= 2 then break end
	end
	return out
end
function UI.Letters(r, seat)
	if r.letters then return r.letters[seat] end
	local used, t = {}, {}
	for i, full in ipairs(r.names) do
		local n = ns.First(full)
		local a, first = letters(n), letters(n):match("^[%z\1-\127\194-\244][\128-\191]*")
		for k = #n, 2, -1 do if used[a] then local z = n:sub(k, k) if z:byte() < 128 then a = first .. z end end end
		if used[a] then a = first .. i end
		used[a], t[i] = true, a
	end
	r.letters = t
	return t[seat]
end
---------------------------------------------------------------- Reihe mit allen Mitspielern
local function buildChips(p)
	chips = UI.Frame(p, 270, 26)
	chips:SetPoint("TOP", 0, -114)
	local list = {}
	for i = 1, 20 do
		local c = UI.Frame(chips, 24, 24, "Button")
		c.face = UI.Face(c, 24) c.face:SetPoint("CENTER")
		c.sub = UI.Text(c, 10, "", "text", true) c.sub:SetPoint("TOP", c, "BOTTOM", 0, 0)
		c.heart = UI.Icon(c, "leben", 9, "rot") c.heart:SetPoint("RIGHT", c.sub, "LEFT", -2, 0)
		c.over = UI.Frame(c, 24, 24) c.over:SetPoint("CENTER") c.over:SetFrameLevel(c.face:GetFrameLevel() + 3)
		c.dot = UI.Tex(c.over, "kreis", "gut", "OVERLAY", 2) c.dot:SetSize(10, 10) c.dot:SetPoint("BOTTOMRIGHT", 3, -2)
		c.tick = UI.Icon(c.over, "ok", 7, "ink", "OVERLAY", 3) c.tick:SetPoint("CENTER", c.dot)
		c.x = UI.Icon(c.over, "kreuz", 13, "schlecht", "OVERLAY", 4) c.x:SetPoint("CENTER")
		c.turn = UI.Tex(c, "ring", "akzent", "BACKGROUND") c.turn:SetSize(31, 31) c.turn:SetPoint("CENTER")
		c:SetScript("OnEnter", function() local r = shownRound if r and r.names[i] then GameTooltip:SetOwner(c, "ANCHOR_TOP") GameTooltip:AddLine(r.names[i]) if ns.CanKick(i) then GameTooltip:AddLine("Klick: rauswerfen", 1, 0.4, 0.4) end GameTooltip:Show() end end)
		c:SetScript("OnLeave", function() GameTooltip:Hide() end)
		c:SetScript("OnClick", function() if ns.CanKick(i) then UI.AskKick(i) elseif view and view.OnSeat then view:OnSeat(i) end end)
		list[i] = c
	end
	chips.list = list
	function chips:Layout(n, sub)
		local per, step = 10, 26.5
		local rowh = sub and 38 or 28
		for i, c in ipairs(list) do
			c:SetShown(i <= n)
			local row = math.floor((i - 1) / per)
			local inrow = math.min(per, n - row * per)
			local gap = inrow <= 6 and 38 or step
			c:SetPoint("CENTER", self, "TOP", ((i - 1) % per - (inrow - 1) / 2) * gap, -14 - row * rowh)
			c.sub:SetText("") c.sub:SetPoint("TOP", c, "BOTTOM", sub == "leben" and 5 or 0, 0) c.heart:Hide() c.lives = sub == "leben" c.dot:Hide() c.tick:Hide() c.x:Hide() c.turn:Hide() c.face:SetAlpha(1)
		end
		return (n > per and 2 or 1) * rowh + 4
	end
	-- s: Stand. done: Plätze mit Haken, act: wer dran ist, sub: Text darunter
	function chips:Show2(s, done, act, sub)
		for i = 1, s.n do
			local c = list[i]
			local alive = s.alive[i]
			c.face:SetAlpha(alive and 1 or 0.35) c.x:SetShown(not alive)
			local ok = alive and done and done(i) or false
			c.dot:SetShown(ok) c.tick:SetShown(ok)
			c.turn:SetShown(alive and act and act(i) or false)
			if sub then UI.Fit(c.sub, sub(i) or "", 30, 7) c.heart:SetShown(c.lives and alive or false) end
		end
	end
end
---------------------------------------------------------------- Ergebnis und Rauswurf
local function buildOver(p)
	over = UI.Frame(p, 288, 484)
	over:SetPoint("BOTTOM") over:SetFrameLevel(p:GetFrameLevel() + 60) over:EnableMouse(true)
	local dim = UI.Tex(over, nil, "schwarz", "BACKGROUND") UI.Paint(dim, "schwarz", 0.35) dim:SetPoint("TOPLEFT", 0, H - 484) dim:SetPoint("BOTTOMRIGHT")
	local card = UI.Card(over, 250, 300, 26, "menue") card:SetPoint("CENTER", 0, 10)
	local crown = UI.Wow(card, 46, "rank") crown:SetPoint("TOP", 0, -14)
	local big = UI.Text(card, 19, "", "titel", true) big:SetPoint("TOP", 0, -68)
	local sub = UI.Text(card, 12, "", "neben") sub:SetPoint("TOP", 0, -94)
	local rows = {}
	for i = 1, 5 do
		local r = UI.Card(card, 222, 26, 13, "karte2") r:SetPoint("TOP", 0, -90 - i * 28)
		r.n = UI.Text(r, 12, "", "text", false, "LEFT") r.n:SetPoint("LEFT", 12, 0)
		r.v = UI.Text(r, 12, "", "titel", true, "RIGHT") r.v:SetPoint("RIGHT", -12, 0)
		rows[i] = r
	end
	local again = UI.Button(card, 108, 38, "Nochmal", "blau", function()
		local r = shownRound
		ns.Leave()
		if r.practice then ns.Practice(r.game, r.mode, r.hard, r.count) else ns.Open(r.game, r.mode) end
	end, nil, 14) again:SetPoint("BOTTOMRIGHT", -14, 14)
	local fin = UI.Button(card, 108, 38, "Fertig", "glas", function() ns.Leave() end, nil, 14) fin:SetPoint("BOTTOMLEFT", 14, 14)
	over:Hide()
	function over:Open(r)
		local s, me, names = r.R, false, {}
		for _, w in ipairs(s.winners) do if w == r.me then me = true end names[#names + 1] = UI.Name(r, w, true) end
		if #names > 3 then names = { names[1], names[2], #s.winners - 2 .. " andere" } end
		local list = #names > 1 and table.concat(names, ", ", 1, #names - 1) .. " und " .. names[#names] or names[1] or "Niemand"
		UI.Fit(big, me and #s.winners == 1 and "Du gewinnst!" or #s.winners > 1 and "Geteilter Sieg" or list .. " gewinnt", 226)
		local extra = s.why == "bank" and "Die Bank ist gegangen, die Stände zählen." or #s.winners > 1 and list or me and "Stark gespielt." or "Nächstes Mal bist du dran."
		UI.Fit(sub, extra, 226)
		local t = {}
		if s.game ~= "death" and s.game ~= "meier" then
			for i = 1, s.n do
				local v = s.game == "rallye" and s.pos[i] or s.pts[i]
				if s.game == "roul" or s.game == "rallye" or v > 0 then t[#t + 1] = { i, v } end
			end
			table.sort(t, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[1] < y[1] end)
		end
		for i, w in ipairs(rows) do
			w:SetShown(t[i] ~= nil)
			if t[i] then
				UI.Fit(w.n, UI.Name(r, t[i][1], true), 130)
				local v = t[i][2]
				w.v:SetText(s.game == "roul" and (v > 0 and "+" or "") .. v .. (math.abs(v) == 1 and " Chip" or " Chips") or s.game == "rallye" and "Feld " .. math.min(24, v) or v .. (v == 1 and " Punkt" or " Punkte"))
			end
		end
		card:SetHeight(176 + math.min(5, #t) * 28)
		again:SetShown(r.practice or r.host) 
		fin:SetPoint("BOTTOMLEFT", (r.practice or r.host) and 14 or 71, 14)
		self:Show()
		if me then M.Blaze() end
		ns.Sound(me and "win" or "out")
		UI.Tween("over", 0.3, function(k) self:SetAlpha(k) card:SetScale(0.94 + 0.06 * k) end)
	end
	ask = UI.Card(p, 250, 92, 22, "menue") ask:SetPoint("BOTTOM", 0, 20) ask:SetFrameLevel(p:GetFrameLevel() + 80) ask:EnableMouse(true) ask:Hide()
	local q = UI.Text(ask, 13, "", "titel", true) q:SetPoint("TOP", 0, -14)
	local y = UI.Button(ask, 108, 36, "", "rot", function() ask:Hide() ask.fn() end, nil, 13) y:SetPoint("BOTTOMRIGHT", -12, 12)
	local n = UI.Button(ask, 108, 36, "Doch nicht", "glas", function() ask:Hide() end, nil, 13) n:SetPoint("BOTTOMLEFT", 12, 12)
	function UI.Ask(text, yes, fn) UI.Fit(q, text, 226) y:Text(yes) ask.fn = fn ask:Show() end
	function UI.AskKick(seat) UI.Ask(ns.First(shownRound.names[seat]) .. " rauswerfen?", "Rauswerfen", function() ns.Kick(seat) end) end
end

---------------------------------------------------------------- Ablauf
-- Bilder oben. Wo es Figuren gibt, trägt das Bild die Farbe der Figur.
function UI.Faces(r)
	local seat = r.game == "arena" or r.game == "spur" or r.game == "rallye"
	for i = 1, r.R.n do
		local f = chips.list[i].face
		f:Set(r.names[i], i)
		if seat then local c = UI.SEAT[i] f.edge:SetVertexColor(c[1], c[2], c[3], 1) end
	end
end
ns.On("PICS", function(r) if shownRound == r and r.R then UI.Faces(r) end end)
local function pending(r) return r and r.R and r.shown and r.shown < #r.R.ev end
function ns.Showing() return wait > 0 or pending(ns.round) or false end
local function reset(r)
	shownRound, wait = r, 0
	over:Hide() ask:Hide()
	for _, v in pairs(views) do v.frame:Hide() end
	view = views[r.game]
	if not view then
		local f = UI.Frame(content, 288, 480) f:SetPoint("TOP")
		view = UI.Views[r.game](f)
		view.frame, views[r.game] = f, view
	end
	view.frame:Show()
	page:Title(E.games[r.game].name, r.practice and 184 or 136)
	local h = chips:Layout(r.R.n, r.game == "meier" and "leben" or r.game == "roul")
	UI.Faces(r)
	content:SetPoint("TOP", 0, -114 - h)
	view:Reset(r, 480 - h)
end
UI.ShowChips = function(...) chips:Show2(...) end
local function idle(r) -- nichts mehr abzuspielen: Bedienung nach dem echten Stand
	if r.state == "over" then if not over:IsShown() then over:Open(r) end return end
	view:Live(r)
end
local acc = 0
local function step(_, dt)
	local r = ns.round
	if not r or not r.R then return end
	if shownRound ~= r then reset(r) end
	local seen = page:IsVisible()
	if wait > 0 then wait = wait - dt if wait > 0 then return end wait = 0 acc = 1 end
	local ev = r.R.ev
	local fast = not seen or #ev - r.shown > 40 -- verpasst oder nicht offen: nur den letzten Stand zeigen
	while r.shown < #ev do
		r.shown = r.shown + 1
		local e = ev[r.shown]
		ev[r.shown] = false
		local d = view:Play(e, r, fast) or 0
		if not fast and d > 0 then wait = d return end
		acc = 1
	end
	acc = acc + dt
	if acc > 0.15 then acc = 0 if seen then idle(r) end end
	local left = ns.TimeLeft()
	pill:SetShown(left ~= nil)
	if left then pill.t:SetText(math.ceil(left)) UI.Ink(pill.t, left < 6 and "schlecht" or "titel") end
end
ns.On("ROUND", function() acc = 1 end)
function UI.BuildTable()
	page = UI.Page("tisch")
	UI.Head(page, "")
	local out = UI.Round(page, 32, "zu", function()
		local r = ns.round
		if not r then return end
		if r.state == "over" then ns.Leave() else UI.Ask(r.practice and "Übung beenden?" or "Runde verlassen? Du verlierst.", r.practice and "Beenden" or "Verlassen", ns.Leave) end
	end)
	out:SetPoint("TOPRIGHT", -9, -27)
	pill = UI.Card(page, 50, 26, 13, "karte2") pill:SetPoint("TOPRIGHT", -46, -30)
	local ui = UI.Icon(pill, "uhr", 13, "neben") ui:SetPoint("LEFT", 8, 0)
	pill.t = UI.Text(pill, 13, "", "titel", true) pill.t:SetPoint("CENTER", 8, 0)
	local card = UI.Card(page, 258, 46, 18, "karte") card:SetPoint("TOP", 0, -64)
	status = UI.Text(card, 15, "", "titel", true) status:SetPoint("TOP", 0, -7)
	small = UI.Text(card, 11.5, "", "neben") small:SetPoint("BOTTOM", 0, 8)
	buildChips(page)
	content = UI.Frame(page, 288, 480) content:SetPoint("TOP", 0, -150)
	buildOver(page)
	function page:OnOpen() acc = 1 end
	local d = CreateFrame("Frame")
	d:SetScript("OnUpdate", step)
end
