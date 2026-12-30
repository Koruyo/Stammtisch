-- Schreibt auf, was gerade zu sehen ist, damit tools/bild.py ein Bild daraus macht (Client mit layout = true)
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, TOOLTIP = 8 }
return function(c, Client, file)
	local out = {}
	local function walk(f, alpha, clip, strata)
		if not f.shown then return end
		alpha, strata = alpha * (f._alpha or 1), STRATA[f._strata] or strata
		if f._clips then
			local r = Client.rect(f)
			if r then clip = clip and { math.max(clip[1], r[1]), math.max(clip[2], r[2]), math.min(clip[3], r[3]), math.min(clip[4], r[4]) } or r end
		end
		for _, k in ipairs(f.kids) do
			if not k._kind then walk(k, alpha, clip, strata)
			elseif k.shown and (k._kind == "tex" or k._kind == "font" and k.text ~= "") then
				local r = Client.rect(k)
				if r and (k._tex or k._fill or k._kind == "font") then out[#out + 1] = { k = k, r = r, a = alpha * (k._alpha or 1), clip = clip, z = { strata, f._level, f._n, LAYER[k._layer] or 3, k._sub or 0, k._n } } end
			end
		end
	end
	walk(c.env.UIParent, 1, nil, 3)
	table.sort(out, function(a, b) for i = 1, 6 do if a.z[i] ~= b.z[i] then return a.z[i] < b.z[i] end end return false end)
	local h = assert(io.open(file, "w"))
	local function j(t) local s = {} for i = 1, #t do s[i] = tostring(t[i]) end return table.concat(s, ",") end
	for _, e in ipairs(out) do
		local k = e.k
		local mask = k._masks and next(k._masks)
		h:write(table.concat({ k._kind, j(e.r), e.a, e.clip and j(e.clip) or "", k._tex and tostring(k._tex) or "", k._fill and j(k._fill) or "", k._vc and j(k._vc) or "1,1,1", k._uv and j(k._uv) or "0,1,0,1",
			k._blend or "BLEND", k._rot or 0, k._font or "", (k._fontsize or 0) * Client.scaleOf(k), j(k._tc or { 1, 1, 1, 1 }), k._justify or "CENTER", (k._wrap ~= false and (k.w or 0) > 0) and 1 or 0,
			mask and mask._tex or "", mask and j(Client.rect(mask) or {}) or "", k._shadow and k._shadow[4] or 0, (k.text or ""):gsub("[\t]", " "):gsub("\n", "\\n") .. "" }, "\t") .. "\n")
	end
	h:close()
end
