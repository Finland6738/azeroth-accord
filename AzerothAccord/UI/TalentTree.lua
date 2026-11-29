-- TalentTree: a build's three talent trees, drawn read only (M15.7; SPEC-19 §8.5-§8.7; ui-style §9). Lua 5.1.
--
-- Three columns, one per tree, with its name and points: a cell per talent with the client's own icon (a neutral icon
-- where the client has none), the rank "3/5" in every cell, the chosen talents ringed in the accent and the others dim,
-- and a line from a prerequisite to the talent that needs it. The tooltip is the game's own (GameTooltip, the talent's
-- spell) with the rank of the build under it. A click does nothing: Accord never buys, saves or loads a talent
-- (SPEC-19 §8.6, COM-05).
--
--   Tree.New(parent)           the frame; the caller anchors it
--   frame:Set(read, width)     draws `read` (Data/Builds.lua Builds.Read) `width` points wide and returns the height,
--                              or hides itself and returns 0 when the code cannot be drawn (read.fits is not "ok")
--   frame.cells[tree][position]   the cell: .rank, .max, .spell, .chosen, .icon, .neutral, .label
--   Tree.TalentName(talent)    the client's name of the talent, or nil
local ADDON_NAME, ns = ...
ns = ns or {}
local Tree = {}
ns.TalentTree, ns.modules = Tree, ns.modules or {}
ns.modules.TalentTree = Tree

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, floor, max, min = ipairs, math.floor, math.max, math.min
local abs = math.abs

Tree.CELL_MIN, Tree.CELL_MAX = 18, 36
Tree.GAP = 4            -- between two columns of a tree
Tree.ROW_GAP = 10       -- between two rows: the prerequisite lines run there
Tree.TREE_GAP = 12      -- between two trees
Tree.HEAD = 22          -- the name of a tree and its points
Tree.LINE = 2           -- the width of a prerequisite line

local function spellInfo(id)
	return id and ns.Compat and ns.Compat.Spell.Info(id) or nil
end

function Tree.TalentName(talent)
	local info = talent and spellInfo(talent.spell)
	return info and info.name or nil
end

---------------------------------------------------------------------------------------------------------------------
-- The tooltip: the game's own for the talent's spell, else Accord's with the rank alone
---------------------------------------------------------------------------------------------------------------------
local function showTip(cell)
	local rank = L["TALENT_RANK"]:format(cell.rank, cell.max)
	if cell.spell and GameTooltip and GameTooltip.SetSpellByID then
		GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(cell.spell)
		GameTooltip:AddLine(rank)
		GameTooltip:Show()
		cell.gameTip = true
	else
		Widgets.Tooltip.Show(cell, { rank }, "RIGHT")
	end
end

local function hideTip(cell)
	if cell.gameTip then
		cell.gameTip = nil
		if GameTooltip then GameTooltip:Hide() end
	else
		Widgets.Tooltip.Hide()
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The parts, pooled
---------------------------------------------------------------------------------------------------------------------
local function newCell(f)
	local c = CreateFrame("Frame", nil, f)
	c:SetFrameLevel((f:GetFrameLevel() or 1) + 2)
	c:EnableMouse(true)
	c.fill = Theme.Slice(c, "rr_fill_4", "surface-2", "BACKGROUND")
	c.fill:SetAllPoints(c)
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", 2, -2)
	c.icon:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -2, 2)
	c.neutral = c:CreateTexture(nil, "ARTWORK")
	c.neutral:SetTexture(ns.Assets.textures.icons.path)
	c.neutral:SetTexCoord(ns.Assets.IconCoords("account_tree"))
	c.neutral:SetPoint("CENTER", c, "CENTER", 0, 3)
	c.ring = Theme.Slice(c, "rr_ring_4", "border", "BORDER")
	c.ring:SetAllPoints(c)
	c.chosenRing = Theme.Slice(c, "rr_ring2_4", "accent", "OVERLAY")
	c.chosenRing:SetAllPoints(c)
	-- the rank on a strip along the bottom of the icon
	c.strip = c:CreateTexture(nil, "OVERLAY")
	Theme.Fill(c.strip, "bg", 0.85)
	c.strip:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 2, 2)
	c.strip:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -2, 2)
	c.strip:SetHeight(11)
	c.label = Widgets.Text(c, "MonoSmall", "text-3", "CENTER", "OVERLAY")
	c.label:SetPoint("CENTER", c.strip, "CENTER", 0, 0)
	c:SetScript("OnEnter", showTip)
	c:SetScript("OnLeave", hideTip)
	c:SetScript("OnHide", function(self) if self.gameTip or Widgets.Tooltip.Owner() == self then hideTip(self) end end)
	return c
end

