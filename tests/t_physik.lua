-- Würfelphysik und Griff, ganz ohne Oberfläche
local W, Client = ...
local ns
local function phys()
	if not ns then ns = Client.New(W.New(), "Anna", {}).ns end
	return ns.Phys
end
local function dice(n) local l = {} for i = 1, n do l[i] = { x = (i - 3) * 1.2, y = -1, z = 2.2, vx = 0, vy = 0, vz = 0 } end return l end
local function run(P, s, dt) local all = {} for _ = 1, math.ceil(s / dt) do for _, e in ipairs(P:Step(dt)) do all[#all + 1] = e end end return all end
local function checkLanded(T, l, why)
	for i, b in ipairs(l) do
		T.eq(b.state, "rest", why .. ", Würfel " .. i)
		T.ok(math.abs(b.x) <= 3.001 and b.y >= -3.001 and b.y <= 1.701, why .. ", im Feld: " .. b.x .. " / " .. b.y)
		T.near(b.z, 0.5, 0.001)
		T.eq(b.frame, 35)
		for k = 1, i - 1 do
			local d = math.sqrt((b.x - l[k].x) ^ 2 + (b.y - l[k].y) ^ 2)
			T.ok(d >= 1.2, why .. ", Abstand " .. d)
		end
	end
end
local function griff(over)
	local log = {}
	local g = phys().Grip({ ux = 10, uy = 10, can = function() return over ~= "nein" end,
		lift = function() log[#log + 1] = "lift" end, toss = function(a) log[#log + 1] = "toss " .. tostring(a) end, drop = function() log[#log + 1] = "drop" end })
	return g, log
end

local TESTS = {
	["kleiner Tisch mit zwei Würfeln"] = function(T)
		for seed = 1, 200 do
			math.randomseed(seed)
			local P = phys().New({ w = 4.1, h = 5.4 })
			local l = { { x = -1, y = -1, z = 2.2, vx = 0, vy = 0, vz = 0 }, { x = 1, y = -1, z = 2.2, vx = 0, vy = 0, vz = 0 } }
			P:Toss({ l[1] }, math.random() * 18 - 9, math.random() * 18 - 9)
			run(P, 0.7, 1 / 60)
			P:Toss({ l[2] }, math.random() * 18 - 9, math.random() * 18 - 9)
			run(P, ns.TOSS_MAX, 1 / 60)
			for _, b in ipairs(l) do T.eq(b.state, "rest") T.ok(math.abs(b.x) <= 1.551 and math.abs(b.y) <= 2.201, b.x .. " / " .. b.y) end
			T.ok(math.sqrt((l[1].x - l[2].x) ^ 2 + (l[1].y - l[2].y) ^ 2) >= 1.2, "Abstand")
		end
	end,
	["Würfel fliegen in die Wurfrichtung"] = function(T)
		local sum = 0
		for seed = 1, 50 do
			math.randomseed(seed)
			local P = phys().New({ w = 40, h = 40 })
			local l = { { x = 0, y = 0, z = 2.2, vx = 0, vy = 0, vz = 0 } }
			P:Toss(l, -6, 0)
			run(P, ns.TOSS_MAX, 1 / 60)
			T.ok(l[1].x < -1.5, "nach links: " .. l[1].x) T.eq(l[1].side, -1)
			sum = sum + l[1].x
		end
		T.ok(sum / 50 > -12)
	end,
	["Bilder und Ort springen beim Übergang nicht"] = function(T)
		for seed = 1, 100 do
			math.randomseed(seed)
			local P = phys().New({ w = 7, h = 7 })
			local l = dice(5)
			P:Toss(l, math.random() * 18 - 9, math.random() * 18 - 9)
			local old = {}
			for _ = 1, 210 do
				for i, b in ipairs(l) do old[i] = { b.x, b.y, b.z, b.frame, b.state } end
				P:Step(1 / 60)
				for i, b in ipairs(l) do
					local o = old[i]
					T.ok(math.abs(b.x - o[1]) < 0.3 and math.abs(b.y - o[2]) < 0.3, "Sprung zur Seite: " .. b.x - o[1] .. " / " .. b.y - o[2] .. " " .. b.state)
					T.ok(math.abs(b.z - o[3]) < 0.45, "Sprung in der Höhe: " .. b.z - o[3] .. " " .. b.state)
					if o[5] == "film" then T.ok(b.frame >= o[4] and b.frame - o[4] < 1.01, "Bilder laufen vorwärts") end
				end
			end
		end
	end,
	["Aufschlag, Wand und Stoß werden gemeldet"] = function(T)
		math.randomseed(3)
		local seen = {}
		for _ = 1, 20 do
			local P = phys().New({ w = 7, h = 7 })
			local l = dice(5)
			P:Toss(l, 9, 0)
			local firsts = 0
			for _, e in ipairs(run(P, ns.TOSS_MAX, 1 / 60)) do seen[e.kind] = true if e.kind == "floor" and e.first then firsts = firsts + 1 end end
			T.eq(firsts, 5)
		end
		T.ok(seen.floor and seen.wall and seen.dice)
	end,
	["Hand folgt der Maus und bleibt beisammen"] = function(T)
		local P = phys().New({ w = 7, h = 7, top = 2.2 })
		local l = dice(5)
		local rattle = 0
		for i = 1, 180 do
			local a = i / 60 * 14
			local mx, my = math.cos(a) * 5, math.sin(a) * 1.5 -- die Maus verlässt den Tisch
			rattle = rattle + P:Hold(l, mx, my, 1 / 60)
			mx = math.max(-3, math.min(3, mx))
			for _, b in ipairs(l) do
				T.eq(b.state, "hand")
				T.ok(math.sqrt((b.x - mx) ^ 2 + (b.y - my) ^ 2) <= 1.601, "zu weit weg")
				T.ok(math.abs(b.x) <= 3.001 and b.y >= -3.001 and b.y <= 1.701, "nicht mehr über dem Tisch")
			end
		end
		T.ok(rattle > 5, "rasselt: " .. rattle)
	end,
	["ruhige Hand rasselt nicht"] = function(T)
		local P = phys().New({ w = 7, h = 7 })
		local l = dice(5)
		for _ = 1, 60 do P:Hold(l, 0, 0, 1 / 60) end
		local n = 0
		for _ = 1, 60 do n = n + P:Hold(l, 0, 0, 1 / 60) end
		T.eq(n, 0)
		for i, b in ipairs(l) do for k = 1, i - 1 do T.ok(math.sqrt((b.x - l[k].x) ^ 2 + (b.y - l[k].y) ^ 2) > 0.8, "liegen ineinander") end end
	end,
	["still losgelassen fällt trotzdem"] = function(T)
		for seed = 1, 50 do
			math.randomseed(seed)
			local P = phys().New({ w = 7, h = 7, top = 2.2 })
			local l = dice(5)
			for _ = 1, 30 do P:Hold(l, 3, 1.7, 1 / 60) end -- in der Ecke
			P:Toss(l, 0, 0)
			run(P, ns.TOSS_MAX, 1 / 60)
			checkLanded(T, l, "still " .. seed)
		end
	end,
	["großer Zeitsprung"] = function(T)
		for seed = 1, 50 do
			math.randomseed(seed)
			local P = phys().New({ w = 7, h = 7, top = 2.2 })
			local l = dice(5)
			P:Hold(l, 0, 0, 0.1)
			P:Toss(l, 9, 9)
			run(P, ns.TOSS_MAX + 0.1, 0.1)
			checkLanded(T, l, "Sprung " .. seed)
		end
	end,
	["liegende Würfel bleiben liegen"] = function(T)
		local P = phys().New({ w = 7, h = 7 })
		local l = { { x = 0, y = 0, z = 0.5, vx = 0, vy = 0, vz = 0, state = "rest", frame = 35 } }
		P:Add(l[1])
		local b = { x = -2, y = 0, z = 2.2, vx = 0, vy = 0, vz = 0 }
		P:Toss({ b }, 5, 0)
		run(P, ns.TOSS_MAX, 1 / 60)
		T.eq(l[1].x, 0) T.eq(l[1].y, 0)
		T.ok(math.sqrt(b.x ^ 2 + b.y ^ 2) >= 1.2)
	end,
	["Richtung hin und zurück"] = function(T)
		local P = phys()
		local x, y = P.ParseAim(P.Aim(-4.5, 3))
		T.near(x, -4.5, 0.05) T.near(y, 3, 0.05)
		for _, s in ipairs({ "x", "9e9.1", "", "1", "1.2.3", "99999999999.1", " 1.2" }) do T.eq(P.ParseAim(s), nil, s) end
		T.eq(P.ParseAim(nil), nil)
		x, y = P.ParseAim(P.Aim(100, 0)) T.near(x, 9, 0.05) T.near(y, 0, 0.05)
		x, y = P.ParseAim("9999.9999") T.ok(math.sqrt(x * x + y * y) <= 9.01)
	end,
	["kurzer Klick wirft ohne Richtung"] = function(T)
		local g, log = griff()
		g:Down(0, 0, 1) g:Move(1, 0, 1.03) g:Up(1.05)
		T.eq(table.concat(log, ","), "toss nil")
	end,
	["Halten hebt auf, Loslassen wirft einmal"] = function(T)
		local g, log = griff()
		g:Down(0, 0, 1) g:Move(0, 0, 1.2)
		T.eq(table.concat(log, ","), "lift") T.ok(g.held)
		for i = 1, 10 do g:Move(i * 5, 0, 1.2 + i * 0.02) end -- 250 Punkte je Sekunde, 25 Kanten
		g:Up(1.41) g:Up(1.42)
		T.eq(#log, 2) T.eq(g.held, false)
		local x, y = phys().ParseAim(log[2]:match("^toss (.+)$"))
		T.ok(x > 5 and math.abs(y) < 0.1, log[2])
	end,
	["Ziehen hebt sofort auf"] = function(T)
		local g, log = griff()
		g:Down(0, 0, 1) g:Move(8, 0, 1.02)
		T.eq(table.concat(log, ","), "lift")
	end,
	["vor dem Loslassen still gehalten"] = function(T)
		local g, log = griff()
		g:Down(0, 0, 1) g:Move(50, 0, 1.1) g:Move(50, 0, 1.5) g:Up(1.51)
		T.eq(log[2], "toss 0.0")
	end,
	["Abbruch in der Hand"] = function(T)
		local g, log = griff()
		g:Down(0, 0, 1) g:Move(0, 0, 1.2) g:Cancel() g:Cancel() g:Up(1.3) g:Move(5, 5, 1.4)
		T.eq(table.concat(log, ","), "lift,drop")
	end,
	["Abbruch vor dem Aufheben tut nichts"] = function(T)
		local g, log = griff()
		g:Down(0, 0, 1) g:Cancel() g:Up(1.1)
		T.eq(#log, 0)
	end,
	["nicht dran: nichts passiert"] = function(T)
		local g, log = griff("nein")
		g:Down(0, 0, 1) g:Move(50, 0, 1.3) g:Up(1.4)
		T.eq(#log, 0)
	end,
}
-- 300 Würfe, auf sechs Tests verteilt, damit sie gleichzeitig laufen können
for k = 1, 6 do
	TESTS["Würfel bleiben im Feld, überlappen nicht, werden fertig (" .. k .. " von 6)"] = function(T)
		for seed = k * 50 - 49, k * 50 do
			math.randomseed(seed)
			local P = phys().New({ w = 7, h = 7, top = 2.2 })
			local l = dice(5)
			P:Hold(l, 0, 0, 1 / 60)
			local a, v = math.random() * 6.283, math.random() * 30
			P:Toss(l, math.cos(a) * v, math.sin(a) * v)
			run(P, ns.TOSS_MAX, 1 / 60)
			checkLanded(T, l, "Wurf " .. seed)
		end
	end
end
return TESTS
