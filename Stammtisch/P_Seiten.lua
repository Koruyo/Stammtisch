-- Stammtisch – Gruppenspiele – Seiten: Auswahl in den Apps, Einrichten, Lobby, Einladung oben im Bild
local _, main = ...
local ns, M = main.P, main.UI
local UI, E = ns.UI, ns.E
local S = E.S
local W, H = M.W, M.H
local C = M.C
local MODE = { death = { { 100, "Ab 100" }, { 1000, "Ab 1000" } }, meier = { { 3, "3 Leben" }, { 5, "5 Leben" } }, roul = { { 3, "3 Runden" }, { 5, "5" }, { 10, "10" } } }
local ABOUT = {
	death = "Würfelt reihum. Das Ergebnis ist die neue Obergrenze. Wer eine 1 würfelt, ist raus.",
	meier = "Zwei Würfel unterm Becher. Sag etwas Höheres an, ob es stimmt oder nicht. Wer auffliegt, verliert ein Leben.",
	arena = "Plant zwei Schritte im Geheimen und schubst euch in die Lava. Glühende Platten versinken nach dem Zug.",
	spur = "Jeder Drache zieht eine Feuerspur. Drei Schritte je Zug, ein Sprung je Runde. Wer ins Feuer fliegt, ist raus.",
	rallye = "Alle legen zugleich eine Karte. Gleiches Tempo kracht zusammen. Wer zuerst Feld 24 erreicht, gewinnt.",
	roul = "Wer eröffnet, ist die Bank und dreht. Alle anderen setzen je Drehung einen Chip auf ein Feld.",
}
local function modeText(g, m) for _, o in ipairs(MODE[g] or {}) do if o[1] == m then return tonumber(o[2]) and o[2] .. " Runden" or o[2] end end end
local function pickMode(g) return MODE[g] and (ns.db.modes[g] or MODE[g][1][1]) or nil end
local room, pages, cur, ask, home = nil, {}, nil, nil, nil
local setup = { game = "death" }
UI.main = M

-- muss ich in der Runde gerade etwas tun?
function ns.NeedsMe()
	local r = ns.round
	local R = r and r.R
	if not R or r.state ~= "play" or not R.alive[r.me] then return false end
	if r.game == "death" then return R.turn == r.me end
	if r.game == "roul" then
		if not R.bet then return false end
		local real, open = E.games.roul.State(R)
		if r.me == 1 then return real > 0 and open == 0 end
		return not R.bet[r.me]
	end
	if R.phase == "act" then return R.actor == r.me end
	return R.phase == "seal" and S.Needs(R, r.me) and not ns.Sealing()
end
function ns.OpenInvites() local n = 0 for _, v in pairs(ns.invites) do if not v.no then n = n + 1 end end return n end
function UI.RoomShown() return room ~= nil and room:IsShown() and M.PhoneShown() end
function UI.TableShown() return UI.RoomShown() and cur == "tisch" end

---------------------------------------------------------------- Der Raum: liegt über den Seiten, wie eine Unterhaltung
function UI.Page(name)
	local p = UI.Frame(room, W, H)
	p:SetPoint("TOPLEFT")
	p:Hide()
	pages[name] = p
	return p
end
function UI.Head(p, title)
	p.title = M.Text(p, 17, title, C.white, M.DISPLAY, "LEFT") p.title:SetPoint("LEFT", p, "TOPLEFT", 49, -43)
	function p:Title(t, w) p.title:SetText(t) M.Fit(p.title, w or 190, 17, M.DISPLAY, 11) end
	p:Title(title)
end
function UI.Go(name)
	local r = ns.round
	M.room = r and r.game or setup.game
	if cur == name then if pages[name].OnOpen then pages[name]:OnOpen() end return end
	if cur then pages[cur]:Hide() end
	cur = name
	local p = pages[name]
	if p.OnOpen then p:OnOpen() end
	p:Show()
	if room:IsShown() then UI.Tween("page", 0.22, function(k) p:SetAlpha(k) end) else p:SetAlpha(1) end
end
local function target()
	local r = ns.round
	return not r and "wahl" or (r.state == "play" or r.state == "over") and "tisch" or "lobby"
