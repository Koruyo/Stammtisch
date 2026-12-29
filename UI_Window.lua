-- Stammtisch – UI_Window: Spiele im eigenen, größeren Fenster statt im Handy
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W
local WH = 502 -- Höhe des Fensters in Einheiten des Handys

local win, inner
local held = {} -- Seiten zeigen einen Hinweis, solange ihr Spiel im Fenster ist

-- Beim Umhängen die Ebenen aller Kinder behalten
local function rehang(f, parent, level)
	local base, list = f:GetFrameLevel(), {}
	local function walk(x) list[#list + 1] = { x, x:GetFrameLevel() - base } for _, c in ipairs({ x:GetChildren() }) do walk(c) end end
	walk(f)
	f:SetParent(parent)
	for _, e in ipairs(list) do e[1]:SetFrameLevel(level + e[2]) end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
end

local function place()
	local p = ns.db.opts.gamePos
	win:ClearAllPoints()
	if p then win:SetPoint("CENTER", UIParent, "CENTER", p[1], p[2]) else win:SetPoint("CENTER", UIParent, "CENTER", 0, -34) end
end
local function setScale(v)
	local o = ns.db.opts
	v = math.max(1, math.min(2, math.floor(v * 10 + 0.5) / 10))
	local old = win:GetScale()
	o.gameScale = v
	win:SetScale(UI.PixelScale(v))
	if o.gamePos then local k = old / win:GetScale() o.gamePos = { o.gamePos[1] * k, o.gamePos[2] * k } end
	place()
end

local function create()
	win = CreateFrame("Frame", "StammtischGame", UIParent)
	win:SetSize(W + 20, WH + 20)
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:EnableMouse(true)
	win:SetMovable(true)
	win:SetClampedToScreen(true)
	win:SetClampRectInsets(0, 0, 60, 0)
	win:Hide()
	-- Drache sitzt hinter der oberen Kante
	local lv = win:GetFrameLevel()
	local crown = UI.Frame(win, 262, 88)
	crown:SetPoint("BOTTOM", win, "TOP", 0, -14)
	crown:SetFrameLevel(lv)
	local kt = UI.STex(crown, "krone", "BACKGROUND") kt:SetAllPoints()
	win.crown = crown
	local body = UI.Frame(win, W + 20, WH + 20)
	body:SetPoint("CENTER")
	body:SetFrameLevel(lv + 1)
	UI.Slice(body, 13, C.white, 1, "BACKGROUND", -2, 0, 0, 0, 0, "panel2"):Window()
	UI.Back(body, -3, true, { 0, 0, 0, 0 })
	inner = UI.Frame(body, W, WH)
	inner:SetPoint("CENTER")
	inner:SetFrameLevel(lv + 2)
	inner:SetClipsChildren(true)
	local bg = UI.Tex(inner, nil, "BACKGROUND", -6) bg:SetPoint("BOTTOMLEFT") bg:SetPoint("BOTTOMRIGHT") bg:SetHeight(600)
	UI.OnStyle(function() ns.SetBackground(bg, "style") end)

	local head = UI.Frame(win, W + 20, 60)
	head:SetPoint("TOP")
	head:SetFrameLevel(lv + 90)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() win:StartMoving() end)
	head:SetScript("OnDragStop", function()
		win:StopMovingOrSizing()
		win:SetUserPlaced(false)
		local s = win:GetScale()
		local x, y = win:GetCenter()
		local ux, uy = UIParent:GetCenter()
		ns.db.opts.gamePos = { x - ux / s, y - uy / s }
		place()
	end)
	local line = UI.Line(head, -39)
	line:SetPoint("TOP", 0, -39)
	win.title = UI.Text(head, 15, "", C.white, UI.DISPLAY, "LEFT")
	win.title:SetPoint("LEFT", head, "TOPLEFT", 24, -28)
	win.title:SetWidth(148)
	local function small(icon, x, fn)
		local b = UI.Button(head, 27, 27, nil, "glass", icon, fn)
		b:SetPoint("TOPRIGHT", x, -14)
		return b
	end
	small("small", -18, function() UI.Dock() end)
	small("plus", -49, function() setScale(ns.db.opts.gameScale + 0.1) end)
	small("minus", -80, function() setScale(ns.db.opts.gameScale - 0.1) end)

	-- Kurze Meldungen, wenn das Handy zu ist
	local n = UI.Frame(win, W - 30, 36)
	n:SetFrameLevel(lv + 120)
	UI.Back(n, -2, true)
	UI.Slice(n, 11, UI.hex("14151f"), 0.96)
	n.t = UI.Text(n, 12, "") n.t:SetWordWrap(true) n.t:SetWidth(W - 52) n.t:SetPoint("CENTER")
	n:Hide()
	function UI.WindowNotice(text)
		if not win:IsShown() then return false end
		n.t:SetText(text)
		n:SetHeight(math.max(36, n.t:GetStringHeight() + 18))
		n:Show()
		UI.Tween("winnotice", 0.25, 0, 1, function(v) n:SetAlpha(v) n:SetPoint("TOP", win, "TOP", 0, -52 - 12 * v) end, "out", function()
			UI.Tween("winnotice", 0.3, 1, 0, function(v) n:SetAlpha(v) end, "out", function() n:Hide() end, 2.6)
		end)
		return true
	end
	win:SetScale(UI.PixelScale(ns.db.opts.gameScale))
	place()
	-- /reload oder Ruhezustand: nie ein Spiel im unsichtbaren Fenster lassen
	win.inner = inner
