-- Engine/Away: the engine while the player is in an instance, on a flight or in a vehicle (M30.2, SPEC-29 §6.6, SPEC-02 §4.8). Lua 5.1.
--
-- Nothing of the exchange runs then: no beacon, no line, no question, no answer, nobody's list is looked at. What goes on:
--   the raid's sets  (`raid` in Engine/Sets.lua) travel FIRST HAND. Who writes one signs its list as always and tells it with the content; who
--                    hears it here takes only those contents, from the player who wrote them, without looking at the list: the server says who
--                    sends, as in today's sync. The list comes after the instance, and from then on it alone says what is valid
--   by hand          what the player asks for, and its answers
--   short-lived data, messages between two players, and the announcement of the own key when one of these needs it
--   security         (`always` in Engine/Sets.lua, M39.2) never stops: the officers' channel, but for the contents of their other sets; the keys
--                    confirmed and revoked, on GUILD first hand like the raid's sets. In a fight or during a boss (host.hold) it alone goes on, in
--                    jobs of 1 ms a frame; while the client lets no message out (host.blocked) it waits too, and goes first
--
-- After it each client goes on at a moment of its own, RESUME seconds later: a raid that leaves together does not speak at once.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Node, Exchange, Gate, Ledger = ns.Engine.Node, ns.Engine.Exchange, ns.Engine.Gate, ns.Engine.Ledger

local pairs, ipairs, next, byte, sub = pairs, ipairs, next, string.byte, string.sub
local concat = table.concat
local Bytes, Sets, Revision, Seal, Wire, Gossip = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Wire, ns.Engine.Gossip

Node.RESUME = { 5, 60 }     -- seconds after the instance, as M25's RESUME_DELAY was
Node.BY_HAND = 120          -- seconds in which the answers to what the player asked for are taken here
Node.HAND_AGAIN = 35        -- seconds: nothing came, so it is asked again, while that time lasts. The others may have told the list to everybody a
                            -- moment before, and then they do not answer (Exchange.JUST), nor the same question twice in half a minute
local GOES_ON = { E = true, D = true, I = true }   -- of what waits to be sent when an instance begins: the own key is announced once

function Node:IsAway() return self.host.away ~= nil and self.host.away() == true end

-- Is something of the raid, of security, or of a member for the officers still to be signed on this shelf? `mark`: only of the sets with it.
function Node:RaidPending(shelf, mark)
	for leaf in pairs(self.writer and self.writer.saved.shelves[shelf].fresh or {}) do
		local rev = self.ledger.revs[leaf]
		if rev and (Sets.Get(rev.s)[mark or "away"] or not mark and shelf == 3 and not self:IsOfficer()) then return true end
	end
	return false
end

-- Tells Node:Tick whether the exchange rests.
function Node:Resting(t)
	if self:IsAway() then
		self.backAt = nil
		if not self.resting then
			self.resting = true
			self:Quiet()
			self.wire:Drop(function(m) return not GOES_ON[m.kind] and not m.always and not m.started end)
		end
	elseif self.resting then
		self.backAt = self.backAt or t + Node.RESUME[1] + (Node.RESUME[2] - Node.RESUME[1]) * self.random()
		if t >= self.backAt then self.resting, self.backAt, self.byHand = nil, nil, nil end
	end
	return self.resting == true
end

-- The little that goes on, beside security. `second`: another second has passed.
function Node:TickAway(t, second)
	if self.raidAt and t >= self.raidAt then
		if self.introAt then self:AnnounceKey() end                  -- who does not know the key could not take it
		self:SignNow(function(shelf) return self:RaidPending(shelf) end)
	end
	local asked = self.byHand
	if asked and not asked.came and t >= asked.again and t <= asked.till then
		asked.again = t + Node.HAND_AGAIN
		self.exchanges.GUILD:AskFor(asked.lines, asked.shelf, asked.set)
	end
	if second then self.services:Tick() self.exchanges.GUILD:Answers(t) end   -- the rest of what this client announced itself
