-- Gemeinsames für Tische: ein Handy auf der Seite „Runde", Texte suchen, Knöpfe drücken
local W, Client = ...
local U = {}
function U.one(style)
	local w = W.New() local a = Client.New(w, "Anna", { ui = true }) w:Run(3)
	local o = a.ns.db.opts o.welcomed, o.goldTold, o.style = true, true, style or "nd"
	if a.env.StammtischWelcome then a.env.StammtischWelcome:Hide() end
	a.ns.UI.Restyle() a.ns.OpenPhone("runde") a.ns.UI.GoKey("runde") w:Run(1)
	return w, a, a.ns.UI.RoundView
end
function U.see(c, text, plain) for _, f in ipairs(c.frames) do if f._kind == "font" and f.text ~= "" and f:IsVisible() and (f.text == text or not plain and f.text:find(text, 1, true)) then return f end end end
function U.click(T, c, text)
	local f = U.see(c, text, true) T.ok(f, "zu sehen: " .. text)
	while f and not f.scripts.OnClick do f = f.parent end
	T.ok(f and f.enabled, "anklickbar: " .. text) f.scripts.OnClick(f)
end
function U.wait(T, w, fn, text) for _ = 1, 3000 do if fn() then return end w:Run(0.1) end T.ok(false, "wartet vergeblich: " .. (text or "")) end
return U
