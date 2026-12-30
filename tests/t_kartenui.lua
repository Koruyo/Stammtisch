-- Oberfläche von Gobbo-Rennen und Blackjack
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local function setup(a, style)
	local o = a.ns.db.opts
	o.welcomed, o.fx, o.goldTold, o.style = true, true, true, style or "nd"
	if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end
	a.ns.UI.Restyle() a.ns.OpenPhone("runde") a.ns.UI.GoKey("runde")
end
local function one(style) local w = W.New() local a = Client.New(w, "Anna", { ui = true }) w:Run(3) setup(a, style) w:Run(2) return w, a, a.ns.UI end
local function group(n) local w, c = L.group(n, { { ui = true } }) w.limit = true setup(c[1]) w:Run(1) return w, c, c[1].ns.UI end
local function see(c, text, plain) for _, f in ipairs(c.frames) do if f._kind == "font" and f.text ~= "" and f:IsVisible() and (f.text == text or not plain and tostring(f.text):find(text, 1, true)) then return f end end end
local function click(T, c, text, part)
	local f = see(c, text, not part) T.ok(f, "zu sehen: " .. text)
	while f and not f.scripts.OnClick do f = f.parent end
	T.ok(f and f.enabled, "anklickbar: " .. text) f.scripts.OnClick(f)
end
local function drag(c, w, hand, x, y)
	c.mx, c.my, c.down = 0, 0, true hand:Fire("OnMouseDown", "LeftButton") w:Run(0.2)
	c.mx, c.my = x, y w:Run(0.2) c.down = false hand:Fire("OnMouseUp", "LeftButton") w:Run(0.1)
end
local function wait(T, w, fn, text) for _ = 1, 3000 do if fn() then return end w:Run(0.1) end T.ok(false, "wartet vergeblich: " .. (text or "")) end
local function mine(T, a, w)
	local v, S = a.ns.UI.RoundView, a.ns.round.S
	local b = v.boards[a.ns.round.game]
	if a.ns.round.game == "rennen" then b.pens[math.random(6)]:Fire("OnClick")
	elseif not a.ns.RoundCanDeal() and S.Points(S.hand[1]) >= 16 and S.bet[1] == 1 then click(T, a, "Halten")
	else drag(a, w, v:Hand(), -80, -120) end
	w:Run(0.3)
end
local function others(c)
	for i = 2, #c do local N = c[i].ns local r = N.round
		if r and r.state == "play" and N.RoundMine() then
			if r.game == "rennen" then N.RoundRunner(math.random(6)) elseif N.RoundCanDeal() then N.RoundDeal()
			elseif r.S.Points(r.S.hand[r.me]) >= 15 and r.S.bet[r.me] == 1 then N.RoundStay() else N.RoundCard() end
		end
	end
end
local function finish(T, w, c)
	local v = c[1].ns.UI.RoundView
	for _ = 1, 6000 do if v.result:IsShown() then return end others(c) if v:Ready() then mine(T, c[1], w) end w:Run(0.2) end
	T.ok(false, "endet nicht")
