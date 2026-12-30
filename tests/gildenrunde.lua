-- Gemeinsames für Runden mit der Gilde, ganz ohne Gruppe: local J = assert(loadfile("tests/gildenrunde.lua"))(W, Client)
local W, Client = ...
local L = assert(loadfile("tests/gruppe.lua"))(W, Client)
local J = { R = math.random }
-- Nachrichten gehen verloren oder kommen spät: w.loss = Anteil. w.off[name]: ist weg. w.deaf[name]: hört den Gildenkanal nie
if not W.lossy then
	W.lossy = true
	local send = W.Send
	function W:Send(from, prefix, text, chan, to)
		if self.off and self.off[from.name] then return 0 end -- nicht mehr online
		local n = #self.mail
		local res = send(self, from, prefix, text, chan, to)
		for i = #self.mail, n + 1, -1 do local e = self.mail[i]
			if e.ev[1] == "CHAT_MSG_ADDON" then
				if self.off and self.off[e.to] or self.deaf and self.deaf[e.to] and chan == "GUILD" or self.loss and math.random() < self.loss then table.remove(self.mail, i)
				elseif self.loss and math.random() < self.loss then e.at = e.at + math.random() * 4 end
			end
		end
		return res
	end
end
-- Beim Laden steht der ganze Client still, auch seine Zeitgeber. Danach laufen sie los, noch vor den angestauten Nachrichten.
if not W.stills then
	W.stills = true
	local after = W.After
	function W:After(live, d, fn, every)
		local w = self
		return after(self, live, d, function(t)
			local h = live.name and w.hold and w.hold[live.name]
			if not h or w.now >= h - 1e-6 then return fn(t) end
			if not every then after(w, live, h - w.now, function() if not t.dead then fn(t) end end) end
		end, every)
	end
end
function J.guild(n, o)
	local w, c = L.group(n, o) w.limit = true
	for _, x in ipairs(c) do x.group = nil x.env.RandomRoll = function() error("in der Gilde gibt es kein /roll") end end
	return w, c
end
function J.lobby(w, c, game, mode)
	c[1].ns.RoundOpen(game, mode, nil, nil, true) w:Run(2)
	for _ = 1, w.loss and 25 or 10 do for i = 2, #c do local id = next(c[i].ns.incoming) if id then c[i].ns.Accept(id, true) end end w:Run(1) end
end
local function playing(c) for _, x in ipairs(c) do if not (x.ns.round and x.ns.round.state == "play") then return false end end return true end
function J.start(T, w, c, game, mode)
	J.lobby(w, c, game, mode) T.ok(c[1].ns.round, "Runde ist offen") T.eq(#c[1].ns.round.seats, #c, game .. ": alle da") c[1].ns.RoundStart()
	for _ = 1, 150 do w:Run(0.2) if playing(c) then return end end
	T.ok(false, game .. " startet nicht")
end
-- ein Zug für Spieler x, wie ihn jemand machen könnte
function J.act(x)
	local r, N, R = x.ns.round, x.ns, J.R
	if not r or r.state ~= "play" then return end
	local S, K = r.S, N.RoundRules
	if r.game == "arena" then if N.RoundCanPlan() then N.RoundPlan(K.ArenaPlan(S, r.me)) end
	elseif r.game == "spur" then if N.RoundCanPlan() then N.RoundPlan(K.SpurPlan(S, r.me, false)) end
	elseif r.game == "rallye" then if N.RoundCanPlan() then N.RoundPlan(K.RallyePlan(S, r.me, false)) end
	elseif r.game == "becher" then
		if N.RoundCanPlan() then N.RoundPlan(R(8000) - 1) elseif N.RoundCanSay() then local c, f = K.BecherMove(S, r.me, true, N.RoundDice() or {}) if c then N.RoundBid(c, f) else N.RoundLiar() end end
	elseif not N.RoundMine() and not N.RoundCanSpin() or r.asked then return
	elseif r.game == "bombe" then local j repeat j = R(#r.seats) until j ~= r.me and S.live[j] N.RoundPass(j)
	elseif r.game == "roulette" then if N.RoundCanSpin() then N.RoundSpin() else N.RoundBet(R(50)) end
	elseif r.game == "rennen" then N.RoundRunner(R(6))
	elseif r.game == "black" then
		if N.RoundCanDeal() then N.RoundDeal() elseif N.RoundCanDouble() and R(4) == 1 then N.RoundDouble() elseif S.bet[r.me] == 1 and S.Points(S.hand[r.me]) >= 15 then N.RoundStay() else N.RoundCard() end
	elseif r.game == "kniffel" then for k = 1, 13 do if N.RoundMove(tostring(k)) then break end end
	elseif r.game == "ein" and N.RoundCanHold() and S.val[r.me] > 16 then N.RoundHold()
	else N.RoundThrow() end
end
-- spielen, bis alle fertig sind. skip[i]: rührt sich nicht. each(k): läuft vor jedem Schritt
function J.play(T, w, c, skip, each, sec)
	for k = 1, (sec or 1500) * 2 do
		if each then each(k) end
		local on = false
		for i, x in ipairs(c) do if not (skip and skip[i]) then J.act(x) if x.ns.round and k % 20 == 0 then x.ns.RoundKickAll() end on = on or x.ns.round ~= nil and x.ns.round.state ~= "over" end end
		if not on then return end
		w:Run(0.5)
	end
	local t = {} for i, x in ipairs(c) do local s = x.ns.round and x.ns.round.S t[i] = x.name .. " " .. (x.ns.round and x.ns.round.state or "keine") .. (s and " " .. tostring(s.nr) .. tostring(s.stage) or "") end
	T.ok(false, "wird nicht fertig: " .. table.concat(t, ", "))
end
-- Fingerabdruck einer beendeten Runde: jedes Ereignis in seiner Reihenfolge
function J.trace(r) local t = {} for _, e in ipairs(r.S.ev) do t[#t + 1] = e.k .. (e.i or "") end return table.concat(t, " ") .. " = " .. tostring(r.S:Result()) end
function J.agree(T, c, skip, text)
	local a for i, x in ipairs(c) do local r = x.ns.round if not (skip and skip[i]) then T.ok(r and r.state == "over", (text or "") .. " " .. x.name .. " hat ein Ergebnis") local s = J.trace(r) a = a or s T.eq(s, a, (text or "") .. " " .. x.name) end end
	for _, x in ipairs(c) do T.eq(next(x.ns.Mine().rounds), nil, "nichts um Gold") for _, y in ipairs(c) do if x ~= y then T.eq(L.stand(x, y.name), 0, "Deckel leer") end end end
end
J.L = L
return J
