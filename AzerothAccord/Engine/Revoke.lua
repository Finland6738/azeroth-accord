-- Engine/Revoke: a key of one's own character is taken back (M30.4, SPEC-29 §10.3). Lua 5.1. On since M31.4.
--
-- It begins with the player, who sees a key on their own character that is not theirs, or knows that somebody has a copy of their file, and
-- says until when it was still good. From there:
--   REVOKE     said on GUILD by the character itself: the writer (9 bytes), the moment (5), the names of its last good lists (9 each). Who
--              hears it knows from the game's server who is speaking (Authority:HeardRevocation)
--   _revoke    the same as a record, by the officers' clients that heard it first hand, for who was not there: at a moment of their own,
--              so that the first ones are enough
-- Until enough officers wrote it, the character says it again to who comes in: `revoked` in the saved file.
--
-- The moment has to be before the theft: the names are those of the last lists up to it, also of one that the thief had dated back.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Node, Authority = ns.Engine.Node, ns.Engine.Authority

local pairs, ipairs, next = pairs, ipairs, next
local sub, concat = string.sub, table.concat
local Bytes, Revision, Seal, Gossip = ns.Engine.Bytes, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Gossip

Node.REVOKE_AGAIN = 60       -- seconds between two times that it is said

-- Takes the key `writer` back from the stamp `t` on: 0 = all of it. Not the key of this computer: a new one has to be here first. Returns
-- true, or nil and a reason.
function Node:Revoke(writer, t, yield)
	local authority, me = self.authority, self.host.me()
	local pk = authority:PublicKey(writer)
	if not pk or not authority:Speaks(writer, me) then return nil, "unknown" end
	if self.writer and writer == self.writer.key.writer then return nil, "own" end
	if not self.host.may("own") then return nil, "guild" end
	local names = t > 0 and self.keep:GoodNames(writer, t, pk, self.guild, yield) or ""
	self.g.revoked = self.g.revoked or {}
	self.g.revoked[writer] = { t = t, g = names }
	authority:HeardRevocation(writer, me, t, names)
	self.revokeAt = 0
	self:CareSoon()
	return true
end

-- What stays of a key that is taken back from `t` on: how many records its good lists name. For the page, before the player says yes.
function Node:Stays(writer, t, yield)
	local pk, n = self.authority:PublicKey(writer), 0
	if not pk or t <= 0 then return 0 end
	local names, wanted = self.keep:GoodNames(writer, t, pk, self.guild, yield), {}
	for i = 1, #names, 12 do wanted[sub(names, i, i + 11)] = true end
	for shelf in ipairs(ns.Engine.Sets.SHELF) do
		for _, seal in ipairs(self.ledger:OpenSeals(writer, shelf)) do if wanted[Seal.Name(seal)] then n = n + seal.L.c wanted[Seal.Name(seal)] = nil end end
		for _, seal in ipairs(next(wanted) and self.keep:Good(writer, shelf, wanted, pk, self.guild, yield) or {}) do n = n + seal.L.c end
	end
	return n
end

-- Do enough present officers say it in a record? Then nobody needs to hear it from the character any more.
local function known(self, writer)
	local n, master = self.authority:Voices("_revoke", writer, self.host.me())
	return self.authority:Enough(self.host.me(), n, master) == true
end

-- Says what is still to be said. Called once a second.
function Node:TickRevoke(t)
	if not self.revokeAt or t < self.revokeAt then return end
	self.revokeAt = nil
	for writer, r in pairs(self.g.revoked or {}) do
		if not known(self, writer) then
			local body = { Bytes.FromText(writer), Bytes.Number(r.t, 5) }
			for i = 1, #r.g, 12 do body[#body + 1] = Bytes.FromText(sub(r.g, i, i + 11)) end
			if self.wire:Send("R", concat(body), "GUILD", nil, "control", "R" .. writer) then self.revokeSaid = t else self.revokeAt = t + 5 end
		end
	end
end

-- Somebody came in, who may not have heard it.
function Node:RevokeAgain()
	if next(self.g.revoked or {}) == nil or self.revokeAt then return end
	self.revokeAt = math.max(self.clock() + 5 + self.random() * 10, (self.revokeSaid or -1e9) + Node.REVOKE_AGAIN)
end

function Node:OnRevoke(bytes, sender)
	local from = self.host.guidOf(sender)
	if not from or #bytes < 14 or (#bytes - 14) % 9 ~= 0 or #bytes > 14 + 9 * Seal.GOOD then return end
	local names = {}
	for at = 15, #bytes, 9 do names[#names + 1] = Bytes.ToText(sub(bytes, at, at + 8)) end
	local counts, news = self.authority:HeardRevocation(Bytes.ToText(sub(bytes, 1, 9)), from, Bytes.Read(bytes, 10, 5), concat(names))
	if counts and news then
		self:CareSoon()
		if self.host.known then self.host.known() end
	end
end

-- For Node:Care of an officer's client: the revocations that it heard first hand, and that fewer than two officers wrote. It pauses after each,
-- so the writers are collected first, and what is known of one is read when its turn comes.
function Node:WriteRevocations(t, yield)
	local authority, me, due, all = self.authority, self.writer.key.writer, {}, {}
	for writer, w in pairs(authority.writers) do if w.till and w.by and writer ~= me then all[#all + 1] = writer end end
	for _, writer in ipairs(all) do
		local w = authority.writers[writer] or {}
		local rank = w.till and w.by and self.host.roster:Member(w.by)
		if rank == "officer" or rank == "member" then
			local id, mine = writer .. ":" .. w.by .. ":" .. me, false
			for _, rev in pairs(self.ledger:Contents("_revoke", Revision.Tag("_revoke", id))) do
				local body = rev.i == id and rev.w == me and Revision.Body(rev)
				if body and body.t <= w.till then mine = true end
			end
			local _, _, stamp = authority:Voices("_revoke", writer, w.by)
			if not mine and not (stamp and stamp <= w.till and authority:Voices("_revoke", writer, w.by) >= Authority.ENOUGH) then
				local at = self.confirmAt["-" .. id] or t + Node.CONFIRM[1] + self.random() * (Node.CONFIRM[2] - Node.CONFIRM[1])
				due["-" .. id] = at
				if t >= at and self:IsOfficer() then
					local good = {}
					for name in pairs(w.good or {}) do good[#good + 1] = name end
					table.sort(good)
					self:Write("_revoke", id, { t = w.till, g = concat(good, "", 1, math.min(#good, Seal.GOOD)) }, nil, yield)
				end
			end
			yield()
		end
	end
	return due
end
