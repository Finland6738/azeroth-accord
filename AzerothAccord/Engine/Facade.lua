-- Engine/Facade: today's calls on top of the new sync engine (M30.1, SPEC-29 §6.1). Lua 5.1. The engine is off.
--
-- The modules and the pages ask Net/Store.lua for records: `Records(set)`, `Get(set, id)`, `Put(set, id, fields)`, and hear
-- STORE_CHANGED(set, id, origin, what). This gives them the same from the engine: a table of records { id, author, rev, time, ...fields }
-- for each set, kept up to date by the engine's own events. It has no rule of its own: what a record shows is Engine/Policy.lua's
-- answer, who may write is Engine/Authority.lua's, and what is right is said by the module of the set (`owner` in Store.SETS).
--
--   rev    1 for a first version that is alone (the modules ask for it: a vote or a goal that nobody changed), else the stamp of the version
--          shown. It only grows, like today's number, but it counts nothing
--   del    a deletion is a mark of the engine; here it is the record { del = true } that the modules know
--   bank   the officers' sheets are a set of their own in the engine ("bank!"): here they are in `bank`, with `restricted`
--
-- What the engine knows more (another version beside this one, one that is missing, one that waits) is in State(set, id).
--
-- Three of today's rules live here, because they are about records and not about versions:
--   stamp         a set whose records must not say when they were written (the ballots of a poll): `time` is what the module says
--   publishDelay  a new record of such a set is written into the engine only after a random pause, together with the others that wait,
--                 so that neither its stamp nor the moment it comes out says when the vote was given. Until then it is in the saved
--                 table `later` and shown only here
--   publishEvery  a record that grows at every event (an officer's day in the timeline) is written into the engine at most so often:
--                 until then the newest one is in `later` too
--   settle        what many clients see at the same moment (the first kill of a boss) waits in `later` too, and is written only when
--                 nobody else's came meanwhile: the module says whether the one that came is the same thing
--   compare       the module's order of two versions (the steps of a request; who was first): Policy.View asks it
--   revision      a set that counts its versions itself (the lifetime totals of the guild security)
--   admit         a set that keeps only the best of many copies: the others are not shown
--   blank         a record that nobody wrote (a default page of the handbook): it gives way to any other version, a deletion too
--   wait          a record that its module can judge only when another one is here is shown as soon as that one comes
--
-- A write is shown at once, and a long content is written into the engine a moment later: its fingerprint costs 5 ms for each KB, and
-- is worked out in slices (`long`: in memory only; Close writes what is left at the logout).
--
-- The event says what changed: the set, the id, the origin ("local", "remote"), and `what`: "new", "changed", "deleted", or "gone" for a
-- record that is not here any more. What comes from others is shown and told in slices.
--
-- What the engine asks of the modules about a version that comes is in Engine/Rules.lua; when what waits in `later` goes out, in Engine/Later.lua.
--
-- host: node (Engine/Node.lua), later (a saved table), after(seconds, fn), defs the table Store.SETS, store what `owner` gets as its
-- second argument, emit(set, id, origin, what, yield) (with `yield` the listeners may be spread over frames), active(set), size(record) as
-- Config.EstimateSize; optional: told(set, yield) the pages have something else to say of this set (Engine/States.lua), gone() true when this guild is not the present one any more, failed(error) told of an error in a module's
-- rule, sameAccount(a, b) true, false, or nil when that is not known yet, left the saved book of who left the guild, dropped(set, record)
-- true when the record went with them, resting(set) true while nothing of this set is worked out (an instance: Engine/Away.lua).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Facade = {}
Facade.__index = Facade
ns.Engine.Facade, ns.modules = Facade, ns.modules or {}
ns.modules.EngineFacade = Facade

local pairs, ipairs, type, next, setmetatable = pairs, ipairs, type, next, setmetatable
local Sets, Revision, Policy = ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Policy

Facade.AT_ONCE = 600           -- bytes of a content that is written in the frame of the click: about 3 ms
Facade.STUCK = 600             -- seconds: a job that was not heard of for so long was lost, and another one may begin
local OWN = { id = true, author = true, rev = true, time = true }   -- of the record, not of its content
local APART = { bank = "bank!" }                                    -- today's set -> the engine's set of its restricted records
local TOGETHER = { ["bank!"] = "bank" }

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end

function Facade.New(host)
	return setmetatable({ host = host, views = {}, leaves = {}, dirty = {}, states = {}, waits = {}, came = {}, publishing = {},
		long = {},      -- set -> { [id] = record }: shown, and being written
		more = {},      -- set -> { [id] = the stamp it was given and the leaf it replaces }: of those
		out = {},       -- set -> when its records that wait for their moment were written last
		unsure = {},    -- set -> { [id] = record }: written here, and perhaps the right to it is not known yet
		tags = {},      -- set -> tag -> { [id] = true }: what is shown, by the tag that the engine speaks of
		aside = {},     -- set -> { [id] = { t, rec } }: here, and its module waits for another record to judge it
		opening = {},   -- set -> true while its table is being made
		mine = {},      -- set|id -> true while this client writes it: the ledger says that it changed, and Put tells it once, as "local"
		over = {},      -- set -> { [id] = true }: found ended when the whole set was judged
		left = host.left or {},   -- who left the guild: Engine/Left.lua
		parts = {},     -- set -> { [id] = record }: of the two sets that are one here, what each one says
		stats = { shown = 0, written = 0, refused = {}, errors = 0 } }, Facade)
end

local function clock(self) return self.host.node.host.clock() end
local function today(self) return math.floor(self.host.node.host.now()) end
local function into(t, key) local of = t[key] if not of then of = {} t[key] = of end return of end

-- Calls a rule of a module: an error in it costs the record that it was about, not all the others.
local function guarded(self, fn, ...)
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
	self.stats.errors = self.stats.errors + 1
	if self.host.failed then self.host.failed(a) end
	return nil
end

-- The engine's set of a record, or nil when the engine has none.
local function setOf(set, fields)
	if APART[set] and fields and fields.restricted == true then return APART[set] end
	return Sets.Get(set) and set or nil
end

-- A version as today's record, or nil for nothing.
function Facade.Record(rev, body)
	local rec
	if rev.k == 1 then rec = { del = true }
	else
		if type(body) ~= "table" then return nil end
		rec = copy(body)
	end
	rec.id, rec.author, rec.rev, rec.time = rev.i, rev.a, next(rev.r or {}) == nil and 1 or rev.t, math.floor(Revision.Time(rev.t))
	if TOGETHER[rev.s] then rec.restricted = true end
	return rec
end

-- The record as the module of its set wants it.
local function dress(self, rec, name)
	local def = self.host.defs[name]
	if not rec or rec.del or not def then return rec end
	if def.stamp then rec.time = def.stamp(rec, self.host.store) or rec.time end
	if def.revision then rec.rev = def.revision(rec) or rec.rev end
	return rec
end

-- The module's order of two versions, for Policy.View: true when the first one counts and not the second.
local function better(self, name)
	local def = self.host.defs[name]
	local compare = def and (def.compare or (def.revision and self.host.store.Compare))
	if not compare then return nil end
	return function(a, b)
		return compare(dress(self, Facade.Record(a, Revision.Body(a)), name), dress(self, Facade.Record(b, Revision.Body(b)), name)) > 0
	end
end

-- The module's word on a version that nobody wrote, for Policy.View.
local function blank(self, name)
	local def = self.host.defs[name]
	return def and def.blank and function(rev) return guarded(self, def.blank, Facade.Record(rev, Revision.Body(rev))) == true end or nil
end

local function later(self, set, id)
	local of = self.host.later and self.host.later[set]
	return of and of[id]
end
local function long(self, set, id) return self.long[set] and self.long[set][id] end

-- Of the two sets that are one for the modules, the record that counts: a living one before a deleted one, then the later one.
local function choose(a, b)
	if not (a and b) then return a or b end
	if (a.del == true) ~= (b.del == true) then return a.del and b or a end
	return b.time > a.time and b or a
end

-- What one record shows now; the table of the set is changed in place, because the modules hold it. Returns true when it changed.
local function show(self, set, id)
	local name = TOGETHER[set] or set
	local view, def = self.views[name], self.host.defs[name]
	if not view or not def then return false end
	local parts = (APART[set] or TOGETHER[set]) and into(self.parts, set)
	local leaves, before = into(self.leaves, set), view[id]
	local was = leaves[id]
	local old = before
	if parts then old = parts[id] end
	local v = Policy.View(self.host.node.ledger, set, id, better(self, name), old and leaves[id], blank(self, name))
	for _, h in ipairs(v.beaten or {}) do self.host.node:Withdraw(h.leaf, h.rev) end
	local rec, leaf = nil, nil
	local mine, writing = later(self, set, id), long(self, set, id)
	local unsure = self.unsure[set] and self.unsure[set][id]
	if self.aside[name] and (v.rev or v.mark or v.waiting == 0) then self.aside[name][id] = nil end
	if unsure and (v.rev or v.mark or v.waiting == 0) then self.unsure[set][id], unsure = nil, nil end
	if writing then rec, leaf = writing, tostring(writing)
	elseif mine and def.publishEvery then rec, leaf = mine, tostring(mine)
	elseif v.rev then rec, leaf = v.rev, v.joined or v.leaf
	elseif v.mark then rec, leaf = v.mark, "mark " .. v.mark.w .. v.mark.t
	elseif mine or unsure then rec, leaf = mine or unsure, tostring(mine or unsure) end   -- which table: the number of a first version is always 1
	if old and (v.missing > 0 or v.waiting > 0) and not (writing or mine) then
		-- a list names a version that is not here yet, or the right to the one shown is not known any more (its author is not in the
		-- roster since a moment): until that is known, what is shown does not go, nor back to an older one
		local ledger = self.host.node.ledger
		local shown = ledger.revs[leaves[id]]
		if shown and (not rec or rec.t < shown.t and Sets.Policy(set, id) ~= "append") and ledger:Authorised(leaves[id], shown) ~= false
			and (v.missing > 0 or ledger:IsListed(leaves[id], shown) ~= false) then rec, leaf = shown, leaves[id] end
	end
	if rec then
		if old and leaf == leaves[id] then rec = old                      -- the same version: the same table
			if rec.rev == 1 and v.rev and #v.others > 0 then rec.rev = v.rev.t end   -- the other first version came after it
		elseif rec == v.rev then
			rec = dress(self, Facade.Record(v.rev, v.body), name)
			if rec and rec.rev == 1 and #v.others > 0 then rec.rev = v.rev.t end   -- two first versions: a page that keeps "the one I opened" sees them apart
		elseif rec == v.mark then rec = Facade.Record(v.mark)
		else rec = copy(rec) end
	end
	if rec and not rec.del then
		if self.over[set] and self.over[set][id] then rec = nil                   -- judged with the others of the set: it ended
		elseif def.expires and not self.opening[name] and def.expires(rec, today(self)) then rec = nil   -- an end that only the module knows (the fourth season back)
		elseif self.host.dropped and self.host.dropped(name, rec) then rec = nil                  -- of somebody who left long ago
		elseif rec ~= old and def.admit and not def.admit(rec, view) then rec = nil end
	end
	leaves[id] = rec and leaf or nil
	if parts then
		parts[id] = rec
		rec = choose(rec, self.parts[APART[set] or name] and self.parts[APART[set] or name][id])
	end
	view[id] = rec
	local tags, tag = into(self.tags, set), Revision.Tag(set, id)
	if rec then into(tags, tag)[id] = true
	elseif tags[tag] then
		tags[tag][id] = nil
		if next(tags[tag]) == nil then tags[tag] = nil end
	end
	local state = nil
	if #v.others > 0 or v.conflict or v.missing > 0 or v.waiting > 0 then
		state = { others = #v.others, conflict = v.conflict, missing = v.missing, waiting = v.waiting }
	end
	-- what depends on somebody's key, on another record or on whose characters are whose is looked at again when one of these comes
	if v.waiting > 0 or v.refused > 0 then into(self.waits, set)[id] = true
	elseif self.waits[set] then self.waits[set][id] = nil end
	local said = into(self.states, name)
	local last = said[id]
	if state and not (last and last.conflict == state.conflict and last.others == state.others and last.missing == state.missing and last.waiting == state.waiting)
		or last and not state then self.stated = true end   -- Engine/States.lua looks again
	said[id] = state
	self.stats.shown = self.stats.shown + 1
	-- the version that was shown is still there beside the new one, which does not know of it: two wrote at the same time
	local beside = false
	if rec ~= before and v.conflict then for _, h in ipairs(v.others) do if h.leaf == was and h.rev.b ~= (v.rev and v.rev.b) then beside = true end end end
	return rec ~= before, beside
end

local function ids(self, set, fn)
	for _, leaves in pairs(self.host.node.ledger.at[set] or {}) do
		for leaf in pairs(leaves) do
			local rev = self.host.node.ledger.revs[leaf]
			if rev and rev.s == set then fn(rev.i) end
		end
	end
end

-- The records of a set: { [id] = record }. Made at the first call, then kept.
function Facade:Records(set)
	local day = self.host.node.ledger:Today()
	if self.day ~= day then   -- what ended yesterday is not shown today
		local first = self.day == nil
		self.day = day
		if not first then self:All() end
	end
	return self.views[set] or self:Open(set)
end

-- Takes out what was found ended, all of it: one that depends on another that goes is not judged again without it.
local function ended(self, set, ids)
	for _, name in pairs({ set, APART[set] }) do
		self.over[name] = {}
		for _, id in ipairs(ids) do self.over[name][id] = true end
		for _, id in ipairs(ids) do guarded(self, show, self, name, id) end
		self.over[name] = nil
	end
end

-- Makes the table of a set. `yield`: in a job (Prepare).
function Facade:Open(set, yield)
	local view, def = {}, self.host.defs[set]
	self.views[set], self.opening[set] = view, true
	for _, name in pairs({ set, APART[set] }) do
		if Sets.Get(name) then
			local todo = {}
			ids(self, name, function(id) todo[id] = true end)
			for id in pairs(self.host.later and self.host.later[name] or {}) do todo[id] = true end
			for id in pairs(todo) do
				guarded(self, show, self, name, id)
				if yield then yield() end
			end
		end
	end
	-- what waits for another record of the same set (a crafter's part for its order) may have been looked at before that one
	for _, name in pairs({ set, APART[set] }) do
		local news = true
		while news and next(self.waits[name] or {}) do
			local todo = self.waits[name]
			news, self.waits[name] = false, {}
			for id in pairs(todo) do
				if guarded(self, show, self, name, id) or self.fresh then news, self.fresh = true, nil end
				if yield then yield() end
			end
		end
	end
	self.opening[set] = nil
	-- every record is judged before any goes: the end of one may depend on another (an order and the crafter's part of it)
	local over = {}
	for id, rec in pairs(def and def.expires and view or {}) do
		if not rec.del and guarded(self, def.expires, rec, today(self)) then over[#over + 1] = id end
	end
	ended(self, set, over)
	return view
end

-- Makes the tables of every set that has something, a few records in each frame: to be called once, before the modules look. Who is whose
-- first, because the rules of the others ask for it.
function Facade:Prepare(yield)
	self.day = self.day or self.host.node.ledger:Today()
	if not self.views.accounts then self:Open("accounts", yield) end
	for set in pairs(Sets.LIST) do
		if self.host.defs[set] and not self.views[set] and not Sets.Get(set).ephemeral then self:Open(set, yield) end
	end
	self:Waited()
end

-- The hourly look of Store:Prune: what ended since the last one is not shown any more. With no event, as today. Returns how many. The
-- engine takes it off the disk by itself (Engine/Retention.lua).
function Facade:Prune()
	local n = 0
	for set, view in pairs(self.views) do
		local def, over = self.host.defs[set], {}
		for id, rec in pairs(def and def.expires and view or {}) do
			if not rec.del and guarded(self, def.expires, rec, today(self)) then over[#over + 1] = id end
		end
		ended(self, set, over)
		for _, id in ipairs(over) do if view[id] == nil then n = n + 1 end end
	end
	return n
end

-- The other versions of a record that are current beside the one shown, each as its record, the newest first.
function Facade:Others(set, id)
	local out = {}
	for _, name in pairs({ set, APART[set] }) do
		local v = Sets.Get(name) and Policy.View(self.host.node.ledger, name, id, better(self, set), nil, blank(self, set))
		for _, h in ipairs(v and v.others or {}) do out[#out + 1] = dress(self, Facade.Record(h.rev, Revision.Body(h.rev)), set) end
	end
	return out
end

-- The modules know their guild only when everything was read: what came before that, beside a version shown here, is told now, so that
-- who wrote a text that lost hears of it. The module knows what it was told at an earlier login.
function Facade:TellBeside()
	for set, states in pairs(self.states) do
		local def = self.host.defs[set]
		for id, state in pairs(def and def.replaced and states or {}) do
			local rec = state.conflict and self.views[set] and self.views[set][id]
			for _, other in ipairs(rec and self:Others(set, id) or {}) do guarded(self, def.replaced, other, rec, "remote", true) end
		end
	end
end

function Facade:Get(set, id) return self:Records(set)[id] end
function Facade:Later(set, id) return later(self, set, id) ~= nil end
function Facade:State(set, id) self:Records(set) return self.states[set] and self.states[set][id] or nil end

-- Writes a record into the engine. Returns the leaf and the revision, or nil and a reason.
local function write(self, set, id, rec, yield, more)
	local body = {}
	for k, v in pairs(rec) do if not OWN[k] then body[k] = v end end
	if TOGETHER[set] then body.restricted = nil end
	self.mine[set .. "|" .. id] = true
	local leaf, rev = self.host.node:Write(set, id, not rec.del and body or nil, rec.del == true, yield, more)
	self.mine[set .. "|" .. id] = nil
	return leaf, rev
end

-- A write of this client. Returns the record, or nil and a reason: today's words, so that the pages can say them.
function Facade:Put(set, id, fields)
	local host, def = self.host, self.host.defs[set]
	local node = host.node
	if not def or not host.active(set) then return nil, "set" end
	if type(id) ~= "string" or id == "" or #id > Revision.MAX_ID then return nil, "id" end
	if not node.writer then return nil, "player" end
	if not node.host.may("own") then return nil, "guild" end
	local old = self:Get(set, id)
	if old and def.immutable then return nil, "immutable" end
	local body = {}
	for k, v in pairs(fields or {}) do if not OWN[k] then body[k] = copy(v) end end
	local mark = body.del == true
	if mark and old and old.restricted and APART[set] then body.restricted = true end   -- what is shown is deleted, wherever it is
	local at = setOf(set, body)
	if not at then return nil, "set" end
	if Sets.Standing(at, id) and not node:SignsAsOfficer() then return nil, "officer key" end
	if old and not old.del and not mark and Sets.Policy(at, id) == "append" then return nil, "owner" end   -- written once, whoever did
	if TOGETHER[at] then body.restricted = nil end
	local text, size = nil, nil
	if not mark then
		text, size = Revision.Canonical(body)
		if not text then return nil, size end
	end
	-- the module looks at the record as it will be shown
	local rec = copy(body)
	rec.id, rec.author, rec.time = id, node.host.me(), today(self)
	local stamp = node.writer:Stamp()
	local names = node.writer:Names(at, id, mark)
	local more = { stamp = stamp, seen = old and self.leaves[at] and self.leaves[at][id] or nil }   -- what the player had before them is replaced
	if more.seen and (not node.ledger.revs[more.seen] or not mark and Sets.Policy(at, id) == "append") then more.seen = nil end
	if more.seen and #names == 0 then names = { more.seen } end
	rec.rev = #names == 0 and 1 or stamp
	if TOGETHER[at] then rec.restricted = true end
	dress(self, rec, set)
	if host.size(rec) > def.maxBytes or (size or 0) > Sets.Get(at).max then return nil, "size" end
	if def.owner and not def.owner(rec, host.store) then return nil, "owner" end
	-- a right that is known to be missing: nobody would show it. Not known yet (the roster is still loading): written, and it waits
	local right = node.authority:Rights({ s = at, i = id, a = rec.author, w = node.writer.key.writer, t = stamp, n = 0, r = Revision.Names(names), k = mark and 1 or nil, b = text })
	if right == false then return nil, "authority" end
	local settling = def.settle and not mark and not old and def.settle(rec, nil) ~= nil
	local pause = (def.publishDelay or def.publishEvery or settling) and not mark and host.later
	if pause and old and def.publishDelay then return nil, "owner" end                     -- written once
	if pause then into(host.later, at)[id] = copy(rec)
	else
		if later(self, at, id) then host.later[at][id] = nil end
		-- nothing of it is in the engine: what waited is gone, and that is all
		local nothing = mark and #names == 0 and not long(self, at, id)
		if not nothing and not self.closed and (long(self, at, id) or text and #text > Facade.AT_ONCE) then   -- in slices, and one after the other
			into(self.long, at)[id] = rec
			into(self.more, at)[id] = more
		elseif not nothing then
			local leaf, why = write(self, at, id, rec, nil, more)
			if not leaf then
				self.stats.refused[why or "?"] = (self.stats.refused[why or "?"] or 0) + 1
				return nil, why
			end
			into(self.unsure, at)[id] = rec   -- until the engine shows it: `show` takes it out
		end
	end
	show(self, at, id)
	self.stats.written = self.stats.written + 1
	if self.dirty[at] then self.dirty[at][id] = nil end
	local now = self:Get(set, id)
	if def.replaced and old and now then def.replaced(old, now, "local") end
	if now or old then host.emit(set, id, "local", now == nil and "gone" or now.del and "deleted" or old and not old.del and "changed" or "new") end
	if set == "accounts" then node:AccountsChanged() end
	if pause then self:Publish(at) elseif self.long[at] and self.long[at][id] then self:WriteLong() end
	return now or rec
end

-- The long contents, one after the other. What is written again meanwhile is written again here, so that each one names the one before.
function Facade:WriteLong(yield)
	if not yield then
		if self.writing and clock(self) - self.writing < Facade.STUCK then return end
		self.writing = clock(self)
		self.host.node.job("write", function(pause) self:WriteLong(pause) self.writing = nil end)
		return
	end
	while true do
		local set, of = next(self.long)
		local id, rec = next(of or {})
		if not set then return end
		if id == nil then self.long[set] = nil
		else
			self.writing = clock(self)
			local more = self.more[set] and self.more[set][id]
			local leaf, rev = write(self, set, id, rec, yield, more)
			if self.long[set] and self.long[set][id] == rec then
				self.long[set][id], self.more[set][id] = nil, nil
				if leaf then into(self.unsure, set)[id] = rec end
				-- refused after all (the list is full, too many versions to name): the one before is shown again, and everybody is told
				if not leaf then self.stats.refused[rev or "?"] = (self.stats.refused[rev or "?"] or 0) + 1 end
				-- told once more only when it is not what was shown: refused, or made again with a later stamp (its `rev`)
				if show(self, set, id) and not (leaf and more and rev.t == more.stamp) then self.host.emit(TOGETHER[set] or set, id, "local", "changed") end
			end
		end
	end
end

-- A logout, or another guild: what is being written is written now, and what comes after is written at once. Also what waited to see
-- whether somebody else writes the same (`settle`) and nobody did: at the next login, perhaps days later, it would be too old for the others.
function Facade:Close()
	self.closed = true
	self:WriteLong(function() end)
	for set, records in pairs(self.host.later or {}) do
		local def = self.host.defs[TOGETHER[set] or set]
		if def and def.settle then guarded(self, self.Out, self, set, def, records, nil, true) end
	end
end

-- Who a version came from, when it was just written: the auctions ask (`arrived`), because a bid may claim an earlier time than the
-- one it was heard at. One that its author tells again, or that got lost and was asked for, is not such a case: under the 30 s that
-- the auctions allow (Auction.SKEW), or a bid made in time would turn into one made after the end on some computers only.
Facade.LIVE = 25   -- seconds
function Facade:Came(rev, sender)
	local def = self.host.defs[TOGETHER[rev.s] or rev.s]
	if def and def.arrived and sender and self.host.node.host.now() - Revision.Time(rev.t) <= Facade.LIVE then self.came[rev.s .. "|" .. rev.i] = sender end
end

-- The engine says that something about a record changed (the `changed` of Engine/Ledger.lua). The views are made again in slices.
function Facade:Changed(set, tag)
	if set == "_bind" then return self:Waited() end             -- somebody's key is known: what waited for it
	local ledger = self.host.node.ledger
	if set == "_endorse" or set == "_endorse!" then             -- a change of a former officer is confirmed, or not any more: that record
		for _, rev in pairs(ledger:Contents(set, tag)) do
			local about = Revision.Body(rev)
			if type(about) == "table" and type(about.s) == "string" and about.s:sub(1, 1) ~= "_" and type(about.g) == "number" then self:Changed(about.s, about.g) end
		end
		return
	end
	if set == "_left" then return end                          -- Store:SweepLeft reads it
	if set:sub(1, 1) == "_" then return self:All() end          -- a revoked key
	local dirty = self.dirty[set]
	if not dirty then dirty = {} self.dirty[set] = dirty end
	local found = false
	for leaf in pairs(ledger.at[set] and ledger.at[set][tag] or {}) do
		local rev = ledger.revs[leaf]
		if rev and rev.s == set then
			found = true
			if not self.mine[set .. "|" .. rev.i] then dirty[rev.i] = true end
		end
	end
	-- the last version of a record may be gone from the tables: what is shown under this tag is looked at again
	if not found then for id in pairs(self.tags[set] and self.tags[set][tag] or {}) do dirty[id] = true end end
	self:Soon()
end

-- A key became known: the records that waited for a right are looked at again.
function Facade:Waited()
	for set, waits in pairs(self.waits) do
		for id in pairs(waits) do self.dirty[set] = self.dirty[set] or {} self.dirty[set][id] = true end
	end
	if next(self.dirty) then self:Soon() end
end

-- The roster changed: everything that depends on a right is looked at again.
function Facade:All()
	for set in pairs(Sets.LIST) do
		local view = self.views[TOGETHER[set] or set]
		if view then
			local dirty = self.dirty[set] or {}
			self.dirty[set] = dirty
			ids(self, set, function(id) dirty[id] = true end)
			for id in pairs(self.host.later and self.host.later[set] or {}) do dirty[id] = true end
		end
	end
	self:Soon()
end

-- A set that has something to be looked at, and what. Inside an instance only those that travel there: the others wait for its end.
local function waiting(self)
	for set, dirty in pairs(self.dirty) do if not (self.host.resting and self.host.resting(set)) then return set, dirty end end
end

function Facade:Soon()
	if self.running and clock(self) - self.running < Facade.STUCK then return end
	self.running = clock(self)
	self.host.node.job("show", function(yield)
		local news = false
		while true do
			local set, dirty = waiting(self)
			if not set and news then   -- something new is here: perhaps what another record waits for
				news = false
				self:Waited()
				set, dirty = waiting(self)
			end
			if not set then break end
			self.dirty[set] = nil
			for id in pairs(dirty) do
				self.running = clock(self)
				if self:Again(set, id, yield) or self.fresh then news, self.fresh = true, nil end
				yield()
			end
		end
		self.running = nil
	end)
end

-- One record is looked at again, and who listens is told what changed. Returns true when it did.
function Facade:Again(set, id, yield)
	local name = TOGETHER[set] or set
	local def, view = self.host.defs[name], self.views[name]
	local old = view and view[id]
	local changed, beside = true, nil
	if view then changed, beside = guarded(self, show, self, set, id) end
	if not changed then return false end
	if not def then return false end
	local now = view and view[id]
	if def.replaced and old and now then guarded(self, def.replaced, old, now, "remote", beside) end
	if def.arrived and now then
		local sender = self.came[set .. "|" .. id]
		self.came[set .. "|" .. id] = nil
		guarded(self, def.arrived, now, sender and { sender = sender, dist = "GUILD" } or {}, old)
	end
	if name == "accounts" and view then self.host.node:AccountsChanged() end   -- whose characters are whose: what was refused for that
	-- nobody asked for the set yet: its listeners may all the same
	self.host.emit(name, id, "remote", not view and "changed" or now == nil and "gone" or now.del and "deleted" or old and not old.del and "changed" or "new", yield)
	return true
end

-- For the files that go on from here: Later.lua, Rules.lua, Left.lua.
Facade.Part = { copy = copy, dress = dress, into = into, show = show, write = write, better = better, guarded = guarded, TOGETHER = TOGETHER, APART = APART }
