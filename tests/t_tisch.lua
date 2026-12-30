-- Der Würfeltisch mit der echten Oberfläche: greifen, wackeln, werfen
local W, Client = ...
local SY = math.sin(math.rad(56))
local w, c -- ein Client für alle Tests, das Laden dauert

local function tisch(count, edge, spots)
	if not c then w = W.New() c = Client.New(w, "Anna", { ui = true }) w:Run(1) end
	c.down, c.mx, c.my = false, 0, 0
	local t = c.ns.UI.DiceTable(c.env.UIParent, 280, 300, edge, count)
	t:Show()
	local log = { landed = 0, throws = 0, drops = 0 }
	local all = {}
	for i = 1, count do all[i] = i t:Hover(i, 1, spots[i][1], spots[i][2], 0.3) end
	t.can = function() return not log.used and all or nil end
	t.onDrop = function() log.drops = log.drops + 1 end
	t.onThrow = function(aim)
		log.throws, log.aim, log.used = log.throws + 1, aim, true
		for i = 1, count do
			local fn = function() log.landed = log.landed + 1 end
			if aim then t:Toss(i, i, aim, fn) else t:Throw(i, i, 0, fn) end
		end
	end
	return t, log
end
local FIVE = { { -88, -18 }, { 0, -4 }, { 88, -22 }, { -46, -78 }, { 48, -84 } }
local function press(t, x, y) c.mx, c.my, c.down = x, y, true t:Fire("OnMouseDown", "LeftButton") end
local function release(t) c.down = false t:Fire("OnMouseUp", "LeftButton") end
local function shake(n) for i = 1, n do c.mx, c.my = math.sin(i) * 60, math.cos(i * 1.3) * 30 w:Run(0.05) end end
local function gap(a, b, px) return math.sqrt(((a.x - b.x) / px) ^ 2 + ((a.y - b.y) / px / SY) ^ 2) end

