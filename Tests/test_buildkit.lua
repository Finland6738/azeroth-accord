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
		local sent = capture()
		A().Sync:SendHello()
		for _, e in ipairs(sent) do isNil(e.msg.bk); isNil(e.msg.bkb) end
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
describe("the summary `bk` (SPEC-24 §7.6, §12.2)", function()
	before_boot(setup(1))

	local function entry(guid)
		local key = A().Sync.KeyOf("[" .. guid)
		return string.char(math.floor(key / 16777216) % 256, math.floor(key / 65536) % 256, math.floor(key / 256) % 256,
			key % 256) .. "\0\0\1" .. "\127\0\0\0", key
	end

	it("goes in `bk` even empty, apart from the other summaries, and an officer with records has one entry", function()
		local sent = capture()
		A().Sync:SendHello()
		local hello
		for _, e in ipairs(sent) do if e.msg.t == "HELLO" then hello = e.msg end end
		eq(hello.bk, "")
		local s0, bd0 = hello.s, hello.bd
		truthy(K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM } } }))
		Mock.Advance(400)
		A().Sync:SendHello()
		for _, e in ipairs(sent) do if e.msg.t == "HELLO" then hello = e.msg end end
		eq(#hello.bk, 11, "one entry: this officer")
		eq(hello.s, s0); eq(hello.bd, bd0, "the other summaries did not change")
		A().Sync.BLOCK_OVER = -1
		Mock.Advance(400)
		A().Sync:SendHello()
		local bh
		for _, e in ipairs(sent) do if e.msg.t == "BHELLO" then bh = e.msg end end
		eq(#bh.bkb, 3)
		A().Sync.BLOCK_OVER = 200
	end)

	it("is never pushed, is asked for once, and is answered on GUILD once a minute per author", function()
		truthy(K():SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM } } }))
		Mock.Advance(10)
		local sent = capture()
		hear({ t = "HELLO", d = {}, s = "", bk = "", av = "0.19.0" }, "Bob")
		Mock.Advance(30)
		for _, e in ipairs(sent) do truthy(not (e.msg.t == "REC" and e.msg.s == "buildkit"), "nothing of it is pushed") end
		-- behind on another officer: one REQ s = "buildkit", g = 1, after the wait of the handbook
		local theirs, key = entry(OFF)
		hear({ t = "HELLO", d = {}, s = "", bk = theirs, av = "0.19.0" }, "Officer")
		Mock.Advance(A().Sync.HB_REQ_AFTER + 25)
		local reqs = {}
		for _, e in ipairs(sent) do if e.msg.t == "REQ" and e.msg.s == "buildkit" then reqs[#reqs + 1] = e end end
		eq(#reqs, 1); eq(reqs[1].msg.g, 1); eq(reqs[1].dist, "WHISPER"); eq(reqs[1].target, "Officer")
		deepEq(reqs[1].msg.a, { key })
		-- this officer answers for its own records on GUILD, not twice within a minute
		local _, mineKey = entry(ME)
		sent = capture()
		hear({ t = "REQ", s = "buildkit", g = 1, a = { mineKey } }, "Bob", "WHISPER")
		hear({ t = "REQ", s = "buildkit", g = 1, a = { mineKey } }, "Officer", "WHISPER")
		Mock.Advance(10)
		local recs = {}
		for _, e in ipairs(sent) do if e.msg.t == "REC" and e.msg.s == "buildkit" then recs[#recs + 1] = e end end
		eq(#recs, 1); eq(recs[1].dist, "GUILD")
		eq(A().Sync.state.stats.bkAnswers, 1)
	end)

	it("keeps the BHELLO of 1000 authors with every summary within 720 B (SPEC-10 Q117)", function()
		local Sy, groups = A().Sync, {}
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x50000 + i)
			groups[guid] = { key = Sy.KeyOf(guid), d = i * 7919 % 16777216, t = 1767225600 + i, author = guid }
			local function add(name, extra)
				groups[name] = { key = Sy.KeyOf(name), d = i * 104729 % 16777216, t = 1767225600 + i, author = guid, extra = extra }
			end
			for _, kind in ipairs({ { true, Sy.ExtraName, 1000 }, { "hb", Sy.HandbookName, 12 }, { "rc", Sy.CatalogueName, 12 },
				{ "ec", Sy.EconName, 300 }, { "mn", Sy.MentorName, 40 }, { "bt", Sy.BulletinName, 20 },
				{ "au", Sy.AuctionName, 30 } }) do
				if i <= kind[3] then add(kind[2](guid), kind[1]) end
			end
			for _, k in ipairs(Sy.OWN) do
				if i <= 10 then add(Sy.OwnName(k.kind, guid), k.field) end
			end
		end
		local msg = { b = Sy:EncodeBlocks(groups), cb = Sy:EncodeBlocks(groups, true), hbb = Sy:EncodeBlocks(groups, "hb"),
			rcb = Sy:EncodeBlocks(groups, "rc"), ecb = Sy:EncodeBlocks(groups, "ec"), mnb = Sy:EncodeBlocks(groups, "mn"),
			btb = Sy:EncodeBlocks(groups, "bt"), aub = Sy:EncodeBlocks(groups, "au"), n = 1000, av = "0.18.10", j = 1, rs = 1 }
		for _, k in ipairs(Sy.OWN) do msg[k.bfield] = Sy:EncodeBlocks(groups, k.field) end
		eq(#msg.bkb, 3)
		local wire = A().Codec:Encode("BHELLO", msg)
		local without = {}
		for k, v in pairs(msg) do if k ~= "bkb" then without[k] = v end end
		local before = #A().Codec:Encode("BHELLO", without)
		T.log(("buildkit: a BHELLO of 1000 authors with every summary is %d B, %d B without bkb"):format(#wire, before))
		truthy(#wire <= 735, "BHELLO " .. #wire)   -- 735 B since the summary of the cooldowns (#522, SPEC-10 Q327); 720 B before (Q117)
		truthy(#wire <= 765, "three AceComm pieces")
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
		if Mock.engine then return end   -- the rest is about today's summaries
		eq(old.Sync.state.stats.bkRequests, 0)
		eq(old.Sync:EncodeSummary(), sim:client(2):addon().Sync:EncodeSummary())
		eq(old.Sync:EncodeSummary(nil, "bd"), sim:client(2):addon().Sync:EncodeSummary(nil, "bd"))
		for i = 1, 4 do eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i) end
	end)

	it("works with block summaries too", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, offline = { 3 }, setup = kitOn, seed = 63 }
		for i = 1, 2 do sim:client(i):addon().Sync.BLOCK_OVER = -1 end
		sim:advance(60)
		truthy(sim:client(1):addon().BuildKit:SaveGear("WARRIOR", "FURY", "raid", { slots = { [1] = { item = HELM } } }))
		truthy(sim:advanceUntil(function() return sim:client(2):addon().Store:Get("buildkit", "S:WARRIOR:FURY:raid") end, 60))
		sim:client(3):login()
		sim:client(3):addon().Sync.BLOCK_OVER = -1
		truthy(sim:advanceUntil(function() return sim:client(3):addon().Store:Get("buildkit", "S:WARRIOR:FURY:raid") end,
			25 * 60), "the DIGEST told it")
		truthy(Mock.engine or sim:client(3):addon().Sync.state.stats.bkRequests >= 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The traffic (SPEC-24 §12.3): the 45 minutes of churn of 50 clients (SPEC-15 §3.7, Tests/test_handbook.lua), first
-- exchange (half the guild never ran), with the availability maps; without the kit, with the typical use (27 gear sets
-- and 27 stat priorities) and with the worst case (81 full gear sets and 81 full priorities), written by one officer
-- before.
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

	local function churn(how)
		local N, OFFICERS = 50, { 1, 11, 21, 31, 41 }
		local offline = {}
		for i = 2, N, 2 do offline[#offline + 1] = i end
		local sim = Sim.new{ clients = N, officers = OFFICERS, setup = features, offline = offline, availability = true,
			latency = { 0.05, 0.5 }, loss = 0.01, seed = 42 }
		sim:setStep(0.5)
		-- the logins and logouts come from a generator of their own: the simulator's also draws the latency of every
		-- delivery, so one message more would change who comes and goes, and the runs would not compare
		local x = 12345
		local rand = function()
			x = (x * 1103515245 + 12345) % 2147483648
			return x / 2147483648
		end
		-- the kit's own bytes: its REC and REQ, and the fields `bk` / `bkb` of the summaries
		local kit = { bytes = 0, rec = 0, req = 0, whisper = 0, guideBytes = 0 }
		-- a client that logs in again is a new copy of the addon: watched again after each login
		local function watch(c)
			local T_ = c:addon().Transport
			local original = T_.Send
			T_.Send = function(self, dist, msg, opts)
				if msg.s == "buildkit" then
					kit.bytes = kit.bytes + #c:addon().Codec:Encode(msg.t, msg)
					if msg.t == "REC" then kit.rec = kit.rec + 1 elseif msg.t == "REQ" then kit.req = kit.req + 1 end
					-- the guides asked for when the page opens: REQ with `gd`, and their answer by WHISPER
					if dist == "WHISPER" and (msg.gd or msg.t == "REC") then
						kit.guideBytes = kit.guideBytes + #c:addon().Codec:Encode(msg.t, msg)
						if msg.t == "REC" then kit.whisper = kit.whisper + 1 end
					end
				elseif msg.bk or msg.bkb then
					kit.bytes = kit.bytes + #(msg.bk or "") + #(msg.bkb or "") + 4
				end
				return original(self, dist, msg, opts)
			end
		end
		for _, c in ipairs(sim.clients) do if c.online then watch(c) end end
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
		local total, guides = 0, 0
		if how then
			-- on the new engine the moment of a version is signed and cannot be changed afterwards: the writer says nothing
			-- while it writes, every clock goes two days on, and it comes in again with nothing waiting to be sent
			if Mock.engine then sim:client(1):restrict({ lockdown = true }) end
			total, guides = sets(sim:client(1), how)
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
				watch(sim:client(1))
				sim:resetStats()                             -- the time of the writing is not part of the exchange
			end
			for _, rec in pairs(not Mock.engine and A1.Store:Records("buildkit") or {}) do
				rec.time = rec.time - 2 * 86400
				if rec.created then rec.created = rec.created - 2 * 86400 end
			end
			A1.Sync.state.dirty = {}
			A1.Sync:Invalidate()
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
					co:addon().Sync.state.dirty = {}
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
					watch(c)
					seedMap(c)
					if not writes[i] then writeNext(c) end
				end
				if how and c.online and i % 5 == 0 and not opened[i] and since[i] and sim.time - since[i] >= 300 then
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
				if how and others == 2 * total then holders = holders + 1 end
				-- a reader holds the guides of its class (the page asked for that class only)
				local want = 0
				for id, rec in pairs(sim:client(1):addon().Store:Records("buildkit")) do
					if sim:client(1):addon().BuildKit.Parse(id) == "guide" and rec.cls == mine then want = want + 1 end
				end
				if how and opened[i] then
					kit.opened = (kit.opened or 0) + 1
					if held == want then readers = readers + 1 end
				end
			end
		end
		kit.readers = readers
		kit.perMinute = kit.bytes / N / (st.elapsed / 60)
		kit.guides = guides
		return st, holders, total, kit
	end

	it("50 clients: the first exchange of the typical use stays inside the caps; the worst case is measured (SPEC-10 Q115)", function()
		local base = churn(nil)
		local typical, typicalHolders, typicalSets, tk = churn("typical")
		local worst, worstHolders, worstSets, wk = churn("worst")
		T.log(("buildkit, first exchange with the maps: %.0f B/min per client on average without the kit, %.0f with %d gear sets and priorities, %.0f with %d full ones; busiest client %.0f / %.0f / %.0f B/min; %d and %d online clients hold every set"):format(
			base.avg.bytesPerMinute, typical.avg.bytesPerMinute, typicalSets, worst.avg.bytesPerMinute, worstSets,
			base.max.bytesPerMinute, typical.max.bytesPerMinute, worst.max.bytesPerMinute, typicalHolders, worstHolders))
		T.log(("buildkit, the kit's own messages: %.1f B/min per client with %d gear sets and priorities and %d guides (%d REC, %d REQ), %.1f with %d full ones and %d guides (%d REC, %d REQ)"):format(
			tk.perMinute, typicalSets, tk.guides, tk.rec, tk.req, wk.perMinute, worstSets, wk.guides, wk.rec, wk.req))
		T.log(("buildkit, the guides asked for on the page (one player in five, once): %.1f / %.1f B/min per client, %d / %d REC by WHISPER, %d of %d / %d of %d readers online hold the guides of their class"):format(
			tk.guideBytes / 50 / (typical.elapsed / 60), wk.guideBytes / 50 / (worst.elapsed / 60), tk.whisper, wk.whisper,
			tk.readers, tk.opened or 0, wk.readers, wk.opened or 0))
		truthy(typicalHolders >= 10, "the typical kit spread: " .. typicalHolders)
		truthy(worstHolders >= 10, "the worst kit spread: " .. worstHolders)
		-- the typical use stays within the estimate of SPEC-24 §12.3 (about 20 B/min of its own messages) and the caps the
		-- owner set for this first exchange on 2026-12-04 (SPEC-10 Q115): 620 B/min on average, as the maps' first exchange
		-- (Q122), and 3072 B/min for the busiest client, as the handbook's and the mentors'. 600 and 2560 before: one seed
		-- swings by about 15 B/min on average and a few hundred for the busiest client. With the stat priorities (M18.11)
		-- the average rises by more than the kit's own bytes (the summaries that change bring more HELLO and DIGEST
		-- rounds), so the average is checked against the cap, no longer against base + 20.
		-- the waves (gear sets and priorities) within the estimate of about 20 B/min; the guides asked for on the page
		-- (M18.12, SPEC-24 §7.7) on top of it
		local waves = (tk.bytes - tk.guideBytes) / 50 / (typical.elapsed / 60)
		T.log(("buildkit, the waves of the typical use without the guides asked for: %.1f B/min per client"):format(waves))
		truthy(waves <= 25, "the typical kit's waves " .. waves)
		-- a reader whose officers asked went offline, or never held the guides, waits for its next request
		truthy(tk.readers * 3 >= (tk.opened or 0) * 2, ("typical readers with their guides: %d of %d"):format(tk.readers, tk.opened or 0))
		truthy(typical.avg.bytesPerMinute <= 620, "typical first exchange average " .. typical.avg.bytesPerMinute)
		truthy(typical.max.bytesPerMinute <= 3072, "typical busiest client " .. typical.max.bytesPerMinute)
		-- the worst case (81 full sets and 81 full priorities by one officer) goes over them: measured and logged only,
		-- the choice is the owner's (SPEC-10 Q115, M18.10, M18.11). A test fails here when it grows further.
		truthy(wk.perMinute <= 200, "the worst kit's own " .. wk.perMinute)
	end)
end)
