-- Tests außerhalb des Spiels: lua5.1 tests/run.lua [Teil des Dateinamens] [Teil/Teile]
-- Alles auf einmal und gleichzeitig: sh tests/alle.sh
local only = arg and arg[1]
if only == "" then only = nil end
local total = arg and arg[2] == "zahl" -- nur zählen, wie viele Tests es gibt
local part, parts = (total and "1/1" or arg and arg[2] or "1/1"):match("^(%d+)/(%d+)$")
part, parts = tonumber(part), tonumber(parts)
local count = 0
local W = assert(loadfile("tests/wow.lua"))()
local Client = assert(loadfile("tests/client.lua"))(W)

local T = {}
local function show(v) return type(v) == "string" and string.format("%q", v) or tostring(v) end
function T.eq(is, want, what) if is ~= want then error((what and what .. ": " or "") .. "ist " .. show(is) .. ", soll " .. show(want), 2) end end
function T.ok(v, what) if not v then error((what or "Bedingung") .. " ist nicht erfüllt", 2) end end
function T.near(is, want, d, what) if type(is) ~= "number" or math.abs(is - want) > d then error((what and what .. ": " or "") .. "ist " .. show(is) .. ", soll " .. show(want) .. " ± " .. d, 2) end end

local files = {}
for f in io.popen("ls tests/t_*.lua"):lines() do if not only or f:find(only, 1, true) then files[#files + 1] = f end end
local good, bad = 0, 0
for _, f in ipairs(files) do
	local set = assert(loadfile(f))(W, Client)
	local names = {}
	for n in pairs(set) do names[#names + 1] = n end
	table.sort(names)
	for _, n in ipairs(names) do
		count = count + 1
		if not total and count % parts == part - 1 then
		math.randomseed(1)
		local begin = os.clock()
		local ok, err = xpcall(function() set[n](T) end, function(e) return debug.traceback(e, 2) end)
		if os.getenv("ZEIT") then print(("ZEIT %6.1f s  %s > %s"):format(os.clock() - begin, f, n)) end
		if ok then good = good + 1 else
			bad = bad + 1
			print("FEHLER " .. f .. " > " .. n .. "\n  " .. tostring(err):gsub("\n", "\n  "))
		end
		end
	end
end
if total then print(count) os.exit(0) end
print(good .. " ok, " .. bad .. " Fehler")
os.exit(bad == 0 and good > 0 and 0 or 1)
