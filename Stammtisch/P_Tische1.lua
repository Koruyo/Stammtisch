-- Stammtisch – Gruppenspiele – Tische: Deathroll, Roulette, Meiern
local _, main = ...
local ns, M = main.P, main.UI
local UI, E = ns.UI, ns.E
local S = E.S

---------------------------------------------------------------- Holztisch mit Becher, für Deathroll und Meiern
local function stage(f, w, h)
	local t = M.DiceTable(f, w, h, 40, 0)
	t:Show()
	t.wood:SetTexture(main.PATH .. "Textures\\Runde\\gr_tavernentisch") t.wood:SetVertexColor(1, 1, 1)
	t.wood:SetTexCoord(0, 1, 0, math.min(1, h / w))
	local top = UI.Frame(t, w, h) top:SetPoint("CENTER") top:SetFrameLevel(t:GetFrameLevel() + 4)
	t.over = UI.Frame(t, w, h) t.over:SetPoint("CENTER") t.over:SetFrameLevel(t:GetFrameLevel() + 30)
	t.dies = {}
	t.stage = top
	return t
end
local function dark(f, w, h, y) local s = M.Tex(f, "glow", "BACKGROUND", 0, 0, 0, 0, 0.85) s:SetSize(w, h) s:SetPoint("CENTER", 0, y) end

