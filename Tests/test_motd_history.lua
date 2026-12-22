-- The history of the guild message (M14.3; SPEC-18 §4; SPEC-10 Q58): two clients that saw the same change keep one
-- entry; a newcomer sees the old messages; a change found at login says between which days; a cleared message; the text
-- without codes and "|"; equal entries in one row; a false entry an officer hides stays hidden; the rate; retention and
-- the most shown; Accord never sets the message; the page, What I share, /accord debug and the demo; the switch
-- "bulletin"; the entries and the traffic between clients.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function H() return AzerothAccord.MotdHistory end
local function V() return AzerothAccord.MotdView end

local ME = "Player-1-0000A001"
local OFF, BOB = "Player-1-000000FF", "Player-1-00000B0B"
local NAME = { [OFF] = "Officer", [BOB] = "Bob" }
local DAY, HOUR = 86400, 3600

local function setup(myRank, features, motd)
	return function(M)
		M.features = features or { bulletin = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 1, motd = motd, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
		} }
		_G.GuildSetMOTD = function() error("Accord set the guild message (BUL-01)") end
		C_GuildInfo.SetMOTD = _G.GuildSetMOTD
	end
end

local function now() return GetServerTime() end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end

-- The game changes the message and says so.
local function change(text)
	Mock.guild.motd = text
	Mock.Fire("GUILD_MOTD", text)
end

local function entry(author, text, fields)
	local at = (fields and fields.at) or now()
	local r = { id = H().Id(text, at), author = author, rev = 1, time = (fields and fields.time) or at, text = text, at = at }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function hiding(author, id, rev, del)
	return { id = "X:" .. id, author = author, rev = rev or 1, time = now(), del = del }
end

local function accept(rec, sender) return S():Accept("motd", rec, { sender = NAME[sender or rec.author], dist = "GUILD" }) end

local function taken(rec, sender)
	local ok, why = accept(rec, sender)
	eq(why, nil)
	eq(ok, true)
end

local function refused(rec, sender, why)
	local ok, w = accept(rec, sender)
	eq(ok, false, "refused: " .. tostring(why))
	eq(w, why)
end

