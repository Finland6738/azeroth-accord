-- The set `buildkit` and the Equipment page (M18.10; SPEC-24 §7, §8, §12; ADR 0034): the shape and the limits of a gear
-- set; only officers write it (a member's client, even forged, is refused); conflicts; "you have it" from the inventory
-- and the worn part, on this computer only; the page with the client's names, qualities, tooltips and the "Loading…"
-- of an item the client does not have yet; the officers' editor with Shift+click on a link; no call of BKT-01; the
-- summary `bk` asked for and answered on GUILD, never pushed; a `v0.18` client (without the set) receives nothing of it,
-- sends nothing of it and keeps its summaries, while it still receives the talent builds (the criterion); the BHELLO of
-- 1000 authors and the first exchange of 50 clients (SPEC-24 §12.3).
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function K() return AzerothAccord.BuildKit end
local function BS() return AzerothAccord.BuildsShell end
local function G() return AzerothAccord.GearView end
local function E() return AzerothAccord.GearEditor end
local function W() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end

local ME, OFF, BOB, ALT = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-0000A0A1"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [ME] = "Testchar" }
-- Invented items for the mock client (not the game's)
local HELM, NECK, RING, RING2, SWORD, BOOTS, CLOAK = 90001, 90002, 90003, 90004, 90005, 90006, 90007
local ITEMS = {
	[HELM] = { name = "Helm of Tests", quality = 4, equipLoc = "INVTYPE_HEAD" },
	[NECK] = { name = "Amulet of Mocks", quality = 3, equipLoc = "INVTYPE_NECK" },
	[RING] = { name = "Band of Stubs", quality = 3, equipLoc = "INVTYPE_FINGER" },
	[RING2] = { name = "Loop of Fakes", quality = 2, equipLoc = "INVTYPE_FINGER" },
	[SWORD] = { name = "Blade of Asserts", quality = 4, equipLoc = "INVTYPE_2HWEAPON" },
	[BOOTS] = { name = "Treads of Fixtures", quality = 3, equipLoc = "INVTYPE_FEET" },
	[CLOAK] = { name = "Cape of Harness", quality = 2, equipLoc = "INVTYPE_CLOAK" },
}

local function setup(myRank, features)
	return function(M)
		M.features = features or { econ = true, community = true, buildkit = true }
		for id, info in pairs(ITEMS) do M.items.info[id] = info end
		-- the colours of the item qualities, a global table of the client (poor to epic)
		ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, [1] = { r = 1, g = 1, b = 1 },
			[2] = { r = 0.1, g = 1, b = 0 }, [3] = { r = 0, g = 0.4, b = 0.9 }, [4] = { r = 0.6, g = 0.2, b = 0.9 } }
		M.containers.Set(0, { { NECK, 1 } })        -- in the bags
		M.containers.worn = { [1] = HELM }           -- worn
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
		} }
	end
end

local function now() return GetServerTime() end

local function gear(fields)
	local r = { id = "S:WARRIOR:FURY:raid", author = OFF, rev = 1, time = now(), title = "Molten Core",
		note = "First weeks.", g = { "1:" .. HELM, "2:" .. NECK .. ":Onyxia", "11:" .. RING .. "," .. RING2,
			"16:" .. SWORD .. ":Crafted" } }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function check(rec, sender, dist)
	return select(2, S():Check("buildkit", rec, { sender = sender or "Officer", dist = dist or "GUILD" }))
end
local function accept(rec, sender) return S():Accept("buildkit", rec, { sender = sender or "Officer", dist = "GUILD" }) end

