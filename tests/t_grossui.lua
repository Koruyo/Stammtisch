-- Oberfläche der großen Runden: Auswahl, Warteraum, die drei Tische, Ergebnis
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local function setup(a, style)
	local o = a.ns.db.opts
	o.welcomed, o.fx, o.goldTold, o.style = true, false, true, style or "nd"
	if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end
	a.ns.UI.Restyle() a.ns.OpenPhone("runde") a.ns.UI.GoKey("runde")
end
local function one(style)
	local w = W.New() local a = Client.New(w, "Anna", { ui = true }) w:Run(3) setup(a, style) w:Run(2)
	return w, a, a.ns.UI
end
local function group(n) local w, c = L.group(n, { { ui = true } }) w.limit = true setup(c[1]) w:Run(1) return w, c, c[1].ns.UI end
local function see(c, text, plain) for _, f in ipairs(c.frames) do if f._kind == "font" and f.text ~= "" and f:IsVisible() and (f.text == text or not plain and f.text:find(text, 1, true)) then return f end end end
local function click(T, c, text, part)
	local f = see(c, text, not part) T.ok(f, "zu sehen: " .. text)
	while f and not f.scripts.OnClick do f = f.parent end
	T.ok(f and f.enabled, "anklickbar: " .. text) f.scripts.OnClick(f)
end
local function drag(c, w, hand, x, y)
	c.mx, c.my, c.down = 0, 0, true hand:Fire("OnMouseDown", "LeftButton") w:Run(0.2)
	c.mx, c.my = x, y w:Run(0.2)
	c.down = false hand:Fire("OnMouseUp", "LeftButton") w:Run(0.1)