---------------------------------------------------------------- Deathroll
function UI.Views.death(f)
	local v = {}
	local T = stage(f, 258, 250) T:SetPoint("TOP", 0, -10)
	local over = T.over
	dark(over, 330, 130, 100)
	local cap = UI.Text(over, 12, "Obergrenze", "gold") cap:SetPoint("TOP", 0, -10)
	local num = UI.Text(over, 42, "", "weiss", true) num:SetPoint("CENTER", over, "TOP", 0, -44)
	local odds = UI.Text(over, 11.5, "", "weiss") odds:SetPoint("TOP", 0, -68)
	dark(over, 330, 70, -118)
	local tip = UI.Text(over, 12, "", "weiss") tip:SetPoint("BOTTOM", 0, 7)
	local cup = M.Cup(T.stage, 152)
	cup:SetFrameLevel(T:GetFrameLevel() + 20)
	cup.bx, cup.by = 76, 46
	cup:Home(0, -34) cup:Rest(true)
	local dies = {}
	for i = 1, 4 do dies[i] = M.LavaDie(T.stage, 50) dies[i]:SetFrameLevel(T:GetFrameLevel() + 8 + i) end
	cup.OnThrow = function(side) v.side = side local r = ns.round return r and r.R.turn == r.me and not ns.Showing() and ns.Act(r.R.cur) or false end
	local rows, last = {}, {}
	for i = 1, 5 do
		local r = UI.Card(f, 258, 26, 13, "karte2") r:SetPoint("TOP", 0, -240 - i * 30)
		r.n = UI.Text(r, 12, "", "text", false, "LEFT") r.n:SetPoint("LEFT", 14, 0)
		r.v = UI.Text(r, 13, "", "titel", true, "RIGHT") r.v:SetPoint("RIGHT", -14, 0)
		r.i = UI.Icon(r, "kreuz", 11, "schlecht") r.i:SetPoint("RIGHT", -44, 0)
		rows[i] = r
	end
	local function big(n) UI.Fit(num, tostring(n), 220) end
	local function draw(r)
		for i, w in ipairs(rows) do
			local e = last[i]
			w:SetShown(e ~= nil)
			if e then UI.Fit(w.n, UI.Name(r, e.seat, true) .. " von " .. e.max, 170) w.v:SetText(e.v) w.i:SetShown(e.v == 1) UI.Ink(w.v, e.v == 1 and "schlecht" or "titel") end
		end
	end
	-- Wurf zeigen: eine Ziffer je Würfel
	local function toss(value, side, done, fx, fy)
		local s = tostring(value)
		local n = #s
		for i, d in ipairs(dies) do
			if i <= n then
				d:Set("z", tonumber(s:sub(i, i)))
				d:Fly(fx, fy, side * 16 + (i - (n + 1) / 2) * 50, -74 + (i % 2) * 5, (side == 1 and n - i or i - 1) * 0.07, i == n and done or nil)
			else d:Off() end
		end
	end
	local function clear() for _, d in ipairs(dies) do d:Off() end end
	local function turn(r, s)
		big(s.cur)
		cap:SetText(s.fresh and "Neue Folge ab" or "Obergrenze")
		local p = 100 / s.cur
		odds:SetText("Chance auf eine 1: " .. (p < 1 and ("%.1f"):format(p):gsub("%.", ",") or math.floor(p + 0.5)) .. " %")
		UI.Status(s.turn == r.me and "Du bist dran" or ns.First(r.names[s.turn]) .. " ist dran", (s.turn == r.me and "Würfle" or "Würfelt") .. " 1 bis " .. s.cur, s.turn == r.me and "akzent")
		UI.ShowChips(s, nil, function(i) return i == s.turn end)
	end
	function v:Reset(r) last = {} draw(r) clear() cup:Arm(false) cup:Rest(true) big(r.mode) odds:SetText("") cap:SetText("Obergrenze") tip:SetText("") end
	function v:Play(e, r, fast)
		local s = e.s
		if e.name == "turn" then
			turn(r, s)
			if s.turn == r.me and not fast then ns.Sound("turn") end
			return 0
		elseif e.name == "roll" then
			local function done() table.insert(last, 1, e) last[6] = nil draw(r) big(e.v) UI.Ink(num, e.v == 1 and "schlecht" or "weiss") cap:SetText(e.v == 1 and "Erwischt" or "Gewürfelt") odds:SetText("") end
			cup:Arm(false) tip:SetText("")
			if fast then done() cup:Rest(true) toss(e.v, -1, nil, 0, 0) return 0 end
			UI.Status(UI.Name(r, e.seat, true) .. (e.seat == r.me and " würfelst" or " würfelt"), "1 bis " .. e.max)
			clear()
			local mine = e.seat == r.me and v.side
			local side = mine or (e.seat % 2 == 0 and 1 or -1)
			local function pour() cup:Pour(side, function(x, y) toss(e.v, side, done, x, y) end, true, -side * 46, 8) end
			v.side = nil
			if mine then pour() return e.v == 1 and 2.4 or 2.0 end
			cup:Shake(0.5, pour)
			return e.v == 1 and 2.9 or 2.5
		elseif e.name == "out" then
			ns.Sound("out")
			UI.Status(e.seat == r.me and "Eine 1! Du bist raus." or "Eine 1! " .. ns.First(r.names[e.seat]) .. " ist raus.", "", "schlecht")
			UI.ShowChips(s, nil, nil)
			return fast and 0 or 1.2
		elseif e.name == "gone" then UI.Status(UI.Name(r, e.seat, true) .. (e.seat == r.me and " bist" or " ist") .. " gegangen", "") return fast and 0 or 1
		end
	end
	function v:Live(r)
		local me = r.R.turn == r.me and ns.CanRoll()
		if not cup:IsShown() then clear() cup:Rest(true) cup:SetAlpha(0) UI.Tween("kelch", 0.2, function(k) cup:SetAlpha(k) end) turn(r, r.R) end
		UI.Ink(num, "weiss")
		cup:Arm(me)
		tip:SetText(r.R.turn == r.me and "Becher nehmen, schwingen, loslassen" or "")
	end
	return v
end

