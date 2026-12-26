-- AHTree (Data/AuctionHouse/Tree.lua): the category tree of the Auction house page (M35.7; SPEC-32 §11.2, SPEC-10 Q434).
-- Lua 5.1. Nothing here draws or writes a saved table.
--
-- The tree is the game's own classes and sub-classes of the items in the scan: an item is placed by GetItemInfoInstant, which the
-- client knows of every item, and the names are the client's, so no category is a text of the addon. An item the client cannot
-- place (no class, or a class it has no name for) goes to "Other", and a sub-class without a name to an "Other" under its class:
-- every item is in exactly one node and the counts add up. The place of each item of a sheet is kept in ONE byte (the KINDS), for
-- the 1.0 MB of the open page (Q427).
--
--   Tree.Classify(n, idAt, yield) -> kinds { n, blocks, list } | nil      idAt(i) -> the item id of the i-th row of the sheet;
--                                      list[code] = { class, sub, className, subName }; code 0 = "Other"
--   Tree.Code(kinds, i) -> the code of the i-th row
--   Tree.Count(kinds, yield) -> { [code] = items } | nil                  every item of the sheet
--   Tree.Accept(kinds, node) -> { [code] = true } | nil                   the codes under a node; nil for "all"
--   Tree.Rows(kinds, counts, open, node) -> the rows of the tree as they are shown: { key, name (nil for "all"), count, sub, open }
--                                      "all" first, the classes by name, "Other" last; the sub-classes of the class `open` under
--                                      it. A node with no item is left out, unless it is the chosen one.
-- Keys: "all", "other", "c<class>", "s<class>:<sub>".
local ADDON_NAME, ns = ...
ns = ns or {}
local Tree = {}
ns.AHTree, ns.modules = Tree, ns.modules or {}
ns.modules.AHTree = Tree
if ns.addon then ns.addon.AHTree = Tree end

local ipairs, pairs, floor, tonumber = ipairs, pairs, math.floor, tonumber
local byte, char, concat, sort = string.byte, string.char, table.concat, table.sort

Tree.PER = 1024        -- items of a block of the kinds
Tree.STEP = 64         -- items between two looks at the frame's time
Tree.MAX_CODE = 255    -- a code is one byte

local function never() return false end

function Tree.Classify(n, idAt, yield)
	yield = yield or never
	local Item = ns.Compat.Item
	local blocks, buf, k = {}, {}, 0
	local list, codes, classNames, last = {}, {}, {}, 0

	local function codeOf(id)
		local class, sub = Item.Class(id)
		if not class then return 0 end
		sub = sub or 0
		local key = class * 1000 + sub
		local code = codes[key]
		if code then return code end
		local className = classNames[class]
		if className == nil then
			className = Item.ClassName(class) or false
			classNames[class] = className
		end
		code = 0
		if className and last < Tree.MAX_CODE then
			last = last + 1
			code = last
			list[code] = { class = class, sub = sub, className = className, subName = Item.SubClassName(class, sub) }
		end
		codes[key] = code
		return code
	end

	for i = 1, n do
		k = k + 1
		buf[k] = char(codeOf(idAt(i)))
		if k == Tree.PER then
			blocks[#blocks + 1] = concat(buf, "", 1, k)
			k = 0
		end
		if i % Tree.STEP == 0 and yield() then return nil end
	end
	if k > 0 then blocks[#blocks + 1] = concat(buf, "", 1, k) end
	return { n = n, blocks = blocks, list = list }
end

function Tree.Code(kinds, i)
	return byte(kinds.blocks[floor((i - 1) / Tree.PER) + 1], (i - 1) % Tree.PER + 1)
end

function Tree.Count(kinds, yield)
	yield = yield or never
	local out = {}
	for i = 1, kinds.n do
		local code = Tree.Code(kinds, i)
		out[code] = (out[code] or 0) + 1
		if i % (Tree.STEP * 4) == 0 and yield() then return nil end
	end
	return out
end

function Tree.Accept(kinds, node)
	if node == nil or node == "all" then return nil end
	local out = {}
	if node == "other" then
		out[0] = true
		return out
	end
	local class = tonumber(node:match("^c(%d+)$"))
	local sc, ss = node:match("^s(%d+):(%d+)$")
	sc, ss = tonumber(sc), tonumber(ss)
	for code, e in ipairs(kinds.list) do
		if e.class == class or (e.class == sc and e.sub == ss) then out[code] = true end
	end
	return out
end

-- By the client's name, in the order of the game; a node the client has no name for ("Other") last, then by number.
local function byName(a, b)
	if (a.name == nil) ~= (b.name == nil) then return b.name == nil end
	if a.name and a.name ~= b.name then
		local c = ns.Normalize.Collate(a.name, b.name)
		if c ~= 0 then return c < 0 end
	end
	return a.id < b.id
end

function Tree.Rows(kinds, counts, open, node)
	local classes, byClass, total = {}, {}, 0
	for _, n in pairs(counts) do total = total + n end
	for code, e in ipairs(kinds.list) do
		local class = byClass[e.class]
		if not class then
			class = { key = "c" .. e.class, id = e.class, name = e.className, count = 0, subs = {} }
			byClass[e.class], classes[#classes + 1] = class, class
		end
		local n = counts[code] or 0
		class.count = class.count + n
		class.subs[#class.subs + 1] = { key = ("s%d:%d"):format(e.class, e.sub), id = e.sub, name = e.subName, count = n, sub = true }
	end
	sort(classes, byName)
	local rows = { { key = "all", count = total } }
	for _, class in ipairs(classes) do
		local chosenSub = false
		for _, s in ipairs(class.subs) do if s.key == node then chosenSub = true end end
		if class.count > 0 or class.key == node or chosenSub then
			local isOpen = open == class.key
			rows[#rows + 1] = { key = class.key, name = class.name, count = class.count, open = isOpen }
			if isOpen then
				sort(class.subs, byName)
				for _, s in ipairs(class.subs) do
					if s.count > 0 or s.key == node then rows[#rows + 1] = { key = s.key, name = s.name, count = s.count, sub = true } end
				end
			end
		end
	end
	local other = counts[0] or 0
	if other > 0 or node == "other" then rows[#rows + 1] = { key = "other", count = other } end
	return rows
end
