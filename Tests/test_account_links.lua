-- The officers' list of account links to check (#520, review I-25; SPEC-05 §7). Done when: a group with two account keys, a
-- group joined only by the same BattleTag and a link that one side does not confirm are each one row with the characters and
-- the fact in plain words; a member sees nothing and has no page; no row, tip or cell shows a BattleTag, an account key or a
-- GUID; the page is read-only: the groups and the store stay as they were and nothing is sent; the page opens and draws.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function M() return AzerothAccord.AccountLinksModel end
local function V() return AzerothAccord.AccountLinksView end

local ME = "Player-1-0000A001"
local BOB, BOBALT, CAT = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000C0A"
local EMB, LYR = "Player-1-00000E10", "Player-1-00000E11"
local OUT = "Player-1-0000CC01"   -- not in the guild
local TAG = "Embertest#1111"

local function guild(rank)
	Mock.guild.Set{ name = "Accord", myRank = rank, members = {
		{ name = "Officer", level = 60, rank = 1, guid = ME },
		{ name = "Bob", level = 60, rank = 3, guid = BOB }, { name = "Bobalt", level = 30, rank = 4, guid = BOBALT },
		{ name = "Cat", level = 60, rank = 3, guid = CAT },
		{ name = "Ember", level = 60, rank = 3, guid = EMB }, { name = "Lyra", level = 45, rank = 4, guid = LYR },
	} }
	if A() and A().Role then A().Role:Refresh() end
end

local function acct(guid, chars, token, rev)
	local list = {}
	for i, c in ipairs(chars) do list[i] = type(c) == "table" and c or { guid = c } end
	return { id = guid, author = guid, rev = rev or 1, time = GetServerTime(), token = token, chars = list }
end
local function put(rec, sender) truthy(S():Accept("accounts", rec, { sender = sender })) end

local function contacts(guid, tag, token)
	local old = S():Get("contacts", guid)
	S():Records("contacts")[guid] = { id = guid, author = guid, rev = (old and old.rev or 0) + 1, time = GetServerTime(),
		account = token, battleTag = tag }
	A().Bus:Emit("STORE_CHANGED", "contacts", guid, "remote")
end

local function kinds(rows)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r.kind end
	return table.concat(out, ",")
end

