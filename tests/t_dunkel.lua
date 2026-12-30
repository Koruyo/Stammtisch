-- Style „Dunkel": Bilder vollständig, Glas, Farben, und zurück ist alles wie vorher
local W, Client = ...
local function neu(style)
	local w = W.New()
	local c = Client.New(w, "Anna", { ui = true })
	w:Run(3) c.ns.db.opts.fx = false c.ns.db.opts.style = style c.ns.UI.Restyle()
	return w, c
end
local function wechsel(c, id) c.ns.db.opts.style = id c.ns.UI.Restyle() end
local function j(t) if type(t) ~= "table" then return tostring(t) end local s = {} for i = 1, #t do s[i] = type(t[i]) == "number" and ("%.3f"):format(t[i]) or tostring(t[i]) end return table.concat(s, ",") end
-- so sieht jedes Teil gerade aus
local function look(c)
	local l = {}
	for i, f in ipairs(c.frames) do
		if f._kind == "tex" or f._kind == "font" then
			local m = 0 for _ in pairs(f._masks or {}) do m = m + 1 end
			l[i] = table.concat({ j(f._tex), j(f._fill), j(f._vc), ("%.3f"):format(f._alpha or 1), j(f._uv or { 0, 1, 0, 1 }), j(f._font), j(f._tc), j(f._shadow), tostring(f.shown), m, f.w or 0, f.h or 0 }, " | ")
		end
	end
	return l
end
local function da(path)
	local p = path:match("Stammtisch\\(.+)$")
	if not p then return true end
	p = p:gsub("\\", "/")
	for _, e in ipairs({ "", ".tga", ".jpg" }) do local h = io.open(p .. e, "rb") if h then h:close() return true end end
	return false
end

return {
	["steht zur Auswahl, die anderen bleiben in ihrer Reihenfolge"] = function(T)
		local c = Client.New(W.New(), "Anna", {})
		local ids = {} for i, s in ipairs(c.ns.STYLES) do ids[i] = s.id end
		T.eq(table.concat(ids, " "), "on al ys de ma no az ho la ne kr nd hl")
		T.eq(c.ns.STYLES[12].name, "Dunkel") T.eq(c.ns.db.opts.style, "on")
	end,
	["alle Bilder und Schriften sind da"] = function(T)
		local w, c = neu("nd")
		c.ns.OpenPhone("apps") w:Run(1) c.ns.StartBot("kniffel", "e") w:Run(3)
		local n = 0
		for _, f in ipairs(c.frames) do
			for _, p in ipairs({ f._tex or false, f._font or false }) do if type(p) == "string" then n = n + 1 T.ok(da(p), p) end end
		end
		T.ok(n > 1000)
	end,
	["keine Bilder der Drachen im dunklen Style"] = function(T)
		local w, c = neu("nd")
		for _, f in ipairs(c.frames) do
			if type(f._tex) == "string" then for _, k in ipairs({ "panel", "btn_", "sq_", "frame", "line", "div", "iconframe" }) do T.ok(not f._tex:find("\\%l%l_" .. k) or f._tex:find("\\nd_") or f:IsShown() == false or f._tex:find("\\w_") or f._tex:find("\\az_") or f._tex:find("\\ho_") or f._tex:find("\\la_") or f._tex:find("\\ne_") or f._tex:find("\\kr_"), f._tex) end end
		end
	end,
	["einmal Dunkel und zurück: alles wie vorher"] = function(T)
		for _, id in ipairs({ "on", "kr" }) do
			local w, c = neu(id)
			c.ns.OpenPhone("apps") w:Run(1)
			local a = look(c)
			wechsel(c, "nd")
			local b, diff = look(c), 0
			for i in pairs(a) do if a[i] ~= b[i] then diff = diff + 1 end end
			T.ok(diff > 500, "Dunkel ändert etwas: " .. diff)
			wechsel(c, id)
			b = look(c)
			for i in pairs(a) do T.eq(b[i], a[i], id .. " Teil " .. i .. " " .. tostring(c.frames[i].text)) end
		end
	end,
	["rot und blau sind verschiedene Knöpfe"] = function(T)
		local w, c = neu("nd")
		local UI = c.ns.UI
		local function file(k) local b = UI.Button(c.env.UIParent, 120, 40, "x", k) return b.face.bg[2]._tex:match("([^\\]+)$") end
		T.eq(file("gold"), "nd_btn_r") T.eq(file("red"), "nd_btn_x") T.eq(file("green"), "nd_btn_g") T.eq(file("glass"), "nd_btn_d")
		wechsel(c, "on") T.eq(file("red"), "on_btn_r")
	end,
	["Schrift: Überschriften schlicht, ohne Schatten"] = function(T)
		local w, c = neu("nd")
		local UI = c.ns.UI
		local t = UI.Text(c.env.UIParent, 14, "Apps", nil, UI.DISPLAY)
		T.ok(t._font:find("Schlicht")) T.eq(t._shadow and t._shadow[4] or 0, 0)
		wechsel(c, "on") T.ok(t._font:find("Titel")) T.near(t._shadow[4], 0.85, 0.01)
	end,
	["Symbole wechseln mit, eigene Bilder bleiben"] = function(T)
		local w, c = neu("on")
		local UI = c.ns.UI
		local a, b = UI.Icon(c.env.UIParent, 40, "chat"), UI.Icon(c.env.UIParent, 40, "bot")
		b:File("INV_Gizmo_02")
		wechsel(c, "nd") T.ok(a.t._tex:find("nd_i_chat")) T.ok(b.t._tex:find("INV_Gizmo_02"))
		wechsel(c, "on") T.ok(a.t._tex:find("INV_Letter_11")) T.ok(b.t._tex:find("INV_Gizmo_02"))
	end,
}
