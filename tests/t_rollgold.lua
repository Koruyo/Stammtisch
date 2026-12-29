-- /roll um Gold: Schlupflöcher, die die Nachprüfung gefunden hat. Es entscheidet, was der Server gewürfelt hat, nicht was jemand meldet.
local W, Client = ...
local G = 10000
local function two()
	local w = W.New()
	local a, b = Client.New(w, "Anna", {}), Client.New(w, "Bert", {})
	a.group, b.group = { "Bert" }, { "Anna" }
	w:Run(30) a.ns.db.opts.srvRoll = true
	return w, a, b
end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return (e and e.b or 0) / G end
local function void(c, name) local e = c.ns.Deckel.Get(name) return e and e.void or 0 end
local function accept(w, a, b, game, mode, stake) a.ns.Invite(game, "Bert", mode, (stake or 50) * 100) w:Run(2) b.ns.Accept((next(b.ns.incoming)), true) end
local function start(w, a, b, ...) accept(w, a, b, ...) w:Run(4) local g = ... return a.ns.matches[g], b.ns.matches[g] end
-- x ist, wer anfängt
local function order(a, b, ma, mb) if ma.turn == 1 then return a, b, ma, mb end return b, a, mb, ma end
-- so lange neu anfangen, bis ok(…) eine passende Lage meldet
local seed = 0
local function find(T, ok) for _ = 1, 200 do seed = seed + 37 math.randomseed(seed) local r = { ok() } if r[1] then return unpack(r) end end T.ok(false, "keine passende Lage gefunden") end
-- Todeswurf mit mindestens einem Wurf, beide spielen noch
local function mid(T) return find(T, function()
	local w, a, b = two()
	local ma, mb = start(w, a, b, "tod", "1000")
	local x = order(a, b, ma, mb)
	x.ns.Play("tod", "w") w:Run(5)
	if ma.moves == 1 and mb.moves == 1 and ma.state == "play" and mb.state == "play" then return w, a, b, ma, mb end
end) end
-- Hoher Wurf: x hat geworfen, y ist dran. lose: y verliert mit dem nächsten Wurf sicher (geprüft wird danach)
local function second(T, min) return find(T, function()
	local w, a, b = two()
	local x, y, mx, my = order(a, b, start(w, a, b, "hoch", "1"))
	x.ns.Play("hoch", "w") w:Run(4)
	if mx.moves == 1 and mx.plan.steps[1].v[1] >= min then return w, x, y, mx, my end
end) end
local function same(T, x, y, v, s) T.eq(stand(x, y.name), v, s) T.eq(stand(y, x.name), -v, s) end

