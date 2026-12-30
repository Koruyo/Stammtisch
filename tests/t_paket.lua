-- Fertiges Paket: Version, Anleitung und ZIP
local function read(name) local f = assert(io.open(name, "rb")) local s = f:read("*a") f:close() return s end
local function sh(cmd) local p = io.popen(cmd .. " 2>&1") local s = p:read("*a") p:close() return s end

return {
	["Version steht überall gleich"] = function(T)
		local v = read("Core.lua"):match('ns%.VERSION = "([%d%.]+)"')
		T.eq(v, "1.5.1")
		T.eq(read("Stammtisch.toc"):match("## Version: ([%d%.]+)"), v)
		T.ok(read("LIESMICH.txt"):find("Stammtisch 1.5 ", 1, true), "LIESMICH")
	end,
	["Anleitung nennt alle Spiele und Goldbefehle"] = function(T)
		local t = read("LIESMICH.txt")
		for _, s in ipairs({ "hoch", "tod", "muenze", "/handy deckel", "/handy goldtest", "bewegt kein Gold", "auf beiden Seiten Version 1.1", "Gobbo-Bombe", "Lava-Arena (2 bis 20)", "Drachenspur (2 bis 20)", "Gobbo-Rallye (2 bis 20)", "Lügenbecher (2 bis 8)", "Alle brauchen dafür Version 1.5", "Alle brauchen für die Arena Version 1.4", "Roulette", "Gobbo-Rennen (2 bis 20)", "Blackjack (2 bis 7)", "brauchen bei allen Version 1.3", "brauchen bei allen Version 1.2" }) do T.ok(t:find(s, 1, true), s) end
	end,
	["ZIP: alles drin, nichts Privates"] = function(T)
		local dir = sh("mktemp -d"):gsub("%s+$", "")
		-- Nachbau mit eigenem Hintergrundbild des Besitzers
		sh("mkdir -p " .. dir .. "/a/Stammtisch " .. dir .. "/a/Stammtisch_Bilder && cp -r *.lua *.toc *.xml *.txt Fonts tools tests " .. dir .. "/a/Stammtisch/ && mkdir " .. dir .. "/a/Stammtisch/Textures " .. dir .. "/a/Stammtisch/Sounds && cp Textures/muenze_k.tga Textures/gr_bombe.tga Textures/gr_becher.tga " .. dir .. "/a/Stammtisch/Textures/ && cp Sounds/tap.ogg " .. dir .. "/a/Stammtisch/Sounds/")
		sh("cd " .. dir .. "/a/Stammtisch_Bilder && echo x > Stammtisch_Bilder.toc && echo x > LIESMICH.txt && echo x > Zuschneiden.html && echo privat > bild1.jpg")
		local out = sh("cd " .. dir .. "/a/Stammtisch && python3 -I tools/pack.py")
		local list = sh("python3 -I -m zipfile -l " .. dir .. "/a/Stammtisch/dist/Stammtisch-1.5.1.zip")
		for f in read("Stammtisch.toc"):gmatch("([%w_]+%.lua)") do T.ok(list:find("Stammtisch/" .. f, 1, true), f .. " fehlt: " .. out) end
		for _, f in ipairs({ "Stammtisch/Stammtisch.toc", "Stammtisch/Bindings.xml", "Stammtisch/LIESMICH.txt", "Stammtisch/Fonts/LICENSE.txt", "Stammtisch/Textures/muenze_k.tga", "Stammtisch/Textures/gr_bombe.tga", "Stammtisch/Textures/gr_becher.tga", "Stammtisch/Sounds/tap.ogg", "Stammtisch_Bilder/Stammtisch_Bilder.toc", "Stammtisch_Bilder/Zuschneiden.html" }) do T.ok(list:find(f, 1, true), f) end
		for _, f in ipairs({ "bild1.jpg", "tests/", "tools/", "docs/", ".git", "dist/" }) do T.ok(not list:find(f, 1, true), f .. " gehört nicht hinein") end
		-- fehlt eine Datei der Liste, gibt es kein Paket
		sh("cd " .. dir .. "/a/Stammtisch && rm -r dist Gamble.lua && python3 -I tools/pack.py")
		T.eq(io.open(dir .. "/a/Stammtisch/dist/Stammtisch-1.5.1.zip"), nil)
		sh("rm -r " .. dir)
	end,
}
