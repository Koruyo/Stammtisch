-- Stammtisch – UI_Round: Runden mit der Gruppe oder der Gilde. Eine Seite mit vier Ansichten: Auswahl, Warteraum, Tisch, Ergebnis.
-- Der Tisch zeigt die Ereignisse aus Round.lua nacheinander. Geworfen wird immer von Hand, nie von selbst.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local BW, BH = 268, 284
local SAND = UI.hex("e8d8b8")
local V = {}
UI.RoundView = V

local TEXT = {
	bombe = "Wirf sie jemandem zu, bevor sie hochgeht.",
	arena = "Plant geheim und schubst euch in die Lava.",
	spur = "Zieh deine Feuerspur und schneide ihnen den Weg ab.",
	rallye = "Legt geheim Karten. Gleiches Tempo kracht zusammen.",
	becher = "Bis 8 Leute. Schüttle, bluffe und ruf Lügner",
	roulette = "Alle setzen, du bist die Bank und drehst.",
	rennen = "Setz auf einen Gobbo. Der schnellste gewinnt.",
	black = "Näher an 21 als du? Du bist die Bank und gibst.",
	hoch = "Alle würfeln, die höchste Zahl gewinnt.",
	tod = "Reihum immer tiefer. Wer die 1 wirft, ist raus.",
	ein = "So nah wie möglich an 21, aber nicht darüber.",
	kniffel = "Bis zu vier Leute, jeder mit eigenem Zettel.",
}
UI.PROPS.ein = { "d5", "d6" }
UI.PROPS.bombe, UI.PROPS.arena, UI.PROPS.roulette = { "bombe", "funke" }, { "platte", "lava" }, { "kessel", "chip" }
UI.PROPS.rennen, UI.PROPS.black = { "rennen" }, { "blatt", "chip" }
UI.PROPS.spur, UI.PROPS.rallye, UI.PROPS.becher = { "drache" }, { "kart" }, { "becher" }

local function nameOf(r, i) return i == r.me and "Du" or ns.Short(r.seats[i].name) end
-- „Du bist raus" oder „Cora ist raus"
local function says(r, i, me, he) return i == r.me and "Du " .. me or ns.Short(r.seats[i].name) .. " " .. he end
local function title(r) return ns.GameTitle(r.game, r.stake) end
local function show() return UI.Visible("runde") end
local function sly(g) return ns.RoundRules.SEALED[g] ~= nil end -- alle planen zugleich geheim. Zum Üben wählt man Zahl und Stärke der Gobbos
local function rnd(k) return math.random(2) == k end

