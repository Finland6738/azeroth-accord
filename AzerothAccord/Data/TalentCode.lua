-- TalentCode: Accord's own build code, read and written (M15.6; SPEC-19 §8.3, SPEC-10 Q72; ADR 0030). Lua 5.1.
--
--   ACB1.<CLASS>.<print>.<tree 1>.<tree 2>.<tree 3>.<check>
--
-- <CLASS> is the class token (WARRIOR...); <print> the 4 hex digits of the shape of the class's trees
-- (Data/TalentShape.lua); each tree lists only the chosen talents, in position order, as one base-36 digit for the position
-- (1-9, then a-z: rows from the top, then columns from the left) and one digit for the rank; a tree without points is "_";
-- <check> is 2 hex digits of Hash.Fast over everything before it, so a character mistyped in copying is seen. Only Accord
-- reads and writes it: there is no compatibility goal with other addons or the talent sites (owner, 2026-11-28). A code
-- Accord wrote and reads back gives the same talents and the same text, byte for byte.
--
--   TalentCode.Encode(classFile, print, trees)     the code; trees = { { [position] = rank, ... } x3 }; nil, why
--   TalentCode.Decode(text)                        { cls, print, trees, points = { a, b, c }, total }, or nil and
--                                                  "format" (not an Accord code), "damaged" (wrong check), "class",
--                                                  "order" (positions not growing), "points" (over MAX_POINTS)
--   TalentCode.Fits(build, shape)                  true, or false and "other" (made for other trees), "position", "rank"
--   TalentCode.Warnings(build, shape)              the game's rules the code does not say: { { tree, position, kind } }
--                                                  kind "row" (fewer points above than the row needs), "req" (its
--                                                  prerequisite is not at its highest rank)
--   TalentCode.Points(build)                       "21/30/0"
--   TalentCode.Level(build)                        the level the points need (0 for no points)
--   TalentCode.CanAdd(trees, shape, t, pos, available), TalentCode.CanRemove(trees, shape, t, pos)
--   TalentCode.Add(trees, shape, t, pos, available, all), TalentCode.Remove(trees, shape, t, pos, all)
--                                                  the editor's clicks under the game's rules (M18.9, SPEC-24 §5.2)
--   TalentCode.Spent(trees)                        the ranks of the three trees
-- No switch of its own: Data/Builds.lua and the view use it. No local data. Never changes a talent (SPEC-19 §8.6).
local ADDON_NAME, ns = ...
ns = ns or {}
local TalentCode = {}
ns.TalentCode, ns.modules = TalentCode, ns.modules or {}
ns.modules.TalentCode = TalentCode

local type, pairs, ipairs, tostring, tonumber, floor = type, pairs, ipairs, tostring, tonumber, math.floor
local format, sort, concat = string.format, table.sort, table.concat

TalentCode.PREFIX = "ACB1"
TalentCode.MAX_POINTS = 51      -- the points of level 60
TalentCode.MAX_BYTES = 160      -- of a code (SPEC-19 §8.1)
TalentCode.POSITIONS = 35       -- 1-9 and a-z
TalentCode.TREES = 3
TalentCode.ROW_POINTS = 5       -- points in the rows above that open the next row of the same tree
TalentCode.FIRST_LEVEL = 9      -- the level before the first point: points + 9

local DIGITS = "123456789abcdefghijklmnopqrstuvwxyz"
local VALUE = {}
for i = 1, #DIGITS do VALUE[DIGITS:sub(i, i)] = i end

local function digit(n) return DIGITS:sub(n, n) end

local function knownClass(classFile)
	return type(classFile) == "string" and ns.Specs ~= nil and ns.Specs.Known(classFile)
end

-- The check of a code's body: 2 hex digits.
function TalentCode.Check(body) return format("%02x", ns.Hash.Fast(body) % 256) end

