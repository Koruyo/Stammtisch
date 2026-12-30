-- Gemeinsames für die Spiele mit verschlossenen Plänen: local H = assert(loadfile("tests/geheim.lua"))(W, Client)
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local H = {}
local function S(c) return c.ns.round and c.ns.round.S end
H.S = S
function H.group(n) local w, c = L.group(n) for i = 1, n do c[i].ns.db.opts.goldOn = true end w.limit = true return w, c end
function H.begin(T, w, c, game, mode, stake)
	L.lobby(w, c, game, mode, stake) w:Run(8) T.eq(#c[1].ns.round.seats, #c, "alle da") c[1].ns.RoundStart()
	for _ = 1, 80 do w:Run(0.2) local all = true for _, x in ipairs(c) do all = all and x.ns.round and x.ns.round.state == "play" end if all then return end end
	T.ok(false, "startet nicht")
end
function H.start(T, game, mode, n, stake) local w, c = H.group(n) H.begin(T, w, c, game, mode, stake) return w, c end
local BRAIN = { arena = "ArenaPlan", spur = "SpurPlan", rallye = "RallyePlan" }
-- Lügenbecher: ansagen oder rufen, was ein Gobbo täte
function H.say(x)
	local r = x.ns.round
	local c, f = x.ns.RoundRules.BecherMove(r.S, r.me, true, x.ns.RoundDice() or {})
	if c then return x.ns.RoundBid(c, f) end
	return x.ns.RoundLiar()
end
-- alle, die können, planen f(i, S) oder das, was ein Gobbo täte
function H.plan(c, f, skip)
	for i, x in ipairs(c) do
		if i ~= skip and x.ns.RoundCanPlan() then
			local s, r = S(x), x.ns.round
			local code = f and f(i, s) if not f then code = r.game == "becher" and math.random(8000) - 1 or x.ns.RoundRules[BRAIN[r.game]](s, r.me) end
			if code then x.ns.RoundPlan(code) end
		elseif i ~= skip and x.ns.round and x.ns.round.game == "becher" and x.ns.RoundCanSay() then H.say(x)
		end
	end
end
-- der Stand ist das, was auch verschlossen wird
function H.same(T, c, text) local a for i, x in ipairs(c) do local s = S(x) if s then a = a or s.text T.eq(s.text, a, (text or "gleicher Stand") .. " " .. i) end end end
function H.wait(T, w, fn, sec, text) for _ = 1, (sec or 60) * 5 do if fn() then return end w:Run(0.2) end T.ok(false, "wartet vergeblich: " .. (text or "")) end
function H.turn(T, w, c, nr, sec) H.wait(T, w, function() for _, x in ipairs(c) do local s = S(x) if s and s.phase == "play" and s.nr < nr then return false end end return true end, sec, "Zug " .. nr) end
function H.finish(T, w, c, sec, skip, play) H.wait(T, w, function() (play or H.plan)(c, nil, skip) for i, x in ipairs(c) do if i ~= skip and x.ns.round and x.ns.round.state ~= "over" then return false end end return true end, sec or 400, "Ende") end
function H.booked(T, c)
	for i, a in ipairs(c) do for j, b in ipairs(c) do if i ~= j then
		T.ok(math.abs(L.stand(a, b.name) + L.stand(b, a.name)) < 0.001, a.name .. " und " .. b.name .. " sind sich einig")
	end end end
end
return H
