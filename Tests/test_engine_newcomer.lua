-- A newcomer to a guild with 60 authors and 5,379 records, and one, three or five members online who have them all, no officer and no
-- author (T31, ENG-N6; M29.6, SPEC-29 §9.3). What is measured: how long until the page that is opened first is whole, and until all is.
-- The contents are of about 190 bytes that do not get shorter: the owner's file, deflated, is about 1 MB.
local Net = include("engine_net.lua")
local function E() return AzerothAccord.Engine end

local AUTHORS, RECORDS = 60, 5379
-- The page opened first: one set with 300 records, as many as the members of a guild may have. The others fill the rest.
local FIRST, OTHERS = "wish", { "recipecat", "quests", "coplay", "mentor" }

local function deep(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = deep(v) end
	return out
end

-- The tables of somebody who holds everything: written and signed by the authors, one after the other, and taken in by the gate.
local function library(net, keeper)
	local rng = 11
	local function text(n) local t = {} for i = 1, n do rng = rng * 16807 % 2147483647 t[i] = string.char(35 + rng % 90) end return table.concat(t) end
	local left, first = RECORDS, 0
	for a = 1, AUTHORS do
		local c = net.clients[a]
		c:Login()
		local n = math.floor(left / (AUTHORS - a + 1))
		left = left - n
		for k = 1, n do
			local set = k <= 5 and FIRST or OTHERS[k % #OTHERS + 1]
			local id = set == "recipecat" and tostring(a * 1000 + k) or c.guid .. ":" .. k
			truthy(c.node:Write(set, id, { n = k, text = text(190) }), set)
			if set == FIRST then first = first + 1 end
		end
		c.node.sealAt = net.t
		net:advance(1)
		keeper.node.authority:Heard(c.keys.writer, c.keys.pk, c.guid)
		for _, shelves in pairs({ c.node.ledger.seals[c.keys.writer] }) do
			for _, open in pairs(shelves) do for _, seal in ipairs(open) do eq((keeper.node.gate:List(deep(seal), c.keys.pk, c.name)), "taken") end end
		end
		for _, rev in pairs(c.node.ledger.revs) do eq((keeper.node.gate:Revision(deep(rev), c.name)), "taken") end
		c:Logout()
		c.g = {}
	end
	eq(first, 5 * AUTHORS)
	return first
end

local function count(c, set)
	local n = 0
	for _, rev in pairs(c.node.ledger.revs) do if not set or rev.s == set then n = n + 1 end end
	return n
end

describe("a newcomer, 5,379 records", function()
	it("with one, three and five who have them", function()
		local net = Net.new{ clients = AUTHORS + 10, officers = {}, seed = 3, loss = 0.01 }
		local keeper = net.clients[AUTHORS + 1]
		keeper:Login()
		local first = library(net, keeper)
		eq(count(keeper), RECORDS)
		keeper:Logout()
		local g = keeper.g
		for _, n in ipairs({ 1, 3, 5 }) do
			local helpers, newcomer = {}, net.clients[AUTHORS + 10]
			for i = 1, n do
				local c = net.clients[AUTHORS + i]
				c.g = deep(g)
				if i > 1 then c.g.writer = {} end
				c.opened.all = true
				c:Login()
				helpers[i] = c
			end
			net:advance(1800, 2)                                  -- they know each other, and are quiet
			net:reset()
			newcomer.g, newcomer.keys = {}, nil
			newcomer.opened = { [FIRST] = true }
			local from, lists, page, all = net.t, nil, nil, nil
			newcomer:Login()
			while net.t - from < 4 * 3600 do
				net:advance(2)
				if not lists then
					local w = 0
					for _ in pairs(newcomer.node.ledger.seals) do w = w + 1 end
					if w >= AUTHORS then lists = net.t - from end
				end
				if not page and count(newcomer, FIRST) == first then
					page = net.t - from
					newcomer.opened.all = true                       -- then every other page
					newcomer.node:Want(2)
				end
				if page and count(newcomer) >= RECORDS then all = net.t - from break end
			end
			local sum = 0
			for _, v in pairs(net.perClient) do sum = sum + v end
			log(("%d who have them: all the lists after %s s, the first page (%d records) after %s s, everything after %s; %.0f KB sent by all"):format(n, tostring(lists), first,
				tostring(page), all and ("%.0f minutes"):format(all / 60) or "more than 4 hours", sum / 1024))
			truthy(all, "everything arrives: " .. count(newcomer))
			newcomer:Logout()
			for _, c in ipairs(helpers) do c:Logout() end
		end
	end)
end)
