-- Ein Spieler: lädt die echten Logikdateien der TOC in eine eigene Umgebung
local W = ...
local Client = {}
Client.__index = Client

local function shell(cmd) local p = io.popen(cmd) local s = p:read("*a") p:close() return s end
local cache = {}
local function source(file, tag)
	local key = (tag or "") .. ":" .. file
	if not cache[key] then
		if tag then cache[key] = shell("git show " .. tag .. ":" .. file)
		else local f = assert(io.open(file, "rb"), file .. " fehlt") cache[key] = f:read("*a") f:close() end
		assert(#cache[key] > 0, file .. " ist leer")
	end
	return cache[key]
end

-- Lua 5.1 außerhalb des Spiels hat kein bit: und-Tafel für je acht Bit
local M32, AND = 4294967296, {}
for x = 0, 255 do for y = 0, 255 do local r, k, a, b = 0, 1, x, y while a > 0 and b > 0 do if a % 2 + b % 2 == 2 then r = r + k end a, b, k = math.floor(a / 2), math.floor(b / 2), k * 2 end AND[x * 256 + y] = r end end
local floor = math.floor
local function band(a, b)
	a, b = a % M32, b % M32
	local a1, b1 = a % 256, b % 256 a, b = (a - a1) / 256, (b - b1) / 256
	local a2, b2 = a % 256, b % 256 a, b = (a - a2) / 256, (b - b2) / 256
	local a3, b3 = a % 256, b % 256 a, b = (a - a3) / 256, (b - b3) / 256
	return AND[a1 * 256 + b1] + AND[a2 * 256 + b2] * 256 + AND[a3 * 256 + b3] * 65536 + AND[a * 256 + b] * 16777216
end

local STD = { "assert", "error", "getmetatable", "ipairs", "next", "pairs", "pcall", "rawequal", "rawget", "rawset", "select", "setmetatable",
	"tonumber", "tostring", "type", "unpack", "xpcall", "string", "table", "math", "print" }

-- Fenster ohne Bild: merkt sich Skripte, Ereignisse, Text, Größe und wer sichtbar ist. Alles andere tut nichts.
local NUM = { GetWidth = 100, GetHeight = 100, GetStringWidth = 40, GetStringHeight = 12, GetEffectiveScale = 1, GetFrameLevel = 1, GetAlpha = 1, GetLeft = 0, GetRight = 100, GetTop = 100, GetBottom = 0 }
local NEW = { CreateTexture = "tex", CreateFontString = "font", CreateMaskTexture = "mask", CreateAnimationGroup = "anim", CreateAnimation = "anim", CreateLine = "tex" }
local FX = { TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 } }
local rect
local function frame(c, parent, kind)
	local f = { _kind = kind, _points = {}, _level = parent and (parent._level or 0) + 1 or 0, _n = #c.frames, scripts = {}, events = {}, shown = true, kids = {}, parent = parent, enabled = true, text = "" }
	local function run(o, k, ...) if o.scripts[k] then o.scripts[k](o, ...) end end
	local function tell(o, k) run(o, k) for _, x in ipairs(o.kids) do if x.shown then tell(x, k) end end end
	function f:SetScript(k, fn) self.scripts[k] = fn end
	function f:GetScript(k) return self.scripts[k] end
	function f:HookScript(k, fn) local old = self.scripts[k] self.scripts[k] = old and function(...) old(...) fn(...) end or fn end
	function f:RegisterEvent(e) self.events[e] = true end
	function f:UnregisterEvent(e) self.events[e] = nil end
	function f:IsShown() return self.shown end
	function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function f:Show() if self.shown then return end self.shown = true if self:IsVisible() then tell(self, "OnShow") end end
	function f:Hide() if not self.shown then return end local v = self:IsVisible() self.shown = false if v then tell(self, "OnHide") end end
	function f:SetShown(on) if on then self:Show() else self:Hide() end end
	function f:SetSize(w, h) self.w, self.h = w, h end
	function f:SetWidth(w) self.w = w end
	function f:SetHeight(h) self.h = h end
	function f:GetWidth() if self.w and self.w > 0 then return self.w end local r = c.o.layout and rect(self) return r and r[3] - r[1] or 100 end
	function f:GetHeight() if self.h and self.h > 0 then return self.h end local r = c.o.layout and rect(self) return r and r[4] - r[2] or 100 end
	function f:SetPoint(p, ...)
		self.point = { p, ... }
		local a = { ... }
		local rel, rp, x, y = self.parent, p, 0, 0
		if type(a[1]) == "table" then rel = table.remove(a, 1) end
		if type(a[1]) == "string" then rp = table.remove(a, 1) end
		if a[1] then x, y = a[1], a[2] or 0 end
		self._points[p] = { rel, rp, x, y }
	end
	function f:ClearAllPoints() self._points = {} end
	function f:SetAllPoints(o) o = type(o) == "table" and o or self.parent self._points = { TOPLEFT = { o, "TOPLEFT", 0, 0 }, BOTTOMRIGHT = { o, "BOTTOMRIGHT", 0, 0 } } end
	-- Aussehen, wird für Bilder und für den Vergleich der Styles gemerkt
	function f:SetTexture(t) self._tex, self._fill = t, nil end
	function f:SetColorTexture(r, g, b, a) self._tex, self._fill = nil, { r, g, b, a or 1 } end
	function f:SetVertexColor(r, g, b, a) self._vc = { r, g, b } self._alpha = a or 1 end
	function f:GetVertexColor() local v = self._vc or { 1, 1, 1 } return v[1], v[2], v[3], self._alpha or 1 end
	function f:SetAlpha(a) self._alpha = a end
	function f:GetAlpha() return self._alpha or 1 end
	function f:SetTexCoord(...) self._uv = { ... } end
	function f:SetFont(p, z) self._font, self._fontsize = p, z return true end
	function f:GetFont() return self._font, self._fontsize, "" end
	function f:SetTextColor(r, g, b, a) self._tc = { r, g, b, a or 1 } end
	function f:GetTextColor() local t = self._tc or { 1, 1, 1, 1 } return t[1], t[2], t[3], t[4] end
	function f:SetShadowColor(r, g, b, a) self._shadow = { r, g, b, a or 1 } end
	function f:SetBlendMode(m) self._blend = m end
	function f:SetDrawLayer(l, n) self._layer, self._sub = l, n or 0 end
	function f:SetRotation(r) self._rot = r end
	function f:SetJustifyH(j) self._justify = j end
	function f:SetHitRectInsets(_, r) self.inset = r end
	function f:SetWordWrap(w) self._wrap = w end
	function f:SetClipsChildren(v) self._clips = v end
	function f:SetFrameStrata(v) self._strata = v end
	function f:AddMaskTexture(m) self._masks = self._masks or {} self._masks[m] = true end
	function f:RemoveMaskTexture(m) if self._masks then self._masks[m] = nil end end
	function f:GetFrameLevel() return self._level end
	function f:SetFrameLevel(n)
		local d = n - self._level
		local function move(o) o._level = o._level + d for _, k in ipairs(o.kids) do if not k._kind then move(k) end end end
		move(self)
	end
	function f:GetStringWidth()
		local m = c.o.metrics and c.o.metrics[self._font and self._font:match("([^\\]+)$")]
		if not m then return 40 end
		local best = 0
		for line in (self.text .. "\n"):gmatch("(.-)\n") do
			local w = 0
			for ch in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do w = w + (m[ch] or 0.5) end
			best = math.max(best, w)
		end
		return best * (self._fontsize or 12)
	end
	function f:GetStringHeight()
		local z, n = self._fontsize or 10, 0
		for _ in (self.text .. "\n"):gmatch("(.-)\n") do n = n + 1 end
		if self._wrap ~= false and self.w and self.w > 0 then n = math.max(n, math.ceil(self:GetStringWidth() / self.w)) end
		return z * 1.2 * n
	end
	function f:SetText(t) self.text = tostring(t or "") end
	function f:GetText() return self.text end
	function f:Enable() self.enabled = true end
	function f:Disable() self.enabled = false end
	function f:IsEnabled() return self.enabled end
	function f:SetScale(v) self.scale = v end
	function f:GetScale() return self.scale or 1 end
	function f:GetCenter() return 0, 0 end
	function f:GetParent() return self.parent end
	function f:SetParent(p)
		if self.parent and self.parent.kids then for i, k in ipairs(self.parent.kids) do if k == self then table.remove(self.parent.kids, i) break end end end
		self.parent = p
		if p and p.kids then p.kids[#p.kids + 1] = self end
	end
	function f:Fire(k, ...) run(self, k, ...) end -- nur für Tests: tun, als wäre es geschehen
	c.frames[#c.frames + 1] = f
	if parent and parent.kids then parent.kids[#parent.kids + 1] = f end
	return setmetatable(f, { __index = function(_, k)
		if NEW[k] then return function(o, _, layer, _, sub) local x = frame(c, o, NEW[k]) x._layer, x._sub = layer or "ARTWORK", sub or 0 return x end end
		if type(k) == "string" and k:find("^%u") then return function() return NUM[k] end end
	end })
end

-- Lage in Punkten vom Mittelpunkt des Bildschirms: links, unten, rechts, oben
local function scaleOf(f) local s = 1 while f do s = s * (f.scale or 1) f = f.parent end return s end
rect = function(f, deep)
	deep = deep or 0
	if not f.parent then return { -960, -540, 960, 540 } end
	if deep > 60 then return end
	local s = scaleOf(f)
	local w = (f.w and f.w > 0 and f.w or f._kind == "font" and f:GetStringWidth()) or nil
	local h = (f.h and f.h > 0 and f.h or f._kind == "font" and f:GetStringHeight()) or nil
	local xs, ys = {}, {}
	for p, a in pairs(f._points) do
		local r = rect(a[1] or f.parent, deep + 1)
		if not r then return end
		local q, me = FX[a[2]], FX[p]
		xs[me[1]] = r[1] + (r[3] - r[1]) * q[1] + a[3] * s
		ys[me[2]] = r[2] + (r[4] - r[2]) * q[2] + a[4] * s
	end
	local function span(t, size)
		if t[0] and t[1] then return t[0], t[1] end
		if not size then return end
		size = size * s
		if t[0] then return t[0], t[0] + size end
		if t[1] then return t[1] - size, t[1] end
		if t[0.5] then return t[0.5] - size / 2, t[0.5] + size / 2 end
	end
	local x0, x1 = span(xs, w)
	local y0, y1 = span(ys, h)
	if x0 and y0 then return { x0, y0, x1, y1 } end
end
Client.rect, Client.scaleOf = rect, scaleOf

function Client:Load()
	local w, o, live = self.world, self.o, { name = self.name }
	self.live, self.frames, self.said = live, {}, {}
	local env = { SlashCmdList = {}, ERR_CHAT_PLAYER_NOT_FOUND_S = "Kein Spieler mit dem Namen '%s' ist online.",
		ERR_TRADE_COMPLETE = "Handel abgeschlossen.", RANDOM_ROLL_RESULT = "%s würfelt. Ergebnis: %d (%d-%d)", WOW_PROJECT_ID = 18, StammtischDB = self.saved }
	for _, k in ipairs(STD) do env[k] = _G[k] end
	env._G = env
	-- wie bit im Client
	env.bit = { band = band, bxor = function(a, b) return a % M32 + b % M32 - 2 * band(a, b) end,
		rshift = function(a, n) return floor(a % 4294967296 / 2 ^ n) end, lshift = function(a, n) return a * 2 ^ n % 4294967296 end }
	env.date, env.time = os.date, function() return w.base + math.floor(w.now) end
	env.GetTime, env.GetServerTime = function() return w.now end, env.time
	env.geterrorhandler = function() return function(e) error("Fehler im Signal: " .. tostring(e), 0) end end
	env.UIParent = frame(self)
	env.Minimap = frame(self, env.UIParent)
	env.CreateFrame = function(_, name, parent) local f = frame(self, parent) if name then env[name] = f end return f end
	-- Maus: Ort in Punkten von der Bildschirmmitte, denn alle Fenster liegen hier in der Mitte
	self.mx, self.my, self.down = 0, 0, false
	env.GetCursorPosition = function() return self.mx, self.my end
	env.IsMouseButtonDown = function() return self.down end
	env.GetGameTime = function() return 20, 15 end
	env.GetPhysicalScreenSize = function() return 1920, 1080 end
	env.GetScreenWidth, env.GetScreenHeight = function() return 1920 end, function() return 1080 end
	env.C_Timer = { After = function(d, fn) w:After(live, d, fn) end, NewTimer = function(d, fn) return w:After(live, d, fn) end, NewTicker = function(d, fn) return w:After(live, d, fn, d) end }
	local function send(prefix, text, chan, to) return w:Send(self, prefix, text, chan, to) end
	env.C_ChatInfo = { SendAddonMessage = send, SendAddonMessageLogged = send, RegisterAddonMessagePrefix = function() end,
		InChatMessagingLockdown = function() return w.lock or false end, SendChatMessage = function(...) self.said[#self.said + 1] = { ... } end }
	env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, s) self.said[#self.said + 1] = s end }
	env.GetBuildInfo = function() return "1.60.1", "1", "x", 16001 end
	env.UnitName = function(u) if u == "player" then return self.first, self.last end
		local i = u:match("^party(%d)$") if i then return (self.group or {})[tonumber(i)] end
		local k = tonumber(u:match("^raid(%d+)$") or nil)
		if k then if not env.IsInRaid() then return end if k == 1 then return self.first, self.last end return self.group[k - 1] end return self.npc and self.npc[1], self.npc and self.npc[2] end
	env.UnitClass = function() return "Krieger", "WARRIOR" end
	env.UnitGUID = function() return "Player-" .. self.name end
	env.UnitLevel = function() return 60 end
	env.UnitFactionGroup = function() return "Horde" end
	env.InCombatLockdown = function() return w.lock or false end
	env.IsInGuild = function() return self.guild ~= nil end
	env.GetGuildInfo = function() return self.guild end
	local function mates()
		local l = {}
		for n, c in pairs(w.clients) do if c.guild and c.guild == self.guild then l[#l + 1] = n end end
		table.sort(l)
		return l
	end
	env.GetNumGuildMembers = function() return self.guild and #mates() or 0 end
	env.GetGuildRosterInfo = function(i) local n = mates()[i] if n then return n, "", 1, 60, "", "", "", "", not w.drop[n], 0, "WARRIOR", 0, 0, false, false, 0, "Player-" .. n end end
	env.GetMoney = function() return self.money end
	env.GetPlayerTradeMoney = function() return self.give or 0 end
	env.GetTargetTradeMoney = function() return self.get or 0 end
	env.PlaySound, env.PlaySoundFile = function() end, function() end
	-- ab sechs Leuten ist es ein Schlachtzug. kind 2: Instanzgruppe, gibt es hier nicht
	env.IsInGroup, env.IsInRaid = function(kind) return kind ~= 2 and self.group ~= nil end, function() return self.group ~= nil and #self.group > 4 end
	env.UnitInParty = function(n) for _, g in ipairs(self.group or {}) do if g == n then return true end end return false end
	env.UnitIsConnected = function(u) local n = env.UnitName(u) or u return w.clients[n] ~= nil and not w.drop[n] end
	env.C_PartyInfo = env.C_PartyInfo or {}
	env.C_PartyInfo.LeaveParty = function(kind) if kind ~= 2 then self.group = nil end end
	env.UninviteUnit = function(n) for i, g in ipairs(self.group or {}) do if g == n then table.remove(self.group, i) return end end end
	env.hooksecurefunc = function(t, k, fn)
		if type(t) ~= "table" then t, k, fn = env, t, k end
		local old = t[k]
		t[k] = function(...) old(...) fn(...) end
	end
	env.RandomRoll = function(lo, hi) w:Roll(self, lo, hi) end
	env.strsplit = function(sep, s) local t = {} for part in (s .. sep):gmatch("(.-)%" .. sep) do t[#t + 1] = part end return unpack(t) end
	self.env = env

	local ns = {}
	self.ns = ns
	for line in source("Stammtisch.toc", o.tag):gmatch("[^\r\n]+") do
		if not line:find("^%s*#") and line:find("%.lua%s*$") and (o.ui or not line:find("^UI_")) then
			local file = line:match("^%s*(.-)%s*$")
			setfenv(assert(loadstring(source(file, o.tag), "@" .. (o.tag and o.tag .. "/" or "") .. file)), env)("Stammtisch", ns)
			if file == "Core.lua" and not o.tag then ns.VERSION = o.version or "1.6.0" end
		end
	end
	if not o.ui then ns.CreateUI = function() end end
	self.sounds = {}
	ns.Sound = function(n) self.sounds[#self.sounds + 1] = n end
	self.notices = {}
	ns.On("NOTICE", function(t) self.notices[#self.notices + 1] = t end)
	self:Event("ADDON_LOADED", "Stammtisch")
	self:Event("PLAYER_LOGIN")
	for _, c in pairs(w.clients) do c:Event("GUILD_ROSTER_UPDATE") end
end
function Client:Event(ev, ...)
	for i = 1, #self.frames do local f = self.frames[i] if f.events[ev] and f.scripts.OnEvent then f.scripts.OnEvent(f, ev, ...) end end
end
function Client:Update(dt)
	for i = 1, #self.frames do local f = self.frames[i] if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f, dt) end end
end
-- wie /reload: Speicher weg, gespeicherte Daten bleiben
function Client:Reload()
	self.live.dead = true
	self.saved = self.env.StammtischDB
	self:Load()
end

function Client.New(w, name, o)
	local first, last = name:match("^(%S+)%s*(.*)$")
	local c = setmetatable({ world = w, name = name, first = first, last = last ~= "" and last or nil, o = o, guild = o.guild ~= false and (o.guild or "Tafelrunde") or nil, money = o.money or 1e7, saved = o.sv }, Client)
	w.clients[name] = c
	c:Load()
	return c
end

return Client
