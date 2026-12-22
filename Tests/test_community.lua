-- The community switches of M15 (M15.2; SPEC-19 §2, §10.2; SPEC-10 Q66, Q75): the record "G" of the set `community`
-- (officers only, unknown names ignored), the player's switches, Community.On, a feature's set that leaves the sync, the
-- summary `cm` / `cmb` of its own, the BHELLO of a large guild, a client without the set, and the switch `community`.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function C() return AzerothAccord.Community end

local ME = "Player-1-0000A001"
local OFF, BOB = "Player-1-000000FF", "Player-1-00000B0B"
local NAME = { [OFF] = "Officer", [BOB] = "Bob" }

local function setup(myRank, features)
	return function(M)
		M.features = features or { community = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
		} }
	end
end

local function now() return GetServerTime() end

local function g(author, off, rev)
	return { id = "G", author = author, rev = rev or 1, time = now(), off = off }
end

local function accept(rec, sender) return S():Accept("community", rec, { sender = NAME[sender or rec.author], dist = "GUILD" }) end

local function sends()
	local sent, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		sent[#sent + 1] = msg
		return original(self, dist, msg, opts)
	end
	return sent, function(t)
		for i = #sent, 1, -1 do if sent[i].t == t then return sent[i] end end
	end
end

---------------------------------------------------------------------------------------------------------------------
describe("the guild's switches (SPEC-19 §2.2)", function()
	before_boot(setup())

	it("are written and passed on by officers only", function()
		local ok, why = accept(g(BOB, { "rares" }))
		eq(ok, false)
		eq(why, "authority")
		eq(select(2, C():SetGuild("rares", false)), "authority")
		truthy(C().GuildOn("rares"))
		truthy(accept(g(OFF, { "rares" })))
		falsy(C().GuildOn("rares"))
		truthy(C().GuildOn("bingo"))
	end)

	it("keep and ignore a name they do not know, and refuse a bad shape", function()
		truthy(accept(g(OFF, { "bingo", "karaoke" })))
		truthy(C().GuildOn("rares"))
		falsy(C().GuildOn("bingo"))
		falsy(C().GuildOn("karaoke"), "unknown to this client")
		eq(select(2, accept(g(OFF, { "Rares" }, 2))), "owner")
		eq(select(2, accept(g(OFF, "rares", 2))), "owner")
		local r = g(OFF, nil, 2)
		r.extra = 1
		eq(select(2, accept(r)), "owner")
		r = g(OFF, nil, 2)
		r.id = "X"
		eq(select(2, accept(r)), "owner")
		truthy(accept(g(OFF, nil, 2)), "no off: everything on")
		truthy(C().GuildOn("bingo"))
	end)

	it("leave the member no switch of a feature, but the rare sightings and the bingo results (ADR 0031)", function()
		for _, f in ipairs({ "legacy", "bingo", "quiz", "santa", "builds" }) do
			eq(C():SetMe(f, false), false, f)
			C().Book().me[f] = false      -- saved by an earlier version: ignored, not deleted
			truthy(C().Me(f), f); truthy(C().On(f), f)
			eq(C().Book().me[f], false, f)
		end
		falsy(C().Me("bingoShare")); falsy(C().Me("raresAuto"))
		local rows = {}
		for feature, list in pairs(A().CommunitySettings.PLAYER) do
			for _, row in ipairs(list) do rows[#rows + 1] = feature .. "." .. row.key end
		end
		table.sort(rows)
		deepEq(rows, { "bingo.bingoShare", "rares.rares", "rares.raresAuto" })
		eq(#Mock.errors, 0)
	end)

	it("decide with the player's: rare sightings are opt-in, the others are not", function()
		falsy(C().On("rares"))
		truthy(C().On("legacy"))
		truthy(C():SetMe("rares", true))
		truthy(C().On("rares"))
		truthy(accept(g(OFF, { "rares" })))
		falsy(C().On("rares"))
		falsy(C().On("karaoke"))
		eq(C():SetMe("karaoke", true), false)
		eq(#Mock.errors, 0)
	end)

	it("a feature switched off leaves the sync of its set, and comes back", function()
		-- the sets of the later steps of M15 say `active`: here one like them
		local Sy = A().Sync
		S().SETS.testfeature = { feature = "community", active = function() return C().On("rares") end, maxBytes = 128,
			summary = "community" }
		falsy(S().IsActive("testfeature"))
		local rec = { id = "x", author = OFF, rev = 1, time = now() }
		eq(select(2, S():Accept("testfeature", rec, { sender = "Officer", dist = "GUILD" })), "set")
		eq(S():Put("testfeature", "x", {}), nil)
		truthy(C():SetMe("rares", true))
		truthy(S().IsActive("testfeature"))
		-- an invented set has no number on the wire of the new engine: there a real one says the same (Tests/test_legacy.lua, "switched off")
		if not Mock.engine then truthy(S():Accept("testfeature", rec, { sender = "Officer", dist = "GUILD" })) end
		S().SETS.testfeature = nil
	end)
end)

describe("an officer", function()
	before_boot(setup(1))

	it("switches a feature off for the guild from Settings", function()
		truthy(A().Shell:OpenView("settings:community"))
		Mock.Advance(1)
		local page = A().CommunitySettings.frame.communityWidgets
		truthy(page.guildCard:IsShown())
		truthy(page.guild.rares:GetChecked())
		page.guild.rares:Click()
		falsy(C().GuildOn("rares"))
		deepEq(S():Get("community", "G").off, { "rares" })
		truthy(page.guildOff.rares:IsShown())
		truthy(C():SetGuild("rares", true))
		isNil(S():Get("community", "G").off)
		eq(S():Get("community", "G").rev, 2)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the summary of the community switches (SPEC-19 §10.2)", function()
	before_boot(setup(1))

end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch community off", function()
	before_boot(setup(1, { community = false }))

	it("shows, writes, takes and sends nothing of it", function()
		falsy(A().Features.On("community"))
		falsy(S().IsActive("community"))
		eq(select(2, accept(g(OFF, { "rares" }))), "set")
		eq(select(2, C():SetGuild("rares", false)), "off")
		eq(C():SetMe("rares", true), false)
		falsy(C().On("rares"))
		falsy(C().On("legacy"))
		falsy(A().Shell.Visible(A().Shell.views.rares))
		for _, p in ipairs(A().SettingsView.Pages()) do truthy(p.id ~= "community") end
		for _, s in ipairs(A().ShareModel.Describe()) do truthy(s.id ~= "rares") end
		for _, def in ipairs(A().SettingsModel.NoticeModules()) do truthy(def.id ~= "rares") end
		Mock.Slash("/accord rares")
		contains(table.concat(Mock.PlainOutput(), "\n"), "rares")
		falsy(A().Diagnostics.Report():find("Rare sightings", 1, true))
		Mock.creatures.Set("target", { id = 1, name = "Scargil", class = "rare" })
		Mock.Fire("PLAYER_TARGET_CHANGED")
		eq(#A().Rares:PendingList(), 0)
		eq(select(2, A().Rares:Receive({}, "Bob", "WHISPER")), "off")
		local sent = sends()
		Mock.Advance(400)
		for _, m in ipairs(sent) do truthy(m.t ~= "RARE") end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the guild's switches between clients", function()
	it("reach the guild, also one that was away, and a client without the set is left as before", function()
		local sim = Sim.new{ clients = 5, officers = { 1 }, offline = { 3 }, accounts = true, seed = 153,
			setup = function(M, i) M.features = { community = i ~= 4 } end }
		sim:advance(120)
		truthy(sim:client(1):addon().Community:SetGuild("rares", false))
		sim:advance(60)
		for _, j in ipairs({ 2, 5 }) do falsy(sim:client(j):addon().Community.GuildOn("rares"), "client " .. j) end
		sim:client(3):login()
		truthy(sim:advanceUntil(function() return not sim:client(3):addon().Community.GuildOn("rares") end, 25 * 60), "the one away")
		sim:advance(1300)
		local old = sim:client(4):addon()
		eq(old.Store:Count("community"), 0)
		for i = 1, 5 do
			eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i)
		end
	end)
end)
