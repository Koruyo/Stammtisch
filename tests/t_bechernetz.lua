-- Lügenbecher mit der Gruppe
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local H = assert(loadfile("tests/geheim.lua"))(W, Client)
local S, plan, same, turn, wait, booked = H.S, H.plan, H.same, H.turn, H.wait, H.booked
local function start(T, n, stake, mode) return H.start(T, "becher", mode or "5", n, stake) end
local function all(c, fn) for _, x in ipairs(c) do local s = S(x) if s and not fn(s) then return false end end return true end
local function saying(T, w, c) wait(T, w, function() return all(c, function(s) return s.stage == "say" end) end, 40, "alle geschüttelt") end
local function who(c) return S(c[1]).turn end
local function agree(T, c) local a = S(c[1]) for i, x in ipairs(c) do local s = S(x) if s then T.eq(s.turn, a.turn, "dran bei " .. i) T.eq(s.bid and s.bid.c .. "x" .. s.bid.f, a.bid and a.bid.c .. "x" .. a.bid.f) for j = 1, s.n do T.eq(s.val[j], a.val[j], "Würfel " .. j) end end end end
return {
	["Becherfunk: Zu viert bis zum Ende, alle rechnen dasselbe"] = function(T)
		local w, c = start(T, 4) same(T, c) plan(c) saying(T, w, c) agree(T, c) H.finish(T, w, c, 1200) local a = S(c[1]):Result() T.ok(a) for i = 2, 4 do T.eq(S(c[i]):Result(), a) end
	end,
	["Becherfunk: Meine Würfel kenne nur ich, bis aufgedeckt wird, dann stimmen sie"] = function(T)
		local w, c = start(T, 3) T.eq(c[1].ns.RoundDice(), nil) plan(c) saying(T, w, c) local mine = {} for i = 1, 3 do mine[i] = c[i].ns.RoundDice() T.eq(#mine[i], 5) for j = 1, 3 do T.eq(S(c[i]).plan[j], nil) end end
		local a = who(c) T.ok(not c[a % 3 + 1].ns.RoundBid(1, 2), "nicht dran") T.ok(not c[a].ns.RoundLiar()) T.ok(c[a].ns.RoundBid(3, 4)) T.ok(not c[a].ns.RoundBid(4, 4), "nur einmal") w:Run(2) agree(T, c) T.eq(S(c[1]).bid.c, 3) T.ok(c[who(c)].ns.RoundLiar()) turn(T, w, c, 2, 30) agree(T, c)
		for i = 1, 3 do local e for _, v in ipairs(S(c[i]).ev) do if v.k == "show" then e = v end end for j = 1, 3 do T.eq(table.concat(e.dice[j]), table.concat(mine[j]), "Würfel von " .. j .. " bei " .. i) end end
	end,
	["Becherfunk: Wer seine Zahl nachträglich tauscht, verliert selbst, für die anderen gilt die Runde nicht"] = function(T)
		local w, c = start(T, 4) plan(c) saying(T, w, c) local v = c[2].ns.round.vow v.parts[3] = (v.parts[3] + 10 - 1) % 80000 + 1 c[who(c)].ns.RoundBid(1, 2) w:Run(2) c[who(c)].ns.RoundLiar() turn(T, w, c, 2, 40) agree(T, c) for i = 1, 4 do T.eq(S(c[1]).val[i], i == 2 and 4 or 5) end
	end,
	["Becherfunk: Wer nicht schüttelt, setzt aus und verliert einen Würfel, wer nicht ansagt, auch"] = function(T)
		local w, c = start(T, 3) plan(c, nil, 2) wait(T, w, function() return all(c, function(s) return s.stage == "say" end) end, 60) agree(T, c) T.eq(S(c[1]).val[2], 4) local a = who(c) T.ok(a ~= 2) turn(T, w, c, 2, 60) agree(T, c) T.eq(S(c[1]).val[a], 4) T.eq(S(c[1]).lead, a)
	end,
	["Becherfunk: Ist einer ganz weg vom Fenster, machen die anderen weiter"] = function(T)
		local w, c = start(T, 4) plan(c) saying(T, w, c) local a = who(c) w.hold[c[a].name] = w.now + 100 c[a].ns.RoundBid = function() end local l = {} for i = 1, 4 do if i ~= a then l[#l + 1] = c[i] end end
		wait(T, w, function() return all(l, function(s) return s.nr >= 2 end) end, 80) agree(T, l) T.eq(S(l[1]).val[a], 4)
	end,
	["Becherfunk: Laden beim Schütteln, Ansagen und Aufdecken hält nur kurz auf"] = function(T)
		local w, c = start(T, 4) plan(c) w:Run(0.2) w.hold.Cora = w.now + 9 saying(T, w, c) agree(T, c) c[who(c)].ns.RoundBid(2, 3) w:Run(0.1) w.hold.Bert = w.now + 8 w:Run(10) agree(T, c) c[who(c)].ns.RoundLiar() w:Run(0.1) w.hold.Anna = w.now + 8 turn(T, w, c, 2, 50) w:Run(8) same(T, c) agree(T, c) for i = 1, 4 do T.eq(S(c[1]).idle[i], 0) end
	end,
	["Becherfunk: Gehen mitten im Ansagen und beim Aufdecken, um Gold"] = function(T)
		local w, c = start(T, 5, 10) plan(c) saying(T, w, c) c[who(c)].ns.RoundBid(2, 3) w:Run(2) local a = who(c) c[a].ns.RoundLeave() w:Run(3) local l = {} for i = 1, 5 do if i ~= a then l[#l + 1] = c[i] end end agree(T, l) T.eq(S(l[1]).stage, "plan") for i = 1, 5 do T.eq(S(l[1]).val[i], 5) end
		plan(l) saying(T, w, l) c[who(l)].ns.RoundBid(2, 3) w:Run(2) local b = who(l) c[b].ns.RoundLiar() c[b].ns.RoundLeave() w:Run(8) local m = {} for _, x in ipairs(l) do if x ~= c[b] then m[#m + 1] = x end end same(T, m) agree(T, m) H.finish(T, w, m, 1500) w:Run(60) booked(T, c)
	end,
	["Becherfunk: Ein langer Ladebildschirm kostet höchstens einen Würfel, danach bleibt Zeit"] = function(T)
		for _, sec in ipairs({ 28, 32, 35 }) do
			local w, c = start(T, 3) plan(c) saying(T, w, c) local a = who(c) local b = a % 3 + 1 w:Run(10) w.hold[c[b].name] = w.now + sec w:Run(14) T.ok(c[a].ns.RoundBid(2, 3))
			while w.hold[c[b].name] and w.now < w.hold[c[b].name] do w:Run(0.2) end w:Run(0.4)
			local s = S(c[b]) T.ok(s:PlanLeft(w.now) > 6, sec .. " s: noch " .. s:PlanLeft(w.now)) if s.stage == "say" and s.turn == b then T.ok(c[b].ns.RoundCanSay()) T.ok(c[b].ns.RoundBid(3, 3), "darf noch ansagen") end
			w:Run(3) for _, x in ipairs(c) do if x.ns.RoundCanPlan() then x.ns.RoundPlan(7) end end w:Run(3) T.ok(S(c[a]).val[b] >= 4, sec .. " s: " .. S(c[a]).val[b]) T.ok(S(c[a]).idle[b] <= 1)
		end
	end,
	["Becherfunk: Das Siegel hat drei Zeilen, die dritte zählt mit, die Arena bleibt bei zwei"] = function(T)
		local w, c = start(T, 3) local s = S(c[1]) local from = #w.rolls plan(c) saying(T, w, c) local n = 0 for k = from + 1, #w.rolls do if w.rolls[k].who == "Bert" and w.rolls[k].hi > 100000 and w.rolls[k].hi <= 500000 then n = n + 1 end end T.eq(n, 3)
		T.eq(#s.num[2], 3) for i = 1, 3 do S(c[i]).num[2][3] = S(c[i]).num[2][3] % 200000 + 1 end c[who(c)].ns.RoundBid(1, 2) w:Run(2) c[who(c)].ns.RoundLiar() turn(T, w, c, 2, 40) agree(T, c) for i = 1, 3 do T.eq(S(c[1]).val[i], i == 2 and 4 or 5) end
		w, c = H.start(T, "arena", "n", 3) from = #w.rolls plan(c) turn(T, w, c, 2) n = 0 for k = from + 1, #w.rolls do if w.rolls[k].who == "Bert" and w.rolls[k].hi > 100000 and w.rolls[k].hi <= 500000 then n = n + 1 end end T.eq(n, 2)
	end,
	["Becherfunk: Zu zweit und zu acht um Gold bis zum Ende"] = function(T)
		for _, n in ipairs({ 2, 8 }) do local w, c = start(T, n, 10, "3") H.finish(T, w, c, 2000) local a = S(c[1]):Result() for i = 2, n do T.eq(S(c[i]):Result(), a, "Platz " .. i) end w:Run(60) booked(T, c) end
	end,
	["Becherfunk: Ansagen und Siegel stehen nicht im Chatfenster"] = function(T)
		local _, c = start(T, 2) local K = c[1].ns.RoundRules T.ok(K.SealRange("becher", S(c[1]):BidSign(1, 1))) T.ok(K.SealRange("becher", S(c[1]):LiarSign())) T.ok(not K.SealRange("arena", 12001)) T.ok(not K.SealRange("becher", 12501)) T.ok(not K.SealRange("becher", 100))
	end,
}
