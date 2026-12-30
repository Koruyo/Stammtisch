-- Stammtisch – Roll: das /roll des Servers für die Glücksspiele
-- Der Server zeigt jeden Wurf beiden Spielern in derselben Reihenfolge. Es zählt immer der erste passende Wurf dessen, der
-- dran ist. Darum kann niemand nachwürfeln oder eine Zahl erfinden, und ein selbst getipptes /roll zählt genauso.
local _, ns = ...
local R = { log = {}, QUIT = 2001 } -- log: { who, v, max, t } in der Reihenfolge des Servers. QUIT: „du wirfst nicht mehr", siehe Match.lua
ns.Roll = R

-- „%s würfelt. Ergebnis: %d (%d-%d)" als Suchmuster, auch mit %1$s und in anderer Reihenfolge
local function pattern(fmt)
	local order, n = {}, 0
	local p = fmt:gsub("%%(%d?)%$?([sd])", function(i, kind) n = n + 1 order[n] = tonumber(i) or n return kind == "s" and "\1" or "\2" end)
	p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\1", "(.-)"):gsub("\2", "(%%d+)")
	return "^" .. p .. "$", order
end
-- Name, Zahl, von, bis. nil, wenn es kein Wurf ist
function R.Parse(text)
	if ns.Secret(text) or type(text) ~= "string" or not RANDOM_ROLL_RESULT then return nil end
	text = text:gsub("|Hplayer:([^|:]+)[^|]*|h.-|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local p, order = pattern(RANDOM_ROLL_RESULT)
	local got, out = { text:match(p) }, {}
	if #got < 4 then return nil end
	for i, k in ipairs(order) do out[k] = got[i] end
	return out[1], tonumber(out[2]), tonumber(out[3]), tonumber(out[4])
end
-- Nach einem Ladebildschirm kommt alles Verpasste auf einmal an: Die Reihenfolge stimmt, die Uhrzeit nicht. late: um so viele Sekunden kann sie falsch sein.
local last, late, gap = GetTime(), 0, 0
CreateFrame("Frame"):SetScript("OnUpdate", function() local now = GetTime() if now - last > 3 then late, gap = now + 3, now - last end last = now end)
function R.Seen(who, v, max)
	local now = GetTime()
	R.log[#R.log + 1] = { who = who, v = v, max = max, t = now, solo = not IsInGroup() or nil, late = now - last > 3 and now - last or now < late and gap or nil }
	ns.Fire("ROLLSEEN", who)
end
ns.Event("CHAT_MSG_SYSTEM", function(text)
	local name, v, lo, hi = R.Parse(text)
	if name and v and lo == 1 and hi then R.Seen(ns.Full(name), v, hi) end
end)

-- Die ersten n Würfe von who mit 1 bis max hinter Stelle at. Liefert die Zahlen und die neue Stelle, sonst nil und wie viele da sind.
function R.Take(at, who, max, n)
	local t = {}
	for i = at + 1, #R.log do
		local e = R.log[i]
		if e.who == who and e.max == max then t[#t + 1] = e.v if #t == n then return t, i end end
	end
	return nil, #t
end

-- das Zeichen „du wirfst nicht mehr" von who hinter Stelle at, höchstens bis to. Es zählt erst ab der Uhrzeit t.
function R.Quit(at, to, who, t) for i = at + 1, to do local e = R.log[i] if e.who == who and e.max == R.QUIT and e.t >= t then return e end end end

-- Einheit eines Gruppenmitglieds. Über die Namen der Plätze, weil UnitInParty mit „Vorname Nachname" nicht sicher klappt.
function R.Unit(name)
	local raid = IsInRaid and IsInRaid()
	for i = 1, raid and 40 or 4 do
		local u = (raid and "raid" or "party") .. i
		if ns.UnitFull(u) == name then return u end
	end
end
-- so viele sind in meiner Gruppe, ich mitgezählt
function R.Size()
	local raid, n = IsInRaid and IsInRaid(), 0
	for i = 1, raid and 40 or 4 do if ns.UnitFull((raid and "raid" or "party") .. i) then n = n + 1 end end
	return raid and n or n + 1
end
local function together(name) return name ~= nil and IsInGroup() and R.Unit(name) ~= nil or false end
R.Together = together
-- In einer Gruppe sieht nur die Gruppe den Wurf, sonst sehen ihn alle in der Nähe
-- Um Gold reicht die Nähe nicht, sonst liefe weg, wer verliert
function R.CanSee(name, gold) return ns.IsTest(name) or together(name) or not gold and not IsInGroup() end
R.FARGOLD = "Um Gold geht /roll nur, wenn ihr in derselben Gruppe seid."
-- in meiner Gruppe und am Server angemeldet, auch wenn sein Addon gerade nicht antwortet
function R.Online(name) local u = R.Unit(name) return u ~= nil and UnitIsConnected ~= nil and UnitIsConnected(u) and true or false end
R.FAR = "Mit /roll müsst ihr in derselben Gruppe sein, oder beide ohne Gruppe und nah beieinander."
