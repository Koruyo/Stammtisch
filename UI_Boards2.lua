-- Stammtisch – UI_Boards2: Schiffe versenken, Kniffel, Welpen-Flug
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local PATH = ns.PATH .. "Textures\\"

---------------------------------------------------------------- Schiffe versenken
-- Spielfeld aus Wasser, Schiffsteilen, Treffern und Fehlschüssen
local function sea(parent, S, click)
	local f = UI.Frame(parent, S * 8, S * 8)
	UI.Slice(f, 11, C.white, 1, "BACKGROUND", -1, -6, -6, -6, -6, "panel2")
	local cells = {}
	local flames = UI.Frame(f, S * 8, S * 8) flames:SetPoint("CENTER") flames:SetFrameLevel(f:GetFrameLevel() + 3) -- Brände über allen Feldern
	for i = 1, 64 do
		local b = UI.Frame(f, S, S, click and "Button" or nil)
		b:SetPoint("TOPLEFT", ((i - 1) % 8) * S, -math.floor((i - 1) / 8) * S)
		b.water = UI.Tex(b, "wasser", "BACKGROUND", 1) b.water:SetAllPoints()
		local u, v = ((i - 1) % 8) / 8, math.floor((i - 1) / 8) / 8
		b.u, b.v = 0.05 + u * 0.9, 0.05 + v * 0.9
		b.water:SetTexCoord(b.u, b.u + 0.1125, b.v, b.v + 0.1125)
		b.ship = UI.Tex(b, "planke", "ARTWORK", 0) b.ship:SetPoint("TOPLEFT", 1, -1) b.ship:SetPoint("BOTTOMRIGHT", -1, 1) b.ship:Hide()
		b.miss = UI.Tex(b, "ring", "ARTWORK", 2, 0.75, 0.9, 1, 0.75) b.miss:SetSize(S * 0.42, S * 0.42) b.miss:SetPoint("CENTER") b.miss:Hide()
		b.fire = UI.Tex(flames, "gr_knall", "ARTWORK", 3) b.fire:SetSize(S * 1.25, S * 1.25) b.fire:SetPoint("CENTER", b, "CENTER", 0, S * 0.06) UI.Frame16(b.fire, 0.4) b.fire:Hide()
		b.over = UI.Tex(b, nil, "OVERLAY", 0, C.white, 0.25) b.over:SetAllPoints() b.over:Hide()
		if click then
			b:SetScript("OnEnter", function() if f.hot and f.hot(i) then b.over:SetVertexColor(1, 1, 1, 0.25) b.over:Show() end end)
			b:SetScript("OnLeave", function() b.over:Hide() end)
			b:SetScript("OnClick", function() b.over:Hide() click(i) end)
		end
		cells[i] = b
	end
	f.cells = cells
	-- Wellen und flackernde Brände
	local time, acc = math.random() * 9, 0
	f:SetScript("OnUpdate", function(_, dt)
		time, acc = time + dt, acc + dt
		if acc < 0.05 then return end
		acc = 0
		local x, y = 0.045 * math.sin(time * 0.7), 0.045 * math.cos(time * 0.55)
		for i, b in ipairs(cells) do
			b.water:SetTexCoord(b.u + x, b.u + x + 0.1125, b.v + y, b.v + y + 0.1125)
			if b.fire:IsShown() then UI.Frame16(b.fire, (5 + math.floor(time * 9 + i * 1.7) % 4) / 16) end
		end
	end)
	f.bits = UI.Flying(f, f:GetFrameLevel() + 8) f.bits:SetPoint("CENTER")
	f.boom = UI.Boom(f, f:GetFrameLevel() + 7)
	function f:At(i) return ((i - 1) % 8 - 3.5) * S, (3.5 - math.floor((i - 1) / 8)) * S end
	-- durchgehende Linien auf einer eigenen Ebene über dem Wasser
	local net = UI.Frame(f, S * 8, S * 8) net:SetPoint("CENTER") net:SetFrameLevel(f:GetFrameLevel() + 2)
	for k = 1, 7 do
		local v = UI.Tex(net, nil, "ARTWORK", 0, 0.45, 0.75, 0.95, 0.25) v:SetSize(1.4, S * 8) v:SetPoint("LEFT", k * S - 0.7, 0)
		local h = UI.Tex(net, nil, "ARTWORK", 0, 0.45, 0.75, 0.95, 0.25) h:SetSize(S * 8, 1.4) h:SetPoint("TOP", 0, -k * S + 0.7)
	end
	-- state: 1 daneben, 2 Treffer, 3 versenkt. ship: gehört zu einem sichtbaren Schiff
	function f:Draw(shots, ships)
		for i, b in ipairs(cells) do
			local s = shots[i]
			local on = ships and ships[i]
			b.ship:SetShown(on or s == 3 or false)
			if s == 3 then b.ship:SetVertexColor(0.55, 0.3, 0.25, 1) else b.ship:SetVertexColor(1, 1, 1, 1) end
			b.miss:SetShown(s == 1)
			b.fire:SetShown(s == 2 or s == 3)
			b.fire:SetAlpha(s == 3 and 0.6 or 1)
		end
	end
	return f
