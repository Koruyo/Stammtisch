-- Stammtisch – Fair: Fingerabdruck, geheime Zahl und Zufall, den beide gemeinsam bestimmen
local _, ns = ...
local F = {}
ns.Fair = F

-- SHA-256. Alles, wovon Gold abhängt, braucht einen Fingerabdruck, aus dem sich nichts ablesen und zu dem sich nichts
-- Zweites finden lässt. F.Hash darunter kann das nicht und bleibt nur für Partien ohne Gold mit Version 1.0.
local band, bxor, rshift, lshift = bit.band, bit.bxor, bit.rshift, bit.lshift
local M = 4294967296
local K, H0 = {}, {}
do -- die festen Zahlen sind Nachkommastellen von Wurzeln der ersten Primzahlen
	local function frac(x) return math.floor((x - math.floor(x)) * M) end
	local n, p = 0, 2
	while n < 64 do
		local prime = true
		for d = 2, math.floor(math.sqrt(p)) do if p % d == 0 then prime = false break end end
		if prime then
			n = n + 1
			if n <= 8 then H0[n] = frac(p ^ (1 / 2)) end
			K[n] = frac(p ^ (1 / 3))
		end
		p = p + 1
	end
end
local function ror(x, n) return (rshift(x, n) % M + lshift(x, 32 - n) % M) % M end
local function x3(a, b, c) return bxor(bxor(a, b), c) % M end
function F.Sha(s)
	local len = #s * 8
	s = s .. "\128" .. ("\0"):rep((55 - #s) % 64) .. "\0\0\0\0" .. string.char(math.floor(len / 16777216) % 256, math.floor(len / 65536) % 256, math.floor(len / 256) % 256, len % 256)
	local h, w = { unpack(H0) }, {}
	for pos = 1, #s, 64 do
		for i = 1, 16 do
			local a, b, c, d = s:byte(pos + i * 4 - 4, pos + i * 4 - 1)
			w[i] = a * 16777216 + b * 65536 + c * 256 + d
		end
		for i = 17, 64 do
			local a, b = w[i - 15], w[i - 2]
			w[i] = (w[i - 16] + x3(ror(a, 7), ror(a, 18), rshift(a, 3)) + w[i - 7] + x3(ror(b, 17), ror(b, 19), rshift(b, 10))) % M
		end
		local a, b, c, d, e, f, g, z = unpack(h)
		for i = 1, 64 do
			local ch = bxor(g, band(e, bxor(f, g))) % M
			local maj = x3(band(a, b), band(a, c), band(b, c))
			local t = (z + x3(ror(e, 6), ror(e, 11), ror(e, 25)) + ch + K[i] + w[i]) % M
			z, g, f, e, d, c, b, a = g, f, e, (d + t) % M, c, b, a, (t + x3(ror(a, 2), ror(a, 13), ror(a, 22)) + maj) % M
		end
		for i, v in ipairs({ a, b, c, d, e, f, g, z }) do h[i] = (h[i] + v) % M end
	end
	for i = 1, 8 do h[i] = string.format("%04x%04x", math.floor(h[i] / 65536), h[i] % 65536) end
	return table.concat(h)
end
function F.Mark(s) return F.Sha(s):sub(1, 40) end -- 160 Bit reichen und passen in die Nachricht
function F.IsMark(s) return type(s) == "string" and #s == 40 and s:find("^%x+$") ~= nil end
function F.IsSecret(s) return type(s) == "string" and #s == 32 and s:find("^%l+$") ~= nil end

function F.Hash(s)
	local a, b = 5381, 7
	for i = 1, #s do
		local c = s:byte(i)
		a = (a * 33 + c) % 4294967296
		b = (b * 131 + c * i) % 4294967296
	end
	return string.format("%.0f.%.0f", a, b), a, b
end
function F.Letters(n)
	local t = {}
	for i = 1, n do t[i] = string.char(math.random(97, 122)) end
	return table.concat(t)
end
function F.Secret() return F.Letters(32) end

-- Der Einladende legt sich mit dem Fingerabdruck fest, der andere schickt seine Zahl offen dazu,
-- erst dann wird aufgedeckt. So kann keiner von beiden den Zufall allein bestimmen.
function F.Commit(id, secret) return F.Mark(secret .. ":" .. id) end
function F.Key(id, secret, num) return secret .. id .. num end

local lastKey, seed
-- Die n-te Zufallszahl zu diesem Schlüssel, 1 bis max
function F.Int(key, n, max)
	if key ~= lastKey then lastKey, seed = key, tonumber(F.Sha(key):sub(1, 13), 16) % 2147483646 + 1 end
	local s = seed
	for _ = 1, 10 + n do s = s * 16807 % 2147483647 end
	return math.floor((s - 1) / 2147483646 * max) + 1
end
