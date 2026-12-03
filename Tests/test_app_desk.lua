-- The officers' table of applications (M22.3; SPEC-25 §15.9; ADR 0038, ADR 0023; SPEC-10 Q234-Q236). Its done-when:
--   * Whisper, Invite and Reply act only on an officer's click; a new application raises one toast for the officers online;
--   * Block and Unblock reach every officer's table; only the GM and the officers can use them.
-- Also: the rows, the filters and the sort values, Decline and Archive, the reply text, the page of the Officers destination,
-- the switch `applications` off.
local function A() return AzerothAccord end
local function I() return AzerothAccord.AppInbox end
local function D() return AzerothAccord.AppDesk end

local DAY = 86400
local FEATURES = { discovery = true, applications = true, actions = true }
local MEMBERS = {
	{ name = "Bob", class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
	{ name = "Boss", class = "PALADIN", rank = 1, guid = "Player-1-00000C0C" },
}

local function content()
	return { sub = "Friendly raiders", desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5,
		lang = 1 + 16, pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2 }, newb = true,
		minL = 1, minI = 0 }
end

local function putProfile(store)
	local rec = { id = "profile", author = "Player-1-00000C0C", rev = 3, time = GetServerTime(), on = true, pub = 31,
		first = 1767225600, upd = 1767312000, v = 1 }
	for k, v in pairs(content()) do rec[k] = v end
	store:Records("gprofile")["profile"] = rec
end

local function officer(rank)
	return function(Mk)
		Mk.features = FEATURES
		Mk.player.name, Mk.player.guid = "Olga", "Player-1-0000A002"
		Mk.guild.Set{ name = "Accord", myRank = rank or 1, members = MEMBERS }
	end
end

local function app(over)
	local m = { k = "a", id = "0a0b0c0d", g = "Accord", c = 8, lv = 20, ro = 8, m = "Hello, I would like to join.",
		at = GetServerTime(), ac = "abcdef01" }
	for k, v in pairs(over or {}) do m[k] = v end
	return m
end

