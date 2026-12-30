-- Lava-Arena mit der Gruppe: verschlossene Pläne, verlorene Nachrichten, Betrug, Gehen, Gold
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local LEAVE = 2000
local function group(n)
	local w, c = L.group(n)
	for i = 1, n do c[i].ns.db.opts.goldOn = true end
	w.limit = true
	return w, c
end
local function S(c) return c.ns.round and c.ns.round.S end
local function begin(T, w, c, stake)
	L.lobby(w, c, "arena", "n", stake) w:Run(8) T.eq(#c[1].ns.round.seats, #c, "alle da") c[1].ns.RoundStart()
	for _ = 1, 80 do w:Run(0.2) local all = true for _, x in ipairs(c) do all = all and x.ns.round and x.ns.round.state == "play" end if all then return end end
	T.ok(false, "startet nicht")
end
local function start(T, n, stake) local w, c = group(n) begin(T, w, c, stake) return w, c end
-- alle, die können, planen f(i, S) oder etwas Zufälliges
local function plan(c, f, skip)
	for i, x in ipairs(c) do
		if i ~= skip and x.ns.RoundCanPlan() then
			local s, code = S(x), nil
			if f then code = f(i, s) else repeat code = math.random(0, 9) * 10 + math.random(0, 9) until s:Legal(i, code) end
			if code then x.ns.RoundPlan(code) end
		end
	end
end
local function stamp(s) local t = { s.nr, s.luck } for i = 1, s.n do t[#t + 1] = (s.pos[i] or "-") .. ":" .. s.score[i] end for f = 1, s.wide * s.wide do t[#t + 1] = s.floor[f] and (s.crack[f] and 2 or 1) or 0 end return table.concat(t, ",") end
local function same(T, c, text) local a for i, x in ipairs(c) do local s = S(x) if s then a = a or stamp(s) T.eq(stamp(s), a, (text or "gleicher Stand") .. " " .. i) end end end
-- vier in die Mitte, sonst fällt vorher jemand mit den Platten
local function mid(c) for _, x in ipairs(c) do local s = S(x) for i, p in ipairs({ { 2, 2 }, { 4, 4 }, { 2, 4 }, { 4, 2 } }) do if s.pos[i] then s.pos[i] = p[2] * s.wide + p[1] + 1 end end s.text = nil s:Stamp() end end
local function until_(T, w, fn, sec, text) for _ = 1, (sec or 60) * 5 do if fn() then return end w:Run(0.2) end T.ok(false, "wartet vergeblich: " .. (text or "")) end
local function turn(T, w, c, nr, sec) until_(T, w, function() for _, x in ipairs(c) do local s = S(x) if s and s.phase == "play" and s.nr < nr then return false end end return true end, sec, "Zug " .. nr) end
local function finish(T, w, c, sec, skip) until_(T, w, function() plan(c, nil, skip) for i, x in ipairs(c) do if i ~= skip and x.ns.round and x.ns.round.state ~= "over" then return false end end return true end, sec or 400, "Ende") end
local function booked(T, c, stake)
	local sum = 0
	for i, a in ipairs(c) do for j, b in ipairs(c) do if i ~= j then
		local v = L.stand(a, b.name) sum = sum + v
		T.ok(math.abs(v + L.stand(b, a.name)) < 0.001, a.name .. " und " .. b.name .. " sind sich einig")
	end end end
	return sum
end
return {
	["Arenafunk: Ein Zug zu viert, alle rechnen dasselbe, und das Ergebnis stimmt überein"] = function(T)
		local w, c = start(T, 4) same(T, c)
		plan(c) turn(T, w, c, 2) same(T, c)
		finish(T, w, c)
		local a = S(c[1]):Result() for i = 2, 4 do T.eq(S(c[i]):Result(), a) end
	end,
	["Arenafunk: Zu zweit geht es auch, um Gold stehen die Deckel gleich"] = function(T)
		local w, c = start(T, 2, 10) finish(T, w, c) w:Run(40)
		booked(T, c)
		local s = S(c[1]) if #s.win == 1 then T.ok(math.abs(L.stand(c[s.win[1]], c[3 - s.win[1]].name) - 10) < 0.001, "der Einsatz") end
	end,
	["Arenafunk: Bevor alle fertig sind, verrät nichts den Plan"] = function(T)
		local w, c = start(T, 3) local sent = {}
		local tell = c[1].ns.TellGroup c[1].ns.TellGroup = function(...) sent[#sent + 1] = table.concat({ ... }, ":") return tell(...) end
		local n = #w.rolls c[1].ns.RoundPlan(27) w:Run(6)
		T.eq(#sent, 0, "keine Nachricht vor dem Aufdecken")
		for k = n + 1, #w.rolls do T.ok(w.rolls[k].hi >= 100000, "nur das Siegel") end
		T.ok(not c[1].ns.RoundCanPlan(), "danach steht der Plan fest") T.ok(not c[1].ns.RoundPlan(11))
		T.ok(c[2].ns.RoundCanPlan())
	end,
	["Arenafunk: Wer die Zeit verstreichen lässt, bleibt stehen, und es geht weiter"] = function(T)
		local w, c = start(T, 3) local pos = S(c[1]).pos[2] S(c[1]).crack = S(c[1]).crack
		plan(c, function() return 0 end, 2) turn(T, w, c, 2, 40) same(T, c)
		T.eq(S(c[1]).idle[2], 1) T.eq(S(c[1]).idle[1], 0) T.ok(S(c[1]).pos[2] == pos or not S(c[1]).live[2])
	end,
	["Arenafunk: Ist einer ganz weg, machen die anderen für ihn weiter"] = function(T)
		local w, c = start(T, 4) w.hold.Dora = w.now + 1e6
		local l = { c[1], c[2], c[3] }
		plan(l, function() return 0 end) turn(T, w, l, 2, 60) same(T, l)
		plan(l, function() return 0 end) turn(T, w, l, 3, 60)
		if S(c[1]).live[4] then T.eq(c[1].ns.RoundIdle(4), 0) T.ok(c[1].ns.RoundKick(4)) w:Run(2) for i = 1, 3 do T.ok(not S(c[i]).live[4], "raus bei " .. i) end end
	end,
	["Arenafunk: Sind die Letzten auf dem Feld beide weg, bringen die Ausgeschiedenen die Runde zu Ende"] = function(T)
		local w, c = start(T, 4, 10)
		for _, x in ipairs(c) do local s = S(x) for i = 1, 2 do s.live[i], s.out[i], s.pos[i], s.due[i] = false, "lava", nil, nil end s.text = nil s:Stamp() end
		c[3]:Reload() c[4]:Reload()
		until_(T, w, function() return c[1].ns.round.state == "over" and c[2].ns.round.state == "over" end, 240, "zu Ende") same(T, { c[1], c[2] })
	end,
	["Arenafunk: Ein Zug braucht keine einzige Addon-Nachricht, alles steht im Chat"] = function(T)
		for _, n in ipairs({ 2, 8 }) do
			local w, c = start(T, n) w:Run(10) local k = #w.sent
			for _, x in ipairs(c) do x.ns.OnGroup = function() end end
			plan(c, function() return 0 end) turn(T, w, c, 2, 5) same(T, c)
			for q = k + 1, #w.sent do T.ok(not w.sent[q].text:find("^Q"), w.sent[q].text) end
		end
	end,
	["Arenafunk: Wer einen anderen Plan aufdeckt, als er verschlossen hat, steht still und kann beim zweiten Mal raus"] = function(T)
		for _, n in ipairs({ 2, 4 }) do
			local w, c = start(T, n, 10) mid(c)
			for k = 1, 2 do
				plan(c, function() return 0 end) local v = c[2].ns.round.vow v.parts[3] = v.parts[3] % 70000 + 5000
				turn(T, w, c, k + 1, 40) if k == 1 then mid(c) end local s = S(c[1]) T.eq(s.idle[2], k, "steht still") T.eq(s.ev[#s.ev].plan[2], 0) same(T, c)
				T.ok(c[1].ns.round and s.live[1])
			end
			T.ok(c[1].ns.RoundKick(2)) w:Run(2) for i = 1, n do if i ~= 2 then T.eq(S(c[i]).live[2], false) T.ok(S(c[i]).live[i]) end end
			if n == 2 then w:Run(40) T.near(L.stand(c[1], "Bert"), 10, 0.001) end
		end
	end,
	["Arenafunk: Wer nur halb aufdeckt und dazu wild würfelt, schadet nur sich selbst"] = function(T)
		for _, n in ipairs({ 2, 5 }) do
			local w, c = start(T, n, 10) mid(c) if n == 5 then for _, x in ipairs(c) do local s = S(x) s.pos[5] = 3 * s.wide + 4 s.text = nil s:Stamp() end end
			local cheat = c[n] local roll = cheat.env.RandomRoll
			cheat.env.RandomRoll = function(a, b) if b > 500000 then local q = (b - 500001) % 240000 if q >= 160000 then return end end return roll(a, b) end
			plan(c, function() return 0 end)
			for k = 1, 400 do w:Run(0.2) local s = S(c[1]) if s.nr > 1 then break end if k % 5 == 0 then
				for _, x in ipairs({ 100001, 300001, 500001, 740001, 999999, 1000000 }) do roll(1, x) end
				for i = 1, n - 1 do roll(1, S(cheat):SkipSign(i)) roll(1, LEAVE + i) end
			end end
			T.eq(S(c[1]).nr, 2, "es geht weiter") T.eq(S(c[1]).idle[n], 1) for i = 1, n - 1 do T.ok(c[i].ns.round, "dabei " .. i) T.ok(S(c[i]).live[i]) T.eq(S(c[1]).idle[i], 0) end
			local l = {} for i = 1, n - 1 do l[i] = c[i] end same(T, l)
		end
	end,
	["Arenafunk: Allein kann keiner einen anderen überspringen, auch nicht bei einem, der gerade lädt"] = function(T)
		local w, c = start(T, 5) w.hold.Cora = w.now + 12 w:Run(6)
		plan({ c[1], c[2], [4] = nil }, function() return 0 end, 2)
		for _ = 1, 3 do c[5].env.RandomRoll(1, S(c[5]):SkipSign(2)) w:Run(0.5) end w:Run(5) for i = 1, 5 do T.ok(S(c[i]).due[2], "Bert ist noch dran bei " .. i) end
		plan(c, function() return 0 end) turn(T, w, c, 2, 20) same(T, c)
	end,
	["Arenafunk: Eine einzelne Stimme zählt auch nach einem langen Ladebildschirm nicht"] = function(T)
		local w, c = start(T, 5) plan(c, function() return 0 end, 2) w:Run(12)
		w.hold.Cora = w.now + 30 w:Run(6) c[1].env.RandomRoll(1, S(c[1]):SkipSign(2)) w:Run(1) c[2].ns.RoundPlan(0) w:Run(24)
		T.ok(c[3].ns.round, "Cora ist noch dabei") same(T, c)
	end,
	["Arenafunk: Ist nur noch einer da, geht es nach langem Warten mit seiner Stimme weiter"] = function(T)
		local w, c = start(T, 4) w.hold.Bert, w.hold.Cora, w.hold.Dora = w.now + 1e6, w.now + 1e6, w.now + 1e6
		plan({ c[1] }, function() return 0 end) until_(T, w, function() return S(c[1]).nr == 2 end, 60, "Zug 2") T.eq(S(c[1]).idle[2], 1)
	end,
	["Arenafunk: Lädt zu zweit einer beim Zugwechsel, sind sich danach beide einig"] = function(T)
		for _, load_ in ipairs({ 6, 12, 19, 25 }) do for _, rest in ipairs({ 2, 0.3 }) do
			local w, c = start(T, 2, 10) mid(c) plan(c, function() return 0 end) until_(T, w, function() return S(c[1]).stage == "open" or S(c[1]).nr == 2 end, 10)
			w.hold.Anna = w.now + load_
			for _ = 1, 900 do w:Run(0.1)
				if c[2].ns.round and c[2].ns.RoundCanPlan() and w.now - S(c[2]).t > 8 then c[2].ns.RoundPlan(0) end
				if not w.hold.Anna and c[1].ns.round and c[1].ns.RoundCanPlan() and S(c[1]):PlanLeft(w.now) <= rest then c[1].ns.RoundPlan(0) end
			end
			w:Run(3) same(T, c, "Laden " .. load_) T.eq(S(c[1]).nr, S(c[2]).nr) T.ok(S(c[1]).nr > 2)
			w:Run(200) local v = L.stand(c[1], "Bert") + L.stand(c[2], "Anna") T.near(v, 0, 0.001)
		end end
	end,
	["Arenafunk: Einer schweigt, einer lädt, einer stimmt allein ab: Danach sind sich beide einig"] = function(T)
		for _, load_ in ipairs({ 9, 12, 16, 22, 30, 45 }) do for _, how in ipairs({ "neu", "still", "lava" }) do
			local w, c = start(T, 3, 10) for _, x in ipairs(c) do local s = S(x) for i, p in ipairs({ { 2, 2 }, { 4, 4 }, { 2, 4 } }) do s.pos[i] = p[2] * s.wide + p[1] + 1 end if how == "lava" then s.live[2], s.out[2], s.pos[2], s.due[2] = false, "lava", nil, nil end s.text = nil s:Stamp() end
			plan(c, function() return 0 end) until_(T, w, function() return S(c[2]).stage == "open" or S(c[2]).nr == 2 end, 10)
			w.hold.Anna = w.now + load_ if how == "neu" then w:Run(1) c[3]:Reload() end
			for _ = 1, 1500 do w:Run(0.1)
				for i = 1, how == "still" and S(c[2]) and S(c[2]).nr > 2 and 3 or 2 do local s = S(c[i]) if s and not (i == 1 and w.hold.Anna) and c[i].ns.RoundCanPlan() and w.now - s.t > 3 then c[i].ns.RoundPlan(0) end end
				if S(c[2]) and S(c[2]).nr > 4 then break end
			end
			w:Run(4) T.ok(c[1].ns.round and c[2].ns.round, how .. " " .. load_ .. ": beide noch da") same(T, { c[1], c[2] }, how .. " " .. load_)
		end end
	end,
	["Arenafunk: Wer beim Laden verpasst, dass einer die Gruppe verlässt, rechnet trotzdem wie die anderen"] = function(T)
		local w, c = start(T, 4) mid(c) local s = S(c[1])
		c[1].ns.Roll.Together = function(name) return name ~= c[4].name end
		T.ok(not s.away[4]) c[2].env.RandomRoll(1, LEAVE + 4) w:Run(1) T.ok(not s.live[4], "Dora ist raus")
	end,
	["Arenafunk: Geht einer spät im Planen, haben die anderen trotzdem Zeit zum Aufdecken"] = function(T)
		local w, c = start(T, 3) plan(c, function() return 0 end, 3) w:Run(16) local open = c[2].env.RandomRoll
		c[2].env.RandomRoll = function(a, b) if b > 500000 then return end return open(a, b) end
		c[3].ns.RoundLeave() w:Run(1) T.eq(S(c[1]).stage, "open") c[1].env.RandomRoll(1, S(c[1]):SkipSign(2)) w:Run(1)
		T.eq(S(c[1]).stage, "open", "zu früh übersprungen") T.ok(S(c[1]).due[2])
	end,
	["Arenafunk: Im Schlachtzug zählt nur, was alle hören"] = function(T)
		local w, c = start(T, 8) local got = 0 c[1].ns.OnGroup = function() got = got + 1 end
		local text = "QX:" .. c[1].ns.round.id .. ":x"
		for _, chan in ipairs({ "PARTY", "RAID" }) do w.mail[#w.mail + 1] = { at = w.now + 0.1, to = "Anna", ev = { "CHAT_MSG_ADDON", "GPHN4", text, chan, "Bert" } } end
		w:Run(1) T.eq(got, 1)
	end,
	["Arenafunk: Zwei Stimmen reichen, und sie gelten bei allen gleich"] = function(T)
		local w, c = start(T, 5) plan(c, function() return 0 end, 2) w:Run(1)
		for _, k in ipairs({ 4, 5 }) do c[k].env.RandomRoll(1, S(c[k]):SkipSign(2)) end w:Run(3) turn(T, w, c, 2, 5) same(T, c)
	end,
	["Arenafunk: Weicht mein Stand ab, bin ich raus, und niemand bucht etwas Falsches"] = function(T)
		local w, c = start(T, 4, 10) S(c[3]).score[1] = 5 S(c[3]).text = nil S(c[3]):Stamp()
		plan(c, function() return 0 end) w:Run(30)
		T.ok(not c[3].ns.round, "Cora hört auf") T.ok(S(c[1]).phase == "over" or not S(c[1]).live[3], "die anderen sehen sie als raus")
		finish(T, w, { c[1], c[2], [4] = nil }, 400) 
	end,
	["Arenafunk: Einer geht mitten im Zug, vor und nach dem Verschließen"] = function(T)
		for _, when in ipairs({ 0, 0.05, 0.3, 0.6, 1.2 }) do
			local w, c = start(T, 4, 10)
			plan(c, function() return 0 end) w:Run(when) c[4].ns.RoundLeave()
			local l = { c[1], c[2], c[3] }
			w:Run(5) same(T, l, "nach dem Gehen " .. when)
			finish(T, w, l) w:Run(60)
			booked(T, c) T.ok(L.stand(c[4], c[1].name) + L.stand(c[4], c[2].name) + L.stand(c[4], c[3].name) < 0, "wer geht, verliert")
		end
	end,
	["Arenafunk: Ladebildschirm mitten im Zug"] = function(T)
		local w, c = start(T, 4) plan(c) w:Run(0.2) w.hold.Cora = w.now + 15
		turn(T, w, c, 2, 60) w:Run(16) same(T, c) finish(T, w, c)
		local a = S(c[1]):Result() T.eq(S(c[3]):Result(), a)
	end,
	["Arenafunk: Zu fünft mehrere Runden um Gold"] = function(T)
		local w, c = group(5)
		for k = 1, 3 do
			begin(T, w, c, 10) finish(T, w, c)
			local a = S(c[1]):Result() for i = 2, 5 do T.eq(S(c[i]):Result(), a) end
			for i = 1, 5 do c[i].ns.RoundClose() end w:Run(30)
		end
		booked(T, c)
	end,
	["Arenafunk: Die Zeilen der Arena stören den Chat nicht"] = function(T)
		local w, c = start(T, 2) local s = S(c[1])
		for _, max in ipairs({ s:SealSign(1), s:SealSign(200001), s:OpenSign(1, 1), s:OpenSign(3, 79999), s:SkipSign(2) }) do T.ok(c[1].ns.RoundHides(("Bert würfelt. Ergebnis: 1 (1-%d)"):format(max)), max) end
		T.ok(not c[1].ns.RoundHides("Bert würfelt. Ergebnis: 1 (1-100)"))
	end,
	["Arenafunk: Zu zwanzigst um Gold bis zum Ende"] = function(T)
		local w, c = start(T, 20, 10) finish(T, w, c, 600)
		local a = S(c[1]):Result() for i = 2, 20 do T.eq(S(c[i]):Result(), a, "Platz " .. i) end
		w:Run(60) booked(T, c)
	end,
}
