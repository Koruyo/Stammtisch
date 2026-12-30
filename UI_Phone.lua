-- Stammtisch – UI_Phone: Gehäuse, Wischen zwischen den Seiten, Leiste, Einladungs-Banner, Schwebeknopf
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W, H = UI.W, UI.H
local TEX = ns.PATH .. "Textures\\"
UI.PAGE_TOP, UI.PAGE_H = 26, 506

local phone, screen, bubble, toast
-- Drei Ebenen, jede zum Wischen: vorne Chats, Apps, Bestenliste, dahinter die Apps und dahinter die einzelnen Spiele
local decks = {
	main = { keys = { "chat", "apps", "rank" }, icons = { "chat", "apps", "rank" }, pages = {}, dock = {}, pos = 1, cur = 1, depth = 0, show = 3 },
	apps = { keys = { "hub", "group", "week", "deckel" }, icons = { "hub", "group", "week", "deckel" }, pages = {}, dock = {}, pos = 1, cur = 1, depth = 1, show = 4, back = "apps" },
	games = { keys = {}, icons = {}, pages = {}, dock = {}, pos = 1, cur = 1, depth = 2, show = 5, back = "hub" },
}
for i, g in ipairs(ns.PLAY) do decks.games.keys[i], decks.games.icons[i] = g, g end
decks.games.keys[#ns.PLAY + 1], decks.games.icons[#ns.PLAY + 1] = "runde", "group" -- Runden mit der Gruppe, siehe UI_Round.lua
local WHERE = {}
for name, d in pairs(decks) do for i, k in ipairs(d.keys) do WHERE[k] = { deck = name, i = i } end end
local ALIAS = { guild = "chat", spiele = "hub", gruppe = "group", woche = "week" }
function ns.IsPage(k) return WHERE[ALIAS[k] or k] ~= nil end
local layer = 0         -- 0 = vorne, 1 = Apps, 2 = einzelne Spiele
UI.layer = "main"

---------------------------------------------------------------- Wischen
local function lerp(a, b, t) return a + (b - a) * t end
UI.lerp = lerp
local function paint() end
local function setPos(d, p)
	d.pos = p
	for i, pg in ipairs(d.pages) do
		local off = i - p
		if math.abs(off) < 0.999 then
			pg:ClearAllPoints()
			pg:SetPoint("TOPLEFT", d.frame, "TOPLEFT", off * W, 0)
			if not pg:IsShown() then pg:Show() end
		elseif pg:IsShown() then pg:Hide() end
	end
	paint()
	local n = #d.keys
	local first = math.max(1, math.min(n - d.view + 1, p - (d.view - 1) / 2)) -- die Spieleleiste wandert mit
	d.knob:ClearAllPoints()
	d.knob:SetPoint("LEFT", d.strip, "LEFT", 1.5 + (math.max(0.9, math.min(n + 0.1, p)) - first) * d.cw, 0)
	for i, b in ipairs(d.dock) do
		local near = math.max(0, 1 - math.abs(i - p))
		b:ClearAllPoints()
		b:SetPoint("LEFT", d.strip, "LEFT", (i - first) * d.cw, 0)
		b:SetShown(i > first - 0.95 and i < first + d.view - 0.05)
		local k = lerp(ns.Style().light and 0.94 or 0.75, 1, near)
		b.icon.t:SetVertexColor(k, k, k, 1)
		b.icon:SetSize(d.isize + near * d.grow, d.isize + near * d.grow)
	end
end
local direct -- Sprung zwischen vorne und den Spielen: die Ebene dazwischen bleibt unsichtbar
local function setLayer(v)
	layer = v
	local come = { main = 1, apps = v, games = v - 1 }
	if direct then come.apps, come.games = 0, v / 2 end
	for k in pairs(come) do come[k] = math.max(0, math.min(1, come[k])) end
	local gone = { main = math.max(come.apps, come.games), apps = come.games, games = 0 }
	for name, d in pairs(decks) do
		local c, g = come[name], gone[name]
		-- kommt von unten, geht nach oben weg. Erst spät einblenden, sonst schiebt sich die Seite sichtbar durch die Leiste
		d.frame:SetPoint("TOPLEFT", 0, -UI.PAGE_TOP - g * 30 - (1 - c) * 560)
		d.frame:SetAlpha((1 - g) * (d.depth == 0 and 1 or math.max(0, (c - 0.45) / 0.55)))
		d.frame:SetShown(c > 0 and g < 1)
		d.dockFrame:SetPoint("BOTTOM", 0, (ns.Style().flat and 3 or -3) - math.min(1, g + 1 - c) * 80)
		d.dockFrame:SetShown(c > 0 and g < 1)
	end
	paint()
end

function UI.GoKey(key, instant)
	key = ALIAS[key] or key
	local w = WHERE[key]
	local d = decks[w.deck]
	local changed = d.cur ~= w.i or UI.layer ~= w.deck
	local layerChange = UI.layer ~= w.deck
	d.cur = w.i
	UI.layer = w.deck
	if UI.CloseChat then UI.CloseChat(instant) end
	if UI.CloseSheets then UI.CloseSheets(instant) end
	if UI.CloseDrop then UI.CloseDrop() end
	if changed and not instant and phone:IsShown() then ns.Sound("swoosh") end
	local go = function(p) setPos(d, p) end
	if instant or layerChange then UI.Stop("pager" .. w.deck) go(w.i)
	else UI.Tween("pager" .. w.deck, 0.38, d.pos, w.i, go, "out") end
	local target = d.depth
	if instant then UI.Stop("layer") direct = nil setLayer(target)
	elseif layerChange then
		direct = (layer == 0 and target == 2) or (layer == 2 and target == 0) or nil
		UI.Tween("layer", 0.4, layer, target, setLayer, "out", function() direct = nil end)
	end
	local pg = d.pages[w.i]
	if pg.OnOpen then pg:OnOpen() end
	UI.Badges()
end
function UI.CurrentKey() local d = decks[UI.layer] return d.keys[d.cur] end

local function makeSwipe(f, name)
	local d = decks[name]
	local key = "pager" .. name
	local function step(n) UI.GoKey(d.keys[math.max(1, math.min(#d.keys, d.cur + n))]) end
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function(self, btn)
		if btn ~= "LeftButton" then return end
		local x = GetCursorPosition()
		UI.Stop(key)
		self.dragX, self.dragPos, self.dragT = x, d.pos, GetTime()
		self:SetScript("OnUpdate", function()
			local dx = (GetCursorPosition() - self.dragX) / phone:GetEffectiveScale()
			setPos(d, math.max(0.8, math.min(#d.keys + 0.2, self.dragPos - dx / W)))
			if not IsMouseButtonDown("LeftButton") then self:GetScript("OnMouseUp")(self) end
		end)
	end)
	f:SetScript("OnMouseUp", function(self)
		if not self.dragX then return end
		self:SetScript("OnUpdate", nil)
		self.dragX = nil
		local moved = d.pos - self.dragPos
		local quick = GetTime() - self.dragT < 0.25
		if moved > 0.18 or (moved > 0.05 and quick) then step(1)
		elseif moved < -0.18 or (moved < -0.05 and quick) then step(-1)
		else step(0) end
	end)
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, n) if not UI.Animating(key) then step(-n) end end)
end

function UI.NewPage(key, title)
	local w = WHERE[key]
	local d = decks[w.deck]
	local p = CreateFrame("Frame", nil, d.frame)
	p:SetSize(W, UI.PAGE_H)
	p:SetPoint("TOPLEFT", d.frame, "TOPLEFT", (w.i - 1) * W, 0)
	makeSwipe(p, w.deck)
	p.title = UI.Text(p, #title > 14 and 14 or 21, title, C.white, UI.DISPLAY, "LEFT")
	p.title:SetPoint("LEFT", p, "TOPLEFT", 15, -18)
	UI.Fit(p.title, 184, #title > 14 and 14 or 21, UI.DISPLAY, 11)
	d.pages[w.i] = p
	return p
end

---------------------------------------------------------------- Hinweise und Punkte an der Leiste
function UI.Visible(game)
	if UI.popped == game then return UI.WindowShown(game) end
	return phone:IsShown() and UI.layer == "games" and UI.CurrentKey() == game and not UI.chatPeer
end
function UI.NeedsMe(g)
	if g == "runde" then return (ns.RoundMine() or ns.round ~= nil and ns.round.state == "over") and not UI.Visible(g) end
	local m = ns.matches[g]
	return m ~= nil and (ns.MyTurn(m) or m.state == "over") and not UI.Visible(g)
end

function UI.Badges()
	local waiting = 0
	for i, g in ipairs(decks.games.keys) do
		local need = UI.NeedsMe(g)
		decks.games.dock[i].badge:SetShown(need)
		if need then waiting = waiting + 1 end
	end
	local inv = 0
	for _ in pairs(ns.incoming) do inv = inv + 1 end
	local unread = ns.Unread() + #ns.FriendRequests()
	decks.main.dock[1].badge:SetShown(unread > 0)
	local asking, fresh = #ns.Applicants(), ns.NewSearches()
	for _, a in ipairs(ns.Applicants()) do if a.st ~= "wait" then asking = asking - 1 end end
	local due = ns.WeekDue()
	decks.main.dock[2].badge:SetShown(waiting + asking + fresh > 0 or due)
	decks.apps.dock[1].badge:SetShown(waiting > 0)
	decks.apps.dock[2].badge:SetShown(asking + fresh > 0)
	decks.apps.dock[3].badge:SetShown(due)
	decks.apps.dock[4].badge:SetShown(select(2, UI.TabState()))
	decks.apps.home.badge:SetShown(unread > 0)
	decks.games.home.badge:SetShown(unread > 0)
	local n = waiting + inv + unread + asking
	bubble.badge:SetShown(n > 0)
	bubble.count:SetText(n)
	if UI.mini then UI.mini.badge:SetShown(n > 0) UI.mini.count:SetText(n) end
	local text
	if inv > 0 then text = "Einladung!"
	elseif unread > 0 then text = ns.Unread() > 0 and UI.lastChat or "Neue Nachricht"
	elseif waiting > 0 then text = "Du bist dran"
	elseif asking > 0 then text = "Jemand möchte mit" end
	bubble.tag:SetShown(text ~= nil and not phone:IsShown())
	if text then
		bubble.tagText:SetWidth(0)
		bubble.tagText:SetText(text)
		local w = math.min(190, bubble.tagText:GetStringWidth())
		bubble.tagText:SetWidth(w + 1)
		bubble.tag:SetWidth(w + 26)
	end
	screen.online:SetText(#ns.OnlinePlayers())
end

---------------------------------------------------------------- Handy auf und zu
local function placePhone(dy)
	local p = ns.db.opts.pos
	phone:ClearAllPoints()
	if p then phone:SetPoint("CENTER", UIParent, "CENTER", p[1], p[2] + dy)
	else phone:SetPoint("RIGHT", UIParent, "RIGHT", -100, dy) end
end

function ns.OpenPhone(page)
	local i = page and ns.IsPage(page) and page
	if not phone:IsShown() then
		phone:Show()
		if i then UI.GoKey(i, true) end
		ns.Sound("swoosh")
		UI.Breathe(0.25)
		UI.Tween("phone", 0.32, 0, 1, function(v)
			phone:SetAlpha(math.min(1, v * 1.4))
			placePhone((v - 1) * 70)
		end, "back")
	elseif i then UI.GoKey(i) end
	if ns.guildKey then ns.Hello() end
	UI.Badges()
end
function ns.ClosePhone()
	if not phone:IsShown() then return end
	UI.CloseDrop()
	UI.Tween("phone", 0.18, 1, 0, function(v)
		phone:SetAlpha(v)
		placePhone((v - 1) * 50)
	end, "out", function() phone:Hide() placePhone(0) UI.Badges() end)
end
function ns.TogglePhone()
	ns.reopen = nil
	if phone:IsShown() then ns.ClosePhone() return end
	-- direkt dorthin, wo man gebraucht wird
	if ns.Unread() > 0 and UI.lastPeer then ns.OpenPhone("chat") UI.OpenChat(UI.lastPeer) return end
	if ns.RoundMine() then ns.OpenPhone("runde") return end
	for _, g in ipairs(ns.PLAY) do
		local m = ns.matches[g]
		if m and ns.MyTurn(m) and not UI.WindowShown(g) then ns.OpenPhone(g) return end
	end
	ns.OpenPhone()
end

-- Größe so wählen, dass eine Einheit auf glatte Bildschirmpunkte fällt. Das hält Linien und Schrift scharf.
function UI.PixelScale(v)
	local _, h = GetPhysicalScreenSize()
	local per = UIParent:GetEffectiveScale() * (h or 768) / 768
	local px = math.max(0.75, math.floor(v * per * 8 + 0.5) / 8)
	return px / per
end
function UI.SetScale(v)
	local o = ns.db.opts
	v = math.max(0.6, math.min(1.3, math.floor(v * 20 + 0.5) / 20))
	local old = phone:GetScale()
	o.scale = v
	local new = UI.PixelScale(v)
	if o.pos then o.pos = { o.pos[1] * old / new, o.pos[2] * old / new } end
	phone:SetScale(new)
	placePhone(0)
end
function UI.Bubble(on) bubble:SetShown(on) end
function UI.Shake()
	local f = UI.WindowShown() and StammtischGame.inner or screen
	UI.Tween("shake", 0.45, 0, 1, function(v) f:SetPoint("CENTER", math.sin(v * math.pi * 6) * (1 - v) * 5, 0) end, "linear")
end

function ns.ResetPositions()
	placePhone(0)
	bubble:ClearAllPoints()
	bubble:SetPoint("RIGHT", UIParent, "RIGHT", -24, -40)
	bubble:SetShown(ns.db.opts.bubble)
end

---------------------------------------------------------------- Einladungs-Banner
local toastInv
local function nextToast()
	if toastInv and ns.incoming[toastInv.id] then return end
	toastInv = nil
	if not (ns.InCombat() and ns.db.opts.combatHide) then
		for _, inv in pairs(ns.incoming) do
			if not toastInv or inv.t < toastInv.t then toastInv = inv end
		end
	end
	if not toastInv then
		if toast:IsShown() and not toast.leaving then
			toast.leaving = true
			UI.Tween("toast", 0.2, 1, 0, function(v) toast:SetAlpha(v) toast:SetPoint("TOP", UIParent, "TOP", 0, -90 + (1 - v) * 40) end, "out", function() toast:Hide() toast.leaving = nil end)
		end
		return
	end
	toast.leaving = nil
	local inv = toastInv
	toast.avatar:Set(inv.from, inv.class)
	toast.name:SetText(ns.Short(inv.from) .. (inv.guild and " lädt die Gilde ein!" or inv.round and " lädt euch ein!" or inv.open and " sucht Gegner" or " fordert dich!"))
	toast.game:SetText(ns.GameTitle(inv.game, inv.stake, inv.srv) .. ", " .. (inv.guild and "nur zum Spaß, kein /roll" or ns.ModeName(inv.game, inv.mode)))
	UI.Fit(toast.game, 196, inv.stake and 13.5 or 12)
	toast:Show()
	ns.Sound("notify")
	UI.Tween("toast", 0.35, 0, 1, function(v) toast:SetAlpha(math.min(1, v)) toast:SetPoint("TOP", UIParent, "TOP", 0, -90 + (1 - v) * 70) end, "back")
end

local function buildToast()
	toast = CreateFrame("Frame", "StammtischToast", UIParent)
	toast:SetSize(376, 76)
	toast:SetPoint("TOP", UIParent, "TOP", 0, -90)
	toast:SetFrameStrata("DIALOG")
	toast:EnableMouse(true)
	toast:Hide()
	UI.Slice(toast, 34, C.black, 0.55, "BACKGROUND", -2, -14, -10, -14, -20, "shadow")
	UI.Back(toast, 0, true)
	UI.Slice(toast, 11, UI.hex("1b1d2a"), 0.96, "BACKGROUND", 1)
	toast.avatar = UI.Avatar(toast, 44)
	toast.avatar:SetPoint("LEFT", 15, 0)
	toast.name = UI.Text(toast, 14, "", C.white, UI.TEXT, "LEFT")
	toast.name:SetPoint("TOPLEFT", 70, -17)
	toast.name:SetWidth(200)
	toast.game = UI.Text(toast, 12, "", C.gold, UI.TEXT, "LEFT")
	toast.game:SetPoint("TOPLEFT", 70, -38)
	toast.game:SetWidth(200)
	toast.yes = UI.Button(toast, 42, 42, nil, "green", "check", function()
		local inv = toastInv
		if not inv then return end
		local function go() if ns.Accept(inv.id, true) and (inv.round or not ns.db.opts.bigGames) then ns.OpenPhone(inv.round and "runde" or inv.game) end end
		if inv.stake then UI.GoldFirst(go) else go() end
	end)
	toast.yes:SetPoint("RIGHT", -60, 0)
	toast.no = UI.Button(toast, 42, 42, nil, "red", "close", function() if toastInv then ns.Decline(toastInv.id) end end)
	toast.no:SetPoint("RIGHT", -13, 0)
	toast.bar = UI.Tex(toast, nil, "ARTWORK", 0, C.gold, 0.9)
	toast.bar:SetHeight(3)
	toast.bar:SetPoint("BOTTOMLEFT", 70, 12)
	toast:SetScript("OnUpdate", function()
		if toastInv then toast.bar:SetWidth(math.max(1, 194 * (1 - (GetTime() - toastInv.t) / ns.INVITE_TIME))) end
	end)
end

---------------------------------------------------------------- Ruhe? Frage nach dem Ablehnen
local quiet, noAsk = nil, -9999
function UI.AskQuiet(name)
	if not quiet then
		quiet = CreateFrame("Frame", "StammtischQuiet", UIParent)
		quiet:SetSize(396, 104)
		quiet:SetFrameStrata("DIALOG")
		quiet:EnableMouse(true)
		quiet:Hide()
		UI.Back(quiet, -1)
		UI.Slice(quiet, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
		quiet.t = UI.Text(quiet, 15, "Kurz Ruhe haben?", C.gold, UI.DISPLAY, "LEFT") quiet.t:SetPoint("TOPLEFT", 16, -13)
		quiet.s = UI.Text(quiet, 11.5, "", C.white, UI.TEXT, "LEFT") quiet.s:SetPoint("TOPLEFT", 16, -34)
		local x = UI.Button(quiet, 30, 30, nil, "glass", "close", function() noAsk = GetTime() quiet:Hide() end) x:SetPoint("TOPRIGHT", -10, -9)
		for i, q in ipairs(ns.QUIET) do
			local b = UI.Button(quiet, i == 5 and 88 or 68, 32, q[2], "gold", nil, function()
				quiet:Hide()
				ns.Quiet(q[1])
				ns.Fire("NOTICE", q[1] > 0 and "Nicht stören ist an, bis " .. date("%H:%M", ns.db.opts.dndUntil) .. " Uhr." or "Nicht stören ist an, bis du es ausschaltest.")
			end, 12)
			b:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 71, 12)
		end
		quiet:SetScript("OnUpdate", function() if GetTime() > quiet.till then quiet:Hide() end end)
	end
	quiet.s:SetText(name and "Dann kommen keine Einladungen und Anrufe mehr durch." or "Wie lange möchtest du nicht gestört werden?")
	quiet.till = GetTime() + (name and 20 or 60)
	quiet:ClearAllPoints()
	quiet:SetPoint("TOP", UIParent, "TOP", 0, toastInv and -184 or -100)
	quiet:Show()
end
ns.On("DECLINED", function(name)
	if ns.db.opts.askQuiet and ns.db.opts.status ~= "dnd" and GetTime() - noAsk > 600 then UI.AskQuiet(name) end
end)

---------------------------------------------------------------- Kurze Meldung im Handy
local function buildNotice()
	local f = UI.Frame(screen, W - 4, 40)
	f:SetFrameLevel(screen:GetFrameLevel() + 140)
	UI.Back(f, -2)
	f.bg = UI.Slice(f, 11, UI.hex("14151f"), 1)
	f.t = UI.Text(f, 12, "")
	f.t:SetWordWrap(true)
	f.t:SetWidth(W - 40)
	f.t:SetPoint("CENTER")
	f:Hide()
	ns.On("NOTICE", function(text)
		if not phone:IsShown() then if not (UI.WindowNotice and UI.WindowNotice(text)) then ns.Print(text) end return end
		f.t:SetText(text)
		f:SetHeight(math.max(40, f.t:GetStringHeight() + 18))
		f:Show()
		f:ClearAllPoints()
		UI.Tween("notice", 0.3, 0, 1, function(v) f:SetAlpha(math.min(1, v)) f:SetPoint("TOP", screen, "TOP", 0, -26 + 50 * (1 - v)) end, "back", function()
			UI.Tween("notice", 0.3, 1, 0, function(v) f:SetAlpha(v) end, "out", function() f:Hide() end, 2.8)
		end)
	end)
end

---------------------------------------------------------------- Schwebeknopf
local function movable(f, onStop)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function() UI.Stop("phone") f:StartMoving() end)
	f:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		f:SetUserPlaced(false)
		local s = f:GetScale()
		local x, y = f:GetCenter()
		local ux, uy = UIParent:GetCenter()
		onStop(x - ux / s, y - uy / s)
	end)
end

-- Unsichtbarer Griff: Ziehen verschiebt das ganze Handy
function UI.Grip(parent, level)
	local g = CreateFrame("Frame", nil, parent)
	g:SetFrameLevel(level)
	g:EnableMouse(true)
	g:RegisterForDrag("LeftButton")
	g:SetScript("OnDragStart", function() phone:GetScript("OnDragStart")(phone) end)
	g:SetScript("OnDragStop", function() phone:GetScript("OnDragStop")(phone) end)
	return g
end

local function buildBubble()
	bubble = CreateFrame("Button", "StammtischBubble", UIParent)
	bubble:SetSize(50, 50)
	bubble:SetFrameStrata("MEDIUM")
	local l = UI.Icon(bubble, 50)
	l:SetPoint("CENTER")
	UI.OnStyle(function(s) ns.SetHead(l.t, s) end)
	bubble.badge = UI.Dot(bubble, 22, 12)
	bubble.badge:SetPoint("CENTER", bubble, "TOPRIGHT", -3, -3)
	bubble.count = bubble.badge.count
	bubble.tag = UI.Tag(bubble, 100, 30, 13)
	bubble.tag:SetPoint("RIGHT", bubble, "LEFT", -6, 0)
	bubble.tagText = bubble.tag.t
	bubble:SetScript("OnClick", function() ns.TogglePhone() end)
	bubble:SetScript("OnEnter", function() l:SetSize(54, 54) end)
	bubble:SetScript("OnLeave", function() l:SetSize(50, 50) end)
	movable(bubble, function(x, y) ns.db.opts.bubblePos = { x, y } bubble:ClearAllPoints() bubble:SetPoint("CENTER", UIParent, "CENTER", x, y) end)
	local bp = ns.db.opts.bubblePos
	if bp then bubble:SetPoint("CENTER", UIParent, "CENTER", bp[1], bp[2]) else bubble:SetPoint("RIGHT", UIParent, "RIGHT", -24, -40) end
	bubble:SetShown(ns.db.opts.bubble)
end

---------------------------------------------------------------- Aufbau
function ns.CreateUI()
	UI.Restyle() -- Schriftfarben des gewählten Styles, bevor etwas gebaut wird
	phone = CreateFrame("Frame", "StammtischFrame", UIParent)
	phone:SetSize(W + 24, H + 24)
	phone:SetFrameStrata("HIGH")
	phone:SetToplevel(true)
	phone:EnableMouse(true)
	phone:SetScale(UI.PixelScale(ns.db.opts.scale))
	phone:Hide()
	phone:SetClampRectInsets(-36, 36, 70, -70)
	movable(phone, function(x, y) ns.db.opts.pos = { x, y } placePhone(0) end)

	screen = CreateFrame("Frame", nil, phone)
	screen:SetSize(W, H)
	screen:SetPoint("CENTER")
	screen:SetClipsChildren(true)
	screen.base = UI.Tex(screen, nil, "BACKGROUND", -7, 0.08, 0.06, 0.05) screen.base:SetAllPoints()
	screen.pic = UI.Tex(screen, nil, "BACKGROUND", -6) screen.pic:SetAllPoints()
	-- füllt die Rundungen des Rahmens, die über den Bildschirm hinausgehen
	local under = UI.Tex(phone, nil, "BACKGROUND", -8)
	under:SetPoint("TOPLEFT", screen, "TOPLEFT", -8, 0)
	under:SetPoint("BOTTOMRIGHT", screen, "BOTTOMRIGHT", 8, -12)
	screen.under = under
	UI.OnStyle(function() ns.SetBackground(under, "style") end)
	screen.shade = UI.Tex(screen, nil, "BACKGROUND", -5, 0, 0, 0) screen.shade:SetAllPoints()
	UI.screen = screen
	function UI.ApplyBackground()
		local own = ns.SetBackground(screen.pic, ns.db.opts.bg)
		local v = ns.Style().light and 1 or 0 -- „Hell" hellt auf, sonst wäre die dunkle Schrift auf dunklen Bildern weg
		screen.shade:SetVertexColor(v, v, v, own and 0 or v * 0.6 + ns.db.opts.dim * (1 - v * 0.6))
	end
	local acc = 0
	screen:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if acc > 5 or not screen.clockSet then
			acc, screen.clockSet = 0, true
			local h, m = GetGameTime()
			screen.clock:SetText(string.format("%02d:%02d", h, m))
		end
	end)

	-- Statuszeile, auch Griff zum Verschieben (Klicks gehen ans Gehäuse durch)
	local bar = UI.Frame(screen, W, 26)
	bar:SetPoint("TOP")
	bar:SetFrameLevel(screen:GetFrameLevel() + 112)
	screen.clock = UI.Text(bar, 12, "", C.white, UI.TEXT, "LEFT")
	screen.clock:SetPoint("LEFT", 17, -4)
	screen.online = UI.Text(bar, 12, "0", C.white, UI.TEXT, "RIGHT")
	screen.online:SetPoint("RIGHT", -19, -4)
	local ic = UI.Tex(bar, "i_guild", "OVERLAY", 0, C.title, 1)
	ic:SetSize(13, 13)
	ic:SetPoint("RIGHT", screen.online, "LEFT", -4, 0)

	-- zwei Ebenen mit je einer Leiste
	for name, d in pairs(decks) do
		d.frame = CreateFrame("Frame", nil, screen)
		d.frame:SetSize(W, UI.PAGE_H)
		d.frame:SetPoint("TOPLEFT", 0, -UI.PAGE_TOP)
		local df = UI.Frame(screen, 246, 54)
		df:SetPoint("BOTTOM", 0, -3)
		df:SetFrameLevel(screen:GetFrameLevel() + 80)
		df:EnableMouse(true)
		d.dockFrame = df
		-- „Dunkel": die Symbole liegen auf einer runden Glasleiste
		local shelf = UI.Slice(df, 11, C.white, 1, "BACKGROUND", -1, -4, 3, -4, 1, "panel2")
		UI.OnStyle(function(s) shelf:Shown(s.flat or false) df:SetPoint("BOTTOM", 0, s.flat and 3 or -3) end)
		local sub = d.depth > 0
		d.x0 = sub and 38 or 1
		d.cw = (244 - (sub and 37 or 0)) / d.show
		d.view = d.show
		d.strip = UI.Frame(df, d.cw * d.view, 60)
		d.strip:SetPoint("LEFT", d.x0, 0)
		d.strip:SetClipsChildren(name == "games")
		d.isize, d.grow = name == "games" and 29 or 33, name == "games" and 5 or 6
		local function item(icon, x, w, fn, on)
			local b = UI.Frame(on or df, w, 54, "Button")
			b:SetPoint("LEFT", x, 0)
			b:SetFrameLevel(df:GetFrameLevel() + 3)
			b.icon = UI.Icon(b, 24, icon)
			b.icon:SetPoint("CENTER", 0, 1)
			b.badge = UI.Dot(b, 14)
			b.badge:SetPoint("CENTER", 14, 14)
			b.badge:Hide()
			b:SetScript("OnClick", fn)
			return b
		end
		if sub then
			d.home = item(d.back, 0, 34, function() UI.GoKey(d.back) end)
			d.home.icon:SetSize(27, 27)
			local bar = UI.Tex(df, nil, "ARTWORK", 0, C.gold, 0.35)
			bar:SetSize(1, 24)
			bar:SetPoint("LEFT", 36, 0)
		end
		d.knob = UI.Frame(d.strip, d.cw - 3, 46)
		d.knob:SetFrameLevel(df:GetFrameLevel() + 1)
		local kg = UI.Tex(d.knob, "glow", "BACKGROUND", 0, 1, 0.42, 0.10, 0.85)
		kg:SetPoint("CENTER") kg:SetSize(d.isize * 2.1, d.isize * 2.1) kg:SetBlendMode("ADD")
		UI.OnStyle(function(s)
			local z = d.isize * (s.flat and 1.42 or 2.1)
			kg:SetTexture(ns.PATH .. "Textures\\" .. (s.flat and s.id .. "_sq_d" or "glow")) kg:SetBlendMode(s.flat and "BLEND" or "ADD") kg:SetSize(z, z)
			if s.flat then kg:SetVertexColor(1, 1, 1, 1) else kg:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], 0.8) end
		end)
		for i, icon in ipairs(d.icons) do
			d.dock[i] = item(icon, d.x0 + (i - 1) * d.cw, d.cw, function() UI.GoKey(d.keys[i]) end, d.strip)
		end
	end
	function UI.PhoneShown() return phone:IsShown() end
	function UI.PhoneScale() return phone:GetEffectiveScale() end

	buildBubble()
	UI.BuildGames()
	UI.BuildDice()
	UI.BuildRound()
	UI.BuildApps()
	UI.BuildLists()
	UI.BuildChat()
	buildNotice()
	buildToast()

	-- Zahnrad und Einklappen oben rechts, bleiben beim Wischen stehen
	local min = UI.Button(screen, 33, 33, nil, "glass", "minus", function() ns.ClosePhone() end)
	min:SetPoint("TOPRIGHT", -9, -29)
	min:SetFrameLevel(screen:GetFrameLevel() + 85)
	local gear = UI.Button(screen, 33, 33, nil, "glass", "gear", function() UI.OpenSettings() end)
	gear:SetPoint("RIGHT", min, "LEFT", -6, 0)
	gear:SetFrameLevel(screen:GetFrameLevel() + 85)

	local line = UI.Frame(screen, W, 30)
	line:SetPoint("TOP", 0, -55)
	line:SetFrameLevel(screen:GetFrameLevel() + 78)
	UI.Line(line, 0)
	-- auch die Kopfzeile mit dem Titel ist ein Griff
	local head = UI.Grip(screen, screen:GetFrameLevel() + 79)
	head:SetPoint("TOPLEFT") head:SetPoint("BOTTOMRIGHT", screen, "TOPRIGHT", -88, -60)

	UI.BuildCase(phone, screen)
	UI.BuildMore()
	UI.BuildGold()
	UI.BuildCall()
	UI.BuildMinimap()
	UI.BuildWindow()
	UI.OnStyle(function() UI.ApplyBackground() end)

	placePhone(0)
	setPos(decks.main, 1)
	setPos(decks.apps, 1)
	setPos(decks.games, 1)
	setLayer(0)
	UI.Badges()
end

---------------------------------------------------------------- Reaktionen
ns.On("INVITED", function() nextToast() UI.Badges() end)
ns.On("INVITES", function() nextToast() UI.Badges() end)
ns.On("UNREAD", function() UI.Badges() end)
ns.On("SEARCH", function() if screen then UI.Badges() end end)
ns.On("WEEK", function() if screen then UI.Badges() end end)
ns.On("PLAYERS", function() if screen then UI.Badges() end end)
ns.On("MATCH", function() UI.Badges() end)
ns.On("START", function(m) ns.reopen = nil if ns.InCombat() and ns.db.opts.combatHide then return end if ns.db.opts.bigGames or UI.popped == m.game then UI.PopOut(m.game) else ns.OpenPhone(m.game) end end)
ns.On("YOURTURN", function(m)
	if not UI.Visible(m.game) then
		ns.Sound("turn")
		UI.Tween("bubble", 0.5, 0, 1, function(v) local s = math.sin(v * math.pi * 3) * (1 - v) * 7 bubble.tag:SetPoint("RIGHT", bubble, "LEFT", -6 + s, 0) end, "linear")
	end
end)
ns.On("NUDGED", function(m)
	ns.Sound("notify")
	if phone:IsShown() and not UI.WindowShown() then
		UI.Tween("shake", 0.45, 0, 1, function(v) screen:SetPoint("CENTER", math.sin(v * math.pi * 6) * (1 - v) * 6, 0) end, "linear")
	end
	ns.Fire("NOTICE", m.oppName .. " wartet auf deinen Zug.")
end)

ns.Event("PLAYER_REGEN_DISABLED", function()
	if phone and phone:IsShown() and ns.db.opts.combatHide then
		ns.reopen = true
		ns.ClosePhone()
	end
end)
ns.Event("PLAYER_REGEN_ENABLED", function()
	if not phone then return end
	if ns.reopen then ns.reopen = nil ns.OpenPhone() end
	nextToast()
end)
