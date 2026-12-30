-- Drachenspur mit der Gruppe: verschlossene Pläne, Laden, Betrug, Gehen, Gold
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local H = assert(loadfile("tests/geheim.lua"))(W, Client)
local S, plan, same, turn, booked = H.S, H.plan, H.same, H.turn, H.booked
local function start(T, n, stake) return H.start(T, "spur", "n", n, stake) end
-- alle weit auseinander, Blick nach oben, damit erst einmal keiner fällt
local function calm(c) for _, x in ipairs(c) do local s = S(x) s.fire = {} for i in pairs(s.pos) do s.pos[i], s.head[i] = (s.size - 1) * s.wide + i * 2 + 1, 1 s.fire[s.pos[i]] = i end s.text = nil s:Stamp() end end
return {
	["Spurfunk: Zu viert bis zum Ende, alle rechnen dasselbe"] = function(T)
		local w, c = start(T, 4) same(T, c) plan(c) turn(T, w, c, 2) same(T, c) H.finish(T, w, c)
		local a = S(c[1]):Result() for i = 2, 4 do T.eq(S(c[i]):Result(), a) end
	end,
	["Spurfunk: Vor dem Aufdecken verrät nichts den Plan, und er steht fest"] = function(T)
		local w, c = start(T, 3) local n = #w.rolls c[1].ns.RoundPlan(5) w:Run(6)
		for k = n + 1, #w.rolls do T.ok(w.rolls[k].hi >= 100000 and w.rolls[k].hi <= 500000, "nur das Siegel") end
		T.ok(not c[1].ns.RoundCanPlan()) T.ok(not c[1].ns.RoundPlan(7)) T.ok(c[2].ns.RoundCanPlan())
	end,
	["Spurfunk: Wer die Zeit verstreichen lässt, fliegt geradeaus"] = function(T)
		local w, c = start(T, 3) calm(c) local p = S(c[1]).pos[2] plan(c, function() return 0 end, 2) turn(T, w, c, 2, 40) same(T, c)
		T.eq(S(c[1]).idle[2], 1) T.eq(S(c[1]).pos[2], p - 3 * S(c[1]).wide)
	end,
	["Spurfunk: Wer etwas anderes aufdeckt, als er verschlossen hat, fliegt geradeaus und kann beim zweiten Mal raus"] = function(T)
		local w, c = start(T, 3, 10)
		for k = 1, 2 do
			calm(c) local p = S(c[1]).pos[2] plan(c, function(i) return i == 2 and 9 or 0 end) local v = c[2].ns.round.vow v.parts[3] = v.parts[3] + 700
			turn(T, w, c, k + 1, 40) T.eq(S(c[1]).idle[2], k) T.eq(S(c[1]).pos[2], p - 3 * S(c[1]).wide) same(T, c)
		end
		T.ok(c[1].ns.RoundKick(2)) w:Run(2) for _, i in ipairs({ 1, 3 }) do T.eq(S(c[i]).live[2], false) end
	end,
	["Spurfunk: Ladebildschirm mitten im Zug, danach stimmt alles"] = function(T)
		for _, sec in ipairs({ 8, 16 }) do
			local w, c = start(T, 4) calm(c) plan(c, function() return 0 end) w:Run(0.2) w.hold.Cora = w.now + sec
			turn(T, w, c, 2, 60) w:Run(sec) same(T, c) H.finish(T, w, c) T.eq(S(c[3]):Result(), S(c[1]):Result())
		end
	end,
	["Spurfunk: Einer geht mitten im Zug, um Gold zahlt er"] = function(T)
		for _, when in ipairs({ 0, 0.3, 1.2 }) do
			local w, c = start(T, 4, 10) plan(c, function() return 0 end) w:Run(when) c[4].ns.RoundLeave() local l = { c[1], c[2], c[3] }
			w:Run(5) same(T, l) H.finish(T, w, l) w:Run(60) booked(T, c)
			T.ok(L.stand(c[4], "Anna") + L.stand(c[4], "Bert") + L.stand(c[4], "Cora") < 0, "wer geht, verliert")
		end
	end,
	["Spurfunk: Zu zweit um Gold"] = function(T)
		local w, c = start(T, 2, 10) H.finish(T, w, c) w:Run(40) booked(T, c)
	end,
	["Spurfunk: Zu zwanzigst um Gold bis zum Ende"] = function(T)
		local w, c = start(T, 20, 10) H.finish(T, w, c, 600)
		local a = S(c[1]):Result() for i = 2, 20 do T.eq(S(c[i]):Result(), a, "Platz " .. i) end w:Run(60) booked(T, c)
	end,
	["Spurfunk: Wer nur 1.4 hat, wird nicht gefragt"] = function(T)
		local w, c = L.group(2) c[1].ns.Supports = function(_, v) return (v or 1) <= 4 end
		T.ok(not c[1].ns.RoundOpen("spur", "n")) T.ok(c[1].ns.RoundOpen("arena", "n"))
	end,
}
