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
		T.eq(#sent, 1) T.ok(sent[1]:find("^QV:")) T.ok(not sent[1]:find(c[1].ns.round.vow.key, 1, true), "Schlüssel bleibt geheim")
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
	["Arenafunk: Verlorene Nachrichten holt sich jeder nach, auch wenn ihr Absender schon weg ist"] = function(T)
		for _, cmd in ipairs({ "QV", "QK" }) do
			local w, c = start(T, 4) local on, lost = c[3].ns.OnGroup, 0
			c[3].ns.OnGroup = function(from, t) if t[1] == cmd and from:find("^Bert") and lost < 2 then lost = lost + 1 return end return on(from, t) end
			plan(c) turn(T, w, c, 2, 40) T.ok(lost > 0, "ging verloren") same(T, c, cmd)
			c[3].ns.OnGroup = function(from, t) if t[1] == cmd and from:find("^Bert") then return end return on(from, t) end
			plan(c) turn(T, w, c, 3, 40) same(T, c, cmd .. " von einem anderen")
		end
	end,
	["Arenafunk: Wer schon fertig ist, hilft den anderen weiter, auch mit geschlossenem Ergebnis"] = function(T)
		local w, c = start(T, 2, 10) local s = S(c[1])
		-- Bert steht am Rand, Anna schubst ihn hinunter. Annas Schlüssel geht bei ihm verloren, sie macht das Ergebnis gleich zu
		for _, x in ipairs(c) do local q = S(x) local me = 1 q.pos[1], q.pos[2] = 3 * q.wide + 5, 3 * q.wide + 6 q.text = nil q:Stamp() end
		local on, lost = c[2].ns.OnGroup, 0
		c[2].ns.OnGroup = function(from, t) if t[1] == "QK" and from:find("^Anna") and lost < 1 then lost = lost + 1 return end return on(from, t) end
		c[1].ns.RoundPlan(60) c[2].ns.RoundPlan(0) until_(T, w, function() return c[1].ns.round.state == "over" end, 20) c[1].ns.RoundClose()
		w:Run(15) T.eq(lost, 1) T.eq(S(c[2]):Result(), "s1") w:Run(40) booked(T, c) T.ok(math.abs(L.stand(c[1], "Bert") - 10) < 0.001)
	end,
	["Arenafunk: Deckt einer auf und ist dann weg, ohne dass sein Nachweis ankam, hängt keiner"] = function(T)
		for _, n in ipairs({ 2, 4 }) do
			local w, c = start(T, n, 10)
			for i = 2, n do local on = c[i].ns.OnGroup c[i].ns.OnGroup = function(from, t) if t[1]:find("^Q[VKY]") and from:find("^Anna") then return end return on(from, t) end end
			plan(c, function() return 0 end) until_(T, w, function() return S(c[1]).stage ~= "plan" end, 10) w:Run(1) c[1]:Reload()
			local l = {} for i = 2, n do l[#l + 1] = c[i] end
			until_(T, w, function() local s = S(c[2]) return s.phase == "over" or not s.live[1] end, 60, "ohne Anna weiter") if n > 2 then same(T, l) end
		end
	end,
	["Arenafunk: Fehlt allen dasselbe, fragt nicht jeder, und die Antwort staut sich nicht"] = function(T)
		local w, c = start(T, 16)
		-- keiner hört, was Anna von sich aus schickt, erst ihre dritte Antwort kommt an
		for i = 2, 16 do local on, n = c[i].ns.OnGroup, 0 c[i].ns.OnGroup = function(from, t) if t[1]:find("^Q[VKY]") and from:find("^Anna") then n = n + 1 if n <= 4 then return end end return on(from, t) end end
		local n = #w.sent plan(c, function() return 0 end) until_(T, w, function() return S(c[1]).nr == 2 and S(c[9]).nr == 2 end, 60) w:Run(6)
		local ask, tell = 0, 0
		for k = n + 1, #w.sent do local x = w.sent[k].text if x:find("QW:") then ask = ask + 1 elseif x:find("Q[VKY]:") and w.sent[k].from == "Anna" then tell = tell + 1 end end
		T.ok(ask <= 20, "gefragt: " .. ask) T.ok(tell <= 10, "geantwortet: " .. tell) same(T, c)
	end,
	["Arenafunk: Sind die Letzten auf dem Feld beide weg, bringen die Ausgeschiedenen die Runde zu Ende"] = function(T)
		local w, c = start(T, 4, 10)
		for _, x in ipairs(c) do local s = S(x) for i = 1, 2 do s.live[i], s.out[i], s.pos[i], s.due[i] = false, "lava", nil, nil end s.text = nil s:Stamp() end
		c[3]:Reload() c[4]:Reload()
		until_(T, w, function() return c[1].ns.round.state == "over" and c[2].ns.round.state == "over" end, 240, "zu Ende") same(T, { c[1], c[2] })
	end,
	["Arenafunk: Wer mehrere Züge zurückliegt, holt auf"] = function(T)
		local w, c = start(T, 5) local on = c[3].ns.OnGroup
		c[3].ns.OnGroup = function(from, t) if t[1]:find("^Q[KY]") then return end return on(from, t) end
		plan(c, function() return 0 end) w:Run(3) T.eq(S(c[3]).nr, 1) T.eq(S(c[1]).nr, 2)
		plan(c, function() return 0 end) w:Run(36) c[3].ns.OnGroup = on w:Run(8) T.ok(c[3].ns.round, "noch dabei") same(T, c)
	end,
	["Arenafunk: Wer einen anderen Plan aufdeckt als er verschlossen hat, steht still, beim zweiten Mal ist er raus"] = function(T)
		local w, c = start(T, 4)
		for k = 1, 2 do
			-- alle in die Mitte, sonst fällt vorher jemand mit den Platten
			for _, x in ipairs(c) do local s = S(x) for i, p in ipairs({ { 2, 2 }, { 4, 4 }, { 2, 4 }, { 4, 2 } }) do s.pos[i] = p[2] * s.wide + p[1] + 1 end s.text = nil s:Stamp() end
			plan(c, function() return 0 end) c[2].ns.round.vow.code = 11
			turn(T, w, c, k + 1, 40)
			if k == 1 then T.eq(S(c[1]).ev[#S(c[1]).ev].plan[2], 0) same(T, c) end
		end
		T.ok(not S(c[1]).live[2], "raus") T.eq(S(c[3]).live[2], false)
	end,
	["Arenafunk: Weicht mein Stand ab, bin ich raus, und niemand bucht etwas Falsches"] = function(T)
		local w, c = start(T, 4, 10) S(c[3]).score[1] = 5 S(c[3]).text = nil S(c[3]):Stamp()
		plan(c, function() return 0 end) w:Run(12)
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
		for _, max in ipairs({ s:SealSign(1), s:SealSign(200001), s:OpenSign(0), s:OpenSign(100), s:SkipSign(2) }) do T.ok(c[1].ns.RoundHides(("Bert würfelt. Ergebnis: 1 (1-%d)"):format(max)), max) end
		T.ok(not c[1].ns.RoundHides("Bert würfelt. Ergebnis: 1 (1-100)"))
	end,
	["Arenafunk: Zu zwanzigst um Gold bis zum Ende"] = function(T)
		local w, c = start(T, 20, 10) finish(T, w, c, 600)
		local a = S(c[1]):Result() for i = 2, 20 do T.eq(S(c[i]):Result(), a, "Platz " .. i) end
		w:Run(60) booked(T, c)
	end,
}
