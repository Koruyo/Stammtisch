-- Stammtisch – Kette: Runden mit der Gilde ohne Gruppe. Dort gibt es kein /roll, das alle sehen.
-- Stattdessen führt der Gastgeber eine nummerierte Liste: Wer würfeln will, schickt ihm einen Wunsch („bis max"), sein Addon würfelt,
-- hängt die Zeile an und verteilt sie. Alle rechnen daraus denselben Stand wie sonst aus dem Chat, auch die Uhrzeiten stehen darin.
-- Schummeln könnte nur der Gastgeber mit einem veränderten Addon. Darum gehen diese Runden nie um Gold.
local _, ns = ...
local C = {}
ns.Kette = C
local LEAVE, SEATS = 2000, 20
local SILENT = 90 -- so viele Sekunden ohne ein Wort, dann ist jemand weg. Ein Ladebildschirm dauert kürzer.
local hosting, mine = {}, {} -- [Kennung] = Kette, die ich führe oder der ich folge

-- Zeiten in Achteln: Die lassen sich ohne Rundungsfehler addieren, so entscheiden alle auch Fristen gleich
local function eighth(t) return math.floor(t * 8) / 8 end
local DIGIT = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
	local s = ""
	repeat local d = n % 36 s = DIGIT:sub(d + 1, d + 1) .. s n = (n - d) / 36 until n == 0
	return s
end
local function num(s) return s and #s > 0 and #s < 9 and not s:find("[^%da-z]") and tonumber(s, 36) or nil end
-- „raus, weil er weg ist" trägt der Gastgeber selbst ein, erkennbar an der 1. Es ist kein Wunsch dessen, der dabei steht.
local function given(v, max) return v == 1 and max > LEAVE and max <= LEAVE + SEATS end
C.Given = given

-- Gleich danach statt sofort: Sonst rechnete ein Wurf mitten in einem anderen
local function poke(c)
	if c.poked then return end
	c.poked = true
	C_Timer.After(0.05, function() c.poked = nil ns.Fire("ROLLSEEN") end)
end

---------------------------------------------------------------- Gastgeber
local function append(c, i, max, v)
	if #c.log >= 6000 then return end
	-- 1 ist beim Rauswerfen vergeben, siehe oben
	v = v or max > LEAVE and max <= LEAVE + SEATS and math.random(2, max) or math.random(max)
	c.log[#c.log + 1] = { who = c.names[i], i = i, v = v, max = max, h = eighth(GetTime()) }
	if max == LEAVE then c.left[i] = true end
	poke(c)
end
local function busy() return ns.RoundQueue() > 0 end
-- Zeilen ab Stelle from als Nachricht, so viele hineinpassen, dazu, wie viele schon verschickt sind. Liefert sie und die letzte Stelle.
local function lines(c, from)
	local t, size, last, at = {}, 0, from - 1, nil
	for k = from, #c.log do
		local e = c.log[k]
		local s = string.char(64 + e.i) .. b36(e.v) .. "." .. b36(e.max)
		if at and e.h > at then s = s .. "." .. b36((e.h - at) * 8) end
		if size + #s + 1 > 190 then break end
		t[#t + 1], size, last, at = s, size + #s + 1, k, e.h
	end
	local first = c.log[from]
	return { "KL", c.id, c.try, from, b36(((first and first.h or eighth(GetTime())) - c.zero) * 8), math.max(c.sent, last), table.concat(t, ",") }, last
end
local function gone(c, i)
	if c.off[i] or c.left[i] or not c.r.S then return end
	c.off[i] = true
	-- wer selbst weg ist, kann niemanden rauswerfen: Die Zeile läuft auf einen, der noch da ist
	for k in ipairs(c.names) do if k ~= i and not c.off[k] and not c.left[k] then append(c, k, LEAVE + i, 1) return end end
end
local function serve(c, dt)
	local now = GetTime()
	c.age = c.age + dt
	local anyone = false
	for i = 2, #c.names do
		c.still[i] = c.still[i] + dt
		if c.still[i] > SILENT then gone(c, i) end
		if c.still[i] <= SILENT and not c.left[i] and not c.off[i] then anyone = true end
	end
	if c.r.S and c.r.S.phase == "over" then c.done = (c.done or 0) + dt end
	if (not anyone and c.r.S or (c.done or 0) > SILENT) and c.sent >= #c.log and not busy() then hosting[c.id] = nil return end
	if busy() then return end
	-- Nachfragen. Fragen viele auf einmal, bekommen es alle noch einmal, sonst nur der eine.
	if next(c.asks) and now - c.asked > 0.7 then
		local l, low, vain = {}, #c.log, false
		for i, a in pairs(c.asks) do
			if a.have >= c.sent and not a.quiet then c.asks[i] = nil
			else l[#l + 1] = i low = math.min(low, a.have) if (c.vain[i] or 0) >= 2 and c.had[i] == a.have then vain = true end end
		end
		-- hat Flüstern zweimal nichts gebracht, dann auch über die Gilde
		if (#l > 2 or vain) and now - (c.again or -99) > 4 and not c.wide then
			for _, i in ipairs(l) do c.vain[i] = 0 end
			c.sent, c.again, c.asks, c.wide = math.min(c.sent, low), now, {}, true
		elseif l[1] then -- fragen danach noch welche, hören sie die Gilde vielleicht nicht: abwechselnd flüstern
			c.wide = nil
			-- reihum: zuerst, wer am längsten nichts bekommen hat
			table.sort(l, function(a, b) local x, y = c.fed[a] or 0, c.fed[b] or 0 if x ~= y then return x < y end return a < b end)
			for k = 1, math.min(3, #l) do
				local from = c.asks[l[k]].have + 1
				c.vain[l[k]] = c.had[l[k]] == from - 1 and (c.vain[l[k]] or 0) + 1 or 1
				c.had[l[k]] = from - 1
				c.asks[l[k]], c.fed[l[k]] = nil, now
				for _ = 1, 2 do
					local m, last = lines(c, from)
					ns.TellOne(c.names[l[k]], unpack(m))
					from = last + 1
					if from > #c.log then break end
				end
			end
		end
		c.asked = now
	end
	if c.sent < #c.log then
		local m, last = lines(c, c.sent + 1)
		c.sent, c.beat = last, now
		ns.TellGuild(unpack(m))
	elseif now - c.beat > 5 then
		c.beat = now
		ns.TellGuild(unpack((lines(c, #c.log + 1))))
	end
end
local function run(c, step, list)
	c.last, c.back, c.away = GetTime(), -99, 0
	local t t = C_Timer.NewTicker(0.25, function()
		if list[c.id] ~= c then t:Cancel() return end
		local now = GetTime()
		local dt = now - c.last
		c.last = now
		-- Eigene Ladebildschirme und Bosskämpfe (WoW sperrt dort Nachrichten) zählen nicht als Schweigen der anderen
		if dt > 3 or ns.CommLocked() then
			c.away, c.back = c.away + dt, now
			for i, s in pairs(c.still or {}) do c.still[i] = math.min(s, SILENT - 40) end
			if c.away > SILENT and not c.bye then -- so lange hat niemand auf mich gewartet
				list[c.id] = nil
				if ns.round == c.r then ns.RoundHostGone(c.r, "Du warst zu lange weg oder im Bosskampf. Die Runde ist für dich vorbei.") end
				return
			end
			if ns.CommLocked() then return end
		elseif now - c.back > 20 then c.away = 0 end
		step(c, math.min(1, dt))
	end)
end
-- Neuer Startversuch: Die Liste fängt von vorn an, die Sitzordnung steht fest
function C.Host(r)
	local now = GetTime()
	local c = { id = r.id, try = r.try, r = r, names = {}, log = {}, sent = 0, age = 0, zero = eighth(now), beat = now, asked = 0, asks = {}, got = {}, mark = {}, vain = {}, had = {}, fed = {}, still = {}, left = {}, off = {}, shift = 0 }
	for i, s in ipairs(r.seats) do c.names[i], c.got[i], c.still[i] = s.name, 0, 0 end
	hosting[r.id], r.chain, r.log, r.at = c, c, c.log, 0
	run(c, serve, hosting)
end
local function seat(c, name) for i, n in ipairs(c.names) do if n == name then return i end end end

---------------------------------------------------------------- Mitspieler
local function wish(c)
	if not c.out[1] then return end
	local t = {}
	for k = 1, math.min(#c.out, 12) do t[k] = b36(c.out[k]) end
	c.tries, c.wished = c.tries + 1, GetTime()
	-- abwechselnd geflüstert und über die Gilde, weil bei manchen einer der beiden Wege nichts durchlässt
	local tell = c.tries % 2 == 1 and ns.TellOne or function(_, ...) ns.TellGuild(...) end
	tell(c.host, "KW", c.id, c.try, c.sure + 1, table.concat(t, "."))
end
local function ask(c, quiet)
	c.pulled, c.pulls = GetTime(), c.pulls + 1
	local tell = c.pulls % 3 ~= 0 and ns.TellOne or function(_, ...) ns.TellGuild(...) end
	tell(c.host, "KF", c.id, c.try, #c.log, quiet and 1 or 0)
end
local function follow(c, dt)
	local now = GetTime()
	c.quiet = c.quiet + dt
	local r = c.r
	if c.bye then -- ich bin gegangen: nur noch, bis das in der Liste steht
		c.bye = c.bye - dt
		if not c.out[1] or c.bye < 0 then mine[c.id] = nil return end
	elseif ns.round ~= r or r.state == "over" then mine[c.id] = nil return
	elseif c.quiet > SILENT then mine[c.id] = nil ns.RoundHostGone(r) return end
	if c.out[1] and now - c.wished > 3 and not busy() then wish(c) end
	local since = now - c.pulled
	if c.total > #c.log and since > 1.5 or c.quiet > 9 and since > 6 then ask(c, c.quiet > 9)
	elseif since > 20 then ask(c) end -- damit der Gastgeber weiß, dass ich da bin
end
function C.Join(r)
	local now = GetTime()
	local c = { id = r.id, try = r.try, r = r, host = r.seats[1].name, names = {}, log = {}, out = {}, sure = 0, tries = 0, pulls = 0, quiet = 0, total = 0, wished = now, pulled = now }
	for i, s in ipairs(r.seats) do c.names[i] = s.name end
	mine[r.id], r.chain, r.log, r.at = c, c, c.log, 0
	run(c, follow, mine)
end
-- Die Uhr des Gastgebers auf meine umrechnen. Eine Nachricht kommt nie zu früh, höchstens zu spät: Der kleinste Abstand stimmt am besten.
local function clock(c, h)
	local shift = eighth(GetTime()) - h
	if c.shift and shift >= c.shift then return end
	local d, S = c.shift and shift - c.shift, c.r.S
	c.shift = shift
	if d and S then for _, k in ipairs({ "t", "seen", "shut", "least", "clock" }) do if S[k] then S[k] = S[k] + d end end end
end

---------------------------------------------------------------- für Round.lua
function C.Roll(r, max)
	local c = r.chain
	if not c then return end
	if hosting[c.id] == c then append(c, 1, max) return end
	c.out[#c.out + 1] = max
	if c.soon then return end
	c.soon = true -- was gleichzeitig kommt, reist zusammen
	C_Timer.After(0.05, function() c.soon = nil c.tries = 0 wish(c) end)
end
-- Steht dieser Wunsch noch aus? Ohne max: irgendeiner
function C.Waits(r, max) for _, q in ipairs(r.chain and r.chain.out or {}) do if not max or q == max then return true end end return false end
-- Fehlen mir Zeilen oder höre ich gerade nichts? Dann weiß ich nicht, auf wen wirklich noch gewartet wird.
-- Auch gleich nach einem Ladebildschirm oder Bosskampf nicht: Was die anderen inzwischen geschickt haben, kommt erst noch einmal.
function C.Behind(r)
	local c, now = r.chain, GetTime()
	return c ~= nil and (now - c.last > 3 or now - c.back < 8 or mine[c.id] == c and (c.total > #c.log or c.quiet > 7))
end
function C.Time(r, e) return e.h + (r.chain.shift or 0) end
-- Ich gehe. Als Gastgeber würfelt mein Addon für die anderen weiter.
function C.Leave(r) local c = r.chain if c and mine[c.id] == c then c.bye = 30 end end
function C.Close(id) hosting[id], mine[id] = nil, nil end
function C.Hosting(id) return hosting[id] ~= nil end
ns.On("RELOGGED", function(name)
	for _, c in pairs(hosting) do local i = seat(c, name) if i then gone(c, i) end end
	for id, c in pairs(mine) do if c.host == name then mine[id] = nil if not c.bye then ns.RoundHostGone(c.r) end end end
end)

---------------------------------------------------------------- Nachrichten
local on = {}
C.on = on
local function heard(from, id, try)
	local c = hosting[id]
	local i = c and c.try == tonumber(try) and seat(c, from)
	if not i or i == 1 then return end
	c.still[i], c.done = 0, 0 -- solange einer nachfragt, ist nicht Schluss
	return c, i
end
function on.KW(from, id, try, nr, list)
	local c, i = heard(from, id, try)
	nr = tonumber(nr)
	if not c or not nr or not list or c.off[i] then return end
	local fresh = false
	for k, s in ipairs(ns.Split(list, ".")) do
		local max = num(s)
		if k > 12 or not max or max < 1 or max > 1000000 then return end
		if nr + k - 1 == c.got[i] + 1 then c.got[i] = c.got[i] + 1 append(c, i, max) c.mark[i] = #c.log fresh = true end
	end
	-- schon eingetragen, er weiß es nur noch nicht
	if not fresh and c.mark[i] and c.sent >= c.mark[i] and not c.asks[i] then c.asks[i] = { have = c.mark[i] - 1 } end
end
function on.KF(from, id, try, have, quiet)
	local c, i = heard(from, id, try)
	have = tonumber(have)
	if not c or not have or have < 0 or have > #c.log or have % 1 ~= 0 then return end
	c.asks[i] = { have = have, quiet = quiet == "1" }
end
function on.KL(from, id, try, first, at, total, list)
	local c = mine[id]
	first, at, total = tonumber(first), num(at), tonumber(total)
	if not c or c.host ~= from or c.try ~= tonumber(try) or not first or not at or not total or first < 1 then return end
	if c.quiet > 7 then c.back = GetTime() end -- er war weg: erst einmal hören, was sich bei ihm angesammelt hat
	c.quiet, c.total, c.r.word = 0, math.max(c.total, total), GetTime()
	local h, k, new = at / 8, first - 1, false
	for s in (list or ""):gmatch("[^,]+") do
		local who, v, max, d = s:match("^(%u)(%w+)%.(%w+)%.?(%w*)$")
		local i = who and who:byte() - 64
		v, max, d = num(v), num(max), d ~= "" and num(d) or 0
		if not i or not c.names[i] or not v or not max or v < 1 or v > max then return end
		h, k = h + d / 8, k + 1
		if k == #c.log + 1 then
			c.log[k], new = { who = c.names[i], i = i, v = v, max = max, h = h }, true
			if c.names[i] == ns.me and not given(v, max) and c.out[1] then table.remove(c.out, 1) c.sure, c.tries = c.sure + 1, 0 end
		end
	end
	clock(c, h)
	if new then poke(c) end
end
