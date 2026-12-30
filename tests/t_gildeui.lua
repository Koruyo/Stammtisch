-- Runden mit der Gilde in der Oberfläche
local W, Client = ...
local J = assert(loadfile("tests/gildenrunde.lua"))(W, Client)
local function see(c, text, plain) for _, f in ipairs(c.frames) do if f._kind == "font" and f.text ~= "" and f:IsVisible() and (f.text == text or not plain and f.text:find(text, 1, true)) then return f end end end
local function click(T, c, text) local f = see(c, text, true) T.ok(f, "zu sehen: " .. text) while f and not f.scripts.OnClick do f = f.parent end T.ok(f and f.enabled, "anklickbar: " .. text) f.scripts.OnClick(f) end
-- uis: so viele haben ein Handy, sonst alle
local function start(n, uis)
	local o = {} for i = 1, uis or n do o[i] = { ui = true } end
	local w, c = J.guild(n, o)
	for k, x in ipairs(c) do if k > (uis or n) then break end local p = x.ns.db.opts p.welcomed, p.goldTold, p.fx, p.style = true, true, false, "nd" if x.env.StammtischWelcome then x.env.StammtischWelcome:Hide() end x.ns.UI.Restyle() x.ns.OpenPhone("runde") x.ns.UI.GoKey("runde") end
	w:Run(1) return w, c
end
local t = {
	["Gildenseite: Hinweis statt Einsatz, eröffnen, annehmen, Warteraum"] = function(T)
		local w, c = start(3) local v = c[1].ns.UI.RoundView
		click(T, c[1], "Hoher Wurf") T.ok(v.row:IsVisible()) T.ok(not see(c[1], "kein /roll")) v.row:Set(true)
		click(T, c[1], "Meine Gilde") T.ok(not v.row:IsVisible(), "kein Einsatz") T.ok(not v.bank:IsVisible()) T.ok(see(c[1], "Hier gibt es kein /roll")) T.ok(see(c[1], "2 aus deiner Gilde können mitspielen."))
		click(T, c[1], "Roulette") T.ok(not v.bank:IsVisible()) click(T, c[1], "Hoher Wurf") click(T, c[1], "Runde eröffnen") T.eq(c[1].ns.round.stake, nil) T.ok(c[1].ns.round.guild) w:Run(2)
		T.ok(see(c[2], "Anna lädt die Gilde ein!")) T.ok(see(c[2], "nur zum Spaß, kein /roll")) c[2].env.StammtischToast.yes.scripts.OnClick(c[2].env.StammtischToast.yes) w:Run(3)
		for i = 1, 2 do T.ok(see(c[i], "Kein /roll, das Addon würfelt."), "Warteraum " .. i) end T.eq(#c[1].ns.round.seats, 2)
	end,
	["Gildenseite: Die Wahl bleibt, zurück zur Gruppe zeigt wieder den Einsatz"] = function(T)
		local w, c = start(2) local v = c[1].ns.UI.RoundView click(T, c[1], "Meine Gilde") c[1].ns.UI.GoKey("hub") w:Run(1) c[1].ns.UI.GoKey("runde") w:Run(1) T.ok(v.fun:IsVisible())
		click(T, c[1], "Todeswurf") click(T, c[1], "Meine Gruppe") T.ok(v.row:IsVisible()) T.ok(not v.fun:IsVisible()) click(T, c[1], "Runde eröffnen") T.eq(c[1].ns.round, nil)
	end,
	["Gildenseite: Nochmal bleibt in der Gilde"] = function(T)
		local w, c = start(3) J.start(T, w, c, "hoch", "1") for i = 1, 3 do w:Run(2) end J.play(T, w, c) w:Run(6) c[1].ns.UI.GoKey("runde") w:Run(6) click(T, c[1], "Nochmal") w:Run(3)
		T.ok(c[1].ns.round and c[1].ns.round.guild, "wieder mit der Gilde") for i = 2, 3 do c[i].ns.UI.GoKey("runde") w:Run(1) click(T, c[i], "Nochmal") end w:Run(5) T.eq(#c[1].ns.round.seats, 3)
	end,
	["Gildenseite: Testmodus übt dort ohne Gold"] = function(T)
		local w, c = start(1) c[1].ns.Probe2.on = true local v = c[1].ns.UI.RoundView click(T, c[1], "Todeswurf") v.row:Set(true) click(T, c[1], "Meine Gilde") click(T, c[1], "Üben gegen drei Gobbos") T.ok(c[1].ns.round) T.eq(c[1].ns.round.stake, nil)
	end,
	["Gildenseite: Einladungen lassen sich abschalten"] = function(T)
		local w, c = start(2) c[1].ns.UI.OpenSettings() w:Run(1) click(T, c[1], "Kontakt") w:Run(1) local s = see(c[1], "Einladungen zu Gildenrunden") T.ok(s) click(T, c[1], "Einladungen zu Gildenrunden") T.eq(c[1].ns.db.opts.guildRounds, false)
		c[2].ns.RoundOpen("hoch", "1", nil, nil, true) w:Run(3) T.eq(next(c[1].ns.incoming), nil)
	end,
}
for k, g in ipairs({ { "arena", "n" }, { "spur", "n" }, { "rallye", "n" }, { "becher", "3" }, { "bombe", "5" }, { "roulette", "3" }, { "rennen", "1" }, { "black", "3" }, { "hoch", "2" }, { "tod", "100" }, { "ein", "1" }, { "kniffel", "k" } }) do
	t["Gildenseite: Tisch " .. g[1] .. " zeigt die Runde bis zum Ergebnis"] = function(T)
		math.randomseed(k) local w, c = start(3, 1) J.start(T, w, c, g[1], g[2]) J.play(T, w, c) J.agree(T, c, nil, g[1])
		for _ = 1, 200 do if c[1].ns.UI.RoundView.result:IsShown() then return end w:Run(1) end T.ok(false, "kein Ergebnis zu sehen")
	end
end
return t
