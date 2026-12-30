-- Stammtisch – UI_Call: Anrufbildschirm und Klingel-Banner
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W, H = UI.W, UI.H

function UI.BuildCall()
	-- Grund auswählen
	local s = UI.Sheet(300, "")
	local target
	for i, r in ipairs(ns.REASONS) do
		local b = UI.Button(s.p, W - 36, 40, r, i == 1 and "gold" or "glass", nil, function()
			s:Close()
			local why = ns.StartCall(target, i)
			if why then ns.Fire("NOTICE", why) end
		end, 13)
		b:SetPoint("TOP", 0, -52 - (i - 1) * 46)
	end
	function UI.OpenReasons(who)
		target = who
		s.title:SetText(ns.Short(who) .. " anrufen")
		s:Open()
	end

	-- Anrufbildschirm
	local f = UI.Frame(UI.screen, W, H)
	f:SetPoint("CENTER")
	f:SetFrameLevel(UI.screen:GetFrameLevel() + 130)
	f:EnableMouse(true)
	f:Hide()
	local bg = UI.Ground(UI.Tex(f, nil, "BACKGROUND", 0), 0.93, 0.97) bg:SetAllPoints()
	local rays = UI.Tex(f, "rays", "BORDER", 0, C.gold, 0.28) rays:SetSize(420, 420) rays:SetPoint("CENTER", f, "TOP", 0, -190)
	UI.OnStyle(function(s) rays:SetShown(not s.flat) end)
	local rings = {}
	for i = 1, 3 do rings[i] = UI.Tex(f, "ring", "BORDER", 1, C.gold, 1) rings[i]:SetPoint("CENTER", f, "TOP", 0, -190) end
	local av = UI.Avatar(f, 110) av:SetPoint("CENTER", f, "TOP", 0, -190)
	local name = UI.Text(f, 21, "", C.gold, UI.DISPLAY) name:SetPoint("TOP", 0, -278) name:SetWidth(W - 24)
	local why = UI.Text(f, 14, "", C.white) why:SetPoint("TOP", 0, -308)
	local state = UI.Text(f, 12, "", UI.hex("d8c49a")) state:SetPoint("TOP", 0, -330)
	local yes = UI.Button(f, 120, 56, "Annehmen", "green", nil, function() ns.AnswerCall(true) end, 14)
	yes:SetPoint("BOTTOMRIGHT", -16, 44)
	local no = UI.Button(f, 120, 56, "Ablehnen", "red", nil, function() ns.AnswerCall(false) end, 14)
	no:SetPoint("BOTTOMLEFT", 16, 44)
	local soon = UI.Button(f, 124, 34, "In 5 Minuten", "glass", nil, function() ns.AnswerCall(false, "soon") end, 11)
	soon:SetPoint("BOTTOMLEFT", 14, 110)
	local dun = UI.Button(f, 124, 34, "Bin im Dungeon", "glass", nil, function() ns.AnswerCall(false, "dungeon") end, 11)
	dun:SetPoint("BOTTOMRIGHT", -14, 110)
	local hang = UI.Button(f, W - 60, 50, "Auflegen", "red", nil, function() ns.HangUp() end, 15)
	hang:SetPoint("BOTTOM", 0, 44)
	local inv = UI.Button(f, W - 60, 44, "Jetzt einladen", "green", nil, function() if ns.call then ns.SendInvite(ns.call.who) end end, 14)
	inv:SetPoint("BOTTOM", 0, 102)

	-- Banner, wenn das Handy zu ist
	local t = CreateFrame("Frame", "StammtischCallBanner", UIParent)
	t:SetSize(360, 84)
	t:SetPoint("TOP", UIParent, "TOP", 0, -80)
	t:SetFrameStrata("DIALOG")
	t:EnableMouse(true)
	t:Hide()
	UI.Slice(t, 34, C.black, 0.6, "BACKGROUND", -2, -14, -10, -14, -20, "shadow")
	UI.Back(t, 0, true)
	UI.Slice(t, 10, UI.hex("1b1d2a"), 1, "BACKGROUND", 1)
	local ta = UI.Avatar(t, 54) ta:SetPoint("LEFT", 14, 0)
	local tn = UI.Text(t, 14, "", C.gold, UI.DISPLAY, "LEFT") tn:SetPoint("TOPLEFT", 78, -20) tn:SetWidth(166)
	local tw = UI.Text(t, 12, "", C.white, UI.TEXT, "LEFT") tw:SetPoint("TOPLEFT", 78, -45) tw:SetWidth(166)
	local ty = UI.Button(t, 44, 44, nil, "green", "phone", function() ns.AnswerCall(true) end) ty:SetPoint("RIGHT", -62, 0)
	local tx = UI.Button(t, 44, 44, nil, "red", "close", function() ns.AnswerCall(false) end) tx:SetPoint("RIGHT", -12, 0)

	local time, nextRing, handle = 0, 0, nil
	local function classOf(n) local p, q = ns.players[n], ns.Mine().friends[n] return p and p.class or q and q.c end
	local function hush() if handle and StopSound then StopSound(handle, 200) end handle = nil end
	local function tick(dt)
		local c = ns.call
		if not c then return end
		time = time + dt
		rays:SetRotation(time * 0.25)
		for i, r in ipairs(rings) do
			local v = (time * 0.55 + i / 3) % 1
			local z = 110 + v * 170
			r:SetSize(z, z)
			r:SetAlpha(c.state == "ring" and (1 - v) * 0.55 or 0)
		end
		if c.state == "ring" and not c.quiet then
			nextRing = nextRing - dt
			if nextRing <= 0 then
				nextRing = 3.1
				local ok, h = ns.Sound("ring")
				if ok then handle = h end
				if not c.out and UI.PhoneShown() then UI.Shake() end
			end
		end
	end
	local driver = CreateFrame("Frame")
	driver:Hide()
	driver:SetScript("OnUpdate", function(_, dt) tick(dt) end)

	ns.On("CALL", function()
		local c = ns.call
		if not c then f:Hide() t:Hide() driver:Hide() hush() return end
		local ringing = c.state == "ring"
		if not ringing then hush() end
		av:Set(c.who, classOf(c.who)) ta:Set(c.who, classOf(c.who))
		name:SetText(ns.Long(c.who)) UI.Fit(name, W - 30, 21, UI.DISPLAY) tn:SetText(ns.Short(c.who) .. " ruft an")
		why:SetText(ns.REASONS[c.reason]) tw:SetText(ns.REASONS[c.reason])
		state:SetText(c.state == "end" and c.text or c.state == "wait" and "Einladung kommt gleich ..." or c.state == "sent" and "Einladung ist raus ..."
			or c.state == "blocked" and "Tipp auf den Knopf, um einzuladen" or c.out and "Es klingelt ..." or "ruft dich in die Gruppe")
		local incoming = ringing and not c.out
		yes:SetShown(incoming) no:SetShown(incoming) soon:SetShown(incoming) dun:SetShown(incoming)
		hang:SetShown(c.out and ringing or false)
		inv:SetShown(c.out and (c.state == "sent" or c.state == "blocked") or false)
		if not driver:IsShown() then time, nextRing = 0, 0 end
		driver:Show()
		if incoming and not UI.PhoneShown() then
			-- im Kampf oder in Instanzen nur das kleine Banner, sonst klingelt das ganze Handy
			if c.quiet then t:Show() else ns.OpenPhone() end
		end
		if not incoming then t:Hide() end
		f:Show()
	end)
end
