-- Stammtisch – UI_Kit: Animationen, runde Flächen, Knöpfe
local _, ns = ...
local UI = {}
ns.UI = UI

UI.W, UI.H = 288, 600 -- Bildschirm des Handys
local TEX = ns.PATH .. "Textures\\"
UI.DISPLAY = ns.PATH .. "Fonts\\Titel.ttf"
UI.TEXT = ns.PATH .. "Fonts\\Lesen2.ttf"
-- Schrift und Größe im Style: die schlichte Schrift ist breiter und wird deshalb etwas kleiner gesetzt
function UI.Face(font, size)
	if not ns.Style().flat then return font, size end
	if font == UI.DISPLAY then return ns.PATH .. "Fonts\\SchlichtFett.ttf", size * 0.9 end
	return ns.PATH .. "Fonts\\Schlicht.ttf", size * 0.86
end

---------------------------------------------------------------- Farben
local function hex(h)
	return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end
UI.hex = hex
UI.C = {
	title = hex("f3cf9c"), text = hex("f4e6d4"),
	label = { 0.97, 0.82, 0.58 }, sign = { 0.95, 0.72, 0.44 },
	white = hex("ffffff"), black = hex("000000"), cream = hex("f0dcc0"),
	gold = hex("f7b24e"), goldLip = hex("b5601a"), ink = hex("4a2705"),
	green = hex("4fd675"), greenLip = hex("1f8a47"), greenInk = hex("0c3a1e"),
	red = hex("ff5f57"), redLip = hex("a82538"),
	x = hex("ff7a5c"), o = hex("7fe7ff"),
	sand = hex("e8d8b8"), dim = hex("c9b48c"), note = hex("d8c49a"), faint = hex("a08a60"),
}
-- die Sandtöne der Nebentexte gehören zum Style, deshalb immer dieselbe Tabelle
local WARM = { e8d8b8 = UI.C.sand, c9b48c = UI.C.dim, d8c49a = UI.C.note, a08a60 = UI.C.faint }
function UI.hex(h) return WARM[h] or hex(h) end
function UI.ClassColor(class)
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if c then return c.r, c.g, c.b end
	return 0.72, 0.76, 0.82
end

---------------------------------------------------------------- Animationen
UI.ease = {
	linear = function(t) return t end,
	out = function(t) return 1 - (1 - t) ^ 3 end,
	inOut = function(t) return t < 0.5 and 4 * t * t * t or 1 - (-2 * t + 2) ^ 3 / 2 end,
	bounce = function(t)
		if t < 0.6 then return (t / 0.6) ^ 2 end
		if t < 0.84 then local q = (t - 0.72) / 0.12 return 1 - (1 - q * q) * 0.13 end
		local q = (t - 0.92) / 0.08 return 1 - (1 - q * q) * 0.03
	end,
	back = function(t) local c = 1.9; return 1 + (c + 1) * (t - 1) ^ 3 + c * (t - 1) ^ 2 end,
}
local tweens, driver = {}, CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self, dt)
	local any = false
	-- Kopie, weil Callbacks neue Animationen starten dürfen
	local run = {}
	for k, t in pairs(tweens) do run[k] = t end
	for k, t in pairs(run) do
		if tweens[k] == t then
			t.t = t.t + dt
			if t.t >= 0 then
				local p = math.min(1, t.t / t.dur)
				t.fn(t.from + (t.to - t.from) * t.ease(p))
				if p >= 1 and tweens[k] == t then
					tweens[k] = nil
					if t.done then t.done() end
				end
			end
		end
	end
	for _ in pairs(tweens) do any = true break end
	if not any then self:Hide() end
end)
-- key: eindeutiger Name, eine neue Animation mit gleichem Namen ersetzt die alte
function UI.Tween(key, dur, from, to, fn, ease, done, delay)
	tweens[key] = { t = -(delay or 0), dur = dur, from = from, to = to, fn = fn, ease = UI.ease[ease or "out"], done = done }
	driver:Show()
end
function UI.Stop(key) tweens[key] = nil end
function UI.Animating(key) return tweens[key] ~= nil end

---------------------------------------------------------------- Heller Grund
-- Ein Rahmen kann seinen Grund nennen: f.ground = "dark" (Spielfeld, bunter Knopf) oder "light". Sonst entscheidet der Style.
local function bright(o)
	local p = o
	while p do
		if p.ground then return p.ground == "light" end
		p = p.GetParent and p:GetParent()
	end
	return ns.Style().light or false
end
UI.Bright = bright
-- Helle Farben umdrehen: Grau wird dunkel, bunte Farben kräftiger und dunkler, bis man sie auf Weiß lesen kann
local function flip(r, g, b)
	local l = 0.3 * r + 0.59 * g + 0.11 * b
	if l < 0.42 then return r, g, b end
	local lo, hi = math.min(r, g, b), math.max(r, g, b)
	if hi - lo < 0.2 then
		local v = 0.10 + (1 - l) * 0.72
		return v * 0.94, v * 0.98, math.min(1, v * 1.12)
	end
	r, g, b = r - lo * 0.9, g - lo * 0.9, b - lo * 0.9
	local k = math.min(0.33 / (0.3 * r + 0.59 * g + 0.11 * b), 1 / (hi - lo * 0.9))
	return r * k, g * k, b * k
end
-- Schrift und einfarbige Zeichen merken sich ihre gewünschte Farbe, gemalt wird die zum Grund passende
local inks = setmetatable({}, { __mode = "k" })
function UI.Ink(o, set, get)
	local put, now = o[set], o[get]
	local want = { 1, 1, 1 }
	o[set] = function(_, r, g, b, a)
		want[1], want[2], want[3] = r, g, b
		if bright(o) then r, g, b = flip(r, g, b) end
		put(o, r, g, b, a or 1)
	end
	o[get] = function() local _, _, _, a = now(o) return want[1], want[2], want[3], a end
	inks[o] = function() o[set](o, o[get]()) end
	return o
end
local function reink() for _, fn in pairs(inks) do fn() end end

---------------------------------------------------------------- Grundbausteine
local tints = setmetatable({}, { __mode = "k" }) -- Bilder, die mit einer Farbe aus UI.C gefärbt sind
function UI.Tex(parent, file, layer, sub, r, g, b, a)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	if file then t:SetTexture(TEX .. file) else t:SetColorTexture(1, 1, 1, 1) end
	if file and file:find("^i_") or not file and type(r) == "table" then UI.Ink(t, "SetVertexColor", "GetVertexColor") end
	if type(r) == "table" then t:SetVertexColor(r[1], r[2], r[3], g or 1) tints[t] = r
	elseif r then t:SetVertexColor(r, g, b, a or 1) end
	return t
