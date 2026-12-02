-- ItemSearch: where the account's items are, for the Search page and the item tooltips of the Personal section (M19.3;
-- SPEC-23 §2.2, §2.3, PER-01, PER-02). Lua 5.1. Accord's own code: BagSync and Altoholic were inspiration only.
--
-- It reads what Data/Inventory.lua keeps in the personal file (bags, bank and mail of every character of this WoW
-- account, on every realm and faction, each part with its own time; the account bank) and the guild bank snapshot of M5
-- (Data/BankRequests.lua BankItems). It reads nothing from the game itself and never waits for a window: the parts are
-- collected in the background while each character plays (SPEC-23 §3.3, §4). Nothing here is ever sent.
--
--   ItemSearch:Holders(item) -> { item, chars = { { guid, name, classFile, realm, faction, own, bags, bank, mail, n, at } },
--       n (the characters and the account bank), account, accountAt, guild, guildAt, more }
--       chars: the logged-in character first, then by count; a hidden character (SPEC-23 §3.6) is left out; `at` is the
--       oldest read of the parts that hold the item. guild/guildAt: the guild bank snapshot, nil outside a guild.
--   ItemSearch:Search(text) -> { rows = { Holders + { name, icon, quality, link } }, loading (items whose name the client
--       has not loaded yet: asked, found by a later search), more (rows beyond RESULT_MAX), empty (no text) }
--       text: a part of the name (any case), an item id, or an item link
--   ItemSearch:Missing(item) -> how many more the shopping list needs (M13.4 Shopping:Compute), or 0
--   ItemSearch:TipLines(item) -> { { left, right, kind } } the lines the item tooltips add; kind = "char" (with classFile),
--       "account", "guild", "total", "more", "shopping"
--   ItemSearch:AddToTooltip(tip, item) adds them to a game tooltip; the hook (Compat.Tooltip.OnItem) is set at enable
-- Switch: Core/Features.lua "personal" (off: no rows, no tooltip lines). The demo shows the demo's invented inventory.
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local S = {}
ns.ItemSearch, ns.modules = S, ns.modules or {}
ns.modules.ItemSearch = S

local type, pairs, ipairs, tostring, tonumber, floor, sort = type, pairs, ipairs, tostring, tonumber, math.floor, table.sort

S.RESULT_MAX = 200        -- rows of one search
S.TIP_CHARS = 8           -- characters in a tooltip; the rest are "+N more"
S.TIP_AGE = 86400         -- a tooltip line shows its age past one day (SPEC-23 §5)
S.CACHE = 10              -- seconds a tooltip's lines and the shopping computation are kept

local state
local function resetState()
	state = { tips = {}, shop = false, searches = 0, tipsShown = 0, hook = false }
	S.state = state
end
resetState()

local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function L(key) return ns.L and ns.L[key] or key end

function S.Enabled() return ns.Features ~= nil and ns.Features.On("personal") end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

---------------------------------------------------------------------------------------------------------------------
-- Gathering
---------------------------------------------------------------------------------------------------------------------
local function partCount(e, key, item) return type(e[key]) == "table" and tonumber(e[key][item]) or 0 end

local function mailCount(e, item, t)
	local n = 0
	for _, m in ipairs(type(e.mail) == "table" and e.mail or {}) do
		if type(m) == "table" and m.i == item and (not m.x or m.x > t) then n = n + (tonumber(m.n) or 0) end
	end
	return n
end

-- What every lookup needs once: the visible characters with their entries, the account bank, the guild bank.
local function context()
	local Inv = ns.Inventory
	local ctx = { chars = {}, t = now() }
	if not Inv then return ctx end
	local reg = ns.Characters
	for _, c in ipairs(Inv:Characters()) do
		local row = reg and not demo() and reg.Enabled() and reg:Get(c.guid) or nil
		if not (row and row.hidden) then
			ctx.chars[#ctx.chars + 1] = { guid = c.guid, name = (row and row.name) or c.name, classFile = row and row.classFile,
				realm = c.realm, faction = c.faction or (row and row.faction), own = c.own, entry = c.entry }
		end
	end
	local root = Inv.Root and Inv.Root(false)
	local acc = type(root) == "table" and root[Inv.ACCOUNT_KEY]
	ctx.account = type(acc) == "table" and acc or nil
	if ns.BankRequests and ns.GuildKey and ns.GuildKey:Current() then
		local ok, items = pcall(ns.BankRequests.BankItems, ns.BankRequests)
		ctx.guild = ok and type(items) == "table" and items or nil
	end
	return ctx
end

