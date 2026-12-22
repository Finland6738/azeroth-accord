-- RaidHelper: the reading of a Raid-Helper export pasted by an officer, matched to the guild's members (M10.6; SPEC-14 §6.3; SPEC-30 §10.2;
-- ADR 0022 points 13-14 as ADR 0049 left them). Lua 5.1.
--
-- Accord never contacts Discord or Raid-Helper: an officer copies the export of an event (JSON or CSV, read by Data/RaidHelperText.lua) and
-- pastes it into a box (UI/RaidHelperBox.lua). The paste makes an official guild event (Data/EventsRaidHelper.lua, M32.11); this file only reads
-- and matches. Until M32.7b it also kept the import in the set `raidev` and wrote it into the game calendar: both are gone (SPEC-30 §12).
--   Matching  each sign-up goes to an account of the guild by its name on Discord, in order: a hand match this officer made before; the Discord
--             name of the contacts (M2.5: the game's field and the shared one); a character's name (case, spaces, a leading "@" and "#0000"
--             apart). A name that fits two accounts fits none. Within the account the sign-up goes to the character of its class, then the one
--             of the season declaration, then the main. Two sign-ups of one account count once (the primary first).
--   Local     the hand matches stay in GuildKey:Data().raidHelper.manual on the officer's computer, never sent (SPEC-10 Q22):
--             { [normalized name] = GUID }; one goes when its character is no longer in the guild. The pasted export lives in the box until it
--             closes.
--   RH.AccountKey(guid) is the account of a character for every page of the guild events (the id of its group, else the character).
-- Bus: none. Nothing here is written but the hand matches of this computer.
local ADDON_NAME, ns = ...
ns = ns or {}
local RH = {}
ns.RaidHelper, ns.modules = RH, ns.modules or {}
ns.modules.RaidHelper = RH

local type, pairs, ipairs, next, lower = type, pairs, ipairs, next, string.lower

local DAY = 86400
RH.RECORD_MAX = 80            -- matched sign-ups of one paste
RH.TITLE_BYTES = 256          -- a title of 64 characters, "|" doubled
RH.AHEAD_DAYS = 366           -- an event further ahead is a wrong date
RH.KEEP = 2 * DAY             -- a paste may be for an event that began up to this long ago (less an hour)
RH.STATES = { signed = true, late = true, bench = true, tentative = true, absence = true }
RH.STATE_ORDER = { "signed", "late", "bench", "tentative", "absence" }

local function compat() return ns.Compat end
local function now() return compat() and compat().ServerTime() or time() end
local function S() return ns.Store end
local function Text() return ns.RaidHelperText end

-- No control character, and no "|" but in pairs.
local function safeTitle(s)
	if type(s) ~= "string" or s == "" or #s > RH.TITLE_BYTES or s:find("%c") then return false end
	return not s:gsub("||", ""):find("|", 1, true)
end

---------------------------------------------------------------------------------------------------------------------
-- Local data of the officer's computer (never sent, SPEC-10 Q22)
---------------------------------------------------------------------------------------------------------------------
local function localData(create)
	local data = ns.GuildKey and ns.GuildKey:Data()
	if not data then return nil end
	local t = data.raidHelper
	if type(t) ~= "table" then
		if not create then return nil end
		t = {}
		data.raidHelper = t
	end
	if type(t.manual) ~= "table" then t.manual = {} end
	return t
end

-- Once the roster is known, drops the hand matches whose character left the current guild, and the names of the old imports (M10.6) that
-- older versions kept for the old page (of every guild of this computer). Returns the number of old imports dropped.
function RH:Prune()
	local db = ns.Config and ns.Config.db and ns.Config.db.account
	local dropped = 0
	for _, data in pairs(type(db) == "table" and type(db.guilds) == "table" and db.guilds or {}) do
		local held = type(data) == "table" and data.raidHelper
		if type(held) == "table" and held.imports ~= nil then
			for _ in pairs(type(held.imports) == "table" and held.imports or {}) do dropped = dropped + 1 end
			held.imports = nil
		end
	end
	local own = localData()
	if own and ns.Roster and ns.Roster:Count() > 0 then
		for name, guid in pairs(own.manual) do
			if not ns.Roster:Member(guid) then own.manual[name] = nil end
		end
	end
	return dropped
end

---------------------------------------------------------------------------------------------------------------------
-- Matching (SPEC-14 §6.3)
---------------------------------------------------------------------------------------------------------------------
function RH.Normalize(name)
	if type(name) ~= "string" then return nil end
	local s = lower(name):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^@", ""):gsub("#%d%d%d%d$", ""):gsub("%s+$", "")
	return s ~= "" and s or nil
end

local function groupOf(guid)
	return ns.Accounts and ns.Accounts:GroupOf(guid) or nil
end

-- The account of a character: the id of its group, or the character itself.
function RH.AccountKey(guid)
	local group = groupOf(guid)
	return group and group.id or guid
end

local function add(index, name, guid)
	local n = RH.Normalize(name)
	if not n then return end
	local entry = index[n]
	if not entry then
		entry = { count = 0, accounts = {} }
		index[n] = entry
	end
	local key = RH.AccountKey(guid)
	if not entry.accounts[key] then
		entry.accounts[key] = guid
		entry.count = entry.count + 1
	end
end

-- name -> accounts, by Discord name and by character name, of the guild's roster.
function RH.Index()
	local discord, chars = {}, {}
	for _, m in ipairs(ns.Roster:Members()) do
		if m.guid then
			add(discord, m.discord, m.guid)
			local rec = S():Get("contacts", m.guid)
			if rec and rec.del ~= true and ns.Contacts then add(discord, ns.Contacts.ValidateDiscord(rec.discord), m.guid) end
			add(chars, m.short or (compat().SplitName(m.name)), m.guid)
		end
	end
	return { discord = discord, chars = chars }
end

local function only(entry)
	local _, guid = next(entry.accounts)
	return guid
end

-- The character of the guild whose account a Discord name means: guid, "manual" | "discord" | "name"; or nil, "none" |
-- "ambiguous".
function RH.Match(name, index)
	local n = RH.Normalize(name)
	if not n then return nil, "none" end
	local t = localData()
	local hand = t and t.manual[n]
	if hand and ns.Roster:ByGUID(hand) then return hand, "manual" end
	local d = index.discord[n]
	if d then
		if d.count == 1 then return only(d), "discord" end
		return nil, "ambiguous"
	end
	local c = index.chars[n]
	if c then
		if c.count == 1 then return only(c), "name" end
		return nil, "ambiguous"
	end
	return nil, "none"
end

-- guid -> true for the characters declared in the current season (Accord's declarations).
local function declared()
	local out = {}
	local cur = ns.Season and ns.Season.Source() == "accord" and ns.Season:Current()
	if cur then
		for _, row in ipairs(ns.Season:Entries(cur.n)) do out[row.guid] = true end
	end
	return out
end

-- The character of the account of `guid` that a sign-up is for: of its class, else the season's, else the main, else the
-- one matched. Returns the roster entry.
function RH.Character(guid, signup, season)
	local group = groupOf(guid)
	local list = {}
	if group then
		for _, member in ipairs(group.members) do
			local entry = ns.Roster:ByGUID(member.guid)
			if entry then list[#list + 1] = entry end
		end
	end
	if #list == 0 then list[1] = ns.Roster:ByGUID(guid) end
	local function fits(e)
		if signup.class then return e.classFile == signup.class end
		return signup.classes ~= nil and signup.classes[e.classFile] == true
	end
	season = season or declared()
	local function score(e)
		return (fits(e) and 8 or 0) + (season[e.guid] and 4 or 0) + (group and group.main == e.guid and 2 or 0)
			+ (e.guid == guid and 1 or 0)
	end
	local best, top
	for _, e in ipairs(list) do
		local s = score(e)
		if not best or s > top or (s == top and e.guid < best.guid) then best, top = e, s end
	end
	return best
end

---------------------------------------------------------------------------------------------------------------------
-- Preview
---------------------------------------------------------------------------------------------------------------------
-- The start of the realm's date and time (as a calendar event's) of a Unix time: the realm's offset (Dates.Offset;
-- a change to summer time between now and the event is not seen: the officer can write the date and time by hand).
function RH.RealmStart(unix)
	if type(unix) ~= "number" then return nil end
	local start = unix + (ns.Dates.Offset() or 0)
	return start - start % 60
end

-- What the paste of the parsed event says. `opts` = { title?, start? (realm's date and time) } replace the
-- export's. Returns { id?, title, start, format, ignored, signups = { { name, state, guid, member, role, class, spec } },
-- unmatched = { names }, ambiguous = n, twice = n, over = n (matched beyond RECORD_MAX) }, or nil and a reason
-- ("title", "start").
function RH:Preview(event, opts)
	opts = opts or {}
	-- a title typed in the box (the edit box may give "|" doubled), else the export's
	local typed = type(opts.title) == "string" and opts.title:find("%S") and opts.title
	local title = event.title
	if typed then title = Text().Clean((typed:gsub("||", "|"))) end
	if not title or not safeTitle(title) then return nil, "title" end
	local start = opts.start or RH.RealmStart(event.start)
	if not start then return nil, "start" end
	local t = now()
	if start < t - RH.KEEP + 3600 or start > t + RH.AHEAD_DAYS * DAY then return nil, "start" end
	start = start - start % 60
	local out = { id = event.id, title = title, start = start, format = event.format, ignored = event.ignored or 0,
		signups = {}, unmatched = {}, ambiguous = 0, twice = 0, over = 0 }
	local index, season = RH.Index(), declared()
	local taken, named = {}, {}
	for _, signup in ipairs(event.signups) do
		local guid, how = RH.Match(signup.name, index)
		if guid then
			local key = RH.AccountKey(guid)
			if taken[key] then
				out.twice = out.twice + 1
			elseif #out.signups >= RH.RECORD_MAX then
				taken[key] = true
				out.over = out.over + 1
			else
				taken[key] = true
				local member = RH.Character(guid, signup, season)
				local class = signup.class
				if not class and signup.classes and signup.classes[member.classFile] then class = member.classFile end
				out.signups[#out.signups + 1] = { name = signup.name, state = signup.state, guid = member.guid,
					member = member.name, role = signup.role, class = class, spec = signup.spec }
			end
		else
			if how == "ambiguous" then out.ambiguous = out.ambiguous + 1 end
			if not named[signup.name] then
				named[signup.name] = true
				out.unmatched[#out.unmatched + 1] = signup.name
			end
		end
	end
	return out
end

-- Remembers that a Discord name is a member (its character's name as in the roster), for this officer and for later events (SPEC-10 Q22: never
-- sent). The paste that makes a guild event (Data/EventsRaidHelper.lua, M32.11) asks who may. Returns true, or false and a reason ("name",
-- "member", "off").
function RH.Learn(name, memberName)
	local n = RH.Normalize(name)
	if not n then return false, "name" end
	local member = type(memberName) == "string" and ns.Roster:ByName((memberName:gsub("^%s+", ""):gsub("%s+$", "")))
	if not (member and member.guid) then return false, "member" end
	local t = localData(true)
	if not t then return false, "off" end
	t.manual[n] = member.guid
	return true
end

function RH:DebugLines()
	local t = localData()
	local manual = 0
	for _ in pairs(t and t.manual or {}) do manual = manual + 1 end
	return { ("Raid-Helper: %d hand matches kept here"):format(manual) }
end

if ns.addon then
	ns.addon.RaidHelper = RH
	ns.EmbedEvents(RH)
	RH:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		if ns.Features and ns.Features.On("schedule") and compat() then compat().After(30, function() RH:Prune() end) end
	end)
	if ns.Bus then
		ns.Bus:On("ROSTER_UPDATED", function() if ns.Features and ns.Features.On("schedule") then RH:Prune() end end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.Features and ns.Features.On("schedule") and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Raid-Helper", function() return RH:DebugLines() end)
			end
		end)
	end
end