end
local function slide(v)
	room:SetPoint("TOPLEFT", (1 - v) * W, 0)
	if main.Style().glass then M.Cover(v) end
end
function UI.OpenRoom()
	M.CloseSheets()
	M.CloseChat(true)
	UI.Go(target())
	if ask then ask:Hide() end
	if room:IsShown() and not room.leaving then return end
	room.leaving = nil
	room:Show()
	M.Tween("room", 0.32, 0, 1, slide, "out")
	M.Badges()
end
function M.CloseRoom(instant)
	if not room or not room:IsShown() or (room.leaving and not instant) then return end
	M.room = nil
	local function gone() room.leaving = nil room:Hide() M.Cover(0) M.Badges() end
	if instant then M.Stop("room") slide(0) gone() return end
	room.leaving = true
	M.Tween("room", 0.24, 1, 0, slide, "out", gone)
end
local function buildRoom()
	room = UI.Frame(M.screen, W, H)
	room:SetPoint("TOPLEFT", W, 0)
	room:SetFrameLevel(M.screen:GetFrameLevel() + 95)
	room:EnableMouse(true)
	room:EnableMouseWheel(true)
	room:SetScript("OnMouseWheel", function() end)
	room:Hide()
	local base = M.Tex(room, nil, "BACKGROUND", -6) base:SetAllPoints()
	local shade = M.Tex(room, nil, "BACKGROUND", -5, 0, 0, 0, 0) shade:SetAllPoints()
	M.OnStyle(function(s)
		main.SetBackground(base, "style")
		base:SetShown(not s.glass) shade:SetShown(not s.glass)
		shade:SetVertexColor(0, 0, 0, 0.30)
	end)
	local grip = M.Grip(room, room:GetFrameLevel()) grip:SetPoint("TOPLEFT") grip:SetPoint("BOTTOMRIGHT", room, "TOPRIGHT", 0, -62)
	local back = M.Button(room, 32, 34, nil, "glass", "back", function() M.CloseRoom() end)
	back:SetPoint("TOPLEFT", 9, -27)
	back:SetFrameLevel(room:GetFrameLevel() + 20)
end