end

-- What comes here meanwhile. Returns true when it is dealt with. `away` false: a fight outside; security is taken now, and the message still waits its turn.
local SAID = { B = true, L = true, W = true, C = true, Q = true }
function Node:GotAway(kind, bytes, dist, sender, away)
	if dist == "OFFICER" then return false end
	if kind ~= "U" then return SAID[kind] == true and away end
	if self:AskedByHand(bytes) then self.byHand.came = true return false end
	local revs, secure = nil, nil
	if dist == "GUILD" then revs, secure = self.exchanges.GUILD:FirstHand(bytes, sender, away and "away" or "always") end
	if revs then self.job("raid", function(yield) for _, rev in ipairs(revs) do self.gate:FirstHand(rev, self.host.guidOf(sender), sender, yield) end end, secure) end
	return away
end

---------------------------------------------------------------------------------------------------------------------
-- By hand
---------------------------------------------------------------------------------------------------------------------
-- The writers of those characters for which has(guid) says yes: { [writer] = true }, nil for none.
function Node:LinesOf(has)
	local lines = {}
	for writer, w in pairs(self.authority.writers) do
		for guid in pairs(w.chars) do if has(guid) then lines[writer] = true end end
	end
	return next(lines) ~= nil and lines or nil
end

-- The player wants a set now, of these writers. The answer may bring a list, and then what it names is asked for.
function Node:ByHand(set, lines)
	local shelf = Sets.SHELVES[Sets.Get(set).shelf]
	self.byHand = { set = set, shelf = shelf, lines = lines, till = self.clock() + Node.BY_HAND, again = self.clock() + Node.HAND_AGAIN }
	self.exchanges.GUILD:AskFor(lines, shelf, set)
end

function Node:AskedByHand(bytes)
	local asked = self.byHand
	if not asked or self.clock() > asked.till then return false end
	local kind, writer, shelf = byte(bytes, 1), nil, nil
	if kind == 1 then writer, shelf = Exchange.HeadOf(bytes)
	elseif kind == 2 then writer, shelf = Bytes.ToText(sub(bytes, 2, 10)), byte(bytes, 11)
	elseif kind == 3 then
		writer = Bytes.ToText(sub(bytes, 2, 10))
		local rev = Wire.ReadRevision(bytes, 11, writer)
		shelf = rev and (Sets.Get(rev.s) and Sets.SHELVES[Sets.Get(rev.s).shelf] or asked.shelf)
	elseif kind == 4 then
		for w in pairs(asked.lines) do if sub(bytes, 2, 5) == Gossip.Short(w) then writer, shelf = w, byte(bytes, 6) end end
	end
	return shelf == asked.shelf and asked.lines[writer] == true
end

