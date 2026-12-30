-- Grundlage: zwei Clients reden miteinander, auch 1.1 mit 1.0
local W, Client = ...

local function partie(T, w, a, b)
	w:Run(30)
	T.ok(a.ns.players["Bert"], "Anna sieht Bert")
	T.ok(b.ns.players["Anna"], "Bert sieht Anna")
	a.ns.Invite("ttt", "Bert") w:Run(3)
	local id = next(b.ns.incoming)
	T.ok(id, "Einladung kam an")
	b.ns.Accept(id) w:Run(40) -- Auswürfeln läuft von selbst ab
	local ma, mb = a.ns.matches.ttt, b.ns.matches.ttt
	T.eq(ma.state, "play") T.eq(mb.state, "play")
	T.eq(ma.roll, nil) T.eq(mb.roll, nil)
	T.eq(ma.beg, 3 - mb.beg)
	-- abwechselnd ziehen: der Beginner füllt die oberste Reihe
	local first, second = a, b
	if ma.beg == 2 then first, second = b, a end
	for i = 1, 3 do
		T.ok(first.ns.Play("ttt", tostring(i)), "Zug " .. i) w:Run(4)
		if i < 3 then T.ok(second.ns.Play("ttt", tostring(i + 3)), "Gegenzug " .. i) w:Run(4) end
	end
	T.eq(first.ns.matches.ttt.result, 1)
	T.eq(second.ns.matches.ttt.result, -1)
end

return {
	["zwei Clients spielen Tic Tac Toe zu Ende"] = function(T)
		local w = W.New()
		partie(T, w, Client.New(w, "Anna", {}), Client.New(w, "Bert", {}))
	end,
	["1.1 und 1.0 finden sich"] = function(T)
		local w = W.New()
		partie(T, w, Client.New(w, "Anna", {}), Client.New(w, "Bert", { tag = "v1.0.0" }))
	end,
	["Kampf hält Nachrichten fest, danach kommen sie an"] = function(T)
		local w = W.New()
		local a, b = Client.New(w, "Anna", {}), Client.New(w, "Bert", {})
		w:Run(30)
		w.lock = true
		a.ns.Invite("ttt", "Bert") w:Run(20)
		T.eq(next(b.ns.incoming), nil)
		w.lock = false w:Run(5)
		T.ok(next(b.ns.incoming))
	end,
	["neu laden behält die Daten und beendet die Partie"] = function(T)
		local w = W.New()
		local a, b = Client.New(w, "Anna", {}), Client.New(w, "Bert", {})
		w:Run(30)
		a.ns.Invite("ttt", "Bert") w:Run(3)
		b.ns.Accept((next(b.ns.incoming))) w:Run(40)
		b.ns.db.opts.statusText = "bin da"
		b:Reload() w:Run(30)
		T.eq(b.ns.db.opts.statusText, "bin da")
		T.eq(a.ns.matches.ttt.state, "over")
		T.eq(a.ns.matches.ttt.result, nil)
	end,
}
