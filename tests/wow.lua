-- Falsche Welt: Uhr, Zeitgeber und Nachrichtenbus für mehrere Clients
local W = {}
W.__index = W
local TICK, LAG = 0.05, 0.1

function W.New() return setmetatable({ now = 1000, base = 1798500000, timers = {}, clients = {}, mail = {}, sent = {}, rolls = {}, marks = {}, drop = {}, n = 0 }, W) end

-- Zeitgeber gehören zu einer Sitzung. Nach dem Neuladen laufen die alten nicht mehr.
function W:After(live, d, fn, every)
	local t = { at = self.now + math.max(0, d), fn = fn, live = live, every = every, n = self.n }
	self.n = self.n + 1
	self.timers[#self.timers + 1] = t
	function t:Cancel() self.dead = true end
	function t:IsCancelled() return self.dead or false end
	return t
end

function W:Send(from, prefix, text, chan, to)
	assert(#text <= 255, "Nachricht zu lang (" .. #text .. "): " .. text)
	if self.lock then return 11 end
	if self.limit then -- der Server lässt kurz zehn durch, dann eine je Sekunde
		local k = from.name .. prefix
		self.bucket = self.bucket or {}
		local b = self.bucket[k] or { n = 10, t = self.now } self.bucket[k] = b
		b.n, b.t = math.min(10, b.n + self.now - b.t), self.now
		if b.n < 1 then self.choked = (self.choked or 0) + 1 return 3 end
		b.n = b.n - 1
	end
	self.sent[#self.sent + 1] = { t = self.now, from = from.name, to = to, chan = chan, prefix = prefix, text = text }
	if chan == "WHISPER" then
		local c = self.clients[to]
		if not c or self.drop[to] then
			self.mail[#self.mail + 1] = { at = self.now + LAG, to = from.name, ev = { "CHAT_MSG_SYSTEM", ("Kein Spieler mit dem Namen '%s' ist online."):format(to) } }
			return 0
		end
		self.mail[#self.mail + 1] = { at = self.now + LAG, to = to, ev = { "CHAT_MSG_ADDON", prefix, text, chan, from.name } }
	elseif chan == "PARTY" or chan == "RAID" then
		assert((chan == "RAID") == from.env.IsInRaid(), "falscher Gruppenkanal")
		if not from.group then return 5 end
		for name in pairs(self.clients) do
			local with = name == from.name
			for _, n in ipairs(from.group) do with = with or n == name end
			if with and not self.drop[name] then self.mail[#self.mail + 1] = { at = self.now + LAG, to = name, ev = { "CHAT_MSG_ADDON", prefix, text, chan, from.name } } end
		end
	else
		for name, c in pairs(self.clients) do
			if c.guild and c.guild == from.guild then self.mail[#self.mail + 1] = { at = self.now + LAG, to = name, ev = { "CHAT_MSG_ADDON", prefix, text, chan, from.name } } end
		end
	end
	return 0
end

-- /roll: der Server würfelt, wer nah genug ist, sieht es. far: nur der Werfer selbst, mute: niemand
function W:Roll(from, lo, hi)
	local r = { who = from.name, v = math.random(lo, hi), lo = lo, hi = hi }
	local l = (hi == 1 or hi > 1000) and self.marks or self.rolls -- 1-1 und über 1000 sind Zeichen, keine Würfe
	l[#l + 1] = r
	for name in pairs(self.clients) do
		if not self.mute and (name == from.name or not self.far) then
			self.mail[#self.mail + 1] = { at = self.now + LAG, to = name, ev = { "CHAT_MSG_SYSTEM", ("%s würfelt. Ergebnis: %d (%d-%d)"):format(from.name, r.v, lo, hi) } }
		end
	end
end

function W:Step()
	self.now = self.now + TICK
	local mail = self.mail
	self.mail = {}
	for _, m in ipairs(mail) do
		if m.at > self.now + 1e-6 then self.mail[#self.mail + 1] = m
		elseif self.clients[m.to] and not self.drop[m.to] then self.clients[m.to]:Event(unpack(m.ev)) end
	end
	local due, rest = {}, {}
	for _, t in ipairs(self.timers) do
		if t.dead or t.live.dead then -- weg damit
		elseif t.at <= self.now + 1e-6 then due[#due + 1] = t
		else rest[#rest + 1] = t end
	end
	self.timers = rest
	table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.n < b.n end)
	for _, t in ipairs(due) do
		if not t.dead and not t.live.dead then
			if t.every then t.at = t.at + t.every self.timers[#self.timers + 1] = t end
			t.fn(t)
		end
	end
	for _, c in pairs(self.clients) do c:Update(TICK) end
end
function W:Run(s) for _ = 1, math.floor(s / TICK + 0.5) do self:Step() end end

return W
