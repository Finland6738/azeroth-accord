-- Engine/Roster: one picture of the members for the whole engine (M28.2, SPEC-29 §6.1, §10.2). Lua 5.1. The engine is off.
--
-- A picture has a number and never changes. It is built in slices by a job, never by whoever reads it: a reader gets the last
-- one. Five different readings of the roster were a cause of M25's defects.
--
-- About a member there are four answers: "officer", "member", "unknown" and "gone". What the client does not tell never
-- becomes a "no" (ENG-S3):
--   unknown  no picture yet; not in a picture that is not whole; a rank whose permissions the client has not told
--   gone     missing from two whole pictures at least GONE seconds apart, and from every one between them
-- A picture is whole when the client gave every row it counts, each member once (a list that changes its order while it is read
-- gives one twice and skips another), the player's own among them, and not many fewer than the whole
-- one before; a real fall (many left at once) is believed when a second picture, GONE seconds later, says the same.
--
-- The host: count() the members the client says there are; row(i) -> guid, name, rank or nil; officer(rank) -> true, false or
-- nil (not told); me() the own GUID; clock() seconds; may() true while the guild is confirmed (Engine/Guild.lua).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Roster = {}
Roster.__index = Roster
ns.Engine.Roster, ns.modules = Roster, ns.modules or {}
ns.modules.EngineRoster = Roster

local setmetatable, next = setmetatable, next

Roster.GONE = 60       -- seconds
Roster.FALL = 0.9      -- a picture with fewer than this part of the members before is not whole at once
Roster.STEP = 10       -- rows between two pauses

function Roster.New(host)
	return setmetatable({ host = host, picture = nil, whole = nil, first = nil, lost = {}, number = 0, low = nil,
		stats = { built = 0, partial = 0 } }, Roster)
end

-- Another guild, or none: the pictures are of the one before.
function Roster:Reset() self.picture, self.whole, self.first, self.lost, self.low = nil, nil, nil, {}, nil end

-- `lost`: for each member seen before and not now, when the first whole picture without them was made (false: they are here).
local function count(self, picture)
	local lost = self.lost
	for guid in next, picture.members do lost[guid] = false end
	if not picture.whole then return end
	self.first = self.first or picture.at
	for guid, at in next, lost do
		if not at and not picture.members[guid] then lost[guid] = picture.at end
	end
end

-- Reads the roster now and makes it the picture. `yield`: the job's. Returns the picture, or nil when the guild is not
-- confirmed, at the start or meanwhile: the picture before stays. Also returns true when it says something else than the one before
-- about anybody: who is here, with which rank, or who is gone for certain by now.
function Roster:Build(yield)
	local host = self.host
	if not host.may() then return nil end
	local before = self.picture
	local members, byName, n, told = {}, {}, 0, {}
	local total = host.count() or 0
	for i = 1, total do
		local guid, name, rank = host.row(i)
		if guid then
			local officer = nil
			if rank ~= nil then
				officer = told[rank]
				if officer == nil then
					officer = host.officer(rank)
					told[rank] = officer
				end
			end
			local old = before and before.members[guid]
			local m = old and old.name == name and old.rank == rank and old.officer == officer and old
				or { guid = guid, name = name, rank = rank, officer = officer }
			if not members[guid] then n = n + 1 end
			members[guid] = m
			if name then byName[name:lower()] = m end
		end
		if yield and i % Roster.STEP == 0 then
			yield()
			if not host.may() then return nil end
		end
	end
	local t = host.clock()
	local me = host.me()
	local full = n > 0 and n >= total and n >= (host.count() or 0) and me ~= nil and members[me] ~= nil
	if full and self.whole and n < self.whole.count * Roster.FALL then
		-- many fewer than before: a partial answer, or a guild that was emptied. The same again later makes it true
		if self.low and t - self.low.at >= Roster.GONE and n <= self.low.count * 1.05 then self.low = nil
		else
			self.low = self.low or { at = t, count = n }
			full = false
		end
	elseif full then self.low = nil end
	self.number = self.number + 1
	local picture = { number = self.number, at = t, count = n, whole = full, members = members, byName = byName }
	self.picture = picture
	self.stats.built = self.stats.built + 1
	count(self, picture)
	local seen = self.whole
	if full then self.whole = picture else self.stats.partial = self.stats.partial + 1 end
	local changed = not before or before.whole ~= full or before.count ~= n
	for guid, m in next, members do if not changed and before.members[guid] ~= m then changed = true end end
	if not changed and full then   -- the moments at which Member() begins to say "gone"
		local from = seen and seen.at or t
		for _, at in next, self.lost do if at and t - at >= Roster.GONE and from - at < Roster.GONE then changed = true end end
		if t - self.first >= Roster.GONE and from - self.first < Roster.GONE then changed = true end
	end
	return picture, changed
end

function Roster:Current() return self.picture end

-- "officer", "member", "unknown" or "gone".
function Roster:Member(guid)
	local p = self.picture
	if not p or guid == nil then return "unknown" end
	local m = p.members[guid] or (not p.whole and self.whole and self.whole.members[guid])
	if m then
		if m.officer == nil then return "unknown" end
		return m.officer and "officer" or "member"
	end
	local since = self.lost[guid] or self.first    -- never seen: since the first whole picture
	return p.whole and since and p.at - since >= Roster.GONE and "gone" or "unknown"
end

-- The member with the name of a sender ("Name", "Name-Realm": the host gives the forms to try), or nil.
function Roster:ByName(name)
	local p = self.picture
	return p and name and p.byName[name:lower()] or nil
end

-- The rank of a member in the last picture (0: the Guild Master), or nil.
function Roster:Rank(guid)
	local p = self.picture
	local m = p and (p.members[guid] or (self.whole and self.whole.members[guid]))
	return m and m.rank or nil
end

function Roster:DebugLine()
	local p, s = self.picture, self.stats
	local gone = next(self.low or {}) and ", a fall is waiting for its second look" or ""
	return ("roster picture: %s; built %d, not whole %d%s"):format(p and ("number %d, %d member(s), %s"):format(p.number, p.count,
		p.whole and "whole" or "not whole") or "none", s.built, s.partial, gone)
end
