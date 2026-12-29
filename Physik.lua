-- Stammtisch – Physik: Würfel in der Hand und im Flug. Rechnet nur, zeichnet nichts.
-- Längen in Würfelkanten, Tischmitte ist 0/0, z ist die Höhe der Würfelmitte (liegend 0,5).
-- Welche Augen fallen, steht vorher fest. Hier entsteht nur der Weg dorthin.
local _, ns = ...

-- Weg des Würfels aus der Physik-Berechnung, 30 Bilder je Sekunde: x, y, Höhe in Kanten
ns.DICEPATH = { { -1.419, 0.125, 3.000 }, { -1.443, 0.100, 2.867 }, { -1.466, 0.075, 2.714 }, { -1.489, 0.050, 2.524 }, { -1.513, 0.026, 2.296 }, { -1.536, 0.001, 2.030 }, { -1.559, -0.024, 1.727 }, { -1.582, -0.049, 1.386 }, { -1.606, -0.074, 1.008 }, { -1.614, -0.112, 0.643 }, { -1.538, -0.126, 0.849 }, { -1.463, -0.137, 1.028 }, { -1.387, -0.148, 1.170 }, { -1.312, -0.160, 1.273 }, { -1.236, -0.171, 1.338 }, { -1.161, -0.182, 1.366 }, { -1.085, -0.194, 1.356 }, { -1.010, -0.205, 1.308 }, { -0.935, -0.216, 1.223 }, { -0.859, -0.228, 1.099 }, { -0.784, -0.239, 0.938 }, { -0.709, -0.250, 0.740 }, { -0.662, -0.234, 0.681 }, { -0.606, -0.207, 0.638 }, { -0.538, -0.183, 0.603 }, { -0.459, -0.168, 0.614 }, { -0.380, -0.153, 0.587 }, { -0.301, -0.141, 0.538 }, { -0.222, -0.123, 0.519 }, { -0.153, -0.089, 0.518 }, { -0.098, -0.061, 0.516 }, { -0.055, -0.043, 0.516 }, { -0.022, -0.028, 0.503 }, { -0.007, -0.011, 0.505 }, { -0.000, -0.001, 0.500 }, { 0.000, 0.000, 0.500 } }
ns.DICEHITS = { 9, 21 } -- Bilder, in denen er aufschlägt

local Phys = { G = 49, HAND = 2.2, MINV = 2.5, MAXV = 9, GAIN = 0.35 }
ns.Phys = Phys
ns.TOSS_MAX = 3.4 -- länger dauert kein Wurf
local H = 1 / 120 -- fester Rechenschritt
local FLOOR, WALL, RUB = 0.55, 0.6, 0.72 -- Rückprall am Boden, an Wand und Würfel, Bremsen je Aufschlag
local CALM, LONG = 4, 2.0 -- langsamer als das oder länger unterwegs: beim nächsten Aufschlag ausrollen
local FROM, LAST = 9, 35 -- in den fertigen Bildern: erster Aufschlag und liegen
local REACH = 1.6 -- so weit hängt ein Würfel höchstens hinter der Maus
local GAP = 1.25 -- Abstand der Liegeplätze

local function len(x, y) return math.sqrt(x * x + y * y) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

---------------------------------------------------------------- Wurfrichtung als kurzer Text für den Gegner
local function tame(x, y)
	local v = len(x, y)
	if v > Phys.MAXV then x, y = x / v * Phys.MAXV, y / v * Phys.MAXV end
	return x, y
end
function Phys.Aim(x, y)
	x, y = tame(x, y)
	return string.format("%d.%d", math.floor(x * 10 + 0.5), math.floor(y * 10 + 0.5))
end
function Phys.ParseAim(s)
	if type(s) ~= "string" or #s > 11 then return end
	local x, y = s:match("^(%-?%d+)%.(%-?%d+)$")
	if not x then return end
	return tame(tonumber(x) / 10, tonumber(y) / 10)
end

---------------------------------------------------------------- Tisch
local P = {}
P.__index = P
-- w, h: Breite und Tiefe, top: weiter hinten landet nichts
function Phys.New(o)
	return setmetatable({ x = o.w / 2 - 0.5, lo = 0.5 - o.h / 2, hi = math.min(o.h / 2, o.top or o.h / 2) - 0.5, list = {}, acc = 0,
		wide = o.w / 2 - (o.edge or 0.5), low = o.low and o.low + 0.5 or 0.5 - o.h / 2 }, P) -- wide, low: hier dürfen sie liegen bleiben
