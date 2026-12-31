-- Stammtisch – Gruppenspiele – Regeln: Meiern
local _, main = ...
local ns = main.P
local E = ns.E
local S = E.S
local M = { id = "meier", name = "Meiern", min = 2, max = 8, modes = { 3, 5 }, codes = 8000, cut = 10, time = 20, act = 30, first = 5, later = 5 }
E.games.meier = M
M.RANKS = { 31, 32, 41, 42, 43, 51, 52, 53, 54, 61, 62, 63, 64, 65, 11, 22, 33, 44, 55, 66, 21 }
M.RANK = {}
for r, v in ipairs(M.RANKS) do M.RANK[v] = r end
function M.Rank(a, b) if a < b then a, b = b, a end return M.RANK[a * 10 + b] end
function M.Dice(id, nr, seat, code, cast)
	local h = E.DiceSeed(table.concat({ id, "w", nr, seat, code, cast }, ".")) % 2147483646 + 1
	local function step() h = (h * 48271 + math.floor(h / 4099)) % 2147483647 return h end
	for _ = 1, 4 do step() end
	return math.floor(step() / 2147483647 * 6) + 1, math.floor(step() / 2147483647 * 6) + 1
end
M.DOUBT, M.TRUST = 241, 242
function M.Max(R, x) return 12000 + R.nr % 2 * 250 + x end
function M.stand(R)
	local t = {}
	for i = 1, R.n do t[i] = R.alive[i] and R.lives[i] or "-" end
	return table.concat(t, ",") .. "/" .. R.turn .. "/" .. (R.said or 0)
end
local function shake(R, s, fresh)
	R.turn, R.actor, R.what = s, nil, nil
	if fresh then R.said, R.by = nil, nil end
	S.Begin(R, { s })
	E.Ev(R, "shake", { seat = s, fresh = fresh })
end
function M.start(R, s)
	R.lives = {}
	for i = 1, R.n do R.lives[i] = R.alive[i] and R.mode or 0 end
	shake(R, s, true)
end
-- s verliert k Leben, danach neue Runde
local function lose(R, s, k, why)
	if not R.gone[s] then
		R.lives[s] = math.max(0, R.lives[s] - k)
		if R.lives[s] == 0 then R.alive[s] = false end
		E.Ev(R, "life", { seat = s, k = k, why = why, out = not R.alive[s] })
	end
	local c, last = E.Count(R)
	if c <= 1 then return E.Finish(R, { last }) end
	shake(R, R.alive[s] and s or E.Next(R, s), true)
end
function M.sealed(R)
	R.phase, R.actor, R.what, R.votes = "act", R.turn, "say", {}
	E.Ev(R, "say", { seat = R.turn })
end
function M.silent(R, s)
	if R.phase == "open" then -- wer nicht aufdeckt, hat gelogen
		E.Ev(R, "lift", { seat = s, hidden = true, said = R.said, doubter = R.doubter })
		lose(R, s, R.said == 21 and 2 or 1, "luege")
	else lose(R, s, 1, "zeit") end
	return true
end
function M.resolve(R, plan)
	local s = R.turn
	local a, b
	if plan[s] then a, b = M.Dice(R.id, R.nr, s, plan[s], R.seal[s].cast) end
	local ok = a and M.Rank(a, b) >= R.said or false
	E.Ev(R, "lift", { seat = s, a = a, b = b, hidden = not a, ok = ok, said = R.said, doubter = R.doubter })
	lose(R, ok and R.doubter or s, R.said == 21 and 2 or 1, ok and "zweifel" or "luege")
end
function M.line(R, who, v, max)
	if R.phase ~= "act" or max < 12000 then return S.Line(R, who, v, max) end
	local x = max - M.Max(R, 0)
	if who ~= R.actor then return false end
	if R.what == "say" then
		if x < 1 or x > 21 or x <= (R.said or 0) then return false end
		R.said, R.by, R.miss[who] = x, who, 0
		R.actor, R.what, R.votes = E.Next(R, who), "answer", {}
		E.Ev(R, "said", { seat = who, rank = x, to = R.actor })
		return true
	end
	if x == M.DOUBT then
		R.doubter, R.miss[who], R.phase, R.actor, R.votes = who, 0, "open", nil, {}
		E.Ev(R, "doubt", { seat = who, whom = R.turn })
		return true
	elseif x == M.TRUST then
		R.miss[who] = 0
		E.Ev(R, "trust", { seat = who, whom = R.turn })
		if R.said == 21 then lose(R, who, 1, "meier") else shake(R, who) end
		return true
	end
	return false
end
function M.gone(R, s)
	local c, last = E.Count(R)
	R.lives[s] = 0
	if c <= 1 then return E.Finish(R, { last }) end
	if s == R.turn then return shake(R, E.Next(R, s), true) end
	if R.phase == "act" and s == R.actor then
		R.actor, R.votes = E.Next(R, s), {}
		if R.actor == R.turn then return shake(R, R.turn, true) end
		E.Ev(R, "said", { seat = R.by, rank = R.said, to = R.actor, again = true })
	end
end
-- eigene Würfel: nur wer den Schlüssel hat, kann sie ausrechnen
function M.Mine(R, seat, sec)
	local p = R.seal and R.seal[seat]
	if sec and sec.nr == R.nr and p and p.cast then return M.Dice(R.id, R.nr, seat, sec.code, p.cast) end
end
-- Chance, mit zwei Würfeln mindestens Rang r zu werfen
function M.Chance(r)
	local n = 0
	for a = 1, 6 do for b = 1, 6 do if M.Rank(a, b) >= r then n = n + 1 end end end
	return n / 36
end
