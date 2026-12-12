-- Demo: demo mode, an invented guild in every view (SPEC-11 §3, M7.4). Lua 5.1.
-- `/accord demo` enters, the same command (or `/accord demo off`, or the button of the strip) leaves.
--
--   * Sees: Compat answers for the character, the guild and the roster from an overlay (Compat:SetOverlay), so every
--     module reads the invented guild exactly as it would read the real one; the optional native sources (the club's
--     professions and Discord, the guild recipe directory, the bank, the BattleTag) answer "not available" and the views
--     use the shared records of the demo, as they do when the server gives nothing.
--   * Sends nothing: Transport:Send refuses every message with the reason "demo" (the queue stays as it was, and goes out
--     after the exit) and what arrives is dropped; Sync starts no timer.
--   * Saves nothing: Config.db.account and Config.db.char point at deep copies of the saved tables for the whole demo;
--     AzerothAccordDB and AzerothAccordCharDB (what the game writes) are never touched. Whatever is done meanwhile (a like,
--     a request, a main, the theme) goes into the copies, which are thrown away at the exit. The demo never stays on: a
--     /reload or a logout starts from the real data.
--   * The real data comes back untouched; the real guild comes back with a GUILD_CHANGED, so the views redraw as for a
--     change of guild, and the sync starts again (the first HELLO 10-30 seconds later, as at login).
-- The invented guild is in Data/Demo.lua.
-- Bus: DEMO_CHANGED(active) after the mode changed.
local ADDON_NAME, ns = ...
ns = ns or {}
local Demo = {}
ns.Demo, ns.modules = Demo, ns.modules or {}
ns.modules.Demo = Demo

local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring

local state = { active = false, real = nil, readOnly = nil, data = nil, enteredAt = nil, enters = 0 }
Demo.state = state

local function L() return ns.L end
local function compat() return ns.Compat end

function Demo:IsActive() return state.active end

-- The saved table of `scope` ("account" | "char") the game writes, also while the demo works on copies.
function Demo:Real(scope)
	if state.active and state.real then return state.real[scope] end
	return ns.Config and ns.Config.db[scope] or nil
end

---------------------------------------------------------------------------------------------------------------------
-- The overlay: what the game would answer, from the invented guild
---------------------------------------------------------------------------------------------------------------------
local function copyRow(row)
	local out = {}
	for k, v in pairs(row) do out[k] = v end
	return out
end

local function buildOverlay(data)
	local rows, ranks, me = data.roster, data.ranks, data.player
	local online = 0
	for _, r in ipairs(rows) do if r.online then online = online + 1 end end
	local function no() return nil end
	local function empty() return {} end
	local MISSING = compat().MISSING
	return {
		Guild = {
			InGuild = function() return true end,
			Motd = function() return data.motdText or "" end,
			GuildName = function() return data.guildName end,
			PlayerRank = function() return data.guildName, ranks[me.rankIndex + 1].name, me.rankIndex end,
			GuildRealm = no,
			ClubId = no,
			IsGuildLeader = function() return me.rankIndex == 0 end,
			IsOfficer = function() return ranks[me.rankIndex + 1].officer == true end,
			CanViewOfficerNote = function() return true end,
			RequestRoster = function() return compat().AVAILABLE end,   -- nothing to ask: the roster is already here
			MayDo = function() return true end,
			Ranks = function()
				local out = {}
				for i, rank in ipairs(ranks) do out[i] = { index = i - 1, name = rank.name } end
				return out
			end,
			RosterCount = function() return #rows, online end,
			LastOnline = function(index) return rows[index] and rows[index].lastOnlineHours or nil end,
			RosterRow = function(index) return rows[index] and copyRow(rows[index]) or nil end,
			Roster = function()
				local out = {}
				for i, r in ipairs(rows) do out[i] = copyRow(r) end
				return out
			end,
			RankIsOfficer = function(rankIndex)
				if type(rankIndex) ~= "number" then return nil end
				local rank = ranks[rankIndex + 1]
				return rank ~= nil and rank.officer == true
			end,
		},
		Player = {
			Name = function() return me.name end,
			Realm = function() return data.realm end,
			RealmDisplay = function() return data.realm end,
			GUID = function() return me.guid end,
			Level = function() return me.level end,
			ClassID = function() return me.classID end,
			ClassFile = function() return me.classFile end,
			BattleTag = no,
			InfoByGUID = no,
		},
		Club = {
			MemberInfo = no, GuildMembers = no,
			SendBattleTagFriendRequest = function() return MISSING end,
		},
		Skill = {
			-- the invented character's professions (M17.4, SPEC-21 §10)
			Lines = function()
				local out = {}
				for i, line in ipairs(data.levelling and data.levelling.skills or {}) do out[i] = copyRow(line) end
				return out
			end,
		},
		TradeSkill = {
			GuildRecipesEnabled = no,
			QueryGuildMemberRecipes = function() return MISSING end,
			GuildMemberRecipes = no,
			NumGuildTradeSkill = function() return 0 end,
			OwnProfessions = empty, RecipeIDs = no, RecipeInfo = no, BaseProfessionInfo = no, RecipeMeta = no,
			Schematic = no,
			-- the tracker's Create never reaches the game in the demo (M17.5, SPEC-21 §10)
			Craft = function() return MISSING end, SelectRecipe = function() return MISSING end,
			Casting = function() return false end, WindowCorner = no, CraftableCount = no,
		},
		Bank = {
			Enabled = function() return false end,
			NumTabs = function() return 0 end,
			TabInfo = no, Item = no, Money = no, CurrentTab = no,
			QueryTab = function() return MISSING end,
			QueryLog = function() return MISSING end,
			ItemLog = empty, MoneyLog = empty,
		},
		Group = { Invite = function() return false end },   -- an invitation would go to the server
		Chat = { OpenWhisper = function() return false end },
	}