---------------------------------------------------------------- Auswahl
local function buildIdle(page)
	local f = UI.Frame(page, W, UI.PAGE_H) f:SetPoint("TOPLEFT")
	local cards, segs, sel = {}, {}, nil
	local hint = UI.Text(f, 11.5, "", C.white) hint:SetPoint("TOP", 0, -209) hint:SetAlpha(0.85)
	local row = UI.StakeRow(f, W - 32) row:SetPoint("TOP", 0, -264)
	V.row = row
	-- Mit Bank um Gold: so viel verliert die Bank höchstens. Folgt dem Einsatz, bis man selbst etwas einträgt.
	local bank = UI.Frame(f, W - 32, 28) bank:SetPoint("TOP", 0, -297) bank:Hide()
	UI.Slice(bank, 9, C.black, 0.3)
	UI.Text(bank, 11.5, "Du verlierst höchstens", C.white, UI.TEXT, "LEFT"):SetPoint("LEFT", 10, 0)
	local cap = UI.MoneyEdit(bank, 62, 38, 22, 4) cap:SetPoint("RIGHT", -6, 0)
	local own = false
	cap.typed = function() own = true end
	bank.money = cap V.bank = bank
	local go, bots
	-- mit der Gilde statt der Gruppe: kein Einsatz, dafür steht dort, wer würfelt
	local function guild() return ns.db.opts.roundGuild and true or false end
	local fun = UI.Frame(f, W - 32, 58) fun:SetPoint("TOP", 0, -266) fun:Hide() V.fun = fun
	UI.Slice(fun, 9, C.black, 0.3)
	UI.Text(fun, 13, "Nur zum Spaß, ohne Gold", C.gold):SetPoint("TOP", 0, -8)
	local how = UI.Text(fun, 11.5, "Hier gibt es kein /roll. Das Addon von dem, der die Runde eröffnet, würfelt für alle.", C.white) how:SetPoint("TOP", 0, -25) how:SetWordWrap(true) how:SetWidth(W - 52)
	local function label()
		local s = row:IsShown() and row:Get()
		bank:SetShown(ns.RoundBank(sel) and s and true or false)
		if s and not own then cap:Put(math.min(s * 40, ns.STAKEMAX or s * 40), true) end
		go:Text(s and "Runde um " .. ns.StakeText(s) .. " eröffnen" or "Runde eröffnen") end
	local function pick(g)
		sel = g
		ns.db.opts.roundGame = g
		if #ns.MODES[g] > 1 or not sly(g) then for k, m in ipairs(ns.MODES[g]) do if m.id == ns.db.opts.mode[g] then segs[g]:Select(k, true) end end end -- die Seite zu zweit stellt dasselbe ein
		for k, c in pairs(cards) do c.on:SetShown(k == g) c:SetAlpha(k == g and 1 or 0.72) segs[k]:SetShown(k == g) end
		hint:SetText("Bis zu " .. ns.RoundMax(g) .. " Leute. " .. TEXT[g]) UI.Fit(hint, W - 40, 11.5)
		V.count:SetShown(sly(g)) V.count:For(g) bots:SetShown(not sly(g))
		if sly(g) and #ns.MODES[g] == 1 then segs[g]:Select(ns.db.opts.arenaHard and 2 or 1, true) end
		bots:Text(ns.RoundBig(g) and g ~= "black" and "Üben gegen sieben Gobbos" or "Üben gegen drei Gobbos")
		row:SetShown(g ~= "kniffel" and not guild()) fun:SetShown(guild())
		label()
	end
	for i, g in ipairs(ns.ROUNDS) do
		local w, h = 80, 36
		local b = UI.Frame(f, w, h, "Button")
		b:SetPoint("TOPLEFT", 16 + (i - 1) % 3 * 85, -50 - math.floor((i - 1) / 3) * 39)
		UI.Slice(b, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
		b.on = UI.Tex(b, "glow", "BORDER", 0, C.gold, 0.55) b.on:SetBlendMode("ADD") b.on:SetSize(w + 24, h + 22) b.on:SetPoint("CENTER")
		local list = UI.PROPS[g]
		local z = 20
		for k = 1, math.min(2, #list) do local p = UI.Piece(b, z, list[k]) p:SetPoint("CENTER", (k - (math.min(2, #list) + 1) / 2) * (z + 2), 6) end
		local n = UI.Text(b, 11.5, ns.GAME_NAME[g], C.title) n:SetPoint("CENTER", b, "BOTTOM", 0, 8) UI.Fit(n, w - 8, 11, nil, 7)
		b:SetScript("OnClick", function() ns.Sound("tap") sel = g f:Refresh() end)
		cards[g] = b
		local names = {} for k, m in ipairs(ns.MODES[g]) do names[k] = m.name end
		local lone = sly(g) and #names == 1
		if lone then names = { "Gobbos leicht", "Gobbos schwer" } end -- in der Gruppe gibt es nur eine Art, hier geht es ums Üben
		local s = UI.Segment(f, W - 32, 32, names, function(k) if lone then ns.db.opts.arenaHard = k == 2 else ns.db.opts.mode[g] = ns.MODES[g][k].id end end)
		s:SetPoint("TOP", 0, -226)
		for k, m in ipairs(ns.MODES[g]) do if m.id == ns.db.opts.mode[g] then s:Select(k, true) end end
		segs[g] = s
	end
	go = UI.Button(f, W - 32, 46, "Runde eröffnen", "gold", nil, function()
		local stake = row:IsShown() and row:Ask() or nil
		if row:IsShown() and row:Get() == false then return end
		cap:Leave()
		local max = bank:IsShown() and cap:Get() or nil
		local function open() ns.RoundOpen(sel, ns.db.opts.mode[sel], stake, max, guild()) end
		if stake then UI.GoldFirst(open) else open() end
	end, 18)
	go:SetPoint("TOP", 0, -368)
	local with = UI.Segment(f, W - 32, 32, { "Meine Gruppe", "Meine Gilde" }, function(k) ns.db.opts.roundGuild = k == 2 or nil f:Refresh() end)
	with:SetPoint("TOP", 0, -330) V.with = with
	row.changed = function() if sel then label() end end
	local function practise()
		ns.RoundBots(sel, ns.db.opts.mode[sel], ns.Probe2.on and row:IsShown() and row:Get() or nil, sly(sel) and { n = V.count.n, hard = ns.db.opts.arenaHard } or nil)
	end
	bots = UI.Button(f, W - 32, 38, "Üben gegen drei Gobbos", "glass", "bot", practise, 14) bots:SetPoint("TOP", 0, -418)
	-- wie viele Gobbos mitspielen, wo alle geheim planen
	local count = UI.Frame(f, W - 32, 38) count:SetPoint("TOP", 0, -418) V.count = count
	count.long = UI.Button(count, W - 32 - 92, 38, "Üben", "glass", "bot", practise, 14) count.long:SetPoint("LEFT")
	count.brief = UI.Button(count, W - 32 - 160, 38, "Üben", "glass", "bot", practise, 14) count.brief:SetPoint("LEFT")
	count.go = count.long
	count.n = 4
	-- Hat das Spiel mehrere Arten, wählt die Leiste oben die Art. Dann steht hier, wie stark die Gobbos sind.
	count.lvl = UI.Button(count, 62, 38, "leicht", "glass", nil, function() ns.db.opts.arenaHard = not ns.db.opts.arenaHard or nil count:Level() end, 13) count.lvl:SetPoint("RIGHT", -92, 0)
	function count:Level() self.lvl:Text(ns.db.opts.arenaHard and "schwer" or "leicht") end
	function count:For(g)
		self.n = ns.db.opts.arenaBots or 4 self.top = ns.RoundMax(g) - 1
		self.short = #ns.MODES[g] > 1
		self.lvl:SetShown(self.short) self:Level()
		self.go = self.short and self.brief or self.long
		self.long:SetShown(not self.short) self.brief:SetShown(self.short) self.go:Text(self:Text())
	end
	function count:Text() self.n = math.max(1, math.min(self.n, ns.RoundBotsMax(), self.top or 19)) if self.short then return self.n == 1 and "1 Gobbo" or self.n .. " Gobbos" end return self.n == 1 and "Üben gegen einen Gobbo" or "Üben gegen " .. self.n .. " Gobbos" end
	local function more(d) count.n = count.n + d count.go:Text(count:Text()) ns.db.opts.arenaBots = count.n end
	count.less = UI.Button(count, 40, 38, nil, "glass", "minus", function() more(-1) end) count.less:SetPoint("RIGHT", -46, 0)
	count.more = UI.Button(count, 40, 38, nil, "glass", "plus", function() more(1) end) count.more:SetPoint("RIGHT")
	local who = UI.Text(f, 11.5, "", SAND) who:SetPoint("TOP", 0, -461) who:SetWordWrap(true) who:SetWidth(W - 40)
	function f:Refresh()
		with:Select(guild() and 2 or 1, true)
		if sel then pick(sel) end
		if guild() then
			local n, first = 0, nil
			for _, p in ipairs(ns.OnlinePlayers()) do if p.member and not ns.IsMe(p.name) and not ns.IsTest(p.name) and ns.CanTalk(p.name) and ns.Supports(p.name, ns.ROUNDGUILD) then n, first = n + 1, first or p.name end end
			who:SetText(not ns.guildKey and "Du bist in keiner Gilde." or n > 1 and n .. " aus deiner Gilde können mitspielen." or n == 1 and ns.Short(first) .. " aus deiner Gilde kann mitspielen."
				or "Aus deiner Gilde ist gerade niemand mit Stammtisch 1." .. ns.ROUNDGUILD .. " online.")
			return
		end
		local l, other, raid = {}, 0, IsInRaid and IsInRaid()
		for i = 1, raid and 40 or 4 do
			local n = ns.UnitFull((raid and "raid" or "party") .. i)
			if n and not ns.IsMe(n) then if ns.CanTalk(n) and ns.Supports(n, ns.RoundNeeds(sel)) then l[#l + 1] = ns.Short(n) else other = other + 1 end end
		end
		who:SetText(#l > 4 and #l .. " aus deiner Gruppe können mitspielen." or #l > 0 and "Dabei sein können: " .. table.concat(l, ", ") or other > 0 and "In deiner Gruppe hat noch niemand Stammtisch 1." .. ns.RoundNeeds(sel) .. ", oder ihr kennt euch nicht aus Gilde oder Freundesliste."
			or ns.Probe2.on and "Testmodus: Die Gobbos spielen auch um gespieltes Gold." or sel == "becher" and "Ihr müsst in einer Gruppe sein. Nur du siehst deine Würfel, bis einer Lügner ruft." or sly(sel) and "Ihr müsst in einer Gruppe sein. Jeder plant für sich, dann passiert alles zugleich." or "Ihr müsst in einer Gruppe sein. Jeder wirft selbst, alle sehen die Würfe im Chat.")
	end
	f:SetScript("OnShow", function() own = false f:Refresh() end)
	ns.On("PLAYERS", function() if guild() and f:IsVisible() then f:Refresh() end end)
	pick(cards[ns.db.opts.roundGame or ""] and ns.db.opts.roundGame or "arena")
	return f
end

---------------------------------------------------------------- Warteraum
local function buildLobby(page)
	local f = UI.Frame(page, W, UI.PAGE_H) f:SetPoint("TOPLEFT") f:Hide()
	local head = UI.Text(f, 20, "", C.gold, UI.DISPLAY) head:SetPoint("TOP", 0, -52)
	local mode = UI.Text(f, 12, "", C.white) mode:SetPoint("TOP", 0, -78)
	local rows, small = {}, {}
	f.small = small
	for i = 1, 20 do -- große Runden: zwei Spalten
		local r = UI.Panel(f, 126, 24, 8) r:SetPoint("TOPLEFT", 16 + math.floor((i - 1) / 10) * 130, -98 - (i - 1) % 10 * 26)
		r.av = UI.Avatar(r, 20):Face() r.av:SetPoint("LEFT", 3, 0)
		r.n = UI.Text(r, 11.5, "", C.white, UI.TEXT, "LEFT") r.n:SetPoint("LEFT", 28, 0)
		small[i] = r
	end
	for i = 1, 5 do
		local r = UI.Panel(f, W - 32, 46, 14) r:SetPoint("TOP", 0, -100 - (i - 1) * 51)
		r.av = UI.Avatar(r, 34):Face() r.av:SetPoint("LEFT", 8, 0)
		r.n = UI.Text(r, 14, "", C.white, UI.TEXT, "LEFT") r.n:SetPoint("LEFT", 52, 0)
		r.s = UI.Text(r, 11.5, "", SAND, UI.TEXT, "RIGHT") r.s:SetPoint("RIGHT", -14, 0)
		rows[i] = r
	end
	local go = UI.Button(f, W - 32, 46, "Los geht's", "gold", nil, function() ns.RoundStart() end, 18) go:SetPoint("TOP", 0, -366)
	local wait = UI.Text(f, 14, "", C.gold, UI.DISPLAY) wait:SetPoint("CENTER", f, "TOP", 0, -390)
	local half = (W - 42) / 2
	local ask = UI.Button(f, half, 38, "Nochmal fragen", "glass", nil, function() local n = ns.RoundAsk() if n then ns.Fire("NOTICE", n == 1 and "Eine Einladung ist raus." or n .. " Einladungen sind raus.") end end, 13)
	ask:SetPoint("TOPLEFT", 16, -420)
	local out = UI.Button(f, half, 38, "", "glass", nil, function() ns.RoundLeave() end, 13)
	function f:Refresh(r)
		head:SetText(title(r)) UI.Fit(head, W - 36, 20, UI.DISPLAY)
		local extra = r.stake and (not ns.RoundBank(r.game) and ", jeder riskiert nur seinen Einsatz" or ", die Bank verliert höchstens " .. ns.StakeText(r.cap)) or r.guild and ", nur zum Spaß. Kein /roll, das Addon würfelt." or ""
		mode:SetText(ns.ModeName(r.game, r.mode) .. extra) UI.Fit(mode, W - 36, 12)
		local asked = {} for n in pairs(r.asked or {}) do local seated for _, s in ipairs(r.seats) do seated = seated or s.name == n end if not seated then asked[#asked + 1] = n end end
		table.sort(asked)
		local max = ns.RoundMax(r.game)
		local big = ns.RoundBig(r.game)
		for i, w in ipairs(small) do
			local s, q = r.seats[i], asked[i - #r.seats]
			w:SetShown(big and i <= max) w:SetWidth(max <= 10 and W - 32 or 126) w:SetAlpha(s and 1 or q and 0.55 or 0.28)
			w.av:SetShown(s ~= nil or q ~= nil)
			if s then w.av:Set(s.name, s.class, s.bot) elseif q then w.av:Set(q, ns.players[q] and ns.players[q].class) end
			w.n:SetText(s and ns.Short(s.name) .. (i == 1 and ns.RoundBank(r.game) and " (Bank)" or "") or q and ns.Short(q) .. " ..." or "frei") UI.Fit(w.n, 94, 11.5)
		end
		for i, w in ipairs(rows) do
			local s, q = r.seats[i], asked[i - #r.seats]
			w:SetShown(not big and i <= max)
			w:SetAlpha(s and 1 or q and 0.7 or 0.35)
			w.av:SetShown(s ~= nil or q ~= nil)
			if s then w.av:Set(s.name, s.class, s.bot) elseif q then w.av:Set(q, ns.players[q] and ns.players[q].class) end
			w.n:SetText(s and ns.Long(s.name) or q and ns.Long(q) or "Platz frei") UI.Fit(w.n, 130, 14)
			w.s:SetText(s and (i == 1 and "eröffnet" or r.state == "join" and i == r.me and "fragt an ..." or "dabei") or q and "gefragt ..." or "")
		end
		local host = r.me == 1
		local text = r.state == "start" and "Gleich geht es los ..." or not host and "Warte auf " .. ns.Short(r.seats[1].name) or ns.RoundMin(r.game) == 3 and #r.seats < 3 and "Ab drei Leuten geht es los" or nil
		go:SetShown(not text) go:Enable2(#r.seats >= ns.RoundMin(r.game))
		wait:SetShown(text and true or false) wait:SetText(text or "")
		ask:SetShown(host and not r.bots) ask:Enable2(r.state == "lobby" and #r.seats < max)
		out:Text(host and "Auflösen" or "Gehen") out:Enable2(r.state ~= "start")
		out:ClearAllPoints() if host and not r.bots then out:SetPoint("TOPRIGHT", -16, -420) else out:SetPoint("TOP", 0, -420) end
	end
	return f
end

---------------------------------------------------------------- Tische. Play(e, done) zeigt ein Ereignis und ruft done, wenn alles liegt.
-- Hoher Wurf: Jeder hat seine Spalte unter seinem Bild
local function highTable(tab)
	local bd = UI.Frame(tab, BW, BH) bd:SetPoint("TOP", 0, -150)
	local tables, T, per, n = {}, nil, 1, 0
	local over = UI.Frame(bd, BW, BH) over:SetPoint("CENTER") over.ground = "dark"
	local cap = UI.Captions(over, "rundehoch") cap.game = "runde" cap:Tip(UI.DICETIP)
	bd.cap, bd.over, bd.parallel = cap, over, true
	local up, aimed, run = {}, nil, 0
	local function spot(i, k) return V.x[i], per == 2 and (k == 1 and -12 or -78) or -44 - (i % 2) * 22 end
	local function lift(r, i)
		up[i] = true
		for k = 1, per do
			local d = T.dice[(i - 1) * per + k]
			local x, y = spot(i, k)
			d.flip = rnd(1)
			T:Hover((i - 1) * per + k, i == r.me and 1 or 2, x, y, 1, d.mode == "rest" and { d.x, d.y, 1 } or nil)
		end
	end
	function bd:Reset(r)
		run = run + 1
		per, n, up, aimed = r.mode == "2" and 2 or 1, #r.seats, {}, nil
		for k, t in pairs(tables) do t:Clear() if k ~= per then t:Hide() end end
		if not tables[per] then
			local t = UI.DiceTable(bd, BW, BH, per == 2 and 34 or 46, 5 * per)
			t:SetPoint("CENTER") t:SetFrameLevel(bd:GetFrameLevel() + 1) t:Bounds(84, -92, 0.72)
			t.drift = 0 -- jeder bleibt in seiner Spalte
			t.can = function()
				if not V:Ready() then return end
				local r2, l = ns.round, {}
				for k = 1, per do local i = (r2.me - 1) * per + k if t.dice[i].mode ~= "hover" and t.dice[i].mode ~= "hand" then return end l[k] = i end
				return l
			end
			t.onThrow = function(aim) if V:May() and ns.RoundThrow() then aimed = aim or nil return "wait" end end
			tables[per] = t
		end
		T = tables[per] T:Show()
		over:SetFrameLevel(T:GetFrameLevel() + 16)
		cap:Say("")
	end
	-- quiet: es rollt gerade nichts. Sonst nur neue Würfel hochheben, damit niemand auf die anderen warten muss.
	function bd:Idle(r, quiet)
		for i = 1, n do
			if r.S.due[i] and not up[i] and (r.S:Need(i) == per or i == r.me and quiet and not r.asked and GetTime() - r.S.t > 2) then lift(r, i) if i == r.me then cap:Say("") end end
			if r.S.gone[i] and up[i] then up[i] = nil for k = 1, per do T:Hide1((i - 1) * per + k) end end
		end
		if quiet and not r.asked and not T.held then T.Back() end
	end
	function bd:Up(i) return up[i] end
	function bd:Roll(r, e, done)
		if not up[e.i] then lift(r, e.i) end
		up[e.i] = nil
		if cap.title:GetText() ~= "" then cap:Say("") end
		local id, left, aim = run, per, e.i == r.me and aimed or nil
		if e.i == r.me then aimed = nil end
		local function landed()
			left = left - 1
			if left > 0 or id ~= run then return end
			if aim then C_Timer.After(0.15, function() if id == run and not up[e.i] then for k = 1, per do T:Glide((e.i - 1) * per + k, (spot(e.i, k)), select(2, spot(e.i, k)), 1) end end end) end
			done()
		end
		for k = 1, per do
			local i = (e.i - 1) * per + k
			if aim then T:Toss(i, e.list[k], aim, landed) else T:Throw(i, e.list[k], (k - 1) * 0.055, landed) end
		end
	end
	function bd:Win(r, i) for k = 1, per do T:Halo((i - 1) * per + k, true) end end
	function bd:Stop() run = run + 1 up = {} T:Clear() end
	function bd:Hand() return T end
	function bd:Held() return T and T.held end
	return bd
end

-- Einundzwanzig: ein Wurf nach dem anderen, oben die Summe
local function sumTable(tab)
	local bd = UI.Frame(tab, BW, BH) bd:SetPoint("TOP", 0, -150)
	local T = UI.DiceTable(bd, BW, BH, 58, 2) T:SetPoint("CENTER") T:SetFrameLevel(bd:GetFrameLevel() + 1) T:Bounds(74, nil, 0.72) T.drift = 0.4
	local over = UI.Frame(bd, BW, BH) over:SetPoint("CENTER") over.ground = "dark" over:SetFrameLevel(T:GetFrameLevel() + 9)
	local cap = UI.Captions(over, "rundeein") cap.game = "runde" cap:Tip(UI.DICETIP)
	bd.cap, bd.over = cap, over
	local shade = UI.Tex(over, "glow", "BACKGROUND", 0, 0, 0, 0, 0.75) shade:SetSize(190, 90) shade:SetPoint("CENTER", over, "TOP", 0, -72)
	bd.sum = UI.Text(over, 40, "", C.gold, UI.DISPLAY) bd.sum:SetPoint("CENTER", over, "TOP", 0, -72)
	local per, up, aimed, run = 1, nil, nil, 0
	local function lift(r, i)
		up = i
		for k = 1, 2 do if k > per then break end
			T.dice[k].flip = k == 1
			T:Hover(k, i == r.me and 1 or 2, per == 2 and (k == 1 and -66 or 66) or 0, k == 1 and -88 or -96, 1)
		end
		local v = r.S.val[i] or 0
		bd.sum:SetText(v > 0 and v or "")
	end
	T.can = function()
		if not V:Ready() or up ~= ns.round.me then return end
		for k = 1, per do if T.dice[k].mode ~= "hover" and T.dice[k].mode ~= "hand" then return end end
		return per == 2 and { 1, 2 } or { 1 }
	end
	T.onThrow = function(aim) if V:May() and ns.RoundThrow() then aimed = aim or nil return "wait" end end
	function bd:Reset(r) run = run + 1 per, up, aimed = r.mode == "2" and 2 or 1, nil, nil T:Clear() bd.sum:SetText("") cap:Say("") end
	function bd:Idle(r)
		if r.S.turn and up ~= r.S.turn then lift(r, r.S.turn) cap:Say(says(r, r.S.turn, "bist dran", "ist dran")) end
		if not r.asked and not T.held then T.Back() end
	end
	function bd:Roll(r, e, done)
		if up ~= e.i then lift(r, e.i) end
		up = nil
		cap:Say("")
		local id, left, aim = run, per, e.i == r.me and aimed or nil
		aimed = nil
		local function landed()
			left = left - 1
			if left > 0 or id ~= run then return end
			bd.sum:SetText(e.sum)
			C_Timer.After(0.55, function() if id == run then done() end end)
		end
		for k = 1, per do if aim then T:Toss(k, e.list[k], aim, landed) else T:Throw(k, e.list[k], (k - 1) * 0.055, landed) end end
	end
	function bd:Win() end
	function bd:Stop() run = run + 1 up = nil T:Clear() end
	function bd:Hand() return T end
	function bd:Held() return T.held end
	return bd
end

-- Todeswurf: eine große Zahl
local BIG = 84
local function deathTable(tab)
	local bd = UI.Frame(tab, BW, BH, "Button") bd:SetPoint("TOP", 0, -150)
	UI.Slice(bd, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	local gl = UI.Tex(bd, "glow", "BORDER") gl:SetSize(300, 240) gl:SetPoint("CENTER", 0, 14) gl:SetBlendMode("ADD")
	UI.OnStyle(function(s) gl:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], s.flat and 0.12 or 0.28) end)
	local cap = UI.Captions(bd, "rundetod") cap.game = "runde" cap:Tip("Klick zum Würfeln, oder halten und loslassen")
	bd.cap, bd.over, bd.skull = cap, bd, UI.Skull(bd)
	local top = 100
	local range = UI.Text(bd, 15, "", C.white, UI.DISPLAY) range:SetPoint("CENTER", bd, "TOP", 0, -58)
	bd.num = UI.Text(bd, BIG, "", C.white, UI.DISPLAY)
	local who = UI.Text(bd, 13, "", C.white) who:SetPoint("CENTER", bd, "CENTER", 0, -50) bd.who = who
	local base, held, run = BIG, false, 0
	local function place(x, y) bd.num:SetPoint("CENTER", bd, "CENTER", x or 0, 6 + (y or 0)) end
	local function scale(v) bd.num:SetFont(UI.DISPLAY, math.max(8, base * v), "") end
	local function number(v) bd.num:SetText(v) base = BIG - math.max(0, #tostring(v) - 3) * 16 scale(1) end
	local function color(mine) local c = mine and C.gold or C.white bd.num:SetTextColor(c[1], c[2], c[3], 1) end
	local grip = UI.Grab(bd, function() return V:Ready() end, function(on) held = on scale(on and 1.08 or 1) if not on then place() end end, function() if V:May() then ns.RoundThrow() end end)
	function bd:Reset(r) run = run + 1 grip:Cancel() UI.Stop("rundewurf") UI.Stop("rundepop") cap:Say("") bd.skull:Quiet() top = tonumber(r.mode) number(top) bd.skull:Fear(top, top) color(false) place() who:SetText("Wer die 1 wirft, ist raus.") range:SetText("") end
	function bd:Idle(r) if r.S.phase == "play" and not held then number(r.S.cur) bd.skull:Fear(r.S.cur, top) range:SetText("1 bis " .. r.S.cur) color(r.S.turn == r.me) who:SetText(says(r, r.S.turn, "bist dran", "ist dran")) UI.Fit(who, 240, 13) if cap.title:GetText() ~= "" then cap:Say("") end end end
	function bd:Roll(r, e, done)
		local id, last, tick = run, nil, 0
		UI.Stop("rundepop") cap:Say("")
		bd.num:Show() who:Show() color(e.i == r.me) who:SetText(nameOf(r, e.i)) range:SetText("1 bis " .. e.max)
		UI.Tween("rundewurf", 0.9, 0, 1, function(p)
			local v = math.floor(e.max - (e.max - e.v) * p + 0.5)
			if v == last then return end
			last = v number(v)
			if GetTime() - tick >= 0.07 then tick = GetTime() if show() then ns.Sound("count") end end
		end, "out", function()
			if id ~= run then return end
			number(e.v) bd.skull:Fear(e.v, top) -- erst jetzt, vorher würde er die Zahl verraten
			UI.Tween("rundepop", 0.3, 1.35, 1, bd.skull:Dead() and function(k) bd.skull:Zoom(k) end or scale, "out")
			bd.skull:Hit()
			if e.v == 1 then if show() then UI.Shake() end elseif show() then ns.Sound("place") end
			C_Timer.After(0.5, function() if id == run then done() end end)
		end)
	end
	function bd:Win() end
	function bd:Stop() run = run + 1 UI.Stop("rundewurf") UI.Stop("rundepop") end
	function bd:Hand() return bd end
	function bd:Held() return held end
	bd.Wiggle = function(dt) grip:Step() bd.skull:Step(dt or 0) if held then place(math.random() * 5 - 2.5, math.random() * 5 - 2.5) end end
	return bd
end

-- Kniffel: das Brett von zu zweit. vm sieht für das Brett wie eine Partie aus, rechts steht der Zettel des gewählten Mitspielers.
local function diceTable(tab)
	local vm = { play = function(mv) return ns.RoundMove(mv) end }
	local own = UI.Boards.kniffel(tab, { key = "runde", y = -153, get = function() return vm.id and vm or nil end, play = function(mv) vm.play(mv) end })
	local bd = { vm = vm, frame = own, own = true }
	function bd:SetShown(on) own:SetShown(on) end
	local function look(r)
		local S = r.S
		if not vm.pick or vm.pick == r.me or not r.seats[vm.pick] then vm.pick = r.me % #r.seats + 1 end
		vm.card, vm.upper, vm.moves, vm.seed = { S.card[r.me], S.card[vm.pick] }, { S.upper[r.me], 0 }, S.moves, S.seed
		vm.nr = math.min(S.rounds, S.filled[r.me] + 1)
	end
	function bd:Reset(r) vm.id, vm.mode, vm.state, vm.turn, vm.pick, vm.wait = r.id, r.mode, "play", 2, nil, 0 look(r) own:Reset(vm) end
	function bd:Pick(r, i) if i ~= r.me then vm.pick = i look(r) own:Refresh() end end
	function bd:Idle(r)
		look(r)
		local turn = r.S.due[r.me] and r.S.phase == "play" and ns.RoundMine() and 1 or 2
		if vm.turn ~= turn then vm.turn = turn if r.S.gone[r.me] then own:Reset(vm) else own:Refresh() end end
	end
	function bd:Shown() return vm.pick end
	function bd:Move(r, e, done)
		vm.turn = 2
		look(r)
		if e.i ~= r.me then vm.pick = e.i look(r) end
		vm.oppName = nameOf(r, e.i)
		own:Place(vm, e.i == r.me and 1 or 2, e)
		local id = vm.id
		C_Timer.After(e.i == r.me and 0.6 or 3, function() if vm.id == id then done() end end)
	end
	function bd:Win() end
	function bd:Stop() vm.turn = 2 own:Reset(vm) end
	function bd:Hand() return own end
	function bd:Held() return false end
	return bd
end

---------------------------------------------------------------- Der Tisch mit allen Plätzen
local function buildTable(page)
	local f = UI.Frame(page, W, UI.PAGE_H) f:SetPoint("TOPLEFT") f:Hide()
	local seats = {}
	V.x = {}
	for i = 1, 5 do
		local s = UI.Frame(f, 52, 76, "Button")
		s.av = UI.Avatar(s, 38):Face() s.av:SetPoint("TOP", 0, 0)
		s.n = UI.Text(s, 10, "", C.white) s.n:SetPoint("TOP", 0, -41)
		s.v = UI.Text(s, 13, "", C.gold, UI.DISPLAY) s.v:SetPoint("TOP", 0, -54)
		s:SetScript("OnClick", function() local r = ns.round if r and r.state == "play" and r.game == "kniffel" and r.seats[i] then ns.Sound("tap") V.boards.kniffel:Pick(r, i) end end)
		seats[i] = s
	end
	V.seats = seats
	local status = UI.Text(f, 13, "", C.white, UI.DISPLAY) status:SetPoint("CENTER", f, "TOP", 0, -133)
	V.boards = { bombe = V.big.bombe(f), arena = V.big.arena(f), spur = V.big.spur(f), rallye = V.big.rallye(f), becher = V.big.becher(f), roulette = V.big.roulette(f), rennen = V.big.rennen(f), black = V.big.black(f), hoch = highTable(f), tod = deathTable(f), ein = sumTable(f), kniffel = diceTable(f) }
	V.kniffel = V.boards.kniffel
	local main, act
	main = UI.Button(f, W - 32 - 53, 44, "Halten", "gold", nil, function() if act then act() end end, 16) main:SetPoint("TOPLEFT", 16, -449)
	local flag = UI.Button(f, 46, 44, nil, "glass", "flag", function() V:Leave() end) flag:SetPoint("TOPRIGHT", -16, -449)

	local OUT = { gone = "weg", kick = "weg", one = "raus", bust = "über 21", low = "raus" }
	local board
	-- Stand an den Plätzen
	local function strip(r, s)
		if board and board.big then board:Strip(r, s) return end
		for i, w in ipairs(seats) do
			if r.seats[i] then
				local out, v = s.out[i], s.val[i]
				w:SetAlpha(out and 0.4 or 1)
				w.v:SetText(out and out ~= "low" and OUT[out] or v and v > 0 and v or r.game == "kniffel" and 0 or "")
				UI.Fit(w.v, 50, 13, UI.DISPLAY)
				w.av:Halo(s.phase == "play" and s.due[i] == true)
			end
		end
	end
	local function line(r)
		local S = r.S
		if S.phase ~= "play" then return "" end
		if board and board.big then return board:Line(r) end
		local side = r.game == "kniffel" and board and r.seats[board:Shown() or 0]
		if side then
			local i = next(S.due)
			return (S.due[r.me] and "Du bist dran" or i and ns.Short(r.seats[i].name) .. " ist dran") .. ", rechts: " .. ns.Short(side.name)
		end
		if S.due[r.me] then return r.game == "hoch" and "Du bist dran: würfeln!" or "Du bist dran" end
		local l = {} for i in pairs(S.due) do l[#l + 1] = i end
		table.sort(l)
		for k, i in ipairs(l) do l[k] = ns.Short(r.seats[i].name) end
		return #l == 1 and l[1] .. " ist dran ..." or "Warte auf " .. table.concat(l, ", ")
	end
	-- Ist einer lange still, darf er gehen
	local function lazy(r)
		local best, who
		for i = 1, #r.seats do local t = ns.RoundIdle(i) if t and (not best or t < best) then best, who = t, i end end
		return best, who
	end
	local shownMain
	local function buttons(r)
		local text, on
		act = nil
		if board and board.main then text, on, act = board:Main(r) end
		if text then
		elseif ns.RoundBig(r.game) then -- mehrere können zugleich schlafen
			local n, late, i = 0, nil, nil
			for k = 1, #r.seats do local t = ns.RoundIdle(k) if t == 0 then n = n + 1 i = k elseif t and (not late or t < late) then late = t end end
			if n > 0 then text, on, act = n == 1 and ns.Short(r.seats[i].name) .. " rauswerfen" or n .. " Langsame rauswerfen", true, function() ns.RoundKickAll() end
			elseif late and late < 20 and not r.S.due[r.me] then text, on = "Rauswerfen in " .. math.ceil(late) .. " s", false end
		elseif r.game == "ein" and r.S.due[r.me] then
			text, on, act = "Halten", ns.RoundCanHold() and V:Ready(), function() if V:Ready() then ns.RoundHold() end end
		else
			local left, i = lazy(r)
			if left and left < 60 then
				local n = ns.Short(r.seats[i].name)
				text, on = n .. " rauswerfen" .. (left > 0 and " in " .. math.ceil(left) .. " s" or ""), left == 0
				act = function() ns.RoundKick(i) end
			end
		end
		main:SetShown(text ~= nil)
		if text and text .. tostring(on) ~= shownMain then main:Text(text) main:Enable2(on) end
		shownMain = text and text .. tostring(on)
	end

	---------------- Ereignisse nacheinander zeigen
	local cur, pos, snap, flying, till, since, gap -- cur: gezeigte Runde, pos: letztes gezeigtes Ereignis
	local function put(r, k, s) if k > snap then snap = k strip(r, s or r.S:Snap()) end end
	function V:Begin(r)
		cur, pos, snap, flying, till, since, gap = r, 0, 0, 0, 0, nil, 0
		if board then board:Stop() end
		for g, b in pairs(V.boards) do b:SetShown(g == r.game) end
		board = V.boards[r.game]
		local big = ns.RoundBig(r.game)
		f:SetAlpha(1)
		status:SetPoint("CENTER", f, "TOP", 0, big and -57 or -133)
		local n = #r.seats
		local cw = math.min(72, 244 / n)
		for i, w in ipairs(seats) do
			local s = r.seats[i]
			if big then s = nil end
			w:SetShown(s ~= nil)
			V.x[i] = (i - (n + 1) / 2) * cw
			if s then
				w:SetPoint("TOP", V.x[i], -50)
				w.av:Set(s.name, s.class, s.bot)
				w.n:SetText(nameOf(r, i)) UI.Fit(w.n, cw - 7, 10, nil, 7)
			end
		end
		board:Reset(r)
		strip(r, r.S:Snap())
	end
	-- Ich bin dran und habe noch nicht geworfen. Das reicht zum Loslassen: Was ich einmal in der Hand habe, geht nicht verloren.
	function V:May()
		local r = ns.round
		return r ~= nil and r == cur and r.state == "play" and not r.asked and (r.S.due[r.me] == true or ns.RoundCanSpin()) and (r.game == "kniffel" or ns.RoundBig(r.game) or r.S:Need(r.me) == r.S:Per() or GetTime() - r.S.t > 2)
	end
	-- Nur noch Würfe der anderen stehen aus, sonst ist alles gezeigt
	local function calm(r)
		if GetTime() < till then return false end
		for k = pos + 1, #r.S.ev do if r.S.ev[k].k ~= "roll" then return false end end
		return true
	end
	-- Zum Greifen muss auch alles gezeigt sein. Werfen alle zugleich, stören die Würfel der anderen nicht.
	function V:Ready()
		local r = ns.round
		if not V:May() then return false end
		if board.parallel then return calm(r) and board:Up(r.me) == true end
		return pos >= #r.S.ev and flying == 0 and GetTime() >= till
	end
	function V:Hand() return board and board:Hand() end
	local function say(text, sound) if board.cap then board.cap:Say(text, sound) end return 1.1 end
	local SHOW = {
		draw = function(r, e) return sly(r.game) and 0 or r.game == "hoch" and say("Alle würfeln!") or (ns.RoundBank(r.game) or r.game == "rennen") and say("Los geht's!") or r.game ~= "kniffel" and say(says(r, e.i, "fängst an", "fängt an")) or 0.3 end,
		hold = function(r, e) return say(says(r, e.i, "hältst " .. e.snap.val[e.i], "hält " .. e.snap.val[e.i]), "place") end,
		bust = function(r, e) return say(says(r, e.i, "bist über 21!", "ist über 21!"), "lose") end,
		dead = function(r, e) return say(says(r, e.i, "bist raus!", "ist raus!"), e.i == r.me and "lose" or "draw") + 0.3 end,
		tie = function(_, e) return say(e.bust and "Alle über 21! Nochmal" or "Gleichstand! Nochmal", "draw") + 0.2 end,
		again = function() return say("Nochmal!") end,
		gone = function(r, e) return say(says(r, e.i, "bist raus", "ist gegangen")) end,
		kick = function(r, e) return say(says(r, e.i, "bist rausgeflogen", "ist rausgeflogen")) end,
		win = function(r, e)
			for _, i in ipairs(e.list) do board:Win(r, i) end
			return say(#e.list > 1 and "Unentschieden!" or e.i == r.me and "Du gewinnst!" or ns.Short(r.seats[e.i].name) .. " gewinnt!", e.i == r.me and "gem" or "place") + 0.5
		end,
	}
	function V:Step()
		local r = ns.round
		if not r or not r.S then return end
		if cur ~= r then V:Begin(r) end
		local ev = r.S.ev
		if not show() then -- niemand sieht zu: gleich den Stand zeigen
			if pos < #ev or flying > 0 then board:Stop() flying, till = 0, 0 pos = #ev put(r, pos) end
		end
		local now = GetTime()
		if flying > 0 and since and now - since > (board.slow or 6) then flying = 0 end -- ein Wurf ist hängen geblieben
		while pos < #ev and now >= till and now >= gap do
			local e = ev[pos + 1]
			if flying > 0 and not (board.parallel and e.k == "roll") then break end
			pos = pos + 1
			local at = pos
			if e.k == "roll" then
				if e.full then
					e.list = {} -- alle Würfel dieses Wurfs, auch wenn der erste bei zugeklapptem Handy fiel
					for k = at, 1, -1 do if ev[k].k == "roll" and ev[k].i == e.i and #e.list < r.S:Per() then table.insert(e.list, 1, ev[k].v) end end
					flying, since = flying + 1, now
					board:Roll(r, e, function() if cur ~= r then return end flying = math.max(0, flying - 1) put(r, at, e.snap) end)
					if board.parallel then gap = now + 0.12 end
				end
			elseif e.k == "move" then
				flying, since = flying + 1, now
				board:Move(r, e, function() if cur ~= r then return end flying = math.max(0, flying - 1) put(r, at, e.snap) end)
			elseif board.big and not SHOW[e.k] then
				flying, since = flying + 1, now
				local d = board:Play(r, e, function() if cur ~= r then return end flying = math.max(0, flying - 1) put(r, at, e.snap) end)
				if d then
					flying = flying - 1
					till = show() and d > 0 and now + d or till
					put(r, at, e.snap)
				end
			else
				local d = SHOW[e.k](r, e)
				till = show() and now + d or 0
				put(r, at, e.snap)
			end
		end
		r.wait = (pos < #ev or flying > 0 or now < till) and now + 0.4 or 0 -- die gespielten warten, bis alles gezeigt ist
		if pos < #ev or flying > 0 or now < till then
			local free = board.parallel and r.state == "play" and calm(r)
			if free then board:Idle(r, false) end
			status:SetText(free and line(r) or "") buttons(r)
			return
		end
		if snap <= #ev then snap = #ev + 0.5 strip(r, r.S:Snap()) end
		if r.state == "play" then
			board:Idle(r, true)
			local at = r.game == "becher" and ns.RoundMoment() or sly(r.game) and r.S.nr or #ev -- dort planen alle zugleich, einmal je Zug melden reicht
			if r.S.due[r.me] and (r.game ~= "becher" or ns.RoundMine()) and r.told ~= at then r.told = at ns.Fire("YOURTURN", { game = "runde" }) UI.Badges() end
		elseif r.state == "over" and not r.closed then
			r.closed = true
			V.result:Open(r)
			if board.big then f:SetAlpha(0.3) end -- sonst scheint der volle Tisch durch die Liste
			UI.Badges()
		end
		status:SetText(line(r)) UI.Fit(status, W - 24, 13, UI.DISPLAY)
		buttons(r)
	end
	f:SetScript("OnUpdate", function(_, dt)
		if board and board.Wiggle then board.Wiggle(dt) end
		if board and board.cap then board.cap:Step(dt, V:Ready() and not board:Held()) end
	end)
	function V:Drop() if board then board:Stop() end cur, board = nil, nil end
	return f
end

local sure = 0
function V:Leave()
	local r = ns.round
	if not r then return end
	if r.state == "play" and not r.bots and r.S.live[r.me] and GetTime() - sure > 4 then
		sure = GetTime()
		if ns.RoundBank(r.game) then ns.Fire("NOTICE", (r.me == ns.RoundRules.Bank(r.S) and "Ohne Bank ist Schluss, der Stand zählt." or r.game == "black" and next(r.S.hand) and "Dein Stand zählt, der Einsatz dieser Hand ist weg." or "Dein Stand mit der Bank zählt.") .. " Nochmal tippen zum Gehen.") return end
		ns.Fire("NOTICE", r.stake and "Wer geht, verliert seine " .. ns.StakeText(r.stake) .. ". Nochmal tippen zum Gehen." or "Die anderen spielen ohne dich weiter. Nochmal tippen zum Gehen.")
		return
	end
	sure = 0
	ns.RoundLeave()
end

---------------------------------------------------------------- Ergebnis
local function buildResult(page)
	local f = UI.Frame(page, W, UI.PAGE_H) f:SetPoint("TOPLEFT") f:SetFrameLevel(page:GetFrameLevel() + 40) f:EnableMouse(true) f:Hide()
	local dim = UI.Tex(f, nil, "BACKGROUND", 0)
	UI.OnStyle(function(s) if s.light then dim:SetVertexColor(0.95, 0.96, 0.98, 0.95) else dim:SetVertexColor(0, 0, 0, 0.88) end end)
	dim:SetPoint("TOPLEFT", 0, 60) dim:SetPoint("BOTTOMRIGHT", 0, -90)
	local rays = UI.Tex(f, "rays", "BORDER", 0, C.gold, 0.4) rays:SetPoint("CENTER", f, "TOP", 0, -84)
	local head = UI.Text(f, 34, "", C.white, UI.DISPLAY) head:SetPoint("CENTER", f, "TOP", 0, -76)
	local sub = UI.Text(f, 12.5, "", C.white) sub:SetPoint("CENTER", f, "TOP", 0, -106)
	local rows = {}
	for i = 1, 5 do
		local r = UI.Panel(f, W - 32, 40, 12) r:SetPoint("TOP", 0, -126 - (i - 1) * 45)
		r.nr = UI.Text(r, 15, i .. ".", C.gold, UI.DISPLAY) r.nr:SetPoint("LEFT", 12, 0)
		r.av = UI.Avatar(r, 30):Face() r.av:SetPoint("LEFT", 34, 0)
		r.n = UI.Text(r, 13.5, "", C.white, UI.TEXT, "LEFT") r.n:SetPoint("LEFT", 73, 0)
		r.v = UI.Text(r, 14, "", C.gold, UI.DISPLAY, "RIGHT") r.v:SetPoint("RIGHT", -14, 0)
		rows[i] = r
	end
	f.rows = rows
	local small = {} f.small = small
	for i = 1, 20 do
		local r = UI.Panel(f, 126, 22, 7) r:SetPoint("TOPLEFT", 16 + math.floor((i - 1) / 10) * 130, -122 - (i - 1) % 10 * 23.6)
		r.nr = UI.Text(r, 10, i .. ".", C.gold, UI.TEXT, "RIGHT") r.nr:SetPoint("RIGHT", r, "LEFT", 19, 0)
		r.av = UI.Avatar(r, 18):Face() r.av:SetPoint("LEFT", 21, 0)
		r.n = UI.Text(r, 10.5, "", C.white, UI.TEXT, "LEFT") r.n:SetPoint("LEFT", 42, 0)
		r.v = UI.Text(r, 10.5, "", C.gold, UI.DISPLAY, "RIGHT") r.v:SetPoint("RIGHT", -5, 0)
		small[i] = r
	end
	local gold = UI.Text(f, 13, "", C.gold, UI.DISPLAY) gold:SetPoint("CENTER", f, "TOP", 0, -366)
	local again = UI.Button(f, W - 64, 46, "Nochmal", "gold", "again", function()
		local r = ns.round
		if not r or r.state ~= "over" then return end
		ns.RoundClose()
		-- Hat schon einer aus der Runde wieder eingeladen, dort mitmachen
		for id, i in pairs(ns.incoming) do if i.round and i.game == r.game and i.stake == r.stake and i.guild == r.guild then for _, s in ipairs(r.seats) do if s.name == i.from then ns.Accept(id) return end end end end
		if r.bots then ns.RoundBots(r.game, r.mode, r.stake, r.opt) else ns.RoundOpen(r.game, r.mode, r.stake, r.cap, r.guild ~= nil) end
	end, 17)
	again:SetPoint("TOP", 0, -386)
	UI.Button(f, W - 64, 40, "Fertig", "glass", nil, function() ns.RoundClose() end, 15):SetPoint("TOP", 0, -440)
	local conf = UI.Confetti(f, W, UI.PAGE_H) conf:SetFrameLevel(f:GetFrameLevel() + 5)
	local time = 0
	f:SetScript("OnUpdate", function(_, dt) time = time + dt rays:SetRotation(time * 0.35) end)
	local WHY = { gone = "gegangen", kick = "weg", one = "raus", bust = "über 21", low = "" }
	-- Was jeder in den einzelnen Durchgängen hatte: { 6, 2 } heißt 6, dann im Stechen 2
	local function heats(r)
		local l, S = {}, r.S
		for i = 1, #r.seats do l[i] = {} end
		if r.game ~= "hoch" and r.game ~= "ein" then return l end
		local function add(s) for i = 1, #r.seats do if s.heat and s.heat[i] and (s.val[i] or 0) > 0 then table.insert(l[i], s.val[i]) end end end
		for _, e in ipairs(S.ev) do if e.k == "tie" then add(e.snap) end end
		add(S)
		return l
	end
	-- Sieger zuerst, dann wer im Stechen am weitesten kam, dann nach Punkten, beim Todeswurf der zuletzt Ausgeschiedene
	local function order(r, had)
		local S, rank, l = r.S, {}, {}
		for k, e in ipairs(S.ev) do
			if r.game == "becher" then for i = 1, #r.seats do if not e.snap.live[i] and not rank[i] then rank[i] = k end end end
			if e.k == "dead" then rank[e.i] = k elseif e.k == "boom" then for _, i in ipairs(e.list) do rank[i] = k end
			elseif e.k == "turn" and e.steps then for q, l in ipairs({ e.steps[1].fell, e.steps[2] and e.steps[2].fell or {}, e.steps[3] and e.steps[3].fell or {}, e.drown }) do for _, i in ipairs(l) do rank[i] = k + q / 5 end end end
		end
		for i = 1, #r.seats do
			local p = (r.game == "tod" or r.game == "bombe" or r.game == "arena" or r.game == "spur" or r.game == "becher") and (rank[i] or 0) or S.val[i] or 0
			if S.out[i] == "bust" then p = 0 - p end
			p = p + 100 * #had[i]
			if S.net then l[i] = { i = i, p = S.net[i] } else
			if S.gone[i] then p = p - 10000 end
			for _, w in ipairs(S.win) do if w == i then p = p + 100000 end end
			l[i] = { i = i, p = p } end
		end
		table.sort(l, function(a, b) if a.p ~= b.p then return a.p > b.p end return a.i < b.i end)
		return l
	end
	local function among(l, i) for _, k in ipairs(l) do if k == i then return true end end return false end
	function f:Open(r)
		local S, mine = r.S, false
		for _, i in ipairs(S.win) do mine = mine or i == r.me end
		local own = S.net and S.net[r.me]
		if own then mine = own > 0 end
		local shared, first = #S.win > 1, S.win[1]
		local text = mine and (shared and "Geteilter Sieg!" or "Sieg!") or ns.Short(r.seats[first].name) .. (shared and " und andere" or " gewinnt")
		if own then text = own > 0 and "Gewonnen!" or own < 0 and "Verloren" or "Plus minus null" end
		head:SetText(text) UI.Fit(head, W - 30, mine and 34 or 26, UI.DISPLAY)
		local c = mine and C.gold or C.white head:SetTextColor(c[1], c[2], c[3], 1)
		sub:SetText(ns.GAME_NAME[r.game] .. ", " .. ns.ModeName(r.game, r.mode)) UI.Fit(sub, W - 30, 12.5)
		local had = heats(r)
		local big = ns.RoundBig(r.game)
		for k, w in ipairs(small) do w:SetShown(big and k <= #r.seats) w:SetWidth(#r.seats <= 10 and W - 32 or 126) end
		for k, e in ipairs(order(r, had)) do
			local s, w = r.seats[e.i], (big and small or rows)[k]
			if big then
				w.av:Set(s.name, s.class, s.bot)
				w.v:SetText(S.net and V.Amount(r, S.net[e.i]):gsub("Gold", "G"):gsub("Silber", "S"):gsub(" Chips?", "") or S.gone[e.i] and "weg" or (r.game == "arena" or r.game == "spur") and (S.score[e.i] > 0 and S.score[e.i] .. " raus" or among(S.win, e.i) and "Sieg" or "") or r.game == "becher" and among(S.win, e.i) and S.val[e.i] > 0 and S.val[e.i] .. " Würfel" or r.game == "rallye" and "Feld " .. S.val[e.i] or r.game == "rennen" and S.val[e.i] .. " P." or S.out[e.i] and "raus" or "Sieg") UI.Fit(w.v, 44, 10.5, UI.DISPLAY, 7)
				w.n:SetText(nameOf(r, e.i)) UI.Fit(w.n, (#r.seats <= 10 and 208 or 80) - math.min(44, w.v:GetStringWidth()), 10.5, nil, 7)
			else
			w.av:Set(s.name, s.class, s.bot)
			w.n:SetText(nameOf(r, e.i)) UI.Fit(w.n, 120, 13.5)
			local out = S.out[e.i]
			w.v:SetText((S.gone[e.i] and "gegangen") or out and WHY[out] ~= "" and WHY[out] or r.game == "tod" and "bleibt übrig" or #had[e.i] > 1 and table.concat(had[e.i], ", dann ", #had[e.i] - 1) or S.val[e.i] and S.val[e.i] > 0 and S.val[e.i] or "") UI.Fit(w.v, 86, 14, UI.DISPLAY) end
		end
		for k, w in ipairs(rows) do w:SetShown(not big and k <= #r.seats) end
		gold:SetText(not r.stake and "" or mine and (#r.seats == 2 and ns.StakeText(r.stake) .. " stehen für dich auf dem Deckel" or "Jeder schuldet dir " .. ns.StakeText(r.stake) .. ", siehe Deckel")
			or "Deine " .. ns.StakeText(r.stake) .. " an " .. ns.Short(r.seats[first].name) .. " stehen auf dem Deckel")
		if ns.RoundRules.SHARED[r.game] and r.stake then
			local part = ns.GoldText(math.floor(r.stake * 100 / #S.win))
			gold:SetText(#S.win == #r.seats and "Alle gewinnen, keiner zahlt" or mine and "Jeder Verlierer schuldet dir " .. part or #S.win == 1 and "Deine " .. ns.StakeText(r.stake) .. " an " .. ns.Short(r.seats[first].name) .. " stehen auf dem Deckel" or "Du schuldest jedem der " .. #S.win .. " Sieger " .. part)
		end
		if own then own = own / ns.RoundUnit(r.game) end
		if own and r.stake then
			local bank = ns.RoundRules.Bank(S)
			gold:SetText(r.me == bank and "Was offen ist, steht bei jedem auf dem Deckel" or own == 0 and "Zwischen dir und der Bank ist nichts offen"
				or own > 0 and ns.StakeText(own * r.stake) .. " stehen für dich auf dem Deckel" or "Deine " .. ns.StakeText(-own * r.stake) .. " an " .. ns.Short(r.seats[bank].name) .. " stehen auf dem Deckel")
		end
		UI.Fit(gold, W - 30, 13, UI.DISPLAY)
		if ns.Style().flat then rays:SetVertexColor(0.40, 0.70, 1, mine and 0.45 or 0) else rays:SetVertexColor(1, 0.8, 0.35, mine and 0.5 or 0.1) end
		f:Show()
		UI.Tween("rundeende", 0.45, 0, 1, function(v) f:SetAlpha(math.max(0, math.min(1, v * 1.5))) rays:SetSize(math.max(1, 300 * v), math.max(1, 300 * v)) end, "back")
		if mine then conf:Burst() UI.Blaze() end
		if show() or not r.bots then ns.Sound(mine and "win" or "lose") end
	end
	return f
end

---------------------------------------------------------------- Zusammensetzen
function UI.BuildRound()
	local page = UI.NewPage("runde", "Runde")
	V.idle, V.lobby, V.table, V.result = buildIdle(page), buildLobby(page), buildTable(page), buildResult(page)
	local function refresh()
		local r = ns.round
		local on = r and r.S and "table" or r and "lobby" or "idle"
		V.idle:SetShown(on == "idle") V.lobby:SetShown(on == "lobby") V.table:SetShown(on == "table")
		if not (r and r.state == "over") then V.result:Hide() end
		if on == "table" then V:Step() else V:Drop() end
		if on == "lobby" then V.lobby:Refresh(r) elseif on == "idle" then V.idle:Refresh() end
		UI.Badges()
	end
	function page:OnOpen() if not ns.round then V.idle:Refresh() end end
	ns.On("ROUND", refresh)
	-- eigener Takt, damit der Tisch auch bei geschlossenem Handy weiterläuft
	C_Timer.NewTicker(0.1, function() if ns.round and ns.round.S then V:Step() end end)
	ns.On("ROUNDSTART", function() ns.reopen = nil if not (ns.InCombat() and ns.db.opts.combatHide) then ns.OpenPhone("runde") end end)
	refresh()
end
