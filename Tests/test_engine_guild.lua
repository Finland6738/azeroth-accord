-- The new sync engine: which guild this is (Engine/Guild.lua; M28.1, SPEC-29 §10.2). T9 and T10: losses of 5 to 600 seconds of
-- each source, loading screens, a real exit, a change and a return: the right state, and nothing allowed meanwhile.
local function G() return AzerothAccord.Engine.Guild end

local clock, reading, events, g
local GOOD = { inGuild = true, name = "Accord", realm = nil, key = "Realm/Accord", club = 7, me = true }
local function read(over, base)
	local r = {}
	for k, v in pairs(base or GOOD) do r[k] = v end
	for k, v in pairs(over or {}) do if v == "nil" then r[k] = nil else r[k] = v end end
	return r
end
local function new()
	clock, events, reading = 1000, {}, read()
	g = G().New({ read = function() return reading end, clock = function() return clock end,
		told = function(e, key, old) events[#events + 1] = e .. " " .. tostring(key) .. "<" .. tostring(old) end })
end
local function pass(seconds, r)
	if r then reading = r end
	for _ = 1, seconds do clock = clock + 1 g:Look() end
end
local function allowed(want)
	for what, yes in pairs(want) do eq((g:May(what)), yes, what .. " while " .. g:State()) end
end
local ALL = { send = true, take = true, own = true, officer = true, delete = true }
local DOUBT = { send = false, take = false, own = true, officer = false, delete = false }
local NOTHING = { send = false, take = false, own = false, officer = false, delete = false }

local LOST = {
	["no name, in the guild"] = { name = "nil", key = "nil" },
	["no name and no club"] = { name = "nil", key = "nil", club = "nil" },
	["nothing but the guild"] = { name = "nil", key = "nil", club = "nil", me = "nil" },
	["no guild, the club still there"] = { inGuild = false, name = "nil", key = "nil", me = "nil" },
	["no guild, the roster still there"] = { inGuild = false, name = "nil", key = "nil", club = "nil" },
	["the same name, without its realm"] = { key = "Other/Accord", club = "nil" },
}

describe("losses (T9)", function()
	for name, over in pairs(LOST) do
		it(name .. ": for 5, 60 and 600 seconds, nothing is believed and nothing allowed but the own writing", function()
			new()
			pass(3)
			eq(g:State(), "confirmed") allowed(ALL)
			deepEq(events, { "changed Realm/Accord<nil" })
			for _, seconds in ipairs({ 5, 60, 600 }) do
				pass(seconds, read(over))
				eq(g:State(), "uncertain") eq(g:Key(), "Realm/Accord") allowed(DOUBT)
				pass(1, read())
				eq(g:State(), "confirmed") allowed(ALL)
			end
			for _, e in ipairs(events) do falsy(e:find("^changed") and e ~= "changed Realm/Accord<nil", e) end
			eq(g.stats.longest, 600)
		end)
	end

	it("no guild at all: believed only after its whole time in a row", function()
		new()
		pass(3)
		local gone = read({ inGuild = false, name = "nil", key = "nil", club = "nil", me = "nil" })
		for _ = 1, 5 do pass(G().EXIT - 5, gone) eq(g:State(), "uncertain") pass(1, read(LOST["no name, in the guild"])) end   -- it starts again
		pass(1, read())
		eq(g:State(), "confirmed")
		pass(G().EXIT - 5, gone) g:Loading()                         -- a loading screen: again from the start
		pass(G().EXIT - 5, gone) eq(g:State(), "uncertain")
		pass(10, gone) eq(g:State(), "none") allowed(NOTHING)
		eq(events[#events], "changed nil<Realm/Accord")
		pass(500, gone) eq(g.stats.exits, 1)
	end)
end)

describe("exit, change, return (T10)", function()
	local OTHER = { inGuild = true, name = "Keepers", key = "Realm/Keepers", club = 8, me = true }

	it("another guild: after some seconds with the same answer and the own character in its roster", function()
		new()
		pass(3)
		pass(4, read({ me = "nil" }, OTHER)) eq(g:Key(), "Realm/Accord") allowed(DOUBT)
		pass(60, read({ me = false }, OTHER)) eq(g:Key(), "Realm/Accord")
		pass(1, read(nil, OTHER)) eq(g:Key(), "Realm/Keepers") eq(g:State(), "confirmed")
		eq(events[#events], "changed Realm/Keepers<Realm/Accord")
		pass(10, read()) eq(g:Key(), "Realm/Accord", "and back")
	end)

	it("a name that comes for a moment changes nothing", function()
		new()
		pass(3)
		for _ = 1, 10 do pass(3, read(nil, OTHER)) pass(1, read()) end
		eq(g:Key(), "Realm/Accord") eq(g.stats.changes, 1)
	end)

	it("out of a guild and in another, through none", function()
		new()
		pass(3)
		pass(G().EXIT + 2, read({ inGuild = false, name = "nil", key = "nil", club = "nil", me = "nil" }))
		eq(g:State(), "none")
		pass(2, read({ name = "nil", key = "nil" }, OTHER)) eq(g:State(), "unknown") allowed(NOTHING)
		pass(1, read(nil, OTHER)) eq(g:State(), "confirmed") eq(g:Key(), "Realm/Keepers")
	end)

	it("the same guild on another realm is the same one when its club is (connected realms)", function()
		new()
		pass(3)
		pass(100, read({ key = "Second/Accord", realm = "Second" }))
		eq(g:Key(), "Realm/Accord") eq(g:State(), "confirmed")
		pass(100, read({ key = "Second/Accord", realm = "Second", club = 99 }))
		eq(g:Key(), "Second/Accord", "another guild with the same name")
	end)
end)

describe("a login", function()
	it("waits for the name, and refuses everything until then", function()
		new()
		pass(30, read({ name = "nil", key = "nil", club = "nil", me = "nil" }))
		eq(g:State(), "unknown") isNil(g:Key()) allowed(NOTHING)
		eq(g.stats.doubts, 0, "waiting for the first answer is no doubt")
		pass(1, read()) eq(g:State(), "confirmed")
		deepEq(events, { "changed Realm/Accord<nil" })
	end)

	it("of a character without a guild ends in none, once", function()
		new()
		pass(300, read({ inGuild = false, name = "nil", key = "nil", club = "nil", me = "nil" }))
		eq(g:State(), "none") eq(#events, 1)
		contains(g:DebugLine(), "none")
	end)
end)
