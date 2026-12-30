-- Porträts in den Spielen: Gesicht der Spielfigur mit Ring in Klassenfarbe
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local function group(n)
	local w, c = L.group(n, { { ui = true } })
	local a = c[1]
	a.ns.db.opts.style = "nd" a.ns.UI.Restyle()
	local seen, calls = { player = true, party1 = true, party2 = true }, {}
	a.env.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
	a.env.UnitIsVisible = function(u) return seen[u] or false end
	a.env.SetPortraitTexture = function(t, u) calls[#calls + 1] = u t._face = u end
	local av = a.ns.UI.Avatar(a.env.UIParent, 30):Face() av:Show()
	return w, a, av, seen, calls
end
return {
	["Porträt: Mitspieler in der Nähe zeigen ihr Gesicht, der Ring hat die Klassenfarbe"] = function(T)
		local w, a, av = group(3)
		av:Set("Bert", "MAGE") T.eq(av.photo._face, "party1") T.ok(av.photo:IsShown()) T.ok(not av.pic:IsShown()) T.eq(av.letter.text, "")
		T.ok(av.band:IsShown()) av:Set("Anna", "WARRIOR") T.eq(av.photo._face, "player")
	end,
	["Porträt: Wer weit weg ist, hat sein Profilbild oder den Buchstaben, bis er in Sicht kommt"] = function(T)
		local w, a, av, seen = group(4)
		av:Set("Dora", "MAGE") T.ok(not av.photo:IsShown()) T.eq(av.letter.text, "D") T.ok(av.band:IsShown(), "Ring trotzdem")
		seen.party3 = true w:Run(3) T.ok(av.photo:IsShown()) T.eq(av.photo._face, "party3") T.eq(av.letter.text, "")
		seen.party3 = nil w:Run(3) T.ok(not av.photo:IsShown()) T.eq(av.letter.text, "D")
	end,
	["Porträt: Gobbos und Leute außerhalb der Gruppe bleiben wie sie sind"] = function(T)
		local w, a, av, _, calls = group(3)
		av:Set("Bert", "MAGE", true) T.ok(not av.photo:IsShown()) av:Set("Zora", "MAGE") T.ok(not av.photo:IsShown()) T.eq(#calls, 0)
	end,
	["Porträt: Neues Gesicht nach dem Umziehen, neue Plätze nach einem Wechsel in der Gruppe"] = function(T)
		local w, a, av, _, calls = group(3)
		av:Set("Bert", "MAGE") local n = #calls av:Set("Bert", "MAGE") T.eq(#calls, n, "nicht jedes Mal neu") a:Event("UNIT_PORTRAIT_UPDATE", "party1") T.eq(#calls, n + 1)
		a.group = { "Cora", "Bert" } a:Event("GROUP_ROSTER_UPDATE") T.eq(av.photo._face, "party2")
	end,
	["Porträt: Ändert sich ein Gesicht, während das Handy zu ist, stimmt es beim Öffnen"] = function(T)
		local w, a, av, _, calls = group(3)
		av:Set("Bert", "MAGE") av:Hide() local n = #calls a:Event("UNIT_PORTRAIT_UPDATE", "party1") av:Show() w:Run(3) T.eq(#calls, n + 1)
	end,
	["Porträt: In Chat und Listen bleibt das gewählte Profilbild"] = function(T)
		local w, a, _, _, calls = group(3) local av = a.ns.UI.Avatar(a.env.UIParent, 30) av:Set("Bert", "MAGE") T.eq(#calls, 0) T.eq(av.letter.text, "B")
	end,
	["Porträt: Alle Tische benutzen es"] = function(T)
		local w, a = group(3) local V = a.ns.UI.RoundView
		for _, g in ipairs({ "arena", "rennen" }) do T.ok(V.boards[g].heads[1].face, g) end
		T.ok(V.boards.bombe.seats[1].av.face) T.ok(V.seats[1].av.face) T.ok(V.lobby.small[1].av.face) T.ok(V.result.small[1].av.face)
	end,
}
