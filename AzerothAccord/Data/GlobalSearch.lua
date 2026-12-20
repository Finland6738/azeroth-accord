-- GlobalSearch: one search across the whole addon (issue #486, review U-03; SPEC-04 §9). Lua 5.1.
--
-- It finds pages (by their translated name, their destination and the sentence of their help), guild members and their
-- alts, the recipes somebody of the guild knows, and the items of the guild bank, of the open orders and of the
-- wishlists. It reads only what the data modules already keep, and sends nothing.
--
--   GlobalSearch:Search(text) -> { query, status = "short" | "ok" | "none", total, pending (names the client has not
--       loaded yet), combat (only the pages were searched), groups = { { kind, rows, total, more } } }
--       kind: "pages", "members", "recipes", "bank", "orders", "wishlist" (GlobalSearch.ORDER), at most CAP rows each
--       rows: { kind, name, info, rank } plus what opens them: key (page), guid (member: whose card opens), id (recipe or
--       order), item (bank, wishlist), icon, classFile
--   GlobalSearch:Invalidate(kind?)   the next search reads that kind again (all of them without `kind`)
--
-- A kind is read once and kept until its data changes: a keystroke only filters. A kind shows only while the page it
-- opens shows (a switch off, no guild, a page a member may not see). In combat only the pages are searched: reading the
-- roster and the recipes of a large guild waits until the fight is over.
local ADDON_NAME, ns = ...
ns = ns or {}
local S = {}
ns.GlobalSearch, ns.modules = S, ns.modules or {}
ns.modules.GlobalSearch = S

local type, pairs, ipairs, tostring, sort = type, pairs, ipairs, tostring, table.sort

S.CAP = 8            -- rows of one group
S.MIN = 2            -- bytes: one Latin letter is too little, one Han character is enough
S.KEYWORD_MIN = 3    -- bytes before the help sentences are searched too: two letters are in almost every sentence
S.ORDER = { "pages", "members", "recipes", "bank", "orders", "wishlist" }
-- the view each kind opens: no row of a kind whose view does not show
S.TARGET = { members = "roster", recipes = "professions", bank = "bank", orders = "orders", wishlist = "market" }

local cache = {}     -- kind -> { rows, pending }
S.builds = {}        -- kind -> how often it was read (the tests and /accord debug)

local function L(key) return ns.L and ns.L[key] or key end
local function fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)

function S:Invalidate(kind)
	if kind then cache[kind] = nil else cache = {} end
end

---------------------------------------------------------------------------------------------------------------------
-- Matching
---------------------------------------------------------------------------------------------------------------------
local function trim(text) return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- The text to look for, folded: the [name] of a pasted link, else the text.
function S.Normalize(text)
	if type(text) ~= "string" then return "" end
	local linked = text:match("|h%[(.-)%]|h")
	if linked then text = linked end
	return trim(fold(trim((text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))))
end

