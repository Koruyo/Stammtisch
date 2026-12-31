-- Stammtisch – Gruppenspiele – Baukasten: dieselben Flächen, Knöpfe und Symbole wie im Rest, in jedem Style
local _, main = ...
local ns, M = main.P, main.UI
local UI = { W = 288, H = 600 }
ns.UI = UI
local DIR = main.PATH .. "Textures\\Runde\\"
local function hex(h, a) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a or 1 } end

---------------------------------------------------------------- Farben der Spielfelder: WoW-Styles, iPhone dunkel, iPhone hell
local FIELD = {
	wow = {
		neben = hex("CDB88F"), schwach = hex("A08F6E"), karte = hex("241812", 0.9), knopf = hex("30211A", 0.95), wahl = hex("FFC845", 0.24), linie = hex("F7B24E", 0.12),
		lava = hex("A8330C"), lava2 = hex("F2701F"), platte = hex("5E5044"), platte2 = hex("72624F"), glut = hex("B4531C"), feld = hex("0E0907", 0.90),
		gut = hex("4BD873"), schlecht = hex("FF7A62"), wuerfel = hex("F0E2C6"), auge = hex("2A1408"), becher = hex("B5703A"), becher2 = hex("F0C060"), oel = hex("B9A4FF"),
	},
	dunkel = {
		neben = hex("B2B5C4"), schwach = hex("8E90A0"), karte = hex("FFFFFF", 0.105), knopf = hex("FFFFFF", 0.17), wahl = hex("66B3FF", 0.28), linie = hex("FFFFFF", 0.10),
		lava = hex("C8461A"), lava2 = hex("F2701F"), platte = hex("3A4056"), platte2 = hex("434A63"), glut = hex("A85A2C"), feld = hex("10131F", 0.85),
		gut = hex("4BD873"), schlecht = hex("FF7A70"), wuerfel = hex("F4F6FB"), auge = hex("1B1D26"), becher = hex("7F8DB8"), becher2 = hex("66B3FF"), oel = hex("B9A4FF"),
	},
	hell = {
		neben = hex("4A4E5A"), schwach = hex("646978"), karte = hex("FFFFFF", 0.66), knopf = hex("FFFFFF", 0.86), wahl = hex("0C65BE", 0.18), linie = hex("465478", 0.14),
		lava = hex("F0803C"), lava2 = hex("F79A4E"), platte = hex("FFFFFF"), platte2 = hex("EAEDF6"), glut = hex("FFC79A"), feld = hex("FFFFFF", 0.80),
		gut = hex("137A34"), schlecht = hex("C02420"), wuerfel = hex("FFFFFF"), auge = hex("1B1D26"), becher = hex("B7C2E2"), becher2 = hex("4A9BF0"), oel = hex("6B4BC8"),
	},
}
local FIX = { weiss = hex("FFFFFF"), schwarz = hex("000000"), rot = hex("FF453B"), rrot = hex("C62A26"), rschwarz = hex("20232E"), rgruen = hex("18924A"), gold = hex("FFC23D"), ink = hex("15171F") }
-- Farbe und WoW-Symbol je Spiel
UI.APP = { death = hex("8A5CF6"), meier = hex("F29A1F"), arena = hex("F2542D"), spur = hex("12A5A0"), rallye = hex("2F9E44"), roul = hex("D6336C") }
local I = main.ICONS
I.party = "INV_Misc_Dice_02|INV_Misc_Coin_02"
I.death = "!Runde\\g_death.jpg" I.meier = "!Runde\\g_meier.jpg" I.arena = "!Runde\\g_arena.jpg"
I.spur = "!Runde\\g_spur.jpg" I.rallye = "!Runde\\g_rallye.jpg" I.roul = "!Runde\\g_roul.jpg"
I.ramme = "Ability_Warrior_Charge|INV_Hammer_20" I.oel = "INV_Potion_76|INV_Potion_54" I.turbo = "Spell_Fire_FlameShock|Spell_Fire_Fire"
I.p_lauf = "!Runde\\a_lauf.jpg" I.p_schub = "!Runde\\a_schub.jpg" I.p_halt = "!Runde\\a_halt.jpg"
for _, n in ipairs({ "party", "death", "meier", "arena", "spur", "rallye", "roul", "ramme", "oel", "turbo", "p_lauf", "p_schub", "p_halt" }) do main.NOFILE[n] = true end
-- Spielerfarben, dazu trägt jede Figur ihr Bild oder ihre Buchstaben
UI.SEAT = {}
for i, h in ipairs({ "2F8CFF", "FF6B4A", "27B36A", "B667F1", "E6A800", "11A9C4", "EF4F91", "7A8CFF", "8BB82D", "D4562A", "2AB7A0", "9A6B4F", "C94FD0", "4C76D9", "E0843A", "5E9C5A", "D64545", "6C7A96", "A89A2A", "8757C9" }) do UI.SEAT[i] = hex(h) end

