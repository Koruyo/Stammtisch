-- Gemeinsamer Zufall: gleich verteilt, auf beiden Seiten gleich, ohne Gold wie in 1.0
local W, Client = ...

local function one() local w = W.New() return w, Client.New(w, "Anna", {}) end

return {
	["gleich verteilt"] = function(T)
		local _, a = one()
		local F, n = a.ns.Fair, { 0, 0, 0, 0, 0, 0 }
		for i = 1, 3000 do
			local key = F.Key("p" .. i, "geheim" .. i, "zahl" .. i * 7)
			for k = 1, 20 do local v = F.Int(key, k, 6) n[v] = n[v] + 1 end
		end
		for v = 1, 6 do T.ok(n[v] >= 9600 and n[v] <= 10400, "Auge " .. v .. ": " .. n[v]) end
	end,
	["beide rechnen gleich"] = function(T)
		local w, a = one()
		local b = Client.New(w, "Bert", {})
		local s = a.ns.Fair.Secret()
		T.eq(#s, 32) T.ok(s:find("^%l+$"), "nur Buchstaben") T.ok(s ~= a.ns.Fair.Secret(), "jedes Mal neu")
		T.eq(a.ns.Fair.Commit("ab12", s), b.ns.Fair.Commit("ab12", s))
		T.ok(a.ns.Fair.Commit("ab12", s) ~= a.ns.Fair.Commit("ab13", s), "hängt an der Partie")
		T.eq(a.ns.Fair.Commit("ab12", s):find(":", 1, true), nil)
		local ka, kb = a.ns.Fair.Key("ab12", s, "xyz"), b.ns.Fair.Key("ab12", s, "xyz")
		for n = 1, 200 do
			local x, y = a.ns.Fair.Int(ka, n, 100), b.ns.Fair.Int(kb, n, 100)
			T.eq(x, y) T.ok(x >= 1 and x <= 100 and x == math.floor(x), "im Bereich")
		end
	end,
	["Nachbarn unabhängig"] = function(T)
		local _, a = one()
		local F, n = a.ns.Fair, {}
		for i = 1, 2000 do
			local key = F.Key("n" .. i, "g" .. i * 3, "z" .. i)
			for k = 1, 20 do local p = F.Int(key, k, 2) .. F.Int(key, k + 1, 2) n[p] = (n[p] or 0) + 1 end
		end
		for _, p in ipairs({ "11", "12", "21", "22" }) do T.ok(n[p] >= 9200 and n[p] <= 10800, p .. ": " .. n[p]) end
	end,
	["ohne Gold unverändert"] = function(T)
		local w = W.New()
		local a, old = Client.New(w, "Anna", {}), Client.New(w, "Bert", { tag = "v1.0.0" })
		local function flat(v)
			if type(v) ~= "table" then return tostring(v) end
			local keys, out = {}, {}
			for k in pairs(v) do keys[#keys + 1] = k end
			table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
			for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. flat(v[k]) end
			return "{" .. table.concat(out, ",") .. "}"
		end
		for i = 1, 30 do
			local id = string.format("%x%x", 4096 + i * 977, 65535 - i * 131)
			for _, g in ipairs({ { "kniffel", "k" }, { "schub", "k" }, { "murmel", "y" } }) do
				local x = { id = id, rnd = id, mode = g[2], beg = 1 + i % 2 }
				local y = { id = id, mode = g[2], beg = 1 + i % 2 }
				a.ns.Rules[g[1]].init(x) old.ns.Rules[g[1]].init(y)
				x.rnd = nil
				T.eq(flat(x), flat(y))
			end
			local x, y = { id = id, rnd = id, beg = 1 + i % 2, state = "play" }, { id = id, beg = 1 + i % 2, state = "play" }
			a.ns.RollOff(x) old.ns.RollOff(y)
			T.eq(flat(x.roll.dice), flat(y.roll.dice))
			x.state, y.state = "over", "over"
		end
	end,
	["mit Gold entscheidet der gemeinsame Schlüssel"] = function(T)
		local _, a = one()
		local differ = 0
		for i = 1, 20 do
			local x, y = { id = "ab12", rnd = "s" .. i, mode = "k", beg = 1 }, { id = "ab12", rnd = "ab12", mode = "k", beg = 1 }
			a.ns.Rules.schub.init(x) a.ns.Rules.schub.init(y)
			if x.seed ~= y.seed then differ = differ + 1 end
		end
		T.eq(differ, 20)
	end,
}
