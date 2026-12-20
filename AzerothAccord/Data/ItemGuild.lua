-- ItemGuild: who in the guild crafts an item and who wants it, as lines of the game's item tooltip (#498, review I-03;
-- SPEC-23 §2.3.1, SPEC-06 PRO-04, SPEC-17 §4). Lua 5.1.
--
-- It adds text to the tooltip the game already built, after the game's lines and after the lines of Data/ItemSearch.lua
-- (the same hook, Compat.Tooltip.OnItem: a post call of the tooltip, never a replaced function and never a write into a
-- game table). It reads only what every member already sees:
--   * crafters  the guild characters who know a recipe that makes the item: Crafters:Who of each recipe the materials
--               cache says makes it (Reagents:Makers; a recipe the game has not given the result of yet is not known
--               to make anything). The player's own characters are left out: the player knows them.
--   * wanted    the live entries of the guild's wishlist for the item (Wishlist:Wanting; the page everybody opens).
--   * need      what the guild still needs of it, as the Demand page sums it (open orders' materials and open goals).
-- Never an officers' datum, never anything private: a record that is not in those pages is not read.
--
-- At most NAMES names of each list, then "+N". The lookup is CACHED per item and dropped when the data it reads change
-- (RECIPES_UPDATED, ROSTER_UPDATED, REAGENTS_CHANGED, WISHLIST_CHANGED, DEMAND_CHANGED, GOALS_CHANGED, GUILD_CHANGED,
-- ACCOUNTS_UPDATED): a tooltip shown a thousand times over the same item does one lookup. In combat and in an instance
-- nothing is searched: only a ready cache answers, and an item with none shows no line (the tooltip must stay light).
--
--   ItemGuild:Lines(item) -> { { left, right } }   what the tooltip adds (empty when there is nothing to say)
--   ItemGuild:AddToTooltip(tip, item) -> how many lines were added
-- No switch of its own (ADR 0031): it follows the data's (`econ` for the wishlist and the demand). Nothing is sent.
local ADDON_NAME, ns = ...
ns = ns or {}
local G = {}
ns.ItemGuild, ns.modules = G, ns.modules or {}
ns.modules.ItemGuild = G

local type, pairs, ipairs, pcall, tonumber = type, pairs, ipairs, pcall, tonumber
local sort = table.sort

G.NAMES = 3          -- names of one list; the rest is "+N"
G.CACHE_MAX = 300    -- items kept; past that the cache starts again

local state
local function resetState(hook)
	state = { lines = {}, count = 0, makers = nil, demand = nil, builds = 0, lookups = 0, shown = 0, skipped = 0, hook = hook or false }
	G.state = state
end
resetState()

local function compat() return ns.Compat end
local function L(key) return ns.L and ns.L[key] or key end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end

-- true in combat or in an instance: no search work then (the cache still answers).
function G.Quiet()
	local C = compat()
	if not C then return true end
	if C.InCombat() then return true end
	return (C.InInstance()) and true or false
end

local function Collate(a, b) return ns.Normalize.Collate(a, b) end

-- The characters who craft the item, online first then by name: { { guid, name, online } }.
local function crafters(item)
	local out = {}
	local Cr, Rg = ns.Crafters, ns.Reagents
	if not (Cr and Rg and Rg.Enabled() and Rg.Makers) then return out end
	state.makers = state.makers or Rg:Makers()
	local seen = {}
	for _, recipe in ipairs(state.makers.byItem[item] or {}) do
		for _, account in ipairs((Cr:Who(recipe))) do
			for _, m in ipairs(account.members) do
				if not m.isSelf and not seen[m.guid] and type(m.name) == "string" and m.name ~= "?" then
					seen[m.guid] = true
					out[#out + 1] = { guid = m.guid, name = m.name, online = m.online == true }
				end
			end
		end
	end
	sort(out, function(a, b)
		if a.online ~= b.online then return a.online end
		local c = Collate(a.name, b.name) if c ~= 0 then return c < 0 end
		return a.guid < b.guid
	end)
	return out
end

-- What the guild still needs of the item (the Demand page's figure), or 0.
local function need(item)
	local D = ns.Demand
	if not (D and D.Enabled() and inGuild()) then return 0 end
	if not state.demand then
		local ok, result = pcall(D.Compute, D)
		local by = {}
		for _, r in ipairs(ok and type(result) == "table" and result.rows or {}) do by[r.item] = r.need end
		state.demand = by
	end
	return tonumber(state.demand[item]) or 0
end

-- "Aria, Bob, Cy +2": at most NAMES names.
local function listText(list)
	local names = {}
	for i = 1, G.NAMES do
		if not list[i] then break end
		names[i] = list[i].name
	end
	local text = table.concat(names, ", ")
	if #list > G.NAMES then text = text .. " " .. L("ISRCH_MORE_SHORT"):format(#list - G.NAMES) end
	return text
end

local function build(item)
	state.builds = state.builds + 1
	local lines = {}
	local made = crafters(item)
	if #made > 0 then lines[#lines + 1] = { left = L("ITIP_CRAFT"), right = listText(made) } end
	local W = ns.Wishlist
	local wishers = {}
	for _, w in ipairs(W and W.Wanting and W:Wanting(item) or {}) do
		if not w.own then wishers[#wishers + 1] = w end   -- the player knows their own wishes
	end
	if #wishers > 0 then lines[#lines + 1] = { left = L("ITIP_WANT"), right = listText(wishers) } end
	local n = need(item)
	if n > 0 then lines[#lines + 1] = { left = L("ITIP_NEED"), right = tostring(n) } end
	return lines
end

function G:Lines(item)
	item = tonumber(item)
	if not item or not inGuild() then return {} end
	state.lookups = state.lookups + 1
	local held = state.lines[item]
	if held then return held end
	if G.Quiet() then
		state.skipped = state.skipped + 1
		return {}
	end
	if state.count >= G.CACHE_MAX then state.lines, state.count = {}, 0 end
	local ok, lines = pcall(build, item)
	if not ok then lines = {} end
	state.lines[item] = lines
	state.count = state.count + 1
	return lines
end

local GREY, GOLD = { 0.75, 0.75, 0.75 }, { 1, 0.82, 0 }

function G:AddToTooltip(tip, item)
	if type(tip) ~= "table" or type(tip.AddDoubleLine) ~= "function" then return 0 end
	local lines = self:Lines(item)
	if #lines == 0 then return 0 end
	for _, line in ipairs(lines) do
		tip:AddDoubleLine(line.left, line.right, GOLD[1], GOLD[2], GOLD[3], GREY[1], GREY[2], GREY[3])
	end
	state.shown = state.shown + 1
	if tip.Show and tip.IsShown and tip:IsShown() then tip:Show() end   -- the game resizes the tooltip to the new lines
	return #lines
end

-- Sets the hook on the game's item tooltips once.
function G:Hook()
	if state.hook then return state.hook end
	state.hook = compat().Tooltip.OnItem(function(tip, item) G:AddToTooltip(tip, item) end) or false
	return state.hook
end

-- The data changed: every cached answer goes (the materials' makers stay unless the materials changed).
function G:Forget(keepMakers)
	state.lines, state.count, state.demand = {}, 0, nil
	if not keepMakers then state.makers = nil end
end

function G:Reset()
	resetState(state.hook)
end

-- Counts only (SPEC-09 §6).
function G:DebugLines()
	return { ("Item guild: %d lookup(s), %d build(s), %d tooltip(s) with lines, %d skipped in combat or an instance, %d cached; hook %s")
		:format(state.lookups, state.builds, state.shown, state.skipped, state.count, tostring(state.hook or "none")) }
end

if ns.addon then
	ns.addon.ItemGuild = G
	if ns.Bus then
		for _, event in ipairs({ "RECIPES_UPDATED", "ROSTER_UPDATED", "WISHLIST_CHANGED", "DEMAND_CHANGED", "GOALS_CHANGED",
			"ACCOUNTS_UPDATED" }) do
			ns.Bus:On(event, function() G:Forget(true) end)
		end
		ns.Bus:On("REAGENTS_CHANGED", function() G:Forget() end)
		ns.Bus:On("GUILD_CHANGED", function() G:Forget() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			G:Hook()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Item guild", function() return G:DebugLines() end) end
		end)
	end
end