local TESTS = {
	["halten, wackeln, loslassen: ein Wurf, alle liegen im Feld"] = function(T)
		for seed = 1, 20 do
			math.randomseed(seed)
			local t, log = tisch(5, 38, FIVE)
			t:Bounds(90)
			press(t, 0, -20) w:Run(0.2)
			T.ok(t.held, "in der Hand")
			for i = 1, 5 do T.eq(t.dice[i].mode, "hand") end
			shake(12)
			release(t)
			T.eq(t.held, false) T.eq(log.throws, 1) T.ok(log.aim, "Richtung")
			w:Run(c.ns.TOSS_MAX)
			T.eq(log.landed, 5) T.eq(log.throws, 1)
			for i, d in ipairs(t.dice) do
				T.eq(d.mode, "rest") T.eq(d.v, i) T.eq(d.frame, 59) T.eq(d.shown, i)
				T.ok(math.abs(d.x) <= 135 - 18 and d.y >= -145 + 15 and d.y <= 90 - 15, "im Feld: " .. d.x .. " / " .. d.y)
				for k = 1, i - 1 do T.ok(gap(d, t.dice[k], 38) >= 1.15, "Abstand " .. gap(d, t.dice[k], 38)) end
			end
		end
	end,
	["kurzer Klick wirft wie bisher auf den Platz"] = function(T)
		local t, log = tisch(5, 38, FIVE)
		press(t, 0, 0) w:Run(0.05) release(t)
		T.eq(log.throws, 1) T.eq(log.aim, nil)
		w:Run(2)
		T.eq(log.landed, 5)
		for i, d in ipairs(t.dice) do T.eq(d.x, FIVE[i][1]) T.eq(d.y, FIVE[i][2]) end
	end,
	["Taste los ohne OnMouseUp gilt als Loslassen"] = function(T)
		local t, log = tisch(5, 38, FIVE)
		press(t, 0, 0) w:Run(0.3) c.down = false w:Run(0.05)
		T.eq(log.throws, 1) T.eq(t.held, false)
		t:Fire("OnMouseUp", "LeftButton") w:Run(3)
		T.eq(log.throws, 1) T.eq(log.landed, 5)
	end,
	["Handy zu mit Würfeln in der Hand: sie schweben wieder"] = function(T)
		local t, log = tisch(5, 38, FIVE)
		press(t, 0, 0) w:Run(0.3) t:Hide()
		T.eq(t.held, false) T.eq(log.throws, 0) T.eq(log.drops, 1)
		for i, d in ipairs(t.dice) do T.eq(d.mode, "hover") T.eq(d.x, FIVE[i][1]) end
		t:Show() c.down = false w:Run(1)
		T.eq(log.throws, 0)
		press(t, 0, 0) w:Run(0.3) release(t) w:Run(3)
		T.eq(log.throws, 1) T.eq(log.landed, 5)
	end,
	["Tisch räumen mit Würfeln in der Hand"] = function(T)
		local t, log = tisch(5, 38, FIVE)
		press(t, 0, 0) w:Run(0.3) t:Clear() w:Run(0.2) release(t) w:Run(3)
		T.eq(t.held, false) T.eq(log.throws, 0) T.eq(log.drops, 0)
		for _, d in ipairs(t.dice) do T.eq(d.mode, "off") end
	end,
	["nicht dran und rechte Taste: nichts passiert"] = function(T)
		local t, log = tisch(5, 38, FIVE)
		t.can = function() end
		press(t, 0, 0) w:Run(0.3) release(t)
		t.can = function() return { 1 } end
		c.down = true t:Fire("OnMouseDown", "RightButton") w:Run(0.3) release(t)
		T.eq(log.throws, 0)
		for _, d in ipairs(t.dice) do T.eq(d.mode, "hover") end
	end,
	["Maus weit weg: Würfel bleiben über dem Tisch"] = function(T)
		local t = tisch(5, 38, FIVE)
		press(t, 0, 0) w:Run(0.2) c.mx, c.my = 900, -700 w:Run(1)
		T.ok(t.held)
		for _, d in ipairs(t.dice) do T.ok(math.abs(d.point[4]) <= 135 and math.abs(d.point[5]) <= 145, d.point[4] .. " / " .. d.point[5]) end
		release(t) w:Run(3)
	end,
	["Würfel kommen in die Hand, ohne zu springen"] = function(T)
		local t = tisch(5, 38, FIVE)
		w:Run(0.3)
		press(t, 100, 60)
		local old = {}
		for i, d in ipairs(t.dice) do old[i] = { d.point[4], d.point[5] } end
		for _ = 1, 40 do
			t:Step(1 / 60) w.now = w.now + 1 / 60
			for i, d in ipairs(t.dice) do
				T.ok(math.abs(d.point[4] - old[i][1]) < 60 and math.abs(d.point[5] - old[i][2]) < 60, "Sprung")
				old[i] = { d.point[4], d.point[5] }
			end
		end
		release(t) w:Run(3)
	end,
	["Wurf ohne Abnehmer: Würfel schweben wieder"] = function(T)
		local t = tisch(5, 38, FIVE)
		t.onThrow = function() end
		press(t, 0, 0) w:Run(0.3) release(t) w:Run(0.1)
		for _, d in ipairs(t.dice) do T.eq(d.mode, "hover") end
	end,
	["vordere Würfel liegen oben"] = function(T)
		local t = tisch(5, 38, FIVE)
		local lv = {}
		for i, d in ipairs(t.dice) do lv[d] = 2 + i d.SetFrameLevel = function(o, n) lv[o] = n end end
		press(t, 0, 0) w:Run(0.3) shake(5) release(t) w:Run(3)
		for i, a in ipairs(t.dice) do for k, b in ipairs(t.dice) do if a.y < b.y - 0.01 then T.ok(lv[a] > lv[b], "Würfel " .. i .. " vor " .. k) end end end
	end,
	["der andere wirft, während ich halte: meine Hand bleibt voll"] = function(T)
		for _, aim in ipairs({ "30.10", "" }) do
			local t, log = tisch(2, 62, { { -66, -52 }, { 66, -52 } })
			t.can = function() return { 1 } end
			t.onThrow = function(a) log.throws = log.throws + 1 t:Toss(1, 4, a) end
			press(t, 0, 0) w:Run(0.3)
			if aim ~= "" then t:Toss(2, 5, aim) else t:Throw(2, 5) end
			w:Run(0.5)
			T.ok(t.held) T.eq(t.dice[1].mode, "hand")
			release(t) w:Run(3)
			T.eq(log.throws, 1) T.eq(t.dice[1].mode, "rest") T.eq(t.dice[2].mode, "rest")
			T.ok(gap(t.dice[1], t.dice[2], 62) >= 1.15)
		end
	end,
	["Greifen von außen: Grab nimmt nur die genannten"] = function(T)
		local t, log = tisch(5, 38, FIVE)
		log.used = true
		t.onThrow = function(aim) log.aim = aim for _, i in ipairs({ 2, 4 }) do t:Toss(i, 6, aim) end end
		c.down = true t:Grab({ 2, 4 })
		T.ok(t.held) T.ok(t:Aim())
		T.eq(t.dice[1].mode, "hover") T.eq(t.dice[2].mode, "hand") T.eq(t.dice[4].mode, "hand")
		w:Run(0.3) c.down = false w:Run(3)
		T.ok(log.aim) T.eq(t.dice[2].mode, "rest") T.eq(t.dice[1].mode, "hover") T.eq(t:Aim(), nil)
	end,
}
-- 100 Würfe, auf fünf Tests verteilt, damit sie gleichzeitig laufen können
for k = 1, 5 do
	TESTS["Platz des anderen bleibt frei (" .. k .. " von 5)"] = function(T)
		local TWO = { { -66, -52 }, { 66, -52 } }
		for seed = k * 20 - 19, k * 20 do
			math.randomseed(seed)
			local t = tisch(2, 62, TWO)
			t:Toss(1, 3, "60.0")
			w:Run(seed % 20 / 10)
			t:Throw(2, 5)
			w:Run(c.ns.TOSS_MAX)
			T.eq(t.dice[1].mode, "rest") T.eq(t.dice[2].mode, "rest") T.eq(t.dice[2].x, 66)
			T.ok(gap(t.dice[1], t.dice[2], 62) >= 1.15, "Abstand " .. gap(t.dice[1], t.dice[2], 62))
		end
	end
end
return TESTS