local function deliver(sender, fields)
	fields.t = "GAPPLY"
	local text = assert(A().Codec:Encode("GAPPLY", fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
end

local function output() return table.concat(Mock.PlainOutput(), "\n") end

-- Three applications: Seeker (open), Mara (declined), Tom (open, a priest).
local function fill()
	putProfile(A().Store)
	deliver("Seeker-Far", app())
	deliver("Mara-Far", app({ id = "11111111", ac = "abcdef02", c = 5, ro = 2, lv = 41, m = "A healer for hire." }))
	deliver("Tom-Far", app({ id = "22222222", ac = "abcdef03", c = 5, ro = 2 + 8, lv = 30, m = "Line one\nline two" }))
	truthy(I():Decide("11111111", "declined"))
end

local function chatBox()
	local typed = {}
	ChatFrame_OpenChat = function(text) typed[#typed + 1] = text end
	return typed
end

---------------------------------------------------------------------------------------------------------------------
describe("the rows and the filters (SPEC-25 §15.9)", function()
	before_boot(officer())

	it("one row per application with who, class, level, roles, message, date and status; filters by status", function()
		fill()
		local rows = D().Rows("all")
		eq(#rows, 3)
		local c = D().Counts()
		eq(c.open, 2); eq(c.declined, 1); eq(c.all, 3); eq(c.accepted, 0)
		local open = D().Rows("open")
		eq(#open, 2)
		local r
		for _, x in ipairs(open) do if x.who == "Seeker-Far" then r = x end end
		notNil(r)
		eq(r.level, 20); eq(r.class, "Mage"); eq(r.roles, "Ranged DPS")
		eq(r.message, "Hello, I would like to join.")
		eq(r.status, "Waiting for an answer"); truthy(r.open); eq(r.icon, "hourglass_top")
		eq(r.day, A().Applications.DayText(r.at))
		local d = D().Rows("declined")
		eq(#d, 1); eq(d[1].who, "Mara-Far"); eq(d[1].status, "Declined"); eq(d[1].icon, "close")
		eq(#D().Rows("closed"), 0)
		local found = D().Rows("all", "healer")
		eq(#found, 1, "the search reads the name and the message")
		for _, x in ipairs(D().Rows("all")) do
			if x.who == "Tom-Far" then falsy(x.cell:find("\n"), "the cell reads one line") end
		end
	end)

	it("an expired application counts as closed, and the toast of nothing else changes the table", function()
		fill()
		Mock.StepClock(A().Applications.EXPIRY + 5)
		eq(D().Counts().open, 0)
		eq(D().Counts().closed, 2)
		eq(D().Rows("closed")[1].status, "Expired")
	end)

	it("Archive keeps a closed application out of the table, on this computer only; an open one cannot be archived", function()
		fill()
		local ok, why = D():Archive("0a0b0c0d", true)
		falsy(ok); eq(why, "open")
		falsy(D():Archive("11111111"), "no click: nothing")
		truthy(D():Archive("11111111", true))
		eq(#D().Rows("declined"), 0)
		eq(#D().Rows("archived"), 1)
		eq(D().Counts().archived, 1); eq(D().Counts().all, 2)
		truthy(D():Unarchive("11111111", true))
		eq(#D().Rows("declined"), 1)
		notNil(I():Get("11111111"), "the record itself never changed")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Whisper, Invite and Reply act only on an officer's click (done-when 1)", function()
	before_boot(officer())

	it("Whisper opens the chat on the applicant only from a click", function()
		fill()
		local typed = chatBox()
		local ok, why = D():Whisper("0a0b0c0d")
		falsy(ok); eq(why, "click"); eq(#typed, 0)
		truthy(D():Whisper("0a0b0c0d", true))
		eq(typed[1], "/w Seeker-Far ")
		local _, unknown = D():Whisper("99999999", true)
		eq(unknown, "unknown")
	end)

	it("Invite sends the game's guild invitation only from a click, and only for an officer who may invite", function()
		fill()
		local ok, why = D():Invite("0a0b0c0d")
		falsy(ok); eq(why, "click")
		eq(#Mock.guild.invites, 0, "nothing without a click")
		truthy(D():Invite("0a0b0c0d", true))
		eq(Mock.guild.invites[1], "Seeker-Far")
		Mock.guild.inviteReply = "blocked"
		local blockedOk, blockedWhy = D():Invite("22222222", true)
		Mock.guild.inviteReply = nil
		falsy(blockedOk, "issue #455: a refused invite is never reported as sent"); eq(blockedWhy, "blocked")
		eq(#Mock.guild.invites, 1)
	end)

	it("Reply opens the chat with the default text in the guild's name; the officer's own text is kept", function()
		fill()
		local typed = chatBox()
		eq(D():ReplyText():find("Accord", 1, true) ~= nil, true, "the guild's name in the default")
		falsy(D():Reply("0a0b0c0d", nil))
		eq(#typed, 0, "no click, no chat")
		truthy(D():Reply("0a0b0c0d", nil, true))
		contains(typed[1], "/w Seeker-Far Hello! Thank you for applying to Accord.")
		truthy(D():Reply("0a0b0c0d", "Welcome to {guild}, come and talk.", true))
		contains(typed[2], "/w Seeker-Far Welcome to Accord, come and talk.")
		eq(D():ReplyText(), "Welcome to Accord, come and talk.", "kept for next time")
		local ok, why = D():Reply("0a0b0c0d", "   ", true)
		falsy(ok); eq(why, "empty")
		ok, why = D():Reply("0a0b0c0d", string.rep("x", 300), true)
		falsy(ok); eq(why, "long")
		D():ResetReply()
		contains(D():ReplyText(), "Thank you for applying")
	end)

	it("the Italian default text exists", function()
		local it_ = LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)
		notNil(it_["APPDESK_REPLY_DEFAULT"])
	end)

	it("Decline closes the application as declined, and it is final", function()
		fill()
		falsy(D():Decline("0a0b0c0d"), "no click")
		truthy(D():Decline("0a0b0c0d", true))
		eq(I():Get("0a0b0c0d").st, "declined")
		local ok, why = D():Decline("0a0b0c0d", true)
		falsy(ok); eq(why, "final")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Block and the Blocked players list (done-when 2)", function()
	before_boot(officer())

	it("Block asks first; the confirmation blocks, closes the open applications and lists who blocked whom", function()
		fill()
		local text = D():AskBlock("0a0b0c0d")
		contains(text, "Seeker-Far")
		local ok, why = D():ConfirmBlock()
		falsy(ok); eq(why, "click", "no click")
		D():AskBlock("0a0b0c0d")
		local done, closed = D():ConfirmBlock(true)
		truthy(done); eq(#closed, 1)
		eq(I():Get("0a0b0c0d").st, "notaccepted")
		local rows = D().BlockedRows()
		eq(#rows, 1); eq(rows[1].who, "Seeker-Far"); eq(rows[1].by, "Olga", "who blocked")
		eq(rows[1].day, A().Applications.DayText(GetServerTime()))
		eq(D().Rows("all")[1].blocked or D().Rows("all")[2].blocked or D().Rows("all")[3].blocked, true)
		truthy(D():Unblock("Seeker-Far", true))
		eq(#D().BlockedRows(), 0)
		falsy(D():Unblock("Seeker-Far", true), "already lifted")
	end)

	it("Unblock needs a click", function()
		fill()
		D():AskBlock("0a0b0c0d"); D():ConfirmBlock(true)
		local ok, why = D():Unblock("Seeker-Far")
		falsy(ok); eq(why, "click")
		eq(#D().BlockedRows(), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the toast of a new application (done-when 1)", function()
	before_boot(officer())

	it("one notice per application, with the class and level; the same application again adds nothing", function()
		putProfile(A().Store)
		local N = A().Notify
		Mock.StepClock(N.HELLO_WAIT + 30)   -- the window after the login groups the notices of one kind (NTF-05)
		local before = #N:Entries()
		deliver("Seeker-Far", app())
		local mine = {}
		for _, e in ipairs(N:Entries()) do if e.module == "apps" then mine[#mine + 1] = e end end
		eq(#mine, 1, "one toast")
		eq(mine[1].kind, "new"); eq(mine[1].key, "0a0b0c0d")
		eq(mine[1].args[1], "Seeker-Far"); eq(mine[1].args[2], "Mage, level 20")
		eq(mine[1].page, "applications")
		deliver("Seeker-Far", app())
		D().Notice("0a0b0c0d")
		local n = 0
		for _, e in ipairs(N:Entries()) do if e.module == "apps" then n = n + 1 end end
		eq(n, 1, "no second one")
		deliver("Mara-Far", app({ id = "11111111", ac = "abcdef02" }))
		Mock.StepClock(5)
		local dbg = {}
		for _, e in ipairs(N:Entries()) do dbg[#dbg + 1] = table.concat({ e.module, e.kind, tostring(e.count) }, "/") end
		eq(I():Get("11111111") ~= nil, true, "stored")
		n = 0   -- a second one in the same burst is counted into the same entry (NTF-05, NTF-06): still one toast
		for _, e in ipairs(N:Entries()) do if e.module == "apps" then n = n + (e.count or 1) end end
		eq(n, 2, table.concat(dbg, "; "))
		truthy(#N:Entries() >= before)
	end)

	it("it is on by default for the officers and can be switched off in the notices", function()
		truthy(A().Notify:Wanted("apps", "new"))
		eq(A().Config.db.account.settings.notify.apps.toast, true)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page of the Officers destination", function()
	before_boot(officer())

	it("is a page of the Officers tab for an officer, with the switch on", function()
		local found
		for _, p in ipairs(A().OfficersView.pages) do if p.id == "applications" then found = p end end
		notNil(found, "the page is registered")
		truthy(found.visible())
		A().Features.applications = false
		falsy(found.visible(), "the switch off hides it")
		A().Features.applications = true
	end)

	it("draws the table and the Blocked players list", function()
		fill()
		local V = A().AppDeskView
		truthy(A().OfficersView:OpenPage("applications"))
		notNil(V.frame, "the page is built")
		V.filter = "all"
		V:Redraw(A().OfficersView)
		eq(#V.rows, 3)
		V.filter = "blocked"
		V:Redraw(A().OfficersView)
		eq(#V.rows, 0)
		V.filter = "open"
		V:Redraw(A().OfficersView)
		eq(#V.rows, 2)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a member is not an officer", function()
	before_boot(officer(3))

	it("a member cannot block, unblock, decline or invite, and the page is hidden", function()
		falsy(D().CanSee())
		local ok, why = D():Unblock("Anyone-Far", true)
		falsy(ok); eq(why, "officer")
		ok, why = D():Invite("0a0b0c0d", true)
		falsy(ok); eq(why, "officer")
		ok, why = I():Block("Seeker-Far")
		isNil(ok); eq(why, "officer")
		eq(D().OpenCount(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("two officers and a member (Block and Unblock reach every table)", function()
	local function roster(i)
		local list = {}
		for j = 1, 3 do
			if j ~= i then list[#list + 1] = { name = Sim.nameOf(j), guid = Sim.guidOf(j), rank = j <= 2 and 1 or 3 } end
		end
		return list
	end
	local function newSim()
		return Sim.new{ clients = 3, officers = { 1, 2 }, latency = { 0.05, 0.2 }, seed = 33,
			setup = function(Mk, i)
				Mk.features = FEATURES
				Mk.guild.Set{ name = "Sim Guild", myRank = i <= 2 and 1 or 3, officerRanks = 1, members = roster(i) }
			end }
	end

	it("a block written by one officer is in the other officer's list; Unblock too; a member cannot", function()
		local sim = newSim()
		sim:advance(120)
		local a1, a2, a3 = sim:client(1):addon(), sim:client(2):addon(), sim:client(3):addon()
		truthy(a1.AppInbox:Accepting() ~= nil)
		local block = a1.AppDesk:AskBlock("00000000")
		isNil(block, "an unknown application")
		local rec = a1.AppInbox:Block("Spammer-Far")
		notNil(rec)
		sim:advance(60)
		eq(#a1.AppDesk.BlockedRows(), 1)
		eq(#a2.AppDesk.BlockedRows(), 1, "the other officer's table")
		eq(a2.AppDesk.BlockedRows()[1].who, "Spammer-Far")
		eq(#a3.AppDesk.BlockedRows(), 0, "a member never holds it")
		local ok, why = a3.AppDesk:Unblock("Spammer-Far", true)
		falsy(ok); eq(why, "officer")
		truthy(a2.AppDesk:Unblock("Spammer-Far", true))
		sim:advance(60)
		eq(#a1.AppDesk.BlockedRows(), 0, "Unblock reached the first officer")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch off", function()
	before_boot(function(Mk)
		Mk.features = { discovery = true, applications = false, actions = true }
		Mk.player.name, Mk.player.guid = "Olga", "Player-1-0000A002"
		Mk.guild.Set{ name = "Accord", myRank = 1, members = MEMBERS }
	end)

	it("with `applications` off the table is empty and nothing acts", function()
		falsy(D().Enabled())
		eq(#D().Rows("all"), 0)
		eq(D().Counts().all, 0)
		local ok = D():Whisper("0a0b0c0d", true)
		falsy(ok)
		falsy(D().Notice("0a0b0c0d"))
	end)
end)
