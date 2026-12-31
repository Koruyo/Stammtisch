-- Stammtisch – UI_Drop: Auswahlliste zum Aufklappen
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W, H = UI.W, UI.H
local SAND = UI.hex("c9b48c")

local menu -- es gibt nur eine Liste, sie wird für jede Auswahl neu gefüllt
local ROW, MAX = 32, 9
local function build()
	menu = UI.Frame(UI.screen, W, H, "Button") -- fängt Klicks daneben ab
	menu:SetPoint("TOPLEFT")
	menu:SetFrameLevel(UI.screen:GetFrameLevel() + 160)
	menu:SetScript("OnClick", function() UI.CloseDrop() end)
	menu:EnableMouseWheel(true)
	menu:Hide()
	local p = UI.Frame(menu, 100, 100)
	p:EnableMouse(true)
	menu.p = p
	UI.Back(p, -2)
	UI.Slice(p, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	menu.rows = {}
	for i = 1, MAX do
		local r = UI.Frame(p, 90, ROW, "Button")
		r:SetPoint("TOPLEFT", 6, -7 - (i - 1) * ROW)
		r.hi = UI.Tex(r, nil, "BORDER", 0, C.gold, 0.16) r.hi:SetPoint("TOPLEFT", 0, -1) r.hi:SetPoint("BOTTOMRIGHT", 0, 1) r.hi:Hide()
		r.sep = UI.Tex(r, nil, "ARTWORK", 0, C.gold, 0.14) r.sep:SetHeight(1) r.sep:SetPoint("BOTTOMLEFT", 6, 0) r.sep:SetPoint("BOTTOMRIGHT", -6, 0)
		r.pic = UI.Tex(r, nil, "ARTWORK", 1)
		r.pic:SetPoint("CENTER", r, "LEFT", 21, 0)
		r.t = UI.Text(r, 13, "", C.white, UI.TEXT, "LEFT")
		r.ok = UI.Tex(r, "i_check", "OVERLAY", 0, C.gold, 1) r.ok:SetSize(14, 14) r.ok:SetPoint("RIGHT", -10, 0)
		r:SetScript("OnEnter", function() r.hi:Show() end)
		r:SetScript("OnLeave", function() r.hi:Hide() end)
		r:SetScript("OnClick", function() menu.pick(r.item) end)
		menu.rows[i] = r
	end
	menu.track = UI.Tex(p, nil, "OVERLAY", 0, C.gold, 0.7) menu.track:SetWidth(3)
	function menu:Draw()
		local list, n = self.list, self.n
		self.off = math.max(0, math.min(self.off, #list - n))
		local w = p:GetWidth() - 12
		for i, r in ipairs(self.rows) do
			local it = i <= n and list[i + self.off] or nil
			r:SetShown(it ~= nil)
			if it then
				r.item = it
				r:SetWidth(w - (#list > n and 5 or 0))
				r.pic:SetShown(it.draw ~= nil)
				if it.draw then r.pic:SetSize(24, 24) r.pic:SetTexCoord(0, 1, 0, 1) it.draw(r.pic) end
				r.t:ClearAllPoints()
				r.t:SetPoint("LEFT", it.draw and 42 or 12, 0)
				r.t:SetText(it.text)
				UI.Fit(r.t, r:GetWidth() - (it.draw and 42 or 12) - 28, 13)
				local sel = it.id == self.sel
				r.ok:SetShown(sel)
				local c = sel and C.gold or C.text
				r.t:SetTextColor(c[1], c[2], c[3], 1)
				r.sep:SetShown(i < n)
			end
		end
		self.track:SetShown(#list > n)
		if #list > n then
			local h = n * ROW
			self.track:SetHeight(h * n / #list)
			self.track:ClearAllPoints()
			self.track:SetPoint("TOPRIGHT", -5, -7 - (h - h * n / #list) * self.off / (#list - n))
		end
	end
	menu:SetScript("OnMouseWheel", function(_, d) menu.off = menu.off - d * 2 menu:Draw() end)
end
function UI.CloseDrop() if menu and menu:IsShown() then menu:Hide() end end
ns.On("CALL", function() UI.CloseDrop() end)

-- items: Liste oder Funktion mit { id, text, draw }. get liefert die gewählte id, set bekommt die neue.
-- keep: Liste bleibt nach dem Klick offen (zum Durchhören der Töne)
function UI.Dropdown(parent, w, h, label, items, get, set, keep)
	local b = UI.Frame(parent, w, h, "Button")
	b.bg = UI.Slice(b, 10, C.black, 0.3)
	b.l = UI.Text(b, 12, label, SAND, UI.TEXT, "LEFT") b.l:SetPoint("LEFT", 12, 0)
	b.v = UI.Text(b, 13, "", C.white, UI.TEXT, "RIGHT") b.v:SetPoint("RIGHT", -32, 0)
	b.a = UI.Tex(b, "i_back", "OVERLAY", 0, C.gold, 1) b.a:SetSize(12, 12) b.a:SetPoint("RIGHT", -12, 0) b.a:SetRotation(math.pi / 2)
	local function list() return type(items) == "function" and items() or items end
	function b:Refresh()
		local cur, text = get(), "Wählen ..."
		for _, it in ipairs(list()) do if it.id == cur then text = it.text end end
		b.v:SetText(text)
		UI.Fit(b.v, w - 12 - b.l:GetStringWidth() - 10 - 32, 13)
	end
	b:SetScript("OnEnter", function() b.bg:Color(C.gold, 1) end)
	b:SetScript("OnLeave", function() b.bg:Color(C.black, 0.3) end)
	b:SetScript("OnShow", function() b:Refresh() end)
	b:SetScript("OnClick", function()
		if not b:GetCenter() then return end -- Seite fährt gerade erst herein
		if not menu then build() end
		ns.Sound("tap")
		local l = list()
		menu.list, menu.sel, menu.n = l, get(), math.min(MAX, #l)
		menu.off = 0
		for i, it in ipairs(l) do if it.id == menu.sel then menu.off = i - math.ceil(menu.n / 2) end end
		menu.pick = function(it)
			set(it.id)
			b:Refresh()
			menu.sel = it.id
			if keep then menu:Draw() else ns.Sound("tap") menu:Hide() end
		end
		local tall = menu.n * ROW + 14
		menu.p:SetSize(w, tall)
		-- nach unten aufklappen, wenn Platz ist, sonst nach oben, zur Not in die Mitte schieben
		local s = UI.screen:GetEffectiveScale()
		local _, by = b:GetCenter()
		local _, sy = UI.screen:GetCenter()
		local bx, sx = b:GetCenter(), UI.screen:GetCenter()
		local k = b:GetEffectiveScale() / s
		local top = H / 2 - (by * k - sy) - h / 2 -- Abstand der Zeile von oben
		local y = top + h + 2
		if y + tall > H - 12 then y = top - tall - 2 end
		if y < 28 then y = math.max(28, H - 12 - tall) end
		menu.p:ClearAllPoints()
		menu.p:SetPoint("TOP", menu, "TOP", bx * k - sx, -y)
		menu:Show()
		menu:Draw()
	end)
	b:Refresh()
	return b
end
