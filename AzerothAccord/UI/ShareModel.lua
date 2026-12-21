-- ShareModel: what this character publishes to the guild, set by set, as the records the client last sent (SPEC-11 §5,
-- M7.6). Pure Lua, no frame; UI/SharePanel.lua draws it. Lua 5.1.
-- The content comes from the records of the Store whose `author` is this character, the same ones the sync sends (every
-- local write goes out as REC) or keeps in the queue: it is read, never recomputed from the game.
--   ShareModel.Describe(at)   -> list of rows in ShareModel.ORDER, each { id, set, to, when, lines = { text, ... }, records,
--                                rev (the highest), updated (the newest `time`), age (text), always = bool | nil }
--   ShareModel.Add(id, def)   another data set (M9.9, the addon list): def = { order, title, to, when, always,
--                                build(me, at) -> lines, records }
-- Without a guild only the rows with `guildless` show (M24.5: Guild catalogue), with a guild only the others.
-- The page only shows: it has no switch (owner, 2026-11-30, ADR 0031). `always` marks a row the addon sends with no
-- choice of the player.
-- A row with `visible` shows only while that function says true. A row with `feature` shows only while that switch of
-- Core/Features.lua is on.
local ADDON_NAME, ns = ...
ns = ns or {}
local L = ns.L
local Model = {}
ns.ShareModel, ns.modules = Model, ns.modules or {}
ns.modules.ShareModel = Model

local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber
local sort, concat, max = table.sort, table.concat, math.max

Model.COPLAY_DAYS = 7           -- the days of co-play the panel lists
Model.REQUESTS = 5              -- the bank requests it lists
Model.ADDONS = 5                -- the addons it names

local function S() return ns.Store end
local function me() return ns.Compat and ns.Compat.Player.GUID() end
local function now() return ns.Compat and ns.Compat.ServerTime() or time() end

