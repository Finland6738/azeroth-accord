-- Bus: a tiny internal publish/subscribe (no dependency on the client). Lua 5.1. Modules talk to each other through
-- the Bus and their public functions only (SPEC-01 §3). A listener that raises never stops the others: the error is
-- caught with xpcall, recorded for /accord debug and passed to the game's error handler, once per text per session.
-- Adapted from Azeroth Guild Finder (Core/Bus.lua), same owner, GPL-3.0 (ADR 0018).
--
-- Events (arguments in order):
--   CONFIG_LOADED()                                   Core/Config.lua; the SavedVariables are loaded and sanitized.
--   STORE_CHANGED(set, id, origin, what)              Net/Store.lua; a record was written ("local"), arrived ("remote") or was
--                                                     restored ("backup"). `what`, from the new sync engine only (M30.1): "new",
--                                                     "changed", "deleted" or "gone" (not here any more).
--   CONFIG_CHANGED(path)                              Core/Config.lua; Config:Set stored a value ("account.settings.theme"). The
--                                                     look (UI/Theme.lua) repaints from it; SETTINGS_CHANGED below is the
--                                                     one the settings page emits for an option the player changed.
--   THEME_CHANGED(themeId)                            UI/Theme.lua; the theme was applied (every themed region is repainted).
--   VISION_CHANGED(mode)                              UI/Theme.lua; the colour-vision mode changed ("normal", "rg", "by"):
--                                                     a view redraws the cues it put in its texts (ui-style §10).
--   FEATURE_CHANGED(id, state)                        Core/Compat.lua; a module learned whether a feature capability
--                                                     works ("available", "missing", "unknown"), SPEC-01 §5.
--   ROLE_CHANGED(role, guildKey, oldRole, oldGuildKey) Core/Role.lua; role is "none"|"member"|"officer"|"gm", emitted
--                                                     only when the role or the guild key changed.
--   GUILD_CHANGED(guildKey, oldGuildKey)              Core/Role.lua; the character joined, left or changed guild (either
--                                                     key may be nil). Not for a moment without an answer (#683).
--                                                     Modules drop what they hold of the old guild.
--   SETTINGS_CHANGED(key)                             Data/SettingsModel.lua; an option ("notifyOfficer", "notifyDecision"), the "main", the
--                                                     "columns", "notify" (an output of the notices) or "clear" (guild data cleared) changed.
--   INTEGRATIONS_CHANGED()                            Data/Integrations.lua; a known raid or loot addon was detected again with
--                                                     another status, version or level (M10.2).
--   SOURCES_CHANGED()                                 Data/Integrations.lua; the officers' choice of a source per datum changed
--                                                     (locally, from an officer, or a change of guild).
--   SEASON_CHANGED()                                  Data/Season.lua; a season or a declaration changed (written here or
--                                                     received), or the source of the season roster changed (M10.3).
--   AVAILABILITY_CHANGED()                            Data/Availability.lua; the guild's availability map or the own one may
--                                                     have changed, collected for a second (M10.8).
--   RALLY_CHANGED(id)                                 Data/Rallies.lua; a rally, or an answer to it, changed (nil: several)
--   FDCP_CHANGED(event)                               Data/FDCP.lua; FDCP's public API said its data changed (READY,
--                                                     SEASON_CHANGED, POOL_CHANGED, CREDITS_CHANGED, NIGHT_CHANGED or
--                                                     RULES_CHANGED), while the guild uses FDCP as a source (M11.7).
--   LOOT_CHANGED()                                    Data/Loot.lua; the loot system or addon, the census or the guild
--                                                     changed
--   HANDBOOK_CHANGED(id)                              Data/Handbook.lua; a handbook page arrived, was written or deleted
--                                                     (nil: several), M11.2.
--   HANDBOOK_CONFLICT(id)                             Data/Handbook.lua; this account's edit of a page was replaced by
--                                                     another writer's edit of the same revision, or its row was dismissed.
--   TRIALS_CHANGED(guid)                              Data/Trials.lua; a trial or a trial note arrived or was written (guid:
--                                                     the character on trial; nil: several), M12.3.
--   CHARACTER_GUILD_CHANGED(guid, from, to)           Data/Accounts.lua; the guild read for one of the account's characters
--                                                     is not the one held before (guild keys, "" = none), M12.4.
--   ONBOARDING_CHANGED()                              Data/Onboarding.lua; the welcome checklist appeared, was dismissed or
--                                                     one of its items changed, M12.4.
--   MENTORS_CHANGED()                                 Data/Mentors.lua; a mentor offer arrived, was written or taken back
--                                                     (or the guild changed), M12.5.
--   ORDERS_CHANGED(id)                                Data/Orders.lua; a craft order or the crafter's part of it arrived or was
--                                                     written, or an earlier craft request was dismissed (nil: several), M13.2.
--   REAGENTS_CHANGED(recipe)                          Data/Reagents.lua; the game gave the materials of a recipe, new or
--                                                     changed, M13.3.
--   WISHLIST_CHANGED(guid)                            Data/Wishlist.lua; a character's wishlist arrived or was written, M13.3.
--   DEMAND_CHANGED()                                  Data/Demand.lua; the material demand may have changed (1 s after what
--                                                     it is computed from), M13.3.
--   INVENTORY_CHANGED(guid)                           Data/Inventory.lua; the bags, bank or mail of a character of this
--                                                     account were read and changed, M13.4 (M17 listens too).
--   PRICES_CHANGED()                                  Data/Prices.lua; Accord's own auction prices were written (a full
--                                                     scan read, or results the player browsed), M13.4.
--   PRICES_SCAN()                                     Data/Prices.lua; the auction house opened or closed, or a full scan
--                                                     started, was refused or ended, M13.4.
--   SHOPPING_CHANGED()                                Data/Shopping.lua; the shopping list or what it is computed from
--                                                     changed (0.2 s after), M13.4.
--   BOARD_CHANGED(id)                                 Data/Board.lua; a post of the buy and sell board or an answer to it
--                                                     arrived or was written (id: the post; nil: several, or an author was
--                                                     hidden or shown again), M13.5.
--   GOALS_CHANGED(id)                                 Data/Goals.lua; a guild goal arrived or was written (id), or the
--                                                     progress of the goals may have changed (nil, 1 s after the bank
--                                                     changed), M13.9.
--   NEWS_CHANGED(id)                                  Data/News.lua; an announcement, the choice of its writers or a
--                                                     removal arrived or was written (id: the record), or one was marked
--                                                     read (id; nil: all of them), M14.2.
--   COMMUNITY_CHANGED()                               Data/Community.lua; a switch of the guild or of the player changed (M15)
--   BINGO_CHANGED(week)                               Data/Bingo.lua; a square was ticked, or a card or result changed (nil:
--                                                     the switches changed), M15.4.
--   BOUNTY_CHANGED(id)                                Data/Bingo.lua; a bounty, claim or award changed (id: the record)
--   QUIZ_QUESTION(runId, i)                           Data/Quiz.lua; an officer asked question i of a quiz (M15.5)
--   QUIZ_CHANGED(runId)                               Data/Quiz.lua; a run, a receipt, a result or a deck changed
--   SANTA_CHANGED(eventId)                            Data/Santa.lua; a Secret Santa event, a join, a key or the draw
--   QUESTS_CHANGED(guid)                              Data/QuestLog.lua; a character's quest log record arrived, changed or
--                                                     went (nil: several), M16.2.
--   QUEST_TITLES_CHANGED()                            Data/QuestTitle.lua; the game loaded a quest's title (M16.3)
--   PROF_SKILLS_CHANGED(skillLine, oldRank, newRank)  Data/ProfSkills.lua; the level or the maximum of one of the
--                                                     character's professions changed (or it was dropped), M17.3.
--   PROF_SEEN_CHANGED(what, skillLine)                Data/ProfSeen.lua; what the game showed of nodes ("nodes"),
--                                                     locked boxes ("boxes") or a Forever skill ("log") changed, or a
--                                                     name arrived ("names"), M17.6.
--   PROF_THRESHOLDS_CHANGED(skillLine)                Data/SkillThresholds.lua; the window's colours changed the
--                                                     thresholds of some recipe, or the learned recipes changed, M17.3.
--   PROF_ROUTE_CHANGED(skillLine, what)               Data/ProfRoute.lua; a route held went "stale" (its inputs changed;
--                                                     once per burst) or a computation is "done", M17.3.
--   BUILDS_CHANGED(id)                                Data/Builds.lua; a guild build changed (nil: the list), M15.6
--   BUILDS_PICK_CHANGED()                             UI/BuildsShell.lua; the class, content or spec chosen, M18.8
--   BUILDKIT_CHANGED(id)                              Data/BuildKit.lua; a gear set (stat priority, guide) changed, M18.10
--   GPROFILE_CHANGED()                                Data/GuildProfile.lua; the guild's public profile changed, M20.2
--   TABARD_UPDATED()                                  UI/Emblem.lua; the guild tabard may have changed (GUILDTABARD_UPDATE), M20.3
--   LEGACY_CHANGED(id)                                Data/Legacy.lua; an entry of the guild legacy changed (nil: the list)
--   RARE_SEEN(id)                                     Data/Rares.lua; a sighting is new or changed (nil: the list changed)
--   MOTD_CHANGED(text)                                Data/MotdHistory.lua; the game shows a guild message different from
--                                                     the one read before in this session, M14.3.
--   MOTD_HISTORY_CHANGED()                            Data/MotdHistory.lua; an entry of the history or its hiding arrived
--                                                     or was written, or this client saw a change, M14.3.
--   POLLS_CHANGED(id)                                 Data/Polls.lua; a poll or a ballot arrived or was written, or this
--                                                     account's vote was queued or settled (id: the poll; nil: several),
--                                                     M14.4.
--   KUDOS_RECEIVED(e)                                 Data/Kudos.lua; a note that came with a like was kept here (e: the
--                                                     ledger entry of the like), M14.5.
--   KUDOS_CHANGED()                                   Data/Kudos.lua; the notes received or the queue of notes changed,
--                                                     M14.5.
--   DEMO_CHANGED(active)                              Core/Demo.lua; demo mode started (true) or ended (false), M7.4.
--   BACKUP_IMPORTED(summary)                          Data/Backup.lua; a personal backup was imported ({ chars, settings,
--                                                     records, token }), M7.5. SETTINGS_CHANGED("backup") follows.
--   TIMELINE_CHANGED()                                Data/Timeline.lua; the observed roster changes of the guild changed (an
--                                                     event was written, or a record arrived from another officer), M8.2.
--   ACTIONS_CHANGED()                                 Data/Actions.lua; the list of the Action Center changed (M9.2).
--   NOTICE_POSTED(entry)                              Data/Notify.lua; a new entry of the history of notices (M9.3).
--   NOTICES_CHANGED()                                 Data/Notify.lua; the history changed (posted, read, cleared, or
--                                                     another guild).
--   DIGEST_CHANGED()                                  Data/Digest.lua; the card of the login digest changed (new lines,
--                                                     closed, or another guild), M9.5.
--   GROUPS_CHANGED(id)                                Data/Groups.lua; a listing of the guild group finder changed (written,
--                                                     received, closed by itself or removed; nil: several), M9.6.
--   APPLICANTS_CHANGED(id)                            Data/Groups.lua; the applications of a listing changed on the
--                                                     leader's client or the candidate's, M9.6.
--   CENSUS_CHANGED()                                  Data/Census.lua; what the addon census counts changed (a record, the
--                                                     roster, the accounts, the guild), collected for a second, M9.9.
--   OFFICER_PURGED(removed)                           Data/Officer.lua; the officer data was deleted from this computer because
--                                                     no character of the account is an officer any more (SPEC-12 OFF-10).
--   NOTICE_OUT(entry)                                 Data/Notify.lua; a notice comes out on screen (UI/Toast.lua shows or
--                                                     queues its box), M36.2.
--   NOTICES_FREE()                                    Data/Notify.lua; nothing holds the notices, or a batch comes out: the
--                                                     boxes that wait are shown, before the new ones, M36.2.
--   NOTICES_DROPPED()                                 Data/Notify.lua; another guild: every box, shown or waiting, goes.
--   NOTICE_MUTED(entry, key)                          Data/Notify.lua; the player switched off the kind of `entry` from its
--                                                     notice; `key`: the locale key of the module's answer.
--   BANK_WAITING_CHANGED(count)                       Data/BankInbox.lua; the requests waiting for an officer were counted
--                                                     again (the badges of the guild tab and of the pages), M36.2.
--   FRIENDS_CHANGED()                                 Data/Contacts.lua; the game's friend list changed (the member card).
-- The last six stand where Data/ called a view: they are delivered while Accord is paused too, as those calls were made.
-- Later modules add their events here.
local ADDON_NAME, ns = ...
ns = ns or {}
local Bus = {}
ns.Bus, ns.modules = Bus, ns.modules or {}
ns.modules.Bus = Bus

