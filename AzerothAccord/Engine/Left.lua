-- Engine/Left: what is kept of somebody who left the guild (M30.2, SPEC-29 §8.7, #473). Lua 5.1. On since M31.4.
--
-- Who left, and since when, is worked out by Store:SweepLeft after each whole roster, as today: never on one partial reading, and not for
-- a character with another one of its player still here. Its book is here, in the engine's file: left[GUID] = { t = since when, d = true
-- once its records are gone }. The rest is the engine's:
--
--   the day     an officer's client writes a record `_left` (id = the GUID, { d = day }). Everybody counts from that day, so the records go
--               on the same day on all the computers, also of who came in later. Where no officer has the addon each client counts from
--               the first whole roster without them, as today. Who comes back: the record is deleted, and the next leaving begins anew
--   the sets    `leaves` in Engine/Sets.lua: the days after the leaving (accounts, contacts, recipes), 0 = at the leaving (quests)
--   the disk    the contents go with the next sweeps, after the days of grace (Engine/Retention.lua). The lists of the writer still name
--               them: they are not missed and not asked for (Ledger's `plausible`)
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Facade = ns.Engine.Facade

local pairs, ipairs, next, type, floor, min = pairs, ipairs, next, type, math.floor, math.min
local Sets, Revision, Policy = ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Policy

Facade.SAY_LEFT = { 30, 900 }   -- seconds before an officer's client says it: the others hear the first one and keep quiet
Facade.OLD_LEFT = 365           -- days: an older leaving is not said any more

-- When an officer says that the character left: seconds, or nil.
function Facade:SaidLeft(guid)
	local rev = Policy.View(self.host.node.ledger, "_left", guid).rev
	local body = rev and Revision.Body(rev)
	return type(body) == "table" and type(body.d) == "number" and min(body.d * 86400, self.host.node.host.now()) or nil
end

local function wait(self, fn)
	if self.saying then return end
	self.saying = true
	local from, to = Facade.SAY_LEFT[1], Facade.SAY_LEFT[2]
	self.host.after(from + (to - from) * self.host.node.random(), function()
		self.saying = nil
		if not (self.host.gone and self.host.gone() or self.closed) then fn() end
	end)
end

-- Store:SweepLeft worked out who left. `kept(guid)`: in the guild, or with another character of the same player in it. An officer's client
-- says what nobody said yet, and takes back what is not true any more, after a random time.
function Facade:SayLeft(kept)
	local node = self.host.node
	if self.saying or not node.writer or not node:IsOfficer() then return end
	local function todo()
		local say, back, today = {}, {}, node.ledger:Today()
		for guid, mark in pairs(self.left) do
			if today - floor(mark.t / 86400) < Facade.OLD_LEFT and not self:SaidLeft(guid) then say[#say + 1] = guid end
		end
		for guid in pairs(node.ledger:Ids("_left")) do if kept(guid) and self:SaidLeft(guid) then back[#back + 1] = guid end end
		return say, back
	end
	local say, back = todo()
	if #say + #back == 0 then return end
	wait(self, function()
		if not node.host.may("officer") or not node:IsOfficer() then return end
		say, back = todo()
		for _, guid in ipairs(say) do node:Write("_left", guid, { d = floor(self.left[guid].t / 86400) }) end
		for _, guid in ipairs(back) do node:Write("_left", guid, nil, true) end
	end)
end

-- Records went ({ { set, id }, ... }): they are not shown any more. No event, as for what ends.
function Facade:DropLeft(list) for _, x in ipairs(list) do Facade.Part.show(self, x[1], x[2]) end end

---------------------------------------------------------------------------------------------------------------------
-- The reputation data of who is gone (#886, Data/Departed.lua)
---------------------------------------------------------------------------------------------------------------------
-- An officer's `_left` record "<GUID>:<day>" { t, day } says from when data about the character is erased. It is never taken back:
-- who comes back starts from zero, also for a client that did not see the leaving.
Facade.SAY_ERASED = 30   -- records in one go

function Facade:SaidErased()
	local node, out = self.host.node, {}
	for id in pairs(node.ledger:Ids("_left")) do
		local guid = id:match("^(Player%-%d+%-%x+):%d+$")
		local rev = guid and Policy.View(node.ledger, "_left", id).rev
		local body = rev and Revision.Body(rev)
		if type(body) == "table" and type(body.t) == "number" and type(body.day) == "number" then out[#out + 1] = { guid = guid, t = body.t, day = body.day } end
	end
	return out
end

function Facade:SayErased(gone)
	local node = self.host.node
	if self.saysErased or not node.writer or not node:IsOfficer() then return end
	local function todo()
		local out = {}
		for guid, e in pairs(gone) do if e.out and not e.said and #out < Facade.SAY_ERASED then out[#out + 1] = guid end end
		return out
	end
	if #todo() == 0 then return end
	self.saysErased = true
	local from, to = Facade.SAY_LEFT[1], Facade.SAY_LEFT[2]
	self.host.after(from + (to - from) * node.random(), function()
		self.saysErased = nil
		if self.closed or self.host.gone and self.host.gone() or not node.host.may("officer") or not node:IsOfficer() then return end
		for _, x in ipairs(self:SaidErased()) do
			local e = gone[x.guid]
			if e and x.t > (e.back or 0) then e.said = true end   -- another officer said it meanwhile
		end
		for _, guid in ipairs(todo()) do
			local e = gone[guid]
			if node:Write("_left", guid .. ":" .. e.day, { t = e.t, day = e.day }) then e.said = true end
		end
	end)
end

-- Records of `sets` that Store:IsDropped are not shown any more, and this client's own entries about them leave its lists (a like
-- it notarized, co-play minutes it saw): their contents go from the disk after the days of grace.
function Facade:Erase(sets)
	local node = self.host.node
	for _, set in ipairs(sets) do
		local list = {}
		for id, rec in pairs(self.views[set] or {}) do if ns.Departed:Hides(set, rec) then list[#list + 1] = { set, id } end end
		self:DropLeft(list)
	end
	if not node.writer then return end
	local me, out = node.writer.key.writer, false
	for shelf in pairs(Sets.SHELF) do
		local mine = {}
		for leaf, e in pairs(node.ledger:Entries(me, shelf)) do if e.s == "likes" or e.s == "coplay" then mine[#mine + 1] = leaf end end
		for _, leaf in ipairs(mine) do
			local rev = node.ledger.revs[leaf]
			local rec = rev and rev.k ~= 1 and Facade.Record(rev, Revision.Body(rev))
			if rec and ns.Departed:Hides(rev.s, rec) then node.writer:LeaveOut(leaf, shelf) out = true end
		end
	end
	if out then node:SealSoon() end
end

-- Somebody is back whose records were gone: what is here is shown again, and what is not is asked for.
function Facade:Returned() self.host.node:RightsChanged() self:All() end

-- Is what this character wrote in a set gone with them?
local function gone(self, set, guid)
	local days = Sets.Get(set).leaves
	if not days or type(guid) ~= "string" then return false end
	if days == 0 then return self.host.node.host.roster:Member(guid) == "gone" end
	local mark = self.left[guid]
	return mark ~= nil and mark.d == true
end

-- For Engine/Retention.lua: the content of this revision goes although its writer lists it.
function Facade:GoneWith(rev) return Sets.Get(rev.s).leaves ~= nil and gone(self, rev.s, rev.i:match("Player%-%d+%-%x+")) end

-- For the ledger: everything that this writer has in the set went with their characters.
function Facade:AllGone(writer, set)
	if not Sets.Get(set).leaves then return false end
	local w, some = self.host.node.authority.writers[writer], false
	for guid in pairs(w and w.chars or {}) do
		if gone(self, set, guid) then some = true
		elseif self.host.node.host.roster:Member(guid) ~= "gone" then return false end
	end
	return some
end