-- The records of `set` written by `guid`, in the order of their ids.
local function own(set, guid)
	local out = {}
	if not (S() and guid) then return out end
	for id, rec in pairs(S():Records(set)) do
		if type(rec) == "table" and rec.author == guid then
			out[#out + 1] = rec
		end
	end
	sort(out, function(a, b) return tostring(a.id) < tostring(b.id) end)
	return out
end

local function summary(recs)
	local rev, updated = 0, nil
	for _, r in ipairs(recs) do
		rev = max(rev, r.rev or 0)
		if type(r.time) == "number" and (not updated or r.time > updated) then updated = r.time end
	end
	return rev, updated
end

---------------------------------------------------------------------------------------------------------------------
-- The data sets
---------------------------------------------------------------------------------------------------------------------
local builders = {}

builders.contacts = function(guid)
	local rec = S():Get("contacts", guid)
	if not rec then return { L["SHARE_NOTHING_YET"] }, {} end
	return {
		L["SHARE_BATTLETAG"]:format(rec.battleTag or L["SHARE_NONE"]),
		L["SHARE_DISCORD"]:format(rec.discord or L["SHARE_NONE"]),
	}, { rec }
end

builders.recipes = function(guid)
	local recs, lines = own("recipes", guid), {}
	for _, r in ipairs(recs) do
		lines[#lines + 1] = L["SHARE_RECIPE_LINE"]:format(tostring(r.name or r.skillLine or "?"), r.rank or 0, r.maxRank or 0, r.n or 0)
	end
	if #lines == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end

builders.coplay = function(guid)
	local recs = own("coplay", guid)
	local days, order = {}, {}
	for _, r in ipairs(recs) do
		local d = days[r.day]
		if not d then d = { pairs = 0, minutes = 0 } days[r.day] = d order[#order + 1] = r.day end
		for _, minutes in pairs(r.pairs or {}) do
			d.pairs = d.pairs + 1
			d.minutes = d.minutes + (tonumber(minutes) or 0)
		end
	end
	sort(order, function(a, b) return a > b end)
	local lines = {}
	for i = 1, math.min(#order, Model.COPLAY_DAYS) do
		local day, d = order[i], days[order[i]]
		lines[#lines + 1] = L["SHARE_COPLAY_DAY"]:format(("%04d-%02d-%02d"):format(day / 10000, day / 100 % 100, day % 100), d.pairs, d.minutes)
	end
	if #lines == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	lines[#lines + 1] = L["SHARE_COPLAY_NAMES"]
	return lines, recs
end

builders.bank = function(guid)
	local recs, lines = own("bank", guid), {}
	for _, r in ipairs(recs) do
		if r.kind == "tab" then lines[#lines + 1] = L["SHARE_BANK_TAB"]:format(tostring(r.name or r.tab or "?"), r.n or 0)
		elseif r.kind == "money" then lines[#lines + 1] = L["SHARE_BANK_MONEY"]:format(math.floor((r.money or 0) / 10000))
		elseif r.kind == "log" then lines[#lines + 1] = L["SHARE_BANK_LOG"]:format(r.tab or 0, r.n or 0) end
	end
	if #lines == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end

builders.bankreq = function(guid)
	local mine = {}
	if S() then
		for id, rec in pairs(S():Records("bankreq")) do
			if type(rec) == "table" and rec.requester == guid then mine[#mine + 1] = rec end
		end
	end
	sort(mine, function(a, b) return (tonumber(tostring(a.id):match(":(%d+)$")) or 0) > (tonumber(tostring(b.id):match(":(%d+)$")) or 0) end)
	local lines, recs = {}, {}
	for i = 1, math.min(#mine, Model.REQUESTS) do
		local r = mine[i]
		recs[#recs + 1] = r
		local n, status = tostring(tostring(r.id):match(":(%d+)$") or "?"), tostring(r.status or "?")
		lines[#lines + 1] = type(r.tip) == "number" and L["SHARE_REQUEST_GIFT"]:format(n, status, math.floor(r.tip / 10000))
			or L["SHARE_REQUEST_LINE"]:format(n, status)
	end
	if #lines == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end

builders.likes = function()
	local n = ns.Likes and ns.Likes:GivenCount() or 0
	return { L["SHARE_LIKES_GIVEN"]:format(n) }, {}
end

builders.hello = function()
	local v = ns.Compat and ns.Compat.AddonVersion and ns.Compat.AddonVersion() or nil
	if not v and C_AddOns and C_AddOns.GetAddOnMetadata then v = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") end
	local lines = { L["SHARE_HELLO_LINE"]:format(tostring(v or "?")) }
	local input = ns.InputDevice and ns.InputDevice.Read()
	lines[#lines + 1] = L["SHARE_INPUT_LINE"]:format(input == 1 and L["SHARE_INPUT_PAD"] or input == 2 and L["SHARE_INPUT_MOUSE"]
		or L["SHARE_INPUT_UNKNOWN"])
	-- the new sync engine (M30.5): what its lists say of this computer, as numbers
	local node = ns.Store:OnEngine() and ns.Engine.Live.state.node
	if node and node.writer then
		local n = 0
		for shelf = 1, node:IsOfficer() and 3 or 2 do for _ in pairs(node.ledger:Entries(node.writer.key.writer, shelf)) do n = n + 1 end end
		lines[#lines + 1] = L["SHARE_ENGINE_LISTS"]:format(n)
	end
	return lines, {}
end

builders.officer = function(guid)
	local ledger = 0
	for _, r in ipairs(own("likes", guid)) do ledger = ledger + 1 end
	local lines = { L["SHARE_OFFICER_LEDGER"]:format(ledger) }
	local records = {}
	if ns.Store and ns.Store.IsActive("addonpins") then   -- the pinned addons this officer changed last
		for _, r in ipairs(own("addonpins", guid)) do
			lines[#lines + 1] = L["SHARE_OFFICER_PINS"]:format(#r.l)
			records[#records + 1] = r
		end
	end
	if not (ns.Store and ns.Store.IsActive("guildcfg")) then return lines, records end
	local cfg = own("guildcfg", guid)
	lines[#lines + 1] = L["SHARE_OFFICER_CFG"]:format(#cfg)
	for _, r in ipairs(cfg) do records[#records + 1] = r end
	return lines, records
end

-- The officer tools (SPEC-12 §7): the roster changes this character observed, by month, and where they stay.
builders.otools = function(guid)
	local recs = own("timeline", guid)
	local months, order = {}, {}
	for _, r in ipairs(recs) do
		local month = math.floor((tonumber(r.day) or 0) / 100)
		if not months[month] then months[month] = 0 order[#order + 1] = month end
		months[month] = months[month] + (type(r.ev) == "table" and #r.ev or 0)
	end
	sort(order, function(a, b) return a > b end)
	local lines = {}
	for i = 1, math.min(#order, 3) do
		local m = order[i]
		lines[#lines + 1] = L["SHARE_TL_MONTH"]:format(("%04d-%02d"):format(math.floor(m / 100), m % 100), months[m])
	end
	-- the absences this officer set and the tiers it chose (M8.3)
	local set = {}
	for _, r in ipairs(own("absence", guid)) do
		if ns.Absence and ns.Absence.KindOf(r) == "off" then set[#set + 1] = r end
	end
	local cfg = own("ocfg", guid)
	if #set > 0 then lines[#lines + 1] = L["SHARE_ABSENCE_SET"]:format(#set) end
	-- the extended notes this officer wrote (M8.5): a count, never a text
	local notes = {}
	for _, r in ipairs(own("onotes", guid)) do if r.text ~= "" then notes[#notes + 1] = r end end
	if #notes > 0 then lines[#lines + 1] = L["SHARE_NOTES_WRITTEN"]:format(#notes) end
	-- the trials and trial notes this officer wrote (M12.3, SPEC-16 §8): counts, never a text
	local trials = {}
	if ns.Trials and ns.Trials.Enabled() then
		local nt, nn = 0, 0
		for _, r in ipairs(own("trials", guid)) do
			local kind = ns.Trials.KindOf(r)
			if kind == "T" then nt = nt + 1 trials[#trials + 1] = r
			elseif kind == "N" and r.text ~= "" then nn = nn + 1 trials[#trials + 1] = r end
		end
		if nt + nn > 0 then lines[#lines + 1] = L["SHARE_TRIALS_WRITTEN"]:format(nt, nn) end
	end
	-- the attendances of guild events this officer confirmed (M32.8) and the warnings they gave or took back (M32.9): counts, never who
	local attended, warned = {}, 0
	if ns.GuildEventLog and ns.GuildEventLog.CanSee() then attended = own("eventlog", guid) end
	for _, r in ipairs(attended) do if type(r.id) == "string" and r.id:sub(1, 2) == "W:" then warned = warned + 1 end end
	if #attended > warned then lines[#lines + 1] = L["SHARE_ATTENDANCE_WRITTEN"]:format(#attended - warned) end
	if warned > 0 then lines[#lines + 1] = L["SHARE_WARNINGS_WRITTEN"]:format(warned) end
	for _, r in ipairs(cfg) do
		if ns.Inactivity and ns.Inactivity.ValidConfig(r) then
			lines[#lines + 1] = L["SHARE_TIERS"]:format(table.concat(r.tiers, " / "))
		end
	end
	for _, list in ipairs({ set, cfg, notes, trials, attended }) do for _, r in ipairs(list) do recs[#recs + 1] = r end end
	if #lines == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	if not (ns.Officer and ns.Officer.ChannelProven()) then lines[#lines + 1] = L["SHARE_OTOOLS_LOCAL"] end
	return lines, recs
end

-- The declared absence of this character (SPEC-12 §7): only the return date, to the officers only.
builders.absence = function(guid)
	local lines, recs = {}, {}
	for _, r in ipairs(own("absence", guid)) do
		if ns.Absence and ns.Absence.KindOf(r) == "self" then
			recs[#recs + 1] = r
			lines[#lines + 1] = r["until"] == 0 and L["SHARE_ABSENCE_CLEARED"] or L["SHARE_ABSENCE_UNTIL"]:format(ns.Absence.DayText(r["until"]))
		end
	end
	if #lines == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end

-- id, locale keys of the title and of "who receives it / when", the builder, the switch key
Model.ORDER = {}
Model.DEFS = {}
local function define(id, def)
	def.id = id
	if not Model.DEFS[id] then Model.ORDER[#Model.ORDER + 1] = id end
	Model.DEFS[id] = def
end
-- The addon census (SPEC-13 §8.3): how many addons the own record lists and the first of them.
builders.addons = function(guid)
	local rec = S():Get("addons", guid)
	local lines, recs = {}, { rec }
	if not rec then
		lines[1] = L["SHARE_NOTHING_YET"]
	elseif rec.del == true then
		lines[1] = L["SHARE_ADDONS_WITHDRAWN"]
	else
		local names = {}
		for i = 1, math.min(#(rec.l or {}), Model.ADDONS) do names[i] = tostring(rec.l[i][3] or rec.l[i][1]) end
		local count = #(rec.l or {})
		lines[1] = L["SHARE_ADDONS_COUNT"]:format(count)
		if count > #names then lines[2] = L["SHARE_ADDONS_FIRST"]:format(concat(names, ", "), count - #names)
		else lines[2] = concat(names, ", ") end
		if rec.more then lines[#lines + 1] = L["SHARE_ADDONS_MORE"]:format(rec.more) end
	end
	lines[#lines + 1] = L["SHARE_ADDONS_NAMES"]
	return lines, recs
end

define("contacts", { set = "contacts", build = builders.contacts, title = "SHARE_CONTACTS", to = "SHARE_TO_GUILD", when = "SHARE_WHEN_CHANGE", always = true })
define("recipes", { set = "recipes", build = builders.recipes, title = "SHARE_RECIPES", to = "SHARE_TO_GUILD", when = "SHARE_WHEN_PROFESSION" })
define("coplay", { set = "coplay", build = builders.coplay, title = "SHARE_COPLAY", to = "SHARE_TO_GUILD", when = "SHARE_WHEN_HOURLY", always = true })
define("bank", { set = "bank", build = builders.bank, title = "SHARE_BANK", to = "SHARE_TO_GUILD_OFFICERS", when = "SHARE_WHEN_BANK" })
define("bankreq", { set = "bankreq", build = builders.bankreq, title = "SHARE_BANKREQ", to = "SHARE_TO_GUILD", when = "SHARE_WHEN_REQUEST" })
define("likes", { build = builders.likes, title = "SHARE_LIKES", to = "SHARE_TO_NOTARY", when = "SHARE_WHEN_LIKE" })
define("hello", { build = builders.hello, title = "SHARE_HELLO", to = "SHARE_TO_GUILD", when = "SHARE_WHEN_HELLO" })
define("absence", { set = "absence", build = builders.absence, title = "SHARE_ABSENCE", to = "SHARE_TO_OFFICERS_ONLY", when = "SHARE_WHEN_ABSENCE" })
define("officer", { build = builders.officer, title = "SHARE_OFFICER", to = "SHARE_TO_OFFICERS", when = "SHARE_WHEN_OFFICER", officersOnly = true })
define("otools", { set = "timeline", build = builders.otools, title = "SHARE_OTOOLS", to = "SHARE_TO_OFFICER_CHANNEL", when = "SHARE_WHEN_OTOOLS", officersOnly = true })

-- The welcome checklist (M12.4, SPEC-16 §8): listed to say that nothing of it is shared.
define("welcome", { feature = "recruit", title = "SHARE_WELCOME", to = "SHARE_TO_LOCAL", when = "SHARE_WHEN_NEVER",
	build = function() return { L["SHARE_WELCOME_TEXT"] }, {} end })

-- Another data set (SPEC-11 §5): def = { build(guid, at) -> lines, records; title, to, when (locale keys); always; order }.
function Model.Add(id, def)
	if type(id) ~= "string" or type(def) ~= "table" or type(def.build) ~= "function" then return false end
	local fresh = Model.DEFS[id] == nil
	def.id = id
	Model.DEFS[id] = def
	if fresh then
		local at = tonumber(def.order) or #Model.ORDER + 1
		table.insert(Model.ORDER, math.min(math.max(1, at), #Model.ORDER + 1), id)
	end
	return true
end

-- With a guild, the sets it publishes there; without one, only what a character without a guild sends (`guildless`).
function Model.Describe(at)
	at = at or now()
	local guid = me()
	local rows = {}
	if not (guid and S()) then return rows end
	local guildless = not (ns.GuildKey and ns.GuildKey:Current())
	for _, id in ipairs(Model.ORDER) do
		local def = Model.DEFS[id]
		local visible = (def.guildless == true) == guildless
			and (not def.officersOnly or (ns.Role ~= nil and ns.Role:IsOfficer()))
			and (def.visible == nil or def.visible() == true)
			and (def.feature == nil or (ns.Features ~= nil and ns.Features.On(def.feature)))
		if visible then
			local lines, recs = def.build(guid, at)
			local rev, updated = summary(recs or {})
			local row = { id = id, set = def.set, title = L[def.title], to = L[def.to], when = L[def.when], lines = lines or {},
				records = #(recs or {}), rev = rev, updated = updated, always = def.always }
			if updated then row.age = L["SHARE_UPDATED"]:format(ns.Provenance.AgeText(ns.Provenance.Age(updated, at))) end
			rows[#rows + 1] = row
		end
	end
	return rows
end

-- the own season declarations (M10.3, SPEC-14 §4); an officer's seasons are under the officer's row of guild settings
builders.season = function(guid)
	local lines, recs = {}, {}
	for _, rec in ipairs(own("season", guid)) do
		if ns.Season and ns.Season.KindOf(rec) == "E" then
			recs[#recs + 1] = rec
			local s = ns.Season:Get(rec.n)
			local what = rec.unsure and L["SEASON_UNSURE"] or (ns.SeasonView and ns.SeasonView.PickText(rec.ms1)) or "?"
			lines[#lines + 1] = L["SHARE_SEASON_LINE"]:format(s and s.name or tostring(rec.n), what)
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("season", { set = "season", feature = "season", build = builders.season, title = "SHARE_SEASON",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_SEASON" })

-- the own roles and answers for events (M10.5, SPEC-14 §5.5) and, of an officer, the Raid-Helper events imported (M10.6,
-- §6.4) and the line-ups written (M10.7, §7.2); the answer to a calendar event is in the game calendar
builders.raidev = function(guid)
	local lines, recs = {}, {}
	for _, rec in ipairs(own("raidev", guid)) do
		local C = ns.Calendar
		local kind = C and C.KindOf(rec)
		if kind == "R" or kind == "A" then
			recs[#recs + 1] = rec
			local key = C.SplitCharId(rec.id)
			local e = C:Event(key)
			local f = not e and C.LocalIdOf(key) and ns.Store:Get(C.SET, C.LocalIdOf(key))
			local title = (e and e.title) or (f and f.title) or (ns.Dates.StampNoted(ns.Dates.Stamp(rec.at), rec.at)) or "?"
			local what = ns.Assets.RoleLabel(rec.role, L["SEASON_ROLE_" .. tostring(rec.role):upper()] or tostring(rec.role))
			if kind == "A" and ns.EventsView then what = ns.EventsView.AnswerText(rec.answer) .. ", " .. what end
			lines[#lines + 1] = L["SHARE_EVENTS_LINE"]:format(title, what)
		elseif kind == "H" and type(rec.s) == "table" then
			recs[#recs + 1] = rec
			lines[#lines + 1] = L["SHARE_EVENTS_LINE"]:format(rec.title or "?", L["SHARE_RH_LINE"]:format(#rec.s))
		elseif kind == "C" and type(rec.raid) == "table" and type(rec.bench) == "table" then
			recs[#recs + 1] = rec
			local e = C:Event(rec.id:sub(3))
			local title = (e and e.title) or (ns.Dates.StampNoted(ns.Dates.Stamp(rec.at), rec.at)) or "?"
			lines[#lines + 1] = L["SHARE_EVENTS_LINE"]:format(title, L["SHARE_LINEUP_LINE"]:format(#rec.raid, #rec.bench))
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("raidev", { set = "raidev", feature = "season", build = builders.raidev, title = "SHARE_EVENTS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_EVENTS",
	visible = function() return not (ns.GuildEvents ~= nil and ns.GuildEvents.Replaces()) end })   -- retired while the events of Accord are on (M32.7)

-- the own events, sign-ups and line-ups of the guild's events (M32.7, SPEC-30 §11): what the sync sent of this character, as it is in the records
builders.events = function(guid)
	local lines, recs = {}, {}
	local GE = ns.GuildEvents
	for _, rec in ipairs(own("events", guid)) do
		local x = GE and GE.Key(rec.id)
		local e = x and x.key and GE:Event(x.key)
		if x and rec.del == nil then
			if x.rec == "E" and type(rec.n) == "string" then
				recs[#recs + 1] = rec
				lines[#lines + 1] = L["SHARE_EVENTS_LINE"]:format(rec.n, L[x.kind == "o" and "EVT_OFFICIAL" or "EVT_RUN"])
			elseif x.rec == "S" and type(rec.a) == "string" then
				recs[#recs + 1] = rec
				local what = { c = "EVT_COMING", l = "EVT_LATE", t = "EVT_TENTATIVE", r = "EVT_RESERVE", n = "EVT_ABSENT", w = "EVT_WITHDRAWN" }
				lines[#lines + 1] = L["SHARE_EVENTS_LINE"]:format(e and e.n or "?", L[what[rec.a] or "EVT_COMING"])
			elseif x.rec == "L" then
				recs[#recs + 1] = rec
				lines[#lines + 1] = L["SHARE_EVENTS_LINE"]:format(e and e.n or "?", L["SHARE_EVENTS_LINEUP"])
			elseif x.rec == "K" then   -- the mark of a warning this officer gave (M32.9): it names the character, never why
				recs[#recs + 1] = rec
				lines[#lines + 1] = L["SHARE_EVENTS_MARK"]
			end
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	-- the warnings received (M32.9, SPEC-30 §11): kept only on this computer, never sent
	local got = ns.GuildWarnings and ns.GuildWarnings.Enabled() and #ns.GuildWarnings:Mine() or 0
	if got > 0 then lines[#lines + 1] = L["SHARE_WARNINGS_GOT"]:format(got) end
	return lines, recs
end
Model.Add("events", { set = "events", feature = "schedule", build = builders.events, title = "SHARE_SCHEDULE",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_SCHEDULE",
	visible = function() return ns.GuildEvents ~= nil and ns.GuildEvents.Enabled() end })

-- when this account usually plays (M10.8, SPEC-14 §8.3): the own record as it was last sent
builders.avail = function(guid)
	local rec = S():Get("avail", guid)
	local lines, recs = {}, { rec }
	if not rec then
		lines[1] = L["SHARE_NOTHING_YET"]
	elseif rec.del == true then
		lines[1] = L["SHARE_AVAIL_WITHDRAWN"]
	else
		local A = ns.Availability
		local usual, any = 0, 0
		for _, level in pairs(A and A.Decode(rec.p) or {}) do
			if level > 0 then any = any + 1 end
			if level >= A.USUAL then usual = usual + 1 end
		end
		lines[1] = L["SHARE_AVAIL_LINE"]:format(usual, any, rec.w or 0)
	end
	lines[#lines + 1] = L["SHARE_AVAIL_NAMES"]
	return lines, recs
end
Model.Add("avail", { set = "avail", feature = "season", build = builders.avail, title = "SHARE_AVAIL",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_AVAIL", always = true })

-- the own rallies and answers (M10.9, SPEC-14 §9): short-lived, gone 10 minutes after the rally ends
builders.rally = function(guid)
	local lines, recs = {}, {}
	local R = ns.Rallies
	for _, rec in ipairs(own("rally", guid)) do
		local kind = R and R.KindOf(rec)
		if kind == "rally" then
			lines[#lines + 1] = L["SHARE_RALLY_CALL"]:format(L["RALLY_ROW_" .. rec.kind:upper()]:format(rec.text), ns.Dates.Noted(R.Clock(rec.start), rec.start),
				ns.Dates.Noted(R.Clock(rec.ends), rec.ends)) .. (rec.closed and (" " .. L["SHARE_RALLY_CLOSED"]) or "")
			recs[#recs + 1] = rec
		elseif kind == "answer" then
			local _, id = R.KindOf(rec)
			local rally = S():Get("rally", id)
			lines[#lines + 1] = L["RALLY_MINE_" .. rec.answer:upper()] .. (rally and (" (" .. rally.text .. ")") or "")
			recs[#recs + 1] = rec
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("rally", { set = "rally", feature = "season", build = builders.rally, title = "SHARE_RALLY",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_RALLY" })

-- the mentor offer (M12.5, SPEC-16 §8): the record of this account; offered and left on the Mentors page, never by itself
builders.mentor = function()
	local M = ns.Mentors
	local rec = M and M:OwnRecord()
	local lines, recs = {}, { rec }
	if not rec then
		lines[1] = L["SHARE_MENTOR_NONE"]
	elseif rec.off == true then
		lines[1] = L["SHARE_MENTOR_LEFT"]
	else
		local topics = {}
		for i, id in ipairs(rec.topics or {}) do topics[i] = L["MEN_TOPIC_" .. id:upper()] end
		lines[1] = L["SHARE_MENTOR_ON"]:format(#topics > 0 and concat(topics, ", ") or L["MEN_NO_TOPICS"])
		if rec.note then
			lines[2] = L["SHARE_MENTOR_TEXT"]:format(ns.Contacts and ns.Contacts.Escape(rec.note) or rec.note)
		end
	end
	lines[#lines + 1] = L["MEN_PAIRS_NOTE"]
	return lines, recs
end
Model.Add("mentor", { set = "mentor", feature = "recruit", build = builders.mentor, title = "SHARE_MENTOR",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_MENTOR" })

-- the own craft orders and the own steps on others' orders (M13.2, SPEC-17 §11): the records as they were last sent
builders.orders = function(guid)
	local lines, recs = {}, {}
	local Orders = ns.Orders
	for _, rec in ipairs(own("orders", guid)) do
		local kind = Orders and Orders.KindOf(rec)
		local order = kind == "O" and rec or kind == "A" and S():Get("orders", "O" .. rec.id:sub(2))
		if kind then
			recs[#recs + 1] = rec
			local what = order and L["ORD_ITEM"]:format(order.count, Orders.RecipeName(order.recipe)) or "?"
			local state = kind == "O" and L["SHARE_ORDER_" .. rec.state:upper()] or L["ORD_ST_" .. (rec.state == "working"
				and "PROGRESS" or rec.state == "handed" and "HANDED" or rec.state:upper())]
			local parts = { L[kind == "O" and "SHARE_ORDER_LINE" or "SHARE_ORDER_PART"]:format(what, state) }
			if rec.price then parts[#parts + 1] = L["SHARE_ORDER_PRICE"]:format(ns.Contacts and ns.Contacts.Escape(rec.price) or rec.price) end
			if rec.note then parts[#parts + 1] = L["SHARE_ORDER_NOTE"]:format(ns.Contacts and ns.Contacts.Escape(rec.note) or rec.note) end
			lines[#lines + 1] = concat(parts, " · ")
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("orders", { set = "orders", feature = "econ", build = builders.orders, title = "SHARE_ORDERS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_ORDERS" })

-- the own wishlist (M13.3, SPEC-17 §11): the record as it was last sent; an entry past its day no longer shows
builders.wish = function(guid)
	local lines, recs = {}, own("wish", guid)
	local Wish = ns.Wishlist
	for _, rec in ipairs(recs) do
		for _, e in ipairs(Wish and Wish.Live(rec) or {}) do
			local name = Wish.ItemName(e.item)
			lines[#lines + 1] = L["SHARE_WISH_LINE"]:format(ns.Contacts and ns.Contacts.Escape(name) or name, e.n,
				ns.Orders.DayText(e.day))
		end
		if rec.note then
			lines[#lines + 1] = L["SHARE_ORDER_NOTE"]:format(ns.Contacts and ns.Contacts.Escape(rec.note) or rec.note)
		end
	end
	if #lines == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("wish", { set = "wish", feature = "econ", build = builders.wish, title = "SHARE_WISH",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_WISH" })

-- the own posts and answers of the buy and sell board (M13.5, SPEC-17 §11): the records as they were last sent
builders.board = function(guid)
	local lines, recs = {}, {}
	local Board, esc = ns.Board, ns.Contacts and ns.Contacts.Escape or tostring
	for _, rec in ipairs(own("board", guid)) do
		local kind = Board and Board.Parse(rec.id)
		local post = kind == "P" and rec or kind == "D" and S():Get("board", "P" .. rec.id:sub(2):gsub(":[^:]+$", ""))
		if kind then
			recs[#recs + 1] = rec
			local what = "?"
			if post then
				local name = ns.Wishlist and ns.Wishlist.ItemName(post.item) or tostring(post.item)
				what = L["BRD_KIND_" .. post.kind:upper()] .. " " .. L["ORD_ITEM"]:format(post.count, esc(name))
			end
			local parts = { L[kind == "P" and "SHARE_BOARD_POST" or "SHARE_BOARD_ANSWER"]:format(what,
				L["SHARE_BOARD_" .. rec.state:upper()]) }
			if rec.price then parts[#parts + 1] = L["SHARE_ORDER_PRICE"]:format(esc(rec.price)) end
			if rec.note then parts[#parts + 1] = L["SHARE_ORDER_NOTE"]:format(esc(rec.note)) end
			lines[#lines + 1] = concat(parts, " · ")
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("board", { set = "board", feature = "econ", build = builders.board, title = "SHARE_BOARD",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_BOARD" })

-- the auctions and bids of this character (M13.10, SPEC-17 §9.5): the records as they were last sent
builders.auction = function(guid)
	local lines, recs = {}, {}
	local M, esc = ns.Auction, ns.Contacts and ns.Contacts.Escape or tostring
	for _, rec in ipairs(own("auction", guid)) do
		local kind = M and M.Parse(rec.id)
		local a = kind == "A" and rec or kind == "B" and S():Get("auction", M.AuctionIdOf(rec.id)) or nil
		if kind then
			recs[#recs + 1] = rec
			local what = "?"
			if a then
				local name = ns.Wishlist and ns.Wishlist.ItemName(a.item) or tostring(a.item)
				what = L["ORD_ITEM"]:format(a.count, esc(name))
			end
			if kind == "A" then
				lines[#lines + 1] = L["SHARE_AUC_AUCTION"]:format(what, rec.start, L["SHARE_AUC_" .. rec.state:upper()])
			else
				lines[#lines + 1] = L["SHARE_AUC_BID"]:format(what, rec.amount,
					L[rec.state == "done" and "SHARE_BOARD_DONE" or "SHARE_AUC_OPEN"])
			end
			if rec.note then lines[#lines + 1] = L["SHARE_ORDER_NOTE"]:format(esc(rec.note)) end
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("auction", { set = "auction", feature = "auctions", build = builders.auction, title = "SHARE_AUCTIONS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_AUCTIONS" })

-- the goals this officer set (M13.9, SPEC-17 §11): the records as they were last sent
builders.goals = function(guid)
	local lines, recs = {}, own("goals", guid)
	local esc, day = ns.Contacts and ns.Contacts.Escape or tostring, ns.Orders and ns.Orders.DayText
	for _, rec in ipairs(recs) do
		local what
		if rec.kind == "gold" then what = ns.BankView.MoneyText(rec.target)
		else
			local name = ns.Wishlist and ns.Wishlist.ItemName(rec.item) or tostring(rec.item)
			what = L["ORD_ITEM"]:format(rec.target, esc(name))
		end
		lines[#lines + 1] = L["SHARE_GOAL_LINE"]:format(esc(rec.title), what, day(rec.start), day(rec.ends),
			L["SHARE_GOAL_" .. rec.state:upper()])
		if rec.note then lines[#lines + 1] = L["SHARE_ORDER_NOTE"]:format(esc(rec.note)) end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("goals", { set = "goals", feature = "econ", officersOnly = true, build = builders.goals, title = "SHARE_GOALS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_GOALS" })

-- the inventory counts, the shopping list and Accord's own auction prices (M13.4, SPEC-17 §11): listed to say that they
-- stay on this computer
Model.Add("inventory", { feature = "econ", title = "SHARE_INVENTORY", to = "SHARE_TO_LOCAL", when = "SHARE_WHEN_NEVER",
	build = function() return { L["SHARE_INVENTORY_TEXT"] }, {} end })
Model.Add("shopping", { feature = "econ", title = "SHARE_SHOPPING", to = "SHARE_TO_LOCAL", when = "SHARE_WHEN_NEVER",
	build = function() return { L["SHARE_SHOPPING_TEXT"] }, {} end })
Model.Add("prices", { feature = "econ", title = "SHARE_PRICES", to = "SHARE_TO_LOCAL", when = "SHARE_WHEN_NEVER",
	build = function() return { L["SHARE_PRICES_TEXT"] }, {} end })

-- the levelling route, what was seen of recipes and the choices of its page (M17.4, SPEC-21 §9): they stay here
Model.Add("levelling", { feature = "professions", title = "SHARE_LEVELLING", to = "SHARE_TO_LOCAL", when = "SHARE_WHEN_NEVER",
	build = function() return { L["SHARE_LEVELLING_TEXT"] }, {} end })

-- the announcements this character wrote (M14.2, SPEC-18 §8), for the writers of the board
builders.news = function(guid)
	local lines, recs = {}, own("news", guid)
	local esc, day = ns.Contacts and ns.Contacts.Escape or tostring, ns.Orders and ns.Orders.DayText
	for _, rec in ipairs(recs) do
		local kind = ns.News.Parse(rec.id)
		if kind == "N" then
			lines[#lines + 1] = L["SHARE_NEWS_LINE"]:format(esc(rec.title), day(rec["until"]),
				L["SHARE_NEWS_" .. rec.state:upper()])
			if rec.body ~= "" then lines[#lines + 1] = esc((rec.body:gsub("\n", " "))) end
		elseif kind == "W" then
			local names = {}
			for _, r in ipairs(rec.r) do names[#names + 1] = esc(r.n) end
			lines[#lines + 1] = L["SHARE_NEWS_WRITERS"]:format(#names > 0 and concat(names, ", ") or L["SHARE_NONE"])
		else
			lines[#lines + 1] = L["SHARE_NEWS_REMOVAL"]:format(rec.why and esc(rec.why) or L["SHARE_NONE"])
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("news", { set = "news", feature = "bulletin", build = builders.news, title = "SHARE_NEWS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_NEWS",
	visible = function() return ns.News ~= nil and ns.News.CanWrite() end })

-- the guild messages this character recorded (M14.3, SPEC-18 §8)
builders.motd = function(guid)
	local lines, recs = {}, own("motd", guid)
	local esc = ns.Contacts and ns.Contacts.Escape or tostring
	for _, rec in ipairs(recs) do
		if ns.MotdHistory.Parse(rec.id) == "M" then
			lines[#lines + 1] = ns.Dates.Noted(ns.Dates.Time(rec.at), rec.at) .. " · " .. (rec.text == "" and L["MOTD_CLEARED"] or esc(rec.text))
		else
			lines[#lines + 1] = L[rec.del and "SHARE_MOTD_SHOWN" or "SHARE_MOTD_HID"]
		end
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("motd", { set = "motd", feature = "bulletin", build = builders.motd, title = "SHARE_MOTD",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_MOTD" })

-- the votes of the polls (M14.4, SPEC-18 §8): to one officer, published without the name; the choice stays here
builders.ballots = function()
	local book = ns.Polls and ns.Polls.Book()
	local n = 0
	for _ in pairs(book and book.voted or {}) do n = n + 1 end
	return { L["SHARE_BALLOTS_TEXT"], L["SHARE_BALLOTS_COUNT"]:format(n) }, {}
end
Model.Add("ballots", { feature = "bulletin", build = builders.ballots, title = "SHARE_BALLOTS",
	to = "SHARE_TO_POLL_NOTARY", when = "SHARE_WHEN_BALLOTS" })

-- the polls this character opened (M14.4, SPEC-18 §8), for the officers
builders.polls = function(guid)
	local lines, recs = {}, own("polls", guid)
	local esc = ns.Contacts and ns.Contacts.Escape or tostring
	for _, rec in ipairs(recs) do
		lines[#lines + 1] = L["SHARE_POLL_LINE"]:format(esc(rec.q), ns.Dates.Noted(ns.Dates.Time(rec.closes), rec.closes),
			L[rec.state == "cancelled" and "SHARE_POLL_CANCELLED" or "SHARE_POLL_OPEN"])
	end
	if #recs == 0 then lines[1] = L["SHARE_NOTHING_YET"] end
	return lines, recs
end
Model.Add("polls", { set = "polls", feature = "bulletin", officersOnly = true, build = builders.polls, title = "SHARE_POLLS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_POLLS" })

-- the notes with likes (M14.5, SPEC-18 §8): to the person liked, through one officer; signed only if chosen
builders.kudos = function()
	local n = #(ns.Kudos and ns.Kudos:Outgoing() or {})
	return { L["SHARE_KUDOS_TEXT"], L["SHARE_KUDOS_COUNT"]:format(n) }, {}
end
Model.Add("kudos", { feature = "bulletin", build = builders.kudos, title = "SHARE_KUDOS", to = "SHARE_TO_KUDOS",
	when = "SHARE_WHEN_KUDOS" })

-- the notes received (M14.5): kept only on this computer and in the personal backup, never sent
builders.kudosgot = function()
	local n = ns.Kudos and ns.Kudos:Count() or 0
	return { L["SHARE_KUDOS_GOT_TEXT"], L["SHARE_KUDOS_GOT_COUNT"]:format(n) }, {}
end
Model.Add("kudosgot", { feature = "bulletin", build = builders.kudosgot, title = "SHARE_KUDOS_GOT", to = "SHARE_TO_LOCAL",
	when = "SHARE_WHEN_NEVER" })

-- the rare sightings (M15.2, SPEC-19 §9): opt-in, to the members who chose them, never saved
Model.Add("rares", { feature = "community", title = "SHARE_RARES", to = "SHARE_TO_RARES", when = "SHARE_WHEN_RARES",
	build = function()
		local on = ns.Rares ~= nil and ns.Rares.Enabled()
		return { L["SHARE_RARES_TEXT"], L[on and "SHARE_RARES_ON" or "SHARE_RARES_OFF"] }, {}
	end })

-- the guild legacy (M15.3, SPEC-19 §9): the entries this client wrote, with the names of those who were there
builders.legacy = function()
	local me, n = ns.Compat and ns.Compat.Player.GUID(), 0
	for id, rec in pairs(ns.Store and ns.Store:Records("legacy") or {}) do
		if rec.author == me and id:sub(1, 2) == "L:" then n = n + 1 end
	end
	return { L["SHARE_LEGACY_TEXT"], L["SHARE_LEGACY_COUNT"]:format(n) }, {}
end
Model.Add("legacy", { feature = "community", build = builders.legacy, title = "SHARE_LEGACY", to = "SHARE_TO_GUILD",
	when = "SHARE_WHEN_LEGACY" })

-- the weekly bingo and the bounties (M15.4, SPEC-19 §9): only results and claims leave the computer
builders.bingo = function()
	local me, results, claims = ns.Compat and ns.Compat.Player.GUID(), 0, 0
	for id, rec in pairs(ns.Store and ns.Store:Records("bingo") or {}) do
		if rec.author == me then
			if id:sub(1, 2) == "P:" then results = results + 1 elseif id:sub(1, 2) == "C:" then claims = claims + 1 end
		end
	end
	local on = ns.Community and ns.Community.Me("bingoShare")
	return { L["SHARE_BINGO_TEXT"], L[on and "SHARE_BINGO_ON" or "SHARE_BINGO_OFF"],
		L["SHARE_BINGO_COUNT"]:format(results, claims) }, {}
end
Model.Add("bingo", { feature = "community", build = builders.bingo, title = "SHARE_BINGO", to = "SHARE_TO_GUILD",
	when = "SHARE_WHEN_BINGO" })

-- what an officer writes for the guild: the cards chosen, the bounties and their winners
builders.bounties = function()
	local me, n = ns.Compat and ns.Compat.Player.GUID(), 0
	for id, rec in pairs(ns.Store and ns.Store:Records("bingo") or {}) do
		local kind = id:sub(1, 2)
		if rec.author == me and (kind == "Y:" or kind == "A:" or kind == "K:") then n = n + 1 end
	end
	return { L["SHARE_BOUNTIES_TEXT"], L["SHARE_BOUNTIES_COUNT"]:format(n) }, {}
end
Model.Add("bounties", { feature = "community", officersOnly = true, build = builders.bounties, title = "SHARE_BOUNTIES",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_BOUNTIES" })

-- the quizzes (M15.5, SPEC-19 §9): an answer goes only to the officer who runs the quiz, in a whisper
builders.quiz = function()
	return { L["SHARE_QUIZ_TEXT"] }, {}
end
Model.Add("quiz", { feature = "community", build = builders.quiz, title = "SHARE_QUIZ", to = "SHARE_TO_QUIZ",
	when = "SHARE_WHEN_QUIZ" })

-- what an officer writes for the guild: the results of the quizzes it ran
builders.quizResults = function()
	local me, n = ns.Compat and ns.Compat.Player.GUID(), 0
	for _, rec in pairs(ns.Store and ns.Store:Records("quiz") or {}) do
		if rec.author == me then n = n + 1 end
	end
	return { L["SHARE_QUIZ_RESULTS_TEXT"], L["SHARE_QUIZ_RESULTS_COUNT"]:format(n) }, {}
end
Model.Add("quizResults", { feature = "community", officersOnly = true, build = builders.quizResults,
	title = "SHARE_QUIZ_RESULTS", to = "SHARE_TO_GUILD", when = "SHARE_WHEN_QUIZ_RESULTS" })

-- the Secret Santa (M15.5, SPEC-19 §9): the join and the wish to the guild, the key to the organizer alone
builders.santa = function()
	local me, joins = ns.Compat and ns.Compat.Player.GUID(), 0
	for id, rec in pairs(ns.Store and ns.Store:Records("santa") or {}) do
		if rec.author == me and id:sub(1, 2) == "J:" then joins = joins + 1 end
	end
	return { L["SHARE_SANTA_TEXT"], L["SHARE_SANTA_KEY"], L["SHARE_SANTA_COUNT"]:format(joins) }, {}
end
Model.Add("santa", { feature = "community", build = builders.santa, title = "SHARE_SANTA", to = "SHARE_TO_SANTA",
	when = "SHARE_WHEN_SANTA" })

-- the guild builds (M15.7, SPEC-19 §9): what an officer writes for the guild
builders.builds = function()
	local me, n = ns.Compat and ns.Compat.Player.GUID(), 0
	for _, rec in pairs(ns.Store and ns.Store:Records("builds") or {}) do
		if rec.author == me then n = n + 1 end
	end
	return { L["SHARE_BUILDS_TEXT"], L["SHARE_BUILDS_COUNT"]:format(n) }, {}
end
Model.Add("builds", { feature = "community", officersOnly = true, build = builders.builds, title = "SHARE_BUILDS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_BUILDS" })

-- the gear sets, stat priorities and guides of the Builds pages (M18.13, SPEC-24 §13): what an officer writes there
builders.buildkit = function()
	local me, n = ns.Compat and ns.Compat.Player.GUID(), 0
	for _, rec in pairs(ns.Store and ns.Store:Records("buildkit") or {}) do
		if rec.author == me and not rec.del then n = n + 1 end
	end
	return { L["SHARE_BUILDKIT_TEXT"], L["SHARE_BUILDKIT_COUNT"]:format(n) }, {}
end
Model.Add("buildkit", { feature = "buildkit", officersOnly = true, build = builders.buildkit, title = "SHARE_BUILDKIT",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_BUILDKIT" })

-- the guild's public profile (M20.2, SPEC-25 §5): what an officer writes there, synced inside the guild; only its
-- public parts leave the guild, on request (from M20.4)
builders.gprofile = function()
	local me = ns.Compat and ns.Compat.Player.GUID()
	local rec = ns.Store and ns.Store:Get("gprofile", "profile")
	local lines = { L["SHARE_GPROFILE_TEXT"] }
	if rec and rec.author == me then
		lines[2] = rec.on == true and L["SHARE_GPROFILE_PUBLISHED"] or L["SHARE_GPROFILE_NOT_PUBLISHED"]
	else
		lines[2] = L["SHARE_GPROFILE_NOT_YOURS"]
	end
	return lines, (rec and rec.author == me) and { rec } or {}
end
Model.Add("gprofile", { feature = "discovery", officersOnly = true, build = builders.gprofile, title = "SHARE_GPROFILE",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_GPROFILE" })

-- the guild's custom logo (#401, SPEC-25 §3.8): the code an officer pasted, synced inside the guild; it leaves the guild
-- only to a player who asks for the published profile (Net/Discovery.lua)
builders.glogo = function()
	local me = ns.Compat and ns.Compat.Player.GUID()
	local rec = ns.Store and ns.Store:Get("glogo", "logo")
	local mine = rec ~= nil and rec.author == me and rec.c ~= nil
	return { L["SHARE_GLOGO_TEXT"], L[mine and "SHARE_GLOGO_YOURS" or "SHARE_GLOGO_NOT_YOURS"] }, mine and { rec } or {}
end
Model.Add("glogo", { feature = "discovery", officersOnly = true, build = builders.glogo, title = "SHARE_GLOGO",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_GLOGO" })

-- the quest log (M16.2, SPEC-20 §5): how many quests, the first ones with their level
Model.QUESTS = 5
builders.quests = function(guid)
	local rec = S():Get("quests", guid)
	local lines = {}
	if not rec then
		lines[1] = L["SHARE_NOTHING_YET"]
	elseif rec.del == true then
		lines[1] = L["SHARE_QUESTS_WITHDRAWN"]
	else
		local q = type(rec.q) == "table" and rec.q or {}
		lines[1] = L["SHARE_QUESTS_COUNT"]:format(#q)
		local names = {}
		for i = 1, math.min(#q, Model.QUESTS) do
			local e = q[i]
			local title = ns.Compat and ns.Compat.Quest and ns.Compat.Quest.Title(e[1]) or nil
			names[i] = L["SHARE_QUESTS_ONE"]:format(title or L["SHARE_QUESTS_ID"]:format(e[1]), e[2])
		end
		if #names > 0 then
			if #q > #names then lines[2] = L["SHARE_ADDONS_FIRST"]:format(concat(names, ", "), #q - #names)
			else lines[2] = concat(names, ", ") end
		end
		if rec.part then lines[#lines + 1] = L["SHARE_QUESTS_PART"] end
	end
	lines[#lines + 1] = L["SHARE_QUESTS_TEXT"]
	return lines, { rec }
end
Model.Add("quests", { set = "quests", feature = "quests", build = builders.quests, title = "SHARE_QUESTS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_QUESTS", always = true })

-- the activity numbers of the public profile (#400, SPEC-25 §3.7): this character's counts, numbers only
builders.gstats = function(guid)
	local rec = S():Get("gstats", guid)
	local f = rec and ns.GuildActivity and ns.GuildActivity.Unpack(rec) or nil
	local lines = {}
	if not f then
		lines[1] = L["SHARE_NOTHING_YET"]
	else
		local parts = {}
		for i, key in ipairs(ns.GuildActivity.KEYS) do parts[i] = L["GPAGE_NUM_" .. key:upper()] .. " " .. f.t[i] end
		lines[1] = concat(parts, " · ")
	end
	lines[#lines + 1] = L["SHARE_GSTATS_TEXT"]
	return lines, { rec }
end
Model.Add("gstats", { set = "gstats", feature = "discovery", build = builders.gstats, title = "SHARE_GSTATS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_GSTATS", always = true })

-- the profession cooldowns (#522, SPEC-17 §3.9): a choice of the crafter, off until made on the Timers page. Which recipes
-- are on cooldown and when they are ready, for each character of this account that is in the guild.
builders.cdown = function()
	local C = ns.CooldownShare
	if not (C and C.On()) then return { L["SHARE_CDOWN_OFF"] }, {} end
	local mine = own("cdown", me())
	local n = 0
	for _, rec in ipairs(mine) do if rec.del ~= true then n = n + 1 end end
	return { L["SHARE_CDOWN_ON"], L["SHARE_CDOWN_COUNT"]:format(n) }, mine
end
Model.Add("cdown", { set = "cdown", feature = "personal", build = builders.cdown, title = "SHARE_CDOWN", to = "SHARE_TO_GUILD",
	when = "SHARE_WHEN_CDOWN" })

-- the realm guild catalogue (M24.5, SPEC-25 §16.8), only without a guild: what the automatic request tells the member met
Model.Add("catalog", { feature = "catalog", guildless = true, title = "SHARE_CATALOGUE", to = "SHARE_TO_CATALOGUE",
	when = "SHARE_WHEN_CATALOGUE", always = true,
	visible = function() return ns.Discovery ~= nil and ns.Discovery.Enabled() end,
	build = function() return { L["SHARE_CATALOGUE_TEXT"] }, {} end })

-- added after the sets above, under the recipes (SPEC-13 §8.3)
Model.Add("addons", { set = "addons", feature = "census", build = builders.addons, order = 3, title = "SHARE_ADDONS",
	to = "SHARE_TO_GUILD", when = "SHARE_WHEN_ADDONS", always = true })

if ns.addon then ns.addon.ShareModel = Model end
