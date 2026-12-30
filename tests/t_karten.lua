-- Regeln von Gobbo-Rennen und Blackjack
local W, Client = ...
local function rules() local w = W.New() return Client.New(w, "Anna", {}).ns.RoundRules end
local function new(K, game, mode, n, first, opt) local s = K.New(game, mode, n, "abc", opt) s:Entry(1, first or 1, n, 0) return s end
local function last(s, k) for i = #s.ev, 1, -1 do if s.ev[i].k == k then return s.ev[i] end end end
local AT, BIG = 100, 50000
-- Rennen Nummer nr: Platz i nimmt Gobbo g
local function pick(s, i, g, t) return s:Entry(i, 1, s:Runner(g), t or 1) end
-- Blackjack mit gesetzten Karten: cards[i] = Karten, d = Karten der Bank
-- eine Karte vom Kasten
local function card(s, i, c, t) return s:Entry(i, c, s:Sheet(i), t) end
local function deal(s, cards, d)
	s:Entry(s.opt.bank or 1, 777, s:Give(), 1)
	for i, c in pairs(cards) do s.hand[i] = c end
	s.dealer = d
	s.due = {} for i, c in pairs(cards) do if s.Points(c) < 21 then s.due[i] = true end end
	s.stage, s.turn = "act", nil
end
local function sum(l) local n = 0 for _, v in ipairs(l) do n = n + v end return n end