end

---------------------------------------------------------------------------------------------------------------------
-- Enter and leave
---------------------------------------------------------------------------------------------------------------------
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

-- Puts the invented guild into the copies of the saved tables.
local function fill(data, account, char)
	account.token = data.token   -- the token of the invented account: the mutual listing of its characters then holds
	account.chars = { [data.realm] = data.ownChars }
	account.mains = { [data.realm] = data.main }
	account.settings.discord = nil   -- the player's own contact name is not shown
	local guild = { firstSeen = state.enteredAt, lastSeen = state.enteredAt, store = { sets = data.sets },
		likes = data.guildData.likes, bank = data.guildData.bank, officer = data.guildData.officer,
		craftAsks = data.guildData.craftAsks }
	account.guilds = { [data.key] = guild }
	char.outbox = {}
	if data.addons and ns.Features and ns.Features.On("census") then   -- the addon census (SPEC-13 §8)
		data.sets.addons = data.addons
		data.sets.addonpins = data.addonpins
	end
	if data.recruit and ns.Features and ns.Features.On("recruit") then   -- the recruitment text (SPEC-16 §3)
		for set, records in pairs(data.recruit) do
			data.sets[set] = data.sets[set] or {}
			for id, rec in pairs(records) do data.sets[set][id] = rec end
		end
		guild.onboarding = data.onboarding   -- the welcome checklist of a new member (SPEC-16 §5), only here
	end
	if data.news and ns.Features and ns.Features.On("bulletin") then   -- the board of announcements (SPEC-18 §8)
		data.sets.news = data.news
		local read = {}
		for id, rev in pairs(data.newsRead) do read[id] = rev end
		guild.bulletin = { since = state.enteredAt - 30 * 86400, read = read }
	end
	if data.motd and ns.Features and ns.Features.On("bulletin") then   -- the history of the guild message (SPEC-18 §8)
		data.sets.motd = data.motd
		guild.bulletin = guild.bulletin or {}
		local here = {}
		for id, at in pairs(data.motdHere) do here[id] = at end
		guild.bulletin.motdHere = here
		guild.bulletin.motdSeen, guild.bulletin.motdAt = data.motdText, state.enteredAt - 3600
	end
	if data.polls and ns.Features and ns.Features.On("bulletin") then   -- the polls (SPEC-18 §8)
		data.sets.polls, data.sets.ballots = data.polls, data.ballots
		guild.bulletin = guild.bulletin or {}
		local voted = {}
		for id, v in pairs(data.pollsVoted) do voted[id] = { o = v.o, at = v.at } end
		guild.bulletin.voted = voted
	end
	if data.kudos and ns.Features and ns.Features.On("bulletin") then   -- the notes received with likes (SPEC-18 §8)
		guild.bulletin = guild.bulletin or {}
		local kudos = {}
		for e, k in pairs(data.kudos) do kudos[e] = { r = k.r, s = k.s, day = k.day, at = k.at } end
		guild.bulletin.kudos = kudos
	end
	if data.orders and ns.Features and ns.Features.On("econ") then   -- the craft orders (SPEC-17 §11)
		data.sets.orders = data.orders
		data.sets.wish = data.wish                   -- the wishlists (SPEC-17 §11)
		data.sets.board = data.board                 -- the buy and sell board (SPEC-17 §11)
		data.sets.goals = data.goals                 -- the guild goals (SPEC-17 §11)
		account.reagents = data.reagents             -- invented materials, in the copy only
		account.shopping = data.shopping             -- the shopping list and an invented inventory (M13.4), in the copy only
		local C, inv = compat(), data.inventory
		local function at(h) return h and state.enteredAt - h * 3600 or nil end
		-- under the invented realm and character: what the overlay answers once the demo is on
		local me = data.player.guid
		if inv and me then
			account.inventory = { [data.realm] = {
				[me] = { name = data.player.name, faction = C.Player.Faction(), bags = inv.me.bags, bank = inv.me.bank,
					mail = inv.me.mail, bagsAt = at(inv.me.hoursAgo[1]), bankAt = at(inv.me.hoursAgo[2]), mailAt = at(inv.me.hoursAgo[3]) },
				["Player-0-0000DE01"] = { name = inv.alt.name, faction = C.Player.Faction(), bags = inv.alt.bags, bank = inv.alt.bank,
					bagsAt = at(inv.alt.hoursAgo[1]), bankAt = at(inv.alt.hoursAgo[2]) },
			} }
		end
	end
	if data.levelling and ns.Features and ns.Features.On("professions") then   -- the levelling assistant (SPEC-21 §10)
		local d = data.levelling
		account.prof = { obs = d.obs }
		account.reagents = account.reagents or {}
		for recipe, e in pairs(d.reagents) do account.reagents[recipe] = e end
		char.levelling = { line = d.line, learned = { [d.line] = d.learned } }
	end
	if data.rares and ns.Features and ns.Features.On("community") then   -- the rare sightings (SPEC-19 §9)
		local rows = {}
		for i, r in ipairs(data.rares) do
			rows[i] = { u = r.u, n = r.n, c = r.c, z = r.z, s = r.s, at = r.at, by = r.by, byClass = r.byClass }
		end
		guild.community = { me = { rares = true }, demoRares = rows }
	end
	if data.legacy and ns.Features and ns.Features.On("community") then   -- the guild legacy (SPEC-19 §9)
		data.sets.legacy = data.legacy
	end
	if data.builds and ns.Features and ns.Features.On("community") then   -- the guild builds (SPEC-19 §9)
		data.sets.builds = data.builds
	end
	if data.buildkit and ns.Features and ns.Features.On("buildkit") then   -- the Builds destination (SPEC-24 §13)
		data.sets.builds = data.sets.builds or {}
		for id, rec in pairs(data.buildkitBuilds) do data.sets.builds[id] = rec end
		data.sets.buildkit = data.buildkit
	end
	if data.bingo and ns.Bingo and ns.Features and ns.Features.On("community") then   -- bingo and bounties (SPEC-19 §9)
		data.sets.bingo = data.bingo.records
		guild.community = guild.community or { me = {} }
		guild.community.bingoAsked = true
		guild.community.me.bingoShare = true
		-- the squares done of the demo's card: the top row and one more
		local me, week = data.player.guid, ns.Bingo.Week(state.enteredAt)
		if me then
			local counts, card = {}, ns.Bingo.Computed(data.key, week)
			for _, i in ipairs({ 1, 2, 3, 5 }) do
				local goal = ns.BingoGoals.ByID(card[i])
				counts[goal.kind] = goal.n
			end
			guild.community.bingo = { [week] = { [me] = { c = counts } } }
		end
	end
	if data.quiz and ns.Features and ns.Features.On("community") then   -- quiz results and a Secret Santa (SPEC-19 §9)
		data.sets.quiz = data.quiz
		data.sets.santa = data.santa.records
		guild.community = guild.community or { me = {} }
		guild.community.santa = { keys = { [data.santa.event] = data.santa.key },
			sent = { [data.santa.event] = { at = state.enteredAt, ok = true } } }
	end
	if data.quests and ns.Features and ns.Features.On("quests") then   -- the guild's quest logs (SPEC-20 §10)
		data.sets.quests = data.quests
	end
	if data.groups and ns.Features and ns.Features.On("groups") then   -- the group finder (SPEC-13 §6.10)
		data.sets.groups = data.groups.listings
		char.groups = { guild = data.key, next = 1, apps = { [data.groups.own] = data.groups.apps }, mine = {} }
	end