local function fillCell(c, talent, rank, size)
	c.rank, c.max, c.spell, c.chosen = rank, talent.max, talent.spell, rank > 0
	c:SetSize(size, size)
	local icon = talent.spell and ns.Compat.Spell.Icon(talent.spell) or nil
	c.icon:SetShown(icon ~= nil)
	c.neutral:SetShown(icon == nil)
	if icon then
		c.icon:SetTexture(icon)
		c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		if c.icon.SetDesaturated then c.icon:SetDesaturated(rank == 0) end
		c.icon:SetAlpha(rank > 0 and 1 or 0.4)
	else
		c.neutral:SetSize(max(10, size - 12), max(10, size - 12))
		Theme.Tint(c.neutral, rank > 0 and "accent-text" or "text-3")
	end
	c.chosenRing:SetShown(rank > 0)
	c.ring:SetShown(rank == 0)
	c.label:SetText(L["TALENT_RANK_SHORT"]:format(rank, talent.max))
	Theme.Text(c.label, rank > 0 and "accent-text" or "text-3")
	c:Show()
end

local function newLine(f, i)
	local t = f.lines[i]
	if not t then
		t = f:CreateTexture(nil, "ARTWORK")
		f.lines[i] = t
	end
	return t
end

---------------------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------------------
-- The size of a cell for trees of `cols` columns in all, `width` points wide.
function Tree.CellSize(width, cols)
	local trees = ns.TalentShape.TREES
	local free = width - Tree.TREE_GAP * (trees - 1) - Tree.GAP * max(0, cols - trees)
	return max(Tree.CELL_MIN, min(Tree.CELL_MAX, floor(free / max(1, cols))))
end

local function draw(f, read, width)
	local shape, build = read.shape, read.build
	local cols, columns = {}, 0
	for t, tree in ipairs(shape.trees) do
		local widest = 1
		for _, talent in ipairs(tree) do widest = max(widest, talent.col) end
		cols[t] = widest
		columns = columns + widest
	end
	local size = Tree.CellSize(width, columns)
	local stepX, stepY = size + Tree.GAP, size + Tree.ROW_GAP
	local total = Tree.TREE_GAP * (#shape.trees - 1)
	for t = 1, #shape.trees do total = total + cols[t] * stepX - Tree.GAP end
	local x = max(0, floor((width - total) / 2))
	local height, lines = 0, 0

	-- a straight piece of a prerequisite line, from the top left corner (px, py) of the frame
	local function piece(px, py, w, h, token)
		lines = lines + 1
		local t = newLine(f, lines)
		Theme.Fill(t, token)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", f, "TOPLEFT", px, -py)
		t:SetSize(max(Tree.LINE, w), max(Tree.LINE, h))
		t:Show()
	end

	for t, tree in ipairs(shape.trees) do
		local treeWidth = cols[t] * stepX - Tree.GAP
		local head = f.heads[t]
		if not head then
			head = Widgets.Text(f, "Small", "text-2", "CENTER")
			head:SetWordWrap(false)
			f.heads[t] = head
		end
		local spec = ns.Specs.Of(shape.cls)[t]
		head:SetText(L["TALENT_TREE_HEAD"]:format(spec and ns.Specs.Name(spec.spec) or "?", build.points[t] or 0))
		head:ClearAllPoints()
		head:SetPoint("TOPLEFT", f, "TOPLEFT", x, 0)
		head:SetWidth(treeWidth)
		head:Show()

		local ranks = build.trees[t] or {}
		f.cells[t] = f.cells[t] or {}
		local function corner(talent)
			return x + (talent.col - 1) * stepX, Tree.HEAD + (talent.row - 1) * stepY
		end
		for pos, talent in ipairs(tree) do
			local c = f.cells[t][pos]
			if not c then
				c = newCell(f)
				f.cells[t][pos] = c
			end
			local px, py = corner(talent)
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", f, "TOPLEFT", px, -py)
			fillCell(c, talent, ranks[pos] or 0, size)
			height = max(height, py + size)

			local from = (talent.req or 0) > 0 and tree[talent.req] or nil
			if from then
				local fx, fy = corner(from)
				local token = (ranks[pos] or 0) > 0 and "accent" or "border-strong"
				local mid = floor(size / 2) - floor(Tree.LINE / 2)
				if from.row == talent.row then
					piece(min(fx, px) + size, fy + mid, abs(px - fx) - size, Tree.LINE, token)
				else
					local top = fy + size
					if from.col ~= talent.col then
						-- across from the side of the prerequisite, then down into the talent
						local start = px > fx and fx + size or px + mid
						local stop = px > fx and px + mid + Tree.LINE or fx
						piece(start, fy + mid, stop - start, Tree.LINE, token)
						top = fy + mid
					end
					piece(px + mid, top, Tree.LINE, py - top, token)
				end
			end
		end
		for pos = #tree + 1, #f.cells[t] do f.cells[t][pos]:Hide() end
		x = x + treeWidth + Tree.TREE_GAP
	end
	for i = lines + 1, #f.lines do f.lines[i]:Hide() end
	f.cellSize, f.lineCount = size, lines
	return height
end

function Tree.New(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(100, 1)
	f.cells, f.heads, f.lines = {}, {}, {}
	function f:Set(read, width)
		if not (read and read.fits == "ok" and read.shape) then
			self.read = nil
			self:Hide()
			return 0
		end
		self.read = read
		self:Show()
		local height = draw(self, read, width)
		self:SetSize(width, height)
		return height
	end
	return f
end

if ns.addon then ns.addon.TalentTree = Tree end
