-- Stammtisch – UI_Gamble: Tische für Hoher Wurf, Todeswurf und Münzwurf
-- Was fällt, steht im Ablauf der Partie (Gamble.lua) oder kommt mit /roll vom Server. Hier wird es nur gezeigt, und geworfen wird immer von Hand:
-- mit einem Klick oder mit Halten und Loslassen, nie von selbst.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local BW, BH = 268, 288

-- Titel oben, Hinweis unten, beide auf einem weichen Schatten. key: eigener Name für die Bewegung
local function captions(over, key)
	local shade = UI.Smudge(UI.Tex(over, "glow", "BACKGROUND"), 0.8) shade:SetSize(330, 84) shade:SetPoint("CENTER", over, "TOP", 0, -28) shade:Hide()
	local title = UI.Text(over, 20, "", C.gold, UI.DISPLAY) title:SetPoint("CENTER", over, "TOP", 0, -28)
	local tip = UI.Text(over, 11.5, "", C.white) tip:SetPoint("CENTER", over, "BOTTOM", 0, 14)
	local time = 0
	local o = { title = title, tip = tip }
	function o:Say(text, sound)
		title:SetText(text) UI.Fit(title, self.width or 240, self.size or 20, UI.DISPLAY)
		shade:SetShown(text ~= "" and not o.plain)
		UI.Stop(key)
		if not sound then return end
		local _, z = title:GetFont()
		if UI.Visible(o.game) then ns.Sound(sound) end
		UI.Tween(key, 0.4, 0.4, 1, function(v) title:SetFont(UI.DISPLAY, math.max(6, z * v), "") end, "back")
	end
	function o:Tip(text) tip:SetText(text) UI.Fit(tip, 250, 11.5) end
	function o:Step(dt, ready) time = time + dt tip:SetShown(ready) tip:SetAlpha(0.7 + 0.3 * math.sin(time * 4)) end
	return o
end
UI.Captions = captions
local function wins(m) return m.plan.win == (m.host and "h" or "g") and "Du gewinnst!" or m.oppName .. " gewinnt!" end
-- 1 = ich, 2 = der andere
local function side(m, step) return (step.who == "h") == m.host and 1 or 2 end
local function current(game, m, n) return ns.matches[game] == m and m.state == "play" and m.moves == n end
-- Bin ich dran und liegt alles? Dann die Partie
local function turn(game)
	local m = ns.matches[game]
	return m and m.state == "play" and not m.sync and m.turn == 1 and not m.asked and GetTime() >= (m.wait or 0) and m or nil
end

-- Fläche zum Drücken: kurz klicken oder halten und loslassen. shake(an) zeigt, dass man etwas in der Hand hat
local function grab(f, can, shake, throw)
	local grip = ns.Phys.Grip({ can = can, lift = function() shake(true) end, drop = function() shake(false) end,
		toss = function() shake(false) throw() end })
	local function at() local s = f:GetEffectiveScale() local x, y = GetCursorPosition() return x / s, y / s end
	f:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then local x, y = at() grip:Down(x, y, GetTime()) end end)
	f:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then grip:Up(GetTime()) end end)
	f:HookScript("OnHide", function() grip:Cancel() end)
	function grip:Step()
		if not self.at then return end
		local x, y = at()
		self:Move(x, y, GetTime())
		if not IsMouseButtonDown("LeftButton") then self:Up(GetTime()) end
	end
	return grip
end

UI.Grab = grab