end

-- Enters demo mode. Returns true, or false and a reason ("active", "config", "data").
function Demo:Enter()
	if state.active then return false, "active" end
	local Config, C = ns.Config, compat()
	if not (Config and Config.loaded and C and ns.DemoData and ns.Role and ns.GuildKey) then return false, "config" end
	local now = C.ServerTime()
	local ok, data = pcall(ns.DemoData.Build, now)
	if not ok then
		if ns.Diagnostics then ns.Diagnostics.Capture(data) end
		if geterrorhandler then geterrorhandler()(data) end
		return false, "data"
	end
	state.real = { account = Config.db.account, char = Config.db.char }
	state.readOnly = { account = Config.readOnly.account, char = Config.readOnly.char }
	state.data, state.enteredAt = data, now
	Config.db.account, Config.db.char = Config.Copy(state.real.account), Config.Copy(state.real.char)
	Config.readOnly.account, Config.readOnly.char = nil, nil   -- the copies are free to change: nothing of them is saved
	fill(data, Config.db.account, Config.db.char)
	local set, why = C:SetOverlay(buildOverlay(data))
	if not set then
		Config.db.account, Config.db.char = state.real.account, state.real.char
		Config.readOnly.account, Config.readOnly.char = state.readOnly.account, state.readOnly.char
		state.real, state.data = nil, nil
		if ns.Diagnostics then ns.Diagnostics.Capture("Demo overlay: " .. tostring(why)) end
		if geterrorhandler then geterrorhandler()("Demo overlay: " .. tostring(why)) end
		return false, "data"
	end
	state.active = true
	state.enters = state.enters + 1
	ns.Role:Refresh(true)   -- the demo guild: ROLE_CHANGED and GUILD_CHANGED, so every module takes the demo data
	if ns.Notary then ns.Notary:AddSalt(ns.Config.Base64(data.saltBytes), now - 100 * 86400) end   -- the player is an officer
	emit("DEMO_CHANGED", true)
	return true
