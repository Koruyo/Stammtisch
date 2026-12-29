-- Stammtisch – UI_Chat: Kontaktliste und Unterhaltungen
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W, H = UI.W, UI.H

local function clock(t)
	if not t then return "" end
	if date("%d.%m", t) == date("%d.%m", ns.Now()) then return date("%H:%M", t) end
	return date("%d.%m.", t)
end
local function classOf(name)
	local p, r, f = ns.players[name], ns.roster[name], ns.Mine().friends[name]
	return (p and p.class ~= "?" and p.class) or (f and f.c) or (r and r.class) or (ns.Record(name) and ns.Record(name).c)
end
local function roomAvatar(av) av:Icon("guild") av:Status(nil) end

---------------------------------------------------------------- Kontaktliste
local function buildContacts()
	local page = UI.NewPage("chat", "Kontakte")
	-- eigenes Profil
	local me = UI.Panel(page, W - 32, 70, 22, 0.26)
	me:SetPoint("TOP", 0, -52)
	local av = UI.Avatar(me, 46)
	av:SetPoint("LEFT", 11, 0)
	local change = UI.Frame(me, 46, 46, "Button")
	change:SetPoint("CENTER", av)
	change:SetFrameLevel(av:GetFrameLevel() + 4)
	change:SetScript("OnClick", function() ns.Sound("tap") UI.OpenPics() end)
	local name = UI.Text(me, 13, ns.Short(ns.me), C.white, UI.DISPLAY, "LEFT")
	name:SetPoint("TOPLEFT", 68, -10)
	UI.Fit(name, 92, 13, UI.DISPLAY)
	local nr = UI.Text(me, 11, "Nr. " .. ns.Number(ns.me), C.gold, UI.TEXT, "LEFT")
	nr:SetPoint("BOTTOMLEFT", 68, 10)
	local words = UI.Edit(me, 176, 16, 12, "Was machst du gerade?", 60)
	words:SetPoint("LEFT", 68, -2)
	words:SetText(ns.db.opts.statusText)
	words:SetScript("OnEnterPressed", function() words:ClearFocus() end)
	words.done = function() if words:GetText() ~= ns.db.opts.statusText then ns.SetStatus(nil, words:GetText()) end end

	local pill = UI.Frame(me, 90, 24, "Button")
	pill:SetPoint("TOPRIGHT", -9, -8)
	UI.Slice(pill, 12, C.black, 0.35)
	local dot = UI.Tex(pill, "round", "ARTWORK") dot:SetSize(10, 10) dot:SetPoint("LEFT", 8, 0)
	local lab = UI.Text(pill, 11, "") lab:SetPoint("LEFT", 22, 0)
	local menu = UI.Frame(page, 134, 4 * 32 + 12)
	menu:SetPoint("TOPRIGHT", pill, "BOTTOMRIGHT", 0, -4)
	menu:SetFrameLevel(page:GetFrameLevel() + 25)
	menu:EnableMouse(true)
	UI.Back(menu, -2)
	UI.Slice(menu, 18, UI.hex("1b1d2a"), 0.98)
	menu:Hide()
	local function show()
		local s = ns.StatusInfo(ns.db.opts.status)
		dot:SetVertexColor(s.c[1], s.c[2], s.c[3], 1)
		lab:SetText(s.id == "dnd" and ns.db.opts.dndUntil and "Ruhe bis " .. date("%H:%M", ns.db.opts.dndUntil) or s.name)
		pill:SetWidth(lab:GetStringWidth() + 32)
		av:Set(ns.me, ns.myClass)
		av:Status(s.id)
	end
	for i, s in ipairs(ns.STATUS) do
		local b = UI.Frame(menu, 122, 32, "Button")
		b:SetPoint("TOP", 0, -6 - (i - 1) * 32)
		local d = UI.Tex(b, "round", "ARTWORK", 0, s.c, 1) d:SetSize(12, 12) d:SetPoint("LEFT", 8, 0)
		local t = UI.Text(b, 13, s.name) t:SetPoint("LEFT", 28, 0)
		b:SetScript("OnClick", function() ns.Sound("tap") menu:Hide() if s.id == "dnd" then UI.AskQuiet() else ns.SetStatus(s.id) end show() end)
	end
	pill:SetScript("OnClick", function() ns.Sound("tap") menu:SetShown(not menu:IsShown()) end)
	show()

	local function makeRow(parent)
		local r = UI.Frame(parent, W - 32, 50, "Button")
		local bg = UI.Slice(r, 18, C.black, 0.2)
		r.av = UI.Avatar(r, 36) r.av:SetPoint("LEFT", 9, 0)
		r.name = UI.Text(r, 14, "", C.white, UI.TEXT, "LEFT") r.name:SetWidth(130) r.name:SetPoint("LEFT", 54, 9)
		r.sub = UI.Text(r, 11, "", C.white, UI.TEXT, "LEFT") r.sub:SetWidth(150) r.sub:SetPoint("LEFT", 54, -9) r.sub:SetAlpha(0.75)
		r.time = UI.Text(r, 10, "", C.white, UI.TEXT, "RIGHT") r.time:SetPoint("RIGHT", -12, 10) r.time:SetAlpha(0.8)
		r.heart = UI.Tex(r, "s12", "OVERLAY") r.heart:SetSize(12, 12) r.heart:SetPoint("RIGHT", r.time, "LEFT", -5, 0)
		r.yes = UI.Button(r, 34, 32, nil, "green", "check", function() ns.AnswerFriend(r.peer, true) end) r.yes:SetPoint("RIGHT", -46, 0)
		r.no = UI.Button(r, 34, 32, nil, "red", "close", function() ns.AnswerFriend(r.peer, false) end) r.no:SetPoint("RIGHT", -9, 0)
		r.badge = UI.Dot(r, 19, 11) r.badge:SetPoint("RIGHT", -11, -8)
		r.count = r.badge.count
		r:SetScript("OnEnter", function() bg:Color(C.black, 0.38) end)
		r:SetScript("OnLeave", function() bg:Color(C.black, 0.2) end)
		r:SetScript("OnClick", function() if not r.ask then ns.Sound("tap") UI.OpenChat(r.peer) end end)
		return r
	end
	local list = UI.Scroller(page, 128, 6 * 54, 54, makeRow, function(r, d)
		r.peer, r.ask = d.name, d.ask
		r.yes:SetShown(d.ask or false) r.no:SetShown(d.ask or false)
		r.name:SetWidth(d.ask and 100 or 130) r.sub:SetWidth(d.ask and 100 or 150)
		if d.ask then
			r.av:Set(d.name, d.class) r.av:Status(nil)
			r.name:SetText(ns.Long(d.name)) r.sub:SetText("Freundschaftsanfrage")
			r.time:SetText("") r.badge:Hide() r.heart:Hide() r:SetAlpha(1)
			return
		end
		local c = ns.Chat(d.name)
		local last = c and c.log[#c.log]
		if d.room then
			roomAvatar(r.av)
			r.name:SetText("Gildenchat")
			r.heart:Hide()
		else
			r.av:Set(d.name, classOf(d.name))
			r.av:Status(d.status or "off")
			r.heart:SetShown(ns.IsFriend(d.name))
			r.name:SetText(ns.Long(d.name)) UI.Fit(r.name, 130, 14)
		end
		local p = ns.players[d.name]
		local sub
		if last then
			sub = (last.d == 1 and "Du: " or (d.room and last.n and last.n .. ": ") or "") .. last.x
		elseif d.room then sub = "Nur für Stammtisch"
		else sub = p and p.text ~= "" and p.text or ns.StatusInfo(d.status).name end
		r.sub:SetText(ns.Pretty(sub, 12))
		r.time:SetText(last and clock(last.t) or "")
		r.badge:SetShown(c ~= nil and c.unread > 0)
		r.count:SetText(c and c.unread or "")
		r:SetAlpha((d.room or d.status) and 1 or 0.6)
	end)
	local empty = UI.Text(page, 13, "Hier erscheint jeder aus deiner Gilde,\nder das Addon hat und online ist.", C.white)
	empty:SetWordWrap(true)
	empty:SetPoint("TOP", 0, -262)
	local div = UI.STex(page, "div", "ARTWORK") div:SetSize(222, 37) div:SetPoint("TOP", 0, -308)
	empty:SetAlpha(0.85)
	local inv = UI.Button(page, W - 6, 44, "Freund hinzufügen", "gold", "plus", function() UI.OpenAdd() end, 15)
	inv:SetPoint("TOP", 0, -474)

	local function refresh()
		show()
		local l = {}
		if ns.guildKey then l[1] = { name = ns.ROOM, room = true } end
		for _, q in ipairs(ns.FriendRequests()) do table.insert(l, 1, { name = q.name, class = q.class, ask = true }) end
		local on, off, known = {}, {}, {}
		for _, p in ipairs(ns.OnlinePlayers()) do
			known[p.name] = true
			on[#on + 1] = { name = p.name, status = ns.StatusOf(p.name) }
		end
		for name, f in pairs(ns.Mine().friends) do
			if f.state == "ok" and not known[name] then known[name] = true off[#off + 1] = { name = name } end
		end
		for peer, c in pairs(ns.Chats()) do
			if peer ~= ns.ROOM and not known[peer] and #c.log > 0 then off[#off + 1] = { name = peer } end
		end
		local function when(e) local c = ns.Chat(e.name) return c and c.last or 0 end
		local function order(a, b)
			if when(a) ~= when(b) then return when(a) > when(b) end
			return a.name < b.name
		end
		table.sort(on, order) table.sort(off, order)
		for _, e in ipairs(on) do l[#l + 1] = e end
		for _, e in ipairs(off) do l[#l + 1] = e end
		list:Data(l)
		empty:SetShown(#on + #off == 0) div:SetShown(#on + #off == 0)
		empty:SetText(ns.guildKey and "Hier erscheint jeder aus deiner Gilde,\nder das Addon hat und online ist." or "Du bist in keiner Gilde.\nFüge Freunde über ihre Nummer hinzu.")
	end
	function page:OnOpen() ns.RequestRoster() ns.Hello() menu:Hide() refresh() end
	local function maybe() if page:IsVisible() then refresh() end end
	ns.On("PLAYERS", maybe) ns.On("CHAT", maybe) ns.On("UNREAD", maybe) ns.On("RECORDS", maybe) ns.On("FRIENDS", maybe) ns.On("GUILD", maybe)
	refresh()
end

---------------------------------------------------------------- Unterhaltung
local function buildTalk()
	local screen = UI.screen
	local f = UI.Frame(screen, W, H)
	f:SetPoint("TOPLEFT", W, 0)
	f:SetFrameLevel(screen:GetFrameLevel() + 95)
	f:EnableMouse(true)
	f:Hide()
	local base = UI.Tex(f, nil, "BACKGROUND", 0) base:SetAllPoints()
	local shade = UI.Tex(f, nil, "BACKGROUND", 1, 0, 0, 0, 0) shade:SetAllPoints()
	UI.OnStyle(function(s) shade:SetVertexColor(0, 0, 0, ns.SetBackground(base, "style") and (s.flat and 0 or 0.25) or 0.5) end)
	UI.Line(f, -56)
	local grip = UI.Grip(f, f:GetFrameLevel()) grip:SetPoint("TOPLEFT") grip:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, -80)
	local peer, scroll = nil, 0

	local back = UI.Button(f, 32, 34, nil, "glass", "back", function() UI.CloseChat() end)
	back:SetPoint("TOPLEFT", 9, -27)
	local av = UI.Avatar(f, 36) av:SetPoint("TOPLEFT", 47, -26)
	local who = UI.Frame(f, 140, 40, "Button")
	who:SetPoint("TOPLEFT", 47, -26)
	who:SetFrameLevel(av:GetFrameLevel() + 4)
	who:SetScript("OnClick", function() if peer and peer ~= ns.ROOM then ns.Sound("tap") UI.OpenCard(peer) end end)
	local name = UI.Text(f, 12.5, "", C.gold, UI.DISPLAY, "LEFT") name:SetPoint("TOPLEFT", 90, -30) name:SetWidth(108)
	local sub = UI.Text(f, 11, "", C.white, UI.TEXT, "LEFT") sub:SetPoint("TOPLEFT", 90, -47) sub:SetWidth(108) sub:SetAlpha(0.85)
	local pad = UI.Button(f, 34, 34, nil, "gold", "pad", function() f.games:SetShown(not f.games:IsShown()) f.faces:Hide() end)
	pad:SetPoint("TOPRIGHT", -9, -27)
	local ring = UI.Button(f, 34, 34, nil, "green", "phone", function() if peer then UI.OpenReasons(peer) end end)
	ring:SetPoint("RIGHT", pad, "LEFT", -5, 0)

	local LOGH = H - 86 - 64
	local log = UI.Frame(f, W, LOGH)
	log:SetPoint("TOP", 0, -86)
	log:SetClipsChildren(true)
	log:EnableMouseWheel(true)

	-- laufende Partie mit diesem Kontakt
	local strip = UI.Button(f, W - 32, 34, "", "gold", nil, function() if f.strip then UI.GoKey(f.strip) end end, 13)
	strip:SetPoint("TOP", 0, -88)
	strip:SetFrameLevel(log:GetFrameLevel() + 10)

	local rows = {}
	local MAXW = 206
	for i = 1, 16 do
		local r = UI.Frame(log, 60, 30)
		r.mine = UI.Slice(r, 14, UI.hex("5a1a10"), 1, nil, nil, 0, 0, 0, 0, "round")
		r.other = UI.Slice(r, 14, UI.hex("3a3040"), 1, nil, nil, 0, 0, 0, 0, "round")
		UI.OnStyle(function(s)
			if s.flat then r.mine:Color(0.04, 0.44, 0.92, 0.96) r.other:Color(1, 1, 1, s.light and 0.82 or 0.14) return end
			local g = s.glow
			r.other:Color(UI.hex("3a3040"), 1)
			r.mine:Color(0.10 + g[1] * 0.26, 0.05 + g[2] * 0.20, 0.05 + g[3] * 0.26, 1)
		end)
		r.note = UI.Slice(r, 12, C.black, 0.35)
		r.who = UI.Text(r, 11, "", C.gold, UI.TEXT, "LEFT") r.who:SetPoint("TOPLEFT", 12, -6)
		r.t = UI.Text(r, 13, "", C.white, UI.TEXT, "LEFT") r.t:SetWordWrap(true)
		r.time = UI.Text(r, 9, "", C.white, UI.TEXT, "RIGHT")
		r.tick = UI.Tex(r, "i_check", "OVERLAY") r.tick:SetSize(11, 11) r.tick:SetPoint("BOTTOMRIGHT", -9, 5)
		r.icon = UI.Tex(r, "i_pad", "OVERLAY") r.icon:SetSize(15, 15) r.icon:SetPoint("LEFT", 11, 0)
		r.yes = UI.Button(r, 84, 28, "Annehmen", "green", nil, function()
			if r.back then UI.OpenReasons(r.back) else
				local i = r.inv and ns.incoming[r.inv]
				if i and ns.Accept(r.inv) then UI.CloseChat() if i.round then UI.GoKey("runde") end end
			end
		end, 12)
		r.yes:SetPoint("RIGHT", -6, 0)
		r:Hide()
		rows[i] = r
	end
	local function draw()
		if not peer then return end
		local c = ns.Chat(peer)
		local data = c and c.log or {}
		scroll = math.max(0, math.min(scroll, #data - 1))
		local y, n = 6, 0
		for i = #data - scroll, 1, -1 do
			if y > LOGH or n == #rows then break end
			n = n + 1
			local e, r = data[i], rows[n]
			local mine, note = e.d == 1, e.d == 0
			local invite = note and e.inv and ns.incoming[e.inv] ~= nil
			r.inv = invite and e.inv or nil
			-- verpasster Anruf: direkt zurückrufen
			r.back = note and e.call and ns.StatusOf(peer) and peer or nil
			if r.back then invite = true end
			r.yes:Text(r.back and "Rückruf" or "Annehmen")
			r.mine:Shown(mine) r.other:Shown(e.d == 2) r.note:Shown(note)
			r.ground = mine and "dark" or nil
			local col = C.text
			r.t:SetTextColor(col[1], col[2], col[3])
			r.t:SetWidth(0)
			r.t:SetFont(UI.TEXT, note and 11 or 13, "")
			r.t:SetText(note and e.x or ns.Pretty(e.x, 18))
			local tw = r.t:GetStringWidth()
			local limit = invite and 128 or note and 208 or MAXW
			if tw > limit then tw = limit end
			r.t:SetWidth(tw + 1)
			local th = r.t:GetStringHeight()
			local who = e.d == 2 and e.n
			r.who:SetText(who or "")
			if who then
				local cr, cg, cb = UI.ClassColor(classOf(e.who or ns.Full(who)))
				r.who:SetTextColor(cr, cg, cb, 1)
			end
			r.time:SetShown(not note) r.tick:SetShown(mine) r.icon:SetShown(note) r.yes:SetShown(invite)
			r:ClearAllPoints()
			r.t:ClearAllPoints()
			local h
			if note then
				h = math.max(invite and 38 or 26, th + 12)
				r:SetSize(tw + 46 + (invite and 88 or 0), h)
					ns.SetIcon(r.icon, e.g and ns.ICONS[e.g] and e.g or "friends")
				r.t:SetPoint("LEFT", 33, 0)
				r:SetPoint("BOTTOM", 0, y)
			else
				local headH = who and 15 or 0
				h = th + 24 + headH
				r:SetSize(math.max(tw + 24, mine and 66 or 54, who and r.who:GetStringWidth() + 24 or 0), h)
				r.t:SetPoint("TOPLEFT", 12, -7 - headH)
				r.time:SetText(clock(e.t))
				r.time:SetTextColor(col[1], col[2], col[3], 0.6)
				r.time:ClearAllPoints()
				r.time:SetPoint("BOTTOMRIGHT", mine and -23 or -11, 5)
				if mine then
					r.tick:SetTexture(ns.PATH .. "Textures\\i_" .. (e.ok and "check2" or "check"))
					r.tick:SetVertexColor(e.ok and 0.45 or 1, 1, e.ok and 0.55 or 1, e.ok and 1 or 0.5)
					r:SetPoint("BOTTOMRIGHT", -14, y)
				else r:SetPoint("BOTTOMLEFT", 14, y) end
			end
			r:Show()
			y = y + h + 6
		end
		for i = n + 1, #rows do rows[i]:Hide() end
	end
	log:SetScript("OnMouseWheel", function(_, d) scroll = scroll + d draw() end)

	local function head()
		if not peer then return end
		ring:SetShown(peer ~= ns.ROOM)
		if peer == ns.ROOM then
			roomAvatar(av)
			name:SetText("Gildenchat")
			sub:SetText(ns.guildName or "")
			sub:SetTextColor(1, 1, 1)
		else
			local st = ns.StatusOf(peer)
			av:Set(peer, classOf(peer))
			av:Status(st or "off")
			name:SetText(ns.Long(peer)) UI.Fit(name, 110, 12.5, UI.DISPLAY, 9)
			local p = ns.players[peer]
			local typing = ns.typing[peer] and GetTime() - ns.typing[peer] < 7
			sub:SetText(typing and "schreibt ..." or not st and "Offline, bekommt es später" or p and p.text ~= "" and ns.Pretty(p.text, 12) or ns.StatusInfo(st).name)
			local col = typing and C.gold or C.white
			sub:SetTextColor(col[1], col[2], col[3])
		end
		f.strip = nil
		for _, g in ipairs(ns.PLAY) do
			local m = ns.matches[g]
			if m and m.opp == peer and m.state == "play" and (not f.strip or ns.MyTurn(m)) then f.strip = g end
		end
		strip:SetShown(f.strip ~= nil)
		if f.strip then strip:Text(ns.GAME_NAME[f.strip] .. (ns.MyTurn(ns.matches[f.strip]) and ": du bist dran" or " läuft")) end
	end

	-- Eingabe
	local bar = UI.Frame(f, W - 44, 42)
	bar:SetPoint("BOTTOM", 0, 14)
	local field = UI.Frame(bar, W - 44 - 48, 40)
	field:SetPoint("LEFT")
	UI.Slice(field, 20, C.black, 0.42)
	local edit = UI.Edit(field, W - 44 - 48 - 56, 30, 13, "Nachricht ...", 200)
	edit:SetPoint("LEFT", 16, 0)
	local function send()
		if not peer then return end
		if ns.SendChat(peer, edit:GetText()) then
			edit:SetText("")
			scroll = 0
			f.faces:Hide()
			if peer ~= ns.ROOM and not ns.StatusOf(peer) then ns.Fire("NOTICE", ns.Short(peer) .. " bekommt die Nachricht, sobald ihr beide online seid.") end
			draw()
		end
	end
	edit:SetScript("OnEnterPressed", function() if edit:GetText() == "" then edit:ClearFocus() else send() end end)
	edit.typed = function() if peer then ns.IAmTyping(peer) end end
	local face = UI.Frame(field, 34, 34, "Button")
	face:SetPoint("RIGHT", -5, 0)
	local ft = UI.Tex(face, "s1", "ARTWORK") ft:SetSize(24, 24) ft:SetPoint("CENTER")
	face:SetScript("OnClick", function() ns.Sound("tap") f.faces:SetShown(not f.faces:IsShown()) f.games:Hide() end)
	local go = UI.Button(bar, 42, 42, nil, "gold", "send", send)
	go:SetPoint("RIGHT", 0, -1)

	local faces = UI.Frame(f, W - 24, 96)
	faces:SetPoint("BOTTOM", 0, 62)
	faces:SetFrameLevel(log:GetFrameLevel() + 20)
	faces:EnableMouse(true)
	UI.Back(faces, -2)
	UI.Slice(faces, 20, UI.hex("1b1d2a"), 0.97)
	for i, s in ipairs(ns.SMILEYS) do
		local b = UI.Frame(faces, 42, 42, "Button")
		b:SetPoint("TOPLEFT", 6 + ((i - 1) % 6) * 42, -6 - math.floor((i - 1) / 6) * 42)
		local t = UI.Tex(b, s[2], "ARTWORK") t:SetSize(30, 30) t:SetPoint("CENTER")
		b:SetScript("OnEnter", function() t:SetSize(36, 36) end)
		b:SetScript("OnLeave", function() t:SetSize(30, 30) end)
		b:SetScript("OnClick", function() ns.Sound("tap") edit:Insert(" " .. s[1] .. " ") edit:SetFocus() end)
	end
	faces:Hide()
	f.faces = faces

	-- Spiel vorschlagen
	local games = UI.Frame(f, W - 24, 350)
	games:SetPoint("TOP", 0, -86)
	games:SetFrameLevel(log:GetFrameLevel() + 20)
	games:EnableMouse(true)
	UI.Back(games, -2)
	UI.Slice(games, 22, UI.hex("1b1d2a"), 0.98)
	local gt = UI.Text(games, 13, "Worauf hast du Lust?", C.white, UI.DISPLAY)
	gt:SetPoint("TOP", 0, -12)
	games.row, games.b = UI.StakeRow(games, W - 40), {}
	games.row:SetPoint("TOP", 0, -33)
	-- was nicht um Gold geht, wird mit Einsatz blass
	games.row.changed = function()
		local on = games.row:Get() ~= nil
		for g, b in pairs(games.b) do
			local can = not on or ns.GOLD[g] or false
			if can then b:Enable() else b:Disable() end
			b:SetAlpha(can and 1 or 0.3)
		end
	end
	for i, g in ipairs(ns.PLAY) do
		local b = UI.Frame(games, 60, 64, "Button")
		games.b[g] = b
		b:SetPoint("TOPLEFT", 8 + ((i - 1) % 4) * 63, -70 - math.floor((i - 1) / 4) * 69)
		local ic = UI.Icon(b, 44, g)
		ic:SetPoint("TOP", 0, 0)
		local t = UI.Text(b, 9.5, ns.GAME_NAME[g], C.white) t:SetPoint("BOTTOM", 0, 3)
		if ns.GAME_NAME[g]:find(" ") then t:SetWordWrap(true) t:SetWidth(60) t:ClearAllPoints() t:SetPoint("TOP", ic, "BOTTOM", 0, -1) else UI.Fit(t, 61, 9.5) end
		b:SetScript("OnEnter", function() ic:SetSize(48, 48) end)
		b:SetScript("OnLeave", function() ic:SetSize(44, 44) end)
		b:SetScript("OnClick", function()
			ns.Sound("tap")
			local id = ns.FindInvite(g, peer)
			local stake
			if not id then stake = games.row:Ask() if stake == false then return end end
			games:Hide()
			if id then if ns.Accept(id) then UI.GoKey(g) end return end
			local to = peer ~= ns.ROOM and peer or nil
			if to and not ns.StatusOf(to) then ns.Fire("NOTICE", ns.Short(to) .. " ist gerade offline.") return end
			if ns.pending[g] then ns.CancelInvite(g) end
			local function go()
				ns.Invite(g, to, nil, stake)
				if ns.pending[g] then ns.Fire("NOTICE", ns.GameTitle(g, stake, ns.pending[g].srv) .. (to and ": Einladung ist raus." or ns.pending[g].srv and ": Deine Gruppe wurde gefragt." or ": Deine Gilde wurde gefragt.")) end
				head()
			end
			if stake then UI.GoldFirst(go) else go() end
		end)
	end
	games:Hide()
	f.games = games

	local function slide(v) f:SetPoint("TOPLEFT", (1 - v) * W, 0) end
	function UI.OpenChat(who)
		peer, scroll = who, 0
		edit:SetMaxBytes(who == ns.ROOM and 150 or 200)
		UI.chatPeer = who
		faces:Hide() games:Hide()
		edit:SetText("")
		f:Show()
		UI.Tween("talk", 0.3, 0, 1, slide, "out")
		ns.MarkRead(who)
		head() draw()
		UI.Badges()
	end
	function UI.CloseChat(instant)
		if not peer then return end
		peer, UI.chatPeer = nil, nil
		edit:ClearFocus()
		if instant then UI.Stop("talk") f:Hide()
		else UI.Tween("talk", 0.24, 1, 0, slide, "out", function() f:Hide() end) end
		UI.Badges()
	end
	local last = 0
	f:SetScript("OnUpdate", function(_, dt) last = last + dt if last > 1 then last = 0 head() end end)
	f:SetScript("OnShow", function() if peer then ns.MarkRead(peer) draw() end end)
	ns.On("CHAT", function(p) if p == peer then draw() end end)
	ns.On("INVITES", function() if peer then draw() end end)
	ns.On("TYPING", function(p) if p == peer then head() end end)
	ns.On("MATCH", head)
	ns.On("PLAYERS", head)
	ns.On("GUILD", function()
		if peer and (peer == ns.ROOM or not ns.CanTalk(peer)) then UI.CloseChat(true) end
	end)
	UI.talk = f
end

---------------------------------------------------------------- Meldungen
local loginAt = 0
function UI.BuildChat()
	buildContacts()
	buildTalk()
	loginAt = GetTime()
end

ns.On("NEWCHAT", function(peer, e)
	local quiet = ns.Muted(peer)
	if UI.chatPeer == peer and UI.PhoneShown() then
		ns.MarkRead(peer)
		if peer ~= ns.ROOM and not quiet then ns.Sound("msg") end
		return
	end
	if peer == ns.ROOM then return end
	UI.lastPeer = peer
	local line = ns.Pretty(e.x, 14)
	UI.lastChat = ns.Short(peer) .. ": " .. line
	if quiet then return end
	ns.Sound("msg")
	if not UI.SayInGame(peer, line) and UI.PhoneShown() then ns.Fire("NOTICE", UI.lastChat) end
end)
ns.On("CAUGHTUP", function() if UI.chatPeer == ns.ROOM and UI.PhoneShown() then ns.MarkRead(ns.ROOM) end end)
ns.On("CAMEONLINE", function(name)
	-- nur bekannte Kontakte melden, und nicht alle auf einmal beim Einloggen
	if GetTime() - loginAt < 30 or ns.Muted(name) or not (ns.Chat(name) or ns.IsFriend(name)) then return end
	ns.Sound("online")
	if UI.PhoneShown() then ns.Fire("NOTICE", ns.Short(name) .. " ist jetzt online.") end
end)