---------------------------------------------------------------- Auswahl in den Apps
local function buildHome()
	local p = M.NewPage("party", "Gruppenspiele")
	home = p
	local faces = {}
	for i, id in ipairs(E.ORDER) do
		local G = E.games[id]
		local TW, TH = 124, 108
		local b = UI.Frame(p, TW, TH, "Button")
		b:SetPoint("TOPLEFT", 16 + (i - 1) % 2 * (TW + 8), -62 - math.floor((i - 1) / 2) * (TH + 7))
		local face = UI.Frame(b, TW, TH) face:SetPoint("TOP")
		faces[i] = face
		M.Slice(face, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
		local g = M.Tex(face, "glow", "BORDER") g:SetBlendMode("ADD") g:SetSize(104, 100) g:SetPoint("CENTER", 0, 17)
		M.OnStyle(function(s) g:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], 0.42) end)
		local ic = M.Icon(face, 48, id) ic:SetPoint("CENTER", 0, 17)
		local n = M.Text(face, 13, G.name, C.white, M.DISPLAY) M.Fit(n, TW - 14, 13, M.DISPLAY) n:SetPoint("CENTER", face, "BOTTOM", 0, 28)
		local s = M.Text(face, 11, G.min .. " bis " .. G.max .. " Spieler", M.hex("c9b48c")) s:SetPoint("CENTER", face, "BOTTOM", 0, 13)
		b:SetScript("OnEnter", function() M.Tween("party" .. i, 0.2, 1, 1.1, function(v) ic:SetSize(48 * v, 48 * v) end, "back") end)
		b:SetScript("OnLeave", function() M.Tween("party" .. i, 0.2, 1.1, 1, function(v) ic:SetSize(48 * v, 48 * v) end) face:SetPoint("TOP", 0, 0) end)
		b:SetScript("OnMouseDown", function() face:SetPoint("TOP", 0, -3) end)
		b:SetScript("OnMouseUp", function() face:SetPoint("TOP", 0, 0) end)
		b:SetScript("OnClick", function()
			main.Sound("tap")
			if main.P.round then UI.OpenRoom() return end
			setup.game = id
			UI.OpenRoom()
		end)
		M.Glint(b, face, function(x, y) ic:SetPoint("CENTER", x, 17 + y) end)
	end
	-- unten: Hinweis, laufende Runde oder offene Einladung
	local card = M.Panel(p, W - 32, 84, 11, 0.3) card:SetPoint("TOP", 0, -412)
	local ic = M.Icon(card, 38, "party") ic:SetPoint("TOPLEFT", 11, -10)
	local a = M.Text(card, 13, "", C.gold, M.DISPLAY, "LEFT") a:SetPoint("TOPLEFT", 58, -11)
	local b = M.Text(card, 11.5, "", C.white, M.TEXT, "LEFT") b:SetPoint("TOPLEFT", 58, -28) b:SetWordWrap(true)
	local half = (W - 32 - 30) / 2
	local yes = M.Button(card, half, 30, "Zusagen", "green", nil, function() ns.Join(card.id) UI.OpenRoom() end, 12) yes:SetPoint("BOTTOMRIGHT", -10, 9)
	local no = M.Button(card, half, 30, "Ablehnen", "red", nil, function() ns.Decline(card.id) end, 12) no:SetPoint("BOTTOMLEFT", 10, 9)
	local go = M.Button(card, W - 52, 30, "Zurück zur Runde", "gold", nil, function() UI.OpenRoom() end, 12) go:SetPoint("BOTTOM", 0, 9)
	function p:Draw()
		local n, r, inv = #(ns.Group()), ns.round, nil
		for _, x in pairs(ns.invites) do if not x.no and (not inv or x.t > inv.t) then inv = x end end
		if r then inv = nil end
		card.id = inv and inv.id
		yes:SetShown(inv ~= nil) no:SetShown(inv ~= nil) go:SetShown(r ~= nil)
		ic:Set(r and r.game or inv and inv.game or "party")
		a:SetText(r and E.games[r.game].name or inv and E.games[inv.game].name or n > 1 and (n == 2 and "Ihr seid zu zweit" or "Ihr seid zu " .. n) or "Allein unterwegs?")
		M.Fit(a, W - 32 - 70, 13, M.DISPLAY)
		b:SetWidth(W - 32 - 70)
		b:SetText(r and (ns.NeedsMe() and "Du bist dran" or r.state == "over" and "Ergebnis steht fest" or r.state == "play" and "Runde läuft" or "Lobby ist offen") or inv and ns.First(inv.from) .. " lädt dich ein"
			or n > 1 and "Tippe ein Spiel an und eröffne eine Runde für die Gruppe." or "Für echte Runden brauchst du eine Gruppe. Üben gegen Gobbos geht immer.")
	end
	function p:OnOpen() p:Draw() M.PopIn("party", faces) end
end