-- One question about these writers: their newer lists, and what is missing of the set.
function Exchange:AskFor(lines, shelf, set)
	local items = {}
	for writer in pairs(lines) do
		local names = {}
		for _, e in ipairs(Exchange.Part.missing(self, writer, shelf, nil, set)) do
			if #names < Exchange.NAMES then names[#names + 1] = sub(Bytes.FromText(e.l), 1, 9) end
		end
		items[#items + 1] = Exchange.Item(Gossip.Short(writer), shelf, Exchange.Part.base(self, writer, shelf), true, #names > 0 and #names or nil, concat(names))
	end
	self:SendItems(items)
end

-- A list came: was it asked for by hand?
function Node:HandList(seal)
	local asked = self.byHand
	if asked and asked.shelf == seal.h and asked.lines[seal.w] and self.clock() <= asked.till and self:IsAway() then
		self.exchanges.GUILD:AskFor({ [seal.w] = true }, seal.h, asked.set)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- First hand
---------------------------------------------------------------------------------------------------------------------
-- The contents in a message of the sets with `mark`, or nil, and whether one is security's. Nothing is worked out but where they begin.
function Exchange:FirstHand(bytes, sender, mark)
	local kind, at, writer = byte(bytes, 1), nil, nil
	if kind == 1 then at, writer = Exchange.ContentsAt(bytes)
	elseif kind == 4 and mark == "away" then
		bytes, at = self:OwnSlice(bytes, sender), 1
		if not bytes then return nil end
	end
	local out, secure = nil, nil
	while at and at <= #bytes do
		local rev, nextAt = Wire.ReadRevision(bytes, at, writer)
		if not rev then break end
		local def = Sets.Get(rev.s) or {}
		if def[mark] then out = out or {} out[#out + 1], secure = rev, secure or def.always end
		at = nextAt
	end
	return out, secure
end

-- A slice of a content that its own writer sends to everybody: all of it when none is missing. The key has to be known as the sender's, so
-- nobody fills the few places with another's.
function Exchange:OwnSlice(bytes, sender)
	local guid, own = self.node.host.guidOf(sender), false
	for _, w in ipairs(guid and self.node.gossip[self.audience]:Find(sub(bytes, 2, 5)) or {}) do
		if self.node.authority:Speaks(w, guid) == true then own = true end
	end
	local cut = own and self:PutSlice(bytes, sender, "own")
	return cut and Wire.Loosen(concat(cut.parts)) or nil
end

-- A content heard from the player who wrote it (`guid`: whom the server names), before its list is here. The right, the module's rule and the
-- pace are asked as always. It is shown, and stays until a list of its writer that knows that moment says otherwise.
function Gate:FirstHand(rev, guid, name, yield)
	local host = self.host
	local function answer(word, why)
		local key = "first hand" .. (why and " " .. why or "")
		self.stats[word][key] = (self.stats[word][key] or 0) + 1
		return word, why
	end
	if not host.may("take") then return answer("wait", "guild") end
	local ok, bad = Revision.Check(rev)
	if ok then ok, bad = Revision.CheckBody(rev) end
	if not ok then return answer("refused", bad) end
	if not guid or host.authority:Speaks(rev.w, guid) ~= true or host.authority:Speaks(rev.w, rev.a) ~= true then return answer("wait", "key") end
	if host.authority:RevokedAt(rev.w) then return answer("refused", "revoked") end
	if Revision.Time(rev.t) > host.now() + Gate.FUTURE then return answer("wait", "future") end
	local leaf = Revision.Leaf(rev, yield)
	if not leaf then return answer("wait", "no bit library") end
	if host.ledger.revs[leaf] and host.ledger:IsListed(leaf, rev) then return answer("taken", "same") end
	if self:IsRefused(leaf) then return answer("refused", "again") end
	if host.within and host.within(rev) == false then return answer("wait", "rate") end
	if not host.ledger:Hear(leaf, rev) then return answer("refused", "old") end
	local word, why = Gate.Part.judge(self, rev, leaf, name)
	if word ~= "taken" then host.ledger:Unhear(leaf, rev) end
	return answer(word, why)
end

-- Lists a content that its writer said and whose list is not here. False when a list that is here knows that moment and does not have it.
function Ledger:Hear(leaf, rev)
	if self:Entry(leaf, rev) then return true end
	local shelf = Sets.SHELVES[Sets.Get(rev.s).shelf]
	for _, seal in ipairs(self:OpenSeals(rev.w, shelf)) do if Seal.Knows(seal, rev.n, rev.t) then return false end end
	local key = rev.w .. shelf
	self.heard[key] = self.heard[key] or {}
	self.heard[key][leaf] = true
	self:Put(leaf, Seal.Entry(rev, leaf), rev.w, shelf)
	return true
end

function Ledger:Unhear(leaf, rev)
	local shelf = Sets.SHELVES[Sets.Get(rev.s).shelf]
	local key = rev.w .. shelf
	if not self.heard[key] or not self.heard[key][leaf] then return end
	self.heard[key][leaf] = nil
	if next(self.heard[key]) == nil then self.heard[key] = nil end
	self:Take(leaf, rev.w, shelf, true)
end