-- Every text the page can show for the rows: the cells, the tooltips.
local function everything(rows)
	local out = {}
	for _, r in ipairs(rows) do
		for _, col in ipairs({ "kind", "chars", "fact" }) do out[#out + 1] = M().Text(r, col) end
		for _, line in ipairs(M().Tip(r)) do out[#out + 1] = type(line) == "table" and line.text or line end
	end
	return table.concat(out, "\n")
end

describe("an officer's list", function()
	before_boot(function() guild(1) end)

	it("is empty when every link is confirmed by both sides", function()
		put(acct(BOB, { { guid = BOB, name = "Bob" }, BOBALT }, "BOBTOKEN"), "Bob")
		put(acct(BOBALT, { BOBALT, BOB }, "BOBTOKEN"), "Bobalt")
		truthy(M().Allowed())
		eq(#M().Rows(), 0)
	end)

	it("two account keys in one group: one row, the characters and how many keys, never the keys", function()
		put(acct(BOB, { BOB, BOBALT }, "SECRETKEYONE"), "Bob")
		put(acct(BOBALT, { BOBALT, BOB }, "SECRETKEYTWO"), "Bobalt")
		truthy(A().Accounts:GroupOf(BOB).conflict)
		local rows = M().Rows()
		eq(kinds(rows), "tokens")
		eq(rows[1].keys, 2)
		eq(M().Text(rows[1], "kind"), "Two account keys")
		eq(M().Text(rows[1], "chars"), "Bob, Bobalt")
		contains(M().Text(rows[1], "fact"), "2 different account keys")
		contains(M().Text(rows[1], "fact"), "Check that they are one player")
		local text = everything(rows)
		falsy(text:find("SECRETKEY", 1, true))
		falsy(text:find("Player-", 1, true))
	end)

	it("characters joined only by the same BattleTag: one row with the two parts, never the BattleTag", function()
		put(acct(EMB, { EMB }, "EMBTOKEN"), "Ember")
		put(acct(LYR, { LYR }, "LYRTOKEN"), "Lyra")
		eq(#M().Rows(), 0, "apart without a BattleTag")
		contacts(EMB, TAG, "EMBTOKEN")
		contacts(LYR, TAG, "LYRTOKEN")
		eq(A().Accounts:GroupOf(EMB), A().Accounts:GroupOf(LYR))
		local rows = M().Rows()
		eq(kinds(rows), "battletag", "two keys that sit in two parts are the BattleTag's row, not a second one")
		eq(M().Text(rows[1], "kind"), "Same BattleTag only")
		eq(M().Text(rows[1], "chars"), "Ember / Lyra")
		contains(M().Text(rows[1], "fact"), "joined only because their addons say the same BattleTag")
		local text = everything(rows)
		falsy(text:find("Embertest", 1, true))
		falsy(text:find("#1111", 1, true))
		falsy(text:find("EMBTOKEN", 1, true))
		falsy(text:find("Player-", 1, true))
	end)

	it("a link that one side does not confirm: one row for each way, with or without a record on the other side", function()
		-- Bob lists Bobalt, who has no record; Cat lists Ember, whose record does not list her back
		put(acct(BOB, { BOB, BOBALT }, "BOBTOKEN"), "Bob")
		put(acct(CAT, { CAT, EMB }, "CATTOKEN"), "Cat")
		put(acct(EMB, { EMB }, "EMBTOKEN"), "Ember")
		local rows = M().Rows()
		eq(kinds(rows), "oneway,oneway")
		local byClaimer = {}
		for _, r in ipairs(rows) do byClaimer[r.claimer] = r end
		truthy(byClaimer[BOB] and not byClaimer[BOB].hasRecord)
		truthy(byClaimer[CAT] and byClaimer[CAT].hasRecord)
		eq(M().Text(byClaimer[CAT], "fact"),
			"Cat lists Ember as their own character, but Ember does not list Cat back, so they are not joined. Check whether they are one player.")
		eq(M().Text(byClaimer[BOB], "fact"),
			"Bob lists Bobalt as their own character, but Bobalt has no Accord record to confirm it, so they are not joined. Check whether they are one player.")
		eq(M().Text(byClaimer[CAT], "chars"), "Cat, Ember")
		-- they stay apart: the list changes nothing about the groups
		ne(A().Accounts:GroupOf(CAT), A().Accounts:GroupOf(EMB))
	end)

	it("a character outside the guild that a member lists is a claim, not a thing to check", function()
		put(acct(BOB, { BOB, { guid = OUT, name = "Elsewhere", level = 12 } }, "BOBTOKEN"), "Bob")
		eq(#M().Rows(), 0)
	end)

	it("a claim on a member of a group that is confirmed is still its own row", function()
		put(acct(BOB, { BOB, BOBALT }, "BOBTOKEN"), "Bob")
		put(acct(BOBALT, { BOBALT, BOB }, "BOBTOKEN"), "Bobalt")
		put(acct(CAT, { CAT, BOB }, "CATTOKEN"), "Cat")   -- Cat claims Bob, who does not list her: one row
		eq(kinds(M().Rows()), "oneway")
	end)

	it("filters by kind and by the name of a character, and keeps a stable order", function()
		put(acct(BOB, { BOB, BOBALT }, "ONE"), "Bob")
		put(acct(BOBALT, { BOBALT, BOB }, "TWO"), "Bobalt")
		put(acct(CAT, { CAT, EMB }, "CATTOKEN"), "Cat")
		put(acct(EMB, { EMB }, "EMBTOKEN"), "Ember")
		eq(kinds(M().Rows({ kind = "all" })), "tokens,oneway")
		eq(kinds(M().Rows({ kind = "oneway" })), "oneway")
		eq(kinds(M().Rows({ kind = "battletag" })), "")
		eq(kinds(M().Rows({ kind = "all", search = "bobal" })), "tokens")
		eq(kinds(M().Rows({ kind = "all", search = "EMBER" })), "oneway")
		eq(kinds(M().Rows({ search = "nobody" })), "")
	end)

	it("is a read: the groups and the records stay as they were and nothing is sent", function()
		put(acct(BOB, { BOB, BOBALT }, "ONE"), "Bob")
		put(acct(BOBALT, { BOBALT, BOB }, "TWO"), "Bobalt")
		put(acct(CAT, { CAT, EMB }, "CATTOKEN"), "Cat")
		local function snapshot()
			local out = {}
			for _, g in ipairs(A().Accounts:Groups()) do
				local ids = {}
				for _, m in ipairs(g.members) do ids[#ids + 1] = m.guid .. ":" .. tostring(m.proof) end
				table.sort(ids)
				out[#out + 1] = table.concat(ids, ",") .. "|" .. tostring(g.conflict) .. "|" .. tostring(g.main)
			end
			table.sort(out)
			return table.concat(out, ";")
		end
		local before, sent = snapshot(), #Mock.chat.sent
		local n = 0
		for _ in pairs(S():Records("accounts")) do n = n + 1 end
		M().Rows(); M().Rows({ kind = "tokens" })
		eq(snapshot(), before)
		eq(#Mock.chat.sent, sent)
		local after = 0
		for _ in pairs(S():Records("accounts")) do after = after + 1 end
		eq(after, n)
		eq(#Mock.errors, 0)
	end)
end)

describe("a member", function()
	before_boot(function() guild(3) end)

	it("gets no rows and has no page", function()
		put(acct(BOB, { BOB, BOBALT }, "ONE"), "Bob")
		put(acct(BOBALT, { BOBALT, BOB }, "TWO"), "Bobalt")
		falsy(M().Allowed())
		eq(#M().Rows(), 0)
		falsy(V().Visible())
		falsy(V():Open())
		for _, p in ipairs(A().OfficersView.pages) do
			if p.id == "accounts" then falsy(p.visible()) end
		end
	end)
end)

describe("the page", function()
	before_boot(function() guild(1) end)

	it("opens as a page of the Officers tab, draws the rows and the icon of its tab", function()
		put(acct(BOB, { BOB, BOBALT }, "ONE"), "Bob")
		put(acct(BOBALT, { BOBALT, BOB }, "TWO"), "Bobalt")
		put(acct(CAT, { CAT, EMB }, "CATTOKEN"), "Cat")
		put(acct(EMB, { EMB }, "EMBTOKEN"), "Ember")
		truthy(V():Open())
		eq(A().OfficersView.pageId, "accounts")
		A().OfficersView:Redraw()
		eq(#V().rows, 2)
		local holder = A().OfficersView.frame.holders.accounts
		eq(#holder.table:GetData(), 2)
		eq(A().Shell.PAGE_ICONS["officers:accounts"], "link")
		eq(#Mock.errors, 0)
	end)

	it("the row opens the card of its characters, with no worded button on the row", function()
		put(acct(CAT, { CAT, EMB }, "CATTOKEN"), "Cat")
		put(acct(EMB, { EMB }, "EMBTOKEN"), "Ember")
		local rows = M().Rows()
		deepEq(rows[1].guids, { CAT, EMB })
		truthy(V().Columns()[2].person == false)
		eq(#V().Columns(), 3)
	end)
end)