end

-- Texturen, die es in jedem Style gibt: Dateiname beginnt mit dem Kürzel des Styles
local styled = {}
function UI.OnStyle(fn) styled[#styled + 1] = fn fn(ns.Style()) end
local texts = setmetatable({}, { __mode = "k" })
local base -- Schriftfarben der gemalten Styles
-- Gold und Titelfarbe gehören zum Style. Umgefärbt wird nur, was gerade noch die alte Farbe trägt.
local function recolor(s)
	if not base then
		base = {}
		for _, k in ipairs({ "gold", "title", "label", "sign", "text", "cream", "sand", "dim", "note", "faint" }) do base[k] = { unpack(UI.C[k]) } end
	end
	local tone = s.tone or s.gold and { gold = s.gold, title = s.title or s.gold, label = s.label or s.gold, sign = s.label or s.gold } or base
	local swap = {}
	for k, old in pairs(base) do
		local want = tone[k] or old
		local c = UI.C[k]
		if c[1] ~= want[1] or c[2] ~= want[2] or c[3] ~= want[3] then
			swap[#swap + 1] = { c[1], c[2], c[3], want, k }
			c[1], c[2], c[3] = want[1], want[2], want[3]
		end
	end
	if not swap[1] then return end
	for f, kind in pairs(texts) do
		local r, g, b, a = f:GetTextColor()
		local hit
		for _, w in ipairs(swap) do
			if (not hit or kind == w[5]) and math.abs(r - w[1]) + math.abs(g - w[2]) + math.abs(b - w[3]) < 0.02 then hit = w end
		end
		if hit then f:SetTextColor(hit[4][1], hit[4][2], hit[4][3], a or 1) texts[f] = hit[5] end
	end
	for t, c in pairs(tints) do
		for _, w in ipairs(swap) do
			if c == UI.C[w[5]] then
				local r, g, b, a = t:GetVertexColor()
				if math.abs(r - w[1]) + math.abs(g - w[2]) + math.abs(b - w[3]) < 0.02 then t:SetVertexColor(c[1], c[2], c[3], a) end
			end
		end
	end
end
-- Überschriften haben einen Schatten, nur nicht in der schlichten Schrift
local function shade(f)
	if f.shaded then f:SetShadowColor(0, 0, 0, (ns.Style().flat or bright(f)) and 0 or 0.85) f:SetShadowOffset(1, -1) end
end
local flat = false
local function refont(s)
	if (s.flat or false) == flat then return end
	flat = s.flat or false
	for f in pairs(texts) do f:SetFont(f.face, f.points, "") shade(f) end
end
function UI.Restyle() local s = ns.Style() recolor(s) reink() refont(s) ns.RestyleIcons() for _, fn in ipairs(styled) do fn(s) end end
local STYLED = { panel = true, panel2 = true, iconframe = true, frame = true, line = true, div = true, drache = true, krone = true, kopf = true,
	btn_r = true, btn_g = true, btn_d = true, sq_r = true, sq_g = true, sq_d = true }
local parts = setmetatable({}, { __mode = "k" })
function UI.STex(parent, file, layer, sub, ...)
	local t = UI.Tex(parent, nil, layer, sub, ...)
	parts[t] = file
	UI.Skin(t, file, ns.Style())
	return t
end
-- Teile mit eigener Aufteilung (Flächen, Knöpfe) malen sich selbst, siehe Slice und Hex
local own = {} -- feste Liste: viele Flächen merkt sich sonst niemand, sie würden beim Aufräumen verschwinden
function UI.Self(o) own[o] = true for _, t in ipairs(o) do parts[t] = nil end end
function UI.Skin(t, file, s)
	local k = s.skin and s.skin[file]
	if k then
		t.skinned = true
		t:SetTexture(k[1])
		t:SetTexCoord(unpack(k[2]))
		t:SetVertexColor(k[3][1], k[3][2], k[3][3], t:GetAlpha())
	else
		-- Bilder, die es im schlichten Look nicht gibt, sind dort ausgeblendet
		t:SetTexture(TEX .. (s.skin and "on" or s.id) .. "_" .. file)
		if t.skinned then t.skinned = nil t:SetTexCoord(0, 1, 0, 1) t:SetVertexColor(1, 1, 1, t:GetAlpha()) end
	end
end
styled[1] = function(s)
	for t, file in pairs(parts) do UI.Skin(t, file, s) end
	for o in pairs(own) do o:Paint(s) end
end
UI.STYLED = STYLED

function UI.Text(parent, size, text, color, font, justify)
	local f = parent:CreateFontString(nil, "OVERLAY")
	-- jede Schriftwahl läuft über UI.Face, gemerkt wird die gewünschte Größe
	local raw = f.SetFont
	function f:SetFont(p, z, flags)
		f.face, f.points = p, z
		local q, k = UI.Face(p, z)
		return raw(f, q, k, flags or "")
	end
	f:SetFont(font or UI.TEXT, size, "")
	UI.Ink(f, "SetTextColor", "GetTextColor")
	f:SetJustifyH(justify or "CENTER")
	f:SetWordWrap(false)
	color = color or UI.C.white
	if color == UI.C.white then color = font == UI.DISPLAY and UI.C.title or UI.C.text end
	f:SetTextColor(color[1], color[2], color[3], 1)
	f.shaded = font == UI.DISPLAY and color ~= UI.C.ink
	shade(f)
	f:SetText(text or "")
	texts[f] = color == UI.C.gold and "gold" or color == UI.C.title and "title" or "?"
	return f
end

-- Text so weit verkleinern, bis er in die Breite passt
function UI.Fit(f, w, size, font, min)
	f:SetWidth(0)
	local z = size
	f:SetFont(font or UI.TEXT, z, "")
	while z > (min or 8) and f:GetStringWidth() > w do z = z - 0.5 f:SetFont(font or UI.TEXT, z, "") end
	if f:GetStringWidth() > w then f:SetWidth(w) end
	return f
end
-- Dunkler Grund hinter Menüs und Fenstern, passend zum Style
function UI.Ground(t, a, flatA)
	UI.OnStyle(function(s) if s.light then t:SetVertexColor(0.93, 0.94, 0.97, flatA or a or 1) elseif s.flat then t:SetVertexColor(0.075, 0.085, 0.135, flatA or a or 1) else t:SetVertexColor(0.05, 0.035, 0.03, a or 1) end end)
	return t
end
-- Deckende Unterlage für halb durchsichtige Flächen, spart die abgeschrägten Ecken aus.
-- only: nur im Style „Dunkel" zu sehen. pad: Abstand nach innen wie bei UI.Slice, gilt nur bei „Dunkel"
function UI.Back(f, sub, only, pad)
	local b, dark = {}, nil
	if not only then
		for i, p in ipairs({ { 9, 2 }, { 2, 9 } }) do
			b[i] = UI.Tex(f, nil, "BACKGROUND", sub, 0.05, 0.035, 0.03)
			b[i]:SetPoint("TOPLEFT", p[1], -p[2]) b[i]:SetPoint("BOTTOMRIGHT", -p[1], p[2])
		end
	end
	local back = {}
	function back:Shown(on) self.off = not on if dark then dark:Shown(on and ns.Style().flat or false) end end
	UI.OnStyle(function(s)
		for _, t in ipairs(b) do t:SetShown(not s.flat) end
		if s.flat and not dark then
			local p = pad or { 1, 1, 1, 1 }
			dark = UI.Slice(f, 9, UI.C.white, 1, "BACKGROUND", sub, p[1], p[2], p[3], p[4], "nd_back", 0.2)
			local h = f:GetHeight() - p[2] - p[4]
			local z = math.min(15.4, h > 0 and h / 2 or 15.4)
			for i = 1, 4 do dark[i]:SetSize(z, z) end
		end
		if dark and s.light then dark:Color(0.955, 0.96, 0.98, 0.985) elseif dark then dark:Color(0.095, 0.105, 0.165, 0.975) end
		if dark then dark:Shown(s.flat and not back.off or false) end
	end)
	return back
end
-- Bei „Dunkel" ein Bild rund zuschneiden: file ist die Form (nd_maske oder mask)
function UI.Round(f, t, file)
	local mask, on
	UI.OnStyle(function(s)
		local want = s.flat and f.CreateMaskTexture and true or false
		if want == (on or false) then return end
		on = want
		if on and not mask then
			mask = f:CreateMaskTexture()
			mask:SetTexture(TEX .. file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints(t)
		end
		if on then t:AddMaskTexture(mask) else t:RemoveMaskTexture(mask) end
	end)
end
-- Kleiner roter Punkt mit Goldrand, liegt immer über dem Bild daneben. Mit Zahl, wenn number gesetzt ist.
function UI.Dot(parent, size, number)
	local f = UI.Frame(parent, size, size)
	f:SetFrameLevel(parent:GetFrameLevel() + 12)
	f.ground = "dark"
	local r = UI.Tex(f, "round", "ARTWORK", 0) r:SetPoint("TOPLEFT", -1, 1) r:SetPoint("BOTTOMRIGHT", 1, -1)
	local g = UI.Tex(f, "round", "ARTWORK", 1) g:SetAllPoints()
	local q = UI.Tex(f, "round", "ARTWORK", 2) q:SetPoint("TOPLEFT", 2, -2) q:SetPoint("BOTTOMRIGHT", -2, 2)
	UI.OnStyle(function(s)
		if s.flat then r:SetVertexColor(0, 0, 0, 0) g:SetVertexColor(1, 0.27, 0.23, 1) q:SetVertexColor(1, 0.27, 0.23, 1)
		else r:SetVertexColor(0.24, 0.12, 0.03, 1) g:SetVertexColor(0.95, 0.73, 0.35, 1) q:SetVertexColor(0.76, 0.09, 0.07, 1) end
	end)
	if number then f.count = UI.Text(f, number, "", UI.C.white) f.count:SetPoint("CENTER", 0, 0) f.count:SetTextColor(1, 0.96, 0.86, 1) end
	return f
end
-- Weicher Schatten hinter Schrift auf einem Spielfeld, auf hellem Grund ein heller Schein
function UI.Smudge(t, a)
	UI.OnStyle(function() local v = bright(t:GetParent()) and 1 or 0 t:SetVertexColor(v, v, v, a) end)
	return t
end
-- Schildchen in den Farben des Styles: dunkle Fläche mit Rand, goldene Schrift
function UI.Tag(parent, w, h, size)
	local f = UI.Frame(parent, w, h)
	UI.Back(f, -2)
	f.bg = UI.Slice(f, math.min(10, h / 2 - 1), UI.C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	f.t = UI.Text(f, size, "", UI.C.gold)
	f.t:SetPoint("CENTER")
	return f
end
-- Kästchen zum Ankreuzen
function UI.Check(parent, size)
	local b = UI.Frame(parent, size, size)
	local t = UI.STex(b, "sq_d", "ARTWORK") t:SetAllPoints()
	local k = UI.Tex(b, "i_check", "OVERLAY", 2, UI.C.gold, 1) k:SetSize(size * 0.62, size * 0.62) k:SetPoint("CENTER")
	function b:Set(on) k:SetShown(on and true or false) end
	return b
end

-- Fläche mit runden Ecken aus neun Teilen
local PARTS = {
	-- u0, u1, v0, v1
	{ 0, 0.5, 0, 0.5 }, { 0.5, 1, 0, 0.5 }, { 0, 0.5, 0.5, 1 }, { 0.5, 1, 0.5, 1 },
	{ 0.49, 0.51, 0, 0.5 }, { 0.49, 0.51, 0.5, 1 }, { 0, 0.5, 0.49, 0.51 }, { 0.5, 1, 0.49, 0.51 }, { 0.49, 0.51, 0.49, 0.51 },
}
local Slice = {}
Slice.__index = Slice
-- Aufteilung der klassischen Fensterränder: acht Felder nebeneinander, oben und unten liegen gedreht darin
local EDGE = { { 0.5078, 0.6172 }, { 0.6328, 0.7422 }, { 0.7578, 0.8672 }, { 0.8828, 0.9922 }, { 0.2578, 0.3672 }, { 0.3828, 0.4922 }, { 0.0078, 0.1172 }, { 0.1328, 0.2422 } }
function Slice:Paint(s)
	local plain = s.plain and true or false
	if plain == (self.plain or false) and self.id == s.id then return end
	self.plain, self.id = plain, s.id
	local z = plain and (self.big and 24 or 13) or self.radius
	if s.flat then -- rundere Ecken, soweit die Fläche hoch genug ist
		local h = self.parent:GetHeight() - self.pad[2] - self.pad[4]
		z = math.max(z, math.min(z * 1.4, h > 0 and h / 2 or z))
	end
	self.hot = nil
	for i = 1, 4 do self[i]:SetSize(z, z) end
	local l, t, r, b = unpack(self.pad)
	self[9]:ClearAllPoints()
	if plain then
		local file = self.big and "Interface\\DialogFrame\\UI-DialogBox-Border" or "Interface\\Tooltips\\UI-Tooltip-Border"
		for i = 1, 8 do
			local e = EDGE[i]
			self[i]:SetTexture(file)
			if i == 5 or i == 6 then self[i]:SetTexCoord(e[1], 0.9375, e[2], 0.9375, e[1], 0.0625, e[2], 0.0625)
			else self[i]:SetTexCoord(e[1], e[2], 0.0625, 0.9375) end
		end
		local q = self.big and 7 or 3
		self[9]:SetColorTexture(1, 1, 1, 1)
		self[9]:SetPoint("TOPLEFT", self.parent, "TOPLEFT", l + q, -t - q)
		self[9]:SetPoint("BOTTOMRIGHT", self.parent, "BOTTOMRIGHT", -r - q, b + q)
		self[9]:SetDrawLayer(self.layer, self.sub - 1)
	else
		for i = 1, 9 do self[i]:SetTexture(TEX .. s.id .. "_" .. self.file) local p = self.uv[i] self[i]:SetTexCoord(p[1], p[2], p[3], p[4]) end
		self[9]:SetPoint("TOPLEFT", self[1], "BOTTOMRIGHT", 0, 0)
		self[9]:SetPoint("BOTTOMRIGHT", self[4], "TOPLEFT", 0, 0)
		self[9]:SetDrawLayer(self.layer, self.sub)
	end
	self:Color(unpack(self.last))
end
function Slice:Color(r, g, b, a)
	self.last = { r, g, b, a }
	if self.plain then
		local hot = type(r) == "table" and r == UI.C.gold
		local e = ns.Style().edge or { 0.85, 0.8, 0.7 }
		local m = hot and { 1, 0.82, 0.3 } or self.panel == 2 and e or { e[1] * 0.74, e[2] * 0.74, e[3] * 0.74 }
		if self.big then m = { math.min(1, e[1] * 1.15), math.min(1, e[2] * 1.15), math.min(1, e[3] * 1.15) } end
		for i = 1, 8 do self[i]:SetVertexColor(m[1], m[2], m[3], 1) end
		local v = hot and 0.12 or self.panel == 2 and 0.045 or 0.07
		self[9]:SetVertexColor(v, v * 0.95, v * 0.88, self.panel == 2 and 0.92 or 0.6)
		return self
	end
	if self.panel and self.file and type(r) == "table" and ns.Style().flat then -- Glas: Ausgewähltes blau, sonst nur heller oder schwächer
		local hot = r == UI.C.gold
		if hot ~= (self.hot or false) then
			self.hot = hot
			for i = 1, 9 do self[i]:SetTexture(TEX .. ns.Style().id .. "_" .. (hot and "panelh" or self.file)) end
		end
		local v = (hot or (g or 1) > 0.35) and 1 or 0.85
		if hot then r, g, b, a = r[1], r[2], r[3], 1 else r, g, b, a = 1, 1, 1, v end
	elseif type(r) == "table" then
		if self.panel then -- Lederfläche mit Goldrand: nur heller oder dunkler, nie umfärben
			a = 1
			if r == UI.C.gold or (g or 1) > 0.35 then r, g, b = 1, 1, 1 else r, g, b = 0.8, 0.76, 0.76 end
		else r, g, b, a = r[1], r[2], r[3], g end
	end
	for i = 1, 9 do self[i]:SetVertexColor(r, g, b, a or 1) end
	return self
end
function Slice:Alpha(a) for i = 1, 9 do self[i]:SetAlpha(a) end return self end
function Slice:Shown(s) for i = 1, 9 do self[i]:SetShown(s) end return self end

-- l, t, r, b: Abstand der Ränder vom Elternrahmen nach innen (negativ = nach außen)
function UI.Slice(parent, radius, color, alpha, layer, sub, l, t, r, b, file, cut)
	local big = file == "shadow" and radius
	l, t, r, b = l or 0, t or 0, r or 0, b or 0
	local s = setmetatable({}, Slice)
	-- dunkle Flächen werden zu Leder mit Goldrand
	if not file and color and color[1] + color[2] + color[3] < 0.62 then
		if color == UI.C.black and (alpha or 1) <= 0.5 then file, cut, s.panel = "panel", 0.36, 1
		elseif (alpha or 1) >= 0.9 then file, cut, s.panel = "panel2", 0.36, 2 end
	end
	if file == "btn" then return UI.Hex(parent, "r", parent:GetWidth(), parent:GetHeight()) end
	if file == "panel" or file == "panel2" then s.panel, cut = file == "panel2" and 2 or 1, cut or 0.2 end
	radius = big or math.min(radius, s.panel and 11 or 9)
	local uv = {}
	for i = 1, 9 do
		local x = (STYLED[file] and UI.STex or UI.Tex)(parent, file or "round", layer or "BACKGROUND", sub)
		local p = PARTS[i]
		if cut then -- eigene Schnittkante (für den Handyrahmen)
			local cu, cv = cut, cut
			if s.panel then cu, cv = 0.0977, 0.195 end
			local q = {
				{ 0, cu, 0, cv }, { 1 - cu, 1, 0, cv }, { 0, cu, 1 - cv, 1 }, { 1 - cu, 1, 1 - cv, 1 },
				{ cu, 1 - cu, 0, cv }, { cu, 1 - cu, 1 - cv, 1 }, { 0, cu, 0.45, 0.55 }, { 1 - cu, 1, 0.45, 0.55 }, { cu, 1 - cu, 0.45, 0.55 },
			}
			p = q[i]
		end
		x:SetTexCoord(p[1], p[2], p[3], p[4])
		s[i] = x
		uv[i] = p
	end
	for i = 1, 4 do s[i]:SetSize(radius, radius) end
	s[1]:SetPoint("TOPLEFT", parent, "TOPLEFT", l, -t)
	s[2]:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -r, -t)
	s[3]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", l, b)
	s[4]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -r, b)
	local function span(i, a, ap, c, cp)
		s[i]:SetPoint("TOPLEFT", s[a], ap, 0, 0)
		s[i]:SetPoint("BOTTOMRIGHT", s[c], cp, 0, 0)
	end
	span(5, 1, "TOPRIGHT", 2, "BOTTOMLEFT")
	span(6, 3, "TOPRIGHT", 4, "BOTTOMLEFT")
	span(7, 1, "BOTTOMLEFT", 3, "TOPRIGHT")
	span(8, 2, "BOTTOMLEFT", 4, "TOPRIGHT")
	span(9, 1, "BOTTOMRIGHT", 4, "TOPLEFT")
	s:Color(color or UI.C.white, alpha or 1)
	if STYLED[file] then
		s.uv, s.file, s.parent, s.radius, s.layer, s.sub, s.pad = uv, file, parent, radius, layer or "BACKGROUND", sub or 0, { l, t, r, b }
		s.id = ns.Style().id
		if ns.Style().plain or ns.Style().flat then s.id = nil s:Paint(ns.Style()) end
		UI.Self(s)
	elseif color == UI.C.cream then UI.OnStyle(function() s:Color(color, alpha or 1) end) end
	return s
end
-- großer Fensterrand statt des dünnen, nur im schlichten Look zu sehen
function Slice:Window() self.big = true if self.plain then self.id = nil self:Paint(ns.Style()) end return self end

function UI.Frame(parent, w, h, kind)
	local f = CreateFrame(kind or "Frame", nil, parent)
	f:SetSize(w, h)
	return f
end

function UI.Panel(parent, w, h, radius, alpha, color)
	local f = UI.Frame(parent, w, h)
	f.bg = UI.Slice(f, radius or 16, color or UI.C.black, alpha or 0.24)
	return f
end

---------------------------------------------------------------- Knöpfe
local C_LABEL, C_SIGN = UI.C.label, UI.C.sign
local KIND = { gold = "r", red = "x", green = "g", glass = "d" }

function UI.Button(parent, w, h, text, style, icon, onClick, size)
	local b = UI.Frame(parent, w, h, "Button")
	local face = CreateFrame("Frame", nil, b)
	face:SetSize(w, h)
	face:SetPoint("CENTER")
	if style ~= "glass" then face.ground = "dark" end
	b.face = face
	face.bg = UI.Hex(face, KIND[style or "gold"], w, h)
	local max = size or (h >= 46 and 16 or 13)
	if text then
		b.label = UI.Text(face, max, text, UI.C.white, UI.DISPLAY)
		b.label:SetPoint("CENTER", face, "CENTER", icon and 11 or 0, 0)
	end
	if icon then
		local s = text and math.min(20, math.floor(h * 0.42)) or math.floor(h * 0.46)
		b.icon = UI.Tex(face, "i_" .. icon, "OVERLAY")
		b.icon:SetSize(s, s)
		if text then b.icon:SetPoint("RIGHT", b.label, "LEFT", -6, 0) else b.icon:SetPoint("CENTER", face, "CENTER", 0, 0) end
	end
	local over = false
	local function tint() face.bg:Light(over) end
	if b.label then b.label:SetTextColor(C_LABEL[1], C_LABEL[2], C_LABEL[3], 1) texts[b.label] = "label" end
	if b.icon then UI.OnStyle(function() b.icon:SetVertexColor(C_SIGN[1], C_SIGN[2], C_SIGN[3], b.icon:GetAlpha()) end) end
	local function fit() -- lange Texte kleiner statt abgeschnitten
		if not b.label then return end
		local z, room = max, b:GetWidth() - (w / h < 1.5 and 12 or h * 0.8) - (icon and 24 or 0)
		b.label:SetFont(UI.DISPLAY, z, "")
		while z > 8 and b.label:GetStringWidth() > room do z = z - 0.5 b.label:SetFont(UI.DISPLAY, z, "") end
	end
	UI.OnStyle(fit)
	local function press(d) face:SetPoint("CENTER", d, -d) end
	b:SetScript("OnMouseDown", function() if b:IsEnabled() then press(1) end end)
	b:SetScript("OnMouseUp", function() press(0) end)
	b:SetScript("OnEnter", function() over = true tint() end)
	b:SetScript("OnLeave", function() over = false tint() press(0) end)
	b:SetScript("OnClick", function(self)
		ns.Sound("tap")
		if onClick then onClick(self) end
	end)
	function b:Enable2(on)
		if on then b:Enable() else b:Disable() end
		b:SetAlpha(on and 1 or 0.4)
	end
	function b:Icon(n) if b.icon then b.icon:SetTexture(TEX .. "i_" .. n) end end
	function b:Text(t) if b.label then b.label:SetText(t) fit() end end
	return b
end

-- Quadratisches Symbol mit Metallrahmen, wie im Spiel
function UI.Icon(parent, size, name)
	local f = UI.Frame(parent, size, size)
	-- der dünne Rand der einfachen Styles lässt sonst einen Spalt frei
	local under = UI.Tex(f, nil, "BORDER", 0, 0.03, 0.02, 0.02) under:SetPoint("TOPLEFT", size * 0.06, -size * 0.06) under:SetPoint("BOTTOMRIGHT", -size * 0.06, size * 0.06)
	UI.OnStyle(function(s) under:SetShown(s.plain or false) end)
	f.t = UI.Tex(f, nil, "ARTWORK")
	f.t:SetPoint("TOPLEFT", size * 0.08, -size * 0.08)
	f.t:SetPoint("BOTTOMRIGHT", -size * 0.08, size * 0.08)
	f.edge = UI.STex(f, "iconframe", "OVERLAY")
	f.edge:SetAllPoints()
	UI.Round(f, f.t, "nd_maske")
	-- festes Bild aus dem Spiel, wechselt nicht mit dem Style
	function f:File(file) ns.SetIconFile(f.t, file) end
	function f:Set(n) f.name = n f.t:SetVertexColor(1, 1, 1, 1) ns.SetIcon(f.t, n) end
	if name then f:Set(name) end
	return f
end

---------------------------------------------------------------- Avatar mit Klassenfarbe
local C_RIM = hex("20242f")
-- In den Spielen zeigen die Köpfe das Gesicht der Spielfigur. Das geht nur bei mir und bei Leuten aus der Gruppe, die in der Nähe sind.
local faces = setmetatable({}, { __mode = "k" })
local function unitOf(name)
	if not SetPortraitTexture or not name then return end
	local u = ns.IsMe(name) and "player" or ns.Roll.Unit(name)
	if not u then return end
	if u ~= "player" then
		local ok, near = pcall(UnitIsVisible, u)
		if not ok or ns.Secret(near) or not near then return end
	end
	return u
end
local function look() -- wer ist in Sicht gekommen oder verschwunden?
	for f in pairs(faces) do
		if f.who and f:IsVisible() and unitOf(f.who[1]) ~= f.unit then f.unit = nil f:Set(unpack(f.who, 1, 3)) end
	end
end
-- Auch wer gerade nicht zu sehen ist, braucht danach ein neues Gesicht
ns.Event("UNIT_PORTRAIT_UPDATE", function(u) for f in pairs(faces) do if f.unit == u then f.unit = nil end end look() end)
ns.Event("PORTRAITS_UPDATED", function() for f in pairs(faces) do f.unit = nil end look() end)
ns.Event("GROUP_ROSTER_UPDATE", function() for f in pairs(faces) do f.unit = nil end for f in pairs(faces) do if f.who and f:IsVisible() then f:Set(unpack(f.who, 1, 3)) end end end)
C_Timer.NewTicker(2, function() look() end)
function UI.Avatar(parent, size)
	local f = UI.Frame(parent, size, size)
	f.ground = "dark" -- der Buchstabe steht auf der Klassenfarbe
	f.halo = UI.Tex(f, "glow", "BACKGROUND", -1, UI.C.gold, 0)
	f.halo:SetSize(size * 1.9, size * 1.9)
	f.halo:SetPoint("CENTER")
	f.fill = UI.Tex(f, nil, "BORDER", 0)
	f.fill:SetPoint("TOPLEFT", size * 0.08, -size * 0.08)
	f.fill:SetPoint("BOTTOMRIGHT", -size * 0.08, size * 0.08)
	f.pic = UI.Tex(f, "on_kopf", "ARTWORK", 0)
	f.pic:SetPoint("TOPLEFT", size * 0.08, -size * 0.08)
	f.pic:SetPoint("BOTTOMRIGHT", -size * 0.08, size * 0.08)
	f.edge = UI.Tex(f, "iconframe2", "OVERLAY", 1)
	f.edge:SetAllPoints()
	-- für die Spiele: Gesicht der Figur und ein kräftiger Ring in der Klassenfarbe
	function f:Face()
		if f.face then return f end
		f.face = true faces[f] = true
		f.band = UI.Tex(f, "round", "BACKGROUND", 1) f.band:SetPoint("CENTER") f.band:SetSize(size * 1.06, size * 1.06)
		f.photo = UI.Tex(f, nil, "ARTWORK", 1) f.photo:SetAllPoints(f.pic) f.photo:Hide() -- eigenes Feld: Das Gesicht lädt später nach
		UI.Round(f, f.photo, "mask")
		for _, t in ipairs({ f.fill, f.pic }) do t:SetPoint("TOPLEFT", size * 0.1, -size * 0.1) t:SetPoint("BOTTOMRIGHT", -size * 0.1, size * 0.1) end
		UI.OnStyle(function(s) f.band:SetShown(s.flat or false) f.edge:SetShown(not s.flat) if s.flat then f.photo:SetTexCoord(0.06, 0.94, 0.06, 0.94) else f.photo:SetTexCoord(0.16, 0.84, 0.16, 0.84) end end)
		return f
	end
	-- bei „Dunkel" rund mit feinem Ring
	UI.Round(f, f.fill, "mask") UI.Round(f, f.pic, "mask")
	local sign
	local function rim(s) if sign then if s.flat then f.edge:SetVertexColor(1, 1, 1, 0.25) else f.edge:SetVertexColor(0.92, 0.72, 0.36, 1) end end end
	UI.OnStyle(function(s) f.edge:SetTexture(TEX .. (s.flat and "nd_ring" or "iconframe2")) rim(s) end)
	f.letter = UI.Text(f, math.floor(size * 0.48), "", UI.C.white, UI.DISPLAY)
	f.letter:SetPoint("CENTER", 0, 0)
	f.bot = { SetTexture = function() end, Show = function() end }
	-- name: voller Name, damit das Profilbild gefunden wird
	function f:Set(name, class, isBot)
		local r, g, b = UI.ClassColor(class)
		sign = nil
		f.edge:SetVertexColor(r, g, b, 1)
		f.fill:SetVertexColor(r * 0.42, g * 0.42, b * 0.42, 1)
		f.pic:SetVertexColor(1, 1, 1, 1)
		if f.face then
			local w = f.who
			if not w or w[1] ~= name then f.unit = nil end
			f.who = { name, class, isBot }
			f.band:SetVertexColor(r, g, b, 1)
			local u = not isBot and unitOf(name) or nil
			if u and u ~= f.unit and not pcall(SetPortraitTexture, f.photo, u) then u = nil end
			f.unit = u
			f.photo:SetShown(u ~= nil)
			if u then f.pic:Hide() f.letter:SetText("") return end
		end
		local path, game
		if not isBot and name then path, game = ns.PicPath(ns.PicOf(name)) end
		f.pic:SetShown(isBot or path ~= nil)
		if isBot then ns.SetIcon(f.pic, "bot")
		elseif path then
			ns.NoIcon(f.pic)
			f.pic:SetTexture(path)
			if game then f.pic:SetTexCoord(0.07, 0.93, 0.07, 0.93) else f.pic:SetTexCoord(0, 1, 0, 1) end
		end
		f.letter:SetText((isBot or path) and "" or (name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
	end
	function f:Icon(name)
		f.letter:SetText("")
		if f.face then f.who, f.unit = nil, nil f.photo:Hide() end
		f.pic:Show()
		ns.SetIcon(f.pic, name)
		sign = true rim(ns.Style())
		f.fill:SetVertexColor(0, 0, 0, 1)
	end
	f.dot = UI.Frame(f, size * 0.36, size * 0.36)
	f.dot:SetPoint("BOTTOMRIGHT", 2, -1)
	local rim = UI.Tex(f.dot, "round", "ARTWORK", 0, C_RIM, 1) rim:SetAllPoints()
	local core = UI.Tex(f.dot, "round", "ARTWORK", 1) core:SetPoint("TOPLEFT", 2, -2) core:SetPoint("BOTTOMRIGHT", -2, 2)
	f.dot:Hide()
	function f:Status(id)
		f.dot:SetShown(id ~= nil)
		if id then local c = id == "off" and { 0.5, 0.53, 0.6 } or ns.StatusInfo(id).c core:SetVertexColor(c[1], c[2], c[3], 1) end
	end
	function f:Halo(on)
		if f.haloOn == on then return end
		f.haloOn = on
		UI.Tween("halo" .. tostring(f), 0.3, on and 0 or 0.95, on and 0.95 or 0, function(v) if ns.Style().flat then f.halo:SetVertexColor(0.30, 0.64, 1, v * 0.7) else f.halo:SetVertexColor(1, 0.85, 0.4, v) end end)
	end
	return f
end

---------------------------------------------------------------- Umschalter mit gleitender Markierung
function UI.Segment(parent, w, h, items, onPick)
	local f = UI.Panel(parent, w, h, h / 2, 0.28)
	f.cells = {}
	local n = #items
	local cw = (w - 6) / n
	local knob = UI.Frame(f, cw, h - 6)
	local kbg = UI.Slice(knob, 8, UI.C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "btn", 0.3)
	local kink = UI.C.title
	local function at(i) return 3 + (i - 1) * cw end
	function f:Select(i, instant)
		if f.sel == i then return end
		local from = f.sel and at(f.sel) or at(i)
		f.sel = i
		local function put(x) knob:ClearAllPoints() knob:SetPoint("LEFT", f, "LEFT", x, 0) end
		if instant then put(at(i)) else UI.Tween("seg" .. tostring(f), 0.25, from, at(i), put, "back") end
		f:Paint()
	end
	function f:Paint()
		for k, c in ipairs(f.cells) do
			local on = k == f.sel
			if c.icon then local v = on and 1 or 0.55 c.icon:SetVertexColor(v, v, v, 1)
			else c.ground = on and "dark" or nil local col = on and kink or UI.C.cream c.label:SetTextColor(col[1], col[2], col[3], on and 1 or 0.8) end
		end
	end
	for i, name in ipairs(items) do
		local c = UI.Frame(f, cw, h, "Button")
		c:SetPoint("LEFT", f, "LEFT", at(i), 0)
		c:SetFrameLevel(knob:GetFrameLevel() + 2)
		if type(name) == "table" then
			c.icon = UI.Tex(c, nil, "OVERLAY")
			ns.SetIcon(c.icon, name.icon)
			c.icon:SetSize(math.min(20, cw - 4), math.min(20, cw - 4))
			c.icon:SetPoint("CENTER")
		else
			c.label = UI.Text(c, 13, name)
			UI.Fit(c.label, cw - 4, 13)
			c.label:SetPoint("CENTER")
		end
		c:SetScript("OnClick", function()
			ns.Sound("tap")
			f:Select(i)
			onPick(i)
		end)
		f.cells[i] = c
	end
	return f
end

---------------------------------------------------------------- Eingabefeld
function UI.Edit(parent, w, h, size, placeholder, maxBytes)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w, h)
	UI.OnStyle(function() local q, k = UI.Face(UI.TEXT, size) e:SetFont(q, k, "") end)
	e:SetAutoFocus(false)
	e:SetMaxBytes(maxBytes or 200)
	UI.Ink(e, "SetTextColor", "GetTextColor")
	e:SetTextColor(1, 1, 1, 1)
	local p = UI.Text(e, size, placeholder, UI.C.white, UI.TEXT, "LEFT")
	p:SetPoint("LEFT", 1, 0)
	p:SetAlpha(0.5)
	local function hint() p:SetShown(e:GetText() == "" and not e:HasFocus()) end
	e:SetScript("OnEscapePressed", function() e:ClearFocus() end)
	e:SetScript("OnEditFocusGained", hint)
	e:SetScript("OnEditFocusLost", function() hint() if e.done then e.done() end end)
	e:SetScript("OnTextChanged", function(_, user) hint() if user and e.typed then e.typed() end end)
	return e
end

-- Funken, Rauch, Münzen: fliegende Bilder aus einem Vorrat. Burst(x, y, Anzahl, o) wirft welche los, gemessen von der Mitte.
-- o: tex, add (leuchtet), size, grow, speed, up, grav, life, spin, col, alpha
function UI.Flying(parent, level)
	local f = UI.Frame(parent, 10, 10) f:SetPoint("CENTER") f:SetFrameLevel(level) f:EnableMouse(false) -- ohne Platz zeichnet WoW nichts
	local free, on = {}, {}
	function f:Burst(x, y, n, o)
		if not f:IsVisible() or not ns.db.opts.fx then return end
		for _ = 1, n do
			local l = free[o.tex] or {} free[o.tex] = l
			local b = table.remove(l)
			if not b then
				if #on > 90 then return end
				b = { t = UI.Tex(f, o.tex, "OVERLAY", 1) } if o.add then b.t:SetBlendMode("ADD") end
			end
			local a, v = math.random() * (2 * math.pi), (o.speed or 0) * (0.3 + 0.7 * math.random())
			b.o, b.x, b.y, b.vx, b.vy = o, x + (math.random() - 0.5) * (o.wide or 0), y + (math.random() - 0.5) * (o.high or 0), math.cos(a) * v, math.sin(a) * v + (o.up or 0)
			b.age, b.life, b.r, b.vr, b.s = 0, (o.life or 0.8) * (0.6 + 0.4 * math.random()), math.random() * (2 * math.pi), (math.random() - 0.5) * (o.spin or 0), (o.size or 10) * (0.6 + 0.6 * math.random())
			local c = o.col b.t:SetVertexColor(c and c[1] or 1, c and c[2] or 1, c and c[3] or 1, 1)
			b.t:Hide() on[#on + 1] = b
		end
	end
	f:SetScript("OnUpdate", function(_, dt)
		if #on == 0 then return end
		dt = math.min(dt, 0.05)
		for i = #on, 1, -1 do
			local b = on[i] local o = b.o
			b.age = b.age + dt
			local p = b.age / b.life
			if p >= 1 then b.t:Hide() table.remove(on, i) table.insert(free[o.tex], b)
			else
				b.vy = b.vy - (o.grav or 0) * dt
				b.x, b.y, b.r = b.x + b.vx * dt, b.y + b.vy * dt, b.r + b.vr * dt
				local s = b.s * (1 + (o.grow or -0.6) * p)
				b.t:SetSize(s, s) b.t:SetRotation(b.r) b.t:SetAlpha((o.alpha or 1) * math.min(1, (1 - p) * 2, p * 12))
				b.t:SetPoint("CENTER", f, "CENTER", b.x, b.y) b.t:Show()
			end
		end
	end)
	function f:Clear() for i = #on, 1, -1 do on[i].t:Hide() table.insert(free[on[i].o.tex], table.remove(on, i)) end end
	return f
end
UI.FX = {
	glint = { tex = "p_ember", add = true, size = 7, speed = 40, up = 20, grav = 120, life = 0.5 }, -- von der Lunte
	blast = { tex = "gr_funke", add = true, size = 15, speed = 330, up = 40, grav = 300, life = 1, spin = 12 },
	smoke = { tex = "gr_rauch", size = 60, grow = 1.4, speed = 90, up = 26, life = 1.5, spin = 1.5, col = { 0.35, 0.32, 0.34 }, alpha = 0.75 },
	ember = { tex = "p_ember", add = true, size = 8, speed = 12, up = 34, life = 2.4, wide = 240, high = 200 },
	splash = { tex = "p_ember", add = true, size = 13, speed = 90, up = 90, grav = 300, life = 0.8, wide = 30 },
	fume = { tex = "gr_rauch", size = 34, grow = 1.2, speed = 14, up = 30, life = 1.1, spin = 1, col = { 0.4, 0.3, 0.28 }, alpha = 0.5, wide = 20 },
	coin = { tex = "muenze_k", size = 20, grow = 0, speed = 150, up = 190, grav = 460, life = 1.6, spin = 14 },
	star = { tex = "gr_funke", add = true, size = 14, speed = 170, up = 30, grav = 120, life = 0.9, spin = 8 },
	drop = { tex = "round", size = 6, speed = 70, up = 95, grav = 330, life = 0.7, col = { 0.65, 0.9, 1 }, alpha = 0.9 }, -- Wasser
	chip = { tex = "st_stein", size = 9, grow = -0.2, speed = 130, up = 60, grav = 380, life = 0.7, spin = 14 }, -- Splitter
	dust = { tex = "gr_rauch", size = 22, grow = 1.3, speed = 34, up = 8, life = 0.7, spin = 2, col = { 0.8, 0.75, 0.7 }, alpha = 0.4 },
	pop = { tex = "p_ember", add = true, size = 11, speed = 150, up = 10, grav = 130, life = 0.65 }, -- kleiner Funkenstoß
}
-- Explosion in 16 Bildern mit Blitz und Druckwelle. Fire(x, y, Größe)
function UI.Boom(parent, level)
	local f = UI.Frame(parent, 10, 10) f:SetPoint("CENTER") f:SetFrameLevel(level) f:EnableMouse(false)
	local flash = UI.Tex(f, "glow", "OVERLAY", 0, 1, 0.8, 0.45, 1) flash:SetBlendMode("ADD")
	local wave = UI.Tex(f, "gr_welle", "OVERLAY", 1) wave:SetBlendMode("ADD")
	local fire = UI.Tex(f, "gr_knall", "OVERLAY", 2)
	local l = { flash, wave, fire }
	UI.booms = (UI.booms or 0) + 1
	local key = "boom" .. UI.booms
	function f:Stop() UI.Stop(key) for _, t in ipairs(l) do t:Hide() end end
	function f:Fire(x, y, z)
		if not f:IsVisible() or not ns.db.opts.fx then return end
		UI.Frame16(fire, 0) fire:SetSize(z, z) wave:SetSize(z * 0.15, z * 0.15) flash:SetSize(z * 2.2, z * 2.2)
		for _, t in ipairs(l) do t:SetPoint("CENTER", f, "CENTER", x, y) t:Show() end
		UI.Tween(key, 0.8, 0, 1, function(p)
			UI.Frame16(fire, p) wave:SetSize(z * (0.15 + 1.2 * p), z * (0.15 + 1.2 * p))
			wave:SetAlpha(math.max(0, 1 - p * 1.5)) flash:SetAlpha(math.max(0, 1 - p * 3))
		end, "linear", function() f:Stop() end)
	end
	f:Stop()
	return f
end
-- Bild p (0 bis 1) der Explosion
function UI.Frame16(t, p)
	local k = math.max(0, math.min(15, math.floor(p * 16)))
	local u, v = k % 4 / 4, math.floor(k / 4) / 4
	t:SetTexCoord(u, u + 0.25, v, v + 0.25)
end
---------------------------------------------------------------- Konfetti
function UI.Confetti(parent, w, h)
	local f = UI.Frame(parent, w, h)
	f:SetPoint("TOP")
	f.bits = {}
	local cols = { UI.C.gold, UI.C.x, UI.C.o, UI.C.green, UI.C.cream }
	for i = 1, 34 do
		local t = UI.Tex(f, nil, "OVERLAY", 0, cols[i % 5 + 1], 1)
		t:SetSize(5 + i % 3 * 2, 9)
		t:Hide()
		f.bits[i] = { t = t }
	end
	f:Hide()
	f:SetScript("OnUpdate", function(self, dt)
		dt = math.min(dt, 0.05)
		self.time = self.time + dt
		for _, b in ipairs(self.bits) do
			b.vy = b.vy - 420 * dt
			if b.vy < -130 then b.vy = -130 end
			b.x, b.y, b.r = b.x + b.vx * dt + math.sin(self.time * 4 + b.ph) * 0.6, b.y + b.vy * dt, b.r + b.vr * dt
			b.t:ClearAllPoints()
			b.t:SetPoint("CENTER", self, "CENTER", b.x, b.y)
			b.t:SetRotation(b.r)
			b.t:SetAlpha(math.max(0, math.min(1, (3.6 - self.time) / 0.8)))
		end
		if self.time > 3.6 then self:Hide() end
	end)
	function f:Burst()
		self.time = 0
		for _, b in ipairs(self.bits) do
			local a = math.random() * math.pi
			local v = 140 + math.random() * 240
			b.x, b.y = 0, 40
			b.vx, b.vy = math.cos(a) * v * 0.7, math.sin(a) * v + 60
			b.r, b.vr, b.ph = math.random() * 6, (math.random() - 0.5) * 14, math.random() * 6
			b.t:Show()
		end
		self:Show()
	end
	return f
end
