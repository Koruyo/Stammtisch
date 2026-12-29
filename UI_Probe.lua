-- Stammtisch – UI_Probe: Testfenster (/handy goldtest). Gespielter Gegner, gespielter Handel, kein echtes Gold.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local SAND = UI.hex("e8d8b8")
local GOLD = 10000
local WW, HH = 340, 418

local win
local function create()
	local P = ns.Probe2
	win = CreateFrame("Frame", "StammtischProbe", UIParent)
	win:SetSize(WW, HH)
	win:SetPoint("CENTER", -260, 60)
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", function() win:StartMoving() end)
	win:SetScript("OnDragStop", function() win:StopMovingOrSizing() win:SetUserPlaced(false) end)
	win:Hide()
	UI.Back(win, -2)
	UI.Slice(win, 14, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	local function text(p, size, s, x, y, col, font) local t = UI.Text(p, size, s, col or SAND, font, "LEFT") t:SetPoint("TOPLEFT", x, y) return t end
	text(win, 18, "Testmodus", 18, -15, C.gold, UI.DISPLAY)
	text(win, 11.5, "Testgobbo ist nur gespielt, hier fließt kein Gold.", 18, -38)
	UI.Button(win, 30, 30, nil, "glass", "close", function() win:Hide() end):SetPoint("TOPRIGHT", -12, -12)

	local IN = WW - 36
	-- Spiel und Einsatz
	local list, icons = {}, {}
	for _, g in ipairs(ns.GAMES) do if ns.GOLD[g] then list[#list + 1] = g icons[#icons + 1] = { icon = g } end end
	local game = list[1]
	local name
	local seg = UI.Segment(win, IN, 32, icons, function(i) game = list[i] name:SetText(ns.GAME_NAME[game]) end)
	seg:SetPoint("TOP", 0, -60)
	seg:Select(1, true)
	name = UI.Text(win, 12, ns.GAME_NAME[game], C.white) name:SetPoint("TOP", 0, -97)
	local row = UI.StakeRow(win, IN) row:SetPoint("TOP", 0, -114)
	win.row = row
	local half = (IN - 10) / 2
	UI.Button(win, half, 36, "Er fordert mich", "gold", nil, function()
		local v = row:Ask()
		if v ~= false then P.Challenge(game, nil, v) end
	end, 13):SetPoint("TOPLEFT", 18, -151)
	UI.Button(win, half, 36, "Ich fordere ihn", "gold", nil, function()
		local v = row:Ask()
		if v ~= false then ns.Invite(game, P.NAME, nil, v or nil) end
	end, 13):SetPoint("TOPRIGHT", -18, -151)

	-- Verhalten
	local MOOD = { "play", "no", "gone" }
	local mood = UI.Segment(win, IN, 30, { "spielt mit", "lehnt ab", "verschwindet" }, function(i) P.mood = MOOD[i] end)
	mood:SetPoint("TOP", 0, -195)

	-- sein Stand: positiv heißt, ich schulde ihm
	text(win, 11.5, "Er nennt beim Vergleich diesen Stand:", 18, -236)
	local mine = 1
	local side = UI.Segment(win, 176, 30, { "ich schulde", "er schuldet" }, function(i) mine = i == 1 and 1 or -1 end)
	side:SetPoint("TOPLEFT", 18, -253)
	side:Select(1, true)
	win.say = UI.GoldEdit(win, 58, 28) win.say:SetPoint("TOPLEFT", 200, -254)
	win.say.edit:SetText("100")
	UI.Button(win, 58, 30, "Sagen", "glass", nil, function()
		win.say.edit:ClearFocus()
		local v = tonumber(win.say.edit:GetText())
		if v then P.Say(v == 0 and 0 or mine * v * GOLD) end
	end, 12):SetPoint("TOPRIGHT", -18, -253)
	UI.Button(win, IN, 32, "Deckel ansehen", "glass", nil, function() ns.OpenPhone("deckel") end, 13):SetPoint("TOP", 0, -291)

	-- gespielter Handel
	local open = UI.Button(win, IN, 38, "Handel öffnen", "gold", nil, function() P.TradeOpen() end, 14)
	open:SetPoint("TOP", 0, -360)
	local note = UI.Text(win, 11, "Zählt nur, wenn etwas auf seinem Deckel steht.", SAND) note:SetPoint("TOP", 0, -338)
	local deal = UI.Frame(win, WW, 80) deal:SetPoint("BOTTOM", 0, 8)
	deal:Hide()
	text(deal, 12, "Er gibt", 18, -8) text(deal, 12, "Ich gebe", 176, -8)
	local a, b = UI.GoldEdit(deal, 74, 26), UI.GoldEdit(deal, 74, 26)
	a:SetPoint("TOPLEFT", 74, -2) b:SetPoint("TOPRIGHT", -18, -2)
	win.he, win.me = a.edit, b.edit
	local function put() P.TradeSet((tonumber(win.he:GetText()) or 0) * GOLD, (tonumber(win.me:GetText()) or 0) * GOLD) end
	win.he.typed, win.me.typed = put, put
	UI.Button(deal, half, 36, "Abschließen", "green", nil, function() P.TradeClose(true) end, 13):SetPoint("BOTTOMLEFT", 18, 8)
	UI.Button(deal, half, 36, "Abbrechen", "red", nil, function() P.TradeClose(false) end, 13):SetPoint("BOTTOMRIGHT", -18, 8)
	local bar = UI.TradeBar(win, true)
	bar:SetPoint("TOP", win, "BOTTOM", 0, -4)
	local was = false
	ns.On("TRADE", function()
		local n = ns.Trade.now
		local on = n ~= nil and not n.shut and ns.Trade.api ~= ns.Trade.real
		if on and not was then win.he:SetText("0") win.me:SetText("0") end
		was = on
		deal:SetShown(on) open:SetShown(not on) note:SetShown(not on)
	end)

	function win.Fresh() row.edit:SetText("50") row:Set(true) mood:Select(1, true) end
	win:SetScript("OnHide", function() P.Stop() end)
end

function ns.OpenGoldTest()
	if not win then create() end
	if win:IsShown() then return end
	ns.Probe2.Start()
	win:Show()
	win.Fresh()
	win:SetScale(UI.PixelScale(1))
	ns.Fire("TRADE")
end