end
local function wait(T, w, fn, text) for _ = 1, 3000 do if fn() then return end w:Run(0.1) end T.ok(false, "wartet vergeblich: " .. (text or "")) end
-- mein Zug mit der Maus
local function mine(T, a, w)
	local v, r = a.ns.UI.RoundView, a.ns.round
	local S, b = r.S, v.boards[r.game]
	if r.game == "bombe" then
		local j repeat j = math.random(#r.seats) until j ~= r.me and S.live[j]
		drag(a, w, v:Hand(), b.at[j][1], b.at[j][2])
	elseif r.game == "lava" then
		local f repeat f = math.random(16) until S.floor[f] b.tiles[f]:Fire("OnClick")
	elseif a.ns.RoundCanSpin() then drag(a, w, v:Hand(), 30, 10)
	else b.cells[math.random(49)]:Fire("OnClick") click(T, a, " setzen", true) end
	w:Run(0.3)
end
local function others(c)
	for i = 2, #c do
		local N = c[i].ns local r = N.round
		if r and r.state == "play" and N.RoundMine() then
			if r.game == "bombe" then local j repeat j = math.random(#r.seats) until j ~= r.me and r.S.live[j] N.RoundPass(j)
			elseif r.game == "lava" then local f repeat f = math.random(16) until r.S.floor[f] N.RoundPick(f)
			elseif N.RoundCanSpin() then N.RoundSpin() else N.RoundBet(math.random(50)) end
		end
	end
end
local function finish(T, w, c)
	local v = c[1].ns.UI.RoundView
	for _ = 1, 6000 do
		if v.result:IsShown() then return end
		others(c)
		if v:Ready() then mine(T, c[1], w) end
		w:Run(0.2)
	end
	local r = c[1].ns.round T.ok(false, "endet nicht: " .. r.game .. " " .. r.state .. " dran " .. tostring(r.S.due[1]) .. " asked " .. tostring(r.asked) .. " letztes " .. r.S.ev[#r.S.ev].k .. " wait " .. tostring(r.S.wait) .. " raus " .. tostring(r.S.out[1]) .. " Ready " .. tostring(v:Ready()) .. " Drehung " .. tostring(r.S.nr))
end
local function running(T, n, game, mode, stake, cap)
	local w, c, UI = group(n)
	T.ok(c[1].ns.RoundOpen(game, mode, stake, cap)) w:Run(2)
	for i = 2, n do T.ok(c[i].ns.Accept((next(c[i].ns.incoming)), true)) if i % 4 == 0 then w:Run(1) end end
	w:Run(8) T.eq(#c[1].ns.round.seats, n)
	return w, c, UI
end
local ALL = { { "bombe", "5" }, { "lava", "g" }, { "roulette", "3" } }

return {
	["Die großen Spiele stehen zur Wahl und lassen sich gleich üben"] = function(T)
		local w, a, UI = one()
		for n, g in pairs({ ["Gobbo-Bombe"] = "bombe", Lavaboden = "lava", Roulette = "roulette" }) do
			click(T, a, n) click(T, a, "Üben gegen sieben Gobbos") T.eq(a.ns.round.game, g) T.eq(a.ns.round.mode, a.ns.MODES[g][1].id) w:Run(1) a.ns.RoundLeave() w:Run(1)
		end
		click(T, a, "Todeswurf") T.ok(see(a, "Üben gegen drei Gobbos", true)) T.ok(see(a, "Bis zu 5 Leute")) click(T, a, "Lavaboden") T.ok(see(a, "Bis zu 20 Leute"))
	end,
	["Üben mit der Maus bis zum Ergebnis, in allen drei Styles"] = function(T)
		for k, style in ipairs({ "nd", "hl", "on" }) do
			local w, a, UI = one(style)
			for _, g in ipairs(ALL) do
				a.ns.RoundBots(g[1], g[2]) w:Run(1) finish(T, w, { a })
				T.eq(a.ns.round.state, "over") for i = 1, 8 do T.ok(UI.RoundView.result.small[i]:IsVisible()) end
				click(T, a, "Fertig") w:Run(1) T.eq(a.ns.round, nil)
			end
		end
	end,
	["Funken und Explosionen hängen an einem Platz, sonst zeichnet WoW sie nicht"] = function(T)
		for _, g in ipairs(ALL) do
			local w, a, UI = one() a.ns.db.opts.fx = true
			a.ns.RoundBots(g[1], g[2]) w:Run(1)
			local v, seen = UI.RoundView, 0
			for _ = 1, 150 do
				if v.result:IsShown() then break end
				if v:Ready() then mine(T, a, w) end w:Run(0.3)
				for _, f in ipairs(a.frames) do
					if f._kind == "tex" and type(f._tex) == "string" and (f._tex:find("p_ember") or f._tex:find("gr_funke") or f._tex:find("gr_rauch") or f._tex:find("gr_knall")) and f:IsVisible() then
						local p = f.parent
						while p and p.parent and p ~= UI.screen do T.ok(next(p._points), g[1] .. ": Rahmen ohne Platz um " .. f._tex) p = p.parent end
						seen = seen + 1
					end
				end
			end
			T.ok(seen > 0, g[1])
		end
	end,
	["Handy zu und wieder auf: Lava, Chips und Bombe zeigen den jetzigen Stand"] = function(T)
		local function shut(w, a, sec) a.ns.ClosePhone() w:Run(sec) a.ns.OpenPhone("runde") a.ns.UI.GoKey("runde") w:Run(0.3) end
		for s = 1, 4 do
			math.randomseed(s)
			local w, a, UI = one() a.ns.RoundBots("lava", "g") w:Run(1)
			local v, r = UI.RoundView, a.ns.round wait(T, w, function() return v:Ready() end, "Lava")
			mine(T, a, w) a.ns.ClosePhone() for _ = 1, 200 do w:Run(0.2) if r.state == "over" or r.S.due[1] and r.S.phase == "play" and not r.S.pick[1] then break end end
			if r.state == "play" then shut(w, a, 0.1) for f = 1, 16 do T.eq(v.boards.lava.tiles[f]:IsShown(), r.S.floor[f] and true or false, "Platte " .. f) end end
		end
		local w, a, UI = one() a.ns.RoundBots("roulette", "3") w:Run(1)
		local v, r = UI.RoundView, a.ns.round
		wait(T, w, function() return v:Ready() end, "setzen") mine(T, a, w) wait(T, w, function() return r.S.nr >= 1 and #r.S.ev > 0 and r.S.ev[#r.S.ev].k ~= "bet" end, "dreht") a.ns.ClosePhone()
		for _ = 1, 100 do w:Run(0.2) if r.state == "over" or next(r.S.bets or {}) and r.S.due[r.me] then break end end
		if r.state == "play" then
			shut(w, a, 0.1) local want = {} for _, s in pairs(r.S.bets) do want[s] = true end
			for s, b in pairs(v.boards.roulette.cells) do T.eq(b.chip:IsShown(), want[s] or false, "Chip " .. s) T.ok(not b.hit:IsShown()) end
		end
		w, a, UI = one() a.ns.RoundBots("bombe", "10") w:Run(1) v, r = UI.RoundView, a.ns.round
		local body for _, f in ipairs(a.frames) do if f._kind == "tex" and type(f._tex) == "string" and f._tex:find("gr_bombe") and f.parent.parent == v.boards.bombe then body = f end end T.ok(body, "Bombe gefunden")
		for _ = 1, 400 do if v:Ready() then mine(T, a, w) end if (body._rot or 0) ~= 0 or r.state == "over" then break end w:Run(0.05) end
		T.ok((body._rot or 0) ~= 0, "fliegt gekippt") shut(w, a, 0.4) T.eq(body._rot, 0, "wieder gerade")
	end,
	["Nichts geschieht ohne Hand"] = function(T)
		local w, a, UI = one()
		for _, g in ipairs(ALL) do
			a.ns.RoundBots(g[1], g[2]) w:Run(1) wait(T, w, function() return not a.ns.round or a.ns.round.state == "over" or a.ns.round.S.gone[1] or a.ns.round.S.out[1] or UI.RoundView:Ready() end, g[1])
			if UI.RoundView:Ready() then local n = #a.ns.round.S.ev w:Run(40) T.ok(UI.RoundView:Ready(), g[1]) T.ok(a.ns.round.S.due[1]) end
			a.ns.RoundLeave() w:Run(1)
		end
	end,
	["Bombe: losgelassen bei jemandem fliegt sie dorthin, in der Mitte bleibt sie liegen"] = function(T)
		local w, c, UI = running(T, 6, "bombe", "10") local a, v = c[1], UI.RoundView
		a.ns.RoundStart() w:Run(8) wait(T, w, function() others(c) return v:Ready() end, "dran")
		local n, cur = #w.rolls, a.ns.round.S.cur drag(a, w, v:Hand(), 8, -5) w:Run(1) T.eq(#w.rolls, n, "nur angefasst") T.ok(v:Ready())
		local b = v.boards.bombe drag(a, w, v:Hand(), b.at[4][1] * 0.8, b.at[4][2] * 0.8) w:Run(0.5)
		T.eq(w.rolls[n + 1].hi, 104) T.eq(w.rolls[n + 2].hi, cur) T.eq(#w.rolls, n + 2)
	end,
	["Bombe: jemanden anklicken geht auch, Ausgeschiedene nicht"] = function(T)
		local w, c, UI = running(T, 5, "bombe", "10") local a, v = c[1], UI.RoundView
		a.ns.RoundStart() w:Run(8) c[3].ns.RoundLeave() w:Run(2) wait(T, w, function() others(c) return v:Ready() end, "dran")
		local n, b, k = #w.rolls, v.boards.bombe, c[3].ns.round and 3 or nil
		for i, s in ipairs(a.ns.round.seats) do if s.name == "Cora" then k = i end end
		b.seats[k]:Fire("OnClick") w:Run(0.5) T.eq(#w.rolls, n) b.seats[k == 2 and 3 or 2]:Fire("OnClick") w:Run(0.5) T.eq(#w.rolls, n + 2)
	end,
	["Roulette: erst antippen, dann setzen, die Grenze der Bank meldet sich"] = function(T)
		local w, c, UI = running(T, 3, "roulette", "3", 10, 100) local a, v = c[1], UI.RoundView
		a.ns.RoundLeave() w:Run(3) -- jetzt lädt Bert ein und ist die Bank
		c[2].ns.RoundOpen("roulette", "3", 10, 100) w:Run(2) for _, i in ipairs({ 1, 3 }) do c[i].ns.Accept((next(c[i].ns.incoming)), true) end w:Run(5) c[2].ns.RoundStart() w:Run(8)
		wait(T, w, function() return v:Ready() end, "setzen")
		local n, b = #w.rolls, v.boards.roulette
		b.cells[8]:Fire("OnClick") w:Run(0.3) T.eq(#w.rolls, n) click(T, a, " setzen", true) w:Run(0.5) T.eq(#w.rolls, n, "35 zu 1 sind mehr als zehn Einsätze") T.ok(a.notices[#a.notices]:find("Bank"))
		b.cells[38]:Fire("OnClick") w:Run(0.3) T.ok(see(a, "10 Silber auf Rot setzen")) click(T, a, "10 Silber auf Rot setzen") w:Run(0.5) T.eq(#w.rolls, n + 1)
		T.ok(see(a, "höchstens"), "Grenze steht da")
	end,
	["Roulette um Gold: der Betrag der Bank steht beim Eröffnen und wächst mit dem Einsatz"] = function(T)
		local w, c, UI = group(4) local a, v = c[1], UI.RoundView
		click(T, a, "Lavaboden") v.row:Set(true) w:Run(0.2) T.ok(not v.bank:IsVisible())
		click(T, a, "Roulette") v.row:Set(true) v.row:Put(50) w:Run(0.2) T.ok(v.bank:IsVisible()) T.eq(v.bank.money:Get(), 2000)
		v.bank.money:Put(500) v.row:Put(100) T.eq(v.bank.money:Get(), 500, "selbst gewählt bleibt")
		click(T, a, "Runde um 1 Gold eröffnen") w:Run(2) T.eq(a.ns.round.cap, 500) T.eq(c[2].ns.incoming[(next(c[2].ns.incoming))].cap, 500)
	end,
	["Einladung zum Roulette sagt, was man höchstens verliert"] = function(T)
		local w, c, UI = L.group(2, { nil, { ui = true } }) setup(c[2]) UI = c[2].ns.UI
		c[1].ns.RoundOpen("roulette", "5", 100, 5000) w:Run(3) c[2].ns.Accept((next(c[2].ns.incoming))) w:Run(1) T.ok(see(c[2], "höchstens 5 Gold"))
	end,
	["Zu zwanzigst: Warteraum, Tisch und Ergebnis zeigen alle"] = function(T)
		for _, g in ipairs(ALL) do
			local w, c, UI = running(T, 20, g[1], g[2], 10, g[1] == "roulette" and 400 or nil) local a, v = c[1], UI.RoundView
			for i = 1, 20 do T.ok(v.lobby.small[i]:IsVisible()) end T.ok(see(a, "Tilda")) click(T, a, "Los geht's") w:Run(10) T.eq(a.ns.round.state, "play")
			finish(T, w, c) w:Run(1) for i = 1, 20 do T.ok(v.result.small[i]:IsVisible()) end
		end
	end,
	["Langsame lassen sich zusammen rauswerfen"] = function(T)
		local w, c, UI = running(T, 6, "lava", "g") local a, v = c[1], UI.RoundView
		a.ns.RoundStart() w:Run(8) wait(T, w, function() return v:Ready() end) mine(T, a, w) w:Run(50) click(T, a, "5 Langsame rauswerfen") w:Run(2) T.eq(a.ns.round.state, "over")
	end,
	["Handy zu und wieder auf: der Tisch zeigt den Stand"] = function(T)
		local w, a, UI = one()
		for _, g in ipairs(ALL) do a.ns.RoundBots(g[1], g[2]) w:Run(4) a.ns.ClosePhone() w:Run(20) a.ns.OpenPhone("runde") w:Run(1) if a.ns.round.state == "play" then finish(T, w, { a }) end a.ns.RoundClose() a.ns.RoundLeave() w:Run(1) end
	end,
	["Gehen fragt nach und sagt, was mit dem Gold ist"] = function(T)
		local w, c, UI = running(T, 4, "roulette", "3", 10, 400) local a = c[1]
		a.ns.RoundStart() w:Run(8) UI.RoundView:Leave() T.ok(a.ns.round) T.ok(a.notices[#a.notices]:find("Ohne Bank ist Schluss")) UI.RoundView:Leave() T.eq(a.ns.round, nil)
	end,
}
