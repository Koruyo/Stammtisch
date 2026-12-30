-- Oberfläche zu Gold: Einsatz wählen, Einladung, Ergebnis, Deckel-Seite, Leiste am Handelsfenster, Testfenster
local W, Client = ...
local G = 10000
local N = "Testgobbo"

local function two(told)
	local w = W.New()
	local a, b = Client.New(w, "Anna", { ui = true }), Client.New(w, "Bert", {})
	w:Run(30)
	a.ns.db.opts.welcomed, a.ns.db.opts.fx, a.ns.db.opts.goldTold = true, false, told ~= false
	if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end
	a.ns.OpenPhone("apps") w:Run(2)
	return w, a, b, a.ns.UI
end
local function see(c, text, plain) for _, f in ipairs(c.frames) do if f._kind == "font" and f.text ~= "" and f:IsVisible() and (f.text == text or not plain and f.text:find(text, 1, true)) then return f end end end
local function click(T, c, text)
	local f = see(c, text, true)
	T.ok(f, "zu sehen: " .. text)
	while f and not f.scripts.OnClick do f = f.parent end
	T.ok(f and f.enabled, "anklickbar: " .. text)
	f.scripts.OnClick(f)
end
local function stand(c, name) local e = c.ns.Deckel.Get(name) return e and e.b or 0 end
local function debt(w, a, b, v)
	a.ns.Deckel.Game("Bert", "p1", "ttt", v * G) b.ns.Deckel.Game("Anna", "p1", "ttt", -v * G) w:Run(25)
end

