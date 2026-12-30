-- Lava-Arena: Tisch. Ziehen, Knöpfe, Pfeile, Fertig, Anzeige, Üben
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local function one(style)
	local w = W.New() local a = Client.New(w, "Anna", { ui = true }) w:Run(3)
	local o = a.ns.db.opts o.welcomed, o.goldTold, o.style = true, true, style or "nd"
	if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end
	a.ns.UI.Restyle() a.ns.OpenPhone("runde") a.ns.UI.GoKey("runde") w:Run(1)
	return w, a, a.ns.UI.RoundView
end
local function see(c, text, plain) for _, f in ipairs(c.frames) do if f._kind == "font" and f.text ~= "" and f:IsVisible() and (f.text == text or not plain and f.text:find(text, 1, true)) then return f end end end
local function click(T, c, text)
	local f = see(c, text, true) T.ok(f, "zu sehen: " .. text)
	while f and not f.scripts.OnClick do f = f.parent end
	T.ok(f and f.enabled, "anklickbar: " .. text) f.scripts.OnClick(f)
end
local function wait(T, w, fn, text) for _ = 1, 3000 do if fn() then return end w:Run(0.1) end T.ok(false, "wartet vergeblich: " .. (text or "")) end
-- ich stehe in der Mitte, rechts neben mir ein Gobbo
local function table_(T, o, style)
	local w, a, v = one(style)
	T.ok(a.ns.RoundBots("arena", "n", nil, o or { n = 4 })) local r = a.ns.round
	wait(T, w, function() return v:Ready() end, "Planen")
	local S, b = r.S, v.boards.arena
	local function z(x, y) return y * S.wide + x + 1 end
	S.pos = { z(3, 3), z(4, 3), z(1, 1), z(5, 5), z(1, 5) } for i = o and o.n + 2 or 6, 9 do S.pos[i] = nil end
	b:Stop() w:Run(0.3)
	return w, a, v, r, S, b, z
end
local function drag(c, w, b, from, to)
	local x, y = b.At(from) local p, q = b.At(to)
	c.mx, c.my, c.down = x, y, true b:Hand():Fire("OnMouseDown", "LeftButton") w:Run(0.1)
	c.mx, c.my = p, q w:Run(0.2)
	c.down = false b:Hand():Fire("OnMouseUp", "LeftButton") w:Run(0.1)
