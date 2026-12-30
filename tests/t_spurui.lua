-- Drachenspur: Tisch. Ziehen, Knöpfe, Sprung, Fertig, Anzeige, Üben
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local U = assert(loadfile("tests/tisch.lua"))(W, Client)
local see, click, wait = U.see, U.click, U.wait
-- ich bei (4, 6) mit Blick nach oben, die anderen weit weg
local function table_(T, o, style)
	local w, a, v = U.one(style)
	T.ok(a.ns.RoundBots("spur", "n", nil, o or { n = 2 })) local r = a.ns.round
	wait(T, w, function() return v:Ready() end, "Planen")
	local S, b = r.S, v.boards.spur
	local function z(x, y) return y * S.wide + x + 1 end
	S.fire, S.way = {}, {}
	for i, p in ipairs({ { 4, 6, 1 }, { 10, 12, 1 }, { 12, 12, 1 } }) do if S.pos[i] then S.pos[i], S.head[i] = z(p[1], p[2]), p[3] S.fire[S.pos[i]], S.way[S.pos[i]] = i, p[3] * 10 end end
	b:Stop() w:Run(0.3)
	return w, a, v, r, S, b, z
end
-- Maus über diese Zellen ziehen
local function drag(c, w, b, ...)
	local l = { ... }
	c.mx, c.my = b.At(l[1]) c.down = true b:Hand():Fire("OnMouseDown", "LeftButton") w:Run(0.1)
	for k = 2, #l do c.mx, c.my = b.At(l[k]) w:Run(0.1) end
	c.down = false b:Hand():Fire("OnMouseUp", "LeftButton") w:Run(0.1)