local function capture()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		out[#out + 1] = { dist = dist, msg = msg, target = opts and opts.target }
		return original(self, dist, msg, opts)
	end
	return out
end

local function hear(msg, sender, dist) A().Bus:Emit("NET_MESSAGE", msg, sender, dist or "GUILD") end

local function noForbidden() eq(#Mock.traits.forbidden, 0, table.concat(Mock.traits.forbidden, ", ")) end

-- A full gear set at every limit: 17 slots, two alternatives each, 32-byte notes, the title and the note at their longest.
local function fullSlots()
	local slots = {}
	for i, slot in ipairs(K().SLOTS) do
		slots[slot] = { item = 9000000 + i * 3, alts = { 9000001 + i * 3, 9000002 + i * 3 }, note = ("n"):rep(32) }
	end
	return slots
end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch buildkit off", function()
	before_boot(setup(1, { econ = true, community = true, buildkit = false }))

	it("takes, writes, shows and sends nothing of the set", function()
		falsy(K().Enabled())
		falsy(S().IsActive("buildkit"))
		eq(check(gear()), "set")
		eq(select(2, K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM } } })), "off")
		falsy(A().Shell.Visible(A().Shell.views.gear))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the shape of a gear set (BKT-10, SPEC-24 §7.2)", function()
	before_boot(setup(3))

	it("accepts a well formed set and a removal, and refuses every bad field", function()
		eq(check(gear()), nil)
		eq(check(gear({ title = "", note = "" })), nil, "title and note may be empty")
		eq(check(gear({ id = "S:HUNTER:BEAST_MASTERY:pvp" })), nil, "a spec key with an underscore")
		eq(check({ id = "S:WARRIOR:FURY:raid", author = OFF, rev = 2, time = now(), del = true }), nil)
		for _, bad in ipairs({
			{ id = "S:WARRIOR:FURY:dungeon" }, { id = "S:WARRIOR:FROST:raid" }, { id = "S:MONK:FURY:raid" },
			{ id = "P:WARRIOR:FURY:raid" }, { id = "G:1" },
			{ title = ("t"):rep(41) }, { title = "a|cff" }, { note = ("n"):rep(301) }, { note = "1\n2\n3\n4\n5\n6\n7" },
			{ g = {} }, { g = "1:1" }, { g = { "4:" .. HELM } }, { g = { "19:" .. HELM } }, { g = { "0:" .. HELM } },
			{ g = { "1:0" } }, { g = { "1:10000000" } }, { g = { "1:0123" } }, { g = { "01:123" } }, { g = { "1:-5" } },
			{ g = { "1:" .. HELM .. "," .. HELM } }, { g = { "1:1,2,3,4" } }, { g = { "1:" .. HELM, "1:" .. NECK } },
			{ g = { "1:" .. HELM .. ":" .. ("x"):rep(33) } }, { g = { "1:" .. HELM .. ":a|b" } }, { g = { "1:" .. HELM .. ":" } },
			{ g = { "1:" .. HELM .. ":a\nb" } }, { g = { "1:" .. HELM, x = "2:1" } },
			{ extra = 1 }, { del = true },
		}) do
			local rec = gear(bad)
			eq(check(rec), "owner", "refused: " .. tostring(next(bad)) .. " " .. tostring(select(2, next(bad))))
		end
	end)

	it("keeps the fullest set under its limit of 2048 bytes, and refuses a bigger one as `size`", function()
		local g = {}
		for i, slot in ipairs(K().SLOTS) do
			g[i] = slot .. ":" .. (9000000 + i * 3) .. "," .. (9000001 + i * 3) .. "," .. (9000002 + i * 3) .. ":" .. ("n"):rep(32)
		end
		local full = gear({ title = ("t"):rep(40), note = ("n"):rep(300), g = g })
		local bytes = A().Config.EstimateSize(full)
		T.log(("buildkit: the fullest gear set is %d B (limit %d)"):format(bytes, K().GEAR_BYTES))
		truthy(bytes <= K().GEAR_BYTES, "fullest " .. bytes)
		eq(check(full), nil)
		eq(check(gear({ title = ("t"):rep(40), note = ("n"):rep(300), g = g, extra = nil })), nil)
		-- a typical set: 17 slots, a few alternatives, short notes
		local typical = {}
		for i, slot in ipairs(K().SLOTS) do typical[i] = slot .. ":" .. (20000 + i) .. (i % 4 == 0 and ("," .. (30000 + i)) or "") .. (i % 3 == 0 and ":Ragnaros" or "") end
		T.log(("buildkit: a typical gear set is %d B"):format(A().Config.EstimateSize(gear({ g = typical }))))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("who writes (BKT-09)", function()
	before_boot(setup(3))

	it("takes an officer's set and relay, refuses a member's and a member's forgery of an officer's", function()
		eq(check(gear()), nil, "an officer's own")
		eq(check(gear({ author = BOB }), "Officer"), nil, "an officer relays any author (authorAny)")
		eq(check(gear({ author = BOB }), "Bob"), "authority", "a member's own")
		eq(check(gear(), "Bob"), "authority", "a member passing an officer's: a forged author is refused too")
		eq(check(gear(), "Bob", "WHISPER"), "authority")
	end)

	it("gives a member no edit button and no write", function()
		falsy(K():CanWrite())
		local rec, why = K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM } } })
		isNil(rec); eq(why, "authority")
		truthy(accept(gear()))
		A().Shell:OpenView("gear")
		Mock.Advance(2)
		local f = A().Shell.views.gear.frame
		falsy(f.edit:IsShown()); falsy(f.new:IsShown())
		isNil(E():Open())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("an officer writes (BKT-12, BKT-13, BKT-14)", function()
	before_boot(setup(1))

	it("saves, revises, removes and writes again, one record per class, spec and content", function()
		truthy(K():CanWrite())
		local rec = K():SaveGear("WARRIOR", "FURY", "raid", { title = " Molten  Core ", note = "x", slots = {
			[16] = { item = SWORD, note = "Crafted" }, [1] = { item = HELM, alts = { NECK } } } })
		truthy(rec)
		eq(rec.id, "S:WARRIOR:FURY:raid")
		eq(rec.title, "Molten Core")
		deepEq(rec.g, { "1:" .. HELM .. "," .. NECK, "16:" .. SWORD .. ":Crafted" }, "in the order of the character window")
		local again = K():SaveGear("WARRIOR", "FURY", "raid", { title = "MC", slots = { [1] = { item = HELM } } }, rec.rev)
		eq(again.rev, 2)
		eq(K():GearCount({ cls = "WARRIOR" }), 1)
		local removed = K():RemoveGear("WARRIOR", "FURY", "raid", again.rev)
		eq(removed.rev, 3); eq(removed.del, true); isNil(removed.g)
		isNil(K():Gear("WARRIOR", "FURY", "raid"))
		eq(K():GearCount(), 0)
		eq(select(2, K():RemoveGear("WARRIOR", "FURY", "raid")), "missing")
		local back = K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM } } }, removed.rev)
		eq(back.rev, 4)
		-- a removed set stays a record: an offline client does not bring the old one back
		truthy(S().SETS.buildkit.keepDeleted)
	end)

	it("refuses bad fields before they leave", function()
		local function why(f, cls, spec, ctx)
			return select(2, K():SaveGear(cls or "WARRIOR", spec or "FURY", ctx or "raid", f))
		end
		eq(why({ slots = { [1] = { item = HELM } } }, "MONK"), "class")
		eq(why({ slots = { [1] = { item = HELM } } }, nil, "FROST"), "spec")
		eq(why({ slots = { [1] = { item = HELM } } }, nil, nil, "dungeon"), "context")
		eq(why({ slots = {} }), "empty")
		eq(why({ slots = { [4] = { item = HELM } } }), "slot")
		eq(why({ slots = { [1] = { item = 0 } } }), "item")
		eq(why({ slots = { [1] = { item = HELM, alts = { HELM } } } }), "twice")
		eq(why({ slots = { [1] = { item = HELM, alts = { 1, 2, 3 } } } }), "item")
		eq(why({ slots = { [1] = { item = HELM, note = ("x"):rep(33) } } }), "slotnote")
		eq(why({ title = ("t"):rep(41), slots = { [1] = { item = HELM } } }), "title")
		eq(why({ note = ("n"):rep(301), slots = { [1] = { item = HELM } } }), "note")
		eq(why({ note = "1\n2\n3\n4\n5\n6\n7", slots = { [1] = { item = HELM } } }), "lines")
		-- the fullest set fits; the same item in two slots (two equal rings) is allowed
		truthy(K():SaveGear("WARRIOR", "ARMS", "pvp", { title = ("t"):rep(40), note = ("n"):rep(300), slots = fullSlots() }))
		truthy(K():SaveGear("WARRIOR", "ARMS", "raid", { slots = { [11] = { item = RING }, [12] = { item = RING } } }))
	end)

	it("does not replace a revision that changed while editing, unless the officer saves over it", function()
		local rec = K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM } } })
		truthy(accept(gear({ rev = rec.rev + 1, time = now() + 1 })))
		local none, why, author = K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = NECK } } }, rec.rev)
		isNil(none); eq(why, "changed"); eq(author, OFF)
		local over = K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = NECK } } }, false)
		eq(over.rev, rec.rev + 2)
		-- a new set while another officer created it meanwhile is a conflict too
		truthy(accept(gear({ id = "S:WARRIOR:ARMS:raid" })))
		eq(select(2, K():SaveGear("WARRIOR", "ARMS", "raid", { slots = { [1] = { item = HELM } } })), "changed")
	end)

	it("writes at most 30 revisions an hour, and a receiver takes no more than that from an author", function()
		for i = 1, 30 do truthy(K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM + i % 2 } } }, false), i) end
		eq(select(2, K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM } } }, false)), "rate")
		K():ResetRates()
		for i = 1, 30 do truthy(accept(gear({ id = "S:PRIEST:HOLY:raid", rev = i, time = now() - 60 + i })), i) end
		local ok, why = accept(gear({ id = "S:PRIEST:HOLY:raid", rev = 31, time = now() }))
		falsy(ok); eq(why, "rate")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("\"you have it\" (SPEC-24 §8.3, BKT-07)", function()
	before_boot(setup(3))

	it("comes from the worn part, the bags, the bank, the mail and the other characters, and never leaves", function()
		Mock.Advance(3)
		local sent = capture()
		eq(K():Have(HELM).mine, "equipped")
		eq(K():Have(NECK).mine, "bags")
		isNil(K():Have(RING).mine)
		Mock.containers.Set(6, { { RING, 1 } })
		Mock.containers.OpenBank()
		eq(K():Have(RING).mine, "bank")
		Mock.containers.CloseBank()
		Mock.mail.messages = { { cod = 0, daysLeft = 20, items = { { BOOTS, 1 } } } }
		Mock.mail.Open()
		eq(K():Have(BOOTS).mine, "mail")
		Mock.mail.Close()
		-- another character of the account: "On <name>", never "you have it"
		local inv = A().Inventory.Root(true)
		local realm = A().Compat.Player.RealmKey()
		inv[realm][ALT] = { name = "Altchar-Test Realm", faction = "Horde", bags = { [CLOAK] = 1 }, worn = { [16] = SWORD } }
		local cloak = K():Have(CLOAK)
		isNil(cloak.mine); deepEq(cloak.on, { "Altchar" })
		local sword = K():Have(SWORD)
		isNil(sword.mine); deepEq(sword.on, { "Altchar" })
		-- what is worn changes: read again after the burst, item IDs only
		Mock.containers.Equip(1, nil)
		Mock.containers.Equip(17, SWORD)
		Mock.Advance(3)
		isNil(K():Have(HELM).mine)
		eq(K():Have(SWORD).mine, "equipped")
		local mine = inv[realm][ME]
		deepEq(mine.worn, { [17] = SWORD })
		truthy(mine.wornAt)
		-- an equipped item is not a material: the shopping list's count does not take it
		eq(A().Inventory:Count(SWORD).owned, 0)
		eq(A().Inventory:Count(SWORD).worn, 1)
		-- the count of a set: the item or an alternative
		truthy(accept(gear()))
		local n, total = K():HaveCount(K():Gear("WARRIOR", "FURY", "raid"))
		eq(total, 4)
		eq(n, 3, "the bag's neck, the bank's ring, the worn sword; not the helm any more")
		-- nothing of it went anywhere
		eq(#sent, 0)
		for _, rec in pairs(S():Records("buildkit")) do isNil(rec.worn); isNil(rec.have) end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Equipment page (SPEC-24 §8.1)", function()
	before_boot(setup(1))

	local function open()
		truthy(A().Shell:OpenView("gear"))
		Mock.Advance(2)
		return A().Shell.views.gear.frame
	end

	local function rowOf(f, slot)
		for _, row in ipairs(f.rows) do if row.data and row.data.slot == slot then return row end end
	end

	it("shows the slots with the client's names and qualities, Loading until the client has an item, and the marks", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		local f = open()
		truthy(f.empty:IsShown())
		eq(f.empty:GetText(), W()["BK_GEAR_EMPTY"])
		truthy(f.new:IsShown(), "an officer can make one")
		truthy(accept(gear()))
		falsy(f.empty:IsShown())
		eq(f.title:GetText(), "Molten Core")
		local helm = rowOf(f, 1)
		eq(helm.name:GetText(), W()["BK_ITEM_LOADING"], "asked to the client first")
		truthy(#Mock.items.requests > 0)
		Mock.Advance(1)   -- GET_ITEM_INFO_RECEIVED
		helm = rowOf(f, 1)
		eq(helm.name:GetText(), "Helm of Tests")
		truthy(helm.qring:IsShown(), "the ring in the quality colour")
		truthy(helm.mark:IsShown(), "worn: you have it")
		eq(helm.mark.kind, "mine")
		eq(rowOf(f, 2).sub:GetText(), A().BuildKit.SlotName(2) .. " · Onyxia")
		local ring = rowOf(f, 11)
		truthy(ring.alts[1]:IsShown()); falsy(ring.alts[2]:IsShown())
		local empty = rowOf(f, 3)
		eq(empty.name:GetText(), "—")
		eq(f.have:GetText(), W()["BK_HAVE_COUNT"]:format(2, 4))
		-- the game's tooltip, with where the item is
		helm:GetScript("OnEnter")(helm)
		eq(GameTooltip._item, HELM)
		eq(GameTooltip._lines[1], W()["BK_HAVE_EQUIPPED"])
		-- Shift+click puts the game's link in the chat
		Mock.world.shift = true
		helm:GetScript("OnClick")(helm)
		Mock.world.shift = false
		truthy(Mock.items.inserted[1]:find("item:" .. HELM, 1, true))
		-- the edit button for an officer; no filled button on the page
		truthy(f.edit:IsShown()); falsy(f.new:IsShown())
		noForbidden()
		eq(#Mock.errors, 0)
	end)

	it("lays the slots in one column when the card is narrow", function()
		truthy(accept(gear()))
		BS():SetAll("WARRIOR", "raid", "FURY")
		local f = open()
		f:SetSize(500, 600)
		G():Refresh()
		local x1 = select(4, rowOf(f, 1):GetPoint(1))
		local x2 = select(4, rowOf(f, 10):GetPoint(1))
		eq(x1, x2, "one column")
		f:SetSize(1100, 700)
		G():Refresh()
		truthy(select(4, rowOf(f, 10):GetPoint(1)) > select(4, rowOf(f, 1):GetPoint(1)), "two columns")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the officers' editor (SPEC-24 §8.2)", function()
	before_boot(setup(1))

	it("takes numbers, pasted links and Shift+clicks, warns about the wrong slot, and saves", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		local d = E():Open()
		truthy(d)
		falsy(d.remove:IsShown())
		d.titleBox:SetText("Molten Core")
		E():Set(1, "item", tostring(HELM))
		E():Set(2, "item", "|cffffffff|Hitem:" .. NECK .. "::::::::60:::::|h[Amulet of Mocks]|h|r")
		eq(d.rows[2].item:GetText(), tostring(NECK), "a pasted link keeps its number only")
		-- Shift+click on an item's link while a field has the focus: the game's insertion is hooked
		d.rows[11].item:SetFocus()
		ChatEdit_InsertLink("|cff1eff00|Hitem:" .. RING .. "::::::::60:::::|h[Band of Stubs]|h|r")
		eq(d.rows[11].item:GetText(), tostring(RING))
		d.rows[11].item:ClearFocus()
		E():Set(11, "alt1", tostring(RING2))
		E():Set(11, "note", "Ragnaros")
		-- a helm in the feet: warned, not refused
		E():Set(8, "item", tostring(HELM))
		truthy(d.rows[8].warn:IsShown())
		truthy(d.status:GetText():find(A().BuildKit.SlotName(8), 1, true))
		E():Clear(8)
		falsy(d.rows[8].warn:IsShown())
		-- an alternative without an item, or a word, is refused
		E():Set(3, "alt1", tostring(NECK))
		eq(select(2, E():Save()), "item")
		E():Clear(3)
		local rec = E():Save()
		truthy(rec)
		deepEq(rec.g, { "1:" .. HELM, "2:" .. NECK, "11:" .. RING .. "," .. RING2 .. ":Ragnaros" })
		falsy(d:IsShown())
		-- Edit: the fields come back; Cancel over a change asks once; Remove asks once
		d = E():Open()
		eq(d.rows[11].alt1:GetText(), tostring(RING2))
		truthy(d.remove:IsShown())
		E():Set(1, "item", tostring(CLOAK))
		falsy(E():Cancel())
		truthy(E():Cancel())
		d = E():Open()
		eq(select(2, E():Remove()), "confirm")
		truthy(E():Remove())
		isNil(K():Gear("WARRIOR", "FURY", "raid"))
		noForbidden()
		eq(#Mock.errors, 0)
	end)

	it("asks to save over a revision another officer wrote meanwhile", function()
		BS():SetAll("WARRIOR", "raid", "FURY")
		local d = E():Open()
		E():Set(1, "item", tostring(HELM))
		truthy(accept(gear()))
		falsy(E():Save())
		eq(d.armed, "changed")
		eq(d.ok:GetLabel(), W()["BUILDS_SAVE_OVER"])
		local rec = E():Save()
		truthy(rec)
		eq(rec.rev, 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Between clients: the criterion
local function kitOn(Mk) Mk.features = { community = true, buildkit = true } end
local function released(Mk) Mk.features = { community = true, buildkit = false } end   -- a v0.18 client: the builds of M15, no kit

local function watchKit(sim)
	local seen = {}
	for i, c in ipairs(sim.clients) do
		local T_ = c:addon().Transport
		local original = T_.Send
		T_.Send = function(self, dist, msg, opts)
			if msg.s == "buildkit" or msg.bk ~= nil or msg.bkb ~= nil then
				seen[#seen + 1] = { from = i, dist = dist, t = msg.t, n = msg.r and #msg.r }
			end
			return original(self, dist, msg, opts)
		end
	end
	return seen
end

describe("the gear sets between clients", function()
	it("reach a member asked for and sent once on GUILD; a v0.18 client receives nothing of them and keeps its summaries", function()
		local function mixed(Mk, i) if i == 4 then released(Mk) else kitOn(Mk) end end
		local sim = Sim.new{ clients = 4, officers = { 1 }, offline = { 3 }, setup = mixed, latency = { 0.05, 0.3 }, seed = 61 }
		sim:advance(60)
		local off = sim:client(1):addon()
		truthy(off.BuildKit:SaveGear("WARRIOR", "FURY", "raid", { title = "MC", slots = {
			[1] = { item = HELM, alts = { NECK } }, [16] = { item = SWORD, note = "Crafted" } } }))
		truthy(off.BuildKit:SaveGear("PRIEST", "HOLY", "raid", { slots = { [5] = { item = 91001 } } }))
		-- a talent build too: the v0.18 client keeps receiving those
		local code = off.TalentCode.Encode("WARRIOR", "0000", { {}, {}, {} })
		truthy(off.Builds:Save(nil, { cls = "WARRIOR", spec = "FURY", ctx = "raid", title = "Fury", note = "", code = code }))
		local ids = { "S:WARRIOR:FURY:raid", "S:PRIEST:HOLY:raid" }
		local function holds(i)
			local S_ = sim:client(i):addon().Store
			for _, id in ipairs(ids) do if not S_:Get("buildkit", id) then return false end end
			return true
		end
		truthy(sim:advanceUntil(function() return holds(2) end, 60), "an online member got them with the batch on GUILD")
		sim:client(3):login()
		local seen = watchKit(sim)
		truthy(sim:advanceUntil(function() return holds(3) end, 25 * 60), "who comes later asks for them")
		sim:advance(5 * 60)
		local whisperRec, guildRec = 0, 0
		for _, e in ipairs(seen) do
			if e.t == "REC" and e.dist == "WHISPER" then whisperRec = whisperRec + 1 end
			if e.t == "REC" and e.dist == "GUILD" then guildRec = guildRec + 1 end
			truthy(e.from ~= 4, "the v0.18 client sends nothing of the kit")
		end
		if not Mock.engine then   -- today's messages
			eq(whisperRec, 0, "never by WHISPER")
			eq(guildRec, 1, "one answer on GUILD")
		end
		-- the member's page: the client's names, the gear set as written
		local member = sim:client(3):addon()
		local g = member.BuildKit:Gear("WARRIOR", "FURY", "raid")
		eq(g.rec.title, "MC")
		eq(g.slots[16].note, "Crafted")
		deepEq(g.slots[1].alts, { NECK })
		-- the v0.18 client: no record, no refusal, the same summaries as the others, the talent build received
		local old = sim:client(4):addon()
		eq(old.Store:Count("buildkit"), 0)
		eq(old.Store.stats.rejected, 0)
		eq(#old.Builds:List({ cls = "WARRIOR" }), 1, "the talent build reached it")
	end)

end)

---------------------------------------------------------------------------------------------------------------------
-- The traffic (SPEC-24 §12.3): the 45 minutes of churn of 50 clients (SPEC-15 §3.7, Tests/test_handbook.lua), first
-- exchange (half the guild never ran), with the availability maps; with the typical use (27 gear sets, 27 stat
-- priorities and 15 guides) on three seeds, and with the worst case (81 full gear sets, 81 full priorities and 40
-- guides) on one, written by one officer before.
describe("the traffic of the kit", function()
	local function features(Mk) Mk.features = { season = true, community = true, buildkit = true } end

	local function seedMap(c)
		local db = c:addon().Config.db.account
		if db.avail and next(db.avail.weeks) then return end
		local week = c:addon().Availability.Now()
		local data = { since = week - 3, weeks = {} }
		for w = week - 3, week - 1 do
			local cells = {}
			for k = 1, 30 do cells[(c.index * 11 + k * 5) % 168] = 45 end
			data.weeks[w] = cells
		end
		db.avail = data
	end

	-- A guide's text of `size` bytes: headings, paragraphs and lists of words drawn from a list, never repeating the same
	-- line, so the compression of BULK sees text and not a pattern.
	local WORDS = { "tank", "healer", "pull", "boss", "add", "rage", "mana", "cooldown", "interrupt", "stun", "kite",
		"threat", "taunt", "spread", "stack", "phase", "melee", "range", "totem", "buff", "debuff", "potion", "flask",
		"crit", "hit", "armor", "resist", "fire", "frost", "shadow", "nature", "the", "before", "after", "when", "keep",
		"move", "behind", "front", "left", "right", "wait", "until", "second", "third", "first", "pack", "group", "raid" }
	local function guideText(seed, size)
		if size == 0 then return "" end
		local x = seed * 7919 + 17
		local function word()
			x = (x * 1103515245 + 12345) % 2147483648
			return WORDS[x % #WORDS + 1]
		end
		local out, used, n = {}, 0, 0
		while true do
			local kind = n % 9
			local line = kind == 0 and "## " or ((kind == 4 or kind == 5) and "- " or "")
			for _ = 1, kind == 0 and 3 or 11 do line = line .. word() .. " " end
			line = line:gsub(" $", kind == 0 and "" or ".")
			if n > 0 and kind == 0 then line = "\n" .. line end
			local add = #line + (n > 0 and 1 or 0)
			if used + add > size then
				-- the rest of the room in one last word, so a full guide is full
				local room = size - used - 1
				if n > 0 and room > 0 then out[#out + 1] = ("x"):rep(room) end
				break
			end
			out[#out + 1] = line
			used, n = used + add, n + 1
		end
		return table.concat(out, "\n")
	end

	local function sets(c, how)
		local BK_ = c:addon().BuildKit
		local n = 0
		for _, cls in ipairs(c:addon().Specs.ORDER) do
			for _, row in ipairs(c:addon().Specs.Of(cls)) do
				for _, ctx in ipairs(how == "worst" and { "raid", "pvp", "level" } or { "raid" }) do
					local slots = {}
					for i, slot in ipairs(BK_.SLOTS) do
						if how == "worst" then
							slots[slot] = { item = 9000000 + n * 60 + i * 3, alts = { 9000001 + n * 60 + i * 3, 9000002 + n * 60 + i * 3 },
								note = ("Dropped by the boss number %02d."):format(i) }
						else
							slots[slot] = { item = 20000 + n * 40 + i, alts = i % 4 == 0 and { 30000 + n * 40 + i } or nil,
								note = i % 3 == 0 and "Ragnaros" or nil }
						end
					end
					n = n + 1
					BK_:ResetRates()
					truthy(BK_:SaveGear(cls, row.spec, ctx, { title = how == "worst" and ("t"):rep(40) or "Molten Core",
						note = how == "worst" and ("n"):rep(300) or "", slots = slots }), "set " .. n)
					-- and its stat priority (M18.11): 12 stats with full notes, or 6 with two short notes
					local stats = {}
					for i = 1, how == "worst" and BK_.STATS_MAX or 6 do
						local key = BK_.STATS[(n + i) % #BK_.STATS + 1]
						stats[i] = { key = key, rel = ({ ">", ">=", "=" })[i % 3 + 1],
							note = how == "worst" and ("Up to %02d%% raid buffs"):format(i) or (i <= 2 and "up to 9%" or nil) }
					end
					BK_:ResetRates()
					truthy(BK_:SavePrio(cls, row.spec, ctx, { note = how == "worst" and ("n"):rep(200) or "", rows = stats }),
						"priority " .. n)
				end
			end
		end
		-- and the guides (M18.12): 15 of about 1.8 KB of text, or the guild's most (40 guides, 8 per class at most,
		-- 48 000 bytes of text: 16 full guides of 3000 bytes and 24 with a title only), in words that do not repeat
		local guides = 0
		local plan = {}
		if how == "worst" then
			for i = 1, BK_.GUIDES_MAX do plan[i] = i <= 16 and BK_.GUIDE_BODY_MAX or 0 end
		else
			for i = 1, 15 do plan[i] = 1800 end
		end
		local classes = c:addon().Specs.ORDER
		for i, size in ipairs(plan) do
			local cls = classes[(i - 1) % #classes + 1]
			guides = guides + 1
			BK_:ResetRates()
			truthy(BK_:SaveGuide(nil, { cls = cls, spec = i % 2 == 0 and "ALL" or c:addon().Specs.Of(cls)[1].spec,
				ctx = ({ "raid", "pvp", "level", "all" })[i % 4 + 1],
				title = how == "worst" and (("Guide %02d "):format(i) .. ("t"):rep(31)) or ("Guide %d"):format(i),
				body = guideText(i, size), order = i }), "guide " .. i)
		end
		return n, guides
	end

	-- The kit's own bytes on the wire: its contents, whole or in slices, and the questions that name them. A message says more than one
	-- thing: the kit pays its share, by the bytes before they are deflated. What is told of a whole shelf (the signed list of its writer, the
	-- beacons, the claims) is not the kit's alone and is not here: the average of all the traffic counts it. `writer`: the client that
	-- wrote the kit. Counted where a message enters the queue; a tap stays through the logins of its client.
	local function watchKitBytes(sim, writer)
		local kit = { bytes = 0, contents = 0, guides = 0, guideBytes = 0, questions = 0 }
		local own, isGuide, short = writer:addon().Engine, {}, nil     -- the contents of the kit by name; its writer, as a question says it
		local Parse = writer:addon().BuildKit.Parse
		for leaf, rev in pairs(own.Live.state.node.ledger.revs) do
			if rev.s == "buildkit" then isGuide[own.Revision.Name(leaf)], short = Parse(rev.i) == "guide", own.Gossip.Short(rev.w) end
		end
		for _, c in ipairs(sim.clients) do
			c:tap(function(bytes, _, _, kind)
				local Eng = c:addon().Engine
				local W, X, ToText = Eng.Wire, Eng.Exchange, Eng.Bytes.ToText
				local sets, guides = 0, 0                                 -- of the bytes of this message
				local form = kind == "U" and bytes:byte(1)
				if form == 1 or form == 3 then                            -- a list with contents, or contents
					local at, by = 11, ToText(bytes:sub(2, 10))
					if form == 1 then at, by = X.ContentsAt(bytes) end
					while at and at <= #bytes do
						local rev, nextAt = W.ReadRevision(bytes, at, by)
						if not rev then break end
						if rev.s == "buildkit" and Parse(rev.i) == "guide" then guides, kit.guides = guides + nextAt - at, kit.guides + 1
						elseif rev.s == "buildkit" then sets, kit.contents = sets + nextAt - at, kit.contents + 1 end
						at = nextAt
					end
				elseif form == 4 then                                     -- a slice of one content
					local guide = isGuide[ToText(bytes:sub(7, 15))]
					if guide then guides = #bytes elseif guide == false then sets = #bytes end
					if bytes:byte(17) == 1 then
						if guide then kit.guides = kit.guides + 1 elseif guide == false then kit.contents = kit.contents + 1 end
					end
				elseif kind == "W" then
					local at = 1
					while at <= #bytes do
						local q, nextAt = X.ReadItem(bytes, at)
						local named = 0
						for _, name in ipairs(q.names ~= "all" and q.names or {}) do if isGuide[name] ~= nil then named = named + 9 end end
						if q.names == "all" and q.short == short and q.shelf == 2 then named = nextAt - at end
						if named > 0 then sets, kit.questions = sets + named, kit.questions + 1 end
						at = nextAt
					end
				end
				if sets + guides == 0 then return end
				local lane, size = kind == "W" and "control" or "data", 0
				for _, packet in ipairs(W.Packets({ id = 0 }, kind, bytes, lane)) do size = size + #packet + #W.PREFIX[lane] end
				kit.bytes = kit.bytes + size * (sets + guides) / #bytes
				kit.guideBytes = kit.guideBytes + size * guides / #bytes
			end)
		end
		return kit
	end

	local function churn(how, seed)
		local N, OFFICERS = 50, { 1, 11, 21, 31, 41 }
		local offline = {}
		for i = 2, N, 2 do offline[#offline + 1] = i end
		local sim = Sim.new{ clients = N, officers = OFFICERS, setup = features, offline = offline, availability = true,
			latency = { 0.05, 0.5 }, loss = 0.01, seed = seed }
		sim:setStep(0.5)
		-- the logins and logouts come from a generator of their own: the simulator's also draws the latency of every
		-- delivery, so one message more would change who comes and goes, and the runs would not compare
		local x = 12345 + (seed - 42) * 1000
		local rand = function()
			x = (x * 1103515245 + 12345) % 2147483648
			return x / 2147483648
		end
		-- the guides are in no summary (SPEC-24 §7.7): one player in five opens the Guides page 5 minutes after they log
		-- in, once in the 45 minutes, and ask an officer for them
		local since, opened = {}, {}
		for i = 1, N do if sim:client(i).online then since[i] = 0 end end
		local writes, lockUntil = {}, {}
		local function writeNext(c)
			writes[c.index] = (writes[c.index] or 0) + 1
			local S_, guid = c:addon().Store, c:guid()
			truthy(S_:Put("accounts", guid, { token = "T" .. c.index, chars = { { guid = guid } }, n = writes[c.index] }))
			truthy(S_:Put("contacts", guid, { battleTag = c.name .. "#" .. c.index, n = writes[c.index] }))
		end
		for i = 1, N do
			local c = sim:client(i)
			if c.online then
				writeNext(c)
				seedMap(c)
			end
		end
		-- on the new engine the moment of a version is signed and cannot be changed afterwards: the writer says nothing
		-- while it writes, every clock goes two days on, and it comes in again with nothing waiting to be sent
		if Mock.engine then sim:client(1):restrict({ lockdown = true }) end
		local total, guides = sets(sim:client(1), how)
		-- held by its writer only, written over the days before (30 revisions an hour at most): nothing of it waits
		-- for the batch, and the others learn it from the summaries
		local A1 = sim:client(1):addon()
		if Mock.engine then
			sim:advance(300)                            -- a long content is written a moment later, one after the other
			sim.epoch = sim.epoch + 2 * 86400
			for _, c in ipairs(sim.clients) do
				if c.online then c.Mock.SetServerTime(sim.epoch + math.floor(sim.time)) end
			end
			sim:client(1):logout()                       -- what waited to be sent goes with the session
			sim:client(1):restrict({ lockdown = false })
			sim:client(1):login()
			sim:resetStats()                             -- the time of the writing is not part of the exchange
		end
		for _, rec in pairs(not Mock.engine and A1.Store:Records("buildkit") or {}) do
			rec.time = rec.time - 2 * 86400
			if rec.created then rec.created = rec.created - 2 * 86400 end
		end
		A1.Sync:Invalidate()
		local kit = watchKitBytes(sim, sim:client(1))
		-- a guide saved goes once on GUILD (SPEC-24 §7.7): the other officers online then hold it, so a reader may
		-- ask any of them (the gear sets and priorities stay with their writer only, as in M18.10 and M18.11)
		-- On the new engine nothing is put into them: no record of today's protocol enters it (SPEC-29 annex B), and the
		-- guides travel with the shelf of the pages.
		for _, o in ipairs(OFFICERS) do
			local co = sim:client(o)
			if o ~= 1 and co.online and not Mock.engine then
				for id, rec in pairs(A1.Store:Records("buildkit")) do
					if A1.BuildKit.Parse(id) == "guide" then
						truthy(co:addon().Store:Accept("buildkit", rec, { sender = sim:client(1).name, dist = "GUILD" }))
					end
				end
			end
		end
		for step = 1, 90 do
			for i = 1, N do
				local c = sim:client(i)
				local r = rand()
				if c.online then
					if r < 0.04 then c:logout()
					elseif r < 0.08 then writeNext(c)
					elseif r < 0.10 and not lockUntil[i] then
						c:restrict({ lockdown = true })
						lockUntil[i] = sim.time + 60 + 240 * rand()
					end
				elseif r < 0.06 then
					c:login()
					since[i] = sim.time
					seedMap(c)
					if not writes[i] then writeNext(c) end
				end
				if c.online and i % 5 == 0 and not opened[i] and since[i] and sim.time - since[i] >= 300 then
					opened[i] = true
					c:addon().Sync:RequestGuides(c:addon().Compat.Player.ClassFile())
				end
				if lockUntil[i] and sim.time >= lockUntil[i] then
					c:restrict({ lockdown = false })
					lockUntil[i] = nil
				end
			end
			sim:advance(30)
		end
		local st = sim:stats()
		local holders, readers = 0, 0
		for i = 1, N do
			local c = sim:client(i)
			if c.online then
				eq(c:addon().Store.stats.rejected, 0, "client " .. i .. " refused nothing")
				local others, held, mine = 0, 0, c:addon().Compat.Player.ClassFile()
				for id, rec in pairs(c:addon().Store:Records("buildkit")) do
					if c:addon().BuildKit.Parse(id) ~= "guide" then others = others + 1
					elseif rec.cls == mine then held = held + 1 end
				end
				if others == 2 * total then holders = holders + 1 end
				-- a reader holds the guides of its class (the page asked for that class only)
				local want = 0
				for id, rec in pairs(sim:client(1):addon().Store:Records("buildkit")) do
					if sim:client(1):addon().BuildKit.Parse(id) == "guide" and rec.cls == mine then want = want + 1 end
				end
				if opened[i] then
					kit.opened = (kit.opened or 0) + 1
					if held == want then readers = readers + 1 end
				end
			end
		end
		kit.readers = readers
		kit.written = guides
		return st, holders, total, kit
	end

	-- Who comes and goes changes with the seed, and one seed swings by about 30 B/min on average and by much more for the busiest
	-- client, which is one player: both are checked on the average of these seeds. The caps are the owner's (SPEC-10 Q115): 670 B/min
	-- on average since 2026-12-29 (620 before), 3072 B/min for the busiest client since 2026-12-04.
	-- The kit's own bytes: about a tenth over what was measured on 2026-12-29, the first time they were counted on the engine (SPEC-24
	-- §12.3): 38.4 B/min of gear sets, priorities and questions in the typical use, 237.5 with the guides in the worst case.
	local SEEDS, AVERAGE, BUSIEST, OWN_SETS, OWN_WORST = { 42, 43, 44 }, 670, 3072, 42, 260

	-- One run, made once: each has a test of its own, so that its clients leave the memory and it can be run alone; the last test
	-- takes the results, and makes the runs that are missing.
	local runs = {}
	local function run(how, seed)
		local r = runs[how .. seed]
		if r then return r end
		local st, holders, total, kit = churn(how, seed)
		local function rate(bytes) return bytes / 50 / (st.elapsed / 60) end
		r = { average = st.avg.bytesPerMinute, busiest = st.max.bytesPerMinute, holders = holders, readers = kit.readers, opened = kit.opened or 0,
			kit = rate(kit.bytes), sets = rate(kit.bytes - kit.guideBytes), guides = rate(kit.guideBytes) }
		T.log(("buildkit, %s kit, seed %d: average %.1f B/min per client, busiest client %.0f B/min, %d online clients hold all %d gear sets and as many priorities"):format(
			how, seed, r.average, r.busiest, holders, total))
		T.log(("buildkit, %s kit, seed %d, the kit's own bytes: %.1f B/min per client, %.1f of gear sets, priorities and questions (%d contents, %d questions), %.1f of guides (%d sent, of %d); %d of %d readers online hold the guides of their class"):format(
			how, seed, r.kit, r.sets, kit.contents, kit.questions, r.guides, kit.guides, kit.written, r.readers, r.opened))
		truthy(holders >= 10, "the kit spread: " .. holders)
		truthy(kit.contents > 0 and kit.guides > 0 and kit.questions > 0, "the counter of the kit's own bytes sees nothing")
		runs[how .. seed] = r
		return r
	end

	for _, seed in ipairs(SEEDS) do
		it("50 clients, typical use, seed " .. seed .. ": the kit spreads and its own bytes are counted", function() run("typical", seed) end)
	end

	-- 81 full sets and 81 full priorities by one officer go over the caps: measured only, the choice is the owner's (SPEC-10 Q115,
	-- M18.10, M18.11). The test fails here when it grows further.
	it("50 clients, worst case: measured (SPEC-10 Q115)", function()
		local r = run("worst", 42)
		truthy(r.kit <= OWN_WORST, "the worst kit's own " .. r.kit)
	end)

	it("50 clients: the first exchange of the typical use stays inside the caps, on the average of three seeds (SPEC-10 Q115)", function()
		local mean = { average = 0, busiest = 0, sets = 0, readers = 0, opened = 0 }
		for _, seed in ipairs(SEEDS) do
			local r = run("typical", seed)
			for k in pairs(mean) do mean[k] = mean[k] + r[k] / #SEEDS end
		end
		T.log(("buildkit, typical kit, the average of %d seeds: %.1f B/min per client (cap %d), busiest client %.0f B/min (cap %d), gear sets, priorities and questions %.1f B/min"):format(
			#SEEDS, mean.average, AVERAGE, mean.busiest, BUSIEST, mean.sets))
		truthy(mean.average <= AVERAGE, "typical first exchange average " .. mean.average)
		truthy(mean.busiest <= BUSIEST, "typical busiest client " .. mean.busiest)
		-- a reader whose officers asked went offline, or never held the guides, waits for its next request
		truthy(mean.readers * 3 >= mean.opened * 2, ("typical readers with their guides, for each seed: %.1f of %.1f"):format(mean.readers, mean.opened))
		-- the gear sets and priorities alone: the guides come on top of them
		truthy(mean.sets <= OWN_SETS, "the typical kit's gear sets and priorities " .. mean.sets)
	end)
end)
