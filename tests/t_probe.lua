-- Testmodus: gespielter Gegner und gespielter Handel, nichts davon verlässt den Rechner
local W, Client = ...
local G = 10000
local N = "Testgobbo"

local function flat(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. flat(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end
local function one(o)
	local w = W.New()
	local a, b = Client.New(w, "Anna", o or {}), Client.New(w, "Bert", {})
	w:Run(30)
	a.ns.Probe2.Start()
	return w, a, a.ns.Probe2, b
end
local function stand(a) local e = a.ns.Deckel.Get(N) return e and e.b or 0 end
local function challenge(T, w, a, P, game, stake)
	P.Challenge(game, nil, (stake or 50) * 100) w:Run(0.5)
	local id = a.ns.FindInvite(game, N)
	T.ok(id, game .. ": Einladung") T.eq(a.ns.incoming[id].stake, (stake or 50) * 100)
	T.ok(a.ns.Accept(id, true)) w:Run(3)
	T.ok(a.ns.matches[game], game .. ": Partie") T.eq(a.ns.matches[game].stake, (stake or 50) * 100)
	return a.ns.matches[game]
end

return {
	["ganze Partie um Gold, gewonnen und verloren"] = function(T)
		local w, a, P = one({ money = 0 })
		local seen, sum = {}, 0
		for i = 1, 40 do
			local m = challenge(T, w, a, P, "ttt")
			for _ = 1, 400 do
				w:Run(0.5)
				if m.state == "over" then break end
				if a.ns.MyTurn(m) then for f = 1, 9 do if a.ns.Play("ttt", tostring((f * 4 + i) % 9 + 1)) then break end end end
			end
			T.eq(m.state, "over") T.ok(m.result, tostring(m.reason))
			sum = sum + m.result * 50 * G
			seen[m.result] = true
			T.eq(stand(a), sum)
			a.ns.CloseMatch("ttt")
			if seen[1] and seen[-1] then break end
		end
		T.ok(seen[1] and seen[-1], "beide Ausgänge kamen vor")
	end,
	["Glücksspiele: sofort gebucht, auch bei ihm, und nichts wird gemerkt"] = function(T)
		local w, a, P = one()
		local sum, seen = 0, {}
		for i, g in ipairs({ "hoch", "tod", "muenze", "hoch", "tod", "muenze", "hoch", "tod" }) do
			P.mood = i > 5 and "gone" or "play"
			local m
			if i % 2 == 0 then m = challenge(T, w, a, P, g) else a.ns.Invite(g, N, nil, 5000) w:Run(4) m = a.ns.matches[g] end
			T.ok(m and m.fate, g) sum = sum + m.fate * 50 * G seen[m.fate] = true
			T.eq(stand(a), sum, "vor dem ersten Wurf") T.eq(P.His(), -sum)
			T.eq(next(a.ns.Mine().late), nil) T.eq(next(a.ns.Mine().tell), nil)
			w:Run(25) T.eq(stand(a), sum, "nach dem Vergleich")
			for _ = 1, 400 do if m.state == "over" then break end a.ns.Play(g, "w") w:Run(0.5) end
			T.eq(m.state, "over") T.eq(m.result, m.fate) w:Run(25)
			T.eq(stand(a), sum) T.eq(P.His(), -sum) T.eq(a.ns.Deckel.Get(N).void, 0)
			P.mood = "play" a.ns.CloseMatch(g)
		end
		T.ok(seen[1] and seen[-1])
	end,
	["jedes Spiel um Gold endet mit Buchung"] = function(T)
		local w, a, P = one()
		for g in pairs(a.ns.GOLD) do if not a.ns.GAMBLE[g] then -- die sind schon vor dem ersten Wurf gebucht, siehe oben
			local before
			for _ = 1, 12 do -- bis er anfängt und selbst zieht
				local m = challenge(T, w, a, P, g, 7)
				before = stand(a)
				if g == "ssp" then
					a.ns.Pick("r") w:Run(8) T.eq(m.round, 2, "eine Runde Schere Stein Papier")
				else
					w:Run(40)
				end
				local moved = m.moves > 0
				a.ns.Forfeit(g) w:Run(1)
				T.eq(stand(a), moved and before - 7 * G or before, g)
				a.ns.CloseMatch(g)
				before = moved and "ok"
				if moved then break end
			end
			T.eq(before, "ok", g .. ": er hat gezogen")
		end end
	end,
	["ich fordere ihn, und wie er sich verhält"] = function(T)
		local w, a, P = one()
		a.ns.Invite("vier", N, nil, 2000) w:Run(4)
		T.eq(a.ns.matches.vier.stake, 2000) T.ok(a.ns.matches.vier.host) a.ns.Forfeit("vier") a.ns.CloseMatch("vier")
		P.mood = "no" a.ns.Invite("vier", N, nil, 2000) w:Run(4)
		T.eq(a.ns.matches.vier, nil) T.eq(a.ns.pending.vier, nil) T.eq(a.notices[#a.notices], "Testgobbo spielt nicht um Gold.")
		P.mood = "gone" a.ns.Invite("vier", N, nil, 2000) w:Run(30)
		local m = a.ns.matches.vier
		if m.moves == 0 then T.ok(a.ns.Play("vier", "4")) end
		w:Run(15)
		T.eq(m.state, "over") T.eq(m.result, nil) T.eq(a.ns.Deckel.Get(N).void, 1) T.eq(stand(a), 0)
		T.ok(a.ns.players[N], "er bleibt zum Testen da")
	end,
	["Grenzen gelten auch hier"] = function(T)
		local w, a, P = one()
		P.Challenge("ttt", nil, 50000) w:Run(2)
		T.eq(a.ns.FindInvite("ttt", N), nil)
		T.ok(a.notices[#a.notices]:find("Höchsteinsatz"), "sagt warum")
	end,
	["keine Nachricht verlässt den Rechner"] = function(T)
		local w, a, P = one()
		local n = #w.sent
		local m = challenge(T, w, a, P, "ttt") w:Run(30)
		a.ns.Nudge("ttt") a.ns.Emote("ttt", 1) a.ns.SendChat(N, "hallo") a.ns.IAmTyping(N) a.ns.Ping(N) a.ns.BroadcastStatus()
		a.ns.Invite("vier", nil) a.ns.Invite("dame", nil, nil, 500) w:Run(5)
		P.Say(100 * G) P.TradeOpen() P.TradeSet(0, 20 * G) a.ns.Trade.Count(false) P.TradeClose(true)
		a.ns.Forfeit("ttt") w:Run(400) P.Stop() w:Run(60)
		for i = n + 1, #w.sent do T.ok(w.sent[i].to ~= N and not w.sent[i].text:find(N), w.sent[i].text) end
	end,
	["echter Deckel und gespeicherte Daten unberührt"] = function(T)
		local w, a, P, b = one()
		b.ns.Deckel.Game("Anna", "p1", "ttt", -30 * G) a.ns.Deckel.Game("Bert", "p1", "ttt", 30 * G) a.ns.MyRecord() w:Run(60)
		local was = flat(a.env.StammtischDB)
		local m = challenge(T, w, a, P, "ttt") w:Run(30)
		if m.moves == 0 then a.ns.Play("ttt", "5") end
		a.ns.Forfeit("ttt") a.ns.SendChat(N, "hallo") a.ns.Invite("vier", N, nil, 3300) w:Run(5)
		P.TradeOpen() P.TradeSet(0, 20 * G) P.TradeClose(true) w:Run(20)
		T.ok(stand(a) ~= 0)
		T.eq(flat(a.env.StammtischDB), was)
		local l, me, them = a.ns.Deckel.List()
		T.eq(#l, 2) T.eq(l[2].name, N) T.eq(l[2].test, true) T.eq(me, 30 * G) T.eq(them, 0)
		P.Stop() w:Run(30)
		T.eq(flat(a.env.StammtischDB), was)
	end,
	["Abweichung"] = function(T)
		local w, a, P = one()
		a.ns.Deckel.Game(N, "x1", "ttt", -50 * G) P.Say(100 * G) w:Run(2)
		T.eq(a.ns.Deckel.Differs(N), -100 * G) T.eq(a.ns.Deckel.Due(N), -50 * G)
		T.ok(a.ns.Deckel.Accept(N)) w:Run(20)
		T.eq(stand(a), -100 * G) T.eq(a.ns.Deckel.Differs(N), nil) T.eq(a.ns.Deckel.Due(N), -100 * G)
	end,
	["er übernimmt, was ich erlasse"] = function(T)
		local w, a, P = one()
		local m = challenge(T, w, a, P, "ttt") w:Run(20)
		if m.moves == 0 then a.ns.Play("ttt", "5") w:Run(5) end
		a.ns.OnGameMessage("WHISPER", N, { "F", m.id, "1" })
		T.eq(stand(a), 50 * G)
		a.ns.Deckel.Settle(N, 20 * G, "e") w:Run(20)
		T.eq(stand(a), 30 * G) T.eq(a.ns.Deckel.Differs(N), nil) T.ok(a.ns.Deckel.Get(N).ok)
	end,
	["Handel"] = function(T)
		local w, a, P = one()
		a.ns.Deckel.Game(N, "x1", "ttt", -150 * G) P.Say(150 * G) w:Run(3)
		P.TradeOpen() T.eq(a.ns.Trade.now.who, N) P.TradeSet(0, 100 * G) T.eq(a.ns.Trade.now.give, 100 * G)
		P.TradeClose(true) w:Run(5) T.eq(stand(a), -50 * G)
		w:Run(30) T.eq(a.ns.Deckel.Differs(N), nil, "er hat genauso gezählt")
		P.TradeOpen() P.TradeSet(0, 100 * G) P.TradeClose(false) w:Run(8) T.eq(stand(a), -50 * G)
		P.TradeOpen() P.TradeSet(0, 50 * G) a.ns.Trade.Count(false) P.TradeClose(true) w:Run(30)
		T.eq(stand(a), -50 * G) T.eq(a.ns.Deckel.Differs(N), nil)
		T.eq(a.ns.Trade.api, a.ns.Trade.real)
	end,
	["ein echter Handel geht vor"] = function(T)
		local w, a, P, b = one()
		b.ns.Deckel.Game("Anna", "p1", "ttt", 50 * G)
		a.ns.Deckel.Game("Bert", "p1", "ttt", -50 * G) a.ns.Deckel.Game(N, "x1", "ttt", -50 * G) P.Say(50 * G) w:Run(2)
		P.TradeOpen() P.TradeSet(0, 50 * G)
		a.npc, a.give, a.get = { "Bert" }, 20 * G, 0
		a:Event("TRADE_SHOW") T.eq(a.ns.Trade.now.who, "Bert")
		P.TradeClose(true) T.eq(a.ns.Trade.now.who, "Bert", "der gespielte rührt den echten nicht an")
		a:Event("TRADE_ACCEPT_UPDATE", 1, 1) a:Event("UI_INFO_MESSAGE", 1, "Handel abgeschlossen.") a:Event("TRADE_CLOSED") w:Run(5)
		T.eq(a.ns.Deckel.Get("Bert").b, -30 * G) T.eq(stand(a), -50 * G)
	end,
	["aufräumen"] = function(T)
		local w, a, P = one()
		challenge(T, w, a, P, "ttt") P.Challenge("vier", nil, 500) a.ns.Invite("dame", N, nil, 500) a.ns.SendChat(N, "hallo")
		P.Stop()
		local function none(t) for k, v in pairs(t) do T.ok(k ~= N and not (type(v) == "table" and (v.opp == N or v.from == N or v.to == N)), tostring(k)) end end
		none(a.ns.players) none(a.ns.matches) none(a.ns.incoming) none(a.ns.pending) none(a.ns.accepting) none(a.ns.Chats()) none(a.ns.Mine().tab)
		T.eq(a.ns.Deckel.Get(N), nil) T.ok(not a.ns.CanTalk(N)) w:Run(120)
		none(a.ns.players) none(a.ns.matches) none(a.ns.incoming) none(a.ns.Chats()) none(a.ns.Mine().tab)
		T.eq(P.on, false)
		P.Start() T.eq(stand(a), 0) challenge(T, w, a, P, "ttt")
	end,
	["keine Freundschaft mit ihm"] = function(T)
		local w, a, P = one()
		T.ok(a.ns.AddFriend("", N) ~= true) a.ns.Toggle("mute", N) a.ns.Toggle("block", N)
		T.eq(a.ns.Mine().friends[N], nil) T.eq(a.ns.Mine().mute[N], nil) T.eq(a.ns.Mine().block[N], nil) T.ok(a.ns.CanTalk(N))
	end,
	["ohne Testmodus gibt es ihn nicht"] = function(T)
		local w = W.New() local a = Client.New(w, "Anna", {}) w:Run(10)
		T.ok(not a.ns.CanTalk(N)) T.eq(a.ns.players[N], nil)
		a.ns.Probe2.Challenge("ttt", nil, 500) a.ns.Probe2.TradeOpen() w:Run(3)
		T.eq(next(a.ns.incoming), nil) T.eq(a.ns.Trade.now, nil)
	end,
}