local function holders(ctx, item)
	local out = { item = item, chars = {}, n = 0, account = 0 }
	for _, c in ipairs(ctx.chars) do
		local e = c.entry
		local bags, bank, mail = partCount(e, "bags", item), partCount(e, "bank", item), mailCount(e, item, ctx.t)
		local n = bags + bank + mail
		if n > 0 then
			local at
			for _, p in ipairs({ { bags, e.bagsAt }, { bank, e.bankAt }, { mail, e.mailAt } }) do
				if p[1] > 0 and type(p[2]) == "number" and (not at or p[2] < at) then at = p[2] end
			end
			out.chars[#out.chars + 1] = { guid = c.guid, name = c.name, classFile = c.classFile, realm = c.realm,
				faction = c.faction, own = c.own, bags = bags, bank = bank, mail = mail, n = n, at = at }
			out.n = out.n + n
		end
	end
	sort(out.chars, function(a, b)
		if a.own ~= b.own then return a.own end
		if a.n ~= b.n then return a.n > b.n end
		if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
		return a.guid < b.guid
	end)
	if ctx.account then
		out.account = partCount(ctx.account, "bank", item)
		out.accountAt = ctx.account.bankAt
		out.n = out.n + out.account
	end
	if ctx.guild then
		local held = ctx.guild[item]
		out.guild = held and tonumber(held.available) or 0
		out.guildAt = held and held.time or nil
	end
	return out
end

function S:Holders(item)
	item = tonumber(item)
	if not (item and S.Enabled()) then return { item = item, chars = {}, n = 0, account = 0 } end
	return holders(context(), item)
end

---------------------------------------------------------------------------------------------------------------------
-- Search
---------------------------------------------------------------------------------------------------------------------
local function trim(text) return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- Every item id the context knows: bags, bank and mail of the visible characters, the account bank, the guild bank.
local function allItems(ctx)
	local set = {}
	for _, c in ipairs(ctx.chars) do
		local e = c.entry
		for item in pairs(type(e.bags) == "table" and e.bags or {}) do set[item] = true end
		for item in pairs(type(e.bank) == "table" and e.bank or {}) do set[item] = true end
		for _, m in ipairs(type(e.mail) == "table" and e.mail or {}) do
			if type(m) == "table" and m.i and (not m.x or m.x > ctx.t) then set[m.i] = true end
		end
	end
	for item in pairs(ctx.account and type(ctx.account.bank) == "table" and ctx.account.bank or {}) do set[item] = true end
	for item, held in pairs(ctx.guild or {}) do
		if type(held) == "table" and (tonumber(held.available) or 0) > 0 then set[item] = true end
	end
	return set
end