---------------------------------------------------------------- Roulette
function UI.Views.roul(f)
	local W = E.games.roul
	local v, pick, cells, tableTop = {}, nil, {}, 0
	local zone = UI.Frame(f, 160, 160, "Button") zone:SetPoint("TOPLEFT", 12, -2)
	local aura = UI.Shine(zone, 250, "BACKGROUND", 0, 1, 0.7, 0.25, 0.3) aura:SetPoint("CENTER")
	local wheel = UI.Gr(zone, "kessel", "ARTWORK", 0) wheel:SetSize(138, 138) wheel:SetPoint("CENTER")
	UI.Gr(zone, "glanz", "ARTWORK", 1):SetAllPoints(wheel)
	local wreath = UI.Gr(zone, "kranz", "ARTWORK", 2) wreath:SetSize(157, 157) wreath:SetPoint("CENTER")
	-- Lämpchen im Rand: Lauflicht beim Drehen, alle blinken beim Gewinn
	local lamps, party, spins, time = {}, 0, false, 0
	for i = 1, 16 do local a = i * math.pi / 8 + math.pi / 16 local t = UI.Shine(zone, 20, "OVERLAY", 0, 1, 0.82, 0.4, 1) t:SetPoint("CENTER", math.sin(a) * 71.5, math.cos(a) * 71.5) lamps[i] = t end
	local bits = UI.Flying(zone, zone:GetFrameLevel() + 20)
	local ball = UI.Gr(zone, "kugel", "OVERLAY", 2) ball:SetSize(12, 12)
	local bshade = UI.Tex(zone, "kreis", "schwarz", "OVERLAY", 1) bshade:SetSize(13, 13) UI.Paint(bshade, "schwarz", 0.45)
	local info = UI.Card(f, 98, 150, 20) info:SetPoint("TOPRIGHT", -14, -6)
	local cap = UI.Text(info, 11, "", "neben") cap:SetPoint("TOP", 0, -10)
	local hitBg = UI.Tex(info, "kachel", "rgruen", "ARTWORK") hitBg:SetSize(48, 48) hitBg:SetPoint("TOP", 0, -28)
	local hit = UI.Text(info, 24, "", "weiss", true) hit:SetPoint("CENTER", hitBg)
	local say = UI.Text(info, 11.5, "", "text", true) say:SetPoint("TOP", 0, -82)
	local hist = {}
	for i = 1, 5 do
		local b = UI.Tex(info, "kachel", "rgruen", "ARTWORK") b:SetSize(16, 16) b:SetPoint("BOTTOMLEFT", 6 + (i - 1) * 17.5, 12)
		hist[i] = { b = b, t = UI.Text(info, 9, "", "weiss", true) } hist[i].t:SetPoint("CENTER", b)
	end
	local ht = UI.Text(info, 10, "Zuletzt", "schwach") ht:SetPoint("BOTTOM", 0, 32)
	local function col(n) return n == 0 and "rgruen" or W.RED[n] and "rrot" or "rschwarz" end
	local grid = UI.Frame(f, 264, 122) grid:SetPoint("TOP", 0, -168)
	-- grüner Filz mit goldener Kante
	local felt = UI.Frame(f, 276, 133) felt:SetPoint("CENTER", grid) felt:SetFrameLevel(math.max(0, grid:GetFrameLevel() - 1)) felt:EnableMouse(false)
	UI.Box(felt, 7, { 0.85, 0.62, 0.25, 1 }, "BACKGROUND", 0)
	local cloth = UI.Gr(felt, "filz", "BACKGROUND", 2) cloth:SetPoint("TOPLEFT", 1.5, -1.5) cloth:SetPoint("BOTTOMRIGHT", -1.5, 1.5) cloth:SetTexCoord(0, 1, 0, 0.48)
	local function cell(spot, x, y, w, h, text, key)
		local b = UI.Frame(grid, w, h, "Button") b:SetPoint("TOPLEFT", x, -y)
		b.bg = UI.Gr(b, "feld", "BACKGROUND", 3) b.bg:SetAllPoints() UI.Paint(b.bg, key == "knopf" and { 0.12, 0.50, 0.34, 0.55 } or key)
		b.hot = UI.Tex(b, nil, { 1, 0.74, 0.18, 0.85 }, "BORDER", 1) b.hot:SetAllPoints() b.hot:Hide()
		b.mark = UI.Edge(b, 4, "akzent", 3)
		b.t = UI.Text(b, w > 30 and 11 or 10.5, "", "weiss", true) b.t:SetPoint("CENTER") UI.Fit(b.t, text, w - 3, 7)
		b.chip = UI.Gr(b, "chip", "OVERLAY", 1) b.chip:SetSize(18, 18) b.chip:SetPoint("BOTTOMRIGHT", 4, -4)
		b.n = UI.Text(b, 9, "", "weiss", true) b.n:SetPoint("CENTER", b.chip) b.n:SetDrawLayer("OVERLAY", 3)
		b:SetScript("OnClick", function() if v.open then pick = spot ns.Sound("coin") v:Live(ns.round) end end)
		cells[spot] = b
	end
	cell(1, 0, 0, 19, 70, "0", "rgruen")
	for n = 1, 36 do cell(n + 1, 20 + math.floor((n - 1) / 3) * 18.6, (2 - (n - 1) % 3) * 23.5, 17.8, 22.7, tostring(n), col(n)) end
	for k = 0, 2 do cell(47 + k, 20 + 12 * 18.6, (2 - k) * 23.5, 20, 22.7, "2:1", "knopf") cell(44 + k, 20 + k * 74.4, 72, 73.4, 23, k + 1 .. ". Dutzend", "knopf") end
	for k, d in ipairs({ { 42, "1-18" }, { 40, "Gerade" }, { 38, "Rot" }, { 39, "Schwarz" }, { 41, "Unger." }, { 43, "19-36" } }) do cell(d[1], (k - 1) * 44, 97, 43.2, 24, d[2], d[1] == 38 and "rrot" or d[1] == 39 and "rschwarz" or "knopf") end
	local go = UI.Button(f, 170, 44, "", "blau", function()
		local r = ns.round
		if r.me == 1 then ns.Act(W.SPIN) elseif pick then if ns.Act(W.BetMax(r.R, pick)) then pick = nil end end
	end, nil, 14) 
	local skip = UI.Button(f, 82, 44, "Passen", "glas", function() if ns.Act(W.BetMax(ns.round.R, W.SKIP)) then pick = nil end end, nil, 12)
	local wide = UI.Button(f, 258, 44, "Kessel drehen", "gruen", function() ns.Act(W.SPIN) end, nil, 15)
	-- die Bank packt den Kessel, schwingt ihn an und lässt los
	local spin, rest, free = 0, 0, nil
	local function angle() local x, y = UI.Cursor(zone) return math.atan2(x - 80, 80 - y) end
	zone:SetScript("OnMouseDown", function() if v.bank and not ns.Showing() then v.held = { a = angle(), w = 0, click = 0 } free = nil ns.Sound("tap") end end)
	local function letgo()
		local h = v.held
		if not h then return end
		v.held = nil
		if h.click > 0.12 and math.abs(h.w) < 0.8 then return end -- nur hin und her gedreht und angehalten
		v.push = math.max(-16, math.min(16, h.click <= 0.12 and 7 or h.w))
		if ns.Act(W.SPIN) then free = v.push end
	end
	zone:SetScript("OnMouseUp", letgo)
	local function place(a, rad) local x, y = math.sin(a) * rad, math.cos(a) * rad ball:SetPoint("CENTER", zone, "CENTER", x, y) bshade:SetPoint("CENTER", zone, "CENTER", x + 1, y - 1) end
	local function index(n) for i, x in ipairs(W.WHEEL) do if x == n then return i - 1 end end end
	zone:SetScript("OnUpdate", function(_, dt)
		time, party = time + dt, math.max(0, party - dt)
		for i, t in ipairs(lamps) do t:SetAlpha(not UI.FxOn() and 0.4 or party > 0 and (math.floor(time * 7) % 2 == i % 2 and 1 or 0.25) or spins and math.max(0.12, 1 - (time * 16 - i) % 16 / 6) or 0.4 + 0.22 * math.sin(time * 1.7 + i * math.pi / 2)) end
		aura:SetAlpha(party > 0 and 0.6 + 0.3 * math.sin(time * 14) or spins and 0.5 or 0.25)
		local h = v.held
		if h then
			local a = angle()
			local d = (a - h.a + math.pi) % (2 * math.pi) - math.pi
			h.a, h.click = a, h.click + math.abs(d)
			h.w = h.w * 0.75 + d / math.max(dt, 0.005) * 0.25
			spin = spin + d
			if math.floor(spin * 4) ~= h.tick then h.tick = math.floor(spin * 4) ns.Sound("tap") end
			if not v.bank then v.held = nil elseif not IsMouseButtonDown("LeftButton") then letgo() end
		elseif free then
			spin = spin + free * dt
			free = free * (1 - dt * 0.5)
		else return end
		wheel:SetRotation(-spin) place(rest + spin, 50)
	end)
	local function board(r, s)
		local count, mine = {}, nil
		for i, b in pairs(s.bet or {}) do count[b] = (count[b] or 0) + 1 if i == r.me then mine = b end end
		for spot, c in pairs(cells) do
			local n = count[spot]
			local sel = spot == pick
			c.chip:SetShown(n ~= nil or sel) c.n:SetText(sel and "+" or n or "")
			if spot == mine or sel then c.chip:SetVertexColor(1, 0.78, 0.25, 1) else c.chip:SetVertexColor(0.45, 0.68, 0.95, 1) end
			for _, t in ipairs(c.mark) do t[1]:SetShown(spot == pick or spot == mine) end
		end
	end
	local function chipline(r, s)
		UI.ShowChips(s, function(i) return i > 1 and s.bet and s.bet[i] ~= nil end, nil, function(i) if i == 1 and s.pts[1] == 0 then return "Bank" end return (s.pts[i] > 0 and "+" or "") .. s.pts[i] end)
	end
	local function past(s) for i, h in ipairs(hist) do local n = s.hist and s.hist[i] h.b:SetShown(n ~= nil) h.t:SetText(n or "") if n then UI.Paint(h.b, col(n)) end end ht:SetShown(s.hist and s.hist[1] ~= nil or false) end
	function v:Reset(r, h)
		pick, self.open, self.bank, self.held = nil, false, false, nil
		hitBg:Hide() hit:SetText("") say:SetText("") cap:SetText("Drehung 1") past({}) board(r, r.R)
		spin, rest, free = 0, 0, nil place(0, 50) wheel:SetRotation(0)
		party, spins = 0, false bits:Clear() for _, c in pairs(cells) do c.hot:Hide() end
		go:SetPoint("TOPLEFT", f, "TOPLEFT", 15, -(h - 66)) skip:SetPoint("TOPLEFT", f, "TOPLEFT", 191, -(h - 66)) wide:SetPoint("TOP", f, "TOP", 0, -(h - 66))
		go:Hide() skip:Hide() wide:Hide()
	end
	function v:Play(e, r, fast)
		local s = e.s
		if e.name == "bets" then
			for _, c in pairs(cells) do c.hot:Hide() end
			cap:SetText("Drehung " .. s.nr .. "/" .. s.mode)
			board(r, s) chipline(r, s) past(s)
			if r.me ~= 1 and not fast and s.alive[r.me] then ns.Sound("turn") end
		elseif e.name == "bet" then board(r, s) chipline(r, s) if not fast then ns.Sound("coin") end return fast and 0 or 0.12
		elseif e.name == "pass" then UI.Status("Alle setzen aus", "Weiter mit der nächsten Drehung") return fast and 0 or 1.2
		elseif e.name == "spin" then
			go:Hide() skip:Hide() wide:Hide()
			local target = index(e.n) / 37 * 2 * math.pi
			local function done()
				spins = false cells[e.n + 1].hot:Show()
				hitBg:Show() UI.Paint(hitBg, col(e.n)) hit:SetText(e.n)
				local w = e.win[r.me]
				if r.me == 1 then w = 0 for _, p in pairs(e.win) do w = w - p end end
				UI.Fit(say, w == nil and "Ausgesetzt" or w > 0 and "+" .. w .. (w == 1 and " Chip" or " Chips") or w == 0 and "Nichts bewegt" or w .. (w == -1 and " Chip" or " Chips"), 88)
				UI.Ink(say, w and w > 0 and "gut" or w and w < 0 and "schlecht" or "text")
				UI.Status(e.n .. (e.n == 0 and "" or W.RED[e.n] and ", Rot" or ", Schwarz"), w and w > 0 and "Du gewinnst" or w and w < 0 and "Du verlierst" or "")
				chipline(r, s) past(s)
				if not fast then
					ns.Sound(w and w > 0 and "win" or "hit")
					local a = target + spin
					bits:Burst(80 + math.sin(a) * 50, -80 + math.cos(a) * 50, 8, UI.FX.star)
					if w and w > 0 then party = 2.2 bits:Burst(80, -70, math.min(34, 10 + w), UI.FX.coin) if w >= 35 then M.Blaze() UI.Bump() end end
				end
			end
			free = nil v.held = nil
			if fast then rest = target place(target + spin, 50) done() return 0 end
			UI.Status("Die Kugel rollt", "Nichts geht mehr") hitBg:Hide() hit:SetText("") say:SetText("")
			ns.Sound("roll")
			spins = true
			local push = v.push or 7
			v.push = nil
			local from, turn = spin, (push < 0 and -1 or 1) * (1.6 + math.abs(push) * 0.28)
			local way = push < 0 and -21 or 21
			UI.Tween("kugel", 3.6, function(k)
				local a = from + k * turn
				wheel:SetRotation(-a)
				local rad = 70 - 20 * math.max(0, (k - 0.72) / 0.28)
				if k > 0.72 then rad = rad + math.abs(math.sin((k - 0.72) * 38)) * 5 * (1 - k) / 0.28 end
				place(a + target - (1 - k) * way, rad)
			end, function() spin, rest = (from + turn) % (2 * math.pi), target done() end)
			return 5.4
		elseif e.name == "gone" then chipline(r, s) board(r, s) end
	end
	function v:Live(r)
		local s = r.R
		local mine = s.bet and s.bet[r.me]
		local real, open = W.State(s)
		self.open = r.me ~= 1 and s.alive[r.me] and not mine
		self.bank = r.me == 1 and real > 0
		if not self.open then pick = nil end
		board(r, s) chipline(r, s)
		go:SetShown(self.open) skip:SetShown(self.open) wide:SetShown(r.me == 1)
		go:On(self.open and pick ~= nil and ns.CanRoll()) skip:On(ns.CanRoll())
		go:Text(pick and "Auf " .. W.SPOT[pick] .. " setzen" or "Feld antippen")
		wide:On(self.bank and ns.CanRoll())
		if r.me == 1 then UI.Status(open == 0 and "Alle haben gesetzt" or "Du bist die Bank", open == 0 and "Schwing den Kessel mit der Maus an" or real > 0 and "Noch " .. open .. " ohne Einsatz. Du darfst schon drehen." or "Warte auf Einsätze")
		elseif self.open then UI.Status("Setz auf ein Feld", "Bank: " .. ns.First(r.names[1]), "akzent")
		else UI.Status(mine == W.SKIP and "Du setzt aus" or mine and "Dein Chip: " .. W.SPOT[mine] or "Du schaust zu", open > 0 and "Noch " .. open .. " ohne Einsatz" or ns.First(r.names[1]) .. " dreht gleich") end
	end
	return v
