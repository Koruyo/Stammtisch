-- Stammtisch – UI_Kit: Animationen, runde Flächen, Knöpfe
local _, ns = ...
local UI = {}
ns.UI = UI

UI.W, UI.H = 288, 600 -- Bildschirm des Handys
local TEX = ns.PATH .. "Textures\\"
local FONTS = { wow = { ns.PATH .. "Fonts\\Titel.ttf", ns.PATH .. "Fonts\\Lesen2.ttf" }, glas = { ns.PATH .. "Fonts\\GlasTitel.ttf", ns.PATH .. "Fonts\\Glas.ttf" } }
UI.DISPLAY, UI.TEXT = FONTS.wow[1], FONTS.wow[2] -- wechseln mit dem Style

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
}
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

---------------------------------------------------------------- Grundbausteine
local tints = setmetatable({}, { __mode = "k" })
local GROUND = { 0.05, 0.035, 0.03 } -- dunkler Grund hinter Flächen, im hellen Style hell
local function near(a, b) return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.02 end
local function tint(t, alpha)
	local i = tints[t]
	local c = i.ground and ns.Style().base or i.c
	local r, g, b = c[1], c[2], c[3]
	if c == UI.C.title and ns.Style().glass then r, g, b = UI.GlassInk(ns.Style(), r, g, b) end
	i.now = { r, g, b }
	t:SetVertexColor(r, g, b, alpha)
end
function UI.Tex(parent, file, layer, sub, r, g, b, a)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	if file then t:SetTexture(TEX .. file) else t:SetColorTexture(1, 1, 1, 1) end
	if type(r) == "table" then
		t:SetVertexColor(r[1], r[2], r[3], g or 1)
		if r == UI.C.gold or r == UI.C.title then tints[t] = { c = r } tint(t, g or 1) end
	elseif r then
		t:SetVertexColor(r, g, b, a or 1)
		if not file and r > b and r + g + b < 0.32 then tints[t] = { c = { r, g, b }, ground = true } tint(t, a or 1) end
	end
	return t
end

