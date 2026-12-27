-- CooldownShare: the profession cooldowns of a crafter, shown to the guildmates who place an order, ONLY when that crafter
-- chose to share them (#522, review I-27; SPEC-17 §3.9; ADR 0052). Lua 5.1.
--
-- Where the data come from  the cooldowns Accord already reads of every character of this account (Data/Timers.lua, kept in
--                   AzerothAccordPersonalDB, SPEC-23 §2.4). They stay there; nothing of them is changed.
-- The choice        `account.settings.shareCooldowns`, OFF until the player chooses it (the switch of the Timers page). While it is
--                   off nothing is written or sent, not even a withdrawal. Turning it off writes a withdrawal for every record of
--                   this account at once (`{ del = true }`), so the guild forgets the cooldowns.
-- The record        the data set `cdown` (Net/Store.lua): id = the GUID of a character of this account that is in this guild,
--                   author = a character of the same account (NET-10), { c = text } or { del = true }.
--                   `c` = groups "<end>:<recipe>,<recipe>..." separated by ";": the recipes that share one end, the end rounded UP to
--                   STEP seconds (a transmute family is one group, and a change of a few seconds is no new record); a recipe
--                   that is ready has end 0 (when it ended is not said). At most MAX_RECIPES recipes. Expires RETENTION after it
--                   was written; written again when it changes (at most every MIN_GAP seconds) or after REFRESH_AGE.
-- Who sees it       the record reaches every member's addon like any set (SPEC-29 annex A); the interface shows it only where an
--                   order is placed (the crafter's line and menu of the New order window) and in the "who can craft" lists
--                   (Professions), for the recipes that have a cooldown.
--
--   CooldownShare.On()                      the player's choice
--   CooldownShare:SetOn(on)                 true, or false and why; turning it off withdraws what was written
--   CooldownShare.Encode(list, t), .Decode(text), .ValidRecord(rec, s), .Expired(rec, t)
--   CooldownShare.For(guid, recipe, t)      nil, or { ready = true } or { ends = server time } for a guildmate's recipe
--   CooldownShare.Text(info, t)             "ready" or "ready in 14 h" (the Timers page's rounding), "" for nil
--   CooldownShare:Publish()                 writes what is due; true, or false and why
-- Switch: Features.On("personal"), like the cooldowns themselves. Bus: COOLDOWN_SHARE_CHANGED().
local ADDON_NAME, ns = ...
ns = ns or {}
local CooldownShare = {}
ns.CooldownShare, ns.modules = CooldownShare, ns.modules or {}
ns.modules.CooldownShare = CooldownShare

local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local sort, concat = table.sort, table.concat

local DAY = 86400
CooldownShare.SET = "cdown"
CooldownShare.SETTING = "account.settings.shareCooldowns"
CooldownShare.AUTO = true                -- the offline tests switch the timers off (Tests/lib/harness.lua)
CooldownShare.STEP = 300                 -- seconds: an end is rounded up to it
CooldownShare.MAX_RECIPES = 20           -- the most a record names (Timers.COOLDOWNS_MAX)
CooldownShare.MAX_TEXT = 400             -- bytes of `c`
CooldownShare.RETENTION = 14 * DAY
CooldownShare.REFRESH_AGE = 7 * DAY
CooldownShare.MIN_GAP = 1800             -- seconds between two writes of one record
CooldownShare.CHANGE_DELAY = 60          -- seconds a burst of changes is gathered
CooldownShare.FIRST_DELAY = { 90, 240 }  -- after the first HELLO of a session

local state
local function resetState()
	for _, key in ipairs({ "change", "first", "retry" }) do
		if state and state[key] then state[key]:Cancel() end
	end
	state = { armed = false, decoded = {}, stats = { written = 0, unchanged = 0, withdrawn = 0 } }
	CooldownShare.state = state
end
resetState()

local function compat() return ns.Compat end
local function store() return ns.Store end
local function serverTime() return compat().ServerTime() end
local function ownGUID() return compat() and compat().Player.GUID() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function whole(v, low, high) return type(v) == "number" and v == floor(v) and v >= low and v <= high end

function CooldownShare.Enabled() return ns.Features ~= nil and ns.Features.On("personal") end

-- The player's choice: off until it is made.
function CooldownShare.On()
	local C = ns.Config
	return CooldownShare.Enabled() and C ~= nil and C.db ~= nil and C:Get(CooldownShare.SETTING) == true
end

---------------------------------------------------------------------------------------------------------------------
-- The text
---------------------------------------------------------------------------------------------------------------------
-- list = { { s = recipe, e = server time it ends }, ... } (the cooldowns of Data/Timers.lua) -> the text of the record, or ""
-- when it names none. Ended ones are one group with end 0. Deterministic: the same cooldowns give the same text.
function CooldownShare.Encode(list, t)
	local groups, ends = {}, {}
	local n = 0
	for _, c in ipairs(list or {}) do
		if type(c) == "table" and whole(c.s, 1, 2147483647) and type(c.e) == "number" and n < CooldownShare.MAX_RECIPES then
			local e = c.e > t and ceil(c.e / CooldownShare.STEP) * CooldownShare.STEP or 0
			local g = groups[e]
			if not g then
				g = {}
				groups[e] = g
				ends[#ends + 1] = e
			end
			g[#g + 1] = c.s
			n = n + 1
		end
	end
	sort(ends)
	local parts = {}
	for i, e in ipairs(ends) do
		local g = groups[e]
		sort(g)
		for k = #g, 2, -1 do if g[k] == g[k - 1] then table.remove(g, k) end end
		parts[i] = e .. ":" .. concat(g, ",")
	end
	return concat(parts, ";")
end

-- The reader does not trust the text. Returns { { e = end (0 = ready), ids = { recipe, ... } }, ... }, or nil.
function CooldownShare.Decode(text)
	if type(text) ~= "string" or text == "" or #text > CooldownShare.MAX_TEXT then return nil end
	local out, total, seen = {}, 0, {}
	for part in (text .. ";"):gmatch("([^;]*);") do
		local e, list = part:match("^(%d+):([%d,]+)$")
		e = tonumber(e)
		if not (e and whole(e, 0, 4000000000)) or list:find(",,", 1, true) or list:find("^,") or list:find(",$") then return nil end
		local ids = {}
		for id in list:gmatch("[^,]+") do
			id = tonumber(id)
			if not whole(id or -1, 1, 2147483647) or seen[id] then return nil end
			seen[id] = true
			total = total + 1
			if total > CooldownShare.MAX_RECIPES then return nil end
			ids[#ids + 1] = id
		end
		if #ids == 0 then return nil end
		out[#out + 1] = { e = e, ids = ids }
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The record
---------------------------------------------------------------------------------------------------------------------
local FIELDS = { id = true, author = true, rev = true, time = true }

ns.Store.Define("cdown", {   -- the profession cooldowns of a crafter who chose to share them (#522, SPEC-17 §3.9):
	-- id = character GUID, { c = "<end>:<recipe>,...;..." } or { del }, written by a character of the same account
	feature = "personal",                      -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	maxBytes = 512,                            -- 20 recipes with 20 different ends, estimated by Config.EstimateSize
	owner = function(rec, s) return CooldownShare.ValidRecord(rec, s) end,
	expires = function(rec, t) return CooldownShare.Expired(rec, t) end,   -- 14 days
})

-- The owner rule of the set (Net/Store.lua): a character of the author's account, and nothing but the text (or the
-- withdrawal).
function CooldownShare.ValidRecord(rec, s)
	s = s or store()
	if type(rec) ~= "table" or type(rec.id) ~= "string" or not rec.id:find(s.GUID_PATTERN) then return false end
	if not s:SameAccount(rec.id, rec.author) then return false end
	local withdrawn = rec.del ~= nil
	for k in pairs(rec) do
		if not (FIELDS[k] or (withdrawn and k == "del") or (not withdrawn and k == "c")) then return false end
	end
	if withdrawn then return rec.del == true end
	return CooldownShare.Decode(rec.c) ~= nil
end

function CooldownShare.Expired(rec, t)
	return (rec.time or 0) < t - CooldownShare.RETENTION
end

---------------------------------------------------------------------------------------------------------------------
-- Publishing
---------------------------------------------------------------------------------------------------------------------
local function schedule(key, seconds, fn)
	if state[key] then state[key]:Cancel() end
	local mine = state
	state[key] = compat().NewTimer(seconds, function()
		if state ~= mine then return end
		state[key] = nil
		fn()
	end)
end

-- The characters of this account that are in this guild and have cooldowns: { { guid, list }, ... } by GUID.
local function mine()
	local out = {}
	local Chars, Roster = ns.Characters, ns.Roster
	if not (Chars and Roster) then return out end
	for _, c in ipairs(Chars:List({ hidden = true })) do
		local e = Roster:ByGUID(c.guid)
		local part = Chars:Part(c.guid, "cooldowns")
		if e and not e.notInGuild and part and type(part.list) == "table" and #part.list > 0 then
			out[#out + 1] = { guid = c.guid, list = part.list }
		end
	end
	sort(out, function(a, b) return a.guid < b.guid end)
	return out
end

-- Writes the cooldowns of the account's characters when due. Returns true when it wrote something, or false and the reason:
-- "off", "demo", "guild", "player", "nothing", "unchanged", "recent", or a reason of Store:Put.
function CooldownShare:Publish()
	if not CooldownShare.On() then return false, "off" end
	if demo() then return false, "demo" end
	local S = store()
	if not (S and inGuild()) then return false, "guild" end
	if not ownGUID() then return false, "player" end
	local t, wrote, why, soon = serverTime(), false, "nothing", nil
	for _, c in ipairs(mine()) do
		local text = CooldownShare.Encode(c.list, t)
		if text ~= "" then
			local held = S:Get(CooldownShare.SET, c.guid)
			local alive = held ~= nil and held.del ~= true
			local age = alive and t - (held.time or 0) or nil
			if alive and held.c == text and age <= CooldownShare.REFRESH_AGE then
				state.stats.unchanged = state.stats.unchanged + 1
				if not wrote then why = "unchanged" end
			elseif alive and age < CooldownShare.MIN_GAP and held.c ~= text then
				soon = max(soon or 0, CooldownShare.MIN_GAP - age + 1)
				if not wrote then why = "recent" end
			else
				local rec, reason = S:Put(CooldownShare.SET, c.guid, { c = text })
				if rec then
					state.stats.written = state.stats.written + 1
					wrote = true
				elseif not wrote then
					why = reason or "set"
				end
			end
		end
	end
	if soon then schedule("retry", soon, function() CooldownShare:Publish() end) end
	if wrote then emit("COOLDOWN_SHARE_CHANGED") return true end
	return false, why
end

-- Takes back what this account wrote: a withdrawal for each of its records that is not one already. Returns how many.
function CooldownShare:Withdraw()
	local S, me = store(), ownGUID()
	if not (S and me and inGuild()) then return 0 end
	local own = {}
	for id, rec in pairs(S:Records(CooldownShare.SET)) do
		if type(rec) == "table" and rec.del ~= true and S:SameAccount(me, id) then own[#own + 1] = id end
	end
	sort(own)
	local n = 0
	for _, id in ipairs(own) do
		if S:Put(CooldownShare.SET, id, { del = true }) then n = n + 1 end
	end
	state.stats.withdrawn = state.stats.withdrawn + n
	if n > 0 then emit("COOLDOWN_SHARE_CHANGED") end
	return n
end

-- The player's choice. On: the cooldowns go out soon. Off: they are taken back at once.
function CooldownShare:SetOn(on)
	local C = ns.Config
	if not (CooldownShare.Enabled() and C and C.db) then return false, "off" end
	on = on == true
	local ok, why = C:Set(CooldownShare.SETTING, on)
	if not ok then return false, why end
	if state.change then state.change:Cancel() state.change = nil end
	if on then
		schedule("change", 1, function() CooldownShare:Publish() end)
	else
		if state.retry then state.retry:Cancel() state.retry = nil end
		self:Withdraw()
	end
	emit("SETTINGS_CHANGED", "shareCooldowns")
	emit("COOLDOWN_SHARE_CHANGED")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Reading (the order window, the lists of crafters)
---------------------------------------------------------------------------------------------------------------------
-- The recipes of a record by id: { [recipe] = end }, kept while the record is the same.
local function recipesOf(rec)
	local d = state.decoded[rec.id]
	if d and d.rev == rec.rev and d.c == rec.c then return d.map end
	local map = {}
	for _, g in ipairs(CooldownShare.Decode(rec.c) or {}) do
		for _, id in ipairs(g.ids) do map[id] = g.e end
	end
	state.decoded[rec.id] = { rev = rec.rev, c = rec.c, map = map }
	return map
end

-- What a guildmate's cooldown of `recipe` is: { ready = true } or { ends = server time }, or nil when they share none (the
-- choice is theirs), the record ended or was withdrawn, or the recipe has no cooldown.
function CooldownShare.For(guid, recipe, t)
	local S = store()
	if not (S and type(guid) == "string" and type(recipe) == "number") then return nil end
	local rec = S:Get(CooldownShare.SET, guid)
	if type(rec) ~= "table" or rec.del == true or type(rec.c) ~= "string" then return nil end
	t = t or serverTime()
	if CooldownShare.Expired(rec, t) then return nil end
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if not e or e.notInGuild then return nil end
	local ends = recipesOf(rec)[recipe]
	if ends == nil then return nil end
	if ends <= t then return { ready = true, at = rec.time } end
	return { ends = ends, at = rec.time }
end

-- "ready" or "ready in 14 h"; the time as the Timers page says it.
function CooldownShare.Text(info, t)
	local L = ns.L
	if type(info) ~= "table" then return "" end
	if info.ready then return L["CDSHARE_READY"] end
	local left = max(0, (info.ends or 0) - (t or serverTime()))
	if left <= 0 then return L["CDSHARE_READY"] end
	return L["CDSHARE_IN"]:format(ns.Dates.Left(left))
end

---------------------------------------------------------------------------------------------------------------------
-- Events and /accord debug
---------------------------------------------------------------------------------------------------------------------
function CooldownShare:OnChanged(guid, part)
	if part ~= "cooldowns" or not (self.AUTO and CooldownShare.On()) or demo() then return end
	schedule("change", CooldownShare.CHANGE_DELAY, function() CooldownShare:Publish() end)
end

function CooldownShare:OnHello()
	if not (self.AUTO and CooldownShare.On()) or state.armed or demo() then return false end
	state.armed = true
	local r = CooldownShare.FIRST_DELAY
	schedule("first", r[1] + (r[2] - r[1]) * math.random(), function() CooldownShare:Publish() end)
	return true
end

function CooldownShare:DebugLines()
	local s = state.stats
	return { ("CooldownShare: %s; %d record(s) held; written %d, unchanged %d, withdrawn %d"):format(
		CooldownShare.On() and "shared" or "not shared", store() and store():Count(CooldownShare.SET) or 0, s.written, s.unchanged,
		s.withdrawn) }
end

if ns.addon then
	ns.addon.CooldownShare = CooldownShare
	if ns.Bus then
		ns.Bus:On("CHARACTERS_CHANGED", function(guid, part) CooldownShare:OnChanged(guid, part) end)
		ns.Bus:On("SYNC_HELLO", function(sent) if sent then CooldownShare:OnHello() end end)
		ns.Bus:On("GUILD_CHANGED", function() resetState() end)
		ns.Bus:On("STORE_CHANGED", function(set) if set == CooldownShare.SET then emit("COOLDOWN_SHARE_CHANGED") end end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("CooldownShare", function() return CooldownShare:DebugLines() end) end
		end)
	end
end
