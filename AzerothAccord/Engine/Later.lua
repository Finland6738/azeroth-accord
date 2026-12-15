-- Engine/Later: the part of Engine/Facade.lua that writes what waits in the saved table `later` (M30.1, SPEC-29 §6.5): the records of the sets
-- with `publishDelay`, `publishEvery` or `settle`, after a pause of their own. Lua 5.1. The engine is off.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Facade = ns.Engine.Facade

local pairs, next, floor, sort = pairs, next, math.floor, table.sort
local Sets, Revision, Policy = ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Policy
local show, write, better, TOGETHER = Facade.Part.show, Facade.Part.write, Facade.Part.better, Facade.Part.TOGETHER

Facade.PAUSE = { 60, 300 }     -- seconds: what a login finds in `later`

-- Writes what waited of a set, all of it together and in the order of the ids, after the pause of the set. `login`: what the last
-- session left; a random pause for every set.
function Facade:Publish(set, login)
	local host = self.host
	local def, records = host.defs[TOGETHER[set] or set], host.later and host.later[set]
	if not records or next(records) == nil or (self.publishing[set] or 0) > host.node.host.clock() then return end
	local delay = not login and def and (def.publishDelay or def.publishEvery and { def.publishEvery, def.publishEvery }) or Facade.PAUSE
	local wait = delay[1] + (delay[2] - delay[1]) * host.node.random()
	if def and def.publishEvery and not login then wait = math.max(1, (self.out[set] or -1e9) + def.publishEvery - host.node.host.clock()) end   -- the first one goes at once
	self.publishing[set] = host.node.host.clock() + wait + Facade.STUCK
	local function quiet() return host.node.host.hold() or host.resting ~= nil and host.resting(set) end
	host.after(wait, function()
		if host.gone and host.gone() or self.closed then return end   -- another guild, or a logout: at the next login
		-- in a fight, or in an instance for what does not travel there, nobody hears and nothing was heard: another pause. Asked before
		-- the job too: it would wait in the executor for the end of it, and a whole raid would write the same thing at the same moment
		if quiet() then
			self.publishing[set] = nil
			return self:Publish(set, true)
		end
		host.node.job("publish", function(yield)
			if def and not quiet() then self:Out(set, def, records, yield) end
			if next(records) == nil and host.later[set] == records then host.later[set] = nil end
			self.publishing[set] = nil
			self:Publish(set)                                    -- what could not be written, and what came meanwhile
		end)
	end)
end

-- `last`: the last occasion, at a logout.
function Facade:Out(set, def, records, yield, last)
	local host = self.host
	local list, written = {}, false
	for id in pairs(records) do list[#list + 1] = id end
	sort(list)
	if def.settle then   -- one at a time and not the same one for all: so that many share the work
		local from = floor(host.node.random() * #list)
		local turned = {}
		for i = 1, #list do turned[i] = list[(i - 1 + from) % #list + 1] end
		list = turned
	end
	for _, id in ipairs(list) do
		if host.gone and host.gone() then return end
		local rec = records[id]
		local here = nil
		if rec and def.settle then
			here = Policy.View(host.node.ledger, set, id, better(self, TOGETHER[set] or set)).rev
			if here and not def.settle(rec, Facade.Record(here, Revision.Body(here))) then here = nil end
		elseif rec and not def.publishEvery then here = host.node.ledger:Heads(set, id)[1] end
		if not rec then   -- gone meanwhile
		elseif here or (def.expires and def.expires(rec, floor(host.node.host.now()))) then records[id] = nil
		elseif (host.node:IsOfficer() or not Sets.Standing(set, id)) and (def.publishDelay or rec.author == host.node.host.me()) then
			rec.time = floor(host.node.host.now())
			local fine, why = true, nil
			if def.settle and def.owner then fine, why = def.owner(rec, host.store) end
			if not fine and why ~= "wait" then records[id] = nil   -- too old by now: the others would refuse it
			elseif fine and not (def.settle and (written and not last or (def.rate and not def.rate(rec)))) and write(self, set, id, rec, yield) then
				written, self.out[set] = true, host.node.host.clock()
				if records[id] == rec then records[id] = nil end
			end
		end
		if records[id] == nil then show(self, set, id) end
		if yield then yield() end
	end
end
function Facade:PublishAll() for set in pairs(self.host.later or {}) do self:Publish(set, true) end end
