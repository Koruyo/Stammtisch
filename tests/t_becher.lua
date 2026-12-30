-- Lügenbecher: Regeln
local W, Client = ...
local function rules() local w = W.New() return Client.New(w, "Anna", {}).ns.RoundRules end
local function new(K, n, mode, id) local s = K.New("becher", mode or "5", n, id or "abc", { open = true }) s:Entry(1, 1, n, 0) return s end
local function shake(K, s, skip) for i = 1, s.n do if s.stage == "plan" and s.due[i] and s.phase == "play" then s:Plan(i, i == skip and K.NONE or i * 100 + s.nr, 1, i * 7) end end end
local function last(s, k) for i = #s.ev, 1, -1 do if s.ev[i].k == k then return s.ev[i] end end end
-- so viele zeigen gerade die Zahl f
local function count(K, s, f) local n = 0 for i in pairs(s.inn) do for _, d in ipairs(K.BecherDice(s, i, s.plan[i])) do if d == f then n = n + 1 end end end return n end
return {
	["Becher: Fünf oder drei Würfel, geschüttelt wird zugleich, dann beginnt der Ausgeloste"] = function(T)
		local K = rules() local s = new(K, 3) for i = 1, 3 do T.eq(s.val[i], 5) end T.eq(new(K, 3, "3").val[1], 3) T.eq(s.stage, "plan") T.ok(not s:Bid(1, 1, 1, 1))
		shake(K, s) T.eq(s.stage, "say") T.eq(s.turn, s.first) T.ok(s.due[s.first]) T.ok(not s:Liar(s.turn, 1), "noch nichts angesagt")
	end,
	["Becher: Würfel sind eins bis sechs, gleichmäßig, und bei allen dieselben"] = function(T)
		local K = rules() local s = new(K, 2) s.cast = 5 local cnt = { 0, 0, 0, 0, 0, 0 }
		for c = 0, 2999 do local d = K.BecherDice(s, 1, c) T.eq(#d, 5) for k, v in ipairs(d) do cnt[v] = cnt[v] + 1 T.eq(K.BecherDice(s, 1, c)[k], v) end end
		for f = 1, 6 do T.ok(cnt[f] > 2300 and cnt[f] < 2700, f .. ": " .. cnt[f]) end
		s.cast = 6 local a, same = K.BecherDice(s, 1, 77), 0 s.cast = 7 for k, v in ipairs(K.BecherDice(s, 1, 77)) do if v == a[k] then same = same + 1 end end T.ok(same < 5, "der Server würfelt mit")
	end,
	["Becher: Ansagen muss höher sein: mehr Würfel oder gleich viele einer höheren Zahl"] = function(T)
		local K = rules() local s = new(K, 2) shake(K, s) local a = s.turn local b = 3 - a
		T.ok(not s:Bid(b, 1, 1, 1), "nicht dran") T.ok(not s:Bid(a, 0, 3, 1)) T.ok(not s:Bid(a, 1, 7, 1)) T.ok(not s:Bid(a, 11, 2, 1), "mehr als alle Würfel") T.ok(not s:Bid(a, 1.5, 2, 1))
		T.ok(s:Bid(a, 2, 4, 1)) T.eq(s.turn, b) T.ok(not s:Bid(b, 2, 4, 1)) T.ok(not s:Bid(b, 2, 3, 1)) T.ok(not s:Bid(b, 1, 6, 1)) T.ok(s:Bid(b, 2, 5, 1)) T.ok(s:Bid(a, 3, 1, 1)) T.eq(s.bid.c, 3) T.eq(s.bid.i, a)
	end,
	["Becher: Stimmt die Ansage, verliert der Rufer, sonst der Ansager, und der Verlierer beginnt"] = function(T)
		local K = rules()
		for want = 0, 1 do
			local s = new(K, 3) shake(K, s) local a = s.turn local f = 4 local n = count(K, s, f)
			T.ok(s:Bid(a, n + want, f, 1) or n + want == 0) if n + want > 0 then
				local b = s.turn T.ok(s:Liar(b, 1)) local e, loser = last(s, "show"), want == 0 and b or a
				T.eq(e.count, n) T.eq(e.loser, loser) T.eq(s.val[loser], 4) T.eq(s.nr, 2) T.eq(s.stage, "plan") T.eq(s.lead, loser) shake(K, s) T.eq(s.turn, loser) T.eq(#K.BecherDice(s, loser, 1), 4)
			end
		end
	end,
	["Becher: Wer nicht schüttelt, verliert einen Würfel und setzt diese Runde aus"] = function(T)
		local K = rules() local s = new(K, 3) shake(K, s, 2) T.eq(s.val[2], 4) T.eq(s.idle[2], 1) T.ok(not s.inn[2]) T.eq(s.stage, "say") T.ok(s.turn ~= 2) for _ = 1, 3 do local i = s.turn T.ok(i ~= 2) s:Bid(i, (s.bid and s.bid.c or 0) + 1, 1, 1) end
		local z = new(K, 2) shake(K, z, 1) T.eq(z.val[1], 4) T.eq(z.nr, 2, "allein lügt es sich nicht") T.eq(z.stage, "plan")
	end,
	["Becher: Wer nicht ansagt, verliert einen Würfel, für die anderen gilt die Runde nicht"] = function(T)
		local K = rules() local s = new(K, 3) shake(K, s) local a = s.turn s:Bid(a, 9, 6, 1) local b = s.turn K.SEALED.becher.skip(s, b, 1) T.eq(s.val[b], 4) T.eq(s.val[a], 5) T.eq(s.nr, 2) T.eq(s.lead, b) T.eq(s.idle[b], 1)
	end,
	["Becher: Letzter mit Würfeln gewinnt, fliegen alle zugleich, teilen sie"] = function(T)
		local K = rules() local s = new(K, 2, "3") s.val = { 1, 1 } shake(K, s) local a = s.turn s:Bid(a, 2, 6, 1) local win = count(K, s, 6) >= 2 and a or 3 - a s:Liar(s.turn, 1) T.eq(s.phase, "over") T.eq(s:Result(), "s" .. win)
		s = new(K, 2) s.val = { 1, 1 } for i = 1, 2 do s:Plan(i, K.NONE, 1, 1) end T.eq(s:Result(), "s1.2")
	end,
	["Becher: Geht einer mitten in der Runde, wird neu geschüttelt, geht ein Ausgeschiedener, nicht"] = function(T)
		local K = rules() local s = new(K, 4) s.val[4] = 1 shake(K, s, 4) T.ok(not s.live[4]) s:Bid(s.turn, 1, 2, 1) local nr, i = s.nr, s.turn s:Entry(4, 5, 2000, 2) T.eq(s.nr, nr) T.eq(s.turn, i)
		s:Entry(1, 5, 2000, 2) T.eq(s.nr, nr + 1) T.eq(s.stage, "plan") T.ok(not s.bid) for k = 2, 3 do T.eq(s.val[k], 5) end s:Entry(2, 5, 2000, 2) T.eq(s:Result(), "s3")
	end,
	["Becher: Gobbos sagen immer etwas Erlaubtes, jede Runde endet, schwere schlagen leichte"] = function(T)
		local K = rules()
		for _, o in ipairs({ { 2, 60, 0.56 }, { 4, 60, 0.31 }, { 8, 12, 0 } }) do
			local won = 0
			for k = 1, o[2] do
				local s, steps = new(K, o[1], "5", "r" .. k), 0
				while s.phase == "play" do steps = steps + 1 T.ok(steps < 900)
					if s.stage == "plan" then for i = 1, s.n do if s.phase == "play" and s.stage == "plan" and s.due[i] then s:Plan(i, math.random(8000) - 1, 1, math.random(1000)) end end
					else local i = s.turn local c, f = K.BecherMove(s, i, i == 1, K.BecherDice(s, i, s.plan[i])) if c then T.ok(s:Bid(i, c, f, 1), "erlaubt") else T.ok(s:Liar(i, 1)) end end
				end
				for _, i in ipairs(s.win) do if i == 1 then won = won + 1 / #s.win end end
			end
			T.ok(won / o[2] >= o[3], o[1] .. " Leute: " .. won / o[2])
		end
	end,
}