return {
	["Startseite: Einsatz ist zuerst aus und geht mit der Einladung raus"] = function(T)
		local w, a, b, UI = two()
		UI.GoKey("ttt") w:Run(1)
		local r = UI.GameView.ttt.idle.row
		T.eq(r:Get(), nil) T.ok(see(a, "Gegner suchen", true))
		click(T, a, "Um Gold spielen") T.eq(r:Get(), 10) T.ok(see(a, "Suchen um 10 Silber", true))
		r.gold:SetText("50") r.silver:SetText("0") r.gold.typed()
		click(T, a, "Suchen um 50 Gold") w:Run(2)
		local _, inv = next(b.ns.incoming)
		T.ok(inv) T.eq(inv.stake, 5000)
		a.ns.CancelInvite("ttt") w:Run(1)
		UI.GoKey("vier") w:Run(1) UI.GoKey("ttt") w:Run(1)
		T.eq(r:Get(), nil, "wieder aus") r:Set(true) T.eq(r:Get(), 10, "und wieder bei 10 Silber")
		T.eq(UI.GameView.flug.idle.row, nil) T.eq(UI.GameView.schiff.idle.row, nil)
	end,
	["Startseite: Plus und Minus an Gold und Silber"] = function(T)
		local w, a, b, UI = two()
		UI.GoKey("ttt") w:Run(1)
		local r = UI.GameView.ttt.idle.row
		local function hit(k, d) local x = r.step[k][d] T.ok(x:IsVisible(), k .. d) x.scripts.OnClick(x) end
		T.ok(not r.step.gold[1]:IsVisible(), "ohne Haken keine Knöpfe") T.ok(see(a, "Um Gold spielen", true))
		r:Set(true) T.ok(see(a, "Suchen um 10 Silber", true)) T.eq(r.gold:GetText(), "0") T.eq(r.silver:GetText(), "10")
		hit("silver", 1) T.ok(see(a, "Suchen um 20 Silber", true)) hit("silver", -1) hit("silver", -1) T.eq(r:Get(), 10)
		hit("gold", 1) T.ok(see(a, "Suchen um 1 Gold 10 Silber", true)) T.eq(r.gold:GetText(), "1") T.eq(r.silver:GetText(), "10")
		for i = 1, 9 do hit("silver", 1) end T.eq(r:Get(), 200) T.eq(r.gold:GetText(), "2") T.eq(r.silver:GetText(), "0")
		hit("gold", -1) hit("gold", -1) T.eq(r:Get(), 10)
		r.gold:SetText("1234") r.gold.typed() hit("gold", 1) T.eq(r:Get(), 123510, "eingetippt und weitergezählt")
		r.gold:SetText("") r.gold.typed() T.eq(r:Get(), 10, "leer zählt als null") r.gold.scripts.OnEditFocusLost(r.gold) T.eq(r.gold:GetText(), "0")
		r.silver:SetText("50") r.silver.typed() click(T, a, "Suchen um 50 Silber") w:Run(2)
		local id, inv = next(b.ns.incoming) T.eq(inv.stake, 50) T.eq(inv.game, "ttt")
		T.ok(b.ns.Accept(id, true)) w:Run(40) local m = a.ns.matches.ttt T.ok(m) T.ok(see(a, "50 Silber", true))
		if not a.ns.MyTurn(m) then b.ns.Play("ttt", "1") w:Run(3) end
		a.ns.Play("ttt", "5") w:Run(3) b.ns.Play("ttt", "2") w:Run(3)
		b.ns.Forfeit("ttt") w:Run(4) T.eq(stand(a, "Bert"), 5000) T.eq(stand(b, "Anna"), -5000)
		T.ok(see(a, "50 Silber kommen auf den Deckel")) T.ok(see(a, "Revanche um 50 Silber", true))
	end,
	["Der Haken geht nur links wieder aus, daneben klicken ändert nichts"] = function(T)
		local w, a, b, UI = two()
		UI.GoKey("ttt") w:Run(1)
		local r = UI.GameView.ttt.idle.row
		T.eq(r.inset or 0, 0) r:Set(true) T.ok(r.inset > r:GetWidth() / 2) r:Set(false) T.eq(r.inset, 0)
	end,
	["Startseite: unlesbarer Betrag lädt niemanden ein"] = function(T)
		local w, a, b, UI = two()
		UI.GoKey("ttt") w:Run(1)
		local r = UI.GameView.ttt.idle.row
		r:Set(true) r.gold:SetText("0") r.silver:SetText("0") r.silver.typed()
		T.eq(r:Get(), false)
		click(T, a, "Gegner suchen") w:Run(2)
		T.eq(next(b.ns.incoming), nil) T.eq(a.ns.pending.ttt, nil)
	end,
	["der Hinweis kommt einmal vor der ersten Einladung"] = function(T)
		local w, a, b, UI = two(false)
		UI.GoKey("ttt") w:Run(1)
		UI.GameView.ttt.idle.row:Set(true)
		click(T, a, "Suchen um 10 Silber") w:Run(1)
		T.eq(a.ns.pending.ttt, nil, "erst lesen") T.ok(see(a, "Das Addon zählt nur mit"))
		click(T, a, "Verstanden") w:Run(1)
		T.ok(a.ns.pending.ttt) T.ok(a.ns.db.opts.goldTold)
	end,
	["Chat: Einsatz über dem Raster, zwei Spiele gehen nicht um Gold"] = function(T)
		local w, a, b, UI = two()
		UI.GoKey("chat") UI.OpenChat("Bert") w:Run(1)
		local g = UI.talk.games
		g:Show()
		T.eq(g.row:Get(), nil) T.ok(g.b.flug.enabled)
		g.row:Set(true) g.row:Put(2500)
		T.ok(not g.b.flug.enabled) T.ok(not g.b.schiff.enabled) T.ok(g.b.vier.enabled)
		g.b.vier.scripts.OnClick(g.b.vier) w:Run(2)
		local _, inv = next(b.ns.incoming)
		T.ok(inv) T.eq(inv.stake, 2500) T.eq(inv.game, "vier")
		g:Show() T.eq(g.row:Get(), nil) T.ok(g.b.flug.enabled)
	end,
	["Banner zeigt den Einsatz und nimmt an"] = function(T)
		local w, a, b = two()
		b.ns.Invite("vier", "Anna", nil, 5000) w:Run(2)
		T.ok(see(a, "Vier gewinnt um 50 Gold"))
		local t = a.env.StammtischToast
		t.yes.scripts.OnClick(t.yes) w:Run(40)
		T.ok(a.ns.matches.vier) T.eq(a.ns.matches.vier.stake, 5000) T.ok(see(a, "50 Gold"))
	end,
	["Einladung antippen fragt nach, Annehmen und Ablehnen gehen"] = function(T)
		local w, a, b = two()
		debt(w, a, b, 30)
		for i, how in ipairs({ "Annehmen", "Ablehnen" }) do -- wer abgelehnt wurde, darf erst später wieder fragen
			local game = i == 1 and "ttt" or "vier"
			b.ns.Invite(game, "Anna", nil, 5000) w:Run(2)
			T.eq(a.ns.Accept((next(a.ns.incoming))), nil) w:Run(1)
			T.ok(see(a, "Bert fordert dich", true)) T.ok(see(a, "Bert schuldet dir 30 Gold"))
			click(T, a, how) w:Run(i == 2 and 3 or 40)
			T.eq(next(a.ns.incoming), nil) T.eq(see(a, "Bert fordert dich", true), nil)
			T.eq(a.ns.matches[game] ~= nil, i == 1)
		end
	end,
	["zurückgezogene Einladung schließt das Blatt"] = function(T)
		local w, a, b = two()
		b.ns.Invite("ttt", "Anna", nil, 5000) w:Run(2) a.ns.Accept((next(a.ns.incoming))) w:Run(1)
		T.ok(see(a, "Bert fordert dich", true))
		b.ns.CancelInvite("ttt") w:Run(2)
		T.eq(see(a, "Bert fordert dich", true), nil)
	end,
	["Ergebnis nennt Einsatz, Stand und Revanche"] = function(T)
		local w, a, b = two()
		debt(w, a, b, 100)
		a.ns.Invite("ttt", "Bert", nil, 5000) w:Run(2) b.ns.Accept((next(b.ns.incoming)), true) w:Run(40)
		local m = a.ns.matches.ttt
		if not a.ns.MyTurn(m) then b.ns.Play("ttt", "1") w:Run(3) end
		a.ns.Play("ttt", "5") w:Run(3) b.ns.Play("ttt", "2") w:Run(3)
		b.ns.Forfeit("ttt") w:Run(4)
		T.eq(m.result, 1)
		T.ok(see(a, "50 Gold kommen auf den Deckel")) T.ok(see(a, "Bert schuldet dir jetzt 150 Gold")) T.ok(see(a, "Revanche um 50 Gold", true))
	end,
	["Einstellungen: aus und Höchsteinsatz"] = function(T)
		local w, a, b, UI = two()
		UI.OpenSettings() w:Run(1)
		click(T, a, "Gold") w:Run(1)
		T.ok(see(a, "Höchsteinsatz", true)) T.ok(see(a, "100 Gold", true))
		click(T, a, "Goldspiele erlauben") T.eq(a.ns.db.opts.goldOn, false)
	end,

	---------------------------------------------------------------- Deckel
	["Deckel-Seite: Summen, Zeilen, leer"] = function(T)
		local w, a, b, UI = two()
		a.env.SlashCmdList.STAMMTISCH("deckel") w:Run(1)
		T.eq(UI.CurrentKey(), "deckel") T.ok(see(a, "Alles bezahlt.", true))
		debt(w, a, b, 150) a.ns.Deckel.Game("Cora", "p2", "ttt", -40 * G) w:Run(1)
		for _, s in ipairs({ "150 Gold", "40 Gold", "schuldet dir", "du schuldest" }) do T.ok(see(a, s, true), s) end
		T.eq(see(a, "Alles bezahlt.", true), nil)
		local e = a.ns.Deckel.Get("Bert") e.o, e.ok = 50 * G, true a.ns.Fire("DECKEL", "Bert")
		T.ok(see(a, "Du: 150, Bert: 50"))
		a.ns.Deckel.Game("Dora", "p3", "ttt", 20 * G + 5030) T.ok(see(a, "20 G 50 S 30 K", true), "krumme Beträge kurz") a.ns.Deckel.Settle("Dora", 21 * G, "e")
		UI.GoKey("apps") w:Run(1) T.ok(see(a, "Zahlen prüfen", true))
		e.o = 150 * G a.ns.Fire("DECKEL", "Bert") T.ok(see(a, "2 offen", true))
	end,
	["Karte: Teil bezahlt, Rest erlassen, immer mit Rückfrage"] = function(T)
		local w, a, b, UI = two()
		debt(w, a, b, 150)
		UI.OpenTab("Bert") w:Run(1)
		T.ok(see(a, "schuldet dir 150 Gold"))
		local k = UI.tabCard
		T.eq(k.gold:GetText(), "150") T.eq(k.silver:GetText(), "0") k.gold:SetText("100")
		click(T, a, "Bezahlt") T.eq(stand(a, "Bert"), 150 * G, "erst fragen")
		click(T, a, "Nein") T.eq(stand(a, "Bert"), 150 * G)
		click(T, a, "Bezahlt") click(T, a, "Ja") T.eq(stand(a, "Bert"), 50 * G) T.eq(k.gold:GetText(), "50")
		k.gold:SetText("quatsch") click(T, a, "Erlassen") T.eq(see(a, "Ja", true), nil)
		k.gold:SetText("49") k.silver:SetText("70") click(T, a, "Erlassen") click(T, a, "Ja") T.eq(stand(a, "Bert"), 3000) T.eq(k.gold:GetText(), "0") T.eq(k.silver:GetText(), "30")
		click(T, a, "Bezahlt") click(T, a, "Ja") T.eq(stand(a, "Bert"), 0)
		w:Run(30) T.eq(stand(b, "Anna"), 0, "kommt beim anderen an")
	end,
	["Karte: der Schuldner kann nichts streichen, aber bestätigen"] = function(T)
		local w, a, b, UI = two()
		debt(w, a, b, -50)
		UI.OpenTab("Bert") w:Run(1)
		T.ok(see(a, "du schuldest 50 Gold")) T.eq(see(a, "Bezahlt", true), nil) T.eq(see(a, "Erlassen", true), nil)
		local e = a.ns.Deckel.Get("Bert") e.o, e.ok = -100 * G, true a.ns.Fire("DECKEL", "Bert")
		click(T, a, "100 Gold bestätigen") T.eq(stand(a, "Bert"), -50 * G) click(T, a, "Ja") T.eq(stand(a, "Bert"), -100 * G)
	end,
	["Karte: Zähler ohne Ergebnis"] = function(T)
		local w, a, b, UI = two()
		a.ns.Deckel.Void("Bert") a.ns.Deckel.Void("Bert")
		UI.OpenTab("Bert") w:Run(1) T.ok(see(a, "2 Goldspiele ohne Ergebnis"))
	end,

	---------------------------------------------------------------- Handelsfenster
	["Leiste rechnet live mit und verschwindet wieder"] = function(T)
		local w, a, b = two()
		a.env.TradeFrame = a.env.CreateFrame("Frame", "TradeFrame", a.env.UIParent)
		debt(w, a, b, -150)
		a.npc = { "Bert" } a:Event("TRADE_SHOW") w:Run(1)
		T.ok(see(a, "Stammtisch-Deckel", true)) T.ok(see(a, "Du schuldest Bert", true)) T.ok(see(a, "150 Gold", true))
		a.give = 100 * G a:Event("PLAYER_TRADE_MONEY")
		T.ok(see(a, "100 Gold", true)) T.ok(see(a, "50 Gold", true))
		click(T, a, "zählt für den Deckel") T.eq(a.ns.Trade.now.counts, false) T.ok(see(a, "zählt nicht für den Deckel", true))
		a.give = 0 a:Event("TRADE_CLOSED") w:Run(1) T.eq(see(a, "Stammtisch-Deckel", true), nil)
	end,
	["Leiste beim Gläubiger ist nur Anzeige, ohne Deckel kommt keine"] = function(T)
		local w, a, b = two()
		a.env.TradeFrame = a.env.CreateFrame("Frame", "TradeFrame", a.env.UIParent)
		a.npc = { "Cora" } a:Event("TRADE_SHOW") w:Run(1) T.eq(see(a, "Stammtisch-Deckel", true), nil)
		a:Event("TRADE_CLOSED")
		debt(w, a, b, 150)
		a.npc = { "Bert" } a:Event("TRADE_SHOW") w:Run(1) T.ok(see(a, "Bert schuldet dir", true))
		local f = see(a, "zählt für den Deckel", true).parent
		f.scripts.OnClick(f) T.eq(a.ns.Trade.now.counts, true)
	end,

	---------------------------------------------------------------- Testfenster
	["Testfenster: Einladung, Stand, Handel, Schließen räumt auf"] = function(T)
		local w, a, b, UI = two()
		a.env.SlashCmdList.STAMMTISCH("goldtest") w:Run(1)
		local P, win = a.ns.Probe2, a.env.StammtischProbe
		T.ok(P.on) T.ok(see(a, "hier fließt kein Gold"))
		click(T, a, "Er fordert mich") w:Run(1)
		local id, inv = next(a.ns.incoming) T.ok(id) T.eq(inv.from, N) T.eq(inv.stake, 10) a.ns.Decline(id)
		click(T, a, "Ich fordere ihn") w:Run(1) T.ok(a.ns.pending.ttt) a.ns.CancelInvite("ttt")
		a.ns.Deckel.Game(N, "x1", "ttt", -150 * G) win.say:Put(15000) click(T, a, "Sagen") w:Run(2)
		T.eq(a.ns.Deckel.Get(N).o, -150 * G)
		click(T, a, "Handel öffnen") w:Run(1)
		T.ok(see(a, "Du schuldest " .. N, true))
		win.me:Put(10000) T.ok(see(a, "Danach noch offen", true)) T.eq(a.ns.Trade.now.give, 100 * G)
		click(T, a, "Abschließen") w:Run(4) T.eq(stand(a, N), -50 * G)
		click(T, a, "Handel öffnen") w:Run(1) win.me:Put(5000) click(T, a, "Abbrechen") w:Run(8) T.eq(stand(a, N), -50 * G)
		win:Hide() T.eq(P.on, false) T.eq(a.ns.Deckel.Get(N), nil) T.eq(next(a.ns.Mine().tab), nil)
	end,
	["Testfenster: geht auch, solange das Addon sich als 1.0.0 meldet"] = function(T)
		local w = W.New()
		local a = Client.New(w, "Anna", { ui = true, version = "1.0.0" })
		w:Run(30) a.ns.db.opts.goldTold, a.ns.db.opts.fx = true, false
		a.env.SlashCmdList.STAMMTISCH("goldtest") w:Run(1)
		click(T, a, "Ich fordere ihn") w:Run(5) T.ok(a.ns.matches.ttt) T.eq(a.ns.matches.ttt.stake, 10)
		a.ns.Forfeit("ttt") w:Run(2) a.ns.CloseMatch("ttt")
		click(T, a, "Er fordert mich") w:Run(1)
		T.ok(a.ns.Accept((next(a.ns.incoming)), true)) w:Run(5) T.ok(a.ns.matches.ttt)
		for _, m in ipairs(w.sent) do T.ok(not m.text:find(N, 1, true) and m.to ~= N, "nichts geht raus") end
	end,
	["Testfenster: Verhalten umstellen"] = function(T)
		local w, a = two()
		a.env.SlashCmdList.STAMMTISCH("goldtest") w:Run(1)
		click(T, a, "lehnt ab") T.eq(a.ns.Probe2.mood, "no")
		click(T, a, "verschwindet") T.eq(a.ns.Probe2.mood, "gone")
		click(T, a, "spielt mit") T.eq(a.ns.Probe2.mood, "play")
	end,
}
