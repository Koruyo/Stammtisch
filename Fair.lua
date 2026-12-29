-- Stammtisch – Fair: Fingerabdruck, geheime Zahl und Zufall, den beide gemeinsam bestimmen
local _, ns = ...
local F = {}
ns.Fair = F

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
function F.Commit(id, secret) return (F.Hash(secret .. id .. secret)) end
function F.Key(id, secret, num) return secret .. id .. num end

-- Die n-te Zufallszahl zu diesem Schlüssel, 1 bis max
function F.Int(key, n, max)
	local _, a, b = F.Hash(key)
	local s = (a + b) % 2147483646 + 1
	for _ = 1, 10 + n do s = s * 16807 % 2147483647 end
	return math.floor((s - 1) / 2147483646 * max) + 1
end