-- Texturen, die es in jedem Style gibt: Dateiname beginnt mit dem Kürzel des Styles
local styled = {}
function UI.OnStyle(fn) styled[#styled + 1] = fn fn(ns.Style()) end
-- Schriften: Rolle, eigentliche Farbe, Einpassung. Der iPhone-Look rechnet die Farbe für seinen Grund um.
local texts = setmetatable({}, { __mode = "k" })
local base -- Schriftfarben der gemalten Styles
function UI.GlassInk(s, r, g, b)
	local L = 0.299 * r + 0.587 * g + 0.114 * b
	local soft = math.max(r, g, b) - math.min(r, g, b) <= 0.12 or (r >= g and g >= b and r - b < 0.40)
	if not s.light then
		if soft and L > 0.35 then return L * 0.96, L * 0.975, math.min(1, L * 1.04) end
		return r, g, b
	end
	if soft then
		if L < 0.3 then return r, g, b end
		local v = math.min(0.36, 0.11 + (1 - L) * 0.85)
		return v, v + 0.01, v + 0.04
	end
	local y = 0.2126 * r ^ 2.2 + 0.7152 * g ^ 2.2 + 0.0722 * b ^ 2.2
	if y <= 0.15 then return r, g, b end
	local k = (0.15 / y) ^ (1 / 2.2)
	return r * k, g * k, b * k
end
local function ink(f, i, a)
	local s, r, g, b = ns.Style(), i.r, i.g, i.b
	if s.glass then if i.fill then r, g, b = 1, 1, 1 else r, g, b = UI.GlassInk(s, r, g, b) end end
	i.raw(f, r, g, b, a)
end
local function color(f, r, g, b, a) local i = texts[f] i.r, i.g, i.b = r, g, b ink(f, i, a or 1) end
-- Schrift auf einer farbigen Fläche: im iPhone-Look immer weiß
function UI.OnFill(f, on) local i = texts[f] if (i.fill or false) ~= (on or false) then i.fill = on or nil local a = f:GetAlpha() ink(f, i, a) f:SetAlpha(a) end end
local function shade(f, i, s) if i.role == 1 and not i.dark then f:SetShadowColor(0, 0, 0, s.glass and 0 or 0.85) f:SetShadowOffset(1, -1) end end
-- Gold und Titelfarbe gehören zum Style. Umgefärbt wird nur, was gerade noch die alte Farbe trägt.
local look
local function recolor(s)
	base = base or { gold = { unpack(UI.C.gold) }, title = { unpack(UI.C.title) }, label = { unpack(UI.C.label) }, sign = { unpack(UI.C.sign) } }
	local tone = s.gold and { gold = s.gold, title = s.title or s.gold, label = s.label or s.gold, sign = s.label or s.gold } or base
	local pair = s.glass and FONTS.glas or FONTS.wow
	local newfont, newlook = pair[1] ~= UI.DISPLAY, look ~= (s.glass and s.id or "")
	look = s.glass and s.id or ""
	UI.DISPLAY, UI.TEXT = pair[1], pair[2]
	local swap = {}
	for k, old in pairs(base) do
		local want = tone[k]
		local c = UI.C[k]
		if c[1] ~= want[1] or c[2] ~= want[2] or c[3] ~= want[3] then
			swap[#swap + 1] = { c[1], c[2], c[3], want, k }
			c[1], c[2], c[3] = want[1], want[2], want[3]
		end
	end
	if not swap[1] and not newlook then return end
	for f, i in pairs(texts) do
		local hit
		for _, w in ipairs(swap) do if (not hit or i.kind == w[5]) and near({ i.r, i.g, i.b }, w) then hit = w end end
		if hit then i.kind, i.r, i.g, i.b = hit[5], hit[4][1], hit[4][2], hit[4][3] end
		local a = f:GetAlpha()
		if hit or newlook then ink(f, i, a) f:SetAlpha(a) end
		if newfont then
			local _, z = f:GetFont()
			f:SetFont(pair[i.role], z, "")
			shade(f, i, s)
			if i.refit then i.refit() elseif i.fit then UI.Fit(f, i.fit[1], i.fit[2], pair[i.fit[3]], i.fit[4]) end
		end
	end
	for t, i in pairs(tints) do
		local r, g, b, a = t:GetVertexColor()
		if near({ r, g, b }, i.now) then tint(t, a or 1) end
	end
end
function UI.Restyle() local s = ns.Style() recolor(s) for _, fn in ipairs(styled) do fn(s) end end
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
		t:SetTexture(TEX .. (s.skin and "on" or s.glass and file == "drache" and "wolke" or s.glass and (file == "krone" or file == "kopf") and "on" or s.id) .. (s.glass and file == "drache" and "" or "_" .. file))
		if t.skinned then t.skinned = nil t:SetTexCoord(0, 1, 0, 1) t:SetVertexColor(1, 1, 1, t:GetAlpha()) end
	end
end
styled[1] = function(s)
	for t, file in pairs(parts) do UI.Skin(t, file, s) end
	for o in pairs(own) do o:Paint(s) end
end
UI.STYLED = STYLED

function UI.Text(parent, size, text, tone, font, justify)
	local f = parent:CreateFontString(nil, "OVERLAY")
	f:SetFont(font or UI.TEXT, size, "")
	f:SetJustifyH(justify or "CENTER")
	f:SetWordWrap(false)
	local c = tone or UI.C.white
	if c == UI.C.white then c = font == UI.DISPLAY and UI.C.title or UI.C.text end
	local i = { raw = f.SetTextColor, role = font == UI.DISPLAY and 1 or 2, dark = c == UI.C.ink, kind = c == UI.C.gold and "gold" or c == UI.C.title and "title" or "?" }
	texts[f] = i
	f.SetTextColor = color
	f:SetTextColor(c[1], c[2], c[3], 1)
	shade(f, i, ns.Style())
	f:SetText(text or "")
	return f
end

-- Text so weit verkleinern, bis er in die Breite passt
function UI.Fit(f, w, size, font, min)
	if texts[f] then texts[f].fit = { w, size, font == UI.DISPLAY and 1 or 2, min } end
	f:SetWidth(0)
	local z = size
	f:SetFont(font or UI.TEXT, z, "")
	while z > (min or 8) and f:GetStringWidth() > w do z = z - 0.5 f:SetFont(font or UI.TEXT, z, "") end
	if f:GetStringWidth() > w then f:SetWidth(w) end
	return f
end
-- Deckende Unterlage für halb durchsichtige Flächen, spart die abgeschrägten Ecken aus
function UI.Back(f, sub)
	local b, q = {}, {}
	for i = 1, 2 do b[i] = UI.Tex(f, nil, "BACKGROUND", sub, 0.05, 0.035, 0.03) end
	UI.OnStyle(function(s)
		if s.glass and not q[1] then -- runde Ecken im iPhone-Look
			for i, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
				q[i] = UI.Tex(f, "round", "BACKGROUND", sub)
				q[i]:SetTexCoord((i - 1) % 2 / 2, (i - 1) % 2 / 2 + 0.5, i > 2 and 0.5 or 0, i > 2 and 1 or 0.5)
				q[i]:SetPoint(p, i % 2 == 1 and 1 or -1, i > 2 and 1 or -1)
			end
		end
		local h = f:GetHeight()
		local z = s.glass and math.min(18, h > 0 and h / 2 or 14)
		for i = 1, 2 do
			local x, y = i == 1 and 9 or 2, i == 1 and 2 or 9
			if z then x, y = i == 1 and z or 1, i == 1 and 1 or z end
			b[i]:SetPoint("TOPLEFT", x, -y) b[i]:SetPoint("BOTTOMRIGHT", -x, y)
		end
		for _, t in ipairs(q) do
			t:SetShown(s.glass or false)
			if z then t:SetSize(z - 1, z - 1) t:SetVertexColor(s.base[1], s.base[2], s.base[3], 1) end
		end
	end)
end
-- Kleiner roter Punkt mit Goldrand, liegt immer über dem Bild daneben. Mit Zahl, wenn number gesetzt ist.
function UI.Dot(parent, size, number)
	local f = UI.Frame(parent, size, size)
	f:SetFrameLevel(parent:GetFrameLevel() + 12)
	local r = UI.Tex(f, "round", "ARTWORK", 0, 0.24, 0.12, 0.03, 1) r:SetPoint("TOPLEFT", -1, 1) r:SetPoint("BOTTOMRIGHT", 1, -1)
	local g = UI.Tex(f, "round", "ARTWORK", 1, 0.95, 0.73, 0.35, 1) g:SetAllPoints()
	local q = UI.Tex(f, "round", "ARTWORK", 2, 0.76, 0.09, 0.07, 1) q:SetPoint("TOPLEFT", 2, -2) q:SetPoint("BOTTOMRIGHT", -2, 2)
	if number then f.count = UI.Text(f, number, "", UI.C.white) f.count:SetPoint("CENTER", 0, 0) f.count:SetTextColor(1, 0.96, 0.86, 1) UI.OnFill(f.count, true) end
	UI.OnStyle(function(s)
		r:SetShown(not s.glass)
		if s.glass then g:SetVertexColor(1, 0.27, 0.23, 1) q:SetVertexColor(1, 0.27, 0.23, 1) else g:SetVertexColor(0.95, 0.73, 0.35, 1) q:SetVertexColor(0.76, 0.09, 0.07, 1) end
	end)
	return f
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
	-- iPhone-Look: Schiebeschalter statt Kästchen
	local sw = UI.Frame(b, size * 1.62, size * 0.94) sw:SetPoint("RIGHT")
	local track, dot = {}, UI.Tex(sw, "round", "OVERLAY", 3) dot:SetSize(size * 0.80, size * 0.80)
	for i = 1, 3 do track[i] = UI.Tex(sw, "round", "ARTWORK", 2) end
	track[1]:SetPoint("TOPLEFT") track[1]:SetPoint("BOTTOMLEFT") track[1]:SetWidth(size * 0.47) track[1]:SetTexCoord(0, 0.5, 0, 1)
	track[3]:SetPoint("TOPRIGHT") track[3]:SetPoint("BOTTOMRIGHT") track[3]:SetWidth(size * 0.47) track[3]:SetTexCoord(0.5, 1, 0, 1)
	track[2]:SetPoint("TOPLEFT", track[1], "TOPRIGHT") track[2]:SetPoint("BOTTOMRIGHT", track[3], "BOTTOMLEFT") track[2]:SetTexCoord(0.49, 0.51, 0, 1)
	local on, glass = false, false
	local function slide(v)
		local off = ns.Style().light and { 0.72, 0.74, 0.80 } or { 0.27, 0.29, 0.38 }
		for _, x in ipairs(track) do x:SetVertexColor(off[1] + (0.20 - off[1]) * v, off[2] + (0.78 - off[2]) * v, off[3] + (0.35 - off[3]) * v, 1) end
		dot:SetPoint("CENTER", sw, "LEFT", size * (0.47 + 0.68 * v), 0)
	end
	UI.OnStyle(function(s) glass = s.glass or false sw:SetShown(glass) t:SetShown(not glass) k:SetShown(on and not glass) slide(on and 1 or 0) end)
	function b:Set(v)
		v = v and true or false
		if glass and v ~= on and b:IsVisible() then UI.Tween("switch" .. tostring(b), 0.22, v and 0 or 1, v and 1 or 0, slide, "out") else slide(v and 1 or 0) end
		on = v
		k:SetShown(on and not glass)
	end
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
	self.plain, self.id, self.glass = plain, s.id, s.glass or false
	local z = plain and (self.big and 24 or 13) or self.radius
	if s.glass then local h = self.parent:GetHeight() z = math.min(18, h > 0 and h / 2 or 14) end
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
		for i = 1, 9 do self[i]:SetTexture(TEX .. s.id .. "_" .. (s.glass and self.deep and "panel3" or self.file)) local p = self.uv[i] self[i]:SetTexCoord(p[1], p[2], p[3], p[4]) end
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
	if self.glass and self.panel then
		local g = ns.Style().gold
		if r == UI.C.gold then r, g, b = 0.45 + g[1] * 0.55, 0.45 + g[2] * 0.55, 0.45 + g[3] * 0.55 else r, g, b = 1, 1, 1 end
		for i = 1, 9 do self[i]:SetVertexColor(r, g, b, 1) end
		return self
	end
	if type(r) == "table" then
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
		elseif (alpha or 1) >= 0.9 then file, cut, s.panel, s.deep = "panel2", 0.36, 2, true end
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
		if ns.Style().plain or ns.Style().glass then s.id = nil s:Paint(ns.Style()) end
		UI.Self(s)
	end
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
	if b.label then b.label:SetTextColor(C_LABEL[1], C_LABEL[2], C_LABEL[3], 1) texts[b.label].kind = "label" if style ~= "glass" then UI.OnFill(b.label, true) end end
	if b.icon then UI.OnStyle(function(s)
		local r, g, q = C_SIGN[1], C_SIGN[2], C_SIGN[3]
		if s.glass then if style ~= "glass" then r, g, q = 1, 1, 1 else r, g, q = UI.GlassInk(s, 1, 1, 1) end end
		b.icon:SetVertexColor(r, g, q, b.icon:GetAlpha())
	end) end
	local function fit() -- lange Texte kleiner statt abgeschnitten
		if not b.label then return end
		local z, room = max, b:GetWidth() - (w / h < 1.5 and 12 or h * 0.8) - (icon and 24 or 0)
		b.label:SetFont(UI.DISPLAY, z, "")
		while z > 8 and b.label:GetStringWidth() > room do z = z - 0.5 b.label:SetFont(UI.DISPLAY, z, "") end
	end
	fit()
	if b.label then texts[b.label].refit = fit end
	local function press(d) if ns.Style().glass then UI.Tween("press" .. tostring(b), d == 0 and 0.25 or 0.08, face:GetScale(), d == 0 and 1 or 0.95, function(v) face:SetScale(v) end, d == 0 and "back" or "out") else face:SetPoint("CENTER", d, -d) end end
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

-- Form nur für den iPhone-Look: Symbole als runde Kacheln, Bilder als Kreis
function UI.Mask(f, t, shape)
	if not f.CreateMaskTexture then return end
	local m, on = nil, false
	UI.OnStyle(function(s)
		local want = s.glass or false
		if want == on then return end
		if not m then
			m = f:CreateMaskTexture()
			m:SetTexture(TEX .. shape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			m:SetAllPoints(t)
		end
		on = want
		if on then t:AddMaskTexture(m) else t:RemoveMaskTexture(m) end
	end)
end
-- Quadratisches Symbol mit Metallrahmen, wie im Spiel
function UI.Icon(parent, size, name)
	local f = UI.Frame(parent, size, size)
	-- der dünne Rand der einfachen Styles lässt sonst einen Spalt frei
	local under = UI.Tex(f, nil, "BORDER", 0, 0.03, 0.02, 0.02) under:SetPoint("TOPLEFT", size * 0.06, -size * 0.06) under:SetPoint("BOTTOMRIGHT", -size * 0.06, size * 0.06)
	f.t = UI.Tex(f, nil, "ARTWORK")
	UI.OnStyle(function(s)
		under:SetShown(s.plain or false)
		local q = s.glass and 0 or size * 0.08
		f.t:SetPoint("TOPLEFT", q, -q)
		f.t:SetPoint("BOTTOMRIGHT", -q, q)
	end)
	UI.Mask(f, f.t, "kachel")
	f.edge = UI.STex(f, "iconframe", "OVERLAY")
	f.edge:SetAllPoints()
	function f:Set(n) f.name = n f.t:SetVertexColor(1, 1, 1, 1) ns.SetIcon(f.t, n) end
	if name then f:Set(name) end
	return f
end

---------------------------------------------------------------- Avatar mit Klassenfarbe
local C_RIM = hex("20242f")
function UI.Avatar(parent, size)
	local f = UI.Frame(parent, size, size)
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
	UI.OnStyle(function(s) f.edge:SetTexture(TEX .. (s.glass and "Runde\\ring2" or "iconframe2")) end)
	UI.Mask(f, f.fill, "mask") UI.Mask(f, f.pic, "mask")
	f.letter = UI.Text(f, math.floor(size * 0.48), "", UI.C.white, UI.DISPLAY)
	f.letter:SetPoint("CENTER", 0, 0)
	UI.OnFill(f.letter, true)
	f.bot = { SetTexture = function() end, Show = function() end }
	-- name: voller Name, damit das Profilbild gefunden wird
	function f:Set(name, class, isBot)
		local r, g, b = UI.ClassColor(class)
		f.edge:SetVertexColor(r, g, b, 1)
		f.fill:SetVertexColor(r * 0.42, g * 0.42, b * 0.42, 1)
		f.pic:SetVertexColor(1, 1, 1, 1)
		local path, game
		if not isBot and name then path, game = ns.PicPath(ns.PicOf(name)) end
		f.pic:SetShown(isBot or path ~= nil)
		if isBot then ns.SetIcon(f.pic, "bot")
		elseif path then
			f.pic:SetTexture(path)
			if game then f.pic:SetTexCoord(0.07, 0.93, 0.07, 0.93) else f.pic:SetTexCoord(0, 1, 0, 1) end
		end
		f.letter:SetText((isBot or path) and "" or (name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
	end
	function f:Icon(name)
		f.letter:SetText("")
		f.pic:Show()
		ns.SetIcon(f.pic, name)
		f.edge:SetVertexColor(0.92, 0.72, 0.36, 1)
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
		UI.Tween("halo" .. tostring(f), 0.3, on and 0 or 0.95, on and 0.95 or 0, function(v) f.halo:SetVertexColor(1, 0.85, 0.4, v) end)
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
	UI.Hex(knob, "r", cw, h - 6)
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
			else local col = on and kink or UI.C.cream UI.OnFill(c.label, on) c.label:SetTextColor(col[1], col[2], col[3], on and 1 or 0.8) end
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
			UI.Mask(c, c.icon, "kachel")
		else
			c.label = UI.Text(c, 13, name)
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
	e:SetFont(UI.TEXT, size, "")
	e:SetAutoFocus(false)
	e:SetMaxBytes(maxBytes or 200)
	UI.OnStyle(function(st)
		local r, g, b = 1, 1, 1
		if st.glass then r, g, b = UI.GlassInk(st, 1, 1, 1) end
		e:SetTextColor(r, g, b, 1)
		e:SetFont(UI.TEXT, size, "")
	end)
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
