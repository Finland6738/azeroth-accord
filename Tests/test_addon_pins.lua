-- The pinned addons (SPEC-13 §8.8, ADR 0033): who writes the list, the record's rules and trust, who lacks a pinned
-- addon, the officers' request (APIN) and its notice, the whisper typed in the chat box, the sync summary of its own and
-- the Guild addons view.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function P() return AzerothAccord.AddonPins end
local function View() return AzerothAccord.GuildAddonsView end
local function Shell() return AzerothAccord.Shell end
local function click(b) Mock.RunScript(b, "OnClick") end

local ME, BOB, ANN, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000A44", "Player-1-00000C0C"

local function setup(rank, actions)
	return function(Mk)
		Mk.features = { census = true, actions = actions == true }
		Mk.guild.Set{ name = "Accord", myRank = rank, members = {
			{ name = "Bob", level = 30, class = "MAGE", rank = 3, guid = BOB, online = true },
			{ name = "Ann", level = 60, class = "PRIEST", rank = 3, guid = ANN, online = false },
			{ name = "Boss", level = 60, class = "PRIEST", rank = 1, guid = OFF, online = true },
		} }
		Mk.addons.Questie = { loaded = true, version = "9.1.0" }
	end
end

local function capture()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		out[#out + 1] = { dist = dist, msg = msg, target = opts and opts.target }
		return original(self, dist, msg, opts)
	end
	return out
end

local function ofType(list, t)
	local out = {}
	for _, e in ipairs(list) do if e.msg.t == t then out[#out + 1] = e end end
	return out
end

local function census(id, entries)
	eq(S():Receive("addons", { { id = id, author = id, rev = 1, time = GetServerTime(), l = entries } },
		({ [BOB] = "Bob", [ANN] = "Ann", [OFF] = "Boss" })[id], "GUILD"), 1)
	Mock.Advance(2)
end

local function pins(entries, author, rev)
	return { id = "pins", author = author or OFF, rev = rev or 1, time = GetServerTime(), l = entries }
end

describe("the pinned addons: an officer", function()
	before_boot(setup(1))

	it("pins and unpins; the list is one record, sorted, with the title kept", function()
		truthy(P().CanPin())
		truthy(P():Set("Zeta", true, "|cff00ff00Zeta Bars|r"))
		truthy(P():Set("Alpha", true))
		deepEq(P():List(), { { folder = "Alpha" }, { folder = "Zeta", title = "Zeta Bars" } })
		eq(S():Get("addonpins", "pins").rev, 2)
		truthy(P():Set("Alpha", true), "pinned already: nothing written")
		eq(S():Get("addonpins", "pins").rev, 2)
		truthy(P():Set("Zeta", false))
		deepEq(P():List(), { { folder = "Alpha" } })
		eq(select(2, P():Set("Blizzard_X", true)), "folder")
		eq(#Mock.errors, 0)
	end)

	it("pins at most twenty, and drops the titles when they do not fit", function()
		for i = 1, P().MAX do truthy(P():Set(("Addon%02d%s"):format(i, string.rep("x", 55)), true, string.rep("é", 48)), i) end
		eq(select(2, P():Set("OneMore", true)), "full")
		eq(#P():List(), P().MAX)
		isNil(P():List()[1].title)
		eq(#Mock.errors, 0)
	end)

	it("keeps a summary of its own, so an older client compares the same", function()
		eq(S().SummaryKind("addonpins"), "pins")
		truthy(P():Set("Questie", true))
		local sent = capture()
		A().Sync:SendHello()
		local hello = ofType(sent, "HELLO")[1].msg
		eq(#hello.pn, A().Sync.ENTRY)
		eq(#hello.c, 0, "nothing of it in the census's summary")
		eq(#Mock.errors, 0)
	end)

	it("sends no summary field while nothing is pinned", function()
		local sent = capture()
		A().Sync:SendHello()
		isNil(ofType(sent, "HELLO")[1].msg.pn)
		eq(#Mock.errors, 0)
	end)

	it("lists who lacks a pinned addon, the online ones first, and asks them once a day", function()
		census(BOB, { { "Details" } })
		census(ANN, { { "Details" } })
		census(OFF, { { "Questie" } })
		truthy(P():Set("Questie", true))
		local m = P():Missing("Questie")
		eq(#m, 2)
		eq(m[1].name, "Bob"); truthy(m[1].online); eq(m[2].name, "Ann"); falsy(m[2].online)
		eq(select(2, P():Ask("Questie", m[2].account)), "offline")
		local sent = capture()
		eq(P():AskAll("Questie"), 1, "only who is online")
		Mock.Advance(1)
		local apin = ofType(sent, "APIN")[1]
		eq(apin.dist, "WHISPER"); eq(apin.target, "Bob"); eq(apin.msg.f, "Questie")
		eq(P():AskAll("Questie"), 0)
		eq(select(2, P():Ask("Questie", m[1].account)), "asked")
		notNil(P():Missing("Questie")[1].asked)
		Mock.Advance(P().EVERY + 1)
		truthy(P():Ask("Questie", m[1].account))
		eq(select(2, P():Ask("Details", m[1].account)), "pin", "only a pinned addon is asked for")
		eq(#Mock.errors, 0)
	end)

	it("opens the chat box with the whisper typed in, and sends nothing", function()
		truthy(P():Set("Questie", true, "Quest Helper"))
		local opened
		A().Compat.Chat.OpenWhisper = function(name, text) opened = { name, text } return true end
		local sent = capture()
		truthy(P():Whisper("Bob", "Questie"))
		deepEq(opened, { "Bob", "Our guild asks everyone to have the addon Quest Helper. Could you install it?" })
		eq(#sent, 0)
		eq(#Mock.errors, 0)
	end)

	it("shows the pinned ones on top, the star, and the two tabs with Notify and Whisper", function()
		census(BOB, { { "Details", "1", "Details! Damage Meter" }, { "Bagnon" } })
		census(ANN, { { "Details" }, { "Bagnon" } })
		census(OFF, { { "Questie" } })
		truthy(P():Set("Gone", true, "Gone Addon"))
		truthy(P():Set("Questie", true))
		truthy(Shell():OpenView("addons"))
		Mock.Advance(2)
		local f = View().frame
		f:SetSize(900, 600)
		View():Redraw()
		local shown = {}
		for i, r in ipairs(f.table:GetData()) do shown[i] = r.folder end
		eq(shown[1] == "Questie" or shown[1] == "Gone", true)
		eq(shown[2] == "Questie" or shown[2] == "Gone", true)
		contains(f.sentence:GetText(), "Pinned for the guild: 2.")
		View():Choose("Questie")
		truthy(f.detail.tabs:IsShown()); truthy(f.detail.table:IsShown()); falsy(f.detail.missing:IsShown())
		click(f.detail.tabs.buttons[2])
		truthy(f.detail.missing:IsShown()); falsy(f.detail.table:IsShown())
		eq(f.detail.all:GetLabel(), "Notify all online (1)")
		local r = f.detail.missing:VisibleRows()[1]
		eq(r.data.name, "Bob")
		local sent = capture()
		click(r.ask)
		Mock.Advance(1)
		eq(#ofType(sent, "APIN"), 1)
		falsy(f.detail.all:IsEnabled())
		falsy(f.detail.missing:VisibleRows()[1].ask:IsShown())
		contains(f.detail.missing:VisibleRows()[1].asked:GetText(), "Notified")
		View():Choose("Bagnon")
		falsy(f.detail.tabs:IsShown(), "no tabs without a pin")
		local row
		for _, line in ipairs(f.table:VisibleRows()) do if line.data.folder == "Bagnon" then row = line end end
		truthy(row.star:IsShown())
		click(row.star)
		truthy(P():IsPinned("Bagnon"))
		eq(#Mock.errors, 0)
	end)
end)

describe("the pinned addons: a member", function()
	before_boot(setup(3, true))

	local function receive(entries)
		eq(S():Receive("addonpins", { pins(entries) }, "Boss", "GUILD"), 1)
		Mock.Advance(2)
	end

	local function notices()
		local out = {}
		for _, e in ipairs(A().Notify:Entries()) do if e.module == "addons" then out[#out + 1] = e end end
		return out
	end

	it("cannot write the list, and takes it only from an officer", function()
		falsy(P().CanPin())
		eq(select(2, P():Set("Questie", true)), "officer")
		eq(S():Receive("addonpins", { pins({ { "Details" } }, BOB) }, "Bob", "GUILD"), 0)
		eq(S():Receive("addonpins", { pins({ { "Details" } }) }, "Bob", "GUILD"), 0, "no relay by a member")
		for _, bad in ipairs({ { { "A" }, { "A" } }, { { "Blizzard_X" } }, { { "A", "t", "more" } }, { x = { "A" } } }) do
			eq(S():Receive("addonpins", { pins(bad) }, "Boss", "GUILD"), 0)
		end
		receive({ { "Details" } })
		deepEq(P():List(), { { folder = "Details" } })
		eq(#Mock.errors, 0)
	end)

	it("sees the stars without a button and what it lacks", function()
		receive({ { "Details", "Details! Damage Meter" }, { "Questie" } })
		truthy(Shell():OpenView("addons"))
		Mock.Advance(2)
		local f = View().frame
		f:SetSize(900, 600)
		View():Redraw()
		local byFolder = {}
		for _, line in ipairs(f.table:VisibleRows()) do byFolder[line.data.folder] = line end
		truthy(byFolder.Details.data.missing); falsy(byFolder.Questie.data.missing, "loaded here")
		truthy(byFolder.Details.mark:IsShown()); falsy(byFolder.Details.star:IsShown())
		View():Choose("Details")
		falsy(f.detail.tabs:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("hears an officer's request once a day, only for a pinned addon it lacks", function()
		receive({ { "Details", "Details! Damage Meter" }, { "Questie" } })
		falsy(P():OnAsk({ t = "APIN", f = "Details" }, "Bob", "WHISPER"), "not an officer")
		falsy(P():OnAsk({ t = "APIN", f = "Details" }, "Boss", "GUILD"))
		falsy(P():OnAsk({ t = "APIN", f = "Bagnon" }, "Boss", "WHISPER"), "not pinned")
		falsy(P():OnAsk({ t = "APIN", f = "Questie" }, "Boss", "WHISPER"), "loaded")
		eq(#notices(), 0)
		A().Bus:Emit("NET_MESSAGE", { t = "APIN", f = "Details" }, "Boss", "WHISPER")
		eq(#notices(), 1)
		eq(A().Notify.Text(notices()[1]), "Boss asks you to install Details! Damage Meter")
		falsy(P():OnAsk({ t = "APIN", f = "Details" }, "Boss", "WHISPER"))
		eq(#Mock.errors, 0)
	end)
end)

describe("the pinned addons between clients", function()
	it("reach everyone, also who logs in later", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, offline = { 3 },
			setup = function(Mk) Mk.features = { census = true } end, latency = { 0.05, 0.3 }, seed = 7 }
		sim:advance(200)
		local function list(i)
			local rec = sim:client(i):addon().Store:Get("addonpins", "pins")
			return rec and rec.l[1][1]
		end
		truthy(sim:client(1):addon().AddonPins:Set("Questie", true))
		sim:advance(60)
		eq(list(2), "Questie", "pushed to who is online")
		sim:client(3):login()
		sim:advance(1500)
		eq(list(3), "Questie", "asked for by who comes later")
	end)
end)
