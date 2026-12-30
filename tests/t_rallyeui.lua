-- Gobbo-Rallye: Tisch. Karte wählen, ziehen, Fertig, Anzeige, Üben
local W, Client = ...
local U = assert(loadfile("tests/tisch.lua"))(W, Client)
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local see, click, wait = U.see, U.click, U.wait
local function table_(T, o, style)
	local w, a, v = U.one(style) T.ok(a.ns.RoundBots("rallye", "n", nil, o or { n = 3 }))
	wait(T, w, function() return v:Ready() end, "Planen") w:Run(0.3)
	return w, a, v, a.ns.round.S, v.boards.rallye
end
return {
	["Rallyetisch: Antippen wählt, Fertig legt, vorher passiert nichts"] = function(T)
		local w, a, v, S, b = table_(T) T.ok(see(a, "Such dir eine Karte aus", true)) b.hand[4]:Fire("OnClick") w:Run(0.2) T.eq(b:Chosen(), 4) T.ok(b.hand[4].glow:IsShown()) T.ok(see(a, "Fährt 4 Felder")) w:Run(15) T.eq(S.nr, 1)
		b.hand[2]:Fire("OnClick") w:Run(0.2) T.eq(b:Chosen(), 2) click(T, a, "Fertig") wait(T, w, function() return S.nr == 2 end) T.ok(not a.ns.RoundRules.RallyeHas(S.deck[1], 2)) T.ok(a.ns.RoundRules.RallyeHas(S.deck[1], 4))
		wait(T, w, function() return v:Ready() end) w:Run(0.3) T.eq(b:Chosen(), nil) b.hand[2]:Fire("OnClick") T.eq(b:Chosen(), nil, "schon gelegt") T.ok(b.cars[1].x == b.At(1, S.pos[1]))
	end,
	["Rallyetisch: Am Start sagt das Ölfass, dass es dort nichts bringt"] = function(T)
		local w, a, _, _, b = table_(T) b.hand[8]:Fire("OnClick") w:Run(0.2) T.ok(see(a, "Am Start")) b.hand[7]:Fire("OnClick") w:Run(0.2) T.ok(see(a, "Alle auf dem nächsten Feld"))
	end,
	["Rallyetisch: Karte auf die Piste ziehen wählt sie, daneben losgelassen nicht"] = function(T)
		local w, a, _, _, b = table_(T)
		local function drag(c, x, y) a.mx, a.my, a.down = 0, -100, true b.hand[c]:Fire("OnMouseDown", "LeftButton") w:Run(0.1) T.ok(b:Held()) a.mx, a.my = x, y w:Run(0.1) a.down = false w:Run(0.1) T.ok(not b:Held()) end
		drag(5, 10, 20) T.eq(b:Chosen(), 5) drag(3, 400, 400) T.eq(b:Chosen(), 5)
	end,
	["Rallyetisch: Handy zu beim Ziehen legt nichts"] = function(T)
		local w, a, _, S, b = table_(T) a.mx, a.my, a.down = 0, -100, true b.hand[5]:Fire("OnMouseDown", "LeftButton") a.ns.ClosePhone() w:Run(0.5) T.ok(not b:Held()) T.ok(S.due[1])
		a.down = false a.ns.RoundPlan(3) w:Run(10) a.ns.OpenPhone("runde") w:Run(1) for i, m in ipairs(b.cars) do T.eq(m:IsShown(), S.pos[i] ~= nil) if S.pos[i] then T.near(m.x, (b.At(i, S.pos[i])), 0.01) end end
	end,
	["Rallyetisch: Was die anderen legen, steht erst da, wenn alle fertig sind und es gezeigt wird"] = function(T)
		local w, a, _, S, b = table_(T) w:Run(8) for i = 1, 4 do T.ok(not b.cars[i].card:IsShown()) end T.eq(b.hand[1].left:GetText(), "3x")
		a.ns.RoundPlan(0) wait(T, w, function() return S.nr == 2 end) T.eq(b.hand[1].left:GetText(), "3x", "noch nicht gezeigt")
		wait(T, w, function() return b.cars[1].card:IsShown() end)
	end,
	["Rallyetisch: Antippen einer Bahn zeigt, was der Fahrer noch hat"] = function(T)
		local w, a, _, S, b = table_(T) S.deck[2] = 511 - 32 - 256 a.mx, a.my = 0, select(2, b.At(2, 0)) b.track:Fire("OnMouseDown", "LeftButton") b.seen = nil b:Plan() T.eq(b.info:GetText(), "Gobbo hat noch: 1 2 3 4 5 Rempler Ölfass") b.track:Fire("OnMouseDown", "LeftButton") T.ok(b.info:GetText():find("Feld 0"))
	end,
	["Rallyetisch: Üben bis zum Ende, leicht und schwer, in jedem Style ohne Fehler"] = function(T)
		for _, o in ipairs({ { "nd", { n = 3 } }, { "hl", { n = 19, hard = true } }, { "on", { n = 1, hard = true } } }) do
			local w, a, v = U.one(o[1]) T.ok(a.ns.RoundBots("rallye", "n", nil, o[2])) local r = a.ns.round
			for _ = 1, 6000 do if v.result:IsShown() then break end if v:Ready() and a.ns.RoundCanPlan() then a.ns.RoundPlan(a.ns.RoundRules.RallyePlan(r.S, 1, true)) end w:Run(0.1) end
			T.ok(v.result:IsShown(), "Ergebnis " .. o[1]) T.ok(see(a, "Feld "))
		end
	end,
	["Rallyetisch: In der Gruppe mit Uhr und Haken"] = function(T)
		local w, c = L.group(3, { { ui = true } }) local a = c[1] a.ns.db.opts.welcomed = true if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end a.ns.OpenPhone("runde")
		L.lobby(w, c, "rallye", "n") w:Run(8) a.ns.RoundStart() wait(T, w, function() return a.ns.RoundCanPlan() and a.ns.UI.RoundView:Ready() end) w:Run(0.3) T.ok(see(a, "Leg eine Karte: noch"))
		c[2].ns.RoundPlan(3) w:Run(5) local b = a.ns.UI.RoundView.boards.rallye T.ok(b.heads[2].ok:IsShown()) T.ok(not b.heads[1].ok:IsShown())
	end,
}