end
function UI.Boards.schiff(tab)
	local bd = UI.Frame(tab, 264, 290)
	bd:SetPoint("TOP", 0, -148)
	local big = sea(bd, 25, function(i)
		local m = ns.matches.schiff
		if not m or m.state ~= "play" or not m.fleet[1] or not m.fleet[2] then return end
		ns.Play("schiff", tostring(i))
	end)
	big:SetPoint("TOP", 0, -4)
	big.hot = function(i) local m = ns.matches.schiff return m and m.state == "play" and m.turn == 1 and m.fleet[1] and m.fleet[2] and not m.shots[1][i] end
	-- unten: eigene Flotte klein, daneben, was beim Gegner noch schwimmt
	local info = UI.Frame(bd, 264, 74)
	info:SetPoint("BOTTOM", 0, 0)
	local small = sea(info, 9)
	small:SetPoint("LEFT", 34, 0)
	local cap = UI.Text(info, 11, "Deine Flotte", C.gold, UI.TEXT, "LEFT") cap:SetPoint("TOPLEFT", 122, -4)
	local own = UI.Text(info, 11, "", C.white, UI.TEXT, "LEFT") own:SetPoint("TOPLEFT", 122, -18)
	local cap2 = UI.Text(info, 11, "Noch zu versenken", C.gold, UI.TEXT, "LEFT") cap2:SetPoint("TOPLEFT", 122, -38)
	local foe = UI.Text(info, 11, "", C.white, UI.TEXT, "LEFT") foe:SetPoint("TOPLEFT", 122, -52)
	-- Aufstellung
	local setup = UI.Frame(bd, 264, 74)
	setup:SetPoint("BOTTOM", 0, 0)
	local list, ready
	local refresh
	local help = UI.Text(bd, 11.5, "Schiff ziehen: verschieben. Anklicken: drehen.", C.white)
	help:SetPoint("BOTTOM", 0, 66) help:SetAlpha(0.9)
	local drag -- gezogenes Schiff: Nummer, Abstand des Griffs vom Bug, Startplatz
	local mix = UI.Button(setup, 126, 42, "Zufällig", "glass", nil, function() drag = nil list = ns.RandomFleet() refresh() ns.Sound("place") end, 13)
	mix:SetPoint("LEFT", 2, 0)
	local go = UI.Button(setup, 126, 42, "Bereit!", "gold", nil, function() drag = nil ready = true refresh() end, 15)
	go:SetPoint("RIGHT", -2, 0)

	refresh = function()
		local m = ns.matches.schiff
		if not m or not list then return end
		local placing = not m.fleet[1]
		setup:SetShown(placing) help:SetShown(placing and not ready) info:SetShown(not placing)
		mix:Enable2(not ready) go:Enable2(not ready)
		go:Text(ready and "Warte ..." or "Bereit!")
		if placing then
			local on = {}
			for k, s in ipairs(list) do
				for n = 0, ns.SHIPS[k] - 1 do on[s[1] + (s[2] == "h" and n or n * 8)] = true end
			end
			big:Draw({}, on)
			for _, b in ipairs(big.cells) do b.over:Hide() end
			if drag then
				local s = list[drag.k]
				local good = ns.CheckFleet(list) ~= nil
				for _, i in ipairs(ns.ShipCells(s[1], s[2], ns.SHIPS[drag.k]) or {}) do
					local o = big.cells[i].over
					o:SetVertexColor(good and 0.3 or 1, good and 1 or 0.2, good and 0.4 or 0.15, 0.4)
					o:Show()
				end
			end
			-- wer schon fertig ist, dessen Flotte geht raus, sobald er am Zug ist
			if ready and m.state == "play" and m.turn == 1 and GetTime() >= (m.wait or 0) then ns.Play("schiff", ns.FleetMove(m, list)) end
			return
		end
		local over = m.state == "over"
		big:Draw(m.shots[1], over and m.fleet[2] and m.fleet[2].cells or nil)
		small:Draw(m.shots[2], m.fleet[1].cells)
		local function left(g)
			local t = {}
			for k, s in ipairs(g and g.ships or {}) do if s.left > 0 then t[#t + 1] = ns.SHIPS[k] end end
			return #t == 0 and "nichts mehr" or #t .. (#t == 1 and " Schiff (" or " Schiffe (") .. table.concat(t, ", ") .. ")"
		end
		own:SetText(left(m.fleet[1]))
		foe:SetText(m.fleet[2] and left(m.fleet[2]) or "stellt noch auf ...")
	end
	-- Feld unter der Maus, auch außerhalb des Bretts (dann der nächste Rand)
	local function under()
		local s = big:GetEffectiveScale()
		local x, y = GetCursorPosition()
		local mx, my = big:GetCenter()
		local c = math.floor((x / s - mx) / 25 + 4)
		local r = math.floor((my - y / s) / 25 + 4)
		return math.max(0, math.min(7, r)), math.max(0, math.min(7, c))
	end
	local function turn(d)
		-- um das angeklickte Teil drehen, notfalls so weit rücken, bis es passt
		local s, len = list[d.k], ns.SHIPS[d.k]
		local old = { s[1], s[2] }
		local dir = old[2] == "h" and "v" or "h"
		for off = 0, 7 do
			for _, sign in ipairs({ 1, -1 }) do
				local r = d.r - (dir == "v" and d.grab or 0) + (dir == "v" and off * sign or 0)
				local c = d.c - (dir == "h" and d.grab or 0) + (dir == "h" and off * sign or 0)
				if r >= 0 and c >= 0 and r + (dir == "v" and len or 1) <= 8 and c + (dir == "h" and len or 1) <= 8 then
					list[d.k] = { r * 8 + c + 1, dir }
					if ns.CheckFleet(list) then ns.Sound("place") return end
				end
			end
		end
		list[d.k] = old
		ns.Fire("NOTICE", "Hier ist kein Platz zum Drehen.")
	end
	for i, b in ipairs(big.cells) do
		b:SetScript("OnMouseDown", function(_, btn)
			local m = ns.matches.schiff
			if btn ~= "LeftButton" or not m or m.state ~= "play" or m.fleet[1] or ready or not list then return end
			local g = ns.CheckFleet(list)
			local k = g and g.cells[i]
			if not k then return end
			local grab = 0
			for n, c in ipairs(g.ships[k].cells) do if c == i then grab = n - 1 end end
			drag = { k = k, grab = grab, r = math.floor((i - 1) / 8), c = (i - 1) % 8, from = { list[k][1], list[k][2] } }
			ns.Sound("tap")
			refresh()
		end)
	end
	local function follow()
		if not list or ready then drag = nil return end
		local r, c = under()
		local s, len = list[drag.k], ns.SHIPS[drag.k]
		if r ~= drag.r or c ~= drag.c then drag.moved = true end
		if drag.moved then
			local h = s[2] == "h"
			r = math.max(0, math.min(h and 7 or 8 - len, r - (h and 0 or drag.grab)))
			c = math.max(0, math.min(h and 8 - len or 7, c - (h and drag.grab or 0)))
			local p = r * 8 + c + 1
			if p ~= s[1] then list[drag.k] = { p, s[2] } refresh() end
		end
		if not IsMouseButtonDown("LeftButton") then
			local d = drag
			drag = nil
			if not d.moved then turn(d)
			elseif ns.CheckFleet(list) then ns.Sound("place")
			else
				list[d.k] = d.from
				ns.Fire("NOTICE", "Da liegt schon ein Schiff.")
			end
			refresh()
		end
	end
	local acc = 0
	bd:SetScript("OnUpdate", function(_, dt) if drag then follow() end acc = acc + dt if acc > 0.3 then acc = 0 if ready then local m = ns.matches.schiff if m and not m.fleet[1] then refresh() end end end end)
	function bd:Reset() list, ready, drag = ns.RandomFleet(), false, nil big.boom:Stop() small.boom:Stop() refresh() end
	function bd:Place(m, who, i)
		refresh()
		if i.placed then return end
		local vis = UI.Visible("schiff")
		if vis then ns.Sound(i.hit and "fall" or "clack") end
		local f = who == 1 and big or small
		local x, y = f:At(i.cell)
		if i.hit then
			f.boom:Fire(x, y, (who == 1 and 120 or 60) * (i.sunk and 1.6 or 1))
			f.bits:Burst(x, y, who == 1 and 16 or 6, UI.FX.splash) f.bits:Burst(x, y, i.sunk and 6 or 2, UI.FX.fume)
			if vis then UI.Shake() end
		else f.bits:Burst(x, y, who == 1 and 16 or 6, UI.FX.drop) end
		if i.sunk and who == 1 then ns.Fire("NOTICE", "Schiff versenkt!") elseif i.sunk and vis then ns.Fire("NOTICE", m.oppName .. " hat dein Schiff versenkt.") end
	end
	function bd:Refresh() refresh() end
	function bd:Prompt(m)
		if not m.fleet[1] then return "Stell deine Flotte auf" end
		if not m.fleet[2] then return m.oppName .. " stellt auf ..." end
		return m.mode == "t" and "Feuer! Treffer: nochmal" or "Feuer frei!"
	end
	return bd
end

---------------------------------------------------------------- Kniffel
-- src: woher das Brett seine Partie bekommt. Ohne: die Partie zu zweit, sonst eine Runde (UI_Round.lua)
function UI.Boards.kniffel(tab, src)
	src = src or { key = "kniffel", get = function() return ns.matches.kniffel end, play = function(mv) ns.Play("kniffel", mv) end }
	local fade = "dicetable" .. src.key
	local bd = UI.Frame(tab, 272, 292)
	bd:SetPoint("TOP", 0, src.y or -146)
	local dice, keep, holds, shown = {}, {}, {}, nil
	local refresh
	local busy = false
	local function mine() local m = src.get() return m and m.state == "play" and m.turn == 1 and GetTime() >= (m.wait or 0) and m or nil end
	local BIG, SMALL = 38, 29 -- Würfelkante auf dem Tisch und in der Reihe
	for i = 1, 5 do
		local b = UI.Frame(bd, 46, 46, "Button")
		b:SetPoint("TOP", (i - 3) * 52, 0)
		b.glow = UI.Tex(b, "glow", "BACKGROUND", 0, C.gold, 1) b.glow:SetBlendMode("ADD") b.glow:SetSize(82, 82) b.glow:SetPoint("CENTER") b.glow:Hide()
		b.t = UI.Die(b, SMALL) b.t:SetPoint("CENTER")
		b.v = 1
		b:SetScript("OnClick", function()
			if not mine() or busy or #holds >= 2 then return end
			keep[i] = not keep[i]
			ns.Sound("tap")
			refresh()
		end)
		dice[i] = b
	end
	-- Der Würfeltisch legt sich zum Werfen über den Zettel
	local T = UI.DiceTable(bd, 280, 300, BIG, 5)
	T:SetPoint("CENTER")
	T:SetFrameLevel(bd:GetFrameLevel() + 7)
	T:Bounds(90) -- darüber liegen die festgehaltenen
	T:Hide()
	local cap = UI.Frame(T, 280, 30) cap:SetPoint("BOTTOM", 0, 6) cap:SetFrameLevel(T:GetFrameLevel() + 9)
	local capShade = UI.Tex(cap, "glow", "BACKGROUND", 0, 0, 0, 0, 0.85) capShade:SetSize(260, 52) capShade:SetPoint("CENTER")
	local capText = UI.Text(cap, 13, "", C.white, UI.DISPLAY) capText:SetPoint("CENTER")
	local SPOTS = { { -88, -18 }, { 0, -4 }, { 88, -22 }, { -46, -78 }, { 48, -84 } } -- von hinten nach vorn
	local run, order, wait = 0, {}, nil
	local loose -- Nachwurf, der noch geworfen werden muss
	local function slot(i) return (i - 3) * 52, 123 - 0.5 * 0.5592 * SMALL, SMALL / BIG end
	-- Würfel in die Luft. Liegen bleiben alle, die nicht in moving stehen.
	local function float(who, moving, lift)
		run = run + 1
		busy, loose = true, nil
		UI.Stop(fade)
		T:Clear() T:SetAlpha(1) T:Show()
		order = { 1, 2, 3, 4, 5 }
		for i = 5, 2, -1 do local k = math.random(i) order[i], order[k] = order[k], order[i] end
		-- order[p]: welcher Würfel auf Platz p liegt, hintere Plätze zuerst gezeichnet
		for p, i in ipairs(order) do
			local x, y, s = slot(i)
			T.dice[p].flip = p == 1 or p == 4 or (p == 2 and math.random(2) == 1)
			if moving[i] then
				if lift then T.dice[p].v = dice[i].v end
				T:Hover(p, who, SPOTS[p][1], SPOTS[p][2], 0.3, lift and { x, y, s } or nil)
			else T.dice[p].flip = dice[i].t.flip T:Park(p, who, dice[i].v, x, y, s) end
		end
	end
	local function throw(who, target, moving, text, aim)
		local id, left = run, 0
		capText:SetText(text or "") UI.Fit(capText, 256, 13, UI.DISPLAY)
		cap:SetShown(text ~= nil)
		for i = 1, 5 do if moving[i] then left = left + 1 end end
		local function landed()
			left = left - 1
			if left > 0 or id ~= run then return end
			C_Timer.After(0.4, function()
				if id ~= run then return end
				for p, i in ipairs(order) do
					local b = dice[i]
					if moving[i] then
						b.v, b.t.flip = target[i], T.dice[p].flip
						T:Glide(p, slot(i))
					end
					b.t:Set(b.v) b.t:Tint(who)
				end
				C_Timer.After(0.36, function()
					if id ~= run then return end
					cap:Hide()
					UI.Tween(fade, 0.2, 1, 0, function(v) T:SetAlpha(v) end, "out", function() T:Hide() T:Clear() end)
					busy = false
					refresh()
				end)
			end)
		end
		local n = 0
		for p, i in ipairs(order) do
			if moving[i] then
				if aim then T:Toss(p, target[i], aim, landed) else T:Throw(p, target[i], n * 0.055, landed) end
				n = n + 1
			end
		end
		if n == 0 then left = 1 landed() end
	end
	local ALL = { true, true, true, true, true }
	T.can = function()
		if loose then return mine() == loose.m and loose.list or nil end
		return wait and mine() == wait and { 1, 2, 3, 4, 5 } or nil
	end
	T.onThrow = function(aim)
		if loose then
			if mine() ~= loose.m then return end
			local r = loose
			loose = nil
			throw(1, r.target, r.moving, nil, aim)
			return
		end
		if not wait or not mine() then return end
		local m = wait
		wait = nil
		if src.get() == m then throw(1, ns.Dice(m, m.moves + 1, holds), ALL, nil, aim) end
	end
	-- Die losen Würfel steigen auf und warten wie beim ersten Wurf. hand: gleich in die Hand
	local function reroll(hand)
		local m = mine()
		if not m or busy or #holds >= 2 then return end
		local h, moving = {}, {}
		for i = 1, 5 do h[i] = keep[i] and "1" or "0" moving[i] = not keep[i] end
		holds[#holds + 1] = table.concat(h)
		local all = true
		for i = 1, 5 do all = all and not moving[i] end
		if all then holds[#holds] = nil ns.Fire("NOTICE", "Alle Würfel sind festgehalten.") return end
		local target = ns.Dice(m, m.moves + 1, holds)
		float(1, moving, true)
		loose = { m = m, target = target, moving = moving, list = {} }
		for p, i in ipairs(order) do if moving[i] then loose.list[#loose.list + 1] = p end end
		capText:SetText(UI.DICETIP) UI.Fit(capText, 256, 13, UI.DISPLAY) cap:Show()
		if hand then T:Grab(loose.list) end
		refresh()
	end
	-- Knopf kurz: Würfel schweben. Knopf halten: Würfel gleich in die Hand
	local since, grabbed
	local again = UI.Button(bd, 190, 36, "Würfeln", "gold", nil, function() if grabbed then grabbed = nil return end reroll() end, 14)
	again:HookScript("OnMouseDown", function(_, button) grabbed = nil since = button == "LeftButton" and again:IsEnabled() and GetTime() or nil end)
	again:HookScript("OnMouseUp", function() since = nil end)
	again:HookScript("OnHide", function() since = nil end)
	again:SetScript("OnUpdate", function()
		if not since then return end
		if not IsMouseButtonDown("LeftButton") then since = nil return end
		if GetTime() - since >= 0.15 then since, grabbed = nil, true again.face:SetPoint("CENTER", 0, 0) reroll(true) end
	end)
	again:SetPoint("TOP", 0, -52)
	local hint = UI.Text(bd, 10.5, "", C.white) hint:SetPoint("TOP", 0, -92) hint:SetAlpha(0.8)

	local ask
	local rows = {}
	for c = 1, 13 do
		local b = UI.Frame(bd, 134, 25, "Button")
		local left = c <= 7
		b:SetPoint("TOPLEFT", left and 0 or 138, -108 - ((left and c or c - 7) - 1) * 26)
		b.bg = UI.Slice(b, 7, C.black, 0.3)
		b.hot = UI.Tex(b, nil, "BORDER", 0, C.white, 0.16) b.hot:SetPoint("TOPLEFT", 3, -3) b.hot:SetPoint("BOTTOMRIGHT", -3, 3) b.hot:Hide()
		b.n = UI.Text(b, 10.5, ns.CATS[c], C.white, UI.TEXT, "LEFT") b.n:SetPoint("LEFT", 8, 0)
		b.me = UI.Text(b, 12, "", C.gold, UI.TEXT, "RIGHT") b.me:SetPoint("RIGHT", -34, 0)
		b.op = UI.Text(b, 10.5, "", C.white, UI.TEXT, "RIGHT") b.op:SetPoint("RIGHT", -9, 0) b.op:SetAlpha(0.65)
		b:SetScript("OnEnter", function() local m = mine() b.hot:SetShown(m and m.card[1][c] == nil or false) end)
		b:SetScript("OnLeave", function() b.hot:Hide() end)
		b:SetScript("OnClick", function()
			local m = mine()
			if not m or busy or m.card[1][c] ~= nil then return end
			b.hot:Hide()
			local function go()
				if mine() ~= m or busy or m.card[1][c] ~= nil then return end
				src.play(c .. (#holds > 0 and "." or "") .. table.concat(holds, "."))
			end
			-- null Punkte heißt streichen: erst nachfragen
			if ns.DicePoints(ns.Dice(m, m.moves + 1, holds), c) == 0 then ask(c, go) else go() end
		end)
		rows[c] = b
	end
	local bits = UI.Flying(bd, bd:GetFrameLevel() + 13) bits:SetPoint("CENTER")
	-- Rückfrage vor dem Streichen
	local box = UI.Frame(bd, 272, 292, "Button")
	box:SetPoint("TOP")
	box:SetFrameLevel(bd:GetFrameLevel() + 14)
	box:Hide()
	local dark = UI.Tex(box, nil, "BACKGROUND", 0, 0, 0, 0, 0.6) dark:SetPoint("TOPLEFT", -6, 6) dark:SetPoint("BOTTOMRIGHT", 6, -6)
	local pane = UI.Frame(box, 252, 138) pane:SetPoint("CENTER", 0, 4)
	pane:EnableMouse(true)
	UI.Back(pane, 0)
	UI.Slice(pane, 11, C.white, 1, "BACKGROUND", 2, 0, 0, 0, 0, "panel2")
	local q1 = UI.Text(pane, 16, "", C.gold, UI.DISPLAY) q1:SetPoint("TOP", 0, -18)
	local q2 = UI.Text(pane, 12, "Du bekommst dafür 0 Punkte und\nkannst das Feld nicht mehr nutzen.", C.white) q2:SetWordWrap(true) q2:SetPoint("TOP", 0, -44)
	local yes
	local no = UI.Button(pane, 112, 40, "Zurück", "glass", nil, function() box:Hide() end, 13) no:SetPoint("BOTTOMLEFT", 10, 12)
	local cut = UI.Button(pane, 112, 40, "Streichen", "red", nil, function() box:Hide() if yes then yes() end end, 13) cut:SetPoint("BOTTOMRIGHT", -10, 12)
	box:SetScript("OnClick", function() box:Hide() end)
	ask = function(c, fn)
		yes = fn
		q1:SetText(ns.CATS[c] .. " streichen?") UI.Fit(q1, 226, 16, UI.DISPLAY)
		box:Show()
		ns.Sound("tap")
	end
	local legend = UI.Frame(bd, 134, 25)
	legend:SetPoint("TOPLEFT", 138, -108 - 6 * 26)
	local lt = UI.Text(legend, 10, "", C.gold) lt:SetPoint("CENTER")

	refresh = function()
		local m = src.get()
		if not m then return end
		local me = mine()
		-- neuer eigener Zug: die Würfel schweben, bis man klickt
		if me and shown ~= m.moves + 1 then
			shown = m.moves + 1
			keep, holds, wait = {}, {}, m
			float(1, ALL)
			capText:SetText(UI.DICETIP) UI.Fit(capText, 256, 13, UI.DISPLAY) cap:Show()
		end
		local d = me and not busy and ns.Dice(m, m.moves + 1, holds)
		for c, b in ipairs(rows) do
			local v = m.card[1][c]
			local open = v == nil and d
			b.me:SetText(v or (open and ns.DicePoints(d, c)) or "")
			b.me:SetAlpha(open and 0.55 or 1)
			local col = open and C.green or C.gold
			b.me:SetTextColor(col[1], col[2], col[3], 1)
			b.op:SetText(m.card[2][c] or "-")
		end
		for i, b in ipairs(dice) do b.glow:SetShown(me and keep[i] or false) end
		again:Enable2(me and not busy and #holds < 2 or false)
		again:Text(#holds >= 2 and "Feld auswählen" or "Nochmal würfeln (" .. (2 - #holds) .. ")")
		hint:SetText(me and (#holds >= 2 and "Tipp auf ein Feld, um die Punkte einzutragen" or "Würfel antippen, die liegen bleiben sollen") or "")
		lt:SetText(m.mode == "k" and "Runde " .. (m.nr or math.min(7, math.floor(m.moves / 2) + 1)) .. " von 7" or "Bonus: " .. math.min(63, m.upper[1]) .. " / 63")
	end
	local acc = 0
	bd:SetScript("OnUpdate", function(_, dt) acc = acc + dt if acc > 0.25 then acc = 0 local m = mine() if m and shown ~= m.moves + 1 then refresh() end end end)
	function bd:Reset()
		box:Hide()
		shown, keep, holds, busy, wait, loose = nil, {}, {}, false, nil, nil
		run = run + 1
		UI.Stop(fade)
		T:Clear() T:Hide()
		refresh()
	end
	function bd:Place(m, who, info)
		box:Hide()
		keep = {}
		if who == 2 then
			float(2, ALL, true)
			local id = run
			C_Timer.After(0.5, function() if id == run then throw(2, info.dice, ALL, m.oppName .. " würfelt") end end)
			C_Timer.After(2.3, function() if src.get() == m then ns.Fire("NOTICE", m.oppName .. ": " .. ns.CATS[info.cat] .. ", " .. info.pts .. " Punkte" .. (info.bonus and " und 35 Bonus" or "")) end end)
		elseif info.bonus then ns.Fire("NOTICE", "Bonus: 35 Punkte extra!") end
		local function stars() if info.pts >= 25 then bits:Burst(0, 40, info.pts >= 40 and 34 or 16, UI.FX.star) end end
		if who == 1 then stars() else C_Timer.After(2.3, function() if src.get() == m then stars() end end) end
		if info.pts >= 25 and UI.Visible(src.key) then ns.Sound("gem") elseif UI.Visible(src.key) then ns.Sound("place") end
		refresh()
	end
	function bd:Refresh() refresh() end
	function bd:Prompt() return "Du bist dran" end
	return bd
end

---------------------------------------------------------------- Welpen-Flug
function UI.Boards.flug(tab)
	local BW, BH, WX, R = 256, 284, 62, 13
	local GAP, STEP, COL = 92, 138, 42
	local bd = UI.Frame(tab, BW, BH, "Button")
	bd:SetPoint("TOP", 0, -146)
	UI.Slice(bd, 11, C.white, 1, "BACKGROUND", -2, -6, -6, -6, -6, "panel2")
	local view = UI.Frame(bd, BW, BH)
	view:SetPoint("CENTER")
	view:SetClipsChildren(true)
	-- Himmel und Berge ziehen vorbei, die Berge davor schneller: je zwei gleiche Bilder nebeneinander
	local far, near = {}, {}
	for i = 1, 2 do
		far[i] = UI.Tex(view, "st_himmel", "BACKGROUND", 0) far[i]:SetSize(BH + 1, BH)
		near[i] = UI.Tex(view, "st_berge", "BACKGROUND", 2) near[i]:SetSize(BH + 1, BH)
	end
	local function scroll(x)
		for i = 1, 2 do
			far[i]:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", (i - 1) * BH - x * 0.06 % BH, 0)
			near[i]:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", (i - 1) * BH - x * 0.35 % BH, -46)
		end
	end
	scroll(0)
	local stars = {}
	for i = 1, 26 do
		local t = UI.Tex(view, "p_ember", "BACKGROUND", 1) t:SetBlendMode("ADD")
		local z = 3 + i % 4 * 2
		t:SetSize(z, z)
		stars[i] = { t = t, x = math.random() * BW, y = math.random() * BH, v = 12 + z * 5 }
	end
	UI.OnStyle(function(s) for _, b in ipairs(stars) do b.t:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], 0.7) end end)
	local pillars = {}
	for i = 1, 3 do
		local p = { top = UI.Frame(view, COL, 300), bot = UI.Frame(view, COL, 300) }
		for k, f in pairs(p) do
			-- das Bild ist oben etwas breiter als die Säule, der Schaft so breit wie COL
			local t = UI.Tex(f, "st_saeule", "ARTWORK") t:SetSize(COL / 0.8, 300) t:SetPoint("CENTER")
			t:SetTexCoord(0, 1, k == "top" and 0.71 or 0, k == "top" and 0 or 0.71)
		end
		pillars[i] = p
	end
	bd.pillars = pillars
	local whelp = UI.Piece(view, R * 2 + 12, "welpe")
	whelp:SetFrameLevel(view:GetFrameLevel() + 6)
	bd.whelp = whelp
	local over = UI.Frame(bd, BW, BH)
	over:SetPoint("CENTER")
	over:SetFrameLevel(view:GetFrameLevel() + 9)
	over.ground = "dark" -- vor dem Nachthimmel, in jedem Style
	local num = UI.Text(over, 34, "", C.white, UI.DISPLAY) num:SetPoint("TOP", 0, -14)
	local msg = UI.Text(over, 19, "", C.gold, UI.DISPLAY) msg:SetPoint("CENTER", 0, 62)
	local sub = UI.Text(over, 12, "", C.white) sub:SetWordWrap(true) sub:SetWidth(220) sub:SetPoint("CENTER", 0, -56)

	local bits = UI.Flying(view, view:GetFrameLevel() + 5) bits:SetPoint("CENTER", view, "BOTTOMLEFT")
	local boom = UI.Boom(view, view:GetFrameLevel() + 8) boom:SetPoint("CENTER", view, "BOTTOMLEFT")
	local TRAIL = { tex = "p_ember", add = true, size = 11, speed = 14, life = 0.6, wide = 6, high = 8, col = { 1, 0.7, 0.35 } }
	local run -- laufender Flug: y, v, x (Strecke), n (geschaffte Säulen), t
	local time = 0
	local way = 0 -- wie weit die Landschaft schon gezogen ist
	local function mine() local m = ns.matches.flug return m and m.state == "play" and m.turn == 1 and GetTime() >= (m.wait or 0) and m or nil end
	local function gapAt(m, i) return 62 + ns.FlightGap(m, math.floor(m.moves / 2) + 1, i) * (BH - 124) end
	local function width(i) return math.max(72, GAP - i * 0.6) end
	local function place(m)
		local x = run and run.x or 0
		whelp:ClearAllPoints()
		whelp:SetPoint("CENTER", view, "BOTTOMLEFT", WX, run and run.y or BH / 2 + math.sin(time * 3) * 6)
		local first = math.max(1, math.floor((x - 60) / STEP))
		for k = 0, 2 do
			local i = first + k
			local p = pillars[i % 3 + 1]
			local px = WX + 170 + (i - 1) * STEP - x
			local on = m ~= nil and run ~= nil and px > -COL and px < BW + COL
			p.top:SetShown(on) p.bot:SetShown(on)
			if on then
				local g, w = gapAt(m, i), width(i)
				p.top:ClearAllPoints() p.top:SetPoint("BOTTOM", view, "BOTTOMLEFT", px, g + w / 2)
				p.bot:ClearAllPoints() p.bot:SetPoint("TOP", view, "BOTTOMLEFT", px, g - w / 2)
			end
		end
	end
	local function crash(m)
		local n = run.n
		run.dead = 0.6
		ns.Sound("fall")
		UI.Shake()
		boom:Fire(WX, run.y, 150) bits:Burst(WX, run.y, 20, UI.FX.blast)
		C_Timer.After(0.6, function()
			run = nil
			if ns.matches.flug == m and m.state == "play" then ns.Play("flug", tostring(n)) end
		end)
	end
	local function step(m, dt)
		run.t = run.t + dt
		local speed = 100 + math.min(70, run.n * 2.2)
		run.x = run.x + speed * dt
		run.v = run.v - 640 * dt
		run.y = run.y + run.v * dt
		if run.y < R or run.y > BH + 20 then crash(m) return end
		for i = math.max(1, run.n), run.n + 2 do
			local px = WX + 170 + (i - 1) * STEP - run.x
			if math.abs(px - WX) < COL / 2 + R - 4 then
				local g, w = gapAt(m, i), width(i)
				if run.y + R - 3 > g + w / 2 or run.y - R + 3 < g - w / 2 then crash(m) return end
			end
			if i == run.n + 1 and px < WX - COL / 2 then
				run.n = i
				num:SetText(run.n)
				ns.Sound("gem") bits:Burst(WX, run.y, 8, UI.FX.star)
			end
		end
	end
	bd:SetScript("OnUpdate", function(_, dt)
		dt = math.min(dt, 0.06)
		time = time + dt
		local m = ns.matches.flug
		if not m then return end
		if run and not run.dead then
			-- kleine feste Schritte, damit der Flug auf jedem Rechner gleich ist
			run.rest = run.rest + dt
			while run and not run.dead and run.rest >= 1 / 120 do run.rest = run.rest - 1 / 120 step(m, 1 / 120) end
		end
		way = way + (run and not run.dead and 110 or run and 0 or 24) * dt scroll(way)
		if run and not run.dead and math.random() < dt * 40 then bits:Burst(WX - 12, run.y, 1, TRAIL) end
		for _, b in ipairs(stars) do
			b.x = b.x - (run and not run.dead and b.v * 1.6 or b.v * 0.4) * dt
			if b.x < -6 then b.x, b.y = BW + 6, math.random() * BH end
			b.t:ClearAllPoints()
			b.t:SetPoint("CENTER", view, "BOTTOMLEFT", b.x, b.y)
		end
		if not run then
			local me = mine()
			local who, best = bd.who, bd.best
			msg:SetText(m.state ~= "play" and "" or me and "Klick zum Losfliegen" or m.turn == 1 and "" or m.oppName .. " fliegt ...")
			UI.Fit(msg, 230, 17, UI.DISPLAY)
			local l = m.lastRun
			sub:SetText(m.state ~= "play" and "" or (l and (l.who == 1 and "Dein letzter Flug: " or m.oppName .. " kam auf ") .. l.n .. " Säulen\n" or "Klicken hebt deinen Welpen an.\nWeich den Säulen aus!\n")
				.. (who and "Gildenrekord: " .. best .. " von " .. ns.Short(who) or ""))
		end
		place(m)
	end)
	bd:SetScript("OnMouseDown", function()
		local m = mine()
		if not m then return end
		if not run then
			run = { y = BH / 2, v = 190, x = 0, n = 0, t = 0, rest = 0 }
			num:SetText("0") msg:SetText("") sub:SetText("")
			ns.Sound("swoosh")
		elseif not run.dead then
			run.v = 212 bits:Burst(WX - 8, run.y - 6, 4, UI.FX.pop)
			ns.Sound("tap")
		end
	end)
	local function best() bd.who, bd.best = ns.BestFlight() end
	function bd:Reset() run = nil boom:Stop() num:SetText("") best() end
	function bd:Place() num:SetText("") best() end
	function bd:Prompt(m)
		local l = m.lastRun
		return l and l.who == 2 and m.moves % 2 == 1 and "Schlag " .. l.n .. " Säulen!" or "Flieg so weit du kannst"
	end
	return bd
end