end
function P:Add(b)
	for _, o in ipairs(self.list) do if o == b then return end end
	self.list[#self.list + 1] = b
end
function P:Clear() self.list, self.acc = {}, 0 end

-- Würfel hängen wie an kurzen Gummibändern an der Maus. Ergebnis: Zahl der hörbaren Stöße
function P:Hold(list, mx, my, dt)
	mx, my = clamp(mx, -self.x, self.x), clamp(my, self.lo, self.hi)
	local hits, steps = 0, math.max(1, math.floor(dt / H + 0.5))
	local s = dt / steps
	for _ = 1, steps do
		for i, b in ipairs(list) do
			b.state, b.frame = "hand", nil
			local fx, fy = (mx - b.x) * 260 - b.vx * 16, (my - b.y) * 260 - b.vy * 16
			b.vx, b.vy = b.vx + fx * s, b.vy + fy * s
			b.vz = b.vz + ((Phys.HAND - b.z) * 200 - b.vz * 14) * s
			b.x, b.y, b.z = b.x + b.vx * s, b.y + b.vy * s, math.max(0.5, b.z + b.vz * s)
			for k = 1, i - 1 do
				local o = list[k]
				local dx, dy = b.x - o.x, b.y - o.y
				local d = len(dx, dy)
				if d < 0.001 then dx, dy, d = 0.001 * i, 0.001, 0.001 * len(i, 1) end
				if d < 1 then
					dx, dy = dx / d, dy / d
					local push = (1 - d) / 2
					b.x, b.y, o.x, o.y = b.x + dx * push, b.y + dy * push, o.x - dx * push, o.y - dy * push
					local v = (b.vx - o.vx) * dx + (b.vy - o.vy) * dy
					if v < 0 then
						b.vx, b.vy, o.vx, o.vy = b.vx - v * 0.8 * dx, b.vy - v * 0.8 * dy, o.vx + v * 0.8 * dx, o.vy + v * 0.8 * dy
						if v < -3 then hits = hits + 1 b.vz, o.vz = b.vz + 2, o.vz - 1 end
					end
				end
			end
		end
	end
	for _, b in ipairs(list) do
		local dx, dy = b.x - mx, b.y - my
		local d = len(dx, dy)
		if d > REACH then b.x, b.y = mx + dx / d * REACH, my + dy / d * REACH end
		b.x, b.y = clamp(b.x, -self.x, self.x), clamp(b.y, self.lo, self.hi)
	end
	return hits
end

function P:Toss(list, vx, vy)
	vx, vy = tame(vx, vy)
	local v = len(vx, vy)
	if v < 0.5 then
		local a = math.random() * 6.283
		vx, vy, v = math.cos(a), math.sin(a), 1
	end
	if v < Phys.MINV then vx, vy = vx / v * Phys.MINV, vy / v * Phys.MINV end
	for _, b in ipairs(list) do
		local k, a = 0.85 + math.random() * 0.3, (math.random() - 0.5) * 0.5
		local c, s = math.cos(a) * k, math.sin(a) * k
		b.vx, b.vy, b.vz = vx * c - vy * s, vx * s + vy * c, math.random() * 3
		b.state, b.frame, b.t, b.hits = "fly", nil, 0, 0
		b.x, b.y = clamp(b.x, -self.x, self.x), clamp(b.y, self.lo, self.hi)
		self:Add(b)
	end
end

local TURN = { 0 }
for i = 1, 9 do TURN[#TURN + 1] = i * 0.349 TURN[#TURN + 1] = -i * 0.349 end
local FAR = { { 1.6, 1.3, 1.9, 1.0, 2.2, 0.8 }, { 2.6, 3.0, 3.4, 3.9 } } -- die weiten nur, wenn es eng ist
-- Liegeplatz suchen, möglichst in Flugrichtung, und ab hier die fertigen Bilder benutzen
function P:Land(b)
	local a = math.atan2(b.vy, b.vx)
	local best, room = { b.x, b.y }, -1
	for _, far in ipairs(FAR) do
		for _, turn in ipairs(TURN) do
			for _, d in ipairs(far) do
				local x, y = b.x + math.cos(a + turn) * d, b.y + math.sin(a + turn) * d
				if room < GAP and math.abs(x) <= self.wide and y >= self.low and y <= self.hi then
					local near = 99
					for _, o in ipairs(self.list) do
						if o ~= b and (o.state == "film" or o.state == "rest" or o.state == "spot") then near = math.min(near, len(x - (o.tx or o.x), y - (o.ty or o.y))) end
					end
					if near > room then best, room = { x, y }, near end
				end
			end
		end
	end
	b.sx, b.sy, b.tx, b.ty = b.x, b.y, best[1], best[2]
	b.side = b.tx < b.x and -1 or 1
	b.state, b.frame, b.z = "film", FROM, 0.5
end

function P:Move(b, out)
	if b.state == "film" then
		b.frame = b.frame + H * 30
		if b.frame >= LAST then
			b.frame, b.state, b.x, b.y, b.z, b.vx, b.vy, b.vz = LAST, "rest", b.tx, b.ty, 0.5, 0, 0, 0
			return
		end
		local n = math.floor(b.frame)
		local p, q, f = ns.DICEPATH[n + 1], ns.DICEPATH[n + 2], b.frame - n
		local e = 1 + (p[1] + (q[1] - p[1]) * f) / 1.614
		b.x, b.y, b.z = b.sx + (b.tx - b.sx) * e, b.sy + (b.ty - b.sy) * e, p[3] + (q[3] - p[3]) * f
		-- der zweite Aufschlag im Film
		if b.hits < 100 and n >= 21 then b.hits = 100 out[#out + 1] = { kind = "floor", b = b, first = false } end
		return
	end
	if b.state ~= "fly" then return end
	b.t = b.t + H
	b.vz = b.vz - Phys.G * H
	b.x, b.y, b.z = b.x + b.vx * H, b.y + b.vy * H, b.z + b.vz * H
	local wall
	if math.abs(b.x) > self.x then b.x = clamp(b.x, -self.x, self.x) b.vx = -b.vx * WALL wall = true end
	if b.y < self.lo or b.y > self.hi then b.y = clamp(b.y, self.lo, self.hi) b.vy = -b.vy * WALL wall = true end
	if wall then out[#out + 1] = { kind = "wall", b = b } end
	if b.z <= 0.5 and b.vz < 0 then
		b.hits = b.hits + 1
		out[#out + 1] = { kind = "floor", b = b, first = b.hits == 1 }
		b.z, b.vz, b.vx, b.vy = 0.5, -b.vz * FLOOR, b.vx * RUB, b.vy * RUB
		if len(b.vx, b.vy) < CALM or b.t > LONG then self:Land(b) end
	end
end
-- "spot" ist nur ein freizuhaltender Platz, daran stößt niemand an
function P:Bump(b, o, out)
	if b.state == "spot" or o.state == "spot" then return end
	if b.state ~= "fly" then b, o = o, b end
	if b.state ~= "fly" then return end
	local dx, dy = b.x - o.x, b.y - o.y
	local d = len(dx, dy)
	if d >= 1.05 or math.abs(b.z - o.z) >= 0.9 then return end
	if d < 0.001 then dx, dy, d = 1, 0, 1 end
	dx, dy = dx / d, dy / d
	local both = o.state == "fly"
	local push = math.min(1.05 - d, 0.04) -- sanft auseinander, sonst springt das Bild
	b.x, b.y = b.x + dx * push / (both and 2 or 1), b.y + dy * push / (both and 2 or 1)
	if both then o.x, o.y = o.x - dx * push / 2, o.y - dy * push / 2 end
	local v = both and (b.vx - o.vx) * dx + (b.vy - o.vy) * dy or b.vx * dx + b.vy * dy
	if v >= 0 then return end
	local j = -v * (1 + WALL) / (both and 2 or 1)
	b.vx, b.vy = b.vx + dx * j, b.vy + dy * j
	if both then o.vx, o.vy = o.vx - dx * j, o.vy - dy * j end
	if v < -1 then out[#out + 1] = { kind = "dice", b = b } end
end
function P:Step(dt)
	local out = {}
	self.acc = self.acc + dt
	while self.acc >= H - 1e-9 do
		self.acc = self.acc - H
		for _, b in ipairs(self.list) do self:Move(b, out) end
		for i, b in ipairs(self.list) do for k = 1, i - 1 do self:Bump(b, self.list[k], out) end end
	end
	return out
end

---------------------------------------------------------------- Griff: Klick, Halten, Loslassen
-- can() darf ich?, lift() in die Hand, toss(richtung) werfen (nil: kurzer Klick), drop() abgebrochen.
-- Orte in Bildschirmpunkten, ux und uy: Punkte je Würfelkante.
local PRESS, SLIP, TAIL = 0.15, 6, 0.1
local Grip = {}
Grip.__index = Grip
function Phys.Grip(o) return setmetatable({ o = o, held = false }, Grip) end
function Grip:Down(x, y, t)
	if self.held or not self.o.can() then return end
	self.at, self.way = { x, y, t }, { { x, y, t } }
end
-- sofort in die Hand, zum Beispiel über einen Knopf
function Grip:Take(x, y, t)
	self.at, self.way, self.held = { x, y, t }, { { x, y, t } }, true
	self.o.lift()
end
function Grip:Move(x, y, t)
	if not self.at then return end
	local way = self.way
	way[#way + 1] = { x, y, t }
	while way[2] and t - way[2][3] >= TAIL do table.remove(way, 1) end
	if not self.held and (t - self.at[3] >= PRESS or len(x - self.at[1], y - self.at[2]) > SLIP) then
		self.held = true
		self.o.lift()
	end
end
-- Richtung aus dem letzten Stück Mausweg
function Grip:Aim(t)
	if not self.held then return end
	local way = self.way
	local a, b = way[1], way[#way]
	local dt = math.max(b[3] - a[3], TAIL / 2)
	if t - b[3] > TAIL then return Phys.Aim(0, 0) end
	return Phys.Aim((b[1] - a[1]) / dt / (self.o.ux or 1) * Phys.GAIN, (b[2] - a[2]) / dt / (self.o.uy or 1) * Phys.GAIN)
end
function Grip:Up(t)
	if not self.at then return end
	local held, aim = self.held, self:Aim(t)
	self.at, self.way, self.held = nil, nil, false
	self.o.toss(held and aim or nil)
end
function Grip:Cancel()
	local held = self.held
	self.at, self.way, self.held = nil, nil, false
	if held then self.o.drop() end
end