end

-- Leaves demo mode: the real tables, the real guild, the sync again. Returns true, or false and "inactive".
function Demo:Exit()
	if not state.active then return false, "inactive" end
	local Config = ns.Config
	state.active = false   -- first: from here on the transport and the sync work as usual
	compat():ClearOverlay()
	Config.db.account, Config.db.char = state.real.account, state.real.char
	Config.readOnly.account, Config.readOnly.char = state.readOnly.account, state.readOnly.char
	state.real, state.readOnly, state.data = nil, nil, nil
	ns.Role:Refresh(true)   -- the real guild (or none): GUILD_CHANGED, and Sync starts again
	emit("DEMO_CHANGED", false)
	return true
end

function Demo:Toggle()
	if state.active then return self:Exit() end
	return self:Enter()
end

---------------------------------------------------------------------------------------------------------------------
-- /accord demo and /accord debug
---------------------------------------------------------------------------------------------------------------------
-- `input` is what was typed after /accord: "demo", "demo off", "demo on".
function Demo.Command(input)
	local word = tostring(input or ""):lower():match("^%s*%S+%s+(%S+)")
	local addon = ns.addon
	local function say(key) if addon then addon:Print(L()[key]) end end
	local wantOn, wantOff = word == "on", word == "off"
	if state.active and not wantOn then
		Demo:Exit()
		say("DEMO_LEFT")
		return
	end
	if not state.active and wantOff then say("DEMO_NOT_ON") return end
	if state.active then say("DEMO_ALREADY") return end
	local ok = Demo:Enter()
	if not ok then say("DEMO_FAILED") return end
	say("DEMO_ENTERED")
	if ns.Shell and not ns.Shell:IsShown() and ns.Window then ns.Window:Open() end
end

function Demo:DebugLines()
	if not state.active then return { "Demo: off" } end
	return { ("Demo: ON since %d s, nothing is sent or saved (entered %d time(s) this session)"):format(
		(compat().ServerTime() - (state.enteredAt or 0)), state.enters) }
end

if ns.addon and ns.addon.AddDebugSection then ns.addon:AddDebugSection("Demo", function() return Demo:DebugLines() end) end
if ns.addon then ns.addon.Demo = Demo end