---------------------------------------------------------------- Hoher Wurf
-- Eigene Würfel links, die des anderen rechts. Je Variante ein Tisch, weil die Würfel verschieden groß sind.
local SPOTS = { ["1"] = { { -66, -26 }, { 66, -26 } }, ["2"] = { { -92, 6 }, { -40, -42 }, { 40, 6 }, { 92, -42 } } }
function UI.Boards.hoch(tab)
	local bd = UI.Frame(tab, BW, BH)
	bd:SetPoint("TOP", 0, -148)
	local tables, T, spots, per = {}, nil, nil, 1
	local over = UI.Frame(bd, BW, BH) over:SetPoint("CENTER") over.ground = "dark" -- liegt auf dem Würfeltisch
	local cap = captions(over, "hochtitel") cap.game = "hoch"
	cap:Tip(UI.DICETIP)
	local names = {}
	bd.sums = {}
	for i = 1, 2 do
		local x = i == 1 and -66 or 66
		local s = UI.Tex(over, "glow", "BACKGROUND", 0, 0, 0, 0, 0.8) s:SetSize(150, 70) s:SetPoint("CENTER", over, "CENTER", x, -94)
		bd.sums[i] = UI.Text(over, 22, "", C.gold, UI.DISPLAY) bd.sums[i]:SetPoint("CENTER", over, "CENTER", x, -84)
		names[i] = UI.Text(over, 12, "", C.white, UI.DISPLAY) names[i]:SetPoint("CENTER", over, "CENTER", x, -106)
	end
	local round, fell, run = 1, {}, 0
	local function ready()
		local m = turn("hoch")
		if not m or not T then return end
		for k = 1, per do local d = T.dice[k] if d.mode ~= "hover" and d.mode ~= "hand" then return end end
		return m
	end
	local function pick(mode)
		for k, t in pairs(tables) do if k ~= mode then t:Clear() t:Hide() end end
		if not tables[mode] then
			local t = UI.DiceTable(bd, BW, BH, mode == "2" and 44 or 62, #SPOTS[mode])
			t:SetPoint("CENTER")
			t:SetFrameLevel(bd:GetFrameLevel() + 1)
			t:Bounds(84, -62, 0.72) -- darüber steht der Titel, darunter stehen die Summen
			local all = mode == "2" and { 1, 2 } or { 1 }
			t.can = function() return ready() and all or nil end
			t.onThrow = function(aim)
				local m = turn("hoch")
				if not m then return end
				ns.Play("hoch", "w" .. (aim or ""))
				return m.asked and "wait" or nil
			end
			tables[mode] = t
		end
		T, spots, per = tables[mode], SPOTS[mode], #SPOTS[mode] / 2
		over:SetFrameLevel(T:GetFrameLevel() + 12)
		T:Show()
	end
	-- alle Würfel in die Luft, dort warten sie auf ihren Wurf
	local function lift(n)
		run, round, fell = run + 1, n, {}
		for i, p in ipairs(spots) do
			local d = T.dice[i]
			local from = d.mode == "rest" and { d.x, d.y, 1 } or nil
			d.flip = i <= per
			T:Hover(i, i <= per and 1 or 2, p[1], p[2], 0.2, from)
		end
		for i = 1, 2 do bd.sums[i]:SetText("") end
	end
	local function settled(m, r)
		local a, b = m.plan.steps[2 * r - 1], m.plan.steps[2 * r]
		if m.plan.win and r * 2 == #m.plan.steps then
			local w = (m.plan.win == "h") == m.host and 1 or 2
			for k = 1, per do T:Halo((w - 1) * per + k, true) end
			cap:Say(wins(m), w == 1 and "gem" or "place")
			if w == 1 then T.bits:Burst(0, -20, 22, UI.FX.coin) end
			return
		end
		if ns.Gamble.Sum(a.v) ~= ns.Gamble.Sum(b.v) then return end
		cap:Say("Gleichstand!", "draw")
		local id = run
		C_Timer.After(1.2, function()
			if id ~= run or not current("hoch", m, r * 2) then return end
			lift(r + 1)
			cap:Say("Nochmal!")
			ns.Rest(m, r * 2)
		end)
	end
	function bd:Hand() return T end
	function bd:Ready() return ready() ~= nil end
	function bd:Reset(m)
		pick(m.mode)
		T:Clear()
		lift(1)
		cap:Say("")
		names[1]:SetText("Du") names[2]:SetText(m.oppName) UI.Fit(names[2], 118, 12, UI.DISPLAY)
	end
	function bd:Place(m, who, info)
		if info.round ~= round then lift(info.round) end -- der andere ist schon weiter
		if cap.title:GetText() ~= "" then cap:Say("") end
		local id, n, left = run, m.moves, per
		local function landed()
			left = left - 1
			if left > 0 or id ~= run then return end
			fell[who] = true
			bd.sums[who]:SetText(ns.Gamble.Sum(info.v))
			if fell[1] and fell[2] then settled(m, info.round) else ns.Rest(m, n) end
		end
		for k = 1, per do
			local i = (who - 1) * per + k
			if info.aim then T:Toss(i, info.v[k], info.aim, landed) else T:Throw(i, info.v[k], (k - 1) * 0.055, landed) end
		end
	end
	function bd:Prompt() return "Du bist dran" end
	-- der Server hat nicht geantwortet: Würfel zurück an ihren Platz
	function bd:Refresh(m) if T and m and m.srv and not m.asked and not T.held then T.Back() end end
	over:SetScript("OnUpdate", function(_, dt) cap:Step(dt, ready() ~= nil and not T.held) end)
	return bd
end

---------------------------------------------------------------- Todeswurf
-- Totenkopf hinter der Zahl: Je kleiner sie ist, desto deutlicher kommt er heraus. Bei der 1 steht er allein da und es knallt.
function UI.Skull(bd)
	local f = UI.Tex(bd, "st_schaedel", "BORDER", 1) f:SetPoint("CENTER", 0, 10)
	local bits = UI.Flying(bd, bd:GetFrameLevel() + 6) bits:SetPoint("CENTER", 0, 8)
	local boom = UI.Boom(bd, bd:GetFrameLevel() + 5) boom:SetPoint("CENTER", 0, 8)
	local fear, time, dead = 0, 0, false
	-- v: Zahl, top: womit es losging
	function f:Fear(v, top)
		dead = v == 1 fear = dead and 1 or math.max(0, 1 - math.log(v) / math.log(math.max(2, top or 100)))
		bd.num:SetShown(not dead) bd.who:SetShown(not dead) f:Zoom(1)
	end
	function f:Zoom(k) k = k * (dead and 176 or 200) f:SetSize(k, k) end
	function f:Hit()
		if dead then boom:Fire(0, 0, 330) bits:Burst(0, 0, 30, UI.FX.blast) bits:Burst(0, 0, 8, UI.FX.smoke) else bits:Burst(0, 0, 10, UI.FX.pop) end
	end
	function f:Dead() return dead end
	function f:Step(dt)
		time = time + dt
		f:SetAlpha(dead and 1 or 0.08 + 0.42 * fear + (0.03 + 0.08 * fear) * math.sin(time * (2 + 5 * fear)))
		if math.random() < dt * (2 + 12 * fear) then bits:Burst(0, -40, 1, UI.FX.ember) end
	end
	function f:Quiet() boom:Stop() bits:Clear() end
	f:Step(0)
	return f
end
local BIG = 84
function UI.Boards.tod(tab)
	local bd = UI.Frame(tab, BW, BH, "Button")
	bd:SetPoint("TOP", 0, -148)
	UI.Slice(bd, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	local gl = UI.Tex(bd, "glow", "BORDER") gl:SetSize(300, 240) gl:SetPoint("CENTER", 0, 14) gl:SetBlendMode("ADD")
	UI.OnStyle(function(s) gl:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], s.flat and 0.12 or 0.28) end)
	bd.skull = UI.Skull(bd)
	local cap = captions(bd, "todtitel") cap.game = "tod"
	cap:Tip("Klick zum Würfeln, oder halten und loslassen")
	bd.range = UI.Text(bd, 15, "", C.white, UI.DISPLAY) bd.range:SetPoint("CENTER", bd, "TOP", 0, -56)
	bd.num = UI.Text(bd, BIG, "", C.white, UI.DISPLAY)
	bd.who = UI.Text(bd, 13, "", C.white) bd.who:SetPoint("CENTER", bd, "CENTER", 0, -48)
	-- die letzten Würfe, eigene golden
	local chips = {}
	for i = 1, 6 do local t = UI.Text(bd, 13, "", C.white, UI.DISPLAY) t:SetPoint("CENTER", bd, "BOTTOM", (i - 3.5) * 41, 48) chips[i] = t end
	local base, held, size = 0, false, BIG
	local function place(x, y) bd.num:SetPoint("CENTER", bd, "CENTER", x or 0, 8 + (y or 0)) end
	local function scale(v) bd.num:SetFont(UI.DISPLAY, math.max(8, base * v), "") end
	local function number(v)
		bd.num:SetText(v)
		if #tostring(v) ~= size then size = #tostring(v) base = BIG - math.max(0, size - 3) * 16 scale(1) end
	end
	local function color(t, who) local c = who == 1 and C.gold or C.white t:SetTextColor(c[1], c[2], c[3], 1) end
	-- Stand nach n Würfen
	local function draw(m, n)
		local steps = m.plan.steps
		local s = steps[n]
		local v = s and s.v or tonumber(m.mode)
		number(v) scale(1) place()
		bd.skull:Fear(v, tonumber(m.mode))
		bd.range:SetText(v > 1 and "1 bis " .. v or "")
		color(bd.num, s and side(m, s) or 2)
		bd.who:SetText(not s and "Wer die 1 wirft, verliert." or side(m, s) == 1 and "Du" or m.oppName) UI.Fit(bd.who, 240, 13)
		for i, t in ipairs(chips) do
			local q = steps[math.max(0, n - #chips) + i]
			local on = q and math.max(0, n - #chips) + i <= n
			t:SetText(on and q.v or "")
			if on then color(t, side(m, q)) end
		end
	end
	local function ready() return turn("tod") end
	local grip = grab(bd, function() return ready() ~= nil end, function(on) held = on scale(on and 1.08 or 1) if not on then place() end end,
		function() if ready() then ns.Play("tod", "w") end end)
	function bd:Hand() return bd end
	function bd:Ready() return ready() ~= nil end
	function bd:Reset(m)
		grip:Cancel()
		UI.Stop("todwurf") UI.Stop("todpop") bd.skull:Quiet()
		cap:Say("")
		draw(m, 0)
	end
	function bd:Place(m, who, info)
		local n, last, tick = m.moves, nil, 0
		UI.Stop("todpop")
		draw(m, n - 1)
		color(bd.num, who)
		bd.who:SetText(who == 1 and "Du" or m.oppName) UI.Fit(bd.who, 240, 13)
		-- rattert von der letzten Zahl herunter und wird dabei langsamer
		UI.Tween("todwurf", 0.9, 0, 1, function(p)
			local v = math.floor(info.max - (info.max - info.v) * p + 0.5)
			if v == last then return end
			last = v
			number(v)
			if GetTime() - tick >= 0.07 then tick = GetTime() if UI.Visible("tod") then ns.Sound("count") end end
		end, "out", function()
			draw(m, n)
			UI.Tween("todpop", 0.3, 1.35, 1, bd.skull:Dead() and function(v) bd.skull:Zoom(v) end or scale, "out")
			bd.skull:Hit()
			if info.v > 1 then if UI.Visible("tod") then ns.Sound("place") end return end
			cap:Say(wins(m), who == 1 and "lose" or "gem")
			if UI.Visible("tod") then UI.Shake() end
		end)
	end
	function bd:Prompt() return "Du bist dran" end
	bd:SetScript("OnUpdate", function(_, dt)
		grip:Step()
		if held then place(math.random() * 5 - 2.5, math.random() * 5 - 2.5) end
		bd.skull:Step(dt)
		cap:Step(dt, ready() ~= nil and not held)
	end)
	return bd
end

---------------------------------------------------------------- Münzwurf
local COIN, REST = 124, 14
local FACE = { "muenze_k", "muenze_z" }
UI.COINSIDE = { "Kopf", "Zahl" }
function UI.Boards.muenze(tab)
	local bd = UI.Frame(tab, BW, BH, "Button")
	bd:SetPoint("TOP", 0, -148)
	UI.Slice(bd, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	local cap = captions(bd, "muenztitel") cap.game = "muenze"
	bd.title = cap.title
	cap:Tip("Klick zum Werfen, oder halten und loslassen")
	local shade = UI.Smudge(UI.Tex(bd, "glow", "BORDER"), 0.8) shade:SetPoint("CENTER", bd, "CENTER", 0, REST - 62)
	local shine = UI.Tex(bd, "glow", "BORDER", 1, C.gold, 1) shine:SetBlendMode("ADD") shine:SetSize(230, 230) shine:SetPoint("CENTER", bd, "CENTER", 0, REST) shine:SetAlpha(0)
	bd.coin = UI.Tex(bd, FACE[1], "ARTWORK", 1)
	-- wer welche Seite hat, beim Besten aus drei mit Punkten
	local plate = {}
	for i = 1, 2 do
		local p = UI.Frame(bd, 118, 34) p:SetPoint("CENTER", bd, "CENTER", i == 1 and -64 or 64, -96)
		p.bg = UI.Slice(p, 9, C.black, 0.3)
		p.c = UI.Tex(p, FACE[i], "ARTWORK") p.c:SetSize(26, 26) p.c:SetPoint("LEFT", 5, 0)
		p.n = UI.Text(p, 11.5, "", C.white, UI.TEXT, "LEFT") p.n:SetPoint("LEFT", 36, 0)
		p.dots = {}
		for k = 1, 2 do local d = UI.Tex(p, "round", "ARTWORK", 0, C.gold, 1) d:SetSize(8, 8) d:SetPoint("LEFT", 26 + k * 11, -8) p.dots[k] = d end
		plate[i] = p
	end
	local face, held, time = 1, false, 0
	local bits = UI.Flying(bd, bd:GetFrameLevel() + 6) bits:SetPoint("CENTER", bd, "CENTER", 0, REST)
	local function coin(y, open, f)
		if f and f ~= face then face = f bd.coin:SetTexture(ns.PATH .. "Textures\\" .. FACE[f]) end
		local k = 1 + y / 420 -- je höher, desto näher
		bd.coin:SetSize(math.max(3, COIN * k * open), COIN * k)
		bd.coin:SetPoint("CENTER", bd, "CENTER", 0, REST + y)
		local v = 0.88 + 0.12 * open
		bd.coin:SetVertexColor(v, v, v, 1)
		shade:SetSize(150 - y * 0.7, 46 - y * 0.2) shade:SetAlpha(0.8 - y / 160)
	end
	-- Stand nach n Würfen
	local function draw(m, n)
		local s, got = m.plan.steps[n], { 0, 0 }
		for i = 1, n do local v = m.plan.steps[i].v got[v] = got[v] + 1 end
		coin(0, 1, s and s.v or 1)
		for i, p in ipairs(plate) do
			for k, d in ipairs(p.dots) do d:SetShown(m.mode == "3") if got[i] >= k then d:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1) else d:SetVertexColor(1, 1, 1, 0.22) end end
		end
	end
	local function ready() return turn("muenze") end
	local grip = grab(bd, function() return ready() ~= nil end, function(on) held = on if not on then coin(0, 1) end end,
		function() if ready() then ns.Play("muenze", "w") end end)
	function bd:Hand() return bd end
	function bd:Ready() return ready() ~= nil end
	function bd:Reset(m)
		grip:Cancel()
		for _, k in ipairs({ "muenzwurf", "muenzfall", "muenzglanz" }) do UI.Stop(k) end
		shine:SetAlpha(0)
		cap:Say("")
		for i, p in ipairs(plate) do
			p.n:SetText((i == 1) == m.host and "Du" or m.oppName) UI.Fit(p.n, 76, 11.5)
			p.n:ClearAllPoints() p.n:SetPoint("LEFT", 36, m.mode == "3" and 6 or 0)
		end
		draw(m, 0)
	end
	function bd:Place(m, _, info)
		local n = m.moves
		UI.Stop("muenzfall") UI.Stop("muenzglanz") shine:SetAlpha(0)
		cap:Say("")
		draw(m, n - 1)
		local from = face
		local half = 8 + (from == info.v and 0 or 1) -- halbe Drehungen, damit die richtige Seite oben liegt
		if UI.Visible("muenze") then ns.Sound("swoosh") end
		UI.Tween("muenzwurf", 1.1, 0, 1, function(p)
			local a = p * half
			coin(math.sin(p * math.pi) * 54, math.abs(math.cos(a * math.pi)), math.floor(a + 0.5) % 2 == 0 and from or 3 - from)
		end, "linear", function()
			draw(m, n)
			cap:Say(UI.COINSIDE[info.v] .. "!", "gem")
			bits:Burst(0, -20, 14, UI.FX.star) bits:Burst(0, -40, 4, UI.FX.dust)
			UI.Tween("muenzfall", 0.25, 0, 1, function(p) coin(math.sin(p * math.pi) * 7, 1) end, "linear")
			UI.Tween("muenzglanz", 0.6, 0.8, 0, function(v) shine:SetAlpha(v) end, "out")
		end)
	end
	function bd:Prompt() return "Du bist dran" end
	bd:SetScript("OnUpdate", function(_, dt)
		grip:Step()
		time = time + dt
		if held then coin(10 + math.sin(time * 23) * 3, 0.9 + math.sin(time * 31) * 0.1) end
		cap:Step(dt, ready() ~= nil and not held)
	end)
	return bd
end