end
return {
	["Arenatisch: Ziehen läuft auf freie Platten und schubst, wo jemand steht"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		drag(a, w, b, z(3, 3), z(4, 3)) T.eq(b.Code(), 60, "Schubsen nach rechts") T.ok(b.marks[1]:IsShown()) T.ok(not b.marks[2]:IsShown())
		drag(a, w, b, z(3, 3), z(3, 2)) T.eq(b.Code(), 61, "erst schubsen, dann nach oben")
	end,
	["Arenatisch: Der zweite Schritt geht von dort weiter, wo der erste endet"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		drag(a, w, b, z(3, 3), z(3, 2)) T.eq(b.Code(), 10)
		drag(a, w, b, z(3, 2), z(4, 2)) T.eq(b.Code(), 12) T.ok(b.marks[2]:IsShown())
		b.marks[2]:Fire("OnClick") T.eq(b.Code(), 10) b.marks[1]:Fire("OnClick") T.eq(b.Code(), 0)
	end,
	["Arenatisch: Von der eigenen Figur aus gezogen fängt der Plan neu an"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		drag(a, w, b, z(3, 3), z(3, 2)) drag(a, w, b, z(3, 2), z(4, 2)) T.eq(b.Code(), 12) drag(a, w, b, z(3, 3), z(2, 3)) T.eq(b.Code(), 40)
	end,
	["Arenatisch: Antippen der Figur hält fest, aber nie zweimal hintereinander"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		drag(a, w, b, z(3, 3), z(3, 3)) T.eq(b.Code(), 90)
		drag(a, w, b, z(3, 3), z(3, 3)) T.eq(b.Code(), 90) click(T, a, "Laufen") drag(a, w, b, z(3, 4), z(3, 4)) T.eq(b.Code(), 93)
	end,
	["Arenatisch: Die Knöpfe gehen vor: Schubsen auch ins Leere, Laufen auch auf jemanden"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		click(T, a, "Schubsen") drag(a, w, b, z(3, 2), z(3, 2)) T.eq(b.Code(), 50)
		b.marks[1]:Fire("OnClick") click(T, a, "Laufen") drag(a, w, b, z(4, 3), z(4, 3)) T.eq(b.Code(), 20)
		b.marks[1]:Fire("OnClick") click(T, a, "Festhalten") T.eq(b.Code(), 90)
	end,
	["Arenatisch: Fertig schickt den Plan, vorher passiert nichts"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		T.ok(see(a, "Stehen bleiben", true)) w:Run(20) T.eq(S.nr, 1)
		drag(a, w, b, z(3, 3), z(3, 2)) T.eq(S.nr, 1) click(T, a, "Fertig") w:Run(0.3) T.eq(S.nr, 2, "die Gobbos waren schon so weit") T.ok(not see(a, "Stehen bleiben", true), "erst wird der Zug gezeigt") T.ok(see(a, "rausgeschubst"))
		local e for _, x in ipairs(S.ev) do if x.k == "turn" then e = x end end T.eq(e.plan[1], 10)
	end,
	["Arenatisch: Läuft man in die Lava, ist der Pfeil rot"] = function(T)
		local w, a, v, r, S, b, z = table_(T) S.pos[1] = z(3, 1) b:Stop() w:Run(0.2)
		drag(a, w, b, z(3, 1), z(3, 0)) T.eq(b.Code(), 10)
		local c = b.marks[1].pic._color or b.marks[1].pic.color T.ok(c == nil or c[1] > 0.9 and c[2] < 0.4, "rot")
	end,
	["Arenatisch: Nach Handy zu und auf ist der Plan noch zu sehen"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		drag(a, w, b, z(3, 3), z(3, 2)) drag(a, w, b, z(3, 2), z(4, 2)) a.ns.ClosePhone() b:Stop() w:Run(1) a.ns.OpenPhone("runde") a.ns.UI.GoKey("runde") w:Run(1)
		T.eq(b.Code(), 12) T.ok(b.marks[1]:IsShown() and b.marks[2]:IsShown(), "Pfeile")
	end,
	["Arenatisch: Hinweise verschwinden wieder und stehen nicht über der Uhr"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		for _ = 1, 2 do drag(a, w, b, z(3, 3), z(3, 3)) end w:Run(0.1) T.ok(see(a, "Nicht zweimal")) T.ok(not see(a, "Plane zwei Schritte")) w:Run(3) T.ok(not see(a, "Nicht zweimal")) T.ok(see(a, "Plane zwei Schritte"))
	end,
	["Arenatisch: Wer geht, verschwindet vom Feld"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		T.ok(b.men[3]:IsShown()) S:Drop(3, "gone", a.env.GetTime()) w:Run(2.5) T.ok(not b.men[3]:IsShown())
	end,
	["Arenatisch: Die Zeile unten verrät das Ergebnis nicht vor dem Zug"] = function(T)
		local w, a, v, r, S, b, z = table_(T) S.pos[1] = z(3, 1) b:Stop() w:Run(0.2)
		drag(a, w, b, z(3, 1), z(3, 0)) click(T, a, "Fertig") for _ = 1, 400 do if not S.live[1] then break end w:Run(0.05) end w:Run(0.1) T.ok(not S.live[1], "gefallen") T.ok(see(a, "rausgeschubst"), "Zeile da") T.ok(not see(a, "Du bist raus"), "zu früh")
		wait(T, w, function() return see(a, "Du bist raus") or v.result:IsShown() end)
	end,
	["Arenatisch: Handy zu mitten im Ziehen plant nichts"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		a.mx, a.my = b.At(z(3, 3)) a.down = true b:Hand():Fire("OnMouseDown", "LeftButton") w:Run(0.1) a.ns.ClosePhone() w:Run(0.5)
		a.down = false a.mx, a.my = b.At(z(3, 2)) a.ns.OpenPhone("runde") a.ns.UI.GoKey("runde") w:Run(1) T.eq(b.Code(), 0)
	end,
	["Arenatisch: Mit „Laufen“ geht es auch zurück auf die eigene Platte"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		drag(a, w, b, z(3, 3), z(3, 2)) click(T, a, "Laufen") drag(a, w, b, z(3, 3), z(3, 3)) T.eq(b.Code(), 13)
	end,
	["Arenatisch: Namen mit „raus“ bleiben heil"] = function(T)
		local w, a, v, r, S, b, z = table_(T) r.seats[2].name = "Kraus"
		S.pos = { z(3, 3), z(1, 1), z(5, 1), z(1, 5), z(5, 5) } S.plan = {} b:Stop() w:Run(0.2)
		for i = 2, 3 do S.due[i] = nil S.plan[i] = 11 end for i = 4, 5 do S.due[i] = nil S.plan[i] = 0 end
		click(T, a, "Stehen bleiben") wait(T, w, function() return see(a, "in der Lava") end) T.ok(see(a, "Kraus"))
	end,
	["Arenatisch: „Du bist dran“ nur, solange ich noch planen kann"] = function(T)
		local w, c = L.group(3) L.lobby(w, c, "arena", "n") w:Run(6) c[1].ns.RoundStart() wait(T, w, function() return c[1].ns.RoundCanPlan() end) T.ok(c[1].ns.RoundMine()) c[1].ns.RoundPlan(0) T.ok(not c[1].ns.RoundMine())
	end,
	["Arenatisch: Üben bis zum Ende, leicht und schwer, in jedem Style ohne Fehler"] = function(T)
		for _, o in ipairs({ { "nd", { n = 1, hard = true } }, { "hl", { n = 7 } }, { "on", { n = 19 } } }) do
			local w, a, v = one(o[1])
			T.ok(a.ns.RoundBots("arena", "n", nil, o[2])) local r = a.ns.round
			for _ = 1, 3000 do
				if v.result:IsShown() then break end
				if v:Ready() and a.ns.RoundCanPlan() then a.ns.RoundPlan(a.ns.RoundRules.ArenaPlan(r.S, 1, true)) end
				w:Run(0.1)
			end
			T.ok(v.result:IsShown(), "Ergebnis " .. o[1])
			for i, m in ipairs(v.boards.arena.men) do T.eq(m:IsShown(), r.S.pos[i] ~= nil and r.S.phase == "over", "Figur " .. i) end
		end
	end,
	["Arenatisch: Handy zu und wieder auf zeigt den jetzigen Stand"] = function(T)
		local w, a, v = one() a.ns.RoundBots("arena", "n", nil, { n = 6 }) local r = a.ns.round
		wait(T, w, function() return v:Ready() end) a.ns.RoundPlan(0) w:Run(4) a.ns.TogglePhone() w:Run(6)
		a.ns.OpenPhone("runde") w:Run(1)
		if r.state ~= "play" then return end
		for y = 1, r.S.size do for x = 1, r.S.size do T.eq(v.boards.arena.tiles[(y - 1) * r.S.size + x]:IsShown(), r.S.floor[y * r.S.wide + x + 1] or false, "Platte") end end
		for i, m in ipairs(v.boards.arena.men) do T.eq(m:IsShown(), r.S.pos[i] ~= nil, "Figur") end
	end,
	["Arenatisch: Auswahl mit Stärke und Anzahl der Gobbos, die Anzahl bleibt gemerkt"] = function(T)
		local w, a, v = one()
		click(T, a, "Lava-Arena") T.ok(see(a, "Bis zu 20 Leute")) T.ok(see(a, "Üben gegen 4 Gobbos", true))
		v.count.more:Fire("OnClick") click(T, a, "Gobbos schwer") click(T, a, "Üben gegen 5 Gobbos") w:Run(1)
		T.eq(#a.ns.round.seats, 6) T.eq(a.ns.round.hard, true) T.eq(a.ns.db.opts.arenaBots, 5)
		T.ok(not see(a, "Lavaboden"))
	end,
	["Arenatisch: Zu viert in der Gruppe, Uhr und Haken stimmen"] = function(T)
		local w, c = L.group(4, { { ui = true } }) local a = c[1]
		local o = a.ns.db.opts o.welcomed, o.style = true, "nd" if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end
		a.ns.UI.Restyle() a.ns.OpenPhone("runde") a.ns.UI.GoKey("runde")
		L.lobby(w, c, "arena", "n") w:Run(8) a.ns.RoundStart()
		local v = a.ns.UI.RoundView
		wait(T, w, function() return v:Ready() and a.ns.RoundCanPlan() end)
		T.ok(see(a, "Plane zwei Schritte: noch ")) c[2].ns.RoundPlan(0) w:Run(2)
		local b = v.boards.arena T.ok(b.heads[2].ok:IsShown()) T.ok(not b.heads[1].ok:IsShown()) T.ok(not b.heads[3].ok:IsShown())
		click(T, a, "Stehen bleiben") c[3].ns.RoundPlan(0) c[4].ns.RoundPlan(0) w:Run(1)
		wait(T, w, function() return a.ns.round.S.nr == 2 or a.ns.round.state == "over" end)
	end,
}
