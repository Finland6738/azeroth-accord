-- The rare sightings (M15.2; SPEC-19 §3, RARE-01..RARE-04; SPEC-10 Q67): opt-in; asked before sharing, or sent at once;
-- elites by hand; nothing from instances; by whisper only to the members who chose it, never on GUILD, never sent on;
-- NOTHING BEYOND THE ZONE NAME AND THE TIME; the rate, the merge of the same creature, the shape and the time of what
-- arrives; nothing saved; the notice with Share; the command, the page, Settings, What I share, debug and the demo.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Rares end
local function C() return AzerothAccord.Community end
local function V() return AzerothAccord.RaresView end

local ME = "Player-1-0000A001"
local OFF, BOB, EVE = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local FIELDS = { t = true, u = true, n = true, c = true, z = true, s = true, at = true }
local SCARGIL = 14276
local SUBZONE = "Hidden Hollow"

local function setup(features)
	return function(M)
		here = nil
		M.features = features or { community = true }
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = false },
		} }
	end
end

local function now() return GetServerTime() end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end

local sent
local function watch()
	sent = {}
	local T_ = A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		sent[#sent + 1] = { dist = dist, msg = msg, opts = opts or {} }
		return original(self, dist, msg, opts)
	end
end

local function rares()
	local out = {}
	for _, s in ipairs(sent) do if s.msg.t == "RARE" then out[#out + 1] = s end end
	return out
end

-- A guildmate who takes sightings (rs = 1) or not was heard now: in the HELLO, or on the new engine in its own record.
local here
local function heard(name, rs)
	if not Mock.engine then return R():Heard({ t = "HELLO", rs = rs }, name, "GUILD") end
	local S = A().Store
	local guid = S:Member(name).guid
	here = here or {}
	here[name] = { guid = guid, at = now() }
	A().Sync.Peers = function()
		local out = {}
		for n, p in pairs(here) do out[n] = { guid = p.guid, ago = now() - p.at } end
		return out
	end
	truthy(S:Accept("accounts", { id = guid, author = guid, rev = Mock.NextRev("accounts", guid), time = now(), token = "T" .. name, chars = { { guid = guid } }, rs = rs },
		{ sender = name, dist = "GUILD" }))
end

-- Opted in, with Officer and Bob known to take sightings.
local function ready()
	truthy(C():SetMe("rares", true))
	heard("Officer", 1)
	heard("Bob", 1)
	watch()
end

local function creature(fields)
	local c = { id = SCARGIL, name = "Scargil", class = "rare" }
	for k, v in pairs(fields or {}) do c[k] = v end
	Mock.creatures.Set("target", c)
	return c
end

local function see(fields)
	creature(fields)
	Mock.Fire("PLAYER_TARGET_CHANGED")
end

local function message(fields)
	local m = { t = "RARE", u = SCARGIL, n = "Scargil", c = "rare", z = "Hillsbrad Foothills", s = "alive", at = now() }
	for k, v in pairs(fields or {}) do m[k] = v end
	return m
end

local function receive(fields, sender, dist) return R():Receive(message(fields), sender or "Bob", dist or "WHISPER") end

local function why(ok, w) eq(ok, false) return w end

-- Every string anywhere inside `t`.
local function strings(t, out, seen)
	out, seen = out or {}, seen or {}
	if type(t) == "string" then out[#out + 1] = t
	elseif type(t) == "table" and not seen[t] then
		seen[t] = true
		for k, v in pairs(t) do
			strings(k, out, seen)
			strings(v, out, seen)
		end
	end
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
describe("a player who did not choose it", function()
	before_boot(setup())

	it("sends and receives nothing, and the HELLO does not say rs", function()
		watch()
		heard("Bob", 1)
		see()
		Mock.Advance(5)
		eq(#rares(), 0)
		eq(#R():PendingList(), 0)
		eq(why(receive()), "off")
		eq(#R():List(), 0)
		isNil(R().Flag())
		eq(select(2, R():ShareTarget()), "off")
		A().Sync:SendHello()
		for _, s in ipairs(sent) do isNil(s.msg.rs) end
		falsy(A().Shell.Visible(A().Shell.views.rares))
		eq(#Mock.errors, 0)
	end)

	it("says so in the HELLO and the presence reply once it chose it", function()
		watch()
		truthy(C():SetMe("rares", true))
		eq(R().Flag(), 1)
		if Mock.engine then
			A().Accounts:RegisterSelf()
			eq(A().Accounts:BuildRecord().rs, 1, "in the own record: nobody says HELLO")
		else
			A().Sync:SendHello()
			eq(sent[1].msg.rs, 1)
		end
		truthy(A().Shell.Visible(A().Shell.views.rares))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a rare seen (SPEC-19 §3)", function()
	before_boot(setup())

	it("is asked about first, then whispered to the members who chose it, with the zone and the time only", function()
		ready()
		Mock.creatures.Zone("Hillsbrad Foothills", SUBZONE)
		local at = now()
		-- every call that would say where the player stands fails the test
		local forbidden = function() error("a position was read (COM-02)") end
		_G.GetSubZoneText, _G.GetMinimapZoneText, _G.UnitPosition, _G.GetPlayerFacing = forbidden, forbidden, forbidden, forbidden
		if C_Map then C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition = forbidden, forbidden end
		see()
		eq(#rares(), 0, "asked first")
		local waiting = R():PendingList()
		eq(#waiting, 1)
		local count = R():Confirm(waiting[1].id)
		eq(count, 2)
		local out = rares()
		eq(#out, 2)
		local to = {}
		for _, s in ipairs(out) do
			eq(s.dist, "WHISPER")
			eq(s.opts.prio, "BULK")
			eq(s.opts.ttl, 60)
			to[s.opts.target] = true
			for k, v in pairs(s.msg) do
				truthy(FIELDS[k] or k == "v", "a field beyond the sighting: " .. tostring(k))
				if type(v) == "number" and k ~= "v" then truthy(k == "u" or k == "at", "a number that is not u or at: " .. k) end
			end
			eq(s.msg.u, SCARGIL)
			eq(s.msg.n, "Scargil")
			eq(s.msg.z, "Hillsbrad Foothills")
			eq(s.msg.c, "rare")
			eq(s.msg.s, "alive")
			eq(s.msg.at, at)
			falsy(strings(s.msg):find(SUBZONE, 1, true))
		end
		deepEq(to, { Officer = true, Bob = true })
		eq(#R():PendingList(), 0)
		truthy(R():List()[1].mine)
		eq(#Mock.errors, 0)
	end)

	it("is not asked about again for 15 minutes, also when it was ignored", function()
		ready()
		see()
		eq(#R():PendingList(), 1)
		Mock.Advance(121)
		eq(#R():PendingList(), 0, "Share is offered for two minutes")
		see()
		eq(#R():PendingList(), 0)
		Mock.Advance(15 * 60)
		see()
		eq(#R():PendingList(), 1)
	end)

	it("goes out dead when it died while it waited", function()
		ready()
		see()
		see({ dead = true })
		R():Confirm(R():PendingList()[1].id)
		eq(rares()[1].msg.s, "dead")
	end)

	it("is sent at once with 'without asking'; a name plate counts too", function()
		ready()
		truthy(C():SetMe("raresAuto", true))
		Mock.creatures.Set("nameplate1", { id = 99, name = "Setis", class = "rareelite" })
		Mock.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
		eq(#rares(), 2)
		eq(rares()[1].msg.c, "rareelite")
		eq(#R():PendingList(), 0)
	end)

	it("an elite goes only by hand; a normal creature and a player never", function()
		ready()
		truthy(C():SetMe("raresAuto", true))
		see({ class = "elite", name = "Hogger" })
		eq(#rares(), 0)
		eq(R():ShareTarget(), 2)
		eq(rares()[1].msg.c, "elite")
		Mock.Advance(200)
		see({ class = "normal", id = 1, name = "Boar" })
		eq(select(2, R():ShareTarget()), "target")
		Mock.creatures.Set("target", { id = 2, name = "Player", class = "rare", guid = "Player-1-00000001" })
		eq(select(2, R():ShareTarget()), "target")
		eq(#rares(), 2)
	end)

	it("a hidden id goes as 0 and is merged by name", function()
		ready()
		see({ secretGUID = true })
		R():Confirm(R():PendingList()[1].id)
		eq(rares()[1].msg.u, 0)
	end)

	it("nothing leaves from an instance or a battleground", function()
		ready()
		truthy(C():SetMe("raresAuto", true))
		Mock.world.inInstance, Mock.world.instanceType = true, "pvp"
		see()
		eq(select(2, R():ShareTarget()), "instance")
		eq(#rares(), 0)
		eq(#R():PendingList(), 0)
		Mock.world.inInstance = false
	end)

	it("keeps one every 2 minutes and 6 an hour", function()
		ready()
		for i = 1, 8 do
			see({ id = 100 + i, name = "Rare " .. i })
			local count, reason = R():ShareTarget()
			if i <= 6 then eq(count, 2, "sighting " .. i) else eq(reason, "rate", "sighting " .. i) end
			see({ id = 200 + i, name = "Other " .. i })
			eq(select(2, R():ShareTarget()), "rate", "too soon after " .. i)
			Mock.Advance(130)
		end
	end)

	it("goes to 25 members at most, the latest heard first, online ones only", function()
		truthy(C():SetMe("rares", true))
		local members = { { name = "Eve", rank = 3, guid = EVE, online = false } }
		for i = 1, 30 do
			members[#members + 1] = { name = "Member" .. string.char(64 + math.ceil(i / 26)) .. string.char(97 + i % 26), rank = 3,
				guid = ("Player-1-%08X"):format(0xC000 + i), online = true }
		end
		Mock.guild.Set{ name = "Accord", myRank = 3, members = members }
		A().Store:RosterChanged()
		for _, m in ipairs(members) do
			heard(m.name, 1)
			Mock.Advance(1)
		end
		local list = R():Recipients()
		eq(#list, 25)
		eq(list[1], members[#members].name)
		for _, name in ipairs(list) do truthy(name ~= "Eve", "offline") end
		heard(members[#members].name, nil)
		truthy(R():Recipients()[1] ~= members[#members].name, "a HELLO without rs takes it back")
		Mock.Advance(2 * 3600)
		eq(#R():Recipients(), 0, "heard in the last two hours")
	end)

	it("says why when nobody can receive it, and does not count it", function()
		truthy(C():SetMe("rares", true))
		creature()
		eq(select(2, R():ShareTarget()), "nobody")
		heard("Bob", 1)
		eq(R():ShareTarget(), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a sighting received (RARE-01..RARE-04)", function()
	before_boot(setup())

	it("is taken only by whisper, from the roster, with its own fields and a fresh time", function()
		ready()
		eq(why(receive(nil, "Bob", "GUILD")), "dist")
		eq(why(receive(nil, "Stranger")), "member")
		eq(why(receive({ x = 12.5 })), "shape")
		eq(why(receive({ z = ("z"):rep(41) })), "shape")
		eq(why(receive({ n = "a|cff" })), "shape")
		eq(why(receive({ c = "normal" })), "shape")
		eq(why(receive({ u = 1.5 })), "shape")
		eq(why(receive({ at = now() - 601 })), "time")
		eq(why(receive({ at = now() + 61 })), "time")
		eq(#R():List(), 0)
		truthy(receive())
		eq(R():List()[1].by, "Bob")
		contains(table.concat(R():DebugLines()), "received 1")
		falsy(table.concat(R():DebugLines()):find("Scargil", 1, true))
	end)

	it("is merged with the same creature in the same zone, and never sent on", function()
		ready()
		truthy(receive({ at = now() - 30 }))
		truthy(receive({ at = now(), s = "dead" }, "Officer"))
		local rows = R():List()
		eq(#rows, 1)
		eq(rows[1].by, "Bob")
		eq(rows[1].s, "dead")
		deepEq(rows[1].also, { "Officer" })
		contains(V().ByText(rows[1]), "+1")
		Mock.Advance(70)
		truthy(receive({ z = "Azshara" }))
		eq(#R():List(), 2)
		eq(#rares(), 0, "a receiver sends nothing")
		see()
		Mock.creatures.Zone("Hillsbrad Foothills")
		see()
		eq(#R():PendingList(), 1, "only where nobody told the guild yet (Elwynn Forest)")
		eq(select(2, R():ShareTarget()), "recent", "the guild heard of it in Hillsbrad")
	end)

	it("keeps to the rate of a sender", function()
		ready()
		truthy(receive())
		eq(why(receive({ u = 2 })), "rate")
		truthy(receive({ u = 3 }, "Officer"))
		for i = 4, 8 do
			Mock.Advance(61)
			truthy(receive({ u = i }), "sighting " .. i)
		end
		Mock.Advance(61)
		eq(why(receive({ u = 9 })), "rate", "six an hour")
	end)

	it("stays two hours, and nothing of it is saved", function()
		ready()
		truthy(receive({ n = "Zzsecretrare", z = "Zzsecretzone" }))
		Mock.Advance(10)
		contains(strings(A().Config.db), "Zzsecretrare")   -- the notice, while the session lasts
		Mock.Fire("PLAYER_LOGOUT")
		local saved = strings(A().Config.db) .. strings(A().Config.charDb or {}) .. strings(_G.AzerothAccordDB)
			.. strings(_G.AzerothAccordCharDB)
		falsy(saved:find("Zzsecretrare", 1, true))
		falsy(saved:find("Zzsecretzone", 1, true))
		Mock.Advance(2 * 3600)
		eq(#R():List(), 0)
	end)

	it("makes a notice with Share for a rare of mine, and one for a new one of a guildmate", function()
		Mock.Advance(A().Notify.LOGIN_MAX + 5)   -- the window after the login groups and holds the notices
		ready()
		see()
		Mock.Advance(A().Notify.NOTICE_WAIT + 1)
		contains(printed(), "Rare: Scargil in Elwynn Forest")
		local toast = A().Toast
		truthy(toast.current)
		truthy(toast.frame.action:IsShown())
		truthy(toast:Act())
		eq(#rares(), 2)
		truthy(receive({ u = 5, n = "Setis" }))
		Mock.Advance(A().Notify.NOTICE_WAIT + 1)
		contains(printed(), "Seen by the guild: Setis in Hillsbrad Foothills")
		truthy(not toast.current or not toast.frame.action:IsShown(), "no button on it")
	end)

	it("shows nothing and forgets when the player leaves", function()
		ready()
		truthy(receive())
		truthy(C():SetMe("rares", false))
		eq(#R():List(), 0)
		eq(#A().Notify:Entries(), 0)
		eq(why(receive({ u = 2 })), "off")
		eq(#R().state.rows, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the command, the page and the demo", function()
	before_boot(setup())

	it("/accord rares share sends the target, or the sighting that waits", function()
		ready()
		see()
		Mock.creatures.Set("target", nil)
		Mock.Slash("/accord rares share")
		eq(#rares(), 2)
		contains(printed(), "Sighting sent to 2 guildmate(s).")
		Mock.Slash("/accord rares share")
		contains(printed(), "Target a rare or elite creature first.")
	end)

	it("draws the sightings, the waiting one and Share my target", function()
		ready()
		truthy(receive())
		truthy(V():Open())
		Mock.Advance(1)
		eq(#V().rows, 1)
		contains(V().TipLines(V().rows[1])[1], "Scargil")
		see({ id = 7, name = "Setis" })
		V():Redraw()
		truthy(V().frame.wait:IsShown())
		eq(V():ShareWaiting(), 2)
		falsy(V().frame.wait:IsShown())
		eq(#V().rows, 2)
		creature({ class = "normal" })
		isNil(V():Share())
		contains(said(V().frame.note), "Target a rare")
		V():SetSearch("hillsbrad")
		eq(#V().rows, 1)
		eq(#Mock.errors, 0)
	end)

	it("has its switches in Settings and its row in What I share", function()
		truthy(A().Shell:OpenView("settings:community"))
		Mock.Advance(1)
		local page = A().CommunitySettings.frame.communityWidgets
		falsy(page.me.rares:GetChecked())
		falsy(page.me.raresAuto:IsShown())
		falsy(page.guildCard:IsShown(), "officers only")
		page.me.rares:Click()
		truthy(C().Me("rares"))
		truthy(page.me.raresAuto:IsShown())
		local found
		for _, s in ipairs(A().ShareModel.Describe()) do if s.id == "rares" then found = s end end
		contains(table.concat(found.lines, "\n"), "Never where you are in the zone.")
		eq(#Mock.errors, 0)
	end)

	it("shows four invented sightings in the demo and sends nothing", function()
		truthy(A().Demo:Enter())
		watch()
		local rows = R():List()
		eq(#rows, 4)
		eq(rows[3].s, "dead")
		creature()
		eq(select(2, R():ShareTarget()), "demo")
		truthy(V():Open())
		Mock.Advance(2)
		eq(#V().rows, 4)
		eq(#rares(), 0)
		truthy(A().Demo:Exit())
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator: what really travels
---------------------------------------------------------------------------------------------------------------------
describe("rare sightings between clients (the exit criterion of M15)", function()
	it("reach only the members who chose them, by whisper, with nothing beyond the zone name and the time", function()
		local sim = Sim.new{ clients = 6, officers = { 1 }, seed = 152, accounts = true,
			setup = function(M, i) M.features = { community = i ~= 6 } end }
		local wire = {}
		for i = 1, 6 do
			local c = sim:client(i)
			local tr = c:addon().Transport
			local original = tr.wire
			tr.wire = function(prio, text, dist, target, done)
				local m = c:addon().Codec:Decode(text)
				wire[#wire + 1] = { from = i, dist = dist, target = target, msg = m, text = text }
				return original(prio, text, dist, target, done)
			end
			c.Mock.creatures.Zone("Hillsbrad Foothills", "Hidden Hollow")
		end
		sim:advance(60)
		for i = 1, 4 do truthy(sim:client(i):addon().Community:SetMe("rares", true)) end
		sim:advance(1300)   -- every client's next HELLO
		local seer = sim:client(2)
		seer.Mock.creatures.Set("target", { id = SCARGIL, name = "Scargil", class = "rare" })
		seer.Mock.Fire("PLAYER_TARGET_CHANGED")
		local waiting = seer:addon().Rares:PendingList()
		eq(#waiting, 1)
		eq(seer:addon().Rares:Confirm(waiting[1].id), 3)
		sim:advance(120)
		for _, i in ipairs({ 1, 2, 3, 4 }) do eq(#sim:client(i):addon().Rares:List(), 1, "client " .. i) end
		eq(#sim:client(5):addon().Rares:List(), 0, "did not choose it")
		eq(#sim:client(6):addon().Rares:List(), 0, "switch off")
		local count, bytes = 0, 0
		for _, w in ipairs(wire) do
			truthy(type(w.msg) == "table")
			falsy(strings(w.msg):find("Hidden Hollow", 1, true), "the subzone travelled")
			if w.msg.t == "RARE" then
				count, bytes = count + 1, bytes + #w.text
				eq(w.dist, "WHISPER")
				eq(w.from, 2, "a receiver sends nothing on")
				for k, v in pairs(w.msg) do
					truthy(FIELDS[k] or k == "v", "a field beyond the sighting: " .. tostring(k))
					if type(v) == "number" and k ~= "v" then truthy(k == "u" or k == "at", "a number: " .. k) end
				end
				eq(w.msg.z, "Hillsbrad Foothills")
			end
			if w.from == 5 or w.from == 6 then isNil(w.msg.rs) end
		end
		eq(count, 3)
		T.log(("rares: %d B on the wire per whisper"):format(bytes / count))
		truthy(bytes / count <= 200, "a RARE of " .. (bytes / count) .. " B")
		for i = 1, 6 do
			eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i)
			eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i)
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Traffic (SPEC-19 §10.3): 50 clients for 45 minutes, 30 of them opted in, a sighting every 2 minutes.
describe("the traffic of rare sightings", function()
	it("stays within the limits of a guild in step", function()
		local N, OPTED = 50, 30
		local sim = Sim.new{ clients = N, officers = { 1, 11, 21, 31, 41 }, latency = { 0.05, 0.5 }, loss = 0.01, seed = 154, accounts = Mock.engine,   -- on the new engine the choice is in that record
			setup = function(M) M.features = { community = true } end }
		local sentBytes, whispers = {}, 0
		for i = 1, N do
			local tr = sim:client(i):addon().Transport
			local original = tr.wire
			tr.wire = function(prio, text, dist, target, done)
				if text:find("|RARE|", 1, true) then
					sentBytes[i] = (sentBytes[i] or 0) + #text
					whispers = whispers + 1
				end
				return original(prio, text, dist, target, done)
			end
		end
		sim:setStep(0.5)
		sim:advance(60)
		for i = 1, OPTED do truthy(sim:client(i):addon().Community:SetMe("rares", true)) end
		sim:advance(1300)
		sim:resetStats()
		local MINUTES = 45
		for n = 1, math.floor(MINUTES / 2) do
			local c = sim:client((n - 1) % OPTED + 1)
			c.Mock.creatures.Set("target", { id = 1000 + n, name = "Rare " .. n, class = "rare" })
			eq(c:addon().Rares:ShareTarget(), 25, "sighting " .. n)
			sim:advance(120)
		end
		local total, most = 0, 0
		for i = 1, N do
			total = total + (sentBytes[i] or 0)
			most = math.max(most, sentBytes[i] or 0)
		end
		local st = sim:stats()
		T.log(("rares: %d whisper(s), %.0f B/min per client on average for the sightings, %.0f B/min the busiest sender; all traffic %.0f B/min on average, %.0f at most")
			:format(whispers, total / N / MINUTES, most / MINUTES, st.avg.bytesPerMinute, st.max.bytesPerMinute))
		truthy(total / N / MINUTES <= 60, "the sightings, per client")
		truthy(st.avg.bytesPerMinute <= 450, "average " .. st.avg.bytesPerMinute)
		truthy(st.max.bytesPerMinute <= 2048, "busiest client " .. st.max.bytesPerMinute)
		for i = OPTED + 1, N do eq(#sim:client(i):addon().Rares:List(), 0, "client " .. i) end
	end)
end)