local paint, texts, switch = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), {}
local th
local function build()
	local s = main.Style()
	local f = FIELD[s.light and "hell" or s.glass and "dunkel" or "wow"]
	th = {}
	for k, v in pairs(f) do th[k] = v end
	local function ink(c) local r, g, b = c[1], c[2], c[3] if s.glass then r, g, b = M.GlassInk(s, r, g, b) end return { r, g, b, 1 } end
	th.titel, th.text, th.akzent = ink(M.C.title), ink(M.C.text), ink(M.C.gold)
	th.kante = s.glass and (s.light and hex("465478", 0.22) or hex("FFFFFF", 0.30)) or { M.C.gold[1], M.C.gold[2], M.C.gold[3], 0.42 }
	th.knopfrand = th.kante
end
function UI.Theme() return th end
function UI.Color(key)
	if type(key) == "table" then return key end
	local c = th[key] or FIX[key]
	if not c then error("Farbe " .. tostring(key)) end
	return c
end
local function apply(t, key, k) local c = UI.Color(key) t:SetVertexColor(c[1], c[2], c[3], c[4] * (k or 1)) end
function UI.Paint(t, key, k) paint[t] = { key, k } apply(t, key, k) end
function UI.Ink(f, key) texts[f].key = key local c = UI.Color(key) f:SetTextColor(c[1], c[2], c[3], c[4]) end
function UI.OnTheme(fn) switch[#switch + 1] = fn fn(th) end

---------------------------------------------------------------- Bausteine
UI.Frame = M.Frame
function UI.Tex(f, file, key, layer, sub)
	local t = f:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	if file then t:SetTexture(DIR .. file) else t:SetColorTexture(1, 1, 1, 1) end
	if key then UI.Paint(t, key) end
	return t
end
-- Überschriften in der Zierschrift, alles Kleine in der Leseschrift
local function face(i) return (i.bold and i.size >= 13.5) and M.DISPLAY or M.TEXT end
function UI.Text(f, size, text, key, bold, just)
	local s = f:CreateFontString(nil, "OVERLAY")
	local i = { size = size, bold = bold }
	texts[s] = i
	s:SetFont(face(i), size, "")
	s:SetJustifyH(just or "CENTER")
	s:SetWordWrap(false)
	UI.Ink(s, key or "text")
	s:SetText(text or "")
	return s
end
function UI.Resize(s, z) texts[s].size = z s:SetFont(face(texts[s]), z, "") end
function UI.Fit(s, text, w, min)
	local i = texts[s]
	i.w, i.min = w, min
	local z = i.size
	s:SetWidth(0)
	s:SetFont(face(i), z, "")
	s:SetText(text)
	while z > (min or 8) and s:GetStringWidth() > w do z = z - 0.5 s:SetFont(face(i), z, "") end
	if s:GetStringWidth() > w then s:SetWidth(w) end
end
function UI.Icon(f, name, size, key, layer, sub) local t = UI.Tex(f, "i_" .. name, key or "text", layer, sub) t:SetSize(size, size) return t end
function UI.SetIcon(t, name) t:SetTexture(DIR .. "i_" .. name) end
-- WoW-Symbol im Rahmen des Styles
function UI.Wow(parent, size, name) return M.Icon(parent, size, name) end

local Q = { TOPLEFT = { 0, 0.5, 0, 0.5 }, TOPRIGHT = { 0.5, 1, 0, 0.5 }, BOTTOMLEFT = { 0, 0.5, 0.5, 1 }, BOTTOMRIGHT = { 0.5, 1, 0.5, 1 } }
-- Glatte Fläche fürs Spielfeld
function UI.Box(f, r, key, layer, sub)
	layer, sub = layer or "BACKGROUND", sub or 0
	local b, c = { parts = {} }, {}
	for p, q in pairs(Q) do
		local t = UI.Tex(f, "kreis", key, layer, sub)
		t:SetSize(r, r) t:SetPoint(p) t:SetTexCoord(q[1], q[2], q[3], q[4])
		c[p], b.parts[#b.parts + 1] = t, t
	end
	local function bar(a, pa, z, pz) local t = UI.Tex(f, nil, key, layer, sub) t:SetPoint("TOPLEFT", a, pa) t:SetPoint("BOTTOMRIGHT", z, pz) b.parts[#b.parts + 1] = t end
	bar(c.TOPLEFT, "TOPRIGHT", c.TOPRIGHT, "BOTTOMLEFT")
	bar(c.TOPLEFT, "BOTTOMLEFT", c.BOTTOMRIGHT, "TOPRIGHT")
	bar(c.BOTTOMLEFT, "TOPRIGHT", c.BOTTOMRIGHT, "BOTTOMLEFT")
	function b:Paint(k, m) for _, t in ipairs(self.parts) do UI.Paint(t, k, m) end end
	return b
end
function UI.Edge(f, r, key, sub)
	key, sub = key or "kante", sub or 1
	local parts, c = {}, {}
	for p, q in pairs(Q) do
		local t = UI.Tex(f, "ring1", key, "BORDER", sub)
		t:SetSize(r, r) t:SetPoint(p) t:SetTexCoord(q[1], q[2], q[3], q[4])
		c[p] = t
		parts[#parts + 1] = { t }
	end
	local w = math.max(0.8, r * 4 / 64)
	local function line(p, a, ax, z, zx, horizontal)
		local t = UI.Tex(f, nil, key, "BORDER", sub)
		if horizontal then t:SetHeight(w) else t:SetWidth(w) end
		t:SetPoint(p[1], a, ax) t:SetPoint(p[2], z, zx)
		parts[#parts + 1] = { t }
	end
	line({ "TOPLEFT", "TOPRIGHT" }, c.TOPLEFT, "TOPRIGHT", c.TOPRIGHT, "TOPLEFT", true)
	line({ "BOTTOMLEFT", "BOTTOMRIGHT" }, c.BOTTOMLEFT, "BOTTOMRIGHT", c.BOTTOMRIGHT, "BOTTOMLEFT", true)
	line({ "TOPLEFT", "BOTTOMLEFT" }, c.TOPLEFT, "BOTTOMLEFT", c.BOTTOMLEFT, "TOPLEFT")
	line({ "TOPRIGHT", "BOTTOMRIGHT" }, c.TOPRIGHT, "BOTTOMRIGHT", c.BOTTOMRIGHT, "TOPRIGHT")
	return parts
end
-- Karte in der Fläche des Styles. karte: normal, karte2: zurückhaltend, menue: deckend, feld: Grund fürs Spielfeld
function UI.Card(parent, w, h, r, key, kind)
	local f = UI.Frame(parent, w, h, kind)
	key = key or "karte"
	if key == "feld" then f.box = UI.Box(f, 12, "feld") UI.Edge(f, 12) return f end
	if key == "menue" then M.Back(f, -2) end
	if key == "karte2" then M.Slice(f, 11, M.C.black, 0.3)
	elseif key == "menue" then M.Slice(f, 11, M.hex("1b1d2a"), 1)
	else M.Slice(f, 11, M.C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2") end
	local hot = UI.Tex(f, nil, "wahl", "BORDER", 0) hot:SetPoint("TOPLEFT", 4, -4) hot:SetPoint("BOTTOMRIGHT", -4, 4) hot:Hide()
	f.box = { Paint = function(_, k) hot:SetShown(k == "wahl") end }
	return f
end
-- kind: blau, gruen, rot oder glas
local KIND = { blau = "gold", gruen = "green", rot = "red", glas = "glass" }
function UI.Button(parent, w, h, text, kind, fn, icon, size)
	local b = M.Button(parent, w, h, text or "", KIND[kind], icon and "check" or nil, function(b) fn(b) end, size)
	if icon then b.icon:SetTexture(DIR .. "i_" .. icon) end
	b.On = b.Enable2
	return b
end
function UI.Round(parent, size, icon, fn)
	local b = M.Button(parent, size, size, nil, "glass", "check", function(b) fn(b) end)
	b.icon:SetTexture(DIR .. "i_" .. icon)
	return b
end
-- Bild eines Mitspielers: das Profilbild aus Stammtisch, sonst sein Buchstabe
local function bot(name) return name:sub(1, 6) == "Gobbo " end
UI.IsBot = bot
function UI.Face(parent, size)
	local f = M.Avatar(parent, size)
	local set = f.Set
	function f:Set(name)
		local _, by = ns.Group()
		local e = by[name]
		set(f, name, e and e.class, bot(name))
		if bot(name) then f.edge:SetVertexColor(0.45, 0.78, 0.40, 1) f.fill:SetVertexColor(0.16, 0.30, 0.16, 1) end
	end
	return f
end
-- Figur auf dem Feld: Ring in der Farbe des Platzes, darin das Profilbild oder zwei Buchstaben
local KOPF = { "INV_Misc_Head_Kobold_01", "INV_Misc_Head_Murloc_01", "INV_Misc_Head_Troll_01", "INV_Misc_Head_Quillboar_01", "INV_Misc_Head_Gnome_01", "INV_Misc_Head_Centaur_01", "INV_Misc_Head_Orc_01", "INV_Misc_Head_Dwarf_01" }
function UI.Token(parent, size)
	local f = UI.Frame(parent, size, size)
	f.halo = f:CreateTexture(nil, "BACKGROUND", nil, -1) f.halo:SetTexture(main.PATH .. "Textures\\wolke") f.halo:SetVertexColor(1, 0.95, 0.75, 1) f.halo:SetPoint("CENTER")
	f.bg = UI.Tex(f, "fig_mitte", "weiss", "BACKGROUND", 1) f.bg:SetAllPoints()
	f.ring = UI.Tex(f, "fig_ring", "weiss", "OVERLAY", 1) f.ring:SetAllPoints()
	f.pic = UI.Tex(f, nil, nil, "ARTWORK") f.pic:SetPoint("CENTER")
	if f.CreateMaskTexture then local m = f:CreateMaskTexture() m:SetTexture(main.PATH .. "Textures\\mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") m:SetAllPoints(f.pic) f.pic:AddMaskTexture(m) end
	f.t = UI.Text(f, size * 0.4, "", "weiss", true) f.t:SetPoint("CENTER")
	function f:Scale(z) f:SetSize(z, z) f.pic:SetSize(z * 0.84, z * 0.84) f.halo:SetSize(z * 1.75, z * 1.75) UI.Resize(f.t, math.max(7, z * 0.42)) end
	function f:Set(r, i)
		local n = r.names[i]
		UI.Paint(f.bg, UI.SEAT[i]) UI.Paint(f.ring, UI.SEAT[i])
		f.halo:SetShown(i == r.me)
		local path, game
		if bot(n) then path = "Interface\\Icons\\" .. KOPF[(i * 3) % #KOPF + 1] game = true if not main.IconExists(path) then path = nil end
		else path, game = main.PicPath(main.PicOf(main.Full(n) or n)) end
		f.pic:SetShown(path ~= nil)
		if path then f.pic:SetTexture(path) if game then f.pic:SetTexCoord(0.07, 0.93, 0.07, 0.93) else f.pic:SetTexCoord(0, 1, 0, 1) end end
		f.t:SetText(path and "" or UI.Letters(r, i))
	end
	f:Scale(size)
	return f
end

-- Style gewechselt: alles neu einfärben, Schriften tauschen
function UI.Init() M.OnStyle(function()
	build()
	for t, p in pairs(paint) do apply(t, p[1], p[2]) end
	for f, i in pairs(texts) do
		local c = UI.Color(i.key)
		local a = f:GetAlpha()
		f:SetTextColor(c[1], c[2], c[3], c[4]) f:SetAlpha(a)
		if i.w then UI.Fit(f, f:GetText() or "", i.w, i.min) else f:SetFont(face(i), i.size, "") end
	end
	for _, fn in ipairs(switch) do fn(th) end
end) end

---------------------------------------------------------------- Bewegung
local tw = {}
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(_, dt)
	local fin
	local run = {}
	for k, t in pairs(tw) do run[k] = t end
	for k, t in pairs(run) do
		if tw[k] == t then
			t.t = t.t + dt
			if t.t >= 0 then
				local p = math.min(1, t.t / t.dur)
				t.fn(t.lin and p or 1 - (1 - p) ^ 3)
				if p >= 1 then fin = fin or {} fin[#fin + 1] = { k, t } end
			end
		end
	end
	for _, f in ipairs(fin or {}) do
		if tw[f[1]] == f[2] then tw[f[1]] = nil end
		if f[2].done then f[2].done() end
	end
	if not next(tw) then driver:Hide() end
end)
-- fn bekommt 0 bis 1, am Ende abgebremst. wait: später anfangen
function UI.Tween(key, dur, fn, done, wait, lin) tw[key] = { t = -(wait or 0), dur = dur, fn = fn, done = done, lin = lin } if not wait then fn(0) end driver:Show() end
function UI.Stop(prefix) for k in pairs(tw) do if k:sub(1, #prefix) == prefix then tw[k] = nil end end end
function UI.Cursor(f) -- Punkt der Maus im Rahmen, von oben links
	local s = f:GetEffectiveScale()
	local x, y = GetCursorPosition()
	local cx, cy = f:GetCenter()
	if not cx then return -1, -1 end
	return x / s - cx + f:GetWidth() / 2, cy + f:GetHeight() / 2 - y / s
end
-- Töne kommen aus dem gewählten Style
local TONE = { tap = "tap", roll = "count", coin = "gem", turn = "turn", win = "win", out = "fall", join = "notify", hit = "clack", seal = "place" }
function ns.Sound(name) main.Sound(TONE[name] or "tap") end
ns.On("SOUND", ns.Sound)
