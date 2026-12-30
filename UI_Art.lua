-- Stammtisch – UI_Art: Knöpfe und Rahmen aus dem Style-Bild, Spielsteine aus WoW-Symbolen
local _, ns = ...
local UI = ns.UI
local C = UI.C
local TEX = ns.PATH .. "Textures\\"

---------------------------------------------------------------- Knopffläche
-- kind: r Hauptknopf, x Ablehnen (nur bei „Dunkel" eine eigene Farbe, sonst wie r), g grün, d dunkel. Breite Knöpfe haben Spitzen, schmale sind quadratisch.
function UI.Hex(parent, kind, w, h)
	local o = {}
	local square, shown, lit = w / h < 1.5, true, false
	for i = 1, 3 do o[i] = UI.Tex(parent, nil, "BACKGROUND") end
	o[1]:SetPoint("TOPLEFT") o[1]:SetPoint("BOTTOMLEFT")
	o[3]:SetPoint("TOPRIGHT") o[3]:SetPoint("BOTTOMRIGHT")
	o[2]:SetPoint("TOPLEFT", o[1], "TOPRIGHT") o[2]:SetPoint("BOTTOMRIGHT", o[3], "BOTTOMLEFT")
	local leaf = UI.Tex(parent, nil, "BACKGROUND", 1, 0.05, 0.46, 0.10, 0.55) -- macht im schlichten Look aus Grau ein Grün
	leaf:SetPoint("TOPLEFT", h * 0.14, -h * 0.14) leaf:SetPoint("BOTTOMRIGHT", -h * 0.14, h * 0.14)
	local plain, tint
	local function show()
		o[1]:SetShown(shown) o[3]:SetShown(shown and (plain or not square)) o[2]:SetShown(shown and not square)
		leaf:SetShown(shown and tint ~= nil)
	end
	function o:Color() return o end
	function o:Light(on) lit = on for _, t in ipairs(o) do local v = on and 1 or 0.86 if kind == "d" and ns.Style().light then v = on and 0.92 or 1 end t:SetVertexColor(v, v, v, 1) end end
	function o:Shown(s) shown = s and true or false show() return o end
	function o:Paint(s)
		plain = s.plain or false
		local kind = kind == "x" and not s.flat and "r" or kind
		tint = plain and (kind == "g" and { 0.05, 0.46, 0.10, 0.55 } or kind == "r" and s.btn) or nil
		if tint then leaf:SetVertexColor(tint[1], tint[2], tint[3], tint[4]) end
		local file, a, b, y0, y1 = TEX .. s.id .. (square and "_sq_" or "_btn_") .. kind, square and 1 or 0.13, square and 0 or 0.87, 0, 1
		local x0, x1, cap = 0, 1, square and w or h * 0.62
		if plain then
			file = "Interface\\Buttons\\128RedButton9Sliced"
			x0, x1 = 9 / 512, 465 / 512
			a, b = 65 / 512, 409 / 512
			if kind == "r" and not tint then y0, y1 = 269 / 512, 381 / 512 else y0, y1 = 9 / 512, 121 / 512 end
			cap = square and w / 2 or h * 0.5
		end
		for i = 1, 3 do o[i]:SetTexture(file) end
		o[1]:SetWidth(cap) o[3]:SetWidth(cap)
		o[1]:SetTexCoord(x0, a, y0, y1) o[2]:SetTexCoord(a, b, y0, y1) o[3]:SetTexCoord(b, x1, y0, y1)
		show()
		o:Light(lit)
	end
	o:Paint(ns.Style())
	UI.Self(o)
	return o
end

---------------------------------------------------------------- Spielsteine
local RED, BLACK, BLUE, HORDE, GOLD = { 1, 0.30, 0.16 }, { 0.70, 0.42, 1 }, { 0.30, 0.62, 1 }, { 0.95, 0.25, 0.2 }, { 1, 0.75, 0.35 }
-- Symbol im Spiel, Ringfarbe (ohne Farbe: eckig mit Rahmen), Zeichen, NSC-Bild statt Symbol
local TOK = {
	x = { "!st_x" }, o = { "!st_o" },
	rock = { "!st_fels" }, stone = { "!st_stein" }, paper = { "!st_papier" }, scissors = { "!st_dolch" },
	disc1 = { "INV_Misc_Head_Dragon_Red", RED }, disc2 = { "INV_Misc_Head_Dragon_Blue", BLUE },
	man1 = { "Ability_Mount_Drake_Red", RED }, man2 = { "Ability_Mount_Drake_Twilight", BLACK },
	king1 = { "INV_Misc_Head_Dragon_01", RED, "K" }, king2 = { "!on_kopf", BLACK, "K" },
	marble1 = { "INV_Misc_Orb_05", RED }, marble2 = { "INV_Misc_Orb_01", BLUE },
	g1 = { "!st_g1" }, g2 = { "!st_g2" }, g3 = { "!st_g3" }, g4 = { "!st_g4" }, g5 = { "!st_g5" }, g6 = { "!st_g6" },
	d3 = { "!d3" }, d5 = { "!d5" }, d6 = { "!d6" }, zufall = { "INV_Misc_Dice_01" }, boot = { "INV_Misc_Spyglass_03", own = "f_schiff" }, treffer = { "Spell_Fire_Fire" },
	welpe = { "Ability_Mount_Drake_Red", GOLD, nil, 6290, disc = { 0.42, 0.20, 0.04 } }, welpe2 = { "Ability_Mount_Drake_Azure", BLUE, nil, 6293, disc = { 0.05, 0.18, 0.42 } },
	tod = { "INV_Misc_Bone_HumanSkull_01", GOLD }, kopf = { "!muenze_k", GOLD }, zahl = { "!muenze_z", GOLD },
	bombe = { "!gr_bombe" }, drache = { "!gr_spurbild" }, kart = { "!gr_rallye" }, becher = { "!gr_becherbild" }, funke = { "!gr_funke" }, lava = { "!gr_lava" }, platte = { "!gr_platte" }, kessel = { "!gr_kessel" }, rennen = { "!gr_rennen" }, blatt = { "!gr_blatt" }, chip = { "!gr_chip" },
	-- roter Drachenschwarm gegen schwarzen
	cwK = { "INV_Misc_Head_Dragon_01", RED, "K" }, cwQ = { "!al_kopf", RED, "Q" }, cwR = { "INV_Misc_MonsterScales_15", RED, "R" },
	cwB = { "Ability_Mount_Drake_Red", RED, "B" }, cwN = { "INV_Misc_MonsterClaw_03", RED, "N" }, cwP = { "INV_DragonWhelpCataclysm", RED, "P", 6290, disc = { 0.50, 0.09, 0.04 } },
	cbK = { "Achievement_Boss_Nefarion", BLACK, "K" }, cbQ = { "!on_kopf", BLACK, "Q" }, cbR = { "INV_Misc_MonsterScales_13", BLACK, "R" },
	cbB = { "Ability_Mount_Drake_Twilight", BLACK, "B" }, cbN = { "INV_Misc_MonsterClaw_04", BLACK, "N" }, cbP = { "INV_DragonWhelpCataclysm", BLACK, "P", 6293, disc = { 0.27, 0.10, 0.48 }, tint = { 1, 0.62, 1 } },
}
local pieces = {}
-- Drachenschach an oder aus: jede Schachfigur im ganzen Handy neu zeichnen
ns.On("PIECES", function()
	for _, f in ipairs(pieces) do
		if f.id and f.id:find("^c[wb]%u$") then local id = f.id f.id = nil f:Set(id) end
	end
end)
function UI.Piece(parent, size, id)
	local f = CreateFrame("Frame", nil, parent)
	f.rim = UI.Tex(f, "token", "BACKGROUND") f.rim:SetAllPoints()
	f.round = UI.Tex(f, nil, "ARTWORK") f.round:SetPoint("CENTER")
	-- Porträts haben einen schwarzen Grund: aufhellend auf eine farbige Scheibe gelegt
	f.disc = UI.Tex(f, "round", "ARTWORK", 0) f.disc:SetPoint("CENTER") f.disc:Hide()
	f.photo = UI.Tex(f, nil, "ARTWORK", 1) f.photo:SetBlendMode("ADD") f.photo:SetPoint("CENTER") f.photo:Hide()
	f.square = UI.Tex(f, nil, "ARTWORK") f.square:SetPoint("CENTER")
	f.edge = UI.STex(f, "iconframe", "OVERLAY", 0) f.edge:SetAllPoints()
	UI.Round(f, f.square, "nd_maske")
	f.full = UI.Tex(f, nil, "ARTWORK", 1) f.full:SetAllPoints() f.full:Hide() -- eigene Bilder brauchen keinen Rahmen
	f.dome = UI.Tex(f, "st_kuppel", "OVERLAY", 1) f.dome:SetAllPoints() -- runde Steine liegen unter Glas
	f.sign = UI.Tex(f, "n_K", "OVERLAY", 2) f.sign:SetPoint("BOTTOMRIGHT", 1, -1)
	if f.CreateMaskTexture then
		f.mask = f:CreateMaskTexture()
		f.mask:SetTexture(TEX .. "mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		f.mask:SetAllPoints(f.round)
		f.round:AddMaskTexture(f.mask)
		f.photo:AddMaskTexture(f.mask)
	end
	local raw = f.SetSize
	function f:SetSize(w, h)
		raw(f, w, h or w)
		local k = f.mask and 0.77 or 0.56
		f.round:SetSize(w * k, w * k)
		f.photo:SetSize(w * 0.8, w * 0.8) f.disc:SetSize(w * 0.8, w * 0.8)
		f.square:SetSize(w * 0.84, w * 0.84)
		f.sign:SetSize(w * 0.5, w * 0.5)
	end
	function f:Set(name)
		if f.id == name then return end
		f.id = name
		local d = TOK[name]
		local col = d[2]
		f.rim:SetShown(col ~= nil) f.round:SetShown(col ~= nil)
		local full = d[1]:find("^!st_") or d[1]:find("^!gr_") and name ~= "lava"
		f.square:SetShown(not col and not full) f.edge:SetShown(not col and not full)
		f.full:SetShown(full and true or false) f.dome:SetShown(col ~= nil)
		f.sign:SetShown(d[3] ~= nil)
		if d[3] then f.sign:SetTexture(TEX .. "n_" .. d[3]) end
		if col then f.rim:SetVertexColor(col[1], col[2], col[3], 1) end
		local t = col and f.round or full and f.full or f.square
		t:SetRotation(0)
		f.photo:Hide() f.disc:Hide()
		if d[3] and name:find("^c[wb]%u$") and not ns.db.opts.dragons then
			t:SetTexture(TEX .. "n_" .. d[3]) t:SetTexCoord(0, 1, 0, 1)
			f.sign:Hide()
			return
		end
		-- Welpen: echtes Porträt der Kreatur, wenn der Client das kann
		-- eigenes Feld dafür, weil das Porträt später nachlädt und sonst ein anderes Bild überschreibt
		if d[4] and SetPortraitTextureFromCreatureDisplayID then
			f.photo:SetTexCoord(0, 1, 0, 1)
			if pcall(SetPortraitTextureFromCreatureDisplayID, f.photo, d[4]) then 
				local g, k = d.disc or { 0.2, 0.2, 0.2 }, d.tint or { 1, 1, 1 }
				f.disc:SetVertexColor(g[1], g[2], g[3], 1) f.photo:SetVertexColor(k[1], k[2], k[3], 1)
				f.photo:Show() f.disc:Show() t:Hide()
				return
			end
		end
		if d[1]:sub(1, 1) == "!" then t:SetTexture(TEX .. d[1]:sub(2)) t:SetTexCoord(0, 1, 0, 1) else ns.SetIconFile(t, d[1], d.own) end
	end
	function f:Rotate(r) f.round:SetRotation(r) end
	f:SetSize(size, size)
	if id then f:Set(id) end
	pieces[#pieces + 1] = f
	return f
end

---------------------------------------------------------------- Kopfleiste und Trenner
function UI.Line(parent, y)
	local t = UI.STex(parent, "line", "ARTWORK")
	t:SetSize(286, 28.7)
	t:SetPoint("TOP", 0, y)
	return t
end
