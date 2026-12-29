-- Stammtisch – Gamble: Hoher Wurf, Todeswurf, Münzwurf
-- Der ganze Ablauf steht beim Start fest, er kommt aus dem gemeinsamen Zufall (Fair.lua). Um Gold ist er damit auch sofort
-- gebucht. Geworfen wird trotzdem einzeln und nur von Hand: Der Zug heißt „w", wahlweise mit der Wurfrichtung dahinter.
local _, ns = ...
local Fair = ns.Fair

ns.GAMBLE = { hoch = true, tod = true, muenze = true }
local B = {}
ns.Gamble = B

-- h ist, wer eingeladen hat, g der Gast. steps: { who, v = Zahl (Todeswurf, Münze: 1 Kopf, 2 Zahl) oder Liste der Augen, max }
function B.Plan(game, mode, key)
	local who = Fair.Int(key, 1, 2) == 1 and "h" or "g"
	local p, k = { first = who, steps = {} }, 0
	local function throw(max) k = k + 1 return Fair.Int(key, 10 + 2 * k, max), Fair.Int(key, 11 + 2 * k, max) end
	local function add(v, max) p.steps[#p.steps + 1] = { who = who, v = v, max = max } who = who == "h" and "g" or "h" end
	if game == "hoch" then
		local two = mode == "2"
		repeat
			local a, a2 = throw(6)
			local b, b2 = throw(6)
			local d = a - b + (two and a2 - b2 or 0)
			add({ a, two and a2 or nil }) add({ b, two and b2 or nil })
			if d > 0 then p.win = p.first elseif d < 0 then p.win = p.first == "h" and "g" or "h" end
		until d ~= 0
	elseif game == "tod" then
		local max = tonumber(mode)
		repeat
			local v = throw(max)
			add(v, max)
			max = v
		until v == 1
		p.win = who -- wer die 1 hatte, ist gerade nicht mehr dran
	else
		local need, n = mode == "3" and 2 or 1, { 0, 0 }
		repeat
			local v = throw(2)
			add(v)
			n[v] = n[v] + 1
			if n[v] == need then p.win = v == 1 and "h" or "g" end
		until p.win
	end
	return p
end

---------------------------------------------------------------- Regeln wie bei den anderen Spielen (siehe Rules.lua)
local function sum(v) return v[1] + (v[2] or 0) end
B.Sum = sum
local function rules(apply, bot)
	return {
		init = function(m) if m.game == "muenze" and m.mode == "3" then m.score = { 0, 0 } end end,
		check = function(_, _, mv) return mv == "w" or mv:sub(1, 1) == "w" and ns.Phys.ParseAim(mv:sub(2)) ~= nil end,
		apply = function(m, who, mv)
			local s = m.plan.steps[m.moves]
			local info = { v = s.v, max = s.max, aim = #mv > 1 and mv:sub(2) or nil, last = m.moves == #m.plan.steps }
			apply(m, who, info, s)
			if info.last then return info, m.plan.win == s.who and 1 or -1 end
			return info
		end,
		bot = bot or function() return "w" end,
	}
end
ns.Rules.hoch = rules(function(m, _, info)
	info.round = math.ceil(m.moves / 2)
	info.tie = m.moves % 2 == 0 and not info.last
	-- mit Flug dauert es, bis der Tisch meldet, dass alles liegt (ns.Rest)
	info.time = (info.aim and ns.TOSS_MAX or 1.4) + (info.tie and 1.8 or info.last and 0.8 or 0.3)
end, function() return "w" .. ns.Phys.Aim(math.random() * 8 - 7, math.random() * 6 - 3) end)
ns.Rules.tod = rules(function(_, _, info) info.time = 1.4 end)
ns.Rules.muenze = rules(function(m, _, info, s)
	info.who = (s.v == 1) == m.host and 1 or 2 -- wem dieser Wurf gehört
	if m.score then m.score[info.who] = m.score[info.who] + 1 end
	info.time = 1.9
end)

-- Die Oberfläche ist mit Wurf n fertig: niemand muss länger warten
function ns.Rest(m, n) if m.state == "play" and m.moves == n then m.wait = math.min(m.wait or 0, GetTime()) end end