function S:Search(text)
	local out = { rows = {}, loading = 0, more = 0 }
	if not S.Enabled() then return out end
	text = trim(text)
	if text == "" then out.empty = true return out end
	state.searches = state.searches + 1
	local C = compat()
	local id = text:find("^%d+$") and tonumber(text) or C.Tooltip.ItemID(text)
	local needle = Fold(text)
	local ctx = context()
	for item in pairs(allItems(ctx)) do
		if type(item) == "number" then
			local info = C.Item.Info(item)
			local match
			if id then
				match = item == id
			elseif info then
				match = Fold(info.name):find(needle, 1, true) ~= nil
			else
				out.loading = out.loading + 1
				C.Item.Request(item)
			end
			if match then
				local h = holders(ctx, item)
				if h.n > 0 or (h.guild or 0) > 0 then
					h.name = info and info.name or ("item:" .. item)
					h.icon, h.quality, h.link = info and info.icon or C.Item.Icon(item), info and info.quality, info and info.link
					out.rows[#out.rows + 1] = h
				end
			end
		end
	end
	sort(out.rows, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.item < b.item
	end)
	if #out.rows > S.RESULT_MAX then
		out.more = #out.rows - S.RESULT_MAX
		for i = #out.rows, S.RESULT_MAX + 1, -1 do out.rows[i] = nil end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The shopping list (M13.4): "Shopping list: N more needed"
---------------------------------------------------------------------------------------------------------------------
function S:Missing(item)
	local Shop = ns.Shopping
	if not (Shop and Shop.Enabled() and #Shop:List() > 0) then return 0 end
	local t = now()
	if not state.shop or t - state.shop.at > S.CACHE then
		local ok, result = pcall(Shop.Compute, Shop)
		local by = {}
		for _, r in ipairs(ok and type(result) == "table" and result.rows or {}) do
			if (r.missing or 0) > 0 then by[r.item] = (by[r.item] or 0) + r.missing end
		end
		state.shop = { at = t, by = by }
	end
	return state.shop.by[tonumber(item)] or 0
end

---------------------------------------------------------------------------------------------------------------------
-- Tooltip lines
---------------------------------------------------------------------------------------------------------------------
local function ageText(at, t)
	if type(at) ~= "number" or t - at <= S.TIP_AGE then return nil end
	return ns.Provenance and ns.Provenance.AgeText(t - at) or nil
end

-- "12 (Bags 10, Bank 2)" with the age past one day.
function S.WhereText(c, t)
	local parts = {}
	if c.bags > 0 then parts[#parts + 1] = L("ISRCH_BAGS"):format(c.bags) end
	if c.bank > 0 then parts[#parts + 1] = L("ISRCH_BANK"):format(c.bank) end
	if c.mail > 0 then parts[#parts + 1] = L("ISRCH_MAIL"):format(c.mail) end
	local text = L("ISRCH_WHERE"):format(c.n, table.concat(parts, ", "))
	local age = ageText(c.at, t or now())
	if age then text = text .. " · " .. age end
	return text
end

function S:TipLines(item)
	item = tonumber(item)
	if not (item and S.Enabled()) then return {} end
	local t = now()
	local held = state.tips[item]
	if held and t - held.at <= S.CACHE then return held.lines end
	local h = holders(context(), item)
	local out = {}
	for i, c in ipairs(h.chars) do
		if i > S.TIP_CHARS then
			out[#out + 1] = { left = L("ISRCH_TIP_MORE"):format(#h.chars - S.TIP_CHARS), kind = "more" }
			break
		end
		out[#out + 1] = { left = c.name or "?", right = S.WhereText(c, t), kind = "char", classFile = c.classFile }
	end
	if h.account > 0 then
		local right = tostring(h.account)
		local age = ageText(h.accountAt, t)
		if age then right = right .. " · " .. age end
		out[#out + 1] = { left = L("ISRCH_ACCOUNT_BANK"), right = right, kind = "account" }
	end
	if #h.chars + (h.account > 0 and 1 or 0) > 1 then
		out[#out + 1] = { left = L("ISRCH_TOTAL"), right = tostring(h.n), kind = "total" }
	end
	if (h.guild or 0) > 0 then
		local right = tostring(h.guild)
		local age = ageText(h.guildAt, t)
		if age then right = right .. " · " .. age end
		out[#out + 1] = { left = L("ISRCH_GUILD_BANK"), right = right, kind = "guild" }
	end
	local missing = self:Missing(item)
	if missing > 0 then out[#out + 1] = { left = L("ISRCH_SHOPPING"):format(missing), kind = "shopping" } end
	state.tips[item] = { at = t, lines = out }
	return out
end

local GREY, GOLD, BLUE = { 0.75, 0.75, 0.75 }, { 1, 0.82, 0 }, { 0.53, 0.75, 1 }

function S:AddToTooltip(tip, item)
	if type(tip) ~= "table" or type(tip.AddDoubleLine) ~= "function" then return 0 end
	local lines = self:TipLines(item)
	if #lines == 0 then return 0 end
	for _, line in ipairs(lines) do
		if line.right then
			local lc = GOLD
			local c = line.kind == "char" and line.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[line.classFile]
			if c then lc = { c.r, c.g, c.b } elseif line.kind == "guild" then lc = BLUE end
			tip:AddDoubleLine(line.left, line.right, lc[1], lc[2], lc[3], GREY[1], GREY[2], GREY[3])
		else
			local lc = line.kind == "shopping" and GOLD or GREY
			tip:AddLine(line.left, lc[1], lc[2], lc[3])
		end
	end
	state.tipsShown = state.tipsShown + 1
	if tip.Show and tip.IsShown and tip:IsShown() then tip:Show() end   -- the game resizes the tooltip to the new lines
	return #lines
end

-- Sets the hook on the game's item tooltips once (they show the lines only while the switch is on).
function S:Hook()
	if state.hook then return state.hook end
	state.hook = compat().Tooltip.OnItem(function(tip, item) S:AddToTooltip(tip, item) end) or false
	return state.hook
end

function S:Forget() state.tips, state.shop = {}, false end

function S:Reset()
	local hook = state.hook
	resetState()
	state.hook = hook
end

-- Counts only (SPEC-09 §6).
function S:DebugLines()
	return { ("Item search: %d search(es), %d tooltip(s) with lines, %d cached; tooltip hook %s"):format(state.searches,
		state.tipsShown, (function() local n = 0 for _ in pairs(state.tips) do n = n + 1 end return n end)(),
		tostring(state.hook or "none")) }
end

if ns.addon then
	ns.addon.ItemSearch = S
	if ns.Bus then
		for _, event in ipairs({ "INVENTORY_CHANGED", "CHARACTERS_CHANGED", "SHOPPING_CHANGED", "GUILD_CHANGED" }) do
			ns.Bus:On(event, function() S:Forget() end)
		end
		ns.Bus:On("STORE_CHANGED", function(set) if set == "bank" then S:Forget() end end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			S:Hook()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Item search", function() return S:DebugLines() end) end
		end)
	end
end
