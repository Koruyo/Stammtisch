-- Bilder und Effekte der Spiele zu zweit: jede Partie läuft mit Funken durch, ohne sie geht es auch
local W, Client = ...
local function one(fx, style)
	local w = W.New() local c = Client.New(w, "Anna", { ui = true })
	w:Run(3)
	local o = c.ns.db.opts o.welcomed, o.goldTold, o.style, o.fx = true, true, style or "nd", fx
	if c.env.StammtischWelcome then c.env.StammtischWelcome:Hide() end
	c.ns.UI.Restyle()
	return w, c
end
-- ein erlaubter Zug für mich
local MOVE = {
	ttt = function(_, m) for i = 1, 9 do if not m.board[i] then return i end end end,
	vier = function(_, m) return ({ 4, 3, 5, 2, 6, 1, 7 })[m.moves % 7 + 1] end,
	dame = function(ns, m) local l = ns.DameMoves(m, 1) return table.concat(l[math.random(#l)].path, "-") end,
	schach = function(ns, m) local l = ns.ChessMoves(m, 1) for _, o in ipairs(l) do if m.S.b[o.t] then l = { o } break end end local o = l[math.random(#l)] return o.f .. "-" .. o.t .. (o.p and "q" or "") end,
	murmel = function(_, m) local a, b for i, x in ipairs(m.balls) do if x.on then if x.o == 1 then a = a or i else b = b or x end end end local dx, dy = b.x - m.balls[a].x, b.y - m.balls[a].y local d = math.sqrt(dx * dx + dy * dy) return a .. "," .. math.floor(dx / d * 330) .. "," .. math.floor(dy / d * 330) end,
	schub = function() return ({ "L", "R", "T" })[math.random(3)] .. math.random(5) end,
	schiff = function(ns, m) if not m.fleet[1] then return ns.FleetMove(m, ns.RandomFleet()) end for i = 1, 64 do if not m.shots[1][i] then return i end end end,
	flug = function() return math.random(9) end,
	muenze = function() return "w" end, hoch = function() return "w-30.20" end, tod = function() return "w" end,
}
MOVE.raub = MOVE.schach
-- spielt bis zu n Züge, zählt Funken und Explosionen
local function play(T, fx, game, mode, turns, style)
	local w, c = one(fx, style)
	local ns, UI, seen = c.ns, c.ns.UI, { bits = 0, boom = 0 }
	ns.OpenPhone(game) UI.GoKey(game) w:Run(1)
	if mode then ns.db.opts.mode[game] = mode end
	ns.StartBot(game, "e") w:Run(1)
	local m = ns.matches[game]
	T.ok(m, game .. " läuft")
	local bits, boom, i = {}, {}, 0 -- nur neue Bildteile ansehen, sonst dauert es ewig
	local rest = 30 -- so lange noch zusehen, wenn genug gezogen ist
	for _ = 1, 1500 do
		if m.state ~= "play" or m.moves >= turns or game == "ssp" and m.round > turns then rest = rest - 1 if rest == 0 then break end
		elseif m.roll then ns.Throw(m)
		elseif game == "ssp" then if m.phase == "pick" and not m.myPick then ns.Pick("r") end
		elseif m.turn == 1 and w.now >= (m.wait or 0) then
			local before = m.moves
			ns.Play(game, tostring(MOVE[game](ns, m)))
			if m.moves == before then w:Run(0.3) end
		end
		w:Run(0.1)
		while i < #c.frames do
			i = i + 1
			local f = c.frames[i]
			if f._kind == "tex" and type(f._tex) == "string" then
				if f._tex:find("gr_funke") or f._tex:find("p_ember") then bits[#bits + 1] = f elseif f._tex:find("gr_welle") then boom[#boom + 1] = f end
			end
		end
		for _, f in ipairs(bits) do if f.shown and f:IsVisible() then seen.bits = seen.bits + 1 break end end
		for _, f in ipairs(boom) do if f.shown and f:IsVisible() then seen.boom = seen.boom + 1 break end end
	end
	T.ok(m.moves >= turns or m.state == "over" or game == "ssp" and m.round > 1, game .. " kommt voran: " .. m.moves)
	w:Run(4)
	return seen, w, c, m
end
local TESTS = {
	["Todeswurf: Totenkopf wird deutlicher, bei der 1 knallt es"] = function(T)
		local seen, _, c, m = play(T, true, "tod", nil, 99)
		T.eq(m.state, "over") T.ok(seen.boom > 0, "Explosion")
		local bd = c.ns.UI.GameView.tod.board T.ok(bd.skull:GetAlpha() > 0.9) T.ok(not bd.num:IsShown(), "die 1 liegt nicht auf dem Totenkopf") T.ok(not bd.who:IsShown())
	end,
	["Runde Todeswurf: gleicher Totenkopf, nach der 1 geht es normal weiter"] = function(T)
		local w, c = one(true)
		local ns = c.ns ns.OpenPhone("runde") ns.UI.GoKey("runde") w:Run(1) ns.RoundBots("tod", "100") w:Run(1)
		local V = ns.UI.RoundView local bd = V.boards.tod
		local dead, back = false, false
		for _ = 1, 1500 do
			local r = ns.round if not r or r.state ~= "play" then break end
			if V:Ready() then ns.RoundThrow() end w:Run(0.1)
			if not bd.num:IsShown() then dead = true T.eq(bd.num.text, "1") elseif dead then back = true break end
		end
		T.ok(dead, "Totenkopf bei der 1") T.ok(back, "danach wieder die Zahl")
	end,
	["Schiffe: Treffer explodieren"] = function(T) T.ok(play(T, true, "schiff", "t", 40).boom > 0) end,
	["Schere Stein Papier: der Verlierer explodiert"] = function(T) T.ok(play(T, true, "ssp", nil, 4).boom > 0) end,
	["Welpen-Flug: Säulen lassen genau die Lücke frei"] = function(T)
		local w, c = one(true)
		local ns = c.ns ns.OpenPhone("flug") ns.UI.GoKey("flug") w:Run(1) ns.StartBot("flug", "e") w:Run(1)
		local m, bd = ns.matches.flug, ns.UI.GameView.flug.board
		for _ = 1, 200 do if not m.roll and m.turn == 1 and w.now >= (m.wait or 0) then break end if m.roll then ns.Throw(m) end w:Run(0.1) end
		bd:Fire("OnMouseDown") w:Run(0.5) bd:Fire("OnMouseDown") w:Run(0.4)
		local n = 0 for _, p in ipairs(bd.pillars) do if p.top:IsShown() then n = n + 1 T.ok(p.top:GetHeight() >= 284 and p.bot:GetHeight() >= 284) end end
		T.ok(n > 0, "Säulen zu sehen")
		for _ = 1, 60 do w:Run(0.1) if m.moves > 0 then break end end
		T.ok(m.moves > 0, "Absturz beendet den Flug")
	end,
}
for _, g in ipairs({ { "ttt", nil, 5 }, { "vier", nil, 6 }, { "dame", nil, 30 }, { "schach", nil, 24 }, { "raub", nil, 20 }, { "murmel", nil, 6 }, { "schub", nil, 40 }, { "schiff", "t", 20 }, { "ssp", nil, 2 }, { "flug", nil, 2 }, { "muenze", nil, 1 }, { "hoch", nil, 99 }, { "tod", nil, 6 } }) do
	TESTS["Funken in " .. g[1]] = function(T) local s = play(T, true, g[1], g[2], g[3]) if g[1] ~= "tod" and g[1] ~= "flug" then T.ok(s.bits > 0, "Funken") end end
	TESTS["ohne Effekte geht auch " .. g[1]] = function(T) T.eq(play(T, false, g[1], g[2], g[3], "hl").boom, 0, "Explosionen") end
end
return TESTS
