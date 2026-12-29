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

local STD = { "assert", "error", "getmetatable", "ipairs", "next", "pairs", "pcall", "rawequal", "rawget", "rawset", "select", "setmetatable",
	"tonumber", "tostring", "type", "unpack", "xpcall", "string", "table", "math", "print" }

-- Fenster ohne Bild: merkt sich Skripte, Ereignisse, Text, Größe und wer sichtbar ist. Alles andere tut nichts.
local NUM = { GetWidth = 100, GetHeight = 100, GetStringWidth = 40, GetStringHeight = 12, GetEffectiveScale = 1, GetFrameLevel = 1, GetAlpha = 1, GetLeft = 0, GetRight = 100, GetTop = 100, GetBottom = 0 }
local NEW = { CreateTexture = true, CreateFontString = true, CreateMaskTexture = true, CreateAnimationGroup = true, CreateAnimation = true, CreateLine = true }
local function frame(c, parent)
	local f = { scripts = {}, events = {}, shown = true, kids = {}, parent = parent, enabled = true, text = "" }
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
	function f:GetWidth() return self.w and self.w > 0 and self.w or 100 end
	function f:GetHeight() return self.h or 100 end
	function f:SetPoint(...) self.point = { ... } end
	function f:SetText(t) self.text = tostring(t or "") end
	function f:GetText() return self.text end
	function f:Enable() self.enabled = true end
	function f:Disable() self.enabled = false end
	function f:IsEnabled() return self.enabled end
	function f:SetScale(v) self.scale = v end
	function f:GetScale() return self.scale or 1 end
	function f:GetCenter() return 0, 0 end
	function f:GetParent() return self.parent end
	function f:SetParent(p) self.parent = p end
	function f:Fire(k, ...) run(self, k, ...) end -- nur für Tests: tun, als wäre es geschehen
	c.frames[#c.frames + 1] = f
	if parent and parent.kids then parent.kids[#parent.kids + 1] = f end
	return setmetatable(f, { __index = function(_, k)
		if NEW[k] then return function(o) return frame(c, o) end end
		if type(k) == "string" and k:find("^%u") then return function() return NUM[k] end end
	end })
end

function Client:Load()
	local w, o, live = self.world, self.o, {}
	self.live, self.frames, self.said = live, {}, {}
	local env = { SlashCmdList = {}, ERR_CHAT_PLAYER_NOT_FOUND_S = "Kein Spieler mit dem Namen '%s' ist online.",
		ERR_TRADE_COMPLETE = "Handel abgeschlossen.", WOW_PROJECT_ID = 18, StammtischDB = self.saved }
	for _, k in ipairs(STD) do env[k] = _G[k] end
	env._G = env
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
	env.UnitName = function(u) if u == "player" then return self.first, self.last end return self.npc and self.npc[1], self.npc and self.npc[2] end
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
	env.IsInGroup, env.IsInRaid = function() return false end, function() return false end
	env.strsplit = function(sep, s) local t = {} for part in (s .. sep):gmatch("(.-)%" .. sep) do t[#t + 1] = part end return unpack(t) end
	self.env = env

	local ns = {}
	self.ns = ns
	for line in source("Stammtisch.toc", o.tag):gmatch("[^\r\n]+") do
		if not line:find("^%s*#") and line:find("%.lua%s*$") and (o.ui or not line:find("^UI_")) then
			local file = line:match("^%s*(.-)%s*$")
			setfenv(assert(loadstring(source(file, o.tag), "@" .. (o.tag and o.tag .. "/" or "") .. file)), env)("Stammtisch", ns)
			if file == "Core.lua" and not o.tag then ns.VERSION = o.version or "1.1.0" end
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
