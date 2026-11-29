-- ProfSeen: what the game shows about gathering, Lockpicking and the Forever skills, learned in the background and kept
-- on this computer only (M17.6; SPEC-21 §4.5-§4.7; SPEC-10 Q91, Q93, Q94; PRF-06, PRF-07). Lua 5.1.
--
-- No open source has these data, so they are learned in game:
--   nodes   the level a vein or a herb needs, by the node's name (the client's, so in the player's language):
--             - the tooltip of the object under the mouse (WORLD_CURSOR_TOOLTIP_UPDATE, C_TooltipInfo.GetWorldCursor):
--               a line with Mining or Herbalism makes it a node, a line with a level gives the level;
--             - a failed attempt (UI_ERROR_MESSAGE with the client's "requires <skill> <level>"), for the node last
--               seen under the mouse;
--             - a node gathered (UNIT_SPELLCAST_SENT on it, or a gathering spell after its tooltip, then LOOT_OPENED from
--               a world object): it needs at most the character's skill (with bonuses), and it gives the items looted
--               (the tables know nodes by item). A gathering spell is a rank spell of the tables, or one of its name.
--   boxes   the locked boxes the account has seen in its bags, bank, mail and loot, with the level their tooltip asks
--           (the client's ITEM_MIN_SKILL, Lockpicking), a few items per frame, never in combat.
--   log     for Camping and Merchant's Favor, what came before each rise: the spell cast in the last 10 seconds, the kind
--           of window open (or closed in the last 10 seconds) and the zone; the last 200 per skill.
-- Every sentence of the client is matched with its own global strings (Compat.Tooltip.Requirement), never with a
-- translation of Accord. All of it is [verify, M17.7] on Forever.
--
-- Config.db.account.prof.nodes[name]       = { l = 186 | 182, req?, max?, items = { [item] = true }, at }
-- Config.db.account.prof.boxes[item]       = { req, at }
-- Config.db.account.prof.skillLog[line]    = { { at, from, to, spell?, window?, zone? }, ... }   oldest first
-- Never a record, never sent, never in the backup; "Delete guild data" leaves it (it belongs to no guild). Nothing is
-- learned in demo mode.
--
--   ProfSeen:Nodes(line) -> { [name] = copy of the entry }     ProfSeen:Boxes() -> { { item, req, at } } by level
--   ProfSeen:Log(line) -> the entries, newest first            ProfSeen:ScanInventory(), :Queue(item)
--   ProfSeen:WantName(item)      the view waits for an item's name: PROF_SEEN_CHANGED("names") when it arrives
-- Switch: Core/Features.lua "professions" (off: nothing is read or kept). Bus: PROF_SEEN_CHANGED(what, skillLine):
-- "nodes", "boxes", "log" or "names".
local ADDON_NAME, ns = ...
ns = ns or {}
local Seen = {}
ns.ProfSeen, ns.modules = Seen, ns.modules or {}
ns.modules.ProfSeen = Seen

local type, pairs, ipairs, next, tostring = type, pairs, ipairs, next, tostring
local sort, remove = table.sort, table.remove

Seen.MINING, Seen.HERBALISM, Seen.LOCKPICKING = 186, 182, 633
Seen.NODE_LINES = { 186, 182 }
Seen.MAX_LEVEL = 1000
Seen.MAX_NODES = 500
Seen.MAX_LOG = 200
Seen.HOVER = 30        -- seconds a node seen under the mouse stands for the one tried or gathered
Seen.CAST = 15         -- seconds a cast on a node waits for its loot
Seen.BEFORE = 10       -- seconds of "what came before a rise" (SPEC-21 §4.7)
Seen.BATCH = 20        -- items looked at per frame
Seen.STEP = 0.05       -- seconds between two batches
Seen.SCAN_DELAY = 2    -- seconds the inventory changes are gathered
Seen.EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "WORLD_CURSOR_TOOLTIP_UPDATE", "UI_ERROR_MESSAGE",
	"UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "LOOT_OPENED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
	"PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "GET_ITEM_INFO_RECEIVED" }

local state
local function resetState()
	state = { queue = {}, queued = {}, checked = {}, waiting = {}, wanted = {}, pumping = false, scanning = false,
		tooltips = 0, gathered = 0, errors = 0, epoch = ((state and state.epoch) or 0) + 1 }
	Seen.state = state
end
resetState()

local function compat() return ns.Compat end
local function clock() return compat().Now() end
local function emit(...) if ns.Bus then ns.Bus:Emit("PROF_SEEN_CHANGED", ...) end end
local function level(v) return type(v) == "number" and v >= 0 and v <= Seen.MAX_LEVEL and v == math.floor(v) and v or nil end

function Seen.Enabled() return ns.Features ~= nil and ns.Features.On("professions") end
local function learning() return Seen.Enabled() and not (ns.Demo and ns.Demo:IsActive()) end

local function saved(key, create)
	local account = ns.Config and ns.Config.db.account
	if not account then return nil end
	if type(account.prof) ~= "table" then
		if not create then return nil end
		account.prof = {}
	end
	if type(account.prof[key]) ~= "table" then
		if not create then return nil end
		account.prof[key] = {}
	end
	return account.prof[key]
end

-- The name of a skill in the client's language: the character's own, else the game's name of the skill line.
local function skillName(line)
	local own = ns.ProfSkills and ns.ProfSkills:Get(line)
	if own and own.name then return own.name end
	return compat().TradeSkill.ProfessionName(line)
end

local function same(a, b) return type(a) == "string" and type(b) == "string" and a:lower() == b:lower() end

local function nodeLine(name)
	for _, line in ipairs(Seen.NODE_LINES) do
		if same(name, skillName(line)) then return line end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Gathering nodes
---------------------------------------------------------------------------------------------------------------------
-- Keeps what was learned of a node: the exact level `req` (from a tooltip or a refusal), or the upper bound `upper` and
-- the items of a gathering. The newest observation wins over one it contradicts. Returns true when something changed.
local function keep(name, line, req, upper, items)
	local nodes = saved("nodes", true)
	if not nodes or type(name) ~= "string" or name == "" then return false end
	local e = nodes[name]
	local changed = false
	if type(e) ~= "table" or e.l ~= line then
		if e == nil then
			local n = 0
			for _ in pairs(nodes) do n = n + 1 end
			if n >= Seen.MAX_NODES then return false end
		end
		e, changed = { l = line }, true
		nodes[name] = e
	end
	req, upper = level(req), level(upper)
	if req then
		if e.req ~= req then e.req, changed = req, true end
		if e.max and e.max < req then e.max, changed = nil, true end
	end
	if upper then
		if not e.max or upper < e.max then e.max, changed = upper, true end
		if e.req and e.req > upper then e.req, changed = nil, true end
	end
	for _, item in ipairs(items or {}) do
		if type(e.items) ~= "table" then e.items = {} end
		if not e.items[item] then e.items[item], changed = true, true end
	end
	if changed then
		e.at = compat().ServerTime()
		emit("nodes", line)
	end
	return changed
end

function Seen:OnWorldTooltip()
	if not learning() or compat().InCombat() then return false end
	local lines = compat().Tooltip.WorldObject()
	local name = lines[1]
	if not name then return false end
	for i = 2, #lines do
		local skill, req = compat().Tooltip.Requirement(lines[i])
		local line = nodeLine(skill or lines[i])   -- a line may be just "Mining"
		if line then
			state.hover = { name = name, line = line, at = clock() }
			state.tooltips = state.tooltips + 1
			keep(name, line, req)
			return true
		end
	end
	return false
end

local function recent(entry, seconds) return entry and clock() - entry.at <= seconds and entry or nil end

-- A refused attempt: "requires Mining 65" is about the node last under the mouse (or the one the cast was sent to).
function Seen:OnError(message)
	if not learning() then return false end
	local skill, req = compat().Tooltip.Requirement(message)
	local line = req and nodeLine(skill)
	if not line then return false end
	local hover = recent(state.hover, Seen.HOVER)
	if hover and hover.line == line then
		state.errors = state.errors + 1
		keep(hover.name, line, req)
		return true
	end
	local sent = recent(state.sent, Seen.CAST)
	local nodes = saved("nodes")
	local known = sent and nodes and nodes[sent.target]
	if known and known.l == line then
		state.errors = state.errors + 1
		keep(sent.target, line, req)
		return true
	end
	return false
end

function Seen:OnCastSent(unit, target, spell)
	if unit ~= "player" or not learning() then return end
	target = compat().Readable(target)
	state.sent = nil   -- any other cast ends what the last one was sent to
	if type(target) ~= "string" or target == "" then return end
	state.sent = { target = target, spell = compat().Readable(spell), at = clock() }
end

function Seen:OnCast(unit, spell)
	if unit ~= "player" or not learning() then return end
	spell = compat().Readable(spell)
	if type(spell) == "number" then state.cast = { spell = spell, at = clock() } end
end

-- The profession whose gathering spell `spell` is: one of its rank spells (the tables), or a spell with the same name
-- (the higher ranks of a gathering spell share it).
local function gatherLine(spell)
	if type(spell) ~= "number" or not ns.ProfData then return nil end
	local C = compat()
	local info = C.Spell.Info(spell)
	for _, line in ipairs(Seen.NODE_LINES) do
		for _, rank in ipairs(ns.ProfData.Ranks(line) or {}) do
			if rank.spell == spell then return line end
			local other = info and C.Spell.Info(rank.spell)
			if other and other.name == info.name then return line end
		end
	end
	return nil
end

function Seen:OnLoot()
	if not learning() then return false end
	local slots = compat().Loot.Slots()
	local object = false
	for _, slot in ipairs(slots) do
		self:Queue(slot.item)
		if slot.object then object = true end
	end
	if not object then return false end
	local name, line
	local sent = recent(state.sent, Seen.CAST)
	if sent then
		local nodes = saved("nodes")
		local known = nodes and nodes[sent.target]
		name, line = sent.target, gatherLine(sent.spell) or known and known.l
	else
		-- a cast without a target name: the node under the mouse, only after the gathering spell of its profession
		local hover, cast = recent(state.hover, Seen.HOVER), recent(state.cast, Seen.CAST)
		if hover and cast and gatherLine(cast.spell) == hover.line then name, line = hover.name, hover.line end
	end
	local skill = line and ns.ProfSkills and ns.ProfSkills:Get(line)
	if not skill then return false end
	local table_ = ns.ProfData and ns.ProfData.Nodes(line) or {}
	local items = {}
	for _, slot in ipairs(slots) do
		if slot.object and table_[slot.item] then items[#items + 1] = slot.item end
	end
	state.sent, state.cast = nil, nil
	state.gathered = state.gathered + 1
	keep(name, line, nil, skill.rank + (skill.bonus or 0), items)
	return true
end

function Seen:Nodes(line)
	local out = {}
	if not Seen.Enabled() then return out end
	for name, e in pairs(saved("nodes") or {}) do
		if type(e) == "table" and e.l == line then
			local items = {}
			for item in pairs(type(e.items) == "table" and e.items or {}) do items[item] = true end
			out[name] = { l = e.l, req = level(e.req), max = level(e.max), items = items, at = e.at }
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Locked boxes
---------------------------------------------------------------------------------------------------------------------
local pump

local function schedule()
	if state.pumping then return end
	state.pumping = true
	local epoch = state.epoch
	local function fire()
		if epoch ~= state.epoch then return end
		state.pumping = false
		pump()
	end
	if not compat().After(Seen.STEP, fire) then state.pumping = false end
end

-- Looks at one item's tooltip; true when a box was learned.
local function look(item, lockName)
	if not compat().Item.Info(item) then
		state.waiting[item] = true
		compat().Item.Request(item)
		return false
	end
	local lines = compat().Tooltip.Item(item)
	if #lines == 0 then return false end
	state.checked[item] = true
	for _, text in ipairs(lines) do
		local skill, req = compat().Tooltip.Requirement(text)
		if level(req) and same(skill, lockName) then
			local boxes = saved("boxes", true)
			if boxes and not (type(boxes[item]) == "table" and boxes[item].req == req) then
				boxes[item] = { req = req, at = compat().ServerTime() }
				return true
			end
		end
	end
	return false
end

pump = function()
	if not learning() or compat().InCombat() or #state.queue == 0 then return end
	local lockName = skillName(Seen.LOCKPICKING)
	if not lockName then   -- the client does not name the skill yet: nothing is marked, a later scan looks again
		state.queue, state.queued = {}, {}
		return
	end
	local found = false
	for _ = 1, Seen.BATCH do
		local item = remove(state.queue)
		if not item then break end
		state.queued[item] = nil
		if look(item, lockName) then found = true end
	end
	if #state.queue > 0 then schedule() end
	if found then emit("boxes", Seen.LOCKPICKING) end
end

function Seen:Queue(item)
	if not learning() or type(item) ~= "number" or state.checked[item] or state.queued[item] then return false end
	state.queued[item] = true
	state.queue[#state.queue + 1] = item
	schedule()
	return true
end

-- Every item of the account's inventory (bags, banks and mail of every character, the account bank).
function Seen:ScanInventory()
	local Inv = ns.Inventory
	if not (learning() and Inv) then return 0 end
	local n = 0
	local function add(item) if self:Queue(item) then n = n + 1 end end
	local function part(e)
		for item in pairs(type(e.bags) == "table" and e.bags or {}) do add(item) end
		for item in pairs(type(e.bank) == "table" and e.bank or {}) do add(item) end
		for _, m in ipairs(type(e.mail) == "table" and e.mail or {}) do add(m.i) end
	end
	for _, c in ipairs(Inv:Characters()) do part(c.entry) end
	local root = ns.Config and ns.Config.db.account.inventory
	local account = type(root) == "table" and root[Inv.ACCOUNT_KEY]
	if type(account) == "table" then part(account) end
	return n
end

local function scanSoon()
	if state.scanning or not learning() then return end
	state.scanning = true
	local epoch = state.epoch
	local function fire()
		if epoch ~= state.epoch then return end
		state.scanning = false
		Seen:ScanInventory()
	end
	if not compat().After(Seen.SCAN_DELAY, fire) then state.scanning = false end
end

function Seen:Boxes()
	local out = {}
	if not Seen.Enabled() then return out end
	for item, e in pairs(saved("boxes") or {}) do
		if type(item) == "number" and type(e) == "table" and level(e.req) then
			out[#out + 1] = { item = item, req = e.req, at = e.at }
		end
	end
	sort(out, function(a, b) if a.req ~= b.req then return a.req < b.req end return a.item < b.item end)
	return out
end

function Seen:WantName(item)
	if type(item) == "number" then state.wanted[item] = true end
end

function Seen:OnItem(item)
	if type(item) ~= "number" then return end
	if state.waiting[item] then
		state.waiting[item] = nil
		self:Queue(item)
	end
	if state.wanted[item] then
		state.wanted[item] = nil
		emit("names")
	end
end

---------------------------------------------------------------------------------------------------------------------
-- What came before a rise of a Forever skill
---------------------------------------------------------------------------------------------------------------------
function Seen:OnWindow(kind, shown)
	kind = compat().Readable(kind)
	if type(kind) ~= "number" or not learning() then return end
	if shown then
		state.window = { kind = kind }
	elseif state.window and state.window.kind == kind then
		state.window.closed = clock()
	end
end

function Seen:OnSkill(line, old, new)
	if not learning() or not (ns.ProfSkills and ns.ProfSkills.Named(line)) then return false end
	if type(old) ~= "number" or type(new) ~= "number" or new <= old then return false end
	local log = saved("skillLog", true)
	if not log then return false end
	local list = type(log[line]) == "table" and log[line] or {}
	log[line] = list
	local cast = recent(state.cast, Seen.BEFORE)
	local w = state.window
	if w and w.closed and clock() - w.closed > Seen.BEFORE then w = nil end
	list[#list + 1] = { at = compat().ServerTime(), from = old, to = new, spell = cast and cast.spell or nil,
		window = w and w.kind or nil, zone = compat().ZoneName() }
	while #list > Seen.MAX_LOG do remove(list, 1) end
	emit("log", line)
	return true
end

function Seen:Log(line)
	local out = {}
	if not Seen.Enabled() then return out end
	local log = saved("skillLog")
	local list = log and log[line]
	if type(list) ~= "table" then return out end
	for i = #list, 1, -1 do
		local e = list[i]
		if type(e) == "table" and type(e.from) == "number" and type(e.to) == "number" then out[#out + 1] = e end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Events, diagnostics
---------------------------------------------------------------------------------------------------------------------
function Seen:OnEvent(event, a, b, c, d)
	if not Seen.Enabled() then return end
	if event == "WORLD_CURSOR_TOOLTIP_UPDATE" then self:OnWorldTooltip()
	elseif event == "UI_ERROR_MESSAGE" then self:OnError(b)
	elseif event == "UNIT_SPELLCAST_SENT" then self:OnCastSent(a, b, d)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then self:OnCast(a, c)
	elseif event == "LOOT_OPENED" then self:OnLoot()
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then self:OnWindow(a, true)
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then self:OnWindow(a, false)
	elseif event == "GET_ITEM_INFO_RECEIVED" then self:OnItem(a)
	elseif event == "PLAYER_ENTERING_WORLD" then scanSoon()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if #state.queue > 0 then schedule() end
	end
end

function Seen:Reset() resetState() end

-- Counts only (SPEC-09 §6).
function Seen:DebugLines()
	local nodes, levels = 0, 0
	for _, e in pairs(saved("nodes") or {}) do
		nodes = nodes + 1
		if type(e) == "table" and e.req then levels = levels + 1 end
	end
	local rises = 0
	for _, list in pairs(saved("skillLog") or {}) do rises = rises + #list end
	return { ("ProfSeen: %d node(s), %d with a level; %d box(es); %d skill rise(s); this session: %d node tooltip(s), %d gathered, %d refused, %d item(s) queued"):format(
		nodes, levels, #self:Boxes(), rises, state.tooltips, state.gathered, state.errors, #state.queue) }
end

if ns.addon then
	ns.addon.ProfSeen = Seen
	LibStub("AceEvent-3.0"):Embed(Seen)
	for _, event in ipairs(Seen.EVENTS) do
		pcall(Seen.RegisterEvent, Seen, event, function(...) Seen:OnEvent(...) end)
	end
	if ns.Bus then
		ns.Bus:On("PROF_SKILLS_CHANGED", function(line, old, new)
			Seen:OnSkill(line, old, new)
			if line == Seen.LOCKPICKING then scanSoon() end
		end)
		ns.Bus:On("INVENTORY_CHANGED", scanSoon)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Seen.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("ProfSeen", function() return Seen:DebugLines() end)
			end
		end)
	end
end