end

-- Hinweis auf der Handyseite, wenn das Spiel gerade im Fenster läuft
local function note(game)
	local h = held[game]
	if h then return h end
	local page = UI.GameView[game].page
	h = UI.Frame(page, W, UI.PAGE_H)
	h:SetPoint("TOPLEFT")
	local card = UI.Panel(h, W - 32, 150, 11, 0.3)
	card:SetPoint("TOP", 0, -130)
	local p = UI.Piece(card, 48, UI.PROPS[game][1]) p:SetPoint("TOP", 0, -14)
	local t = UI.Text(card, 13, "Läuft gerade im großen Fenster", C.white) t:SetPoint("TOP", 0, -72)
	local b = UI.Button(card, 200, 38, "Zurück ins Handy", "gold", "small", function() UI.Dock() end, 13)
	b:SetPoint("BOTTOM", 0, 14)
	h:Hide()
	held[game] = h
	return h
end

local function paintButtons()
	for g, v in pairs(UI.GameView) do v.tab.pop:Icon(UI.popped == g and "small" or "big") end
end

-- Spiel aus dem Handy ins Fenster holen
function UI.PopOut(game)
	if not ns.matches[game] then return end
	if not win then create() end
	if UI.popped == game then win:Show() return end
	if UI.popped then UI.Dock(true) end
	UI.popped = game
	local v = UI.GameView[game]
	local lv = inner:GetFrameLevel()
	rehang(v.tab, inner, lv + 2)
	rehang(v.res, inner, lv + 40)
	note(game):Show()
	win.title:SetText(ns.GAME_NAME[game])
	local z = 17
	win.title:SetWidth(0)
	win.title:SetFont(UI.DISPLAY, z, "")
	while z > 9 and win.title:GetStringWidth() > 146 do z = z - 0.5 win.title:SetFont(UI.DISPLAY, z, "") end
	UI.WindowCrown()
	win:Show()
	paintButtons()
	UI.Tween("gamewin", 0.28, 0, 1, function(a) win:SetAlpha(math.min(1, a)) end, "out")
	ns.Sound("swoosh")
	UI.Badges()
end
-- und wieder zurück
function UI.Dock(quiet)
	local game = UI.popped
	if not game then return end
	UI.popped = nil
	local v = UI.GameView[game]
	local lv = v.page:GetFrameLevel()
	rehang(v.tab, v.page, lv + 1)
	rehang(v.res, v.page, lv + 32)
	note(game):Hide()
	win:Hide()
	paintButtons()
	if not quiet and ns.matches[game] then ns.OpenPhone(game) end
	UI.Badges()
end
function UI.TogglePop(game) if UI.popped == game then UI.Dock() else UI.PopOut(game) end end
function UI.WindowShown(game) return win ~= nil and win:IsShown() and UI.popped ~= nil and (game == nil or UI.popped == game) end
function UI.WindowCrown() if win then win.crown:SetShown(ns.db.opts.dragonFrame and not ns.Style().plain and not ns.Style().flat) end end

function UI.BuildWindow()
	ns.On("MATCH", function(game) if UI.popped == game and not ns.matches[game] then UI.Dock(true) end end)
end

local hidden
ns.Event("PLAYER_REGEN_DISABLED", function() if ns.db.opts.combatHide and UI.WindowShown() then hidden = true win:Hide() end end)
ns.Event("PLAYER_REGEN_ENABLED", function() if hidden then hidden = nil if UI.popped then win:Show() end end end)
