-- Style „Hell": Bilder vollständig, Schrift überall lesbar, zurück ist alles wie vorher
local W, Client = ...
local function neu(style, o)
	local w = W.New()
	local c = Client.New(w, "Anna", { ui = true, layout = o })
	w:Run(3) c.ns.db.opts.fx = false c.ns.db.opts.welcomed = true c.ns.db.opts.style = style c.ns.UI.Restyle()
	return w, c, c.ns.UI
end
local function wechsel(c, id) c.ns.db.opts.style = id c.ns.UI.Restyle() end
local function lum(t) local c = t._tc or { 1, 1, 1 } return 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3] end
local function hell(T, t, was) T.ok(lum(t) > 0.7, (was or t.text) .. " soll hell sein: " .. lum(t)) end
local function dunkel(T, t, was) T.ok(lum(t) < 0.45, (was or t.text) .. " soll dunkel sein: " .. lum(t)) end
local function j(t) if type(t) ~= "table" then return tostring(t) end local s = {} for i = 1, #t do s[i] = type(t[i]) == "number" and ("%.3f"):format(t[i]) or tostring(t[i]) end return table.concat(s, ",") end
local function look(c)
	local l = {}
	for i, f in ipairs(c.frames) do if f._kind == "tex" or f._kind == "font" then l[i] = table.concat({ j(f._tex), j(f._fill), j(f._vc), ("%.3f"):format(f._alpha or 1), j(f._font), j(f._tc), tostring(f.shown), f.w or 0, f.h or 0 }, " | ") end end
	return l
end

return {
	["steht nach Dunkel zur Auswahl"] = function(T)
		local w, c = neu("hl")
		T.eq(c.ns.STYLES[13].id, "hl") T.eq(c.ns.STYLES[13].name, "Hell") T.eq(c.ns.Style().id, "hl") T.ok(c.ns.Style().flat and c.ns.Style().light)
	end,
	["alle Bilder sind da"] = function(T)
		local w, c = neu("hl")
		c.ns.OpenPhone("apps") w:Run(1) c.ns.StartBot("kniffel", "e") w:Run(3) c.ns.OpenWelcome() w:Run(1)
		for _, f in ipairs(c.frames) do
			local p = type(f._tex) == "string" and f._tex:match("Stammtisch\\(.+)$")
			if p then
				p = p:gsub("\\", "/")
				local found for _, e in ipairs({ "", ".tga", ".jpg" }) do local h = io.open(p .. e, "rb") if h then h:close() found = true end end
				T.ok(found, p)
			end
		end
	end,
	["Schrift ist auf hellem Grund dunkel und auf bunten Knöpfen weiß"] = function(T)
		local w, c, UI = neu("hl")
		local p = c.env.UIParent
		dunkel(T, UI.Text(p, 14, "Titel", nil, UI.DISPLAY)) dunkel(T, UI.Text(p, 14, "Text")) dunkel(T, UI.Text(p, 14, "Gold", UI.C.gold)) dunkel(T, UI.Text(p, 14, "Nebentext", UI.hex("c9b48c")))
		hell(T, UI.Button(p, 120, 40, "Blau", "gold").label) hell(T, UI.Button(p, 120, 40, "Rot", "red").label) hell(T, UI.Button(p, 120, 40, "Grün", "green").label)
		dunkel(T, UI.Button(p, 120, 40, "Glas", "glass").label)
		local t = UI.Text(p, 14, "später gefärbt") t:SetTextColor(1, 1, 1, 0.6) dunkel(T, t) T.near(t._tc[4], 0.6, 0.001)
		wechsel(c, "nd") hell(T, t) wechsel(c, "hl") dunkel(T, t) T.near(t._tc[4], 0.6, 0.001)
		for class in pairs(c.env.RAID_CLASS_COLORS or {}) do t:SetTextColor(UI.ClassColor(class)) dunkel(T, t, class) end
	end,
	["Eingabefeld ist lesbar"] = function(T)
		local w, c, UI = neu("nd")
		local e = UI.Edit(c.env.UIParent, 100, 20, 12, "Name")
		T.ok(lum(e) > 0.9) wechsel(c, "hl") dunkel(T, e, "Eingabe") wechsel(c, "on") T.ok(lum(e) > 0.9)
	end,
	["Chat: eigene Blase weiß auf blau, die andere dunkel auf hell"] = function(T)
		local w = W.New()
		local c, b = Client.New(w, "Anna", { ui = true }), Client.New(w, "Bert", {})
		w:Run(20) c.ns.db.opts.style = "hl" c.ns.UI.Restyle()
		c.ns.OpenPhone("chat") c.ns.UI.OpenChat("Bert") w:Run(1)
		c.ns.SendChat("Bert", "von mir") w:Run(2) b.ns.SendChat("Anna", "von ihm") w:Run(2)
		local n = 0
		for _, f in ipairs(c.frames) do if f._kind == "font" and f.shown ~= false then
			if f.text == "von mir" and f:GetParent().mine then n = n + 1 hell(T, f) elseif f.text == "von ihm" and f:GetParent().other then n = n + 1 dunkel(T, f) end
		end end
		T.eq(n, 2)
	end,
	["Ergebnis: heller Grund mit dunkler Schrift, bei Dunkel wie bisher"] = function(T)
		local w, c = neu("hl")
		c.ns.OpenPhone("ttt") w:Run(1) c.ns.StartBot("ttt", "e") w:Run(2) c.ns.Forfeit("ttt") w:Run(3)
		local f, dim -- ohne Zug heißt es „Vorbei"; „Niederlage" steht auch in den Ton-Einstellungen, gesucht ist das Wort mit dem Grund dahinter
		for _, t in ipairs(c.frames) do if t.text == "Niederlage" or t.text == "Vorbei" then
			for _, x in ipairs(c.frames) do if x._kind == "tex" and x:GetParent() == t:GetParent() and x._vc and x._alpha == 0.93 then f, dim = t, x end end
		end end
		T.ok(f, "Ergebnis da") dunkel(T, f)
		T.ok(dim, "heller Grund") T.ok(dim._vc[1] > 0.9) wechsel(c, "nd") T.near(dim._vc[1], 0, 0.01) T.near(dim._alpha, 0.84, 0.01) hell(T, f)
	end,
	["hin und zurück: alles wie vorher"] = function(T)
		for _, id in ipairs({ "on", "nd", "kr" }) do
			local w, c = neu(id)
			c.ns.OpenPhone("apps") w:Run(1)
			local a = look(c)
			wechsel(c, "hl") wechsel(c, id)
			local b = look(c)
			for i in pairs(a) do T.eq(b[i], a[i], id .. " Teil " .. i .. " " .. tostring(c.frames[i].text)) end
		end
	end,
	["Willkommen: jeder Style hat eine eigene Karte, lesbar in jedem Style"] = function(T)
		for _, id in ipairs({ "nd", "hl", "on" }) do
			local w, c, UI = neu(id, true)
			c.ns.OpenWelcome() w:Run(1)
			local seen, n = {}, 0
			for _, st in ipairs(c.ns.STYLES) do
				local card = UI.StyleCards[st.id] T.ok(card, st.id)
				local r = Client.rect(card)
				local key = tostring(card:GetParent()) .. ("%.0f %.0f"):format(r[1], r[2])
				T.ok(not seen[key], "zwei Karten übereinander: " .. st.id) seen[key] = true n = n + 1
				if st.id == "hl" then dunkel(T, card.name, id .. " " .. st.id) else hell(T, card.motto, id .. " " .. st.id) end
			end
			T.eq(n, 13)
		end
	end,
}