return {
	["Vorher gewürfelt zählt nie: der Einladende hält den Start zurück"] = function(T)
		local w, a, b, ma = find(T, function()
			local w, a, b = two()
			local tell, held = a.ns.Tell
			a.ns.Tell = function(to, cmd, ...) if cmd == "GS" then held = { to, cmd, ... } return end return tell(to, cmd, ...) end
			accept(w, a, b, "muenze", "1") w:Run(1)
			local ma = a.ns.matches.muenze
			if ma.beg ~= 1 then return end
			a.env.RandomRoll(1, 2) w:Run(0.3)
			if w.rolls[1].v ~= 1 then return end
			tell(unpack(held)) w:Run(8)
			return w, a, b, ma
		end)
		local mb = b.ns.matches.muenze
		T.eq(mb.moves, 0, "der alte Wurf zählt nicht") same(T, a, b, 0)
		a.ns.Play("muenze", "w") w:Run(6)
		T.eq(#w.rolls, 2) T.eq(ma.state, "over") T.eq(mb.state, "over")
		same(T, a, b, w.rolls[2].v == 1 and 50 or -50)
	end,
	["Freigabe zurückhalten hilft nicht: gezählt wird erst ab der Zeile im Chat"] = function(T)
		local lost = 0
		for i = 1, 40 do
			math.randomseed(i * 53)
			local w, a, b = two()
			local tell, held, roll, wait = b.ns.Tell, nil, b.env.RandomRoll, nil
			-- Bert ist verändert: Er wartet Annas getippten Wurf ab und gibt erst frei, wenn der schlecht ist
			b.ns.Tell = function(to, cmd, id, k, ...) if cmd == "R" and tostring(k) == "2" then held = { to, cmd, id, k } return end return tell(to, cmd, id, k, ...) end
			b.env.RandomRoll = function(lo, hi) if hi == 1 then wait = true return end roll(lo, hi) end
			accept(w, a, b, "muenze", "1") w:Run(1)
			local ma = a.ns.matches.muenze
			if ma.beg == 1 then
				a.env.RandomRoll(1, 2) w:Run(0.5)
				if w.rolls[1].v == 2 then
					if held then tell(unpack(held)) end if wait then roll(1, 1) end w:Run(6)
					if stand(a, "Bert") ~= 0 then lost = lost + 1 end
				end
			end
		end
		T.eq(lost, 0, "Annas früher Wurf zählt nie")
	end,
	["Gehen, während der andere gerade wirft: beide buchen dasselbe"] = function(T)
		for _, gap in ipairs({ 0, 0.05, 0.1, 0.15, 0.2, 0.3 }) do for _, lock in ipairs({ false, true }) do
			local w, x, y = second(T, 5)
			w:Run(185) w.lock = lock y.env.RandomRoll(1, 6) if gap > 0 then w:Run(gap) end x.ns.LeaveIdle("hoch") w:Run(30) w.lock = false w:Run(40)
			T.eq(stand(x, y.name), -stand(y, x.name), gap .. tostring(lock))
			w, x, y = second(T, 5)
			w:Run(185) w.lock = lock x.ns.LeaveIdle("hoch") if gap > 0 then w:Run(gap) end y.env.RandomRoll(1, 6) w:Run(30) w.lock = false w:Run(40)
			T.eq(stand(x, y.name), -stand(y, x.name), "danach " .. gap .. tostring(lock))
		end end
	end,
	["Nur die Instanzgruppe verlassen ist kein Aufgeben"] = function(T)
		local w, _, b = mid(T)
		b.env.C_PartyInfo.LeaveParty(2) w:Run(3) T.eq(b.ns.matches.tod.state, "play")
	end,
	["Wer sich neu eingeloggt hat, kann die Niederlage nicht zurücknehmen"] = function(T)
		local w, x, y, mx = second(T, 5)
		w.drop[y.name] = true x.ns.Offline(y.name) w:Run(62) T.eq(stand(x, y.name), 50)
		w.drop[y.name] = nil y:Reload() w:Run(20) y.ns.Tell(x.name, "G", mx.id, "away") w:Run(5)
		T.eq(stand(x, y.name), 50)
	end,
	["Ein Wurf im Moment der Zusage blockiert nichts und zählt nicht"] = function(T)
		for _, who in ipairs({ "Anna", "Bert" }) do for _, late in ipairs({ 0, 0.1, 0.2, 0.3 }) do
			local seen = 0
			for i = 1, 6 do
				math.randomseed(i * 43)
				local w, a, b = two()
				accept(w, a, b, "tod", "100") if late > 0 then w:Run(late) end
				(who == "Anna" and a or b).env.RandomRoll(1, 100) w:Run(5)
				local ma, mb = a.ns.matches.tod, b.ns.matches.tod
				for _ = 1, 400 do if ma.state == "over" and mb.state == "over" then break end a.ns.Play("tod", "w") b.ns.Play("tod", "w") w:Run(0.5) end
				T.eq(ma.state, "over", who .. late) T.eq(mb.state, "over", who .. late) T.ok(ma.result, who .. late .. " " .. tostring(ma.reason))
				T.eq(ma.result, -mb.result) same(T, a, b, ma.result * 50, who .. late)
				seen = seen + 1
			end
			T.eq(seen, 6)
		end end
	end,
	["Nicht mehr werfen hilft nicht: nach drei Minuten verliert, wer dran war"] = function(T)
		local w, x, y, mx, my = second(T, 5)
		w:Run(170) T.ok(not x.ns.CanLeave(mx)) w:Run(15) T.ok(x.ns.CanLeave(mx))
		x.ns.LeaveIdle("hoch") w:Run(5)
		T.eq(mx.result, 1) T.eq(my.result, -1) same(T, x, y, 50)
	end,
	["Wer gar nicht dran ist, verliert nicht durch eine falsche Meldung"] = function(T)
		local w, x, y, mx, my = second(T, 1)
		y.env.RandomRoll(1, 2001) w:Run(3) T.eq(mx.state, "play", "er ist selbst dran")
		y.ns.Tell(x.name, "G", mx.id, "idle") w:Run(3)
		T.eq(mx.result, 1, "wer so geht, verliert selbst") T.eq(stand(x, y.name), 50)
	end,
	["Eine Niederlage lässt sich nicht leugnen"] = function(T)
		for _, how in ipairs({ "falscheSumme", "F0", "G", "Gfar", "away", "nichts" }) do
			local w, x, y, mx = find(T, function()
				local w, x, y, mx = second(T, 5)
				local tell = y.ns.Tell
				y.ns.Tell = function(to, cmd, id, ...)
					if cmd ~= "M" then return tell(to, cmd, id, ...) end
					if how == "falscheSumme" then tell(to, "M", id, 2, "w", "6") elseif how == "F0" then tell(to, "F", id, 0)
					elseif how == "G" then tell(to, "G", id) elseif how == "Gfar" then tell(to, "G", id, "far") elseif how == "away" then tell(to, "G", id, "away") end
				end
				y.ns.Play("hoch", "w") w:Run(10)
				if w.rolls[2].v < w.rolls[1].v then return w, x, y, mx end
			end)
			T.eq(mx.state, "over", how) T.eq(mx.result, 1, how) T.eq(stand(x, y.name), 50, how)
		end
	end,
	["Nach dem ersten Wurf abhauen verliert, auch mit falscher Begründung"] = function(T)
		for _, how in ipairs({ { "F", 0 }, { "G" }, { "G", "far" }, { "G", "roll" } }) do
			local w, a, b, ma = mid(T)
			b.ns.Tell("Anna", how[1], ma.id, how[2]) w:Run(3)
			T.eq(ma.result, 1, how[1] .. tostring(how[2])) T.eq(stand(a, "Bert"), 50)
		end
	end,
	["Getippt, gesehen, aufgegeben: der Wurf gilt trotzdem"] = function(T)
		for i = 1, 12 do
			math.randomseed(i * 19)
			local w, a, b = two()
			accept(w, a, b, "muenze", "1")
			for _ = 1, 40 do w:Run(0.05) if a.ns.matches.muenze and not a.ns.matches.muenze.sync then break end end
			local ma = a.ns.matches.muenze
			if ma.turn == 1 then
				a.env.RandomRoll(1, 2) w:Run(0.5) a.ns.Forfeit("muenze") w:Run(30)
				same(T, a, b, w.rolls[1].v == 1 and 50 or -50) T.eq(void(a, "Bert"), 0)
			end
		end
	end,
	["Neu laden, bevor der Wurf ausgerollt ist, ändert nichts"] = function(T)
		local w, x, y = second(T, 5)
		y.env.RandomRoll(1, 6) w:Run(0.3)
		local mine, his = w.rolls[2].v, w.rolls[1].v
		y:Reload() w:Run(40)
		if mine ~= his then same(T, x, y, his > mine and 50 or -50) else same(T, x, y, 50, "Gleichstand, dann weg") end
	end,
	["Nur kurz getrennt, ohne neu zu laden: beide buchen dasselbe"] = function(T)
		local w, x, y, mx, my = second(T, 1)
		w.drop[y.name] = true x.ns.Offline(y.name) w:Run(62) T.eq(mx.result, 1)
		w.drop[y.name] = nil w:Run(30)
		T.eq(my.state, "over") T.eq(mx.result, nil) same(T, x, y, 0)
	end,
	["Ausgeloggt: verloren, wenn er dran war. Bin ich dran, werfe ich weiter"] = function(T)
		local w, x, y, mx = second(T, 5)
		w.drop[y.name] = true x.ns.Offline(y.name) w:Run(62) T.eq(mx.result, 1) T.eq(stand(x, y.name), 50)
		w, x, y, mx = second(T, 5)
		w.drop[x.name] = true y.ns.Offline(x.name) w:Run(75) T.eq(y.ns.matches.hoch.state, "play") T.eq(stand(y, x.name), 0)
	end,
	["Beide getrennt: keiner hat gewonnen"] = function(T)
		local w, a, b = mid(T)
		w.drop.Bert, w.drop.Anna = true, true a.ns.Offline("Bert") b.ns.Offline("Anna") w:Run(62)
		w.drop.Bert, w.drop.Anna = nil, nil w:Run(60)
		same(T, a, b, 0)
	end,
	["Bosskampf: wer noch in der Gruppe online ist, verliert nicht"] = function(T)
		local w, a, _, ma = mid(T)
		a.ns.Offline("Bert") w:Run(70)
		T.eq(ma.state, "play") T.eq(stand(a, "Bert"), 0)
	end,
	["Um Gold nur in derselben Gruppe"] = function(T)
		local w, a, b = two()
		a.group, b.group = nil, nil
		a.ns.Invite("tod", "Bert", "100", 5000) T.eq(a.ns.pending.tod, nil)
		a.ns.Invite("tod", "Bert", "100") T.ok(a.ns.pending.tod, "ohne Gold reicht die Nähe") a.ns.CancelInvite("tod") w:Run(3)
		a.group = { "Bert" } a.ns.Invite("hoch", "Bert", "1", 5000) w:Run(2)
		T.ok(not b.ns.Accept((next(b.ns.incoming)), true)) b.group = { "Anna" } T.ok(b.ns.Accept((next(b.ns.incoming)), true))
	end,
	["Die Gruppe verlassen oder ihn rauswerfen ist aufgeben"] = function(T)
		local w, a, b, ma, mb = mid(T)
		b.env.C_PartyInfo.LeaveParty() w:Run(3)
		T.eq(mb.result, -1) T.eq(ma.result, 1) same(T, a, b, 50)
		w, a, b = mid(T)
		b.env.UninviteUnit("Cora") w:Run(1) T.eq(b.ns.matches.tod.state, "play")
		b.env.UninviteUnit("Anna") w:Run(3) same(T, a, b, 50)
	end,
	["Gildenwechsel mitten in der Partie: beide spielen zu Ende"] = function(T)
		local w, a, b, ma, mb = mid(T)
		b.ns.Fire("LEFTGUILD", "Anna") w:Run(2) T.eq(mb.state, "play")
		for _ = 1, 400 do if ma.state == "over" and mb.state == "over" then break end a.ns.Play("tod", "w") b.ns.Play("tod", "w") w:Run(0.5) end
		T.eq(ma.result, -mb.result) same(T, a, b, ma.result * 50)
	end,
	["Schere Stein Papier: offline nach der Entscheidung ist trotzdem gewonnen"] = function(T)
		local w, a, b = two()
		accept(w, a, b, "ssp", "2") w:Run(3)
		local ma = a.ns.matches.ssp
		b.ns.Pick("s") a.ns.Pick("r") w:Run(6) T.eq(ma.score[1], 1)
		b.ns.Pick("s") a.ns.Pick("r") for _ = 1, 60 do w:Run(0.05) if ma.phase == "reveal" then break end end
		a.ns.Offline("Bert") w:Run(5)
		T.eq(ma.result, 1) T.eq(void(a, "Bert"), 0) T.eq(stand(a, "Bert"), 50)
	end,
	["Häkchen aus und wieder an, beides verspätet: die Zahlung bleibt"] = function(T)
		local w, a, b = two()
		local function trade() a.npc, a.give, a.get = { "Bert" }, 0, 50 * G a:Event("TRADE_SHOW") w:Run(2) a:Event("TRADE_ACCEPT_UPDATE", 0, 1) a:Event("UI_INFO_MESSAGE", 1, "Handel abgeschlossen.") a:Event("TRADE_CLOSED") w:Run(5) end
		a.ns.Deckel.Game("Bert", "p1", "ttt", 100 * G) b.ns.Deckel.Game("Anna", "p1", "ttt", -100 * G) w:Run(25)
		local t0 = a.ns.Now() w:Run(20)
		local t1 = a.ns.Now() + 1
		-- ein altes „0" aus einem abgebrochenen Handel ändert am laufenden nichts
		a.npc, a.give, a.get = { "Bert" }, 0, 0 a:Event("TRADE_SHOW") a.ns.Trade.OnCount("Bert", "0", tostring(t0)) T.eq(a.ns.Trade.now.counts, true) a:Event("TRADE_CLOSED") w:Run(1)
		trade()
		T.eq(stand(a, "Bert"), 50)
		a.ns.Trade.OnCount("Bert", "0", tostring(t0)) T.eq(stand(a, "Bert"), 50, "das war ein früherer Handel")
		a.ns.Trade.OnCount("Bert", "0", tostring(t1)) T.eq(stand(a, "Bert"), 100)
		a.ns.Trade.OnCount("Bert", "1", tostring(t1)) T.eq(stand(a, "Bert"), 50)
		a.ns.Trade.OnCount("Bert", "1", tostring(t1)) T.eq(stand(a, "Bert"), 50, "nur einmal")
	end,
	["Der Vergleich fragt nicht endlos"] = function(T)
		local w, a, b = two()
		local n, tell = 0, a.ns.Tell
		a.ns.Tell = function(to, cmd, ...) if cmd == "TQ" then n = n + 1 end return tell(to, cmd, ...) end
		b.ns.Mine().block.Anna = true
		a.ns.Deckel.Game("Bert", "p1", "ttt", 50 * G) w:Run(1500)
		T.ok(n >= 2 and n <= 3, n .. " Fragen")
	end,
}
