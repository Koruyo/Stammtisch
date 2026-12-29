-- Stammtisch – Gamble: Hoher Wurf, Todeswurf, Münzwurf
-- Ohne /roll steht der ganze Ablauf beim Start fest, er kommt aus dem gemeinsamen Zufall (Fair.lua). Um Gold ist er damit auch sofort
-- gebucht. Geworfen wird trotzdem einzeln und nur von Hand: Der Zug heißt „w", wahlweise mit der Wurfrichtung dahinter.
local _, ns = ...
local Fair = ns.Fair

ns.GAMBLE = { hoch = true, tod = true, muenze = true }
local B = {}
ns.Gamble = B

local function sum(v) return v[1] + (v[2] or 0) end
B.Sum = sum

-- Wer wirft als Nächstes, von 1 bis wie viel und mit wie vielen Würfeln?
function B.Next(p, game, mode)
	local s = p.steps[#p.steps]
	local who = s and (s.who == "h" and "g" or "h") or p.first
	if game == "hoch" then return who, 6, mode == "2" and 2 or 1 end
	if game == "tod" then return who, s and s.v or tonumber(mode), 1 end
	return who, 2, 1
end
-- Diesen Wurf anhängen. Steht der Sieger damit fest, kommt er nach p.win.
function B.Add(p, game, mode, v, v2)
	local who, max, n = B.Next(p, game, mode)
	local t = p.steps
	local s = { who = who, v = v }
	t[#t + 1] = s
	if game == "hoch" then
		s.v = { v, n == 2 and v2 or nil }
		local d = #t % 2 == 0 and sum(s.v) - sum(t[#t - 1].v) or 0
		if d ~= 0 then p.win = d > 0 and who or t[#t - 1].who end
	elseif game == "tod" then
		s.max = max
		if v == 1 then p.win = who == "h" and "g" or "h" end
	else
		p.n = p.n or { 0, 0 }
		p.n[v] = p.n[v] + 1
		if p.n[v] == (mode == "3" and 2 or 1) then p.win = v == 1 and "h" or "g" end
	end
	return s
end

-- h ist, wer eingeladen hat, g der Gast. steps: { who, v = Zahl (Todeswurf, Münze: 1 Kopf, 2 Zahl) oder Liste der Augen, max }
-- live: mit /roll. Dann steht nur fest, wer anfängt, alles andere hängt Match.lua Wurf für Wurf an.
function B.Plan(game, mode, key, live)
	local p, k = { first = Fair.Int(key, 1, 2) == 1 and "h" or "g", steps = {} }, 0
	while not live and not p.win do
		k = k + 1
		local _, max = B.Next(p, game, mode)
		B.Add(p, game, mode, Fair.Int(key, 10 + 2 * k, max), Fair.Int(key, 11 + 2 * k, max))
	end
	return p
end

---------------------------------------------------------------- Regeln wie bei den anderen Spielen (siehe Rules.lua)
local function rules(apply, bot)
	return {
		init = function(m) if m.game == "muenze" and m.mode == "3" then m.score = { 0, 0 } end end,
		check = function(_, _, mv) return mv == "w" or mv:sub(1, 1) == "w" and ns.Phys.ParseAim(mv:sub(2)) ~= nil end,
		apply = function(m, who, mv)
			if m.srv then -- die Zahlen kommen aus dem Chat (m.got), nur Gobbo würfelt für sich
				local _, max, n = B.Next(m.plan, m.game, m.mode)
				local v = m.got or { math.random(max), n == 2 and math.random(max) or nil }
				m.got, m.sum = nil, table.concat(v, ".")
				B.Add(m.plan, m.game, m.mode, v[1], v[2])
			end
			local s = m.plan.steps[m.moves]
			local info = { v = s.v, max = s.max, aim = #mv > 1 and mv:sub(2) or nil, last = m.plan.win ~= nil and m.moves == #m.plan.steps }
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
