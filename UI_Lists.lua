-- Stammtisch – UI_Lists: Bestenliste und Gildenseite
local _, ns = ...
local UI = ns.UI
local C = UI.C
local W = UI.W

-- Liste mit Mausrad, Zeilen werden wiederverwendet
function UI.Scroller(page, y, h, rowH, make, fill)
	local f = UI.Frame(page, W, h)
	f:SetPoint("TOP", 0, -y)
	f:SetClipsChildren(true)
	local n = math.floor(h / rowH)
	local rows, data, off = {}, {}, 0
	for i = 1, n do
		rows[i] = make(f)
		rows[i]:SetPoint("TOP", 0, -(i - 1) * rowH)
	end
	local track = UI.Tex(f, nil, "OVERLAY", 0, C.white, 0.45)
	track:SetWidth(3)
	local function draw()
		off = math.max(0, math.min(off, #data - n))
		for i, r in ipairs(rows) do
			local d = data[i + off]
			r:SetShown(d ~= nil)
			if d then fill(r, d) end
		end
		track:SetShown(#data > n)
		if #data > n then
			local th = h * n / #data
			track:SetHeight(th)
			track:ClearAllPoints()
			track:SetPoint("TOPRIGHT", -6, -(h - th) * off / (#data - n))
		end
	end
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, d) off = off - d draw() end)
	function f:Data(d) data = d draw() end
	return f
end

---------------------------------------------------------------- Bestenliste
local function buildRank()
	local page = UI.NewPage("rank", "Bestenliste")
	local FILTER, icons = { "all" }, { { icon = "rank" } }
	for i, g in ipairs(ns.GAMES) do FILTER[i + 1] = g icons[i + 1] = { icon = g } end
	local filter = "all"
	local refresh
	local personal = false
	local who = UI.Segment(page, W - 32, 32, { "Gilde", "Meine Bilanz" }, function(i) personal = i == 2 refresh(true) end)
	who:SetPoint("TOP", 0, -56)
	who:Select(1, true)
	local seg = UI.Segment(page, W - 32, 32, icons, function(i) filter = FILTER[i] refresh(true) end)
	seg:SetPoint("TOP", 0, -90)
	seg:Select(1, true)

	-- Podest
	local pod = {}
	local spec = { { 0, 66, UI.hex("ffc845"), UI.hex("c47a14") }, { -88, 48, UI.hex("d5dcea"), UI.hex("8590a8") }, { 88, 36, UI.hex("e39a63"), UI.hex("964f24") } }
	for i, s in ipairs(spec) do
		local f = UI.Frame(page, 82, 150)
		f:SetPoint("BOTTOM", page, "TOP", s[1], -296)
		local block = UI.Frame(f, 82, s[2])
		block:SetPoint("BOTTOM")
		UI.Slice(block, 11, C.white, 1, "BACKGROUND", 0, 0, 0, 0, 0, "panel2")
		f.num = UI.Text(block, i == 1 and 34 or 26, i, s[3], UI.DISPLAY)
		f.num:SetPoint("CENTER", 0, 1)
		f.points = UI.Text(f, 13, "", C.gold, UI.DISPLAY)
		f.points:SetPoint("BOTTOM", block, "TOP", 0, 5)
		f.name = UI.Text(f, 12, "", C.white)
		f.name:SetWidth(84)
		f.name:SetPoint("BOTTOM", block, "TOP", 0, 21)
		f.av = UI.Avatar(f, i == 1 and 46 or 38)
		f.av:SetPoint("BOTTOM", block, "TOP", 0, 38)
		if i == 1 then
			local cr = UI.Tex(f, "i_crown", "OVERLAY", 0, C.gold, 1)
			cr:SetSize(28, 28)
			cr:SetPoint("BOTTOM", f.av, "TOP", 0, -5)
			f.crown = cr
		end
		f.block, f.h = block, s[2]
		pod[i] = f
	end

	local function makeRow(parent)
		local r = UI.Frame(parent, W - 32, 34)
		r.bg = UI.Slice(r, 14, C.black, 0.24)
		r.rank = UI.Text(r, 14, "", C.white, UI.DISPLAY) r.rank:SetWidth(30) r.rank:SetPoint("LEFT", 5, 0)
		r.av = UI.Avatar(r, 24) r.av:SetPoint("LEFT", 36, 0)
		r.name = UI.Text(r, 13, "", C.white, UI.TEXT, "LEFT") r.name:SetWidth(88) r.name:SetPoint("LEFT", 67, 0)
		r.rec = UI.Text(r, 11, "", C.white, UI.TEXT, "RIGHT") r.rec:SetPoint("RIGHT", -54, 0) r.rec:SetAlpha(0.7)
		r.pts = UI.Text(r, 14, "", C.gold, UI.DISPLAY, "RIGHT") r.pts:SetPoint("RIGHT", -12, 0)
		return r
	end
	local function fill(r, e)
		r.rank:SetText(e.rank or "-")
		r.av:Set(e.name, e.class)
		r.name:SetText(ns.Short(e.name)) UI.Fit(r.name, 88, 13)
		r.rec:SetText(e.w .. "-" .. e.d .. "-" .. e.l)
		r.pts:SetText(e.points)
	end
	local list = UI.Scroller(page, 300, 4 * 37, 37, makeRow, fill)
	local mine = makeRow(page)
	mine:SetPoint("TOP", 0, -450)
	mine.bg:Color(C.gold, 1)
	for _, t in ipairs({ mine.rank, mine.name, mine.rec, mine.pts }) do t:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end
	local legend = UI.Text(page, 10, "Siege-Remis-Niederlagen", C.white)
	legend:SetPoint("TOP", 0, -487)
	legend:SetAlpha(0.6)
	local empty = UI.Text(page, 14, "Noch keine gewertete Partie.\nFordere jemanden heraus und\nhol dir den ersten Platz!", C.white)
	empty:SetWordWrap(true)
	empty:SetPoint("TOP", 0, -330)

	-- Persönliche Bilanz: Übersicht oben, darunter die Gegner nach eigener Bilanz sortiert
	local card = UI.Panel(page, W - 32, 122, 20, 0.28)
	card:SetPoint("TOP", 0, -127)
	local mav = UI.Avatar(card, 48)
	mav:SetPoint("TOPLEFT", 14, -12)
	local mname = UI.Text(card, 16, "", C.white, UI.DISPLAY, "LEFT") mname:SetPoint("TOPLEFT", 74, -14) mname:SetWidth(170)
	local mrank = UI.Text(card, 12, "", C.gold, UI.TEXT, "LEFT") mrank:SetPoint("TOPLEFT", 74, -38)
	local cells = {}
	for i, n in ipairs({ "Partien", "Siegquote", "Beste Serie" }) do
		cells[i] = UI.Text(card, 19, "", C.white, UI.DISPLAY) cells[i]:SetPoint("CENTER", card, "TOP", (i - 2) * 82, -80)
		local l = UI.Text(card, 10, n, C.white) l:SetPoint("CENTER", card, "TOP", (i - 2) * 82, -100) l:SetAlpha(0.75)
	end
	local tips = {}
	for i = 1, 2 do
		local t = UI.Panel(page, 124, 44, 16, 0.28)
		t:SetPoint("TOPLEFT", i == 1 and 16 or 148, -254)
		t.k = UI.Text(t, 10, i == 1 and "Lieblingsgegner" or "Angstgegner", C.white) t.k:SetPoint("TOP", 0, -7) t.k:SetAlpha(0.75)
		t.v = UI.Text(t, 13, "", i == 1 and C.green or UI.hex("ff9d8f"), UI.DISPLAY) t.v:SetPoint("BOTTOM", 0, 8) t.v:SetWidth(112)
		tips[i] = t
	end
	local function duelRow(parent)
		local r = UI.Frame(parent, W - 32, 40, "Button")
		UI.Slice(r, 14, C.black, 0.24)
		r.rank = UI.Text(r, 13, "", C.white, UI.DISPLAY) r.rank:SetWidth(24) r.rank:SetPoint("LEFT", 5, 0)
		r.av = UI.Avatar(r, 28) r.av:SetPoint("LEFT", 31, 0)
		r.name = UI.Text(r, 13, "", C.white, UI.TEXT, "LEFT") r.name:SetWidth(112) r.name:SetPoint("LEFT", 66, 7)
		r.sub = UI.Text(r, 10, "", C.white, UI.TEXT, "LEFT") r.sub:SetPoint("LEFT", 66, -8) r.sub:SetAlpha(0.7)
		r.rec = UI.Text(r, 14, "", C.gold, UI.DISPLAY, "RIGHT") r.rec:SetPoint("RIGHT", -12, 6)
		r.track = UI.Tex(r, nil, "ARTWORK", 0, UI.hex("e2574f"), 1) r.track:SetSize(58, 4) r.track:SetPoint("RIGHT", -12, -9)
		r.bar = UI.Tex(r, nil, "ARTWORK", 1, C.green, 1) r.bar:SetPoint("LEFT", r.track, "LEFT", 0, 0) r.bar:SetHeight(4)
		r:SetScript("OnClick", function() ns.Sound("tap") UI.OpenChat(r.peer) end)
		return r
	end
	local duels = UI.Scroller(page, 306, 4 * 45, 45, duelRow, function(r, e)
		r.peer = e.name
		r.rank:SetText(e.rank)
		r.av:Set(e.name, e.class)
		r.name:SetText(ns.Long(e.name)) UI.Fit(r.name, 112, 13)
		r.rec:SetText(e.w .. "-" .. e.d .. "-" .. e.l)
		r.sub:SetText(e.s > 1 and e.s .. " Siege in Folge" or e.s < -1 and -e.s .. " Niederlagen in Folge" or e.n == 1 and "1 Partie" or e.n .. " Partien")
		r.bar:SetWidth(math.max(0.1, 58 * (e.w + e.d / 2) / e.n))
	end)
	local none = UI.Text(page, 13, "Hier steht bald deine Bilanz\ngegen jeden einzelnen Gegner.", C.white)
	none:SetWordWrap(true)
	none:SetPoint("TOP", 0, -370)

	refresh = function(animate)
		for _, o in ipairs(pod) do o:SetShown(not personal) end
		for _, o in ipairs({ list, mine }) do o:SetShown(not personal) end
		for _, o in ipairs({ card, tips[1], tips[2], duels }) do o:SetShown(personal) end
		legend:SetShown(not personal)
		empty:Hide() none:Hide()
		if personal then
			local l = ns.PersonalRanking(filter)
			local w, d, n = 0, 0, 0
			for _, e in ipairs(l) do w, d, n = w + e.w, d + e.d, n + e.n end
			local rank, best, points
			for _, e in ipairs(ns.Ranking(filter)) do if ns.IsMe(e.name) then rank, best, points = e.rank, e.s, e.points end end
			mav:Set(ns.me, ns.myClass)
			mname:SetText(ns.Long(ns.me)) UI.Fit(mname, 172, 16, UI.DISPLAY)
			mrank:SetText((ns.GAME_NAME[filter] or "Alle Spiele") .. (rank and ": Platz " .. rank .. ", " .. points or "")) UI.Fit(mrank, 172, 12)
			cells[1]:SetText(n)
			cells[2]:SetText(n > 0 and math.floor((w + d / 2) / n * 100 + 0.5) .. "%" or "-")
			cells[3]:SetText(best or 0)
			local top, low = l[1], l[#l]
			tips[1].v:SetText(top and top.diff > 0 and ns.Short(top.name) or "-")
			tips[2].v:SetText(low and low.diff < 0 and ns.Short(low.name) or "-")
			duels:Data(l)
			none:SetShown(#l == 0)
			return
		end
		legend:SetText((ns.GAME_NAME[filter] or "Alle Spiele") .. ": Siege-Remis-Niederlagen")
		local r = ns.Ranking(filter)
		local me
		for _, e in ipairs(r) do if ns.IsMe(e.name) then me = e end end
		for i, f in ipairs(pod) do
			local e = r[i]
			f.name:SetText(e and ns.Short(e.name) or "frei") UI.Fit(f.name, 84, 12)
			f.name:SetAlpha(e and 1 or 0.5)
			f.points:SetText(e and e.points or "")
			f.av:SetShown(e ~= nil)
			if f.crown then f.crown:SetShown(e ~= nil) end
			if e then f.av:Set(e.name, e.class) end
			if animate then
				UI.Tween("pod" .. i, 0.45, 0.35, 1, function(v) f.block:SetHeight(f.h * v) end, "back", nil, (3 - i) * 0.07)
			end
		end
		local rest = {}
		for i = 4, #r do rest[#rest + 1] = r[i] end
		list:Data(rest)
		empty:SetShown(#r == 0)
		fill(mine, me or { rank = "-", name = ns.me, class = ns.myClass, w = 0, d = 0, l = 0, points = 1000 })
	end
	function page:OnOpen() refresh(true) end
	ns.On("RECORDS", function() if page:IsVisible() then refresh() end end)
	refresh()
end

---------------------------------------------------------------- Startbildschirm mit den Spielen
local function buildHub()
	local page = UI.NewPage("hub", "Spiele")
	local H, GAP = 72, 6
	-- Runden für mehr als zwei stehen quer über den anderen
	local top = UI.Frame(page, W - 32, 44, "Button") top:SetPoint("TOPLEFT", 16, -50)
	local tf = UI.Frame(top, W - 32, 44) tf:SetPoint("TOP")
	UI.Slice(tf, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
	local tg = UI.Tex(tf, "glow", "BORDER", 0, C.gold, 0.3) tg:SetBlendMode("ADD") tg:SetSize(280, 70) tg:SetPoint("CENTER")
	UI.OnStyle(function(s) tg:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], s.flat and 0 or 0.3) end)
	for k, id in ipairs({ "d6", "d5" }) do local p = UI.Piece(tf, 26, id) p:SetPoint("LEFT", 12 + (k - 1) * 28, 0) end
	UI.Text(tf, 13.5, "Runde mit Gruppe oder Gilde", C.title, nil, "LEFT"):SetPoint("LEFT", 74, 8)
	local ts = UI.Text(tf, 10.5, "", C.white, nil, "LEFT") ts:SetPoint("LEFT", 74, -9)
	top:SetScript("OnMouseDown", function() tf:SetPoint("TOP", 0, -3) end)
	top:SetScript("OnMouseUp", function() tf:SetPoint("TOP", 0, 0) end)
	top:SetScript("OnLeave", function() tf:SetPoint("TOP", 0, 0) end)
	top:SetScript("OnClick", function() ns.Sound("tap") UI.GoKey("runde") end)
	local function round()
		local r = ns.round
		ts:SetText(not r and "Für 2 bis 20 Leute" or r.state == "over" and "Ergebnis ansehen" or ns.RoundMine() and "Du bist dran" or r.state == "play" and "Läuft" or "Wartet auf Mitspieler")
	end
	ns.On("ROUND", round) round()
	local tiles = {}
	local tilesOf = {}
	for i, g in ipairs(ns.PLAY) do tilesOf[i] = g end
	tilesOf[#tilesOf + 1] = "zufall"
	for i, g in ipairs(tilesOf) do
		local wide = false
		local TW, TH = 81, H
		local b = UI.Frame(page, TW, TH, "Button")
		if wide then b:SetPoint("TOPLEFT", 16, -56)
		else b:SetPoint("TOPLEFT", 16 + ((i - 1) % 3) * (TW + 6.5), -101 - math.floor((i - 1) / 3) * (TH + GAP)) end
		local face = UI.Frame(b, TW, TH)
		face:SetPoint("TOP")
		UI.Slice(face, 11, C.white, 1, "BACKGROUND", 1, 0, 0, 0, 0, "panel2")
		local glow = UI.Tex(face, "glow", "BORDER", 0, C.white, 0.35)
		glow:SetBlendMode("ADD")
		UI.OnStyle(function(s) glow:SetVertexColor(s.glow[1], s.glow[2], s.glow[3], s.flat and 0 or 0.38) end)
		glow:SetSize(72, 72)
		glow:SetPoint("CENTER", wide and 62 or 0, 10)
		local art = {}
		local list = UI.PROPS[g] or { "zufall" }
		for k, id in ipairs(list) do
			local z = #list > 2 and 23 or #list == 1 and 36 or 31
			local t = UI.Piece(face, z, id)
			t:SetPoint("CENTER", (k - (#list + 1) / 2) * (z + (#list > 2 and 1 or 3)), 10)
			art[k] = { t = t, z = z }
		end
		local name = UI.Text(face, 11, ns.GAME_NAME[g] or "Zufall", C.title)
		if (ns.GAME_NAME[g] or ""):find(" ") then name:SetWordWrap(true) name:SetWidth(TW - 8) else UI.Fit(name, TW - 8, 11) end
		name:SetPoint("CENTER", face, "BOTTOM", 0, 15)
		local pill = UI.Tag(b, 60, 22, 11)
		pill:SetPoint("TOP", 0, 8)
		pill:SetFrameLevel(face:GetFrameLevel() + 8)
		local function zoom(v) for _, a in ipairs(art) do a.t:SetSize(a.z * v, a.z * v) end end
		b:SetScript("OnEnter", function() UI.Tween("hub" .. i, 0.2, 1, 1.12, zoom, "back") end)
		b:SetScript("OnLeave", function() UI.Tween("hub" .. i, 0.2, 1.12, 1, zoom) face:SetPoint("TOP", 0, 0) end)
		b:SetScript("OnMouseDown", function() face:SetPoint("TOP", 0, -4) end)
		b:SetScript("OnMouseUp", function() face:SetPoint("TOP", 0, 0) end)
		b:SetScript("OnClick", function() ns.Sound("tap") UI.GoKey(g == "zufall" and ns.PLAY[math.random(#ns.PLAY)] or g) end)
		if g == "zufall" then pill:Hide() else tiles[g] = pill end
	end
	local function refresh()
		for g, p in pairs(tiles) do
			local m = ns.matches[g]
			local t = m and (m.state == "over" and "Ergebnis" or ns.MyTurn(m) and "Du bist dran" or "Läuft") or ns.pending[g] and "Sucht ..."
			p:SetShown(t and true or false)
			if t then
				p.t:SetText(t)
				p:SetWidth(p.t:GetStringWidth() + 18)
				local c = m and ns.MyTurn(m) and C.gold or C.text
				p.t:SetTextColor(c[1], c[2], c[3], 1)
			end
		end
	end
	ns.On("MATCH", refresh)
	refresh()
end

function UI.BuildLists()
	buildHub()
	buildRank()
end
