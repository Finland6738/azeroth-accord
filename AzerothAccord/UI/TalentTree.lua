-- TalentTree: a build's three talent trees, drawn read only (M15.7; SPEC-19 §8.5-§8.7; ui-style §9). Lua 5.1.
--
-- Three columns, one per tree, with its name and points: a cell per talent with the client's own icon (a neutral icon
-- where the client has none), the rank "3/5" in every cell, the chosen talents ringed in the accent and the others dim,
-- and a line from a prerequisite to the talent that needs it. The tooltip is the game's own (Widgets.Tooltip.Spell, the talent's
-- spell) with the rank of the build under it. A click does nothing: Accord never buys, saves or loads a talent
-- (SPEC-19 §8.6, COM-05).
--
-- The game style (M18.8, SPEC-24 §5.1; Tree.New(parent, { game = true })): each tree on its own panel with the client's
-- background art of the spec (dimmed so the cells read; the theme's surface and the spec's name when the client gives
-- none), its name and points above; square cells of 40 points 10 apart (down to 28 in a narrow card) with the client's
-- icon and the rank "n/m" at the bottom right: the build's talents ringed and ranked in accent, at the highest rank in
-- ok, the others greyed; prerequisite arrows (a line and a head), lit when the build has both talents. Above each panel,
-- as in the game's window (owner, 2026-12-02): the spec's icon with the tree's points in a badge, and the name; three
-- panels share the whole width, a third each, with the cells centred in them. The art is read
-- at run time (Data/TalentShape.lua TalentShape.Art), never shipped. `frame.trees` holds the drawn number of trees:
-- one at a time (opts.only = 1..3) when three do not fit.
--
--   Tree.New(parent, opts)     the frame; the caller anchors it. opts.game: the game style; opts.onCell(tree, position,
--                              "add" | "remove", shift): the editor of M18.9 (SPEC-24 §5.2), cells take clicks
--   frame:Set(read, width, fit)   draws `read` (Data/Builds.lua Builds.Read) `width` points wide (game style: cells
--                              small enough that the trees fit `fit` points high when it is given) and returns the height,
--                              or hides itself and returns 0 when the code cannot be drawn (read.fits is not "ok")
--   frame.cells[tree][position]   the cell: .rank, .max, .spell, .chosen, .icon, .neutral, .label
--   frame:SetOnly(t)           game style: draw only tree t (nil: all three)
--   frame.panels[tree]         game style: .art (the four pieces or the atlas), .watermark, .head
--   Tree.GameWidth(cols)       game style: the width three trees of `cols` columns need at the largest cells
--   Tree.GameColumns(shape, only)   game style: the columns of each drawn panel, the same for all (the widest tree,
--                              #392: panels of one width)
--   Tree.GameCell(cols, width, rows, height)   the largest cell that fits the width (and the height when given)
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
-- The game style (SPEC-24 §5.1)
Tree.GAME_CELL_MAX, Tree.GAME_CELL_MIN = 40, 28
Tree.GAME_GAP = 10      -- between two cells, both ways: the arrows run there
Tree.GAME_PAD = 12      -- inside a tree's panel
Tree.GAME_TREE_GAP = 12 -- between two panels
Tree.GAME_HEAD = 36     -- above a panel: the spec's icon with the points on it, and the name (owner, 2026-12-02)
Tree.GAME_ICON = 28     -- the spec's icon above a panel
Tree.GAME_HEAD_SIZE = 10   -- an arrow's head
Tree.ART_ALPHA = 0.35   -- the client's background, dimmed so the cells read
-- The pieces of the classic talent window's background file (the name the client gives + the suffix), with their share
-- of the width and height [verify]: the client may give an atlas instead (C_Texture.GetAtlasInfo).
Tree.ART_PIECES = { { "-TopLeft", 0, 0, 0.8, 2 / 3 }, { "-TopRight", 0.8, 0, 0.2, 2 / 3 },
	{ "-BottomLeft", 0, 2 / 3, 0.8, 1 / 3 }, { "-BottomRight", 0.8, 2 / 3, 0.2, 1 / 3 } }
Tree.ART_FOLDER = "Interface\\TalentFrame\\"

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
	local extra = { rank }
	if cell.owner and cell.owner.onCell then extra[2] = L["BK_EDIT_TIP"] end
	if cell.spell and Widgets.Tooltip.Spell(cell, cell.spell, "ANCHOR_RIGHT", extra) then
		cell.gameTip = true
	else
		local lines = { rank }
		if cell.owner and cell.owner.onCell then lines[2] = L["BK_EDIT_TIP"] end
		Widgets.Tooltip.Show(cell, lines, "RIGHT")
	end
end

local function hideTip(cell)
	if cell.gameTip then
		cell.gameTip = nil
		Widgets.Tooltip.HideItem()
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
	c.owner = f
	-- the editor (M18.9): a click adds a rank, a right click removes one, with Shift all of them; a state layer shows
	-- which cell the click goes to. Read only, a cell has no click at all.
	if f.onCell then
		c.state = Widgets.StateLayer(c, "text-1", { shape = 4, layer = "OVERLAY", anchor = c })
		Widgets.TrackState(c, c.state)
		c:SetScript("OnMouseUp", function(self, button)
			if self.tree and self.pos then
				f.onCell(self.tree, self.pos, button == "RightButton" and "remove" or "add", ns.Compat.ShiftDown())
			end
		end)
	end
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

---------------------------------------------------------------------------------------------------------------------
-- The game style (M18.8)
---------------------------------------------------------------------------------------------------------------------
local function atlasExists(name)
	local api = C_Texture and C_Texture.GetAtlasInfo
	if type(api) ~= "function" or type(name) ~= "string" then return false end
	local ok, info = pcall(api, name)
	return ok and type(info) == "table"
end

-- The width of `trees` panels of `cols` columns each (a list) at cells of `size`.
local function gameWidth(cols, size)
	local w = Tree.GAME_TREE_GAP * (#cols - 1)
	for _, c in ipairs(cols) do w = w + 2 * Tree.GAME_PAD + c * size + (c - 1) * Tree.GAME_GAP end
	return w
end

function Tree.GameWidth(cols) return gameWidth(cols, Tree.GAME_CELL_MAX) end

-- The height of the trees of `rows` rows at cells of `size`, with the names above.
local function gameHeight(rows, size)
	return Tree.GAME_HEAD + 2 * Tree.GAME_PAD + rows * size + (rows - 1) * Tree.GAME_GAP
end
Tree.GameHeight = gameHeight

-- The largest cell from GAME_CELL_MAX down to GAME_CELL_MIN at which the panels fit `width`, or nil. With `rows` and
-- `height`, the largest that also fits the height (#392: the editor's trees were cut by its footer); when none fits
-- both, the width alone decides (the page scrolls).
function Tree.GameCell(cols, width, rows, height)
	local wide
	for size = Tree.GAME_CELL_MAX, Tree.GAME_CELL_MIN, -1 do
		if gameWidth(cols, size) <= width then
			wide = wide or size
			if not (rows and height) or gameHeight(rows, size) <= height then return size end
		end
	end
	return wide
end

-- The columns of each panel drawn: the widest tree's, for all (#392: panels of one width, the names not cut).
function Tree.GameColumns(shape, only)
	local widest = 1
	local count = 0
	for t = 1, #shape.trees do
		if not only or only == t then
			count = count + 1
			for _, talent in ipairs(shape.trees[t]) do widest = max(widest, talent.col) end
		end
	end
	local cols = {}
	for i = 1, count do cols[i] = widest end
	return cols
end

-- The panel of a tree: its surface, the client's art, the watermark, the name above.
local function newPanel(f)
	local p = CreateFrame("Frame", nil, f)
	p:SetFrameLevel((f:GetFrameLevel() or 1) + 1)
	p.parts = Theme.Panel(p, { radius = "medium", fill = "surface-2", border = "border" })
	p.pieces = {}
	for i = 1, #Tree.ART_PIECES do
		local t = p:CreateTexture(nil, "BORDER")
		t:Hide()
		p.pieces[i] = t
	end
	p.watermark = Widgets.Text(p, "Display", "text-3", "CENTER", "BORDER")
	p.watermark:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.watermark:SetAlpha(0.35)
	-- above the panel, as the game's talent window: the spec's icon, its points in a badge on the icon's corner, the name
	p.icon = f:CreateTexture(nil, "ARTWORK")
	p.icon:SetSize(Tree.GAME_ICON, Tree.GAME_ICON)
	p.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	p.badge = CreateFrame("Frame", nil, f)
	p.badge:SetFrameLevel((f:GetFrameLevel() or 1) + 3)
	p.badge:SetSize(20, 14)
	p.badge:SetPoint("CENTER", p.icon, "BOTTOMRIGHT", -2, 2)
	p.badge.parts = Theme.Panel(p.badge, { radius = "small", fill = "surface-1", border = "border-strong" })
	p.badge.text = Widgets.Text(p.badge, "MonoSmall", "text-1", "CENTER")
	p.badge.text:SetPoint("CENTER", p.badge, "CENTER", 0, 0)
	p.head = Widgets.Text(f, "H2", "text-1", "LEFT")
	p.head:SetWordWrap(false)
	p.head:SetPoint("LEFT", p.icon, "RIGHT", 8, 0)
	return p
end

-- Places the spec's icon and name of panel `p` (`w` wide) centred above it; `points` on the icon's badge (an icon of
-- the client, Builds' SpecIcon; without one the name alone, with the points after it).
local function paintHead(p, cls, t, spec, name, points, w)
	local BS = ns.BuildsShell
	local icon = BS and BS.SpecIcon and BS.SpecIcon(cls, t, spec and spec.spec) or nil
	p.icon:SetShown(icon ~= nil)
	p.badge:SetShown(icon ~= nil)
	p.icon:ClearAllPoints()
	if icon then
		p.icon:SetTexture(icon)
		p.badge.text:SetText(tostring(points))
		Theme.Text(p.badge.text, points > 0 and "accent-text" or "text-2")
		p.head:SetText(name)
	else
		p.head:SetText(L["TALENT_TREE_HEAD"]:format(name, points))
	end
	local room = w - (icon and (Tree.GAME_ICON + 8) or 0) - 8
	local textW = min(room, (p.head:GetStringWidth() or 0) + 2)
	p.head:SetWidth(max(1, textW))
	local block = (icon and (Tree.GAME_ICON + 8) or 0) + textW
	local left = floor((w - block) / 2)
	if icon then
		p.icon:SetPoint("BOTTOMLEFT", p, "TOPLEFT", left, 4)
	else
		p.head:ClearAllPoints()
		p.head:SetPoint("BOTTOMLEFT", p, "TOPLEFT", left, 8)
	end
	if icon then
		p.head:ClearAllPoints()
		p.head:SetPoint("LEFT", p.icon, "RIGHT", 8, 0)
	end
	p.head:Show()
end

-- Paints the client's art of tree `t` of `cls` on panel `p` (w x h). Returns "atlas", "file" or nil (the watermark).
local function paintArt(p, cls, t, w, h, specName)
	for _, piece in ipairs(p.pieces) do piece:Hide() end
	p.watermark:Hide()
	local art = ns.TalentShape and ns.TalentShape.Art and ns.TalentShape.Art(cls, t) or nil
	local inset = 1
	local atlas = art and (art.file and atlasExists(art.file) and art.file
		or art.kit and (atlasExists(art.kit) and art.kit or atlasExists("talents-background-" .. art.kit)
			and ("talents-background-" .. art.kit))) or nil
	if atlas and p.pieces[1].SetAtlas then
		local piece = p.pieces[1]
		piece:ClearAllPoints()
		piece:SetPoint("TOPLEFT", p, "TOPLEFT", inset, -inset)
		piece:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -inset, inset)
		piece:SetAtlas(atlas)
		piece:SetAlpha(Tree.ART_ALPHA)
		piece:Show()
		p.artKind, p.artName = "atlas", atlas
		return "atlas"
	end
	if art and art.file then
		local iw, ih = w - 2 * inset, h - 2 * inset
		for i, def in ipairs(Tree.ART_PIECES) do
			local piece = p.pieces[i]
			piece:ClearAllPoints()
			piece:SetPoint("TOPLEFT", p, "TOPLEFT", inset + floor(def[2] * iw), -(inset + floor(def[3] * ih)))
			piece:SetSize(max(1, floor(def[4] * iw + 0.5)), max(1, floor(def[5] * ih + 0.5)))
			piece:SetTexture(Tree.ART_FOLDER .. art.file .. def[1])
			piece:SetTexCoord(0, 1, 0, 1)
			piece:SetAlpha(Tree.ART_ALPHA)
			piece:Show()
		end
		p.artKind, p.artName = "file", art.file
		return "file"
	end
	p.watermark:SetText(specName or "")
	p.watermark:Show()
	p.artKind, p.artName = nil, nil
	return nil
end

-- The colour of a cell's ring and rank: at the highest rank ok, chosen accent, else the dim ones.
local function gameTokens(rank, maxRank)
	if rank >= maxRank and rank > 0 then return "ok", "ok" end
	if rank > 0 then return "accent", "accent-text" end
	return "border", "text-3"
end

local function fillGameCell(c, talent, rank, size)
	fillCell(c, talent, rank, size)
	local ring, text = gameTokens(rank, talent.max)
	Theme.Tint(c.chosenRing, ring)
	c.chosenRing:SetShown(rank > 0)
	c.ring:SetShown(rank == 0)
	-- the rank at the bottom right, as the game's window has it
	c.strip:ClearAllPoints()
	c.strip:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 1, -1)
	c.strip:SetSize(max(18, floor(size * 0.6)), 12)
	c.label:ClearAllPoints()
	c.label:SetPoint("CENTER", c.strip, "CENTER", 0, 0)
	Theme.Text(c.label, text)
	c.maxed = rank >= talent.max
end

local function newHead(f, i)
	local h = f.headsArrow[i]
	if not h then
		h = Widgets.Icon(f, "arrow_down", Tree.GAME_HEAD_SIZE, "border-strong", "ARTWORK")
		f.headsArrow[i] = h
	end
	return h
end

local function drawGame(f, read, width, fit)
	local shape, build = read.shape, read.build
	local only = f.only
	local list = {}
	for t = 1, #shape.trees do
		if not only or only == t then list[#list + 1] = t end
	end
	local cols = Tree.GameColumns(shape, only)
	local rows = 1
	for _, t in ipairs(list) do
		for _, talent in ipairs(shape.trees[t]) do rows = max(rows, talent.row) end
	end
	local size = Tree.GameCell(cols, width, rows, fit) or Tree.GAME_CELL_MIN
	local step = size + Tree.GAME_GAP
	local total = gameWidth(cols, size)
	local x = max(0, floor((width - total) / 2))
	local height, lines, heads = 0, 0, 0
	local specs = ns.Specs.Of(shape.cls)
	local panelH = 2 * Tree.GAME_PAD + rows * size + (rows - 1) * Tree.GAME_GAP

	local function piece(px, py, w, h, token)
		lines = lines + 1
		local tex = newLine(f, lines)
		Theme.Fill(tex, token)
		tex:ClearAllPoints()
		tex:SetPoint("TOPLEFT", f, "TOPLEFT", px, -py)
		tex:SetSize(max(Tree.LINE, w), max(Tree.LINE, h))
		tex:Show()
	end
	local function head(px, py, name, token)
		heads = heads + 1
		local h = newHead(f, heads)
		ns.Assets.SetIcon(h, name)
		Theme.Tint(h, token)
		h:ClearAllPoints()
		h:SetPoint("CENTER", f, "TOPLEFT", px, -py)
		h:Show()
	end

	-- three trees share the whole width, a third each, as in the game's talent window; the cells stay centred in theirs
	local share = #list > 1 and floor((width - Tree.GAME_TREE_GAP * (#list - 1)) / #list) or nil
	if share then x = 0 end
	for i, t in ipairs(list) do
		local tree = shape.trees[t]
		local cellsW = 2 * Tree.GAME_PAD + cols[i] * size + (cols[i] - 1) * Tree.GAME_GAP
		local panelW = share and max(share, cellsW) or cellsW
		local inner = floor((panelW - cellsW) / 2)
		local p = f.panels[t]
		if not p then
			p = newPanel(f)
			f.panels[t] = p
		end
		p:ClearAllPoints()
		p:SetPoint("TOPLEFT", f, "TOPLEFT", x, -Tree.GAME_HEAD)
		p:SetSize(panelW, panelH)
		p:Show()
		local spec = specs[t]
		local name = spec and ns.Specs.Name(spec.spec) or "?"
		paintArt(p, shape.cls, t, panelW, panelH, name)
		paintHead(p, shape.cls, t, spec, name, build.points[t] or 0, panelW)

		local ranks = build.trees[t] or {}
		f.cells[t] = f.cells[t] or {}
		local function corner(talent)
			return x + inner + Tree.GAME_PAD + (talent.col - 1) * step, Tree.GAME_HEAD + Tree.GAME_PAD + (talent.row - 1) * step
		end
		for pos, talent in ipairs(tree) do
			local c = f.cells[t][pos]
			if not c then
				c = newCell(f)
				f.cells[t][pos] = c
			end
			c:SetFrameLevel((f:GetFrameLevel() or 1) + 4)
			c.tree, c.pos = t, pos
			local px, py = corner(talent)
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", f, "TOPLEFT", px, -py)
			local rank = ranks[pos] or 0
			fillGameCell(c, talent, rank, size)
			local from = (talent.req or 0) > 0 and tree[talent.req] or nil
			if from then
				local fx, fy = corner(from)
				local lit = rank > 0 and (ranks[talent.req] or 0) > 0
				local token = lit and "accent" or "border-strong"
				local mid = floor(size / 2) - floor(Tree.LINE / 2)
				if from.row == talent.row then
					local left = min(fx, px) + size
					piece(left, fy + mid, abs(px - fx) - size - 4, Tree.LINE, token)
					head(px > fx and px - 4 or fx + size + 4, fy + mid + 1, px > fx and "chevron" or "arrow_left", token)
				else
					local top = fy + size
					if from.col ~= talent.col then
						local start = px > fx and fx + size or px + mid
						local stop = px > fx and px + mid + Tree.LINE or fx
						piece(start, fy + mid, stop - start, Tree.LINE, token)
						top = fy + mid
					end
					piece(px + mid, top, Tree.LINE, py - top - 4, token)
					head(px + mid + 1, py - 4, "arrow_down", token)
				end
			end
		end
		for pos = #tree + 1, #f.cells[t] do f.cells[t][pos]:Hide() end
		height = max(height, Tree.GAME_HEAD + panelH)
		x = x + panelW + Tree.GAME_TREE_GAP
	end
	-- the trees not drawn (one at a time)
	for t = 1, #shape.trees do
		local drawn = false
		for _, u in ipairs(list) do drawn = drawn or u == t end
		if not drawn then
			if f.panels[t] then
				f.panels[t]:Hide()
				f.panels[t].head:Hide()
				f.panels[t].icon:Hide()
				f.panels[t].badge:Hide()
			end
			for _, c in ipairs(f.cells[t] or {}) do c:Hide() end
		end
	end
	for i = lines + 1, #f.lines do f.lines[i]:Hide() end
	for i = heads + 1, #f.headsArrow do f.headsArrow[i]:Hide() end
	f.cellSize, f.lineCount, f.headCount, f.trees = size, lines, heads, #list
	return height
end

function Tree.New(parent, opts)
	opts = opts or {}
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(100, 1)
	f.cells, f.heads, f.lines = {}, {}, {}
	f.game, f.panels, f.headsArrow = opts.game == true, {}, {}
	f.onCell = opts.onCell   -- the editor: onCell(tree, position, "add" | "remove", all)
	function f:SetOnly(t) self.only = t end
	function f:Set(read, width, fit)
		if not (read and read.fits == "ok" and read.shape) then
			self.read = nil
			self:Hide()
			return 0
		end
		self.read = read
		self:Show()
		local height = (self.game and drawGame or draw)(self, read, width, fit)
		self:SetSize(width, height)
		return height
	end
	return f
end

if ns.addon then ns.addon.TalentTree = Tree end
