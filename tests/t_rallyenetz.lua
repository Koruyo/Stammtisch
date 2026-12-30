-- Gobbo-Rallye mit der Gruppe
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local H = assert(loadfile("tests/geheim.lua"))(W, Client)
local S, plan, same, turn, booked = H.S, H.plan, H.same, H.turn, H.booked
local function start(T, n, stake) return H.start(T, "rallye", "n", n, stake) end
return {
	["Rallyefunk: Zu viert bis zum Ende, alle rechnen dasselbe"] = function(T)
		local w, c = start(T, 4) same(T, c) plan(c) turn(T, w, c, 2) same(T, c) H.finish(T, w, c) local a = S(c[1]):Result() for i = 2, 4 do T.eq(S(c[i]):Result(), a) end
	end,
	["Rallyefunk: Wer die Karte nachträglich tauscht oder eine schon gelegte nimmt, bleibt stehen"] = function(T)
		local w, c = start(T, 3) plan(c, function(i) return i end) local v = c[2].ns.round.vow v.parts[3] = v.parts[3] + 8000 turn(T, w, c, 2, 40) T.eq(S(c[1]).pos[2], 0) T.eq(S(c[1]).pos[1], 2) T.eq(S(c[1]).idle[2], 1) same(T, c)
		plan(c, function() return 5 end) turn(T, w, c, 3, 30) T.ok(not c[1].ns.RoundPlan(5), "gibt es nicht mehr")
	end,
	["Rallyefunk: Wer nichts legt, bleibt stehen, es geht weiter"] = function(T)
		local w, c = start(T, 3) plan(c, function(i) return i end, 2) turn(T, w, c, 2, 40) same(T, c) T.eq(S(c[1]).pos[2], 0) T.eq(S(c[3]).deck[2], 511)
	end,
	["Rallyefunk: Laden und Gehen mitten im Zug, um Gold"] = function(T)
		local w, c = start(T, 4, 10) plan(c) w:Run(0.2) w.hold.Cora = w.now + 14 turn(T, w, c, 2, 60) w:Run(15) same(T, c) plan(c) w:Run(0.4) c[4].ns.RoundLeave() w:Run(5) local l = { c[1], c[2], c[3] } same(T, l) H.finish(T, w, l) w:Run(60) booked(T, c)
		T.ok(L.stand(c[4], "Anna") + L.stand(c[4], "Bert") + L.stand(c[4], "Cora") < 0)
	end,
	["Rallyefunk: Zu zwanzigst um Gold bis zum Ende"] = function(T)
		local w, c = start(T, 20, 10) H.finish(T, w, c, 600) local a = S(c[1]):Result() for i = 2, 20 do T.eq(S(c[i]):Result(), a, "Platz " .. i) end w:Run(60) booked(T, c)
	end,
}
