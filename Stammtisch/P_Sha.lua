-- Stammtisch – Gruppenspiele – SHA-256 in reinem Lua (nutzt die bit-Bibliothek von WoW)
local _, main = ...
local ns = main.P
local band, bxor, bnot, rshift, lshift, bor = bit.band, bit.bxor, bit.bnot, bit.rshift, bit.lshift, bit.bor
local K = {}
do -- Konstanten: Nachkommastellen der dritten Wurzeln der ersten 64 Primzahlen, hier fest eingetragen
	local hex = "428a2f9871374491b5c0fbcfe9b5dba53956c25b59f111f1923f82a4ab1c5ed5d807aa9812835b01243185be550c7dc372be5d7480deb1fe9bdc06a7c19bf174"
		.. "e49b69c1efbe47860fc19dc6240ca1cc2de92c6f4a7484aa5cb0a9dc76f988da983e5152a831c66db00327c8bf597fc7c6e00bf3d5a7914706ca635114292967"
		.. "27b70a852e1b21384d2c6dfc53380d13650a7354766a0abb81c2c92e92722c85a2bfe8a1a81a664bc24b8b70c76c51a3d192e819d6990624f40e3585106aa070"
		.. "19a4c1161e376c082748774c34b0bcb5391c0cb34ed8aa4a5b9cca4f682e6ff3748f82ee78a5636f84c878148cc7020890befffaa4506cebbef9a3f7c67178f2"
	for i = 1, 64 do K[i] = tonumber(hex:sub(i * 8 - 7, i * 8), 16) end
end
local function ror(x, n) return bor(rshift(x, n), lshift(x, 32 - n)) end
local M = 4294967296
function ns.SHA(msg)
	local len = #msg
	local tail = (55 - len) % 64
	local n = len * 8
	msg = msg .. "\128" .. ("\0"):rep(tail) .. "\0\0\0\0" .. string.char(math.floor(n / 16777216) % 256, math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
	local h1, h2, h3, h4, h5, h6, h7, h8 = 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
	local w = {}
	for p = 1, #msg, 64 do
		for i = 1, 16 do
			local a, b, c, d = msg:byte(p + i * 4 - 4, p + i * 4 - 1)
			w[i] = a * 16777216 + b * 65536 + c * 256 + d
		end
		for i = 17, 64 do
			local x, y = w[i - 15], w[i - 2]
			w[i] = (w[i - 16] + bxor(ror(x, 7), ror(x, 18), rshift(x, 3)) % M + w[i - 7] + bxor(ror(y, 17), ror(y, 19), rshift(y, 10)) % M) % M
		end
		local a, b, c, d, e, f, g, h = h1, h2, h3, h4, h5, h6, h7, h8
		for i = 1, 64 do
			local t1 = (h + bxor(ror(e, 6), ror(e, 11), ror(e, 25)) % M + bxor(band(e, f), band(bnot(e), g)) % M + K[i] + w[i]) % M
			local t2 = (bxor(ror(a, 2), ror(a, 13), ror(a, 22)) % M + bxor(band(a, b), band(a, c), band(b, c)) % M) % M
			h, g, f, e, d, c, b, a = g, f, e, (d + t1) % M, c, b, a, (t1 + t2) % M
		end
		h1, h2, h3, h4 = (h1 + a) % M, (h2 + b) % M, (h3 + c) % M, (h4 + d) % M
		h5, h6, h7, h8 = (h5 + e) % M, (h6 + f) % M, (h7 + g) % M, (h8 + h) % M
	end
	return ("%08x%08x%08x%08x%08x%08x%08x%08x"):format(h1, h2, h3, h4, h5, h6, h7, h8)
end