local function wordsOf(needle)
	local out = {}
	for w in needle:gmatch("%S+") do out[#out + 1] = w end
	return out
end

local function hasAll(text, words)
	for _, w in ipairs(words) do
		if not text:find(w, 1, true) then return false end
	end
	return true
end

-- 1 the whole name, 2 the name starts with the text, 3 the name holds every word of it, nil no match.
local function rankOf(folded, q)
	if folded == q.needle then return 1 end
	if folded:find(q.needle, 1, true) == 1 then return 2 end
	if hasAll(folded, q.words) then return 3 end
	return nil
end

local function byRank(a, b)
	if a.rank ~= b.rank then return a.rank < b.rank end
	if a.order and b.order and a.order ~= b.order then return a.order < b.order end
	local c = ns.Normalize.Collate(a.name, b.name)
	if c ~= 0 then return c < 0 end
	return tostring(a.sortKey) < tostring(b.sortKey)
end

-- A copy of an indexed row with its rank (the index itself is not changed by a search).
local function found(row, rank)
	local out = {}
	for k, v in pairs(row) do out[k] = v end
	out.rank = rank
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Reading each kind (once, until its data changes)
---------------------------------------------------------------------------------------------------------------------
local build = {}

-- The pages the rail shows now, so a page a member may not open is never here.
function build.pages()
	local rows = {}
	local Shell = ns.Shell
	if not Shell then return rows, 0 end
	for _, dest in ipairs(Shell:DestList()) do
		for _, p in ipairs(Shell:PageList(dest.id)) do
			local help = Shell.PAGE_HELP[p.key]
			local name = tostring(p.text)
			rows[#rows + 1] = { kind = "pages", key = p.key, name = name, info = dest.label, sortKey = p.key,
				order = #rows + 1, folded = fold(name), dest = fold(tostring(dest.label)),
				keywords = fold(name .. " " .. tostring(dest.label) .. " " .. (p.categoryText or "") .. " " .. (help and L(help) or "")) }
		end
	end
	return rows, 0
end

local function shortName(e) return e and (e.short or e.name) or nil end

local function classLine(level, classFile)
	local class = classFile and ns.Roster and ns.Roster.ClassName(classFile) or nil
	local parts = {}
	if level and level > 0 then parts[#parts + 1] = tostring(level) end
	if class then parts[#parts + 1] = class end
	return table.concat(parts, " · ")
end

-- The guild's members, and the alts of their accounts that are not in the guild (they open the card of one that is).
function build.members()
	local rows = {}
	local R, A = ns.Roster, ns.Accounts
	if not R then return rows, 0 end
	local function add(guid, name, open, level, classFile, main, outside)
		local info = classLine(level, classFile)
		if main then
			local alt = L(outside and "GSK_ALT_OUT" or "GSK_ALT_OF"):format((main:gsub("|", "||")))
			info = info == "" and alt or (info .. " · " .. alt)
		end
		rows[#rows + 1] = { kind = "members", name = name, info = info, guid = open, who = guid, classFile = classFile,
			sortKey = guid, folded = fold(name), main = main and fold(main) or nil }
	end
	local function mainName(g, guid)
		if not g or g.main == guid then return nil end
		return shortName(R:ByGUID(g.main)) or (g.byGUID[g.main] and g.byGUID[g.main].name)
	end
	for _, e in ipairs(R:Members()) do
		local name = shortName(e)
		if e.guid and name then
			local g = A and A:GroupOf(e.guid)
			add(e.guid, name, e.guid, e.level, e.classFile, mainName(g, e.guid), false)
		end
	end
	for _, g in ipairs(A and A:Groups() or {}) do
		local anchor = R:ByGUID(g.main) and g.main or nil
		for _, m in ipairs(g.members) do
			if anchor then break end
			if R:ByGUID(m.guid) then anchor = m.guid end
		end
		if anchor then
			for _, m in ipairs(g.members) do
				if not R:ByGUID(m.guid) and m.name then
					local main = mainName(g, m.guid) or shortName(R:ByGUID(anchor))
					add(m.guid, m.name, anchor, m.level, m.classFile, main, true)
				end
			end
		end
	end
	return rows, 0
end

-- The item's name, or nil while the client has not loaded it (asked for once by the caller's module).
local function itemInfo(item)
	local C = ns.Compat
	local info = C.Item.Info(item)
	if not info then C.Item.Request(item) end
	return info
end

function build.bank()
	local rows, pending = {}, 0
	local Req = ns.BankRequests
	if not Req then return rows, 0 end
	for item, held in pairs(Req:BankItems()) do
		local info = itemInfo(item)
		if info then
			rows[#rows + 1] = { kind = "bank", item = item, name = info.name, icon = info.icon, sortKey = item,
				info = L("GSK_IN_BANK"):format(held.available), folded = fold(info.name) }
		else
			pending = pending + 1
		end
	end
	return rows, pending
end

function build.orders()
	local rows = {}
	local O = ns.Orders
	if not O then return rows, 0 end
	for _, o in ipairs(O:List()) do
		rows[#rows + 1] = { kind = "orders", id = o.id, name = o.recipeName, sortKey = o.id, folded = fold(o.recipeName),
			info = L("ORD_PARTIES"):format((o.buyerName:gsub("|", "||")), (o.crafterName:gsub("|", "||"))) }
	end
	return rows, 0
end

-- One row per item somebody of the guild wishes for.
function build.wishlist()
	local rows, pending = {}, 0
	local W = ns.Wishlist
	if not W then return rows, 0 end
	local byItem, order = {}, {}
	for _, w in ipairs(W:Guild()) do
		local e = byItem[w.item]
		if not e then
			e = { item = w.item, names = {} }
			byItem[w.item], order[#order + 1] = e, e
		end
		e.names[#e.names + 1] = w.name
	end
	for _, e in ipairs(order) do
		local info = itemInfo(e.item)
		if info then
			rows[#rows + 1] = { kind = "wishlist", item = e.item, name = info.name, icon = info.icon, sortKey = e.item,
				folded = fold(info.name),
				info = #e.names == 1 and L("GSK_WANTED_ONE"):format((e.names[1]:gsub("|", "||"))) or L("GSK_WANTED"):format(#e.names) }
		else
			pending = pending + 1
		end
	end
	return rows, pending
end

local function index(kind)
	local c = cache[kind]
	if c then return c end
	local rows, pending = build[kind]()
	c = { rows = rows, pending = pending or 0 }
	cache[kind] = c
	S.builds[kind] = (S.builds[kind] or 0) + 1
	return c
end

---------------------------------------------------------------------------------------------------------------------
-- Searching each kind
---------------------------------------------------------------------------------------------------------------------
local match = {}

function match.pages(q)
	local out = {}
	local c = index("pages")
	for _, row in ipairs(c.rows) do
		local rank = rankOf(row.folded, q)
		-- then the pages of the destination typed, then those whose help sentence says it
		if not rank and rankOf(row.dest, q) then rank = 4 end
		if not rank and #q.needle >= S.KEYWORD_MIN and hasAll(row.keywords, q.words) then rank = 5 end
		if rank then out[#out + 1] = found(row, rank) end
	end
	return out, 0
end

-- By the character's name, else by the name of its main (its alts are found with it).
function match.members(q)
	local out = {}
	for _, row in ipairs(index("members").rows) do
		local rank = rankOf(row.folded, q)
		if not rank and row.main and rankOf(row.main, q) then rank = 4 end
		if rank then out[#out + 1] = found(row, rank) end
	end
	return out, 0
end

-- The recipes come from the reverse index "who can craft" already keeps (Data/Crafters.lua).
function match.recipes(q)
	local out = {}
	if not ns.Crafters then return out, 0 end
	local list, pending = ns.Crafters:Find(function(folded) return rankOf(folded, q) end)
	for _, r in ipairs(list) do
		out[#out + 1] = { kind = "recipes", id = r.id, name = r.folded, rank = r.rank, count = r.count, sortKey = r.id }
	end
	return out, pending
end

local function byName(kind)
	return function(q)
		local out = {}
		local c = index(kind)
		for _, row in ipairs(c.rows) do
			local rank = rankOf(row.folded, q)
			if rank then out[#out + 1] = found(row, rank) end
		end
		return out, c.pending
	end
end
match.bank, match.orders, match.wishlist = byName("bank"), byName("orders"), byName("wishlist")

-- The names, icons and counts of the recipes shown (only those: the rest are never asked for).
local function finishRecipes(rows)
	local R = ns.Recipes
	local wanted = {}
	for _, row in ipairs(rows) do
		row.name = R and R.NameOf(row.id) or row.name
		row.icon = R and R.IconOf(row.id, wanted) or nil
		row.info = L("GSK_CRAFTERS"):format(row.count)
	end
	if R then R.AskIcons(wanted) end
end

local function shows(kind)
	local target = S.TARGET[kind]
	if not target then return true end
	local Shell = ns.Shell
	return Shell ~= nil and Shell.Visible(Shell.views[target])
end

function S:Search(text)
	local needle = S.Normalize(text)
	local out = { query = needle, status = "short", total = 0, pending = 0, groups = {} }
	if #needle < S.MIN then return out end
	local q = { needle = needle, words = wordsOf(needle) }
	out.combat = ns.Compat ~= nil and ns.Compat.InCombat() or false
	for _, kind in ipairs(S.ORDER) do
		if shows(kind) and (kind == "pages" or not out.combat) then
			local list, pending = match[kind](q)
			out.pending = out.pending + (pending or 0)
			if #list > 0 then
				sort(list, byRank)
				local total = #list
				for i = total, S.CAP + 1, -1 do list[i] = nil end
				if kind == "recipes" then finishRecipes(list) end
				out.groups[#out.groups + 1] = { kind = kind, rows = list, total = total, more = total - #list }
				out.total = out.total + total
			end
		end
	end
	out.status = out.total > 0 and "ok" or "none"
	return out
end

if ns.addon then
	ns.addon.GlobalSearch = S
	if ns.Bus then
		local function drop(...)
			local kinds = { ... }
			return function() for _, k in ipairs(kinds) do S:Invalidate(k) end end
		end
		ns.Bus:On("ROSTER_UPDATED", drop("members", "bank", "orders", "wishlist"))
		ns.Bus:On("ACCOUNTS_UPDATED", drop("members"))
		ns.Bus:On("BANK_CAPTURED", drop("bank"))
		ns.Bus:On("RECIPE_NAMES_UPDATED", drop("orders"))
		ns.Bus:On("STORE_CHANGED", function(set)
			if set == "bank" then S:Invalidate("bank") end
			if ns.Orders and set == ns.Orders.SET then S:Invalidate("orders") end
			if ns.Wishlist and set == ns.Wishlist.SET then S:Invalidate("wishlist") end
		end)
		-- what the player may see changed: everything again
		for _, event in ipairs({ "ROLE_CHANGED", "GUILD_CHANGED", "FEATURE_CHANGED", "COMMUNITY_CHANGED", "DEMO_CHANGED",
			"SETTINGS_CHANGED" }) do
			ns.Bus:On(event, function() S:Invalidate() end)
		end
	end
end
