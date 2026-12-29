-- Stammtisch – UI_Test: Grafik-Test. Zeigt, welche Modelle, Rahmen, Hintergründe und Symbole dieser
-- Client wirklich hat, und sammelt per Klick, was gefällt. Nur zum Aussuchen, kein Teil des Handys.
local _, ns = ...
local UI = ns.UI
local C = UI.C
local WW, HH = 940, 640

-- 3D-Modelle über die Nummer des NSCs
local BOSSES = {
	{ 10184, "Onyxia" }, { 11583, "Nefarian" }, { 13020, "Vaelastrasz" }, { 11983, "Feuerschwinge" }, { 14020, "Chromaggus" }, { 12017, "Brutwächter" },
	{ 11502, "Ragnaros" }, { 11982, "Magmadar" }, { 36597, "Lichkönig" }, { 15990, "Kel'Thuzad" }, { 15989, "Saphiron" }, { 22917, "Illidan" },
	{ 6109, "Azuregos" }, { 14887, "Ysondre" }, { 14888, "Lethon" }, { 14889, "Smariss" }, { 14890, "Taerar" }, { 10339, "Gyth" },
	{ 10429, "Rend" }, { 14834, "Hakkar" }, { 15727, "C'Thun" }, { 12397, "Kazzak" }, { 11988, "Golemagg" }, { 14601, "Schattenschwinge" },
}
local WHELPS = {
	{ 11262, "Onyxia-Welpe" }, { 7543, "Dunkler Welpling" }, { 7544, "Purpurwelpling" }, { 7545, "Smaragdwelpling" }, { 7547, "Azurwelpling" }, { 7047, "Schwarzer Brütling" },
	{ 1042, "Roter Welpe" }, { 1069, "Purpurner Welpe" }, { 7044, "Schwarzer Drache" }, { 7045, "Sengender Drache" }, { 740, "Schwarzer Drachenbrut" }, { 1045, "Roter Drachenbrut" },
	{ 1748, "Prestor" }, { 10162, "Lord Victor" }, { 12435, "Razorgore" }, { 11981, "Flammenmaul" }, { 26917, "Alexstrasza" }, { 27990, "Krasus" },
}
local BACKS = {
	"Interface\\FrameGeneral\\UI-Background-Marble", "Interface\\FrameGeneral\\UI-Background-Rock", "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
	"Interface\\DialogFrame\\UI-DialogBox-Gold-Background", "Interface\\AchievementFrame\\UI-Achievement-Parchment", "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal",
	"Interface\\AchievementFrame\\UI-GuildAchievement-Parchment", "Interface\\QuestFrame\\QuestBG", "Interface\\BankFrame\\Bank-Background", "Interface\\Collections\\CollectionsBackgroundTile",
}
for _, n in ipairs({ "OnyxiasLair", "Onyxia", "BlackwingLair", "MoltenCore", "BlackrockDepths", "BlackrockSpire", "Naxxramas", "Northrend", "Kalimdor", "EasternKingdom", "Azeroth",
	"Deadmines", "Stratholme", "Scholomance", "ZulGurub", "AhnQiraj", "RuinsofAhnQiraj", "Orgrimmar", "Stormwind", "DeeprunTram", "Uldaman", "Gnomeregan", "SunkenTemple", "WailingCaverns", "IcecrownCitadel" }) do
	BACKS[#BACKS + 1] = "Interface\\Glues\\LoadingScreens\\LoadScreen" .. n
end
for _, n in ipairs({ "Default", "BlackwingDescent", "MoltenCore", "BlackwingLair", "OnyxiasLair", "BlackrockCaverns", "Firelands", "Deadmines", "IcecrownCitadel", "Naxxramas", "ZulGurub", "UpperBlackrockSpire" }) do
	BACKS[#BACKS + 1] = "Interface\\EncounterJournal\\UI-EJ-BACKGROUND-" .. n
	BACKS[#BACKS + 1] = "Interface\\EncounterJournal\\UI-EJ-LOREBG-" .. n
end
for _, n in ipairs({ "OnyxiaEncounter", "MoltenCore", "BlackrockSpire", "BlackwingDescent", "BlackrockDepths", "IcecrownCitadel", "Naxxramas", "Firelands" }) do BACKS[#BACKS + 1] = "Interface\\LFGFrame\\UI-LFG-BACKGROUND-" .. n end
local ATLAS = {}
for _, c in ipairs({ "warrior-fury", "paladin-holy", "hunter-beastmastery", "rogue-assassination", "priest-shadow", "shaman-elemental", "mage-fire", "mage-frost", "warlock-destruction", "druid-restoration", "evoker-devastation" }) do ATLAS[#ATLAS + 1] = "talents-background-" .. c end
for _, c in ipairs({ "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid", "evoker" }) do ATLAS[#ATLAS + 1] = "dressingroom-background-" .. c end
local ICONS = {}
local function add(...) for i = 1, select("#", ...) do ICONS[#ICONS + 1] = (select(i, ...)) end end
add("Achievement_Boss_Onyxia", "Achievement_Boss_Nefarion", "Achievement_Boss_Ragnaros", "Achievement_Boss_LichKing", "Achievement_Boss_Chromaggus", "Achievement_Boss_KelThuzad_01", "Achievement_Boss_Illidan",
	"INV_Misc_Head_Dragon_01", "INV_Misc_Head_Dragon_Black", "INV_Misc_Head_Dragon_Red", "INV_Misc_Head_Dragon_Bronze", "INV_Misc_Head_Dragon_Blue", "INV_Misc_Head_Dragon_Green",
	"Ability_Mount_Drake_Red", "Ability_Mount_Drake_Azure", "Ability_Mount_Drake_Bronze", "Ability_Mount_Drake_Blue", "Ability_Mount_Drake_Twilight", "Ability_Mount_Drake_Proto",
	"INV_DragonWhelpCataclysm", "INV_Pet_BabyDragon", "INV_BabyDragon", "INV_Misc_BlackDragonWhelp", "INV_Pet_BabyBlackDragon", "Ability_Mount_BlackDragon", "Achievement_WorldEvent_Whelp",
	"INV_Misc_MonsterScales_02", "INV_Misc_MonsterScales_05", "INV_Misc_MonsterScales_07", "INV_Misc_MonsterScales_08", "INV_Misc_MonsterScales_13", "INV_Misc_MonsterScales_14", "INV_Misc_MonsterScales_15",
	"INV_Misc_MonsterClaw_01", "INV_Misc_MonsterClaw_02", "INV_Misc_MonsterClaw_03", "INV_Misc_MonsterClaw_04", "INV_Misc_MonsterHorn_03", "INV_Misc_MonsterFang_01", "INV_Misc_Bone_ElfSkull_01",
	"INV_Egg_01", "INV_Egg_02", "INV_Egg_03", "INV_Egg_04", "Spell_Fire_Fire", "Spell_Fire_FlameShock", "Spell_Fire_Incinerate", "Spell_Fire_SelfDestruct", "Spell_Fire_SoulBurn", "Spell_Fire_LavaSpawn",
	"Spell_Frost_FrostBolt02", "Spell_Frost_FrostNova", "Spell_Frost_Glacier", "Spell_Shadow_ShadowBolt", "Spell_Shadow_DeathCoil", "Spell_Shadow_RaiseDead", "Spell_Nature_Lightning", "Spell_Holy_HolyBolt",
	"INV_Axe_02", "INV_Axe_09", "INV_Axe_12", "INV_Shield_04", "INV_Shield_05", "INV_Shield_06", "INV_Shield_09", "INV_Sword_27", "INV_Sword_39", "INV_Hammer_20", "INV_Weapon_ShortBlade_05", "INV_Weapon_ShortBlade_12",
	"INV_Stone_15", "INV_Stone_10", "INV_Stone_WeightStone_05", "INV_Ore_Copper_01", "INV_Ore_Mithril_02", "INV_Ore_Thorium_02", "INV_Scroll_01", "INV_Scroll_05", "INV_Misc_Note_01", "INV_Letter_15",
	"INV_Misc_Coin_01", "INV_Misc_Coin_02", "INV_Misc_Coin_03", "INV_Misc_Coin_04", "INV_Misc_Coin_05", "INV_Misc_Coin_06", "INV_Misc_Gem_Ruby_01", "INV_Misc_Gem_Sapphire_01", "INV_Misc_Gem_Emerald_01",
	"INV_Misc_Gem_Diamond_01", "INV_Misc_Gem_Topaz_01", "INV_Misc_Gem_Amethyst_01", "INV_Misc_Gem_Pearl_04", "INV_Misc_Orb_01", "INV_Misc_Orb_02", "INV_Misc_Orb_03", "INV_Misc_Orb_04", "INV_Misc_Orb_05",
	"INV_Potion_54", "INV_Potion_76", "INV_Potion_52", "INV_Mushroom_11", "INV_Misc_Herb_07", "INV_Misc_Flower_02", "INV_Crown_01", "INV_Crown_02", "INV_Misc_Rune_01", "INV_Misc_Horn_01", "INV_Misc_Bell_01",
	"INV_BannerPVP_01", "INV_BannerPVP_02", "INV_Misc_Dice_01", "INV_Misc_Dice_02", "INV_Misc_Gear_01", "INV_Letter_11", "INV_ValentinesCard01", "Ability_Hunter_Pet_Wolf", "Ability_Hunter_BeastCall")

local win
local results = { have = {}, miss = {}, like = {} }
local function fileThere(p)
	if not GetFileIDFromPath then return true end
	local id = GetFileIDFromPath(p)
	return id ~= nil and id ~= 0
end

---------------------------------------------------------------- Seiten
local function modelPage(list, tag)
	return { cols = 6, rows = 3, list = list, kind = "model", tag = tag }
end
local function build()
	local pages = { { "Bosse", modelPage(BOSSES, "NSC") }, { "Welpen und Drachen", modelPage(WHELPS, "NSC") } }
	local frames = {}
	if NineSliceLayouts then for k in pairs(NineSliceLayouts) do if type(k) == "string" then frames[#frames + 1] = { k, k } end end end
	table.sort(frames, function(a, b) return a[1] < b[1] end)
	for _, b in ipairs({ { "UI-DialogBox-Border", "Interface\\DialogFrame\\UI-DialogBox-Border", 32 }, { "UI-DialogBox-Gold-Border", "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", 32 },
		{ "UI-Tooltip-Border", "Interface\\Tooltips\\UI-Tooltip-Border", 16 }, { "UI-Achievement-WoodBorder", "Interface\\AchievementFrame\\UI-Achievement-WoodBorder", 32 } }) do
		if fileThere(b[2]) then table.insert(frames, 1, { b[1], b[1], file = b[2], edge = b[3] }) end
	end
	pages[3] = { "Rahmen", { cols = 5, rows = 3, list = frames, kind = "frame", tag = "Rahmen" } }
	local backs = {}
	for _, p in ipairs(BACKS) do
		local short = p:match("([^\\]+)$")
		if fileThere(p) then backs[#backs + 1] = { p, short, file = p } else results.miss["Bild " .. short] = true end
	end
	for _, a in ipairs(ATLAS) do
		if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(a) then backs[#backs + 1] = { a, a, atlas = a } else results.miss["Atlas " .. a] = true end
	end
	pages[4] = { "Hintergründe", { cols = 6, rows = 2, list = backs, kind = "back", tag = "Bild" } }
	local icons = {}
	for _, n in ipairs(ICONS) do
		if fileThere("Interface\\Icons\\" .. n) then icons[#icons + 1] = { n, n, file = "Interface\\Icons\\" .. n } else results.miss["Icon " .. n] = true end
	end
	pages[5] = { "Icons", { cols = 12, rows = 6, list = icons, kind = "icon", tag = "Icon" } }
	return pages
end

local function report()
	local t = { "Stammtisch Grafik-Test " .. ns.VERSION .. ", Client " .. tostring((GetBuildInfo())) }
	local function part(title, set)
		local l = {}
		for k, v in pairs(set) do l[#l + 1] = v == true and k or (k .. "=" .. tostring(v)) end
		table.sort(l)
		t[#t + 1] = title .. " (" .. #l .. "): " .. table.concat(l, "; ")
	end
	part("GEFÄLLT", results.like)
	part("MODELLE DA", results.have)
	part("FEHLT", results.miss)
	return table.concat(t, "\n\n")
end

local function create()
	win = CreateFrame("Frame", "StammtischTest", UIParent)
	win:SetSize(WW, HH)
	win:SetPoint("CENTER")
	win:SetFrameStrata("DIALOG")
	win:EnableMouse(true)
	win:SetMovable(true)
	win:SetClampedToScreen(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", function() win:StartMoving() end)
	win:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
	UI.Slice(win, 10, UI.hex("1b1d2a"), 1)
	local title = UI.Text(win, 20, "Grafik-Test", C.gold, UI.DISPLAY, "LEFT") title:SetPoint("TOPLEFT", 20, -16)
	local hint = UI.Text(win, 12, "Klick an, was dir gefällt. Auf jeder Seite einen Screenshot machen, am Ende auf „Ergebnis“.", UI.hex("e8d8b8"), UI.TEXT, "LEFT")
	hint:SetPoint("TOPLEFT", 200, -22)
	local x = UI.Button(win, 32, 32, nil, "glass", "close", function() win:Hide() end) x:SetPoint("TOPRIGHT", -12, -10)
	local pages = build()
	local cur, off, zoom = 1, 0, 0
	local cells = {}
	local show
	local names = {}
	for i, p in ipairs(pages) do names[i] = p[1] end
	names[#names + 1] = "Ergebnis"
	local seg = UI.Segment(win, WW - 40, 34, names, function(i) cur, off = i, 0 show() end)
	seg:SetPoint("TOP", 0, -50)
	local foot = UI.Text(win, 13, "", C.white) foot:SetPoint("BOTTOM", 0, 24)
	local prev = UI.Button(win, 120, 36, "Zurück", "glass", nil, function() off = off - 1 show() end) prev:SetPoint("BOTTOMLEFT", 20, 12)
	local nxt = UI.Button(win, 120, 36, "Weiter", "gold", nil, function() off = off + 1 show() end) nxt:SetPoint("BOTTOMRIGHT", -20, 12)
	local head = UI.Button(win, 150, 36, "Kopf / ganz", "glass", nil, function() zoom = 1 - zoom show() end) head:SetPoint("BOTTOMLEFT", 150, 12)

	-- Ergebnis zum Kopieren
	local box = UI.Frame(win, WW - 40, HH - 160) box:SetPoint("TOP", 0, -94)
	UI.Slice(box, 10, C.black, 0.5)
	local info = UI.Text(box, 13, "Klick ins Feld, dann Strg+A und Strg+C. Füg den Text danach im Chat mit Claude ein.", C.gold) info:SetPoint("TOP", 0, -12)
	local edit = CreateFrame("EditBox", nil, box)
	edit:SetMultiLine(true)
	edit:SetSize(WW - 80, HH - 220)
	edit:SetPoint("TOP", 0, -40)
	edit:SetFont(UI.TEXT, 11, "")
	edit:SetAutoFocus(false)
	edit:SetScript("OnEscapePressed", function() edit:ClearFocus() end)
	box:SetClipsChildren(true)

	local AW, AH = WW - 40, HH - 150
	local function cell(i)
		if cells[i] then return cells[i] end
		local c = UI.Frame(win, 100, 100, "Button")
		c.bg = UI.Slice(c, 8, C.black, 0.45)
		c.glow = UI.Slice(c, 11, C.gold, 1, "BORDER", 0, 0, 0, 0, 0, "panel")
		c.tex = UI.Tex(c, nil, "ARTWORK")
		c.star = UI.Tex(c, "i_check", "OVERLAY", 2, C.green, 1) c.star:SetSize(22, 22) c.star:SetPoint("TOPRIGHT", -6, -6)
		c.no = UI.Text(c, 12, "", C.gold, UI.TEXT, "LEFT") c.no:SetPoint("TOPLEFT", 7, -5)
		c.name = UI.Text(c, 10, "", C.white) c.name:SetPoint("BOTTOM", 0, 5)
		c:SetScript("OnClick", function()
			results.like[c.key] = not results.like[c.key] or nil
			c.star:SetShown(results.like[c.key] or false)
			c.glow:Shown(results.like[c.key] or false)
		end)
		cells[i] = c
		return c
	end
	local gen = 0
	local function putModel(c, d)
		if not c.model then
			c.model = CreateFrame("PlayerModel", nil, c)
			c.model:SetPoint("TOPLEFT", 5, -20)
			c.model:SetPoint("BOTTOMRIGHT", -5, 20)
		end
		c.model:Show()
		local my = gen
		-- Unbekannte Modelle fragt der Client erst beim Server an, deshalb mehrere Versuche
		local function try(n)
			if my ~= gen or not c.model:IsVisible() then return end
			pcall(function()
				if n == 1 then c.model:ClearModel() end
				c.model:SetCreature(d[1])
				c.model:SetPortraitZoom(zoom)
				c.model:SetRotation(0.5)
			end)
			C_Timer.After(0.6, function()
				if my ~= gen then return end
				local ok, file = pcall(function() return c.model:GetModelFileID() end)
				local ok2, disp = pcall(function() return c.model:GetDisplayInfo() end)
				local there = ok and file and file ~= 0
				local id = "NSC " .. d[1] .. " " .. d[2]
				if there then
					results.have[id] = "Anzeige " .. tostring(ok2 and disp or "?") .. "/Datei " .. tostring(file)
					results.miss[id] = nil
					c.no:SetText(d[1] .. (ok2 and disp and disp ~= 0 and " / " .. disp or ""))
				elseif n < 4 then C_Timer.After(1, function() try(n + 1) end)
				else results.miss[id] = true c.no:SetText(d[1] .. " fehlt") end
			end)
		end
		try(1)
	end
	local function putFrame(c, d, w, h)
		c.holders = c.holders or {}
		local f = c.holders[d[1]]
		if not f then
			f = CreateFrame("Frame", nil, c, d.file and "BackdropTemplate" or nil)
			f:SetPoint("TOPLEFT", 16, -26)
			f:SetPoint("BOTTOMRIGHT", -16, 26)
			local ok = pcall(function()
				if d.file then f:SetBackdrop({ edgeFile = d.file, edgeSize = d.edge }) else NineSliceUtil.ApplyLayoutByName(f, d[1]) end
			end)
			if ok then results.have["Rahmen " .. d[1]] = true else results.miss["Rahmen " .. d[1]] = true end
			c.holders[d[1]] = f
		end
		f:Show()
	end
	show = function()
		gen = gen + 1
		local last = cur == #pages + 1
		box:SetShown(last)
		for _, c in ipairs(cells) do c:Hide() end
		head:SetShown(cur <= 2)
		prev:SetShown(not last) nxt:SetShown(not last)
		if last then
			edit:SetText(report())
			foot:SetText("")
			return
		end
		local p = pages[cur][2]
		local per = p.cols * p.rows
		local n = math.max(1, math.ceil(#p.list / per))
		off = math.max(0, math.min(n - 1, off))
		prev:Enable2(off > 0) nxt:Enable2(off < n - 1)
		foot:SetText(pages[cur][1] .. ", Seite " .. (off + 1) .. " von " .. n .. " (" .. #p.list .. " gefunden)")
		local w, h = AW / p.cols, AH / p.rows
		for i = 1, per do
			local d = p.list[off * per + i]
			if d then
				local c = cell(i)
				c:SetSize(w - 6, h - 6)
				c:ClearAllPoints()
				c:SetPoint("TOPLEFT", win, "TOPLEFT", 20 + ((i - 1) % p.cols) * w + 3, -94 - math.floor((i - 1) / p.cols) * h)
				c.key = p.tag .. " " .. tostring(d[1]) .. (p.kind == "model" and " " .. d[2] or "")
				c.no:SetText(off * per + i)
				c.name:SetWidth(w - 12)
				c.name:SetText(d[2])
				c.star:SetShown(results.like[c.key] or false)
				c.glow:Shown(results.like[c.key] or false)
				if c.model then c.model:Hide() end
				if c.holders then for _, f in pairs(c.holders) do f:Hide() end end
				c.tex:SetShown(p.kind == "icon" or p.kind == "back")
				c:Show()
				if p.kind == "model" then putModel(c, d)
				elseif p.kind == "frame" then putFrame(c, d, w, h)
				else
					c.tex:ClearAllPoints()
					if p.kind == "icon" then
						c.tex:SetSize(44, 44) c.tex:SetPoint("CENTER", 0, 3)
					else
						c.tex:SetPoint("TOPLEFT", 6, -22) c.tex:SetPoint("BOTTOMRIGHT", -6, 20)
					end
					c.tex:SetTexCoord(0, 1, 0, 1)
					if d.atlas then c.tex:SetAtlas(d.atlas) else c.tex:SetTexture(d.file) end
				end
			end
		end
	end
	seg:Select(1, true)
	win.Start = function() show() end
end

function ns.OpenGraphicTest()
	if not win then create() end
	win:Show()
	win.Start()
end
