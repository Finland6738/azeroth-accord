-- MemberTip: the main, the alts and the professions of a guildmate in the game's player tooltip, and the main's name next
-- to an alt in guild chat (#497, review I-02; SPEC-05 §5). Lua 5.1.
--
-- Text is only ADDED, by post calls the game offers to addons: Compat.Tooltip.OnUnit (TooltipDataProcessor when the client
-- has it, which the API dump does not list, else the OnTooltipSetUnit script) and Compat.Chat.AddSuffixFilter (a chat
-- event filter that appends to the end of the message). The player link, the sender and the message itself are never
-- changed; no game function is replaced and no game table written; both silent when the client has neither hook.
--
-- What is shown comes from what every member sees on the roster and the member card: the account groups (Data/Accounts.lua)
-- and the professions of the roster entry. Only characters that are MEMBERS OF THIS GUILD are named: an alt outside the
-- guild (which the card lists in grey) is not, so the tooltip and the chat never carry more than the roster itself says
-- about who is in this guild (SPEC-10 Q330). A player's own account is not labelled in the chat.
--
--   MemberTip:Info(guid) -> { main = name | nil (this is an alt), isMain, alts = { name, ... }, nAlts, profs = { "Alchemy 300" }, own }
--       or nil when the character is not in the guild. Kept per character; a change of the roster or the accounts marks it
--       old (a generation), and an old answer is renewed on the next tooltip (never inside a chat filter, never in combat
--       or in an instance, where the last one still answers).
--   MemberTip:Lines(guid) -> { { left, right } } the tooltip lines (main, at most ALTS alts then "+N", professions)
--   MemberTip:ChatSuffix(guid) -> " (main: Name)" or nil
-- No switch (ADR 0031). Nothing is sent.
local ADDON_NAME, ns = ...
ns = ns or {}
local M = {}
ns.MemberTip, ns.modules = M, ns.modules or {}
ns.modules.MemberTip = M

local type, ipairs, pcall, tostring = type, ipairs, pcall, tostring
local sort, concat = table.sort, table.concat

M.ALTS = 3          -- alts named in a tooltip; the rest is "+N"
M.CACHE_MAX = 500   -- characters kept; past that the cache starts again

local state
local function resetState(tip, chat)
	state = { info = {}, count = 0, gen = 1, refresh = {}, builds = 0, lookups = 0, shown = 0, labelled = 0, skipped = 0,
		tip = tip or false, chat = chat or false }
	M.state = state
end
resetState()

local function compat() return ns.Compat end
local function L(key) return ns.L and ns.L[key] or key end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end

-- true in combat or in an instance: no search work then.
function M.Quiet()
	local C = compat()
	if not C then return true end
	if C.InCombat() then return true end
	return (C.InInstance()) and true or false
end

local function clean(name) return type(name) == "string" and (name:gsub("[%c|]", "")) or nil end

local function build(guid)
	state.builds = state.builds + 1
	local Ro, A = ns.Roster, ns.Accounts
	local e = Ro and Ro:ByGUID(guid)
	if not e then return { none = true, gen = state.gen } end   -- not a member: kept too, so a stranger costs one lookup
	local out = { guid = guid, alts = {}, nAlts = 0, profs = {}, gen = state.gen }
	local g = A and A:GroupOf(guid)
	if g then
		out.own = g.own == true
		local me = compat().Player.GUID()
		for _, m in ipairs(g.members) do if m.guid == me then out.own = true end end
		local others = {}
		for _, m in ipairs(g.members) do
			if m.guid ~= guid and m.inGuild and not m.claimed then
				local re = Ro:ByGUID(m.guid)
				if re then
					local name = clean(re.short or re.name or m.name)
					if name and name ~= "" then
						if m.guid == g.main then out.main = name
						else others[#others + 1] = { name = name, level = tonumber(re.level) or 0, guid = m.guid } end
					end
				end
			end
		end
		sort(others, function(a, b)
			if a.level ~= b.level then return a.level > b.level end
			local c = ns.Normalize.Collate(a.name, b.name) if c ~= 0 then return c < 0 end
			return a.guid < b.guid
		end)
		for _, o in ipairs(others) do out.alts[#out.alts + 1] = o.name end
		out.nAlts = #others + (out.main and 1 or 0)
		out.isMain = g.main == guid
	end
	for _, p in ipairs(e.professions or {}) do
		local name = type(p) == "table" and clean(p.name)
		if name and name ~= "" then out.profs[#out.profs + 1] = name .. (type(p.rank) == "number" and (" " .. p.rank) or "") end
	end
	return out
end

-- The answer for a character; `ready` true = answer only from what is kept (the chat filter, combat, instances).
function M:Info(guid, ready)
	if type(guid) ~= "string" or not inGuild() then return nil end
	state.lookups = state.lookups + 1
	local held = state.info[guid]
	if held and (ready or held.gen == state.gen) then return not held.none and held or nil end
	if ready or M.Quiet() then
		if not held then state.skipped = state.skipped + 1 end
		return held and not held.none and held or nil
	end
	if state.count >= M.CACHE_MAX then state.info, state.count = {}, 0 end
	local ok, out = pcall(build, guid)
	if not ok then out = { none = true, gen = state.gen } end
	if not state.info[guid] then state.count = state.count + 1 end
	out.gen = state.gen   -- what it read is the newest, also when reading made the roster announce itself
	state.info[guid] = out
	return not out.none and out or nil
end

function M:Lines(guid)
	local info = self:Info(guid)
	local lines = {}
	if not info then return lines end
	if info.main then lines[#lines + 1] = { left = L("MTIP_MAIN"), right = info.main } end
	if #info.alts > 0 then
		local names = {}
		for i = 1, M.ALTS do
			if not info.alts[i] then break end
			names[i] = info.alts[i]
		end
		local text = concat(names, ", ")
		if #info.alts > M.ALTS then text = text .. " " .. L("ISRCH_MORE_SHORT"):format(#info.alts - M.ALTS) end
		lines[#lines + 1] = { left = L("MTIP_ALTS"), right = text }
	end
	if #info.profs > 0 then lines[#lines + 1] = { left = L("MTIP_PROFS"), right = concat(info.profs, ", ") } end
	return lines
end

local GREY, GOLD = { 0.75, 0.75, 0.75 }, { 1, 0.82, 0 }

function M:AddToTooltip(tip, guid)
	if type(tip) ~= "table" or type(tip.AddDoubleLine) ~= "function" then return 0 end
	if guid == (compat().Player.GUID()) then return 0 end   -- the player knows their own
	local lines = self:Lines(guid)
	if #lines == 0 then return 0 end
	for _, line in ipairs(lines) do
		tip:AddDoubleLine(line.left, line.right, GOLD[1], GOLD[2], GOLD[3], GREY[1], GREY[2], GREY[3])
	end
	state.shown = state.shown + 1
	if tip.Show and tip.IsShown and tip:IsShown() then tip:Show() end   -- the game resizes the tooltip to the new lines
	return #lines
end

-- A chat filter answers from what is kept: an author never seen is built a moment later, outside the filter, so that the
-- next line of that author is labelled. The chat is never delayed and never held.
local function warm(guid)
	if state.refresh[guid] then return end
	state.refresh[guid] = true
	local C = compat()
	if not (C and C.After and C.After(0.5, function()
		state.refresh[guid] = nil
		pcall(M.Info, M, guid)
	end)) then state.refresh[guid] = nil end
end

function M:ChatSuffix(guid)
	if type(guid) ~= "string" then return nil end
	local held = state.info[guid]
	if not held or held.gen ~= state.gen then warm(guid) end   -- built a moment later, outside the filter
	local info = self:Info(guid, true)
	if not info or not info.main or info.own then return nil end
	state.labelled = state.labelled + 1
	return " |cff9d9d9d" .. L("MTIP_CHAT"):format(info.main) .. "|r"
end

-- Sets both hooks once. A client without a hook shows nothing and raises nothing.
function M:Hook()
	local C = compat()
	if not state.tip then state.tip = C.Tooltip.OnUnit(function(tip, guid) M:AddToTooltip(tip, guid) end) or false end
	if not state.chat then
		state.chat = C.Chat.AddSuffixFilter("CHAT_MSG_GUILD", function(_, _, guid) return M:ChatSuffix(guid) end) or false
	end
	return state.tip, state.chat
end

-- The data changed: every kept answer is old (it still answers where nothing may be searched).
function M:Forget() state.gen = state.gen + 1 end

function M:Reset() resetState(state.tip, state.chat) end

-- Counts only (SPEC-09 §6).
function M:DebugLines()
	return { ("Member tooltip: %d lookup(s), %d build(s), %d tooltip(s) with lines, %d chat line(s) labelled, %d skipped; hooks: tooltip %s, chat %s")
		:format(state.lookups, state.builds, state.shown, state.labelled, state.skipped, tostring(state.tip or "none"),
		state.chat and "on" or "none") }
end

if ns.addon then
	ns.addon.MemberTip = M
	if ns.Bus then
		for _, event in ipairs({ "ACCOUNTS_UPDATED", "ROSTER_UPDATED", "RECIPES_UPDATED" }) do
			ns.Bus:On(event, function() M:Forget() end)
		end
		ns.Bus:On("GUILD_CHANGED", function() state.info, state.count = {}, 0 M:Forget() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			M:Hook()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Member tooltip", function() return M:DebugLines() end) end
		end)
	end
end
