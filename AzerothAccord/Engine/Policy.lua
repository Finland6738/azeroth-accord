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
-- The module of a set may give its own order (`Policy.ORDER`, `Policy.RANK`, `Policy.JOIN`: M30).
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
--   others    the other current revisions, newest first ("review" and "steps": they stay until somebody names them)
--   conflict  true when a person has to choose ("review" with different contents, or a change beside a deletion)
--   missing, waiting, refused   as Ledger:Heads counts them
function Policy.View(ledger, set, id)
	local heads, info = ledger:Heads(set, id)
	local policy = Sets.Policy(set, id)
	local out = { missing = info.missing, waiting = info.waiting, refused = info.refused, others = {}, conflict = false }
	if #heads == 0 then return out end
	local live, best = values(heads), nil
	if policy == "append" then
		-- also one that a later one names: the first is never replaced, only removed by a mark
		best = first(set, values(ledger:Good(set, id)))
		live = {}
	elseif policy == "steps" then best = furthest(set, live)
	elseif policy == "review" then best = live[1]
	else best = heads[1] end          -- own, union: a deletion counts like any change
	if not best then return out end   -- only marks: deleted
	out.leaf, out.rev = best.leaf, best.rev
	if best.rev.k ~= 1 then out.body = Revision.Body(best.rev) end
	if policy == "union" and #live > 0 then
		local bodies = {}
		for i, h in ipairs(live) do bodies[i] = Revision.Body(h.rev) end
		out.body = #bodies == 1 and bodies[1] or (Policy.JOIN[set] or join)(bodies)
		out.leaf, out.rev = live[1].leaf, live[1].rev
	elseif policy == "review" or policy == "steps" then
		for _, h in ipairs(heads) do
			if h ~= best then
				out.others[#out.others + 1] = h
				if policy == "review" and h.rev.b ~= best.rev.b then out.conflict = true end
			end
		end
	end
	return out
end