---------------------------------------------------------------- Spiel einrichten
local function buildSetup()
	local p = UI.Page("wahl")
	UI.Head(p, "Neue Runde")
	local top = UI.Card(p, 256, 124) top:SetPoint("TOP", 0, -68)
	local tile = M.Icon(top, 46, "death") tile:SetPoint("TOPLEFT", 13, -12)
	local name = UI.Text(top, 16, "", "titel", true, "LEFT") name:SetPoint("TOPLEFT", 70, -17)
	local cnt = UI.Text(top, 12, "", "neben", false, "LEFT") cnt:SetPoint("TOPLEFT", 70, -38)
	local rule = UI.Text(top, 12, "", "text", false, "LEFT") rule:SetPoint("TOPLEFT", 14, -67) rule:SetWidth(230) rule:SetWordWrap(true)
	local seg = {}
	for id, l in pairs(MODE) do
		local t = {}
		for i, o in ipairs(l) do t[i] = o[2] end
		seg[id] = M.Segment(p, 256, 34, t, function(i) ns.db.modes[id] = l[i][1] end)
		seg[id]:SetPoint("TOP", 0, -202)
	end
	local open = UI.Button(p, 256, 48, "Runde eröffnen", "blau", function() ns.Open(setup.game, pickMode(setup.game)) end, "leute", 16)
	local why = UI.Text(p, 11.5, "", "neben")
	local card = UI.Card(p, 256, 192)
	local g = M.Icon(card, 32, "bot") g:SetPoint("TOPLEFT", 13, -11)
	local gt = UI.Text(card, 14, "", "titel", true, "LEFT") gt:SetPoint("TOPLEFT", 54, -19) UI.Fit(gt, "Üben gegen Gobbos", 190)
	local lev = M.Segment(card, 230, 32, { "Leicht", "Schwer" }, function(i) ns.db.level = i end) lev:SetPoint("TOP", 0, -53)
	local lt = UI.Text(card, 13, "Gegner", "text", false, "LEFT") lt:SetPoint("LEFT", card, "TOPLEFT", 16, -112)
	local num = UI.Text(card, 17, "", "titel", true) num:SetPoint("CENTER", card, "TOPLEFT", 178, -112)
	local function range() local G = E.games[setup.game] return G.min - 1, G.max - 1 end
	local function count(d) local a, b = range() ns.db.count = math.max(a, math.min(b, math.max(a, math.min(b, ns.db.count)) + d)) num:SetText(ns.db.count) end
	local less = M.Button(card, 34, 34, nil, "glass", "minus", function() count(-1) end) less:SetPoint("CENTER", card, "TOPLEFT", 136, -112)
	local more = M.Button(card, 34, 34, nil, "glass", "plus", function() count(1) end) more:SetPoint("CENTER", card, "TOPLEFT", 220, -112)
	local go = UI.Button(card, 230, 42, "Üben starten", "glas", function() ns.Practice(setup.game, pickMode(setup.game), ns.db.level == 2, ns.db.count) end, nil, 14) go:SetPoint("BOTTOM", 0, 12)
	function p:OnOpen()
		local id = setup.game
		local G = E.games[id]
		tile:Set(id)
		UI.Fit(name, G.name, 174) cnt:SetText(G.min .. " bis " .. G.max .. " Spieler")
		rule:SetText(ABOUT[id])
		for k, s in pairs(seg) do s:SetShown(k == id) end
		if MODE[id] then for i, o in ipairs(MODE[id]) do if o[1] == pickMode(id) then seg[id]:Select(i, true) end end end
		local y = MODE[id] and -248 or -206
		open:SetPoint("TOP", 0, y) why:SetPoint("TOP", 0, y - 54) card:SetPoint("TOP", 0, y - 78)
		lev:Select(ns.db.level, true)
		count(0)
		local n = #(ns.Group())
		open:On(n > 1 and not ns.Busy(true))
		why:SetText(n == 2 and "Lädt deinen Mitspieler ein" or n > 1 and "Lädt alle " .. n - 1 .. " anderen in der Gruppe ein" or "Dafür brauchst du eine Gruppe")
	end
end