local pcall, xpcall, type, tostring, ipairs, pairs = pcall, xpcall, type, tostring, ipairs, pairs
local MAX_ERRORS = 10
local MAX_REPORTED = 50   -- distinct texts sent to the game's handler: a text with a changing value cannot flood it

-- delivered while the overload guard has paused Accord too: each stands where a module of Data/ called a view (M36.2)
local WHILE_PAUSED = { NOTICE_OUT = true, NOTICES_FREE = true, NOTICES_DROPPED = true, NOTICE_MUTED = true,
	BANK_WAITING_CHANGED = true, FRIENDS_CHANGED = true }

local listeners = {}   -- event -> array of functions
Bus.errors = {}        -- the last MAX_ERRORS: { event = , message = }
Bus.errorCount = 0
local reported, reportedCount = {}, 0   -- error text -> true: already sent to the game's error handler

-- Subscribes `fn` to `event`. The same function is registered once per event. Returns true when added.
-- The list of an event is never changed in place: On and Off put a new one. So Emit walks the list it took without
-- copying it first (2026-12-06: a copy of up to 71 listeners was made for every record received).
local sites = {}       -- listener -> "File.lua:123", where it was registered (the label of a slow listener)

function Bus:On(event, fn)
	if type(event) ~= "string" or type(fn) ~= "function" then return false end
	local list = listeners[event] or {}
	local new = {}
	for i, f in ipairs(list) do
		if f == fn then return false end
		new[i] = f
	end
	new[#new + 1] = fn
	listeners[event] = new
	if ns.Perf and ns.Perf.Caller and not sites[fn] then sites[fn] = ns.Perf.Caller(3) end
	return true
end

-- Unsubscribes `fn` (or every listener of `event` when `fn` is nil). Returns true when something was removed.
function Bus:Off(event, fn)
	local list = listeners[event]
	if not list then return false end
	if fn == nil then listeners[event] = nil return true end
	local new, found = {}, false
	for _, f in ipairs(list) do
		if f == fn and not found then found = true else new[#new + 1] = f end
	end
	if not found then return false end
	listeners[event] = #new > 0 and new or nil
	return true
end

local function record(event, message)
	Bus.errorCount = Bus.errorCount + 1
	Bus.errors[#Bus.errors + 1] = { event = event, message = tostring(message):sub(1, 160) }
	if #Bus.errors > MAX_ERRORS then table.remove(Bus.errors, 1) end
end

-- xpcall's message handler: it runs before the stack unwinds, so the game's error handler (and the addons that collect
-- errors) reads the stack of the failing listener. A handler that raises is ignored.
local function report(err)
	local text = tostring(err)
	if ns.Diagnostics then ns.Diagnostics.Capture(err) end   -- Last errors of /accord debug
	if not reported[text] and reportedCount < MAX_REPORTED and type(geterrorhandler) == "function" then
		reported[text], reportedCount = true, reportedCount + 1
		pcall(function() geterrorhandler()(err) end)
	end
	return err
end

-- Calls every listener of `event` in subscription order; returns the number of listeners that ran without error.
-- The list is copied first, so a listener may subscribe or unsubscribe while the event is delivered.
function Bus:Emit(event, ...)
	local list = listeners[event]
	if not list then return 0 end
	local ok = 0
	local Perf = ns.Perf
	-- the overload guard: Accord paused itself (Core/Perf.lua)
	if Perf and Perf.Paused() and not WHILE_PAUSED[event] then return 0 end
	local started = Perf and Perf.Start("bus", event)   -- /accord debug: the time of every event's listeners
	local clock = started and debugprofilestop or nil
	for i = 1, #list do   -- `list` is never changed in place (see On)
		local f = list[i]
		local t0 = clock and clock()
		local success, err = xpcall(f, report, ...)   -- the client's xpcall forwards the arguments
		if success then ok = ok + 1 else record(event, err) end
		if t0 then
			local ms = clock() - t0
			-- a listener that took a millisecond or more is listed by itself, under the line that registered it
			if ms >= Perf.LISTENER then Perf.Note("listener", event .. " @ " .. (sites[f] or "?"), ms) end
		end
	end
	if started then Perf.Stop("bus", event, started) end
	return ok
end

-- Emit inside a job of the executor (Core/Executor.lua, SPEC-28 SYN-52): `yield` is called between two listeners, so
-- the listeners of one event may be spread over frames. The event's whole time is not one entry of /accord debug (it may
-- span frames): the job's slices are, and a listener of a millisecond or more is listed by itself as with Emit. Without
-- `yield` this is Emit.
function Bus:EmitPaced(yield, event, ...)
	if type(yield) ~= "function" then return self:Emit(event, ...) end
	local list = listeners[event]
	if not list then return 0 end
	local Perf = ns.Perf
	if Perf and Perf.Paused() then return 0 end
	local clock = Perf and type(debugprofilestop) == "function" and debugprofilestop or nil
	local ok = 0
	for i = 1, #list do   -- `list` is never changed in place (see On)
		local f = list[i]
		local t0 = clock and clock()
		local success, err = xpcall(f, report, ...)
		if success then ok = ok + 1 else record(event, err) end
		if t0 then
			local ms = clock() - t0
			if ms >= Perf.LISTENER then Perf.Note("listener", event .. " @ " .. (sites[f] or "?"), ms) end
		end
		if i < #list then yield() end
	end
	return ok
end

function Bus:ListenerCount(event)
	local list = listeners[event]
	return list and #list or 0
end

function Bus:DebugLines()
	local lines, events = {}, 0
	for event, list in pairs(listeners) do
		events = events + 1
		lines[#lines + 1] = ("%s: %d listener(s)"):format(event, #list)
	end
	table.sort(lines)
	table.insert(lines, 1, ("Events: %d with listeners, %d listener error(s)"):format(events, Bus.errorCount))
	for _, e in ipairs(Bus.errors) do lines[#lines + 1] = ("  error in %s: %s"):format(e.event, e.message) end
	return lines
end

if ns.addon then
	ns.addon.Bus = Bus
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Events", function() return Bus:DebugLines() end) end
end