local function texts(list)
	local out = {}
	for i, r in ipairs(list or H():List()) do out[i] = r.text end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("a change seen while playing (SPEC-18 §4.3)", function()
	before_boot(setup(3, nil, "Old"))

	it("is written by a member after 20 to 90 seconds, with who recorded it", function()
		Mock.Advance(62)
		change("New message")
		eq(S():Count("motd"), 0)
		Mock.Advance(19)
		eq(S():Count("motd"), 0)
		Mock.Advance(72)
		eq(S():Count("motd"), 1)
		local row = H():List()[1]
		eq(row.text, "New message")
		isNil(row.after)
		truthy(row.here)
		truthy(row.current)
		eq(row.recorders[1].name, A().Roster:ByGUID(ME).short)
		eq(#Mock.errors, 0)
	end)

	it("is not written when the entry arrived meanwhile", function()
		Mock.Advance(62)
		local at = now()
		change("New message")
		taken(entry(OFF, "New message", { at = at }))
		Mock.Advance(120)
		eq(S():Count("motd"), 1)
		eq(H():List()[1].recorders[1].name, "Officer")
		truthy(H():List()[1].here, "this computer saw it too")
		contains(table.concat(H():DebugLines()), "written 0, not needed 1")
	end)

	it("is a reading in the first minute, not a change", function()
		change("Shown at login")
		Mock.Advance(200)
		eq(S():Count("motd"), 0)
		change("Shown at login")
		Mock.Advance(200)
		eq(S():Count("motd"), 0, "the same text again is no change")
	end)

	it("records a message that was taken away", function()
		Mock.Advance(62)
		change("")
		Mock.Advance(100)
		local row = H():List()[1]
		eq(row.text, "")
		eq(V().MessageText(row), "(cleared)")
	end)

	it("writes at most three entries of its own for a day", function()
		Mock.Advance(62)
		for i = 1, 5 do
			change("Message " .. i)
			Mock.Advance(100)
		end
		eq(S():Count("motd"), 3)
	end)
end)

describe("an officer's wait", function()
	before_boot(setup(1, nil, "Old"))

	it("is 2 to 10 seconds", function()
		Mock.Advance(62)
		change("New message")
		Mock.Advance(1)
		eq(S():Count("motd"), 0)
		Mock.Advance(10)
		eq(S():Count("motd"), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the check after login (SPEC-18 §4.1)", function()
	before_boot(setup(3, nil, "First"))

	local function check()
		truthy(H():LoginCheck())
		Mock.Advance(100)
	end

	it("starts the history with the message of that moment, 120 s after the first HELLO", function()
		A().Bus:Emit("SYNC_HELLO", true)
		Mock.Advance(119)
		eq(S():Count("motd"), 0)
		Mock.Advance(100)
		eq(S():Count("motd"), 1)
		isNil(H():List()[1].after)
		eq(H().Book().motdSeen, "First")
	end)

	it("writes nothing for a client without a message and without anything seen", function()
		Mock.guild.motd = ""
		check()
		eq(S():Count("motd"), 0)
	end)

	it("finds a change made while away, between the last time and now", function()
		check()
		local seen = H().Book().motdAt
		Mock.StepClock(3 * DAY)
		A().Bus:Emit("GUILD_CHANGED", A().GuildKey:Current())   -- another session
		Mock.guild.motd = "Second"
		check()
		local row = H():List()[1]
		eq(row.text, "Second")
		eq(row.after, seen)
		contains(V().DateText(row), "between")
	end)

	it("writes nothing when the entry of the change is already there", function()
		check()
		Mock.StepClock(3 * DAY)
		taken(entry(OFF, "Second", { at = now() - DAY }))
		A().Bus:Emit("GUILD_CHANGED", A().GuildKey:Current())
		Mock.guild.motd = "Second"
		check()
		eq(S():Count("motd"), 2)
	end)

	it("writes nothing on a new computer when the newest entry says the same", function()
		taken(entry(OFF, "First", { at = now() - 60 * DAY }))
		check()
		eq(S():Count("motd"), 1)
	end)

	it("does not write a change twice when it was also seen live before the check", function()
		check()
		A().Bus:Emit("GUILD_CHANGED", A().GuildKey:Current())
		Mock.Advance(62)
		change("Live")
		H():LoginCheck()
		Mock.Advance(200)
		eq(S():Count("motd"), 2)
	end)

	it("moves the last time seen at logout", function()
		check()
		Mock.StepClock(HOUR)
		Mock.Fire("PLAYER_LOGOUT")
		eq(H().Book().motdAt, now())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the records (MOTD-01..MOTD-04)", function()
	before_boot(setup(3, nil, "Now"))

	it("takes an entry of any member, and what an officer relays", function()
		taken(entry(BOB, "From a member"))
		taken(entry(BOB, "Relayed"), OFF)
		refused(entry(OFF, "Forged"), BOB, "relay")
	end)

	it("gives the same id to the same text and day, and keeps one of the two", function()
		Mock.StepClock(HOUR)
		local at = now()
		eq(H().Id("Hello", at), H().Id("Hello", at + 30))
		truthy(H().Id("Hello", at) ~= H().Id("Hello!", at))
		taken(entry(BOB, "Hello", { at = at - 20 }))
		if Mock.engine then   -- "append": the first stays the first on every client, whatever comes later (SPEC-29 §8.5, annex A)
			accept(entry(OFF, "Hello", { at = at }))
			eq(S():Count("motd"), 1)
			eq(S():Get("motd", H().Id("Hello", at)).author, BOB)
			return
		end
		taken(entry(OFF, "Hello", { at = at }))
		refused(entry(BOB, "Hello", { at = at - 20 }), BOB, "older")
		eq(S():Count("motd"), 1)
		eq(S():Get("motd", H().Id("Hello", at)).author, OFF)
	end)

	it("refuses a wrong shape", function()
		local function bad(fields) refused(entry(BOB, "Shape", fields), BOB, "owner") end
		bad({ id = "M:00000000:20260101" })
		bad({ extra = 1 })
		bad({ rev = 2 })
		bad({ after = now() })
		bad({ at = now() - 2 * DAY, time = now() })
		refused(entry(BOB, "a|b"), BOB, "owner")
		refused(entry(BOB, " padded "), BOB, "owner")
		refused(entry(BOB, ("x"):rep(256)), BOB, "owner")
		local full = entry(BOB, ("x"):rep(255), { after = now() - DAY })
		truthy(A().Config.EstimateSize(full) <= 512, A().Config.EstimateSize(full))
		taken(full)
	end)

	it("cleans codes, links and control characters, the same for every client", function()
		eq(H().Clean("|cffff0000Raid|r at |Hitem:1|h[eight]|h\r\n now | then "), "Raid at [eight] now then")
		eq(H().Clean("|cnIMPORTANT_FONT_COLOR:Look|r"), "Look")
		local long = H().Clean(("è"):rep(200))
		eq(#long, 254)
		eq(H().Clean(long), long)
	end)

	it("takes three entries of an author for a day (MOTD-03)", function()
		for i = 1, 3 do taken(entry(BOB, "Number " .. i)) end
		refused(entry(BOB, "Number 4"), BOB, "rate")
		taken(entry(OFF, "Number 4"))
	end)

	it("lets only an officer hide, and a hidden entry stays hidden", function()
		local rec = entry(BOB, "Free gold")
		taken(rec)
		refused(hiding(BOB, rec.id), BOB, "authority")
		taken(hiding(OFF, rec.id))
		deepEq(texts(), {})
		refused(rec, BOB, "same")
		-- this client does not write it again either
		Mock.Advance(62)
		change("Free gold")
		Mock.Advance(200)
		eq(S():Count("motd"), 2)
		deepEq(texts(), {})
		taken(hiding(OFF, rec.id, 2, true))
		deepEq(texts(), { "Free gold" })
		eq(select(2, H():Hide({ rec.id })), "authority")
	end)

	it("makes one row of equal entries one after the other, with the first time", function()
		local t = now()
		taken(entry(BOB, "A", { at = t - 5 * DAY }))
		taken(entry(OFF, "B", { at = t - 4 * DAY }))
		taken(entry(BOB, "Now", { at = t - 3 * DAY }))
		taken(entry(OFF, "Now", { at = t - 2 * DAY }))
		local list = H():List()
		deepEq(texts(list), { "Now", "B", "A" })
		eq(list[1].at, t - 3 * DAY)
		eq(#list[1].ids, 2)
		eq(#list[1].recorders, 2)
		truthy(list[1].current)
		eq(H():Since(), t - 5 * DAY)
		deepEq(texts(H():List({ search = "now" })), { "Now" })
	end)

	it("keeps an entry 180 days and shows the 100 newest", function()
		local t = now()
		for i = 1, 110 do
			local author = i % 2 == 0 and BOB or OFF
			taken(entry(author, "Message " .. i, { at = t - i * DAY }))
		end
		eq(#H():List(), 100)
		eq(H():List()[100].text, "Message 100")
		local old = entry(BOB, "Too old", { at = t - 182 * DAY })
		refused(old, BOB, "expired")
		Mock.StepClock(100 * DAY + 1)
		S():Prune()
		truthy(S():Count("motd") <= 81 and S():Count("motd") >= 79, S():Count("motd"))
		taken(hiding(OFF, H().Id("Message 1", t - DAY)))
		Mock.StepClock(90 * DAY)
		S():Prune()
		eq(S():Count("motd"), 0, "the hiding goes with its entry")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the MOTD history page", function()
	before_boot(setup(1, nil, "Now"))

	local function page()
		truthy(V():Open())
		return V().frame
	end

	it("is a page of Home after Announcements, with the command", function()
		Mock.Slash("/accord motd")
		eq(A().Shell.content.dest, "home")
		local keys = {}
		for i, p in ipairs(A().Shell:PageList("home")) do keys[i] = p.key end
		deepEq(keys, { "actions:inbox", "actions:notices", "news", "motd" })
		Mock.Slash("/accord help")
		contains(printed(), "/accord motd")
		eq(#Mock.errors, 0)
	end)

	it("says when there is nothing", function()
		local f = page()
		truthy(f.empty:IsShown())
		contains(f.empty:GetText(), "No guild message recorded yet.")
		falsy(f.table:IsShown())
		falsy(f.hide:IsShown())
		contains(said(f.note), "does not say who wrote")
		eq(#Mock.errors, 0)
	end)

	it("lists newest first, sorts by every column and marks the current one", function()
		taken(entry(BOB, "Zulu", { at = now() - 3 * DAY }))
		taken(entry(BOB, "Now", { at = now() - 2 * DAY }))
		taken(entry(OFF, "Alpha", { at = now() - DAY }))
		local f = page()
		deepEq(texts(f.table:GetData()), { "Alpha", "Now", "Zulu" })
		f.table:Click("message")
		deepEq(texts(f.table:GetData()), { "Alpha", "Now", "Zulu" })
		f.table:Click("message")
		deepEq(texts(f.table:GetData()), { "Zulu", "Now", "Alpha" })
		f.table:Click("status")
		eq(f.table:GetData()[1].text, "Now")
		eq(V().StatusText(f.table:GetData()[1]), "Current")
		contains(f.since:GetText(), "History since")
		local tip = V().TipLines(f.table:GetData()[1])
		local all = {}
		for _, l in ipairs(tip) do all[#all + 1] = type(l) == "table" and l.text or l end
		contains(table.concat(all, "\n"), "Recorded by Bob")
		V():SetSearch("zul")
		deepEq(texts(f.table:GetData()), { "Zulu" })
		eq(#Mock.errors, 0)
	end)

	it("lets an officer hide on the second click, and show again", function()
		local rec = entry(BOB, "Free gold")
		taken(rec)
		local f = page()
		V():Select(rec.id)
		truthy(f.hide:IsShown())
		f.hide:Click()
		eq(f.hide:GetLabel(), "Confirm")
		isNil(S():Get("motd", "X:" .. rec.id))
		f.hide:Click()
		truthy(S():Get("motd", "X:" .. rec.id))
		truthy(V().rows[1].hidden, "an officer still sees it")
		eq(V().StatusText(V().rows[1]), "Hidden")
		eq(f.hide:GetLabel(), "Show again")
		f.hide:Click()
		falsy(V().rows[1].hidden)
		eq(S():Get("motd", "X:" .. rec.id).del, true)
		V():Press(rec.id)
		V():Press(rec.id)
		truthy(V().rows[1].hidden, "and hides it once more")
		eq(#Mock.errors, 0)
	end)

	it("shows What I share and counts in /accord debug, without the text there", function()
		Mock.Advance(62)
		change("Secret words")
		Mock.Advance(20)
		local found
		for _, s in ipairs(A().ShareModel.Describe()) do if s.id == "motd" then found = s end end
		truthy(found)
		contains(table.concat(found.lines, "\n"), "Secret words")
		local report = A().Diagnostics.Report()
		contains(report, "MOTD: 1 entr(ies), 0 hidden")
		-- the whole text: "Secret" alone is also in the line of the Secret Santa
		falsy(report:find("Secret words", 1, true))
	end)

	it("has five messages in the demo, one between two days and one hidden", function()
		truthy(A().Demo:Enter())
		local list = H():List()
		eq(#list, 5)
		local between, hidden = 0, 0
		for _, r in ipairs(list) do
			if r.after then between = between + 1 end
			if r.hidden then hidden = hidden + 1 end
		end
		eq(between, 1)
		eq(hidden, 1)
		truthy(list[1].current)
		truthy(V():Open())
		Mock.Fire("GUILD_MOTD", "In the demo")
		Mock.Advance(200)
		eq(#H():List(), 5)
		eq(#Mock.errors, 0)
		A().Demo:Exit()
		eq(S():Count("motd"), 0)
	end)
end)

describe("the page for a member", function()
	before_boot(setup(3, nil, "Now"))

	it("has no button, and no hidden entry", function()
		local rec = entry(BOB, "Free gold")
		taken(rec)
		taken(entry(BOB, "Now"))
		taken(hiding(OFF, rec.id))
		truthy(V():Open())
		deepEq(texts(V().rows), { "Now" })
		V():Select(V().rows[1].id)
		falsy(V().frame.hide:IsShown())
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the history with the switch off", function()
	before_boot(setup(1, { bulletin = false }, "Old"))

	it("records, takes and shows nothing", function()
		falsy(S().IsActive("motd"))
		Mock.Advance(62)
		change("New")
		A().Bus:Emit("SYNC_HELLO", true)
		Mock.Advance(300)
		falsy(H():LoginCheck())
		eq(S():Count("motd"), 0)
		refused(entry(OFF, "x"), OFF, "set")
		isNil((A().GuildKey:Data().bulletin or {}).motdSeen)
		falsy(V():Open())
		falsy(A().Shell:OpenView("motd"))
		deepEq(H():List(), {})
		Mock.Slash("/accord help")
		falsy(printed():find("/accord motd", 1, true))
		Mock.Slash("/accord motd")
		contains(printed(), "Unknown command 'motd'")
		for _, s in ipairs(A().ShareModel.Describe()) do truthy(s.id ~= "motd") end
		falsy(A().Diagnostics.Report():find("MOTD:", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the history between clients", function()
	local function simulated(M)
		M.features = { bulletin = true }
		M.guild.motd = "Welcome"
	end

	-- The game changes the message: every client has it, those online are told.
	local function set(sim, text)
		for i = 1, sim:count() do
			local c = sim:client(i)
			c.Mock.guild.motd = text
			if c.online then c.Mock.Fire("GUILD_MOTD", text) end
		end
	end

	local function held(sim, i, text)
		local n = 0
		for _, rec in pairs(sim:client(i):addon().Store:Records("motd")) do
			if rec.text == text then n = n + 1 end
		end
		return n
	end

	it("keeps one entry when clients saw the same change, and a newcomer sees it (criterion)", function()
		local sim = Sim.new{ clients = 5, officers = { 1, 2 }, offline = { 5 }, setup = simulated, accounts = true, seed = 144 }
		sim:advance(300)
		set(sim, "Raid tonight")
		sim:advance(200)
		for i = 1, 4 do eq(held(sim, i, "Raid tonight"), 1, "client " .. i) end
		local id = next(sim:client(1):addon().Store:Records("motd"))
		truthy(id)
		sim:client(5):login()
		truthy(sim:advanceUntil(function() return held(sim, 5, "Raid tonight") == 1 end, 25 * 60), "the one away")
		sim:advance(300)
		for i = 1, 5 do
			eq(held(sim, i, "Raid tonight"), 1, "client " .. i)
			eq(held(sim, i, "Welcome"), 1, "the first message, client " .. i)
			eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i)
		end
	end)

	it("keeps one entry also when the two writes cross", function()
		local sim = Sim.new{ clients = 2, officers = { 1, 2 }, setup = simulated, accounts = true, seed = 145, latency = 20 }
		sim:advance(300)
		for i = 1, 2 do sim:client(i):addon().MotdHistory.OFFICER_WAIT = { 3, 3 } end
		set(sim, "Crossed")
		sim:advance(6)
		eq(held(sim, 1, "Crossed"), 1)
		eq(held(sim, 2, "Crossed"), 1)
		sim:advance(120)
		local a, b
		for id, rec in pairs(sim:client(1):addon().Store:Records("motd")) do
			if rec.text == "Crossed" then a = rec b = sim:client(2):addon().Store:Get("motd", id) end
		end
		truthy(b, "the same id on both")
		eq(a.author, b.author)
		eq(a.at, b.at)
	end)

	-- The scenario of M10.8 (SPEC-18 §9.3): 50 clients, 45 minutes of churn; with `with`, the message changes every 10
	-- minutes, seen by every client online.
	local function churn(with)
		local N_ = 50
		local sim = Sim.new{ clients = N_, officers = { 1, 11, 21, 31, 41 }, latency = { 0.05, 0.5 }, loss = 0.01, seed = 42,
			setup = simulated }
		sim:setStep(0.5)
		local rand = function() return Sim.draw(sim) end
		local writes = {}
		local function writeNext(c)
			writes[c.index] = (writes[c.index] or 0) + 1
			local S_, guid = c:addon().Store, c:guid()
			truthy(S_:Put("accounts", guid, { token = "T" .. c.index, chars = { { guid = guid } }, n = writes[c.index] }))
		end
		for i = 1, N_ do writeNext(sim:client(i)) end
		sim:advance(30 * 60)
		for i = 2, N_, 2 do sim:client(i):logout() end
		sim:resetStats()
		local changes = 0
		for step = 1, 90 do
			for i = 1, N_ do
				local c = sim:client(i)
				local r = rand()
				if c.online then
					if r < 0.04 then c:logout()
					elseif r < 0.08 then writeNext(c)
					end
				elseif r < 0.06 then
					c:login()
					if not writes[i] then writeNext(c) end
				end
			end
			if with and step % 20 == 1 then
				changes = changes + 1
				set(sim, ("Message %d: "):format(changes) .. ("m"):rep(230))
			end
			sim:advance(30)
		end
		sim:advance(120)
		local perText = {}
		for i = 1, N_ do
			local c = sim:client(i)
			if c.online then
				for _, rec in pairs(c:addon().Store:Records("motd")) do
					if rec.text:find("^Message ") then
						perText[rec.text] = perText[rec.text] or {}
						perText[rec.text][rec.id] = true
					end
				end
				for why, n in pairs(c:addon().Store.stats.reasons) do fail("client " .. i .. " refused " .. n .. " for " .. why) end
				eq((c:addon().Transport:Stats().quarantined or 0), 0)
			end
		end
		local entries, written = 0, 0
		for _, ids in pairs(perText) do for _ in pairs(ids) do entries = entries + 1 end end
		for i = 1, N_ do
			if sim:client(i).online then
				local line = sim:client(i):addon().MotdHistory:DebugLines()[1]
				written = written + tonumber(line:match("written (%d+)"))
			end
		end
		return sim:stats(), changes, entries, written
	end

	it("writes one entry per change and stays inside the shared traffic budget (SPEC-09 §7)", function()
		local base = churn(false)
		local st, changes, entries, written = churn(true)
		T.log(("motd: churn %.0f B/min per client on average (%.0f without), %.0f at most (%.0f); %d changes, %d entries, "
			.. "%d writes by the clients online at the end"):format(st.avg.bytesPerMinute, base.avg.bytesPerMinute,
			st.max.bytesPerMinute, base.max.bytesPerMinute, changes, entries, written))
		eq(changes, 5)
		eq(entries, changes, "one entry per change")
		truthy(st.avg.bytesPerMinute <= 450, "churn average " .. st.avg.bytesPerMinute)
		truthy(st.max.bytesPerMinute <= 2048, "churn busiest client " .. st.max.bytesPerMinute)
	end)
end)