end
return {
	["Spurtisch: Ziehen zeichnet den Weg, zurück löscht, mehr als drei Felder geht nicht"] = function(T)
		local w, a, _, _, _, b, z = table_(T)
		drag(a, w, b, z(4, 6), z(4, 5), z(5, 5), z(5, 4)) T.eq(b.Code(), 2 * 3 + 1, "geradeaus, rechts, links")
		drag(a, w, b, z(4, 6), z(4, 5), z(5, 5), z(4, 5)) T.eq(b.Code(), 0) T.ok(b.marks[1].on) T.ok(not b.marks[2].on)
		drag(a, w, b, z(4, 6), z(4, 2)) T.eq(b.Code(), 0) T.ok(b.marks[3].on)
		drag(a, w, b, z(4, 6), z(4, 8)) T.ok(not b.marks[1].on, "nach hinten geht nicht")
	end,
	["Spurtisch: Knöpfe und Sprung"] = function(T)
		local w, a, v, _, S, b = table_(T)
		click(T, a, "Links") click(T, a, "Sprung") T.ok(b.tools.hop.lit:IsShown()) click(T, a, "Gerade") T.eq(b.Code(), 0 + 2 * 27 + 9) T.ok(not b.tools.hop.enabled) click(T, a, "Rechts") T.eq(b.Code(), 54 + 9 + 2)
		T.ok(not b.tools.left.enabled)
		S.hop[1] = false a.ns.UI.RoundView:Step() drag(a, w, b, S.pos[1], S.pos[1]) T.ok(not b.marks[1].on, "Antippen löscht") T.ok(not b.tools.hop.enabled, "Sprung verbraucht")
	end,
	["Spurtisch: Führt der Weg ins Feuer, steht dort ein Kreuz, und weiter geht es nicht"] = function(T)
		local w, a, _, _, S, b, z = table_(T) S.fire[z(4, 5)] = 2
		drag(a, w, b, z(4, 6), z(4, 4)) T.ok(b.marks[1].on) T.ok(b.marks[1].cross:IsShown()) T.ok(not b.marks[1].pic:IsShown()) T.ok(not b.marks[2].on) T.ok(not b.tools.left.enabled)
		drag(a, w, b, z(4, 6), z(4, 6)) click(T, a, "Sprung") drag(a, w, b, z(4, 6), z(4, 6), z(4, 4)) T.ok(not b.marks[1].cross:IsShown(), "drüber springen geht") T.eq(b.Code(), 27)
	end,
	["Spurtisch: Fertig schickt den Plan, vorher passiert nichts"] = function(T)
		local w, a, v, r, S, b, z = table_(T)
		T.ok(see(a, "Geradeaus fliegen", true)) drag(a, w, b, z(4, 6), z(5, 6), z(5, 5)) w:Run(20) T.eq(S.nr, 1, "wartet auf mich") T.ok(S.due[1])
		click(T, a, "Fertig") wait(T, w, function() return S.nr == 2 end) T.eq(S.pos[1], z(5, 4))
		wait(T, w, function() return v:Ready() end) T.ok(b.men[1]:IsShown()) T.eq(b.cells[z(5, 6)].on, "fire") T.ok(not b.marks[1].on, "neuer Zug, neuer Plan")
	end,
	["Spurtisch: Handy zu mitten im Ziehen plant nichts, danach stimmt das Bild"] = function(T)
		local w, a, v, _, S, b, z = table_(T)
		a.mx, a.my = b.At(z(4, 6)) a.down = true b:Hand():Fire("OnMouseDown", "LeftButton") a.ns.ClosePhone() w:Run(1) T.ok(not b:Held()) T.ok(S.due[1]) a.down = false
		a.ns.RoundPlan(0) w:Run(12) a.ns.OpenPhone("runde") w:Run(1)
		for c, i in pairs(S.fire) do T.ok(b.cells[c] and b.cells[c].on == (i == 0 and "coal" or "fire"), "Feuer") end for i, m in ipairs(b.men) do T.eq(m:IsShown(), S.pos[i] ~= nil and S.phase == "play", "Drache " .. i) end
	end,
	["Spurtisch: Die Zeile unten verrät das Ergebnis nicht vor dem Flug"] = function(T)
		local w, a, _, _, S, b, z = table_(T) S.fire[z(4, 5)] = 2 a.ns.RoundPlan(0) wait(T, w, function() return S.nr == 2 or S.phase == "over" end) T.ok(not b.info:GetText():find("raus"), b.info:GetText())
		wait(T, w, function() return b.info:GetText():find("raus") end, "danach schon")
	end,
	["Spurtisch: Üben bis zum Ende, leicht und schwer, in jedem Style ohne Fehler"] = function(T)
		for _, o in ipairs({ { "nd", { n = 3 } }, { "hl", { n = 19, hard = true } }, { "on", { n = 1, hard = true } } }) do
			local w, a, v = U.one(o[1]) T.ok(a.ns.RoundBots("spur", "n", nil, o[2])) local r = a.ns.round
			for _ = 1, 6000 do if v.result:IsShown() then break end if v:Ready() and a.ns.RoundCanPlan() then a.ns.RoundPlan(a.ns.RoundRules.SpurPlan(r.S, 1, true)) end w:Run(0.1) end
			T.ok(v.result:IsShown(), "Ergebnis " .. o[1])
		end
	end,
	["Spurtisch: Auswahl mit Stärke und Anzahl, in der Gruppe mit Uhr"] = function(T)
		local w, a, v = U.one() click(T, a, "Drachenspur") T.ok(see(a, "Bis zu 20 Leute")) T.ok(see(a, "Gobbos schwer", true)) click(T, a, "Gobbos schwer") click(T, a, "Üben gegen 4 Gobbos") T.eq(a.ns.round.game, "spur") T.eq(#a.ns.round.seats, 5) T.eq(a.ns.round.hard, true)
		local c w, c = L.group(3, { { ui = true } }) a = c[1] a.ns.db.opts.welcomed = true if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end a.ns.OpenPhone("runde")
		L.lobby(w, c, "spur", "n") w:Run(8) a.ns.RoundStart() wait(T, w, function() return a.ns.RoundCanPlan() and a.ns.UI.RoundView:Ready() end) w:Run(0.3) T.ok(see(a, "Zeichne drei Felder: noch"))
		c[2].ns.RoundPlan(0) w:Run(5) local b = a.ns.UI.RoundView.boards.spur T.ok(b.heads[2].ok:IsShown()) T.ok(not b.heads[1].ok:IsShown())
	end,
}