---------------------------------------------------------------- Lobby
local function buildLobby()
	local p = UI.Page("lobby")
	UI.Head(p, "Lobby")
	local card = UI.Card(p, 256, 60) card:SetPoint("TOP", 0, -68)
	local tile = M.Icon(card, 40, "death") tile:SetPoint("LEFT", 12, 0)
	local a = UI.Text(card, 14, "", "titel", true, "LEFT") a:SetPoint("TOPLEFT", 62, -13)
	local b = UI.Text(card, 11.5, "", "neben", false, "LEFT") b:SetPoint("TOPLEFT", 62, -33)
	local rows = {}
	for i = 1, 20 do
		local r = UI.Card(p, 125, 31, 15, "karte2", "Button")
		r:SetPoint("TOPLEFT", 16 + (i - 1) % 2 * 131, -138 - math.floor((i - 1) / 2) * 35)
		r.face = UI.Face(r, 24) r.face:SetPoint("LEFT", 5, 0)
		r.t = UI.Text(r, 12.5, "", "text", false, "LEFT") r.t:SetPoint("LEFT", 34, 0)
		r.ok = M.Tex(r, "i_check", "OVERLAY") r.ok:SetSize(13, 13) r.ok:SetVertexColor(0.25, 0.80, 0.42, 1) r.ok:SetPoint("RIGHT", -9, 0)
		r.crown = M.Tex(r, "i_crown", "OVERLAY") r.crown:SetSize(14, 14) r.crown:SetVertexColor(1, 0.76, 0.24, 1) r.crown:SetPoint("RIGHT", -9, 0)
		r:SetScript("OnClick", function() if r.name and r.can then ns.Remove(r.name) end end)
		rows[i] = r
	end
	local hint = UI.Text(p, 12, "", "neben") hint:SetPoint("BOTTOM", 0, 78) hint:SetWidth(250) hint:SetWordWrap(true)
	local go = UI.Button(p, 124, 44, "Starten", "gruen", function() ns.Start() end) go:SetPoint("BOTTOMRIGHT", -16, 24)
	local out = UI.Button(p, 124, 44, "Verlassen", "rot", function() ns.Leave() end) out:SetPoint("BOTTOMLEFT", 16, 24)
	local wide = UI.Button(p, 256, 44, "Verlassen", "rot", function() ns.Leave() end) wide:SetPoint("BOTTOM", 0, 24)
	function p:OnOpen()
		local r = ns.round
		if not r or r.state == "play" or r.state == "over" then return end
		local G = E.games[r.game]
		tile:Set(r.game)
		p:Title(r.state == "start" and "Gleich geht's los" or r.state == "join" and "Beitreten" or "Lobby", 220)
		UI.Fit(a, G.name, 184)
		b:SetText((modeText(r.game, r.mode) and modeText(r.game, r.mode) .. ", " or "") .. (r.state == "join" and "verbinde" or #r.names .. " Spieler"))
		for i, w in ipairs(rows) do
			local n = r.names[i]
			w:SetShown(n ~= nil and r.state ~= "join")
			if n then
				w.face:Set(n) UI.Fit(w.t, ns.First(n), 66)
				w.name, w.can = n, r.host and i > 1 and r.state == "lobby"
				w.crown:SetShown(i == 1) w.ok:SetShown(i > 1 and r.ready ~= nil and r.ready[i] == true)
			end
		end
		hint:SetText(r.state == "join" and "Warte auf " .. ns.First(r.hostName) or r.state == "start" and "Alle bestätigen gerade den Start"
			or r.host and (#r.names < G.min and "Warte auf Mitspieler. Es fehlt noch mindestens einer." or "Tippe auf einen Namen, um ihn von der Liste zu nehmen") or not r.host and ns.First(r.hostName) .. " startet die Runde" or "")
		go:SetShown(r.host == true) out:SetShown(r.host == true) wide:SetShown(not r.host)
		go:On(r.state == "lobby" and #r.names >= G.min)
	end
end

---------------------------------------------------------------- Einladung oben auf dem Bildschirm
local function buildAsk()
	ask = CreateFrame("Frame", "StammtischRunde", UIParent)
	ask:SetSize(376, 76)
	ask:SetFrameStrata("DIALOG")
	ask:EnableMouse(true)
	ask:Hide()
	M.Slice(ask, 34, C.black, 0.55, "BACKGROUND", -2, -14, -10, -14, -20, "shadow")
	M.Slice(ask, 11, M.hex("1b1d2a"), 0.96, "BACKGROUND", 1)
	local ic = M.Icon(ask, 44, "party") ic:SetPoint("LEFT", 15, 0)
	local a = M.Text(ask, 14, "", C.white, M.TEXT, "LEFT") a:SetPoint("TOPLEFT", 70, -17)
	local b = M.Text(ask, 12, "", C.gold, M.TEXT, "LEFT") b:SetPoint("TOPLEFT", 70, -38)
	local yes = M.Button(ask, 42, 42, nil, "green", "check", function() local id = ask.id ask:Hide() ns.Join(id) UI.Open() end) yes:SetPoint("RIGHT", -60, 0)
	local no = M.Button(ask, 42, 42, nil, "red", "close", function() ask:Hide() ns.Decline(ask.id) end) no:SetPoint("RIGHT", -13, 0)
	ns.On("INVITE", function(v)
		M.Badges()
		if main.Muted(main.Full(v.from) or v.from) or main.InCombat() and main.db.opts.combatHide then return end
		if M.PhoneShown() and M.CurrentKey() == "party" and not UI.RoomShown() then main.Sound("notify") return end -- dort steht sie schon
		ask.id = v.id
		ic:Set(v.game)
		a:SetText(ns.First(v.from) .. " lädt die Gruppe ein") M.Fit(a, 196, 14)
		b:SetText(E.games[v.game].name .. (modeText(v.game, v.mode) and ", " .. modeText(v.game, v.mode) or "")) M.Fit(b, 196, 12)
		ask:Show()
		main.Sound("notify")
		local top = StammtischToast:IsShown() and -174 or -90
		M.Tween("runde", 0.35, 0, 1, function(k) ask:SetAlpha(math.min(1, k)) ask:SetPoint("TOP", UIParent, "TOP", 0, top + (1 - k) * 70) end, "back")
	end)
	ns.On("ROUND", function() if ask:IsShown() and (not ns.invites[ask.id] or ns.Busy(true)) then ask:Hide() end end)
end

---------------------------------------------------------------- Zusammenspiel mit dem Handy
function UI.Open()
	main.OpenPhone("party")
	UI.OpenRoom()
end
ns.On("ROUND", function()
	if not room then return end
	local r = ns.round
	if home:IsVisible() then home:Draw() end
	if r then
		if UI.RoomShown() then UI.Go(target())
		elseif r ~= room.known and M.PhoneShown() and M.CurrentKey() == "party" then UI.OpenRoom() end
	elseif UI.RoomShown() and cur ~= "wahl" then
		if room.known then setup.game = room.known.game end
		UI.Go("wahl")
	end
	room.known = r
	M.Badges()
end)
ns.On("PLAY", function(r)
	if room and not r.practice and not (main.InCombat() and main.db.opts.combatHide) then UI.Open() end
	ns.Sound("turn")
end)
main.Event("GROUP_ROSTER_UPDATE", function()
	if not room then return end
	if home:IsVisible() then home:Draw() end
	if room:IsShown() and cur ~= "tisch" and pages[cur].OnOpen then pages[cur]:OnOpen() end
end)
-- Dran, aber der Tisch ist nicht zu sehen: wie bei den Zweierspielen kurz melden
local was
ns.On("EVENTS", function(r)
	local now = ns.NeedsMe()
	if now and not was and not UI.TableShown() and not r.practice then main.Sound("turn") end
	was = now
	if room then M.Badges() end
end)
-- Text und Zeitleiste für die Insel im iPhone-Look
local mark, full
function M.PartyLive(r)
	local seen = UI.TableShown()
	local go = function() if not UI.RoomShown() then if M.CloseChat then M.CloseChat(true) end UI.OpenRoom() end end
	if r.state == "play" then
		local left = ns.TimeLeft()
		if left then
			if mark ~= r.key or left > (full or 0) then mark, full = r.key, left end
			return { id = "runde", icon = r.game, text = (ns.NeedsMe() and "Du bist dran " or "Noch ") .. math.ceil(left), part = left / math.max(1, full), color = left < 6 and { 1, 0.3, 0.25 } or UI.APP[r.game], go = go }
		end
		if ns.NeedsMe() then return { id = "runde", icon = r.game, text = "Du bist dran", color = UI.APP[r.game], go = go } end
		if not seen then return { id = "runde", icon = r.game, text = "Runde läuft", color = UI.APP[r.game], go = go } end
	elseif r.state == "over" then if not seen then return { id = "ende", icon = r.game, text = "Ergebnis", color = UI.APP[r.game], go = go } end
	else return { id = "lobby", icon = r.game, text = r.state == "start" and "Gleich los" or r.state == "join" and "Verbinde" or #r.names .. " in der Lobby", color = UI.APP[r.game], go = go } end
end
function M.BuildParty()
	UI.Init()
	buildHome() buildRoom() buildSetup() buildLobby() UI.BuildTable() buildAsk()
	UI.Go("wahl")
	M.room = nil
end