end
local function running(T, n, game, mode, stake, cap)
	local w, c, UI = group(n)
	T.ok(c[1].ns.RoundOpen(game, mode, stake, cap)) w:Run(2)
	for i = 2, n do T.ok(c[i].ns.Accept((next(c[i].ns.incoming)), true)) if i % 4 == 0 then w:Run(1) end end
	w:Run(8) T.eq(#c[1].ns.round.seats, n) return w, c, UI
end
-- Blackjack mit vorgegebenen Karten: Platz me hat die Oberfläche. ok(P, h): passen die ersten Hände h[2], h[3] ...?
local function table_(T, n, me, ok)
	local o = {} for i = 1, n do o[i] = { money = 1e13 } end o[me].ui = true
	local w, c = L.group(n, o) w.limit = true setup(c[me]) w:Run(1)
	T.ok(c[1].ns.RoundOpen("black", "3", 1000, 30000)) w:Run(2) for i = 2, n do c[i].ns.Accept((next(c[i].ns.incoming)), true) end w:Run(8) c[1].ns.RoundStart() w:Run(7)
	wait(T, w, function() return c[1].ns.RoundCanDeal() end) w:Run(2)
	local S, K = c[1].ns.round.S, c[1].ns.RoundRules
	for v = 1, 50000 do
		local t = K.New("black", "3", n, S.id, S.opt) t:Entry(1, 1, n, 0) t:Entry(1, v, t:Give(), 0)
		if t.stage == "act" and ok(K.Points, t.hand) then w.force = { v } break end
	end
	c[1].ns.RoundDeal()
	return w, c, c[me].ns.UI.RoundView, c[me].ns.round.S, c[me].ns.UI.RoundView.boards.black
end
local function hard(l, p) return p(l) == 12 and l[1] % 13 ~= 1 and l[2] % 13 ~= 1 end
local GAMES = { { "rennen", "1" }, { "rennen", "3" }, { "black", "3" } }

return {
	["Neun Spiele stehen zur Wahl, die neuen lassen sich gleich üben"] = function(T)
		local w, a, UI = one()
		for _, n in ipairs({ "Lava-Arena", "Gobbo-Bombe", "Roulette", "Gobbo-Rennen", "Blackjack", "Hoher Wurf", "Todeswurf", "Einundzwanzig", "Kniffel" }) do T.ok(see(a, n, true), n) end
		click(T, a, "Gobbo-Rennen") click(T, a, "Üben gegen sieben Gobbos") T.eq(a.ns.round.game, "rennen") w:Run(1) a.ns.RoundLeave() w:Run(1)
		click(T, a, "Blackjack") T.ok(see(a, "Bis zu 7 Leute", false)) click(T, a, "Üben gegen drei Gobbos") T.eq(a.ns.round.game, "black") a.ns.RoundLeave() w:Run(1)
		click(T, a, "Gobbo-Bombe") T.ok(see(a, "Bis zu 20 Leute"))
	end,
	["Üben mit der Maus bis zum Ergebnis, in allen drei Styles"] = function(T)
		for _, style in ipairs({ "nd", "hl", "on" }) do
			local w, a, UI = one(style)
			for _, g in ipairs(GAMES) do
				a.ns.RoundBots(g[1], g[2]) w:Run(1) finish(T, w, { a }) T.eq(a.ns.round.state, "over")
				for i = 1, #a.ns.round.seats do T.ok(UI.RoundView.result.small[i]:IsVisible()) end click(T, a, "Fertig") w:Run(1)
			end
		end
	end,
	["Nichts geschieht ohne Hand"] = function(T)
		local w, a, UI = one()
		for _, g in ipairs(GAMES) do
			a.ns.RoundBots(g[1], g[2]) w:Run(1) wait(T, w, function() return a.ns.round.state == "over" or UI.RoundView:Ready() end, g[1])
			if a.ns.round.state ~= "over" then local S = a.ns.round.S local function mine() return S.hand and #S.hand[1] or S.pick[1] or 0 end local n = mine() w:Run(40) T.ok(UI.RoundView:Ready(), g[1]) T.eq(mine(), n, g[1]) end
			a.ns.RoundLeave() w:Run(1)
		end
	end,
	["Rennen: Der Lauf passt zur Reihenfolge und zeigt sie bei jedem gleich"] = function(T)
		local _, a, UI = one()
		for seed = 1, 400 do
			local o = { 1, 2, 3, 4, 5, 6 } for i = 6, 2, -1 do local j = math.random(i) o[i], o[j] = o[j], o[i] end
			local p = UI.RacePlan({ order = o, seed = seed * 911 }) local done, at, home = {}, {}, {}
			for g = 1, 6 do T.ok(math.abs(UI.RaceWay(p[g], 0)) < 1e-9, "Start") T.near(UI.RaceWay(p[g], p[g].T), 1, 1e-6) end
			for k = 1, 500 do for g = 1, 6 do local x = UI.RaceWay(p[g], k / 500) T.ok(x > (at[g] or -1) - 0.004, "läuft nicht rückwärts") T.ok(x < 1 or k / 500 >= p[g].T - 0.003, "zu früh im Ziel") at[g] = x if x >= 1 and not home[g] then home[g] = true done[#done + 1] = g end end end
			T.eq(table.concat(done), table.concat(o))
		end
	end,
	["Rennen: Das Ergebnis steht erst da, wenn sie im Ziel sind"] = function(T)
		local w, a, UI = one() local v = UI.RoundView a.ns.RoundBots("rennen", "1") wait(T, w, function() return v:Ready() end)
		mine(T, a, w) wait(T, w, function() return v.boards.rennen:Racing() end, "Start") T.eq(a.ns.round.S.phase, "over") T.ok(v.boards.rennen.track:IsVisible())
		w:Run(6) T.ok(not v.result:IsShown(), "noch unterwegs") T.ok(not see(a, "gewinnt!")) w:Run(9) T.ok(v.result:IsShown())
	end,
	["Blackjack: Karte aus dem Kasten ziehen, Halten, Verdoppeln"] = function(T)
		for seed = 1, 6 do
			math.randomseed(seed)
			local w, c, UI = running(T, 3, "black", "5", 1000, 30000) local a, v = c[1], UI.RoundView
			a.ns.RoundLeave() w:Run(3) c[2].ns.RoundOpen("black", "5", 1000, 30000) w:Run(2) for _, i in ipairs({ 1, 3 }) do c[i].ns.Accept((next(c[i].ns.incoming)), true) end w:Run(5) c[2].ns.RoundStart() w:Run(8)
			local function due() return a.ns.round.state == "over" or v:Ready() end
			wait(T, w, function() others(c) return due() end, "Karten")
			local r = a.ns.round local S = r.S
			if S.due[r.me] then
				T.ok(see(a, "Karte", true)) T.ok(v.boards.black.twice:IsVisible() == a.ns.RoundCanDouble())
				if seed % 3 == 0 then local n = #S.hand[r.me] drag(a, w, v:Hand(), -80, -100) w:Run(0.6) T.eq(#v.boards.black.own.list, n + 1)
				elseif seed % 3 == 1 then click(T, a, "Halten") w:Run(1) T.ok(not S.due[r.me] or S.nr > 1)
				else click(T, a, "Verdoppeln") w:Run(1) T.eq(#v.boards.black.own.list, 3) end
			end
		end
	end,
	["Blackjack: Was die Karten zeigen, steht genauso in den Regeln"] = function(T)
		local w, a, UI = one() local v = UI.RoundView a.ns.RoundBots("black", "3") w:Run(1) local r, b, n = a.ns.round, v.boards.black, 0
		for _ = 1, 4000 do
			if v.result:IsShown() then break end
			if v:Ready() then
				w:Run(1) local S = r.S
				if S.stage == "act" and v:Ready() then n = n + 1 T.eq(table.concat(b.own.list, "."), table.concat(S.hand[1], ".")) T.eq(table.concat(b.dealer.list, "."), table.concat(S.dealer, ".")) for i, s in pairs(b.hands) do T.eq(table.concat(s.hand.list, "."), table.concat(S.hand[i] or {}, "."), "Platz " .. i) end end
				if v:Ready() then mine(T, a, w) end
			end
			w:Run(0.2)
		end
		T.ok(n > 0)
	end,
	["Blackjack: Die Bank zeigt ihre Karten und sagt, was sie hat"] = function(T)
		local w, a, UI = one() local v = UI.RoundView a.ns.RoundBots("black", "10") local seen = 0
		for _ = 1, 9000 do
			if v.result:IsShown() then break end if v:Ready() then a.ns.RoundStay() end w:Run(0.1)
			if a.ns.round.S and a.ns.round.S.nr > 0 and #v.boards.black.own.list > 0 then T.ok(v.boards.black.cap.title.text ~= "Los geht's!") end if see(a, "Die Bank") or see(a, "für die Bank") then seen = seen + 1 T.ok(#v.boards.black.dealer.list >= 2) end
		end
		T.ok(seen > 20, "nur " .. seen)
	end,
	["Warteraum beim Blackjack hat sieben Plätze"] = function(T)
		local w, c, UI = running(T, 3, "black", "3") local n = 0 for i = 1, 20 do if UI.RoundView.lobby.small[i]:IsVisible() then n = n + 1 end end T.eq(n, 7)
	end,
	["Handy zu und wieder auf: Tisch und Bahn zeigen den jetzigen Stand"] = function(T)
		local w, a, UI = one() local v = UI.RoundView
		local function shut(sec) a.ns.ClosePhone() w:Run(sec) a.ns.OpenPhone("runde") UI.GoKey("runde") w:Run(0.4) end
		a.ns.RoundBots("rennen", "3") wait(T, w, function() return v:Ready() end) mine(T, a, w) wait(T, w, function() return v.boards.rennen:Racing() end) w:Run(2) shut(3) T.ok(not v.boards.rennen:Racing()) wait(T, w, function() return v:Ready() end) T.eq(a.ns.round.S.nr, 2) finish(T, w, { a }) a.ns.RoundClose() w:Run(1)
		a.ns.RoundBots("black", "10") wait(T, w, function() return v:Ready() end) shut(1) local r = a.ns.round
		T.eq(table.concat(v.boards.black.own.list, "."), table.concat(r.S.hand[1], ".")) T.eq(#v.boards.black.dealer.list, 1) T.ok(v.boards.black.own.cards[1]:IsVisible())
	end,
	["Als Bank: geben und ziehen von Hand, um Gold steht der Rest da"] = function(T)
		local w, c, UI = running(T, 7, "black", "3", 1000, 30000) local a, v = c[1], UI.RoundView
		click(T, a, "Los geht's") w:Run(8) wait(T, w, function() return v:Ready() end) T.ok(see(a, "Geben", true)) T.ok(see(a, "noch 300 Gold"))
		local n = #w.rolls w:Run(20) T.eq(#w.rolls, n) drag(a, w, v:Hand(), 5, 5) w:Run(1) T.eq(a.ns.round.S.stage ~= "deal", true)
		wait(T, w, function() others(c) return v:Ready() end) finish(T, w, c) w:Run(1) T.ok(see(a, "auf dem Deckel"))
	end,
	["Zu zwanzigst: Warteraum, Rennen und Ergebnis zeigen alle, geteilter Einsatz steht da"] = function(T)
		local w, c, UI = running(T, 20, "rennen", "1", 1000) local a, v = c[1], UI.RoundView
		for i = 1, 20 do T.ok(v.lobby.small[i]:IsVisible()) end click(T, a, "Los geht's") w:Run(10)
		wait(T, w, function() return v:Ready() end) for _, x in ipairs(c) do x.ns.RoundRunner(4) end c[2].ns.RoundRunner(3) wait(T, w, function() return v.result:IsShown() end, "Ergebnis")
		for i = 1, 20 do T.ok(v.result.small[i]:IsVisible()) end
	end,
	["Einladung zum Blackjack sagt, was man höchstens verliert"] = function(T)
		local w, c = L.group(2, { nil, { ui = true } }) setup(c[2]) c[1].ns.RoundOpen("black", "5", 100, 5000) w:Run(3) c[2].ns.Accept((next(c[2].ns.incoming))) w:Run(1) T.ok(see(c[2], "höchstens 10 Gold"))
	end,
	["Funken und Bilder hängen an einem Platz, ohne „Funken und Feuer“ fliegt nichts"] = function(T)
		for _, fx in ipairs({ true, false }) do for _, g in ipairs({ { "rennen", "1" }, { "black", "3" } }) do
			local w, a, UI = one() a.ns.db.opts.fx = fx a.ns.RoundBots(g[1], g[2]) w:Run(1) local v, seen = UI.RoundView, 0
			for _ = 1, 260 do
				if v.result:IsShown() then break end if v:Ready() then mine(T, a, w) end w:Run(0.2)
				for _, f in ipairs(a.frames) do if f._kind == "tex" and type(f._tex) == "string" and (f._tex:find("gr_funke") or f._tex:find("gr_rauch") or f._tex:find("gr_karten") or f._tex:find("gr_gobbos")) and f:IsVisible() then
					if f._tex:find("gr_funke") or f._tex:find("gr_rauch") then seen = seen + 1 end
					local p = f.parent while p and p.parent and p ~= UI.screen do T.ok(next(p._points), g[1] .. ": Rahmen ohne Platz um " .. f._tex) p = p.parent end
				end end
			end
			T.eq(seen > 0, fx, g[1])
		end end
	end,
	["Blackjack: Der Ausgang steht erst da, wenn die letzte Karte offen liegt, und bleibt stehen"] = function(T)
		local w, c, V, S, b = table_(T, 2, 1, function(p, h) return hard(h[2], p) end) w:Run(3)
		w.force = { 10 } c[2].ns.RoundCard() local s, done = b.hands[2], nil
		for _ = 1, 40 do w:Run(0.05) local d = s.hand.cards[3] if d and d.c and s.hand.n == 3 and d.flip < 1 then T.ok(not s.v.text:find("10"), "Betrag zu früh") T.ok(not b.cap.title.text:find("10"), "Ansage zu früh") T.ok(see(c[1], "Stand: 0"), "Stand zu früh") elseif s.v.text:find("10") then done = true end end
		T.ok(done) T.ok(s.v.text:find("10"), "Betrag bleibt stehen")
	end,
	["Blackjack: Der Knopf Halten verrät nichts, bevor die Karten offen sind"] = function(T)
		local w, c, V, S, b = table_(T, 3, 2, function(p, h) return hard(h[2], p) and hard(h[3], p) end)
		local function up() if b.own.n == 0 then return false end for i = 1, b.own.n do if b.own.cards[i].wait or b.own.cards[i].flip < 1 then return false end end return true end
		for _ = 1, 40 do w:Run(0.05) if not up() then T.ok(not see(c[2], "Halten", true), "beim Geben") end end
		wait(T, w, function() return V:Ready() end) T.ok(see(c[2], "Halten", true)) w.force = { 9 } c[2].ns.RoundCard() local n = 0
		for _ = 1, 30 do w:Run(0.05) if b.own.n == 3 and not up() then T.ok(see(c[2], "Halten", true), "beim Ziehen") end if b.cap.title.text == "21!" then n = n + 1 end end
		T.ok(n >= 12, "21! zu kurz: " .. n) T.ok(not see(c[2], "Halten", true))
	end,
	["Blackjack!: Die Ansage bleibt lang genug stehen"] = function(T)
		local w, c, V, S, b = table_(T, 3, 2, function(p, h) return p(h[2]) == 21 and hard(h[3], p) end) local n = 0
		for _ = 1, 80 do w:Run(0.05) if b.cap.title.text == "Blackjack!" then n = n + 1 end end T.ok(n >= 18, "nur " .. n * 0.05 .. " s")
	end,
	["Blackjack: Nach dem Öffnen steht wieder da, wer hält, verdoppelt oder Blackjack hat"] = function(T)
		local w, c, V, S, b = table_(T, 5, 2, function(p, h) return hard(h[2], p) and hard(h[3], p) and p(h[4]) == 21 and p(h[5]) == 11 end)
		wait(T, w, function() return V:Ready() end) c[3].ns.RoundStay() w:Run(1) c[2].ns.ClosePhone() w:Run(1) w.force = { 1, 9 } c[5].ns.RoundDouble() w:Run(1) c[2].ns.OpenPhone("runde") c[2].ns.UI.GoKey("runde") w:Run(0.5)
		T.eq(b.hands[3].v.text, "hält") T.eq(b.hands[4].v.text, "Blackjack") T.eq(b.hands[5].v.text, "doppelt")
	end,
	["Blackjack: Wer rausfliegt, hat keine Karten und keinen Einsatz mehr vor sich"] = function(T)
		local w, c, V, S, b = table_(T, 4, 2, function(p, h) return hard(h[2], p) and hard(h[3], p) and hard(h[4], p) end) w:Run(63) c[1].ns.RoundKickAll() w:Run(4) T.ok(S.gone[2]) T.eq(b.own.n, 0) T.ok(not see(c[2], "10 Gold", true))
	end,
	["Rennen: Der Schein um die Sieger bleibt, und im Pokal stehen die Punkte da"] = function(T)
		local w, a, UI = one() local v = UI.RoundView local b = v.boards.rennen a.ns.RoundBots("rennen", "3") local lit = {}
		for i, h in ipairs(b.heads) do local o = h.Halo h.Halo = function(s, on) lit[i] = on return o(s, on) end end
		wait(T, w, function() return v:Ready() end) T.ok(not see(a, " Punkte")) mine(T, a, w) wait(T, w, function() return a.ns.round.S.nr == 2 and v:Ready() end) local S = a.ns.round.S
		T.ok(see(a, "du " .. S.val[1]), "Punkte") mine(T, a, w) wait(T, w, function() return S.nr == 3 and v:Ready() end) mine(T, a, w)
		wait(T, w, function() return v.result:IsShown() end) for _, i in ipairs(S.win) do T.ok(lit[i], "Sieger " .. i) end
	end,
}
