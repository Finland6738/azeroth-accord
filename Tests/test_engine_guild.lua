-- The new sync engine: which guild this is (Engine/Guild.lua; M28.1, SPEC-29 §10.2). T9 and T10: losses of 5 to 600 seconds of
-- each source, loading screens, a real exit, a change and a return: the right state, and nothing allowed meanwhile.
local function G() return AzerothAccord.Engine.Guild end

local clock, reading, events, g
local GOOD = { inGuild = true, name = "Realm/Accord", key = "#7", me = true }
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
	["no name, in the guild"] = { name = "nil" },
	["no name and no number"] = { name = "nil", key = "nil" },
	["nothing but the guild"] = { name = "nil", key = "nil", me = "nil" },
	["no guild, the number still there"] = { inGuild = false, name = "nil", me = "nil" },
	["no guild, the roster still there"] = { inGuild = false, name = "nil", key = "nil" },
	["the same name, without its realm and without a number"] = { name = "Other/Accord", key = "nil" },
	["another name, and no number"] = { name = "Realm/Keepers", key = "nil" },
}

describe("losses (T9)", function()
	for name, over in pairs(LOST) do
		it(name .. ": for 5, 60 and 600 seconds, nothing is believed and nothing allowed but the own writing", function()
			new()
			pass(3)
			eq(g:State(), "confirmed") allowed(ALL)
			deepEq(events, { "changed #7<nil" })
			for _, seconds in ipairs({ 5, 60, 600 }) do
				pass(seconds, read(over))
				eq(g:State(), "uncertain") eq(g:Key(), "#7") allowed(DOUBT)
				pass(1, read())
				eq(g:State(), "confirmed") allowed(ALL)
			end
			for _, e in ipairs(events) do falsy(e:find("^changed") and e ~= "changed #7<nil", e) end
			eq(g.stats.longest, 600)
		end)
	end

	it("no guild at all: believed only after its whole time in a row", function()
		new()
		pass(3)
		local gone = read({ inGuild = false, name = "nil", key = "nil", me = "nil" })
		for _ = 1, 5 do pass(G().EXIT - 5, gone) eq(g:State(), "uncertain") pass(1, read(LOST["no name, in the guild"])) end   -- it starts again
		pass(1, read())
		eq(g:State(), "confirmed")
		pass(G().EXIT - 5, gone) g:Loading()                         -- a loading screen: again from the start
		pass(G().EXIT - 5, gone) eq(g:State(), "uncertain")
		pass(10, gone) eq(g:State(), "none") allowed(NOTHING)
		eq(events[#events], "changed nil<#7")
		pass(500, gone) eq(g.stats.exits, 1)
	end)
end)

describe("exit, change, return (T10)", function()
	local OTHER = { inGuild = true, name = "Realm/Keepers", key = "#8", me = true }

	it("another guild: after some seconds with the same answer and the own character in its roster", function()
		new()
		pass(3)
		pass(4, read({ me = "nil" }, OTHER)) eq(g:Key(), "#7") allowed(DOUBT)
		pass(60, read({ me = false }, OTHER)) eq(g:Key(), "#7")
		pass(1, read(nil, OTHER)) eq(g:Key(), "#8") eq(g:State(), "confirmed")
		eq(events[#events], "changed #8<#7")
		pass(10, read()) eq(g:Key(), "#7", "and back")
	end)

	it("a name that comes for a moment changes nothing", function()
		new()
		pass(3)
		for _ = 1, 10 do pass(3, read(nil, OTHER)) pass(1, read()) end
		eq(g:Key(), "#7") eq(g.stats.changes, 1)
	end)

	it("out of a guild and in another, through none", function()
		new()
		pass(3)
		pass(G().EXIT + 2, read({ inGuild = false, name = "nil", key = "nil", me = "nil" }))
		eq(g:State(), "none")
		pass(2, read({ name = "nil" }, OTHER)) eq(g:State(), "unknown") allowed(NOTHING)
		pass(1, read(nil, OTHER)) eq(g:State(), "confirmed") eq(g:Key(), "#8")
	end)

	it("the same guild on another realm is the same one, with the name it had (connected realms); another number is another guild", function()
		new()
		pass(3)
		pass(100, read({ name = "Second/Accord" }))
		eq(g:Key(), "#7") eq(g:State(), "confirmed") eq(g.name, "Realm/Accord")
		pass(4, read({ key = "#99" })) eq(g:Key(), "#7") allowed(DOUBT)
		pass(2, read({ key = "#99" }))
		eq(g:Key(), "#99", "closed and founded again: the same name is not the same guild")
	end)
end)

describe("a guild that changes name (M31.8)", function()
	local NEW = { name = "Realm/Keepers" }

	it("is the same one with a new name after some seconds, and is told once", function()
		new()
		pass(3)
		pass(4, read(NEW)) eq(g.name, "Realm/Accord") allowed(DOUBT)
		pass(2, read(NEW)) eq(g.name, "Realm/Keepers") eq(g:Key(), "#7") allowed(ALL)
		pass(30, read(NEW))
		pass(6, read({ name = "Realm/Third" })) eq(g.name, "Realm/Third", "twice in a row")
		pass(6, read()) eq(g.name, "Realm/Accord", "and back: the refund")
		deepEq(events, { "changed #7<nil", "renamed #7<#7", "renamed #7<#7", "renamed #7<#7" })
		eq(g.stats.renamed, 3) eq(g.stats.changes, 1)
	end)

	it("a new name for a moment, or without the own character in the roster, is nothing", function()
		new()
		pass(3)
		for _ = 1, 10 do pass(3, read(NEW)) pass(1, read()) end
		pass(100, read({ name = "Realm/Keepers", me = false })) eq(g.name, "Realm/Accord") allowed(DOUBT)
		pass(1, read()) allowed(ALL) eq(g.stats.renamed, 0)
	end)

	it("who leaves for another guild is not a renamed guild, also while the old number is still given", function()
		new()
		pass(3)
		pass(40, read({ name = "Realm/Keepers", torn = true })) eq(g.name, "Realm/Accord") allowed(DOUBT)   -- the client gives two names at once
		pass(6, read({ name = "Realm/Keepers", key = "#8" })) eq(g:Key(), "#8")
		eq(g.stats.renamed, 0) eq(events[#events], "changed #8<#7")
	end)
end)

describe("a login", function()
	it("waits for the name, and refuses everything until then", function()
		new()
		pass(30, read({ name = "nil", key = "nil", club = "nil", me = "nil" }))
		eq(g:State(), "unknown") isNil(g:Key()) allowed(NOTHING)
		eq(g.stats.doubts, 0, "waiting for the first answer is no doubt")
		pass(1, read()) eq(g:State(), "confirmed")
		deepEq(events, { "changed #7<nil" })
	end)

	it("without the number waits a minute, then believes the one that the guild of this name had here last", function()
		new()
		pass(100, read({ key = "nil" })) eq(g:State(), "unknown") allowed(NOTHING)
		new()
		pass(55, read({ key = "nil", kept = "#7" })) eq(g:State(), "unknown")
		pass(10, read({ key = "nil", kept = "#7" })) eq(g:State(), "confirmed") eq(g:Key(), "#7")
		pass(6, read({ key = "#99" })) eq(g:Key(), "#99", "the number came, and it is another guild's")
		new()
		pass(3, read({ key = "nil", kept = "#7" })) pass(1, read()) eq(g:State(), "confirmed")
	end)

	it("with two names at once waits a minute", function()
		new()
		pass(55, read({ torn = true })) eq(g:State(), "unknown")
		pass(1, read()) eq(g:State(), "confirmed")
		new()
		pass(65, read({ torn = true })) eq(g:State(), "confirmed")
	end)

	it("of a character without a guild ends in none, once", function()
		new()
		pass(300, read({ inGuild = false, name = "nil", key = "nil", me = "nil" }))
		eq(g:State(), "none") eq(#events, 1)
		contains(g:DebugLine(), "none")
	end)
end)