-- One tree as text: the chosen positions in order; "_" for none. Nil when a position or a rank cannot be written.
local function treeText(ranks)
	if type(ranks) ~= "table" then return nil end
	local positions = {}
	for pos, rank in pairs(ranks) do
		if type(pos) ~= "number" or pos ~= floor(pos) or pos < 1 or pos > TalentCode.POSITIONS then return nil end
		if type(rank) ~= "number" or rank ~= floor(rank) or rank < 0 or rank > 9 then return nil end
		if rank > 0 then positions[#positions + 1] = pos end
	end
	if #positions == 0 then return "_", 0 end
	sort(positions)
	local parts, points = {}, 0
	for i, pos in ipairs(positions) do
		parts[i] = digit(pos) .. tostring(ranks[pos])
		points = points + ranks[pos]
	end
	return concat(parts), points
end

-- The code of a build. `print` is the shape's print (4 hex digits), `trees` the ranks by position of the three trees.
function TalentCode.Encode(classFile, print, trees)
	if not knownClass(classFile) then return nil, "class" end
	if type(print) ~= "string" or not print:find("^%x%x%x%x$") or print:find("%u") then return nil, "print" end
	if type(trees) ~= "table" then return nil, "trees" end
	local parts, total = { TalentCode.PREFIX, classFile, print }, 0
	for t = 1, TalentCode.TREES do
		local text, points = treeText(trees[t] or {})
		if not text then return nil, "trees" end
		parts[#parts + 1] = text
		total = total + points
	end
	if total > TalentCode.MAX_POINTS then return nil, "points" end
	local body = concat(parts, ".")
	local code = body .. "." .. TalentCode.Check(body)
	if #code > TalentCode.MAX_BYTES then return nil, "size" end
	return code
end

-- One tree read from its text: { [position] = rank }, its points; nil and why.
local function readTree(text)
	local ranks, points = {}, 0
	if text == "_" then return ranks, 0 end
	if #text % 2 ~= 0 or #text == 0 then return nil, "format" end
	local last = 0
	for i = 1, #text, 2 do
		local pos, rank = VALUE[text:sub(i, i)], tonumber(text:sub(i + 1, i + 1))
		if not pos or not rank or rank < 1 then return nil, "format" end
		if pos <= last then return nil, "order" end
		last = pos
		ranks[pos] = rank
		points = points + rank
	end
	return ranks, points
end

-- A code read back. Spaces around it are allowed; anything else that is not exactly what Encode writes is refused.
function TalentCode.Decode(text)
	if type(text) ~= "string" then return nil, "format" end
	text = text:match("^%s*(.-)%s*$")
	if #text > TalentCode.MAX_BYTES or text:sub(1, #TalentCode.PREFIX + 1) ~= TalentCode.PREFIX .. "." then
		return nil, "format"
	end
	local body, check = text:match("^(.+)%.(%x%x)$")
	if not body or check:find("%u") then return nil, "format" end
	local cls, print, a, b, c = body:match("^ACB1%.(%u+)%.(%x%x%x%x)%.([%w_]+)%.([%w_]+)%.([%w_]+)$")
	if not cls or print:find("%u") then return nil, "format" end
	if TalentCode.Check(body) ~= check then return nil, "damaged" end
	if not knownClass(cls) then return nil, "class" end
	local build = { cls = cls, print = print, trees = {}, points = {}, total = 0, code = text }
	for t, part in ipairs({ a, b, c }) do
		local ranks, points = readTree(part)
		if not ranks then return nil, points end
		build.trees[t], build.points[t] = ranks, points
		build.total = build.total + points
	end
	if build.total > TalentCode.MAX_POINTS then return nil, "points" end
	return build
end

-- true when the build is made for these trees and stays inside them; false and "other" for a code of other trees (R28: shown
-- without the tree, never refused), "position" or "rank" for a code that does not fit the trees it claims.
function TalentCode.Fits(build, shape)
	if type(build) ~= "table" or type(shape) ~= "table" then return false, "other" end
	if build.cls ~= shape.cls or build.print ~= shape.print then return false, "other" end
	for t = 1, TalentCode.TREES do
		local tree = shape.trees[t] or {}
		for pos, rank in pairs(build.trees[t] or {}) do
			local talent = tree[pos]
			if not talent then return false, "position" end
			if rank > talent.max then return false, "rank" end
		end
	end
	return true
end

-- The game's rules the code does not say (SPEC-19 §8.3): each row needs ROW_POINTS points per row above it in the same
-- tree, and a talent with a prerequisite needs that one at its highest rank. Shown as warnings in the editor.
function TalentCode.Warnings(build, shape)
	local out = {}
	if not TalentCode.Fits(build, shape) then return out end
	for t = 1, TalentCode.TREES do
		local tree, ranks = shape.trees[t] or {}, build.trees[t] or {}
		local byRow, positions = {}, {}
		for pos, rank in pairs(ranks) do
			local row = tree[pos].row
			byRow[row] = (byRow[row] or 0) + rank
			positions[#positions + 1] = pos
		end
		sort(positions)
		for _, pos in ipairs(positions) do
			local talent = tree[pos]
			local above = 0
			for row, n in pairs(byRow) do if row < talent.row then above = above + n end end
			if above < (talent.row - 1) * TalentCode.ROW_POINTS then
				out[#out + 1] = { tree = t, position = pos, kind = "row" }
			end
			local req = talent.req or 0
			if req > 0 and (ranks[req] or 0) < (tree[req] and tree[req].max or 0) then
				out[#out + 1] = { tree = t, position = pos, kind = "req" }
			end
		end
	end
	return out
end

-- The editor's clicks (M18.9, SPEC-24 §5.2): the game's rules applied while ranks are added or removed. `trees` are the
-- ranks by position of the three trees (changed in place by Add and Remove), `shape` the client's trees.
local function spentIn(ranks, tree, belowRow)
	local n = 0
	for pos, rank in pairs(ranks) do
		local talent = tree[pos]
		if talent and (belowRow == nil or talent.row < belowRow) then n = n + rank end
	end
	return n
end

local function spentAll(trees)
	local n = 0
	for t = 1, TalentCode.TREES do
		for _, rank in pairs(trees[t] or {}) do n = n + rank end
	end
	return n
end
TalentCode.Spent = spentAll

-- true when one more rank may go on talent `pos` of tree `t`; false and why: "max" (at its highest rank), "points" (no
-- point left of `available`), "row" (fewer points in the rows above than its row needs), "req" (its prerequisite is
-- not at its highest rank), "position".
function TalentCode.CanAdd(trees, shape, t, pos, available)
	local tree = shape and shape.trees[t]
	local talent = tree and tree[pos]
	if not talent then return false, "position" end
	local ranks = trees[t] or {}
	if (ranks[pos] or 0) >= talent.max then return false, "max" end
	if spentAll(trees) >= (available or TalentCode.MAX_POINTS) then return false, "points" end
	if spentIn(ranks, tree, talent.row) < (talent.row - 1) * TalentCode.ROW_POINTS then return false, "row" end
	local req = talent.req or 0
	if req > 0 and (ranks[req] or 0) < (tree[req] and tree[req].max or 0) then return false, "req" end
	return true
end

-- true when one rank may come off talent `pos` of tree `t`; false and why: "zero" (no rank), "needed" (a chosen talent
-- needs it as its prerequisite), "row" (a chosen talent further down would lose the points its row needs).
function TalentCode.CanRemove(trees, shape, t, pos)
	local tree = shape and shape.trees[t]
	local talent = tree and tree[pos]
	if not talent then return false, "position" end
	local ranks = trees[t] or {}
	if (ranks[pos] or 0) <= 0 then return false, "zero" end
	for other, rank in pairs(ranks) do
		local o = tree[other]
		if rank > 0 and o and o.req == pos then return false, "needed" end
	end
	for other, rank in pairs(ranks) do
		local o = tree[other]
		if rank > 0 and o and o.row > talent.row
			and spentIn(ranks, tree, o.row) - 1 < (o.row - 1) * TalentCode.ROW_POINTS then
			return false, "row"
		end
	end
	return true
end

-- One click: adds (or removes) a rank, or with `all` as many as the rules allow. Returns the ranks changed (0: none) and,
-- when none changed, why.
function TalentCode.Add(trees, shape, t, pos, available, all)
	local n, why = 0, nil
	repeat
		local ok, bad = TalentCode.CanAdd(trees, shape, t, pos, available)
		if not ok then why = bad break end
		trees[t] = trees[t] or {}
		trees[t][pos] = (trees[t][pos] or 0) + 1
		n = n + 1
	until not all
	return n, n == 0 and why or nil
end

function TalentCode.Remove(trees, shape, t, pos, all)
	local n, why = 0, nil
	repeat
		local ok, bad = TalentCode.CanRemove(trees, shape, t, pos)
		if not ok then why = bad break end
		trees[t][pos] = trees[t][pos] - 1
		if trees[t][pos] == 0 then trees[t][pos] = nil end
		n = n + 1
	until not all
	return n, n == 0 and why or nil
end

function TalentCode.Points(build)
	local p = type(build) == "table" and build.points or {}
	return format("%d/%d/%d", p[1] or 0, p[2] or 0, p[3] or 0)
end

function TalentCode.Level(build)
	local total = type(build) == "table" and build.total or 0
	if total <= 0 then return 0 end
	return total + TalentCode.FIRST_LEVEL
end

if ns.addon then ns.addon.TalentCode = TalentCode end
