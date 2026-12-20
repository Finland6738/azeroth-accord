-- Engine/Policy: what a record shows when it has more than one current revision (M27.5, SPEC-29 §8.5). Lua 5.1. The engine
-- is off.
--
--   own      one account owns it: the newest counts
--   append   written once: the first one counts, whatever comes later
--   union    the contents are joined
--   steps    a fixed order of states: the one that went further counts
--   review   all stay. One is shown, the same on every client, with a mark that there is another, until somebody writes a
--            revision that names them all (choosing one, joining them by hand and deleting are the same operation)
--
-- First and newest are by the stamp, then by the leaf, never by arrival: every client gives the same answer for the same lists.
-- The module of a set may give its own order of two versions, as today's `compare` does (the facade passes it: `better`), or its own
-- way of joining them (`Policy.JOIN`).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Policy = {}
ns.Engine.Policy, ns.modules = Policy, ns.modules or {}
ns.modules.EnginePolicy = Policy

local type, pairs, ipairs = type, pairs, ipairs
local Sets, Revision, Ledger = ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Ledger

Policy.ORDER = {}   -- set -> function(bodyA, bodyB) -> true when A is before B ("append"); nil = no opinion
Policy.RANK = {}    -- set -> function(body) -> a number: how far a "steps" record went
Policy.JOIN = {}    -- set -> function(bodies, newest first) -> the joined body ("union")

-- Joins tables key by key, the newest first: what the newest does not have comes from the others.
local function join(bodies)
	local out = {}
	for _, body in ipairs(bodies) do
		for k, v in pairs(body) do
			if out[k] == nil then out[k] = v
			elseif type(out[k]) == "table" and type(v) == "table" then out[k] = join({ out[k], v }) end
		end
	end
	return out
end
Policy.Join = join

local function values(heads)
	local out = {}
	for _, h in ipairs(heads) do if h.rev.k ~= 1 then out[#out + 1] = h end end
	return out
end

-- The one that wins every comparison of the module. `list` is newest first, so that equal ones give the same answer everywhere.
local function winner(list, better)
	local best
	for _, h in ipairs(list) do if not best or better(h.rev, best.rev) then best = h end end
	return best
end

local function first(set, list)
	local order, best = Policy.ORDER[set], nil
	for _, h in ipairs(list) do
		if not best then best = h
		else
			local before
			if order then before = order(Revision.Body(h.rev), Revision.Body(best.rev)) if before == nil and order(Revision.Body(best.rev), Revision.Body(h.rev)) then before = false end end
			if before == nil then before = Ledger.Newest(best, h) end
			if before then best = h end
		end
	end
	return best
end

local function furthest(set, list)
	local rank, best, top = Policy.RANK[set], nil, nil
	for _, h in ipairs(list) do   -- newest first: the first of the highest rank is the newest of them
		local r = rank and rank(Revision.Body(h.rev)) or 0
		if not best or r > top then best, top = h, r end
	end
	return best
end

-- What a record shows: { body, rev, leaf } of the revision that counts (body nil: deleted, or nothing), and
--   mark      the newest deletion mark, when nothing else is left
--   joined    when the body is put together from more than one revision: their leaves as one text, newest first
--   others    the other current revisions, newest first ("review" and "steps": they stay until somebody names them)
--   conflict  true when a person has to choose ("review" with different contents, or a change beside a deletion)
--   missing, waiting, refused   as Ledger:Heads counts them
--   beaten    the versions that hold no text of anybody, when a real one is here
-- `better(revA, revB)`: the module's order. `known`: the leaf (or `joined`) that the caller shows already: its body is not opened again.
-- `blank(rev)`, for "review": true for a version that nobody wrote (a default page of the handbook, as the addon makes it). It gives way
-- to any other one, a deletion too, and of two of them the newest is shown: there is nothing to choose.
function Policy.View(ledger, set, id, better, known, blank)
	local heads, info, good = ledger:Heads(set, id)
	local policy = Sets.Policy(set, id)
	local out = { missing = info.missing, waiting = info.waiting, refused = info.refused, others = {}, conflict = false }
	if #heads == 0 then return out end
	if blank and policy == "review" and #heads > 1 then
		local real, empty = {}, {}
		for _, h in ipairs(heads) do
			local into = h.rev.k ~= 1 and blank(h.rev) and empty or real
			into[#into + 1] = h
		end
		if #real == 0 then heads = { heads[1] } elseif #empty > 0 then heads, out.beaten = real, empty end
	end
	local live, best = values(heads), nil
	if policy == "append" then
		-- also one that a later one names: the first is never replaced, only removed by a mark
		local all = values(ledger:Good(set, id, good))
		if better then table.sort(all, function(a, b) return Ledger.Newest(a, b) end) end
		best = better and winner(all, better) or first(set, all)
		live = {}
	elseif policy == "steps" then best = better and winner(live, better) or furthest(set, live)
	elseif policy == "review" then best = live[1]
	else best = heads[1] end          -- own, union: a deletion counts like any change
	if not best then                  -- only marks: deleted
		out.mark = heads[1].rev
		return out
	end
	out.leaf, out.rev = best.leaf, best.rev
	if policy == "union" and #live > 0 then
		local bodies, leaves = {}, {}
		for i, h in ipairs(live) do leaves[i] = h.leaf end
		out.leaf, out.rev, out.joined = live[1].leaf, live[1].rev, #live > 1 and table.concat(leaves, " ") or nil
		if (out.joined or out.leaf) ~= known then
			for i, h in ipairs(live) do bodies[i] = Revision.Body(h.rev) end
			out.body = #bodies == 1 and bodies[1] or (Policy.JOIN[set] or join)(bodies)
		end
		return out
	end
	if best.rev.k ~= 1 and best.leaf ~= known then out.body = Revision.Body(best.rev) end
	if policy == "review" or policy == "steps" then
		for _, h in ipairs(heads) do
			if h ~= best then
				out.others[#out.others + 1] = h
				if policy == "review" and h.rev.b ~= best.rev.b then out.conflict = true end
			end
		end
	end
	return out
end
