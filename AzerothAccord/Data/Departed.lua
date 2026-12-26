-- Departed: the reputation data of who is gone (#886, SPEC-07 §4). Lua 5.1.
--
-- An account is gone when a COMPLETE roster lists neither the character nor a character linked to it (the same reading as
-- the expiry of #473: Store:SweepLeft calls this after it). There is no waiting period. What goes: the likes RECEIVED, the
-- time played together (co-play pairs, so social index, group map, partners), the mentor offer, and what this computer
-- keeps about the character (partner sums, the own like and kudos queues). The likes the account GAVE stay and count.
-- Historical records (timeline, diary, bank log, officer notes) are not reputation data and are not touched.
--
-- Who comes back starts from zero: each erased character has a time, and data from before it stays erased, also when a
-- client that was away sends it again. An officer's client says the time to the others (Engine/Left.lua), so that one
-- that did not see the leaving learns it.
--
-- The book, per guild: { seen = { [GUID] = true } characters seen in the guild and not erased yet,
--                        gone = { [GUID] = { t = server time, day = realm day, out = true while not back,
--                                            back = when it was last seen back, said = an officer's record says it } } }.
--
-- Signed records: nobody can change another's. A client hides and ignores them at once; who wrote them takes them back
-- (a like entry leaves its notary's list, an observer writes its pairs again), and the contents then leave the disk with
-- the engine's own days of grace (SPEC-29 §8.7).
--
-- Bus: REPUTATION_ERASED() when something was erased or shown again.
local ADDON_NAME, ns = ...
ns = ns or {}
local Departed = {}
ns.Departed, ns.modules = Departed, ns.modules or {}
ns.modules.Departed = Departed

local type, pairs, ipairs, next, tonumber = type, pairs, ipairs, next, tonumber

local GUID = "Player%-%d+%-%x+"

Departed.SETS = { "likes", "mentor", "coplay" }

local state = {}   -- guild, kept = { [GUID] = true } at the last complete roster, hidden = { [GUID] = true }

local function guild() return ns.GuildKey and ns.GuildKey:Current() or nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

local function book(create)
	local b = ns.Store and ns.Store:DepartedBook(create)
	if b and create then b.seen, b.gone = b.seen or {}, b.gone or {} end
	return b
end

-- true when the character is not in the guild and no character of its account is, as of the last complete roster.
function Departed:Gone(guid)
	if demo() or not state.kept or state.guild ~= guild() or type(guid) ~= "string" then return false end
	if state.kept[guid] or ns.Store:MemberByGUID(guid) ~= nil then return false end
	state.hidden[guid] = true   -- the next roster gives it its time, also when nothing shown names it
	return true
end

-- true when the data about `guid` from the server time `t` is erased.
function Departed:Erased(guid, t)
	if self:Gone(guid) then return true end
	local b = not demo() and book()
	local e = b and b.gone and b.gone[guid]
	return e ~= nil and type(t) == "number" and t <= e.t
end

-- The same for a realm day (YYYYMMDD), the unit of the co-play records.
function Departed:ErasedDay(guid, day)
	if self:Gone(guid) then return true end
	local b = not demo() and book()
	local e = b and b.gone and b.gone[guid]
	return e ~= nil and type(day) == "number" and day <= e.day
end

-- For a reading of co-play records: skip(guid, day), or nil when there is nothing to skip.
function Departed:Skip()
	local b = book()
	if demo() or not (state.kept or b and b.gone and next(b.gone)) then return nil end
	return function(guid, day) return Departed:ErasedDay(guid, day) end
end

-- true when nothing of the record may be shown, taken or kept (Store:IsDropped). A co-play record goes when every pair of
-- it is erased; the others are left out pair by pair by who reads them.
function Departed:Hides(set, rec)
	if type(rec) ~= "table" then return false end
	if set == "likes" then
		return type(rec.target) == "string" and self:Erased(rec.target, rec.time)
	elseif set == "mentor" then
		local guid = type(rec.id) == "string" and rec.id:match(GUID)
		return guid ~= nil and self:Erased(guid, rec.time)
	elseif set == "coplay" and type(rec.pairs) == "table" then
		local any = false
		for key in pairs(rec.pairs) do
			local a, b = tostring(key):match("^(" .. GUID .. "):(" .. GUID .. ")$")
			if not a or not (self:ErasedDay(a, rec.day) or self:ErasedDay(b, rec.day)) then return false end
			any = true
		end
		return any
	end
	return false
end

-- The characters that the records of the reputation sets are about, added to `out`.
local function subjects(out)
	local S = ns.Store
	for _, rec in pairs(S:Records("likes")) do
		if type(rec) == "table" and type(rec.target) == "string" then out[rec.target] = true end
	end
	for id in pairs(S:Records("mentor")) do
		local guid = type(id) == "string" and id:match(GUID)
		if guid then out[guid] = true end
	end
	for _, rec in pairs(S:Records("coplay")) do
		if type(rec) == "table" and type(rec.pairs) == "table" then
			for key in pairs(rec.pairs) do
				if type(key) == "string" then for guid in key:gmatch(GUID) do out[guid] = true end end
			end
		end
	end
end

-- After a complete roster read (Store:SweepLeft, never with a partial one). `members`: { [GUID] = true } the roster;
-- `linked`: { [GUID] = true } characters linked to a member or to this account.
function Departed:Sweep(members, linked)
	-- at login the engine opens its records in steps: what is not open yet is not read in one go here, the next roster does it
	local live = ns.Engine and ns.Engine.Live
	if live and live.Opening and live.Opening() then return end
	local b = book(true)
	if not b then return end
	local S, now, today = ns.Store, ns.Compat.ServerTime(), ns.Compat.ServerDay()
	local kept = {}
	for guid in pairs(members) do kept[guid], b.seen[guid] = true, true end
	for guid in pairs(linked) do kept[guid] = true end

	-- shown again: an account record that came late links somebody who was hidden
	local again = false
	for guid in pairs(state.guild == guild() and state.hidden or {}) do if kept[guid] then again = true end end
	if state.guild ~= guild() then state.hidden = {} end
	state.guild, state.kept, state.hidden = guild(), kept, state.hidden or {}

	local changed = false
	-- what an officer said, also about somebody who is back since
	for guid, t, day in S:SaidErased() do
		local e = b.gone[guid]
		if t <= now and (not e or e.t < t) then
			b.gone[guid] = { t = t, day = day, out = not members[guid] or nil, said = true, back = e and e.back }
			changed = true
		end
	end

	local about, hidden = {}, {}
	for guid in pairs(b.seen) do about[guid] = true end
	for guid in pairs(state.hidden) do about[guid] = true end
	subjects(about)
	for guid in pairs(about) do
		local e = b.gone[guid]
		if not kept[guid] then
			hidden[guid] = true
			b.seen[guid] = nil
			if not e or not e.out then
				b.gone[guid] = { t = now, day = today, out = true, back = e and e.back, said = e and not e.back and e.said or nil }
				changed = true
			end
		elseif members[guid] and e and e.out then
			e.out, e.back = nil, now   -- back: what is older than `t` stays erased
		end
	end
	state.hidden = hidden

	if changed or next(hidden) then
		S:EraseReputation()
		if ns.CoPlay then ns.CoPlay:Forget() end
		if ns.Likes then ns.Likes:Forget() end
		if ns.Kudos then ns.Kudos:Forget() end
		if ns.Partners then ns.Partners:Forget() end
	end
	S:SayErased(b.gone)
	if again then S:ShowAgain() end
	if (changed or again) and ns.Bus then ns.Bus:Emit("REPUTATION_ERASED") end
end

function Departed:Reset() state = {} end

function Departed:DebugLine()
	local b, out, back = book(), 0, 0
	for _, e in pairs(b and b.gone or {}) do if e.out then out = out + 1 else back = back + 1 end end
	return ("  reputation data erased: %d character(s) gone, %d back since"):format(out, back)
end

if ns.addon then ns.addon.Departed = Departed end