end

---------------------------------------------------------------- Meiern
local LINES = {
	shake = { "Nich lang schnacken, schütteln!", "Hau rein, der Becher wird kalt.", "Mach hinne, ich werd nich jünger." },
	lie = { "Erwischt! Dat war wohl nix.", "Aufgeflogen. Dumm gelaufen, ne?", "Schummeln will gelernt sein." },
	truth = { "Tja. Stimmte aber.", "Ehrlich währt am längsten.", "Hättste mal die Klappe gehalten." },
	meier = { "Meier! Nu wird dat eng.", "Ein Meier. Prost Mahlzeit." },
	out = { "Feierabend für dich.", "Das wars. Deckel machen wir später." },
	late = { "Eingepennt? Kostet 'n Leben.", "Zu langsam, min Jung." },
}
function UI.Views.meier(f)
	local M = E.games.meier
	local v, seen = {}, nil
	local function word(rank) local x = M.RANKS[rank] if x == 21 then return "Meier" end if x % 11 == 0 then return "Pasch " .. x % 10 end return tostring(x) end
	local pickLine = 0
	local function quip(kind) pickLine = pickLine + 1 local l = LINES[kind] return l[(pickLine * 7 + #kind) % #l + 1] end
	local T = stage(f, 258, 202) T:SetPoint("TOP", 0, -10)
	local card = T.stage
	dark(T.over, 330, 70, 92) dark(T.over, 330, 70, -92)
	local quote = UI.Text(T.over, 13, "", "gold") quote:SetPoint("TOP", 0, -10)
	local said = UI.Text(T.over, 12, "", "weiss") said:SetPoint("BOTTOM", 0, 9)
	local d1, d2 = main.UI.LavaDie(card, 56), main.UI.LavaDie(card, 56)
	d1:SetFrameLevel(T:GetFrameLevel() + 8) d2:SetFrameLevel(T:GetFrameLevel() + 9)
	local cup = main.UI.Cup(card, 150)
	cup:SetFrameLevel(T:GetFrameLevel() + 20)
	cup.bx, cup.by = 72, 34
	cup:Home(0, -2)
	local function dice(a, b, side)
		if not a then d1:Off() d2:Off() return end
		d1:Set("p", math.max(a, b)) d2:Set("p", math.min(a, b))
		d1:Put(side and -84 or -31, side and -26 or -14) d2:Put(side and -30 or 31, side and -34 or -20)
	end
	local bigs = UI.Frame(f, 258, 46)
	local yes = UI.Button(bigs, 124, 46, "Glaub ich", "gruen", function() ns.Act(M.Max(ns.round.R, M.TRUST)) end) yes:SetPoint("LEFT")
	local no = UI.Button(bigs, 124, 46, "Du lügst!", "rot", function() ns.Act(M.Max(ns.round.R, M.DOUBT)) end) no:SetPoint("RIGHT")
	bigs:SetPoint("TOP", 0, -290)
	local ask = UI.Text(f, 27, "", "titel", true) ask:SetPoint("TOP", 0, -232)
	local list = UI.Frame(f, 262, 168) list:SetPoint("TOP", 0, -220)
	local ls = {}
	for i = 1, 21 do
		local b = UI.Frame(list, 62, 25, "Button") b:SetPoint("TOPLEFT", (i - 1) % 4 * 66, -math.floor((i - 1) / 4) * 28)
		local face = UI.Card(b, 62, 25, 12, "karte2") face:SetPoint("CENTER") face:SetFrameLevel(b:GetFrameLevel()) b.box = face.box b.edge = UI.Edge(b, 12.5, "akzent", 3)
		b.t = UI.Text(b, 12.5, "", "titel", true) b.t:SetPoint("CENTER") UI.Fit(b.t, word(i), 54)
		b:SetScript("OnClick", function() local r = ns.round if b.on and ns.Act(M.Max(r.R, i)) then list:Hide() end end)
		ls[i] = b
	end
	local hint = UI.Text(f, 12.5, "", "neben") hint:SetPoint("TOP", 0, -232) hint:SetWidth(240) hint:SetWordWrap(true)
	cup.OnThrow = function() if v.shake and ns.Seal() then v.shake = false hint:SetText("") return true end return false end
	local function chipline(r, s) UI.ShowChips(s, nil, function(i) return s.phase == "act" and i == s.actor or s.phase == "seal" and i == s.turn end, function(i) return s.alive[i] and tostring(s.lives[i]) or "" end) end
	local function clear() list:Hide() bigs:Hide() ask:SetText("") hint:SetText("") end
	function v:Reset(r) self.shake = false clear() quote:SetText("") said:SetText("") dice() cup:Arm(false) cup:Rest(true) end
	function v:Play(e, r, fast)
		local s = e.s
		if s.lives then chipline(r, s) end
		if e.name == "shake" then
			clear() dice() cup:Arm(false) cup:Rest(fast) seen = nil
			said:SetText(s.said and "Zu überbieten: " .. word(s.said) or "Neue Runde, alles ist erlaubt")
			quote:SetText(e.seat == r.me and quip("shake") or "")
			UI.Status(e.seat == r.me and "Du schüttelst" or ns.First(r.names[e.seat]) .. " schüttelt", e.seat == r.me and "Becher nehmen, schwingen, loslassen" or "", e.seat == r.me and "akzent")
			if e.seat == r.me and not fast then ns.Sound("turn") end
			v.seat = e.seat
			return fast and 0 or 0.25
		elseif e.name == "sealed" then
			cup:Arm(false)
			if fast then cup:Down(true) return 0 end
			if e.seat ~= r.me then cup:Shake(0.8, function() cup:Down() end) return 1.1 end
			cup:Down()
			return 0.3
		elseif e.name == "say" then
			if e.seat == r.me then
				local a, b = M.Mine(r.R, r.me, r.secret)
				if a then dice(a, b, true) seen = M.Rank(a, b) if not fast then ns.Sound("roll") end cup:Peek(fast) quote:SetText("Nur du siehst: " .. word(seen)) end
				return fast and 0 or 0.5
			end
			UI.Status(ns.First(r.names[e.seat]) .. " guckt drunter", "und überlegt sich was")
		elseif e.name == "said" then
			clear()
			if e.seat == r.me then cup:Down(fast) UI.Tween("becher", 0.16, function() end, function() dice() end) end
			quote:SetText(e.rank == 21 and quip("meier") or "")
			said:SetText(UI.Name(r, e.seat, true) .. (e.seat == r.me and " sagst: " or " sagt: ") .. word(e.rank))
			ask:SetText(word(e.rank))
			UI.Status(UI.Name(r, e.seat, true) .. (e.seat == r.me and " sagst " or " sagt ") .. word(e.rank), e.to == r.me and "Glaubst du das?" or ns.First(r.names[e.to]) .. " überlegt", e.to == r.me and "akzent")
			if not fast then ns.Sound("turn") end
			return fast and 0 or 0.6
		elseif e.name == "trust" then clear() UI.Status(UI.Name(r, e.seat, true) .. (e.seat == r.me and " glaubst es" or " glaubt es"), "") return fast and 0 or 1
		elseif e.name == "doubt" then clear() UI.Status(UI.Name(r, e.seat, true) .. (e.seat == r.me and " zweifelst" or " zweifelt"), "Becher hoch!") return fast and 0 or 0.8
		elseif e.name == "lift" then
			clear()
			local a = e.a
			dice(a, e.b)
			quote:SetText(quip(e.ok and "truth" or "lie"))
			said:SetText("Angesagt: " .. word(e.said) .. (a and ", drunter: " .. word(M.Rank(a, e.b)) or ", nicht aufgedeckt"))
			UI.Status(e.ok and "Es stimmt!" or "Gelogen!", UI.Name(r, e.ok and e.doubter or e.seat, true) .. ((e.ok and e.doubter or e.seat) == r.me and " verlierst" or " verliert") .. (e.said == 21 and " zwei Leben" or " ein Leben"), e.ok and "gut" or "schlecht")
			cup:Lift(fast)
			if fast then return 0 end
			ns.Sound("hit")
			return 2.7
		elseif e.name == "life" then
			if e.why == "zeit" then quote:SetText(quip("late")) UI.Status(UI.Name(r, e.seat, true) .. (e.seat == r.me and " warst zu langsam" or " war zu langsam"), "Ein Leben weg", "schlecht")
			elseif e.why == "meier" then UI.Status(UI.Name(r, e.seat, true) .. (e.seat == r.me and " schluckst den Meier" or " schluckt den Meier"), "Ein Leben weg", "schlecht") end
			if e.out then quote:SetText(quip("out")) UI.Status(UI.Name(r, e.seat, true) .. (e.seat == r.me and " bist raus" or " ist raus"), "", "schlecht") end
			if not fast then ns.Sound("out") end
			return fast and 0 or (e.out or e.why == "zeit" or e.why == "meier") and 1.6 or 0.4
		elseif e.name == "gone" then UI.Status(UI.Name(r, e.seat, true) .. " ist gegangen", "") return fast and 0 or 1 end
	end
	function v:Live(r)
		local s = r.R
		chipline(r, s)
		self.shake = s.phase == "seal" and s.turn == r.me and not ns.Sealing()
		cup:Arm(self.shake)
		if s.phase == "seal" and not cup:IsShown() then dice() cup:Rest(true) end
		if s.phase == "seal" and s.turn == r.me then if hint:GetText() == "" then hint:SetText("Nimm den Becher mit der Maus, schwing ihn hin und her und lass los. Nur du siehst, was drunter liegt.") end
		elseif s.phase == "act" and s.actor == r.me then
			hint:SetText("")
			if s.what == "say" then
				UI.Status("Was sagst du an?", s.said and "Höher als " .. word(s.said) or "Alles ist erlaubt", "akzent")
				for i, b in ipairs(ls) do
					b.on = i > (s.said or 0)
					b:SetAlpha(b.on and 1 or 0.3)
					for _, t in ipairs(b.edge) do t[1]:SetShown(i == seen) end
					b.box:Paint(i == seen and "wahl" or "knopf")
				end
				list:Show()
			else
				bigs:Show() yes:On(ns.CanRoll()) no:On(ns.CanRoll())
			end
		else list:Hide() bigs:Hide() end
	end
	return v
end