return {
	---------------------------------------------------------------- Rennen
	["Rennen: erst wählen alle, dann startet ein einziger Wurf"] = function(T)
		local s = new(rules(), "rennen", "1", 3)
		T.eq(s.nr, 1) T.ok(not s:Entry(1, 7, BIG, 1), "noch nicht alle")
		T.ok(not s:Entry(1, 1, AT + 13, 1)) T.ok(not s:Entry(1, 1, AT + 7, 1), "Zahl des nächsten Rennens") T.ok(pick(s, 1, 3)) T.ok(not pick(s, 1, 4), "nur einmal")
		pick(s, 2, 3) T.eq(s.wait, nil) pick(s, 3, 5) T.ok(s.wait)
		T.ok(s:Entry(2, 4711, BIG, 2)) T.eq(s.phase, "over")
		local e = last(s, "race") local seen = {}
		for p = 1, 6 do seen[e.order[p]] = true end for g = 1, 6 do T.ok(seen[g], "Gobbo " .. g .. " kommt an") end
		local p3, p5 for p, g in ipairs(e.order) do if g == 3 then p3 = p elseif g == 5 then p5 = p end end
		T.eq(table.concat(s.win, "."), p3 < p5 and "1.2" or "3") T.eq(s:Result(), p3 < p5 and "s1.2" or "s3")
		T.eq(s.val[1], ({ 10, 6, 4, 3, 2, 1 })[p3])
	end,
	["Rennen: jede Reihenfolge ist gleich wahrscheinlich, für alle dieselbe"] = function(T)
		local K, hit, all = rules(), {}, {}
		for v = 1, 14400 do
			local s = K.New("rennen", "1", 2, "id" .. v % 29) s:Entry(1, 1, 2, 0) pick(s, 1, 1) pick(s, 2, 2) s:Entry(1, (v * 6151) % BIG + 1, BIG, 0)
			local o = last(s, "race").order all[table.concat(o)] = (all[table.concat(o)] or 0) + 1
			for p, g in ipairs(o) do hit[p * 10 + g] = (hit[p * 10 + g] or 0) + 1 end
		end
		for p = 1, 6 do for g = 1, 6 do T.ok(math.abs(hit[p * 10 + g] - 2400) < 220, "Platz " .. p .. " Gobbo " .. g .. ": " .. hit[p * 10 + g]) end end
		local n, top = 0, 0 for _, k in pairs(all) do n = n + 1 top = math.max(top, k) end T.eq(n, 720, "alle Reihenfolgen kommen vor") T.ok(top < 50, "keine zu oft: " .. top)
	end,
	["Pokal: drei Rennen, Punkte zählen zusammen, wer geht, gewinnt nicht"] = function(T)
		local s = new(rules(), "rennen", "3", 4)
		for nr = 1, 3 do
			T.eq(s.nr, nr) T.eq(s.phase, "play")
			for i = 1, 4 do if s.live[i] then T.ok(pick(s, i, i)) end end
			if nr == 2 then s:Entry(4, 1, 2000, 2) T.eq(s.out[4], "gone") end
			s:Entry(3, nr * 991, BIG, 3)
		end
		T.eq(s.phase, "over") local best = math.max(s.val[1], s.val[2], s.val[3])
		for _, i in ipairs(s.win) do T.eq(s.val[i], best) T.ok(i ~= 4) end
		s = new(rules(), "rennen", "3", 3) s:Entry(2, 1, 2000, 1) pick(s, 1, 1) s:Entry(3, 1, 2000, 1) T.eq(s:Result(), "s1", "der Letzte gewinnt")
		s = new(rules(), "rennen", "1", 3) pick(s, 1, 1) pick(s, 2, 1) s:Entry(3, 1, 2000, 1) T.ok(s.wait, "auf den Gegangenen wartet keiner")
		s:Entry(1, 5, BIG, 1) T.eq(s:Result(), "s1.2", "alle auf demselben: alle gewinnen")
	end,
	---------------------------------------------------------------- Blackjack
	["Blackjack: Karten zählen, Ass ist elf oder eins"] = function(T)
		local P = rules().Points
		T.eq(P({ 1, 13 }), 21) T.eq(P({ 1, 14 }), 12) T.eq(P({ 1, 14, 9 }), 21) T.eq(P({ 1, 10, 11 }), 21) T.eq(P({ 12, 26, 2 }), 22) T.eq(P({ 52, 40 }), 21, "König und Ass") T.eq(P({ 7 }), 7)
	end,
	["Blackjack: geben, alle zugleich, dann zieht die Bank"] = function(T)
		local s = new(rules(), "black", "3", 4)
		T.eq(s.stage, "deal") T.eq(s.turn, 1) T.ok(not s:Entry(2, 5, s:Give(), 1), "nur die Bank gibt") T.ok(s:Entry(1, 5, s:Give(), 1))
		for i = 2, 4 do T.eq(#s.hand[i], 2) for _, c in ipairs(s.hand[i]) do T.ok(c >= 1 and c <= 52) end end T.eq(#s.dealer, 1) T.eq(s.hand[1], nil)
		deal(s, { [2] = { 10, 6 }, [3] = { 10, 9 }, [4] = { 1, 13 } }, { 10 })
		T.ok(not s:Entry(1, 5, s:Give(), 1), "erst die anderen") T.ok(not s:Entry(2, 1, s:Sign(3, 2), 1))
		local before = s.ev[#s.ev].snap
		T.ok(card(s, 2, 9, 1)) T.eq(s.out[2], nil) T.ok(not s.due[2], "über 21") T.eq(#s.hand[2], 3) T.ok(not card(s, 2, 3, 1))
		T.eq(before.hand and before.hand[2] and #before.hand[2] or 2, 2, "ältere Stände bleiben, wie sie waren")
		local h3 = s:Sign(1, 3) T.ok(s:Entry(3, 1, h3, 1), "halten") T.eq(s.stage, "draw") T.eq(s.turn, 1)
		s:Entry(1, 4321, s:Give(), 2)
		local e = last(s, "pay") T.ok(#e.dealer > 1) local d = s.Points(e.dealer) T.ok(d >= 17)
		T.eq(e.won[2], -2) T.eq(e.won[4], d == 21 and #e.dealer == 2 and 0 or 3) T.eq(e.won[3], (d > 21 or d < 19) and 2 or d == 19 and 0 or -2)
		T.eq(sum(s.net), 0) T.eq(s.nr, 2) T.eq(s.stage, "deal")
		T.ok(not s:Entry(3, 1, h3, 3), "Halten aus der ersten Hand zählt hier nicht")
	end,
	["Blackjack: Verdoppeln nur mit zwei Karten, genau eine dazu"] = function(T)
		local s = new(rules(), "black", "3", 3)
		deal(s, { [2] = { 5, 6 }, [3] = { 2, 3 } }, { 6 })
		T.ok(s:CanDouble(2)) T.ok(s:Entry(2, 1, s:Sign(2, 2), 1)) T.eq(s.bet[2], 2) T.ok(s.due[2], "die Karte fehlt noch") T.ok(not s:Entry(2, 1, s:Sign(1, 2), 1), "halten geht nicht mehr")
		card(s, 2, 9, 1) T.ok(not s.due[2]) T.eq(s.Points(s.hand[2]), 20)
		card(s, 3, 4, 1) T.ok(not s:CanDouble(3)) T.ok(not s:Entry(3, 1, s:Sign(2, 3), 1)) s:Entry(3, 1, s:Sign(1, 3), 1)
		s:Entry(1, 99, s:Give(), 1) local w = last(s, "pay").won[2] T.ok(w == 4 or w == 0 or w == -4)
	end,
	["Blackjack: sind alle über 21, zieht die Bank nicht mehr"] = function(T)
		local s = new(rules(), "black", "3", 2)
		deal(s, { [2] = { 10, 6 } }, { 5 }) card(s, 2, 13, 1) T.eq(s.nr, 2) T.eq(s.net[2], -2) T.eq(#last(s, "pay").dealer, 1)
	end,
	["Blackjack der Bank schlägt 21, nur Blackjack hält mit"] = function(T)
		local K = rules()
		local W = K.Won
		T.eq(W({ 10, 5, 6 }, 1, { 1, 13 }), -2) T.eq(W({ 1, 12 }, 1, { 1, 13 }), 0) T.eq(W({ 1, 12 }, 1, { 10, 5, 6 }), 3) T.eq(W({ 10, 5, 6 }, 2, { 10, 7 }), 4)
		T.eq(W({ 10, 9 }, 1, { 10, 9 }), 0) T.eq(W({ 10, 9, 5 }, 2, { 10, 6, 10 }), -4, "wer drüber ist, verliert immer") T.eq(W({ 10, 2 }, 1, { 10, 6, 10 }), 2)
	end,
	["Blackjack: wer mitten in der Hand geht, verliert den Einsatz, die Bank zahlt"] = function(T)
		local s = new(rules(), "black", "3", 4)
		s:Entry(4, 1, 2000, 1) T.eq(s.net[4], 0, "vor dem Geben kostet es nichts")
		deal(s, { [2] = { 10, 6 }, [3] = { 10, 9 } }, { 10 })
		s:Entry(2, 1, 2000, 2) T.eq(s.net[2], -2) T.eq(s.phase, "play") s:Entry(1, 1, 2000, 3) T.eq(s.phase, "over")
		T.eq(s:Result(), "n0.-2.2.0") T.eq(s.win[1], 3)
		s = new(rules(), "black", "3", 3) deal(s, { [2] = { 1, 13 }, [3] = { 5, 9 } }, { 10 }) card(s, 3, 11, 1) s:Entry(1, 1, 2000, 1) T.eq(s:Result(), "n-1.3.-2", "Blackjack zählt anderthalb, über 21 verliert")
		s = new(rules(), "black", "3", 3) s:Entry(1, 1, 2000, 1) T.eq(s:Result(), "n0.0.0")
		s = new(rules(), "black", "3", 2) deal(s, { [2] = { 10, 6 } }, { 10 }) s:Entry(2, 1, 2000, 1) T.eq(s:Result(), "n2.-2")
	end,
	["Blackjack: Grenze der Bank wird nie überschritten, Stände ergeben null"] = function(T)
		local K, broke, no = rules(), 0, 0 math.randomseed(8)
		for z = 1, 1500 do
			local n, cap = math.random(2, 7), math.random(9, 16)
			local s, t, bank = new(K, "black", "10", n, 1, { cap = cap, bank = z % n + 1 }), 1, z % n + 1
			for _ = 1, 900 do
				if s.phase == "over" then break end
				t = t + 1
				if math.random(160) == 1 then s:Entry(math.random(n), 1, 2000, t) end
				for i = 1, n do if s.due[i] and s.phase == "play" then
					if i == bank then s:Entry(i, math.random(BIG), s:Give(), t)
					elseif #s.hand[i] == 2 and math.random(3) > 1 then if not s:CanDouble(i) then no = no + 1 end s:Entry(i, 1, s:Sign(2, i), t) card(s, i, math.random(52), t)
					elseif s.Points(s.hand[i]) >= 15 then s:Entry(i, 1, s:Sign(1, i), t) else card(s, i, math.random(52), t) end
				end end
				T.eq(sum(s.net), 0) T.ok(-s.net[bank] <= cap * 2, "Bank verliert " .. -s.net[bank] / 2 .. " von " .. cap)
			end
			T.eq(s.phase, "over") if last(s, "broke") then broke = broke + 1 end
		end
		T.ok(broke > 10, "gesprengt kam vor") T.ok(no > 10, "nicht mehr gedeckt kam vor")
	end,
	["Blackjack: jede Karte hat ihre eigene Zahl im Chat, eine fehlende oder doppelte Zeile fällt auf"] = function(T)
		local s = new(rules(), "black", "10", 3) local g = s:Give()
		deal(s, { [2] = { 2, 3 }, [3] = { 5, 6 } }, { 6 }) 
		local m = s:Sheet(2) T.ok(m > 10000 and m < BIG and m % 52 == 0) T.ok(s:Entry(2, 52 + 4, m, 1)) T.eq(s.hand[2][3], 4) T.ok(not s:Entry(2, 5, m, 1), "derselbe Wurf noch einmal") T.ok(not s:Entry(2, 1, s:Sign(1, 3), 1), "Halten mit zwei Karten, wo drei liegen") T.eq(#s.hand[2], 3)
		s:Entry(3, 1, s:Sign(2, 3), 1) T.ok(not s:Entry(3, 2, m, 1), "die Karte nach dem Verdoppeln hat eine eigene Zahl") T.ok(card(s, 3, 2, 1)) s:Entry(2, 1, s:Sign(1, 2), 1)
		T.ok(s:Give() ~= g) T.ok(not s:Entry(1, 5, g, 1), "Geben zählt nicht als Ziehen") T.ok(s:Entry(1, 5, s:Give(), 1)) T.eq(s.nr, 2) T.ok(not s:Entry(1, 5, g, 1), "Zahl der ersten Hand")
	end,
	["Blackjack: wird Verdoppeln abgelehnt, kommt auch keine Karte"] = function(T)
		local s = new(rules(), "black", "3", 3, 1, { cap = 9 }) deal(s, { [2] = { 5, 6 }, [3] = { 5, 6 } }, { 6 }) s.opt.cap = 3
		local d = s:Sheet(3, true) s:Entry(2, 1, s:Sign(2, 2), 1) T.ok(not s:CanDouble(3)) s:Entry(3, 1, s:Sign(2, 3), 1) T.ok(last(s, "full")) T.ok(not s:Entry(3, 9, d, 1)) T.eq(#s.hand[3], 2) T.ok(s.due[3])
	end,
	["Rauswurf nach dem Laden zählt nur, wenn die Zeit um sein kann"] = function(T)
		local s = new(rules(), "black", "3", 4) deal(s, { [2] = { 2, 3 }, [3] = { 2, 3 }, [4] = { 2, 3 } }, { 6 })
		s:Entry(2, 2, s:Sheet(2), 100, 20) T.ok(not s:Entry(2, 1, 2003, 100, 20), "20 Sekunden geladen") T.ok(s.live[3]) T.ok(not s:Entry(2, 1, 2003, 120))
		s:Entry(2, 2, s:Sheet(2), 200, 90) T.ok(s:Entry(2, 1, 2003, 200, 90), "90 Sekunden geladen")
	end,
	["Rennen: kein Gobbo ist im Vorteil, auch wer die Kennung kennt, kann nichts vorhersagen"] = function(T)
		local K = rules()
		for id = 1, 12 do
			local win, n = { 0, 0, 0, 0, 0, 0 }, 0
			for v = 1, 50000, 5 do
				local s = K.New("rennen", "1", 2, "kennung" .. id) s:Entry(1, 1, 2, 0) pick(s, 1, 1) pick(s, 2, 2) s:Entry(1, v, 50000, 1)
				local o = last(s, "race").order win[o[1]] = win[o[1]] + 1 n = n + 1
			end
			for g = 1, 6 do T.near(win[g] / n, 1 / 6, 0.015, "Kennung " .. id .. ", Gobbo " .. g) end
		end
	end,
	["Blackjack: alle 52 Karten kommen gleich oft, auch bei der Bank"] = function(T)
		local K, hit, n = rules(), {}, 0
		for v = 1, 6000 do
			local s = K.New("black", "3", 5, "id" .. v % 31) s:Entry(1, 1, 5, 0) s:Entry(1, (v * 7919) % BIG + 1, s:Give(), 0)
			for i = 2, 5 do for _, c in ipairs(s.hand[i]) do hit[c] = (hit[c] or 0) + 1 n = n + 1 end end hit[s.dealer[1]] = (hit[s.dealer[1]] or 0) + 1 n = n + 1
		end
		for c = 1, 52 do T.ok(math.abs(hit[c] / (n / 52) - 1) < 0.15, "Karte " .. c .. ": " .. hit[c] .. " statt " .. n / 52) end
	end,
	["Blackjack: wer mit Verstand spielt, verliert auf Dauer nur wenig"] = function(T)
		local K, net, hands = rules(), 0, 0 math.randomseed(5)
		for _ = 1, 3000 do
			local s, t = new(K, "black", "10", 2), 1
			while s.phase ~= "over" do
				if s.due[1] then s:Entry(1, math.random(BIG), s:Give(), t)
				else
					local p, d = s.Points(s.hand[2]), s.Points(s.dealer)
					if #s.hand[2] == 2 and (p == 11 or p == 10 and d < 10) then s:Entry(2, 1, s:Sign(2, 2), t) card(s, 2, math.random(52), t)
					elseif p >= 17 or p >= 12 and d <= 6 then s:Entry(2, 1, s:Sign(1, 2), t) else card(s, 2, math.random(52), t) end
				end
			end
			net, hands = net + s.net[2] / 2, hands + 10
		end
		T.ok(net / hands > -0.05 and net / hands < 0.01, "je Hand " .. net / hands)
	end,
}
