-- Stammtisch – Style: Gehäuse, Töne, Hintergründe, Profilbilder
local _, ns = ...

ns.MEDIA = "Interface\\AddOns\\Stammtisch_Bilder\\"
-- Ein Style ist ein gemaltes Gesamtbild: Rahmen, Hintergrund, Knöpfe und Karten gehören zusammen.
-- id: Kürzel, mit dem alle Bilder des Styles anfangen. glow: Farbe von Funken und Glühen
ns.STYLES = {
	{ id = "on", name = "Onyxia", glow = { 1, 0.45, 0.10 }, fx = "p_ember", dir = 1, n = 16,
		snd = { ring = "roar", win = "roar", msg = "hiss", lose = "growl", notify = "growl" } },
	{ id = "al", name = "Alexstrasza", glow = { 1, 0.40, 0.16 }, fx = "p_ember", dir = 1, n = 16,
		snd = { ring = "roar", win = "roar", msg = "hiss", lose = "growl", notify = "growl" } },
	{ id = "ys", name = "Ysera", glow = { 0.35, 1, 0.50 }, fx = "p_ember", dir = 1, n = 16,
		snd = { ring = "roar", win = "roar", msg = "leaf", lose = "growl", notify = "growl", online = "harp" } },
	{ id = "de", name = "Deathwing", glow = { 1, 0.38, 0.05 }, fx = "p_ember", dir = 1, n = 16,
		snd = { ring = "roar", win = "roar", msg = "flame", lose = "growl", notify = "thunder" } },
	{ id = "ma", name = "Malygos", glow = { 0.35, 0.65, 1 }, fx = "p_ember", dir = 1, n = 16,
		snd = { ring = "roar", win = "roar", msg = "ice", lose = "growl", notify = "ice" } },
	{ id = "no", name = "Nozdormu", glow = { 1, 0.78, 0.30 }, fx = "p_ember", dir = 1, n = 16,
		snd = { ring = "roar", win = "roar", msg = "bell", lose = "growl", notify = "gong" } },
}
-- Styles aus Fenstergrafiken, die das Spiel selbst mitbringt. Eingefärbt, dazu bei Bedarf ein eigener gemalter Rahmen.
-- art: { Breite, Höhe, Lage des Bildschirms darin }, mouth: Maul und Blickrichtung für das Feuer, btn: Farbe der Hauptknöpfe (sonst rot)
local function classic(st, edge, wall)
	local e = edge
	st.plain, st.dir, st.edge, st.fx, st.n = true, 1, e, "p_ember", st.n or 0
	st.bg = { "Interface\\FrameGeneral\\UI-Background-Rock", { 0.02, 0.30, 0.02, 0.60 }, wall }
	st.skin = {
		iconframe = { "Interface\\Common\\WhiteIconFrame", { 0, 1, 0, 1 }, { e[1] * 0.78, e[2] * 0.78, e[3] * 0.78 } },
		line = { "Interface\\DialogFrame\\UI-DialogBox-Divider", { 0.02, 0.73, 0, 0.9 }, e },
		div = { "Interface\\QuestFrame\\UI-HorizontalBreak", { 0, 1, 0, 1 }, { 1, 0.85, 0.5 } },
		drache = { "Interface\\DialogFrame\\UI-DialogBox-Gold-Dragon", { 0, 1, 0, 1 }, st.dragon or { 1, 1, 1 } },
		sq_d = { "Interface\\Buttons\\UI-CheckBox-Up", { 0.1, 0.88, 0.1, 0.88 }, { 1, 1, 1 } },
		frame = st.art and { ns.PATH .. "Textures\\" .. st.id .. "_frame", { 0, 1, 0, 1 }, { 1, 1, 1 } } or nil,
	}
	ns.STYLES[#ns.STYLES + 1] = st
end
local YELLOW = { 1, 0.82, 0 }
classic({ id = "az", name = "Allianz", motto = "Für die Allianz!", glow = { 0.30, 0.50, 1 }, gold = YELLOW, head = "INV_BannerPVP_02", art = { 413.8, 660.7, 96.5, 37.8 },
	snd = { ring = "horn", win = "fanfare", msg = "tell", notify = "horn", lose = "gong" } }, { 0.95, 0.74, 0.34 }, { 0.72, 0.74, 0.80 })
classic({ id = "ho", name = "Horde", motto = "Für die Horde!", glow = { 1, 0.20, 0.10 }, gold = YELLOW, head = "INV_BannerPVP_01", art = { 433.1, 665.1, 114.0, 46.8 }, dragon = { 1, 0.55, 0.4 },
	snd = { ring = "horn", win = "fanfare", msg = "tell", notify = "horn", lose = "gong" } }, { 0.74, 0.56, 0.44 }, { 0.92, 0.58, 0.52 })
classic({ id = "la", name = "Lavakern", motto = "Brennt alles nieder!", glow = { 1, 0.42, 0.06 }, n = 18, gold = { 1, 0.80, 0.25 }, head = "Spell_Fire_Fire", art = { 419.1, 649.4, 96.5, 32.8 }, dragon = { 1, 0.65, 0.35 },
	snd = { ring = "roar", win = "roar", msg = "flame", lose = "growl", notify = "thunder" } }, { 0.92, 0.56, 0.30 }, { 0.86, 0.60, 0.50 })
classic({ id = "ne", name = "Nebeldrache", motto = "Ruhe im Sturm.", glow = { 1, 0.80, 0.42 }, n = 12, gold = { 1, 0.86, 0.52 }, title = { 0.97, 0.84, 0.55 }, label = { 1, 0.93, 0.78 }, head = "INV_Misc_Head_Dragon_Bronze",
	art = { 438.2, 692.2, 118.3, 70.8 }, mouth = { 211, 54, -10 }, eye = { 178, 41 }, btn = { 0.62, 0.38, 0.13, 0.74 },
	snd = { ring = "roar", win = "roar", msg = "bell", lose = "growl", notify = "gong", online = "harp" } }, { 0.96, 0.76, 0.46 }, { 0.92, 0.78, 0.58 })
classic({ id = "kr", name = "Arkankristall", motto = "Die Macht ist mein.", glow = { 0.62, 0.36, 1 }, n = 16, gold = { 1, 0.84, 0.50 }, title = { 0.84, 0.82, 1 }, label = { 0.93, 0.89, 1 }, head = "INV_Misc_Gem_Amethyst_01",
	art = { 428.6, 672.2, 97.4, 52.8 }, btn = { 0.28, 0.08, 0.66, 0.74 },
	snd = { ring = "roar", win = "fanfare", msg = "ice", lose = "growl", notify = "bell" } }, { 0.70, 0.58, 0.98 }, { 0.62, 0.54, 0.88 })
-- Dunkel: Glas auf dunklem Verlauf, runde Ecken, flache Symbole. Bilder aus tools/dunkel.py
-- flat: schlichte Schrift, keine Funken, kein Leuchten. tone: Schriftfarben statt Gold und Sand (alle leicht verschieden, damit das Umfärben sie auseinanderhält)
ns.STYLES[#ns.STYLES + 1] = { id = "nd", name = "Dunkel", motto = "Schlicht, mit Glas.", flat = true, glow = { 0.30, 0.64, 1 }, fx = "p_ember", dir = 1, n = 0, art = { 308, 620, 10, 10 },
	tone = { gold = { 0.40, 0.70, 1 }, title = { 0.97, 0.98, 1 }, label = { 0.99, 0.97, 0.99 }, sign = { 0.93, 0.96, 1 }, text = { 0.92, 0.93, 0.96 }, cream = { 0.88, 0.90, 0.95 },
		sand = { 0.79, 0.80, 0.85 }, dim = { 0.66, 0.67, 0.73 }, note = { 0.72, 0.73, 0.79 }, faint = { 0.52, 0.53, 0.59 } },
	snd = { ring = "bell", win = "harp", msg = "page", notify = "bell", online = "bell", lose = "stone", draw = "stone", breath = "tap", fall = "stone", place = "tap", move = "tap" } }
-- Hell: derselbe Aufbau mit hellem Glas. Er übernimmt die Schriftfarben von „Dunkel", UI.Ink macht sie auf hellem Grund dunkel
do
	local st = {}
	for k, v in pairs(ns.STYLES[#ns.STYLES]) do st[k] = v end
	st.id, st.name, st.motto, st.light = "hl", "Hell", "Hell, mit Glas.", true
	ns.STYLES[#ns.STYLES + 1] = st
end
function ns.Style()
	for _, s in ipairs(ns.STYLES) do if s.id == ns.db.opts.style then return s end end
	return ns.STYLES[1]
end

-- Hintergründe aus dem Spiel. box: Ausschnitt im Hochformat, atlas: Bild aus einer Sammelgrafik, x: Mitte des Ausschnitts
local EJ, PAGE = "Interface\\EncounterJournal\\UI-EJ-BACKGROUND-", { 0.20, 0.56, 0.05, 0.79 }
ns.BGS = {
	{ "style", "Passend zum Style" },
	{ "g_hort", "Onyxias Hort", file = EJ .. "OnyxiasLair", box = PAGE }, { "g_bwl", "Pechschwingenhort", file = EJ .. "BlackwingLair", box = PAGE },
	{ "g_abstieg", "Pechschwingenabstieg", file = EJ .. "BlackwingDescent", box = PAGE }, { "g_mc", "Geschmolzener Kern", file = EJ .. "MoltenCore", box = PAGE },
	{ "g_ubrs", "Schwarzfelsspitze", file = EJ .. "UpperBlackrockSpire", box = PAGE }, { "g_naxx", "Naxxramas", file = EJ .. "Naxxramas", box = PAGE },
	{ "g_eis", "Eiskrone", file = EJ .. "IcecrownCitadel", box = PAGE }, { "g_zg", "Zul'Gurub", file = EJ .. "ZulGurub", box = PAGE },
	{ "g_drache", "Drachenschwinge", atlas = "talents-background-evoker-devastation", x = 0.84 }, { "g_krieger", "Krieger", atlas = "talents-background-warrior-fury", x = 0.84 },
	{ "g_paladin", "Paladin", atlas = "talents-background-paladin-holy", x = 0.84 }, { "g_jaeger", "Jäger", atlas = "talents-background-hunter-beastmastery", x = 0.84 },
	{ "g_schurke", "Schurke", atlas = "talents-background-rogue-assassination", x = 0.84 }, { "g_priester", "Priester", atlas = "talents-background-priest-shadow", x = 0.84 },
	{ "g_schamane", "Schamane", atlas = "talents-background-shaman-elemental", x = 0.84 }, { "g_magier", "Magier", atlas = "talents-background-mage-fire", x = 0.84 },
	{ "g_frost", "Frostmagier", atlas = "talents-background-mage-frost", x = 0.84 }, { "g_hexer", "Hexenmeister", atlas = "talents-background-warlock-destruction", x = 0.84 },
	{ "g_druide", "Druide", atlas = "dressingroom-background-druid", x = 0.5 },
}
for i = 1, 10 do ns.BGS[#ns.BGS + 1] = { "bild" .. i, "Eigenes Bild " .. i, file = ns.MEDIA .. "bild" .. i .. ".jpg", box = { 0.02, 0.98, 0, 1 } } end
function ns.HasBg(id) for _, b in ipairs(ns.BGS) do if b[1] == id then return b end end end
-- Zeichnet den Hintergrund. Gibt zurück, ob es das Bild vom Style ist.
function ns.SetBackground(t, id)
	local b = ns.HasBg(id)
	local want = 288 / 600
	t:SetVertexColor(1, 1, 1, t:GetAlpha())
	if b and b.atlas then
		local i = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(b.atlas)
		local file = i and (i.file or i.filename)
		if file and i.width and i.height and i.leftTexCoord then
			local part = math.min(1, i.height * want / i.width)
			local tall = math.min(1, i.width / want / i.height)
			local x = math.max(0, math.min(1 - part, b.x - part / 2))
			local du, dv = i.rightTexCoord - i.leftTexCoord, i.bottomTexCoord - i.topTexCoord
			t:SetTexture(file)
			t:SetTexCoord(i.leftTexCoord + du * x, i.leftTexCoord + du * (x + part), i.topTexCoord + dv * (1 - tall) / 2, i.topTexCoord + dv * (1 + tall) / 2)
			return false
		end
	elseif b and b.file then
		t:SetTexture(b.file)
		t:SetTexCoord(unpack(b.box))
		return false
	end
	local sb = ns.Style().bg
	if sb then
		t:SetTexture(sb[1])
		t:SetTexCoord(unpack(sb[2]))
		t:SetVertexColor(sb[3][1], sb[3][2], sb[3][3], t:GetAlpha())
		return true
	end
	t:SetTexture(ns.PATH .. "Textures\\bg2_" .. ns.Style().id .. ".jpg")
	t:SetTexCoord(0.006, 0.994, 0.0076, 0.992)
	return true
end

---------------------------------------------------------------- Töne
ns.SOUNDS = {
	{ "style", "Vom Style" }, { "off", "Aus" },
	{ "roar", "Drachengebrüll" }, { "growl", "Drachengrollen" }, { "hiss", "Drachenfauchen" }, { "flame", "Feuerstoß" },
	{ "game1", "Drache aus dem Spiel", file = 4634942 }, { "game2", "Drache aus dem Spiel 2", file = 4634946 },
	{ "horn", "Kriegshorn" }, { "fanfare", "Fanfare" }, { "sword", "Schwerter" }, { "stone", "Stein" }, { "clank", "Goblinblech" }, { "coin", "Goldmünzen" },
	{ "bark", "Gebell" }, { "howl", "Wolfsheulen" }, { "thunder", "Donner" }, { "splash", "Wasser" }, { "ice", "Eis" }, { "leaf", "Blätter" },
	{ "harp", "Harfe" }, { "gong", "Gong" }, { "bell", "Glocke" },
	{ "levelup", "Stufenaufstieg", kit = 888 }, { "quest", "Quest fertig", kit = 878 }, { "tell", "Flüsterton", kit = 3081 }, { "ready", "Bereitschaftscheck", kit = 8960 },
	{ "murloc", "Murloc", kit = 416 },
}
local BYID = {}
for _, s in ipairs(ns.SOUNDS) do BYID[s[1]] = s end
function ns.SoundName(id) return (BYID[id] or BYID.style)[2] end
-- Ereignisse, die man einzeln einstellen kann
ns.EVENTS = { { "msg", "Neue Nachricht" }, { "ring", "Anruf" }, { "notify", "Einladung" }, { "turn", "Du bist dran" }, { "online", "Freund online" },
	{ "win", "Sieg" }, { "lose", "Niederlage" }, { "move", "Züge und Schlagen" }, { "ui", "Knöpfe" } }
local GROUP = { place = "move", clack = "move", fall = "move", gem = "move", count = "move", tap = "ui", swoosh = "ui", send = "ui", draw = "lose" }
local BASE = { breath = "flame", tap = "tap", swoosh = "page", send = "page", msg = "hiss", notify = "horn", turn = "bell", online = "harp", ring = "horn", win = "fanfare", lose = "sad", draw = "gong",
	place = "sword", clack = "stone", fall = "flame", gem = "coin", count = "stone", move = "sword", ui = "tap" }

local function own(id)
	local suffix = ({ "_l", "_m", "" })[ns.db.opts.vol] or ""
	return PlaySoundFile(ns.PATH .. "Sounds\\" .. id .. suffix .. ".ogg", "SFX")
end
function ns.PlayId(id)
	local s = BYID[id]
	if id == "off" then return end
	if s and s.kit then local ok, h = PlaySound(s.kit, "SFX") return ok, h end
	if s and s.file then
		local ok, h = PlaySoundFile(s.file, "SFX")
		if ok then return ok, h end
		return own("roar") -- im Client nicht vorhanden: eigener Drache
	end
	return own(id)
end
function ns.Sound(name)
	if not ns.db or ns.db.opts.vol == 0 then return end
	local pick = ns.db.opts.snd[GROUP[name] or name] or "style"
	local fit = ns.Style().snd[name] or BASE[name] or "tap"
	if pick ~= "off" and not BYID[pick] then pick = "style" end
	return ns.PlayId(pick == "style" and fit or pick)
end

---------------------------------------------------------------- Symbole aus dem Spiel
-- { Symbol im Spiel, eigenes Ersatzbild }. Kennt der Client eins nicht, kommt das Ersatzbild.
ns.ICONS = {
	chat = "INV_Letter_11", hub = "INV_Misc_Dice_01", rank = "INV_Crown_01", home = "INV_Misc_Rune_01",
	ttt = "INV_BannerPVP_01", ssp = "INV_Weapon_ShortBlade_05", vier = "INV_Misc_Head_Dragon_Blue", dame = "Ability_Mount_Drake_Twilight", murmel = "INV_Misc_Orb_05",
	schub = "INV_Misc_Gem_Ruby_01", schach = "Achievement_Boss_Nefarion", raub = "INV_Misc_MonsterClaw_03", call = "INV_Misc_Horn_01", gear = "INV_Misc_Gear_01",
	dragon = "INV_Misc_Head_Dragon_01", friends = "INV_ValentinesCard01", guild = "INV_Shirt_GuildTabard_01", bot = "INV_Gizmo_02", bell = "INV_Misc_Bell_01",
	schiff = "INV_Misc_Spyglass_03", kniffel = "!d6", flug = "Ability_Mount_Drake_Azure", zufall = "INV_Misc_Dice_01",
	hoch = "!d5", tod = "INV_Misc_Bone_HumanSkull_01", muenze = "INV_Misc_Coin_01|INV_Misc_Coin_02", -- Glücksspiele
	bombe = "!gr_bombe", arena = "!gr_lava", spur = "!gr_spurbild", rallye = "!gr_rallye", becher = "!gr_becherbild", roulette = "!gr_kessel", rennen = "!gr_rennen", black = "!gr_blatt", -- große Runden
	apps = "INV_Misc_Rune_01", group = "INV_Misc_GroupLooking|INV_Misc_Horn_01", week = "INV_Misc_Note_01", gold = "INV_Misc_Coin_02|INV_Misc_Coin_01", deckel = "INV_Drink_05|INV_Misc_Coin_01",
	tank = "INV_Shield_06|INV_Shield_04", heal = "Spell_Holy_FlashHeal|Spell_Holy_HolyBolt|INV_Potion_54", dps = "INV_Sword_27",
	flag = "INV_BannerPVP_01", flower = "INV_Misc_Flower_02",
}
local NOFILE = { tod = true, muenze = true, apps = true, group = true, week = true, gold = true, deckel = true, tank = true, heal = true, dps = true } -- ohne eigenes Ersatzbild
local ok = {}
local function exists(path)
	if ok[path] == nil then
		if GetFileIDFromPath then local id = GetFileIDFromPath(path) ok[path] = id ~= nil and id ~= 0 else ok[path] = true end
	end
	return ok[path]
end
-- merkt sich, welches Symbol wo liegt, damit es beim Wechsel zu „Dunkel" und zurück mitwechselt
local icons = setmetatable({}, { __mode = "k" })
function ns.NoIcon(t) icons[t] = nil end
function ns.RestyleIcons() for t, name in pairs(icons) do ns.SetIcon(t, name) end end
function ns.SetIcon(t, name)
	icons[t] = name
	if ns.Style().flat then t:SetTexture(ns.PATH .. "Textures\\nd_i_" .. name) t:SetTexCoord(0, 1, 0, 1) return end
	local own = ns.ICONS[name] and ns.ICONS[name]:match("^!(.+)")
	if own then t:SetTexture(ns.PATH .. "Textures\\" .. own) t:SetTexCoord(0.03, 0.97, 0.03, 0.97) return end
	-- Gilde: das Banner der eigenen Fraktion
	if name == "guild" then ns.SetIconFile(t, UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and "INV_BannerPVP_02" or "INV_BannerPVP_01") icons[t] = name return end
	local path, first
	for file in (ns.ICONS[name] or ""):gmatch("[^|]+") do
		first = first or "Interface\\Icons\\" .. file
		if not path and exists("Interface\\Icons\\" .. file) then path = "Interface\\Icons\\" .. file end
	end
	if path or NOFILE[name] then t:SetTexture(path or first) t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	else t:SetTexture(ns.PATH .. "Textures\\f_" .. name) t:SetTexCoord(0.02, 0.98, 0.02, 0.98) end
end

-- Kopf des Styles: für Minimap, Schwebeknopf und die Auswahlliste
function ns.SetHead(t, st)
	icons[t] = nil
	if st.head then ns.SetIconFile(t, st.head) return end
	t:SetTexture(ns.PATH .. "Textures\\" .. st.id .. "_kopf")
	t:SetTexCoord(0, 1, 0, 1)
end
function ns.SetIconFile(t, file, own)
	icons[t] = nil
	local path = "Interface\\Icons\\" .. file
	t:SetTexture(exists(path) and path or own and ns.PATH .. "Textures\\" .. own or "Interface\\Icons\\INV_Misc_QuestionMark")
	t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
end

-- Profilbilder. Reihenfolge nie ändern, die Nummer wandert zu den anderen Spielern.
ns.PICS = {
	"INV_Misc_Head_Dragon_01", "INV_Misc_Head_Dragon_Black", "INV_Misc_Head_Dragon_Blue", "INV_Misc_Head_Dragon_Green", "INV_Misc_Head_Dragon_Red", "INV_Misc_Head_Dragon_Bronze",
	"INV_Misc_Head_Orc_01", "INV_Misc_Head_Troll_01", "INV_Misc_Head_Tauren_01", "INV_Misc_Head_Undead_01", "INV_Misc_Head_Human_01", "INV_Misc_Head_Dwarf_01", "INV_Misc_Head_Gnome_01",
	"INV_Misc_Head_Elf_02", "INV_Misc_Head_Murloc_01", "INV_Misc_Head_Kobold_01", "INV_Misc_Head_Quillboar_01", "INV_Misc_Head_Centaur_01",
	"ClassIcon_Warrior", "ClassIcon_Paladin", "ClassIcon_Hunter", "ClassIcon_Rogue", "ClassIcon_Priest", "ClassIcon_Shaman", "ClassIcon_Mage", "ClassIcon_Warlock", "ClassIcon_Druid",
	"Ability_Hunter_Pet_Wolf", "Ability_Hunter_Pet_Bear", "Ability_Hunter_Pet_Cat", "Ability_Hunter_Pet_Owl", "Ability_Hunter_Pet_Boar", "Ability_Hunter_Pet_Crab", "Ability_Hunter_Pet_Gorilla",
	"Ability_Hunter_Pet_Hyena", "Ability_Hunter_Pet_Raptor", "Ability_Hunter_Pet_Spider", "Ability_Hunter_Pet_Turtle", "Ability_Hunter_Pet_Vulture", "Ability_Hunter_Pet_WindSerpent",
	"Spell_Shadow_SummonImp", "Spell_Shadow_SummonVoidWalker", "Spell_Shadow_SummonSuccubus", "Spell_Shadow_SummonFelHunter", "Spell_Nature_Polymorph", "Spell_Fire_Fire",
	"Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Spell_Nature_Lightning", "Spell_Holy_HolyBolt", "Spell_Shadow_ShadowBolt", "Ability_Stealth", "Ability_Warrior_BattleShout",
	"Ability_Druid_CatForm", "Ability_Racial_BearForm", "INV_Misc_Bone_HumanSkull_01", "INV_Sword_27", "INV_Hammer_20", "INV_Shield_04", "INV_Misc_Gem_Ruby_01", "INV_Misc_Coin_01",
	"INV_Drink_05", "INV_Misc_Food_14", "INV_Egg_03", "INV_Misc_Bomb_05", "INV_Misc_EngGizmos_01", "INV_Misc_Flower_02", "INV_Mushroom_11", "INV_Crown_01", "INV_ValentinesCard01",
}
local OWN = { [111] = "on_kopf", [112] = "al_kopf", [113] = "ys_kopf", [114] = "de_kopf", [115] = "ma_kopf", [116] = "no_kopf" }
function ns.PicPath(i)
	if OWN[i] then return ns.PATH .. "Textures\\" .. OWN[i], false end
	local n = ns.PICS[i]
	if n and exists("Interface\\Icons\\" .. n) then return "Interface\\Icons\\" .. n, true end
end
function ns.PicList()
	local l = { 111, 112, 113, 114, 115, 116 }
	for i = 1, #ns.PICS do if ns.PicPath(i) then l[#l + 1] = i end end
	return l
end
