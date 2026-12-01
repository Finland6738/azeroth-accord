-- The group map in the Reputation view (SPEC-07 SOC-11, SOC-12; SPEC-10 Q3). Lua 5.1.
-- A "Groups" mode, only for those who may see the others' index (officers and the Guild Master until Q3 is answered):
--   * a summary: how mixed the guild is (modularity and its reading: everyone plays with everyone / some groups /
--     cliques), the active accounts and the communities;
--   * a graph like Obsidian's graph view (owner, 2026-11-30; ui-style §9.14): a dot per player in the colour of its
--     community, bigger with more partners, a thin neutral line per pair that played an hour or more together, laid out
--     by Data/GroupMap.lua's forces once per social result. The wheel zooms towards the pointer, a drag moves the view,
--     − / + / Fit do the same with buttons; the names fade in close up and out far away. The pointer on a dot lights it
--     and its lines in violet, keeps its partners and dims the rest, and a tooltip in a corner gives its community and
--     its first partners with the hours; a click opens the member card;
--   * the table of the communities (ui-style §9.9), the accessible form of the same data: their players (by time
--     together), minutes inside and minutes with the rest of the guild.
-- Cost: the layout runs only when the data change (in steps of at most STEP_MS per frame while it runs); a zoom places
-- the dots once, a drag moves one frame, a hover recolours once. Nothing is recomputed in an OnUpdate.
-- View.Lines(map) is a plain function (tested offline); the frames only draw it.
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.GroupMapView, ns.modules = View, ns.modules or {}
ns.modules.GroupMapView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, floor, max, min = type, ipairs, pairs, tostring, math.floor, math.max, math.min

View.ROW_HEIGHT = 20
View.NAMES = 6               -- names written per community before "and N more"
View.CANVAS_HEIGHT = 320
View.HIT = 12                -- the smallest pointer target of a dot, in points
View.ZOOM_MIN, View.ZOOM_MAX, View.ZOOM_STEP = 0.5, 8, 1.15   -- times the fitted scale; one wheel notch
View.FADE_FROM, View.FADE_SPAN = 1.3, 0.7                     -- the names fade in from 1.3 times the fitted scale
View.DIM, View.DIM_LINE = 0.15, 0.27                          -- what the hover leaves of the rest
View.PARTNERS = 5            -- partners in the tooltip
View.STEP_MS = 8             -- the layout's time per frame while it runs
View.PAD = 24
-- The colours of the communities: the graph's tokens (Theme.GRAPH, Obsidian's group colours), so the map follows the theme.
View.PALETTE = ns.Theme and ns.Theme.GRAPH or { "accent" }

local function hours(minutes) return L["SOC_HOURS"]:format(floor((minutes or 0) / 6 + 0.5) / 10) end
local function nameOf(key)
	if ns.SocialUI then return ns.SocialUI.NameOf(key) end
	return key
end

-- The token of community i.
local function tokenOf(i) return View.PALETTE[((i or 1) - 1) % #View.PALETTE + 1] end
View.TokenOf = tokenOf

-- The summary lines of a map, then one row of the table per community: { { text, heading, muted, table, cells } }.
function View.Lines(map)
	local out = {}
	if not map then
		out[1] = { text = L["MAP_NONE"], muted = true }
		return out
	end
	out[#out + 1] = { text = L["MAP_MIXING_" .. map.mixing:upper()]:format(map.modularity), heading = true }
	out[#out + 1] = { text = L["MAP_SUMMARY"]:format(map.accounts, #map.communities, hours(map.minutes)), muted = true }
	for i, c in ipairs(map.communities) do
		local names = {}
		for j, key in ipairs(c.members) do
			if j > View.NAMES then break end
			names[#names + 1] = (nameOf(key))
		end
		local more = #c.members - #names
		local who = table.concat(names, ", ") .. (more > 0 and L["MAP_MORE"]:format(more) or "")
		out[#out + 1] = { table = "groups", text = L["MAP_GROUP"]:format(i, #c.members, who), community = i,
			cells = { n = tostring(i), size = tostring(#c.members), who = who, inside = hours(c.inside),
				outside = hours(c.outside) },
			keys = { inside = c.inside, outside = c.outside } }
	end
	return out
end

-- The tooltip of node i of graph g: its name, its community, partners and hours, then its first partners.
function View.NodeTooltip(g, i)
	local node = g.nodes[i]
	local out = { (nameOf(node.key)), L["MAP_NODE"]:format(node.community, node.degree, hours(node.minutes)) }
	for k, p in ipairs(ns.GroupMap.Partners(g, i)) do
		if k > View.PARTNERS then break end
		local other = g.nodes[p.node]
		if other.community ~= node.community then
			out[#out + 1] = L["MAP_PARTNER_OTHER"]:format((nameOf(other.key)), other.community, hours(p.minutes))
		else
			out[#out + 1] = L["MAP_PARTNER"]:format((nameOf(other.key)), hours(p.minutes))
		end
	end
	return out
end

-- How visible the names are at `zoom` times the fitted scale: 0 far away, 1 close up.
function View.Fade(zoom)
	return max(0, min(1, (zoom - View.FADE_FROM) / View.FADE_SPAN))
end

---------------------------------------------------------------------------------------------------------------------
-- Frames: the graph canvas, reusable (M19.9: the graph of Played with, SPEC-23 §2.6, is another instance)
---------------------------------------------------------------------------------------------------------------------
-- A Graph draws one drawing ({ graph, layout } of Data/GroupMap.lua) on a canvas. The group map is the instance `View`
-- itself; View.NewGraph(parent, opts) makes another. opts (all optional): nameOf(key) -> name, tooltip(g, i) -> lines,
-- onClick(node), token(node, i) -> the dot's colour token, thickness(edge) -> the line's width (1 by default),
-- empty = the text without a drawing, height = the canvas height.
local Graph = {}
Graph.__index = Graph
View.Graph = Graph

local mode = {}

local function cursorOnCanvas(canvas)
	local cx, cy = GetCursorPosition()
	local s = canvas:GetEffectiveScale() or 1
	local mx, my = canvas:GetCenter()
	if not (cx and mx) then return 0, 0 end
	return cx / s - mx, cy / s - my
end

function Graph:Name(key)
	local fn = self.opts and self.opts.nameOf
	if fn then return fn(key) end
	return nameOf(key)
end

-- The canvas on `parent` (its top, full width): world, controls, the runner. Sets self.frame = { canvas } unless the
-- instance already has its frame (the group map's mode frame).
function Graph:BuildCanvas(parent)
	local graph = self
	self.frame = self.frame or {}
	local canvas = CreateFrame("Frame", nil, parent)
	self.frame.canvas = canvas
	canvas.owner = self
	canvas:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	canvas:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
	canvas:SetHeight(self.opts and self.opts.height or View.CANVAS_HEIGHT)
	canvas.parts = Theme.Panel(canvas, { radius = "medium", fill = "graph-bg", border = false })
	canvas:SetClipsChildren(true)
	canvas:EnableMouse(true)
	canvas:EnableMouseWheel(true)
	canvas.world = CreateFrame("Frame", nil, canvas)
	canvas.world:SetSize(1, 1)
	canvas.world:SetPoint("CENTER", canvas, "CENTER", 0, 0)
	canvas.nodes, canvas.lines = {}, {}
	canvas:SetScript("OnMouseWheel", function(c, delta)
		local mx, my = cursorOnCanvas(c)
		graph:ZoomAt(delta > 0 and View.ZOOM_STEP or 1 / View.ZOOM_STEP, mx, my)
	end)
	-- a drag moves the view: one SetPoint per frame while the button is held, nothing else
	canvas:SetScript("OnMouseDown", function(c, button)
		if button ~= "LeftButton" then return end
		local mx, my = cursorOnCanvas(c)
		graph.drag = { mx = mx, my = my, x = graph.view.x, y = graph.view.y }
		c:SetScript("OnUpdate", function(cc)
			local d = graph.drag
			if not d then cc:SetScript("OnUpdate", nil) return end
			local nx, ny = cursorOnCanvas(cc)
			graph:Pan(d.x + nx - d.mx, d.y + ny - d.my)
		end)
	end)
	canvas:SetScript("OnMouseUp", function(c) graph.drag = nil c:SetScript("OnUpdate", nil) end)
	canvas:SetScript("OnHide", function(c) graph.drag = nil c:SetScript("OnUpdate", nil) end)
	canvas:SetScript("OnSizeChanged", function() if graph.ready then graph:Fit() end end)

	canvas.status = Widgets.Text(canvas, "Body", "graph-text", "CENTER")
	canvas.status:SetPoint("CENTER", canvas, "CENTER", 0, 0)
	canvas.hint = Widgets.Text(canvas, "Small", "graph-text", "LEFT", "OVERLAY")
	canvas.hint:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", 12, 10)
	canvas.hint:SetText(L["MAP_HINT"])
	canvas.fitButton = Widgets.Button(canvas, { text = L["MAP_FIT"], style = "text", dense = true,
		onClick = function() graph:Fit() end })
	canvas.fitButton:SetPoint("BOTTOMRIGHT", canvas, "BOTTOMRIGHT", -6, 4)
	canvas.zoomIn = Widgets.IconButton(canvas, { icon = "plus", dense = true, ink = "graph-text-hi", tooltip = L["MAP_ZOOM_IN"],
		onClick = function() graph:ZoomAt(1.4, 0, 0) end })
	canvas.zoomIn:SetPoint("RIGHT", canvas.fitButton, "LEFT", -2, 0)
	canvas.zoomOut = Widgets.IconButton(canvas, { icon = "minus", dense = true, ink = "graph-text-hi", tooltip = L["MAP_ZOOM_OUT"],
		onClick = function() graph:ZoomAt(1 / 1.4, 0, 0) end })
	canvas.zoomOut:SetPoint("RIGHT", canvas.zoomIn, "LEFT", -2, 0)
	for _, b in ipairs({ canvas.fitButton, canvas.zoomIn, canvas.zoomOut }) do b:SetFrameLevel(canvas:GetFrameLevel() + 20) end

	-- the runner: an OnUpdate only while a layout is being computed (once per drawing)
	canvas.runner = CreateFrame("Frame", nil, canvas)
	return canvas
end

-- Another graph on `parent`: its own canvas, view and drawing.
function View.NewGraph(parent, opts)
	local g = setmetatable({ view = { scale = 1, fit = 1, x = 0, y = 0 }, opts = opts or {} }, Graph)
	g:BuildCanvas(parent)
	return g
end

function mode.build(f)
	View.frame = f
	View:BuildCanvas(f)
	local canvas = f.canvas

	f.list = Widgets.Sheet(f, { rowHeight = View.ROW_HEIGHT, defaultRows = 16,
		paint = function(fs, l)
			fs:SetFontObject(Theme.Font(l.heading and "H2" or "Body"))
			Theme.Text(fs, l.heading and "text-1" or l.muted and "text-3" or "text-2")
		end,
		tables = { groups = {
			columns = {
				-- the number of the community, in its colour of the graph
				{ id = "n", title = "#", width = 40, align = "RIGHT", mono = true,
					token = function(l) return tokenOf(l.community) end },
				{ id = "size", title = L["MAP_COL_PLAYERS"], width = 80, align = "RIGHT", mono = true },
				{ id = "who", title = L["MAP_COL_WHO"], flex = 1 },
				{ id = "inside", title = L["MAP_COL_INSIDE"], width = 110, align = "RIGHT", mono = true },
				{ id = "outside", title = L["MAP_COL_OUTSIDE"], width = 110, align = "RIGHT", mono = true },
			},
			memory = "reputation.groups",
		} } })
	f.list:SetPoint("TOPLEFT", canvas, "BOTTOMLEFT", 4, -10)
	f.list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 0)
end

-- A dot: a button (at least HIT points, for the pointer) with the circle inside and its name under it.
local function nodeButton(canvas, i)
	local b = canvas.nodes[i]
	if b then return b end
	b = CreateFrame("Button", nil, canvas.world)
	b.dot = b:CreateTexture(nil, "ARTWORK")
	b.dot:SetTexture(ns.Assets.textures.circle.path)
	b.dot:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label = Widgets.Text(b, "Small", "graph-text", "CENTER", "OVERLAY")
	b.label:SetPoint("TOP", b.dot, "BOTTOM", 0, -2)
	b:SetScript("OnEnter", function(self) canvas.owner:Hover(self.index) end)
	b:SetScript("OnLeave", function() canvas.owner:Hover(nil) end)
	b:SetScript("OnClick", function(self)
		local owner = canvas.owner
		local d = owner.drawing
		local node = d and d.graph.nodes[self.index]
		if owner.opts and owner.opts.onClick then
			if node then owner.opts.onClick(node) end
		elseif self.key and ns.ReputationView then
			ns.ReputationView:OpenCard({ guid = self.key })
		end
	end)
	canvas.nodes[i] = b
	return b
end

-- A line between two dots: anchored to their centres, so a zoom or a drag moves it with them.
local function lineAt(canvas, k)
	local l = canvas.lines[k]
	if l then return l end
	l = canvas.world:CreateLine(nil, "BACKGROUND")
	l:SetThickness(1)
	canvas.lines[k] = l
	return l
end

-- Makes the frames of the finished drawing: a dot per node, a line per edge.
function Graph:Build()
	local canvas, d = self.frame.canvas, self.drawing
	local g = d.graph
	for i, node in ipairs(g.nodes) do
		local b = nodeButton(canvas, i)
		b.index, b.key, b.name = i, node.key, node.name or (self:Name(node.key))
		b.label:SetText(b.name)
		b:Show()
	end
	for i = #g.nodes + 1, #canvas.nodes do canvas.nodes[i]:Hide() end
	for k, e in ipairs(g.edges) do
		local l = lineAt(canvas, k)
		l:SetStartPoint("CENTER", canvas.nodes[e.a], 0, 0)
		l:SetEndPoint("CENTER", canvas.nodes[e.b], 0, 0)
		l:Show()
	end
	for k = #g.edges + 1, #canvas.lines do canvas.lines[k]:Hide() end
	self.dotsShown, self.linesShown = #g.nodes, #g.edges
	self.ready = true
	self.hover = nil
	self:Fit()
	self:Paint()
end

-- Places the dots for the current scale (and the names' fade).
function Graph:Place()
	local canvas, d, view = self.frame.canvas, self.drawing, self.view
	if not (self.ready and d) then return end
	local s, x, y = view.scale, d.layout.x, d.layout.y
	for i, node in ipairs(d.graph.nodes) do
		local b = canvas.nodes[i]
		local r = max(1.2, node.r * s)
		b:ClearAllPoints()
		b:SetPoint("CENTER", canvas.world, "CENTER", x[i] * s, -y[i] * s)
		b:SetSize(max(View.HIT, 2 * r), max(View.HIT, 2 * r))
		b.dot:SetSize(2 * r, 2 * r)
	end
	self.fade = View.Fade(view.scale / view.fit)
	self:PaintNames()
end

function Graph:Pan(x, y)
	local view = self.view
	view.x, view.y = x, y
	local canvas = self.frame and self.frame.canvas
	if canvas then
		canvas.world:ClearAllPoints()
		canvas.world:SetPoint("CENTER", canvas, "CENTER", x, y)
	end
end

-- The whole graph in the canvas.
function Graph:Fit()
	local canvas, d, view = self.frame and self.frame.canvas, self.drawing, self.view
	if not (canvas and d and d.layout.done) then return end
	local b = d.layout.bounds
	local w, h = canvas:GetWidth() or 0, canvas:GetHeight() or 0
	if w < 50 then w = 600 end
	if h < 50 then h = (self.opts and self.opts.height) or View.CANVAS_HEIGHT end
	local bw, bh = max(1, b[3] - b[1]), max(1, b[4] - b[2])
	local s = min((w - 2 * View.PAD) / bw, (h - 2 * View.PAD) / bh)
	if s <= 0 then s = 0.01 end
	view.scale, view.fit = s, s
	self:Pan(-(b[1] + b[3]) / 2 * s, (b[2] + b[4]) / 2 * s)
	self:Place()
end

-- Zooms by `factor` towards the point (mx, my) of the canvas (from its centre, y up).
function Graph:ZoomAt(factor, mx, my)
	if not self.ready then return end
	local view = self.view
	local s = max(view.fit * View.ZOOM_MIN, min(view.fit * View.ZOOM_MAX, view.scale * factor))
	local k = s / view.scale
	view.scale = s
	self:Pan(mx - (mx - view.x) * k, my - (my - view.y) * k)
	self:Place()
end

local function neighbours(g, i)
	local set = { [i] = true }
	for _, e in ipairs(g.edges) do
		if e.a == i then set[e.b] = true elseif e.b == i then set[e.a] = true end
	end
	return set
end

-- The names: shown with the fade of the zoom; on a hover the player's own always, its partners' with the fade.
function Graph:PaintNames()
	local canvas, d = self.frame.canvas, self.drawing
	if not (self.ready and d) then return end
	local fade, hover, near = self.fade or 0, self.hover, self.near
	local always = self.opts and self.opts.alwaysNamed
	for i in ipairs(d.graph.nodes) do
		local label = canvas.nodes[i].label
		local a = fade
		if always and always[i] then a = 1 end
		if hover then a = (i == hover or (always and always[i])) and 1 or (near[i] and fade or fade * View.DIM) end
		label:SetFontObject(Theme.Font(i == hover and "Body" or "Small"))
		Theme.Text(label, i == hover and "graph-text-hi" or "graph-text")
		label:SetAlpha(a)
		label:SetShown(a > 0.02)
	end
end

-- The colours of the dots and lines for the hover state (none: everything in its colour).
function Graph:Paint()
	local canvas, d = self.frame.canvas, self.drawing
	if not (self.ready and d) then return end
	local g, hover, near = d.graph, self.hover, self.near
	local opts = self.opts or {}
	for i, node in ipairs(g.nodes) do
		local b = canvas.nodes[i]
		local token = opts.token and opts.token(node, i) or tokenOf(node.community)
		Theme.Tint(b.dot, i == hover and "graph-accent" or token)
		b.dot:SetAlpha((not hover or near[i]) and 1 or View.DIM)
	end
	for k, e in ipairs(g.edges) do
		local l = canvas.lines[k]
		local width = opts.thickness and opts.thickness(e) or 1
		if hover and (e.a == hover or e.b == hover) then
			Theme.Fill(l, "graph-accent")
			l:SetThickness(width + 0.5)
		else
			Theme.Fill(l, "graph-line", hover and View.DIM_LINE or nil)
			l:SetThickness(width)
		end
	end
	self:PaintNames()
end

-- The pointer on dot i (nil: off): it and its partners stay, the rest dims; the tooltip in the corner away from it.
function Graph:Hover(i)
	local d = self.drawing
	if not (self.ready and d) then return end
	self.hover = i
	self.near = i and neighbours(d.graph, i) or nil
	self:Paint()
	if not i then Widgets.Tooltip.Hide() return end
	local canvas = self.frame.canvas
	local b = canvas.nodes[i]
	local left = (self.view.x + d.layout.x[i] * self.view.scale) < 0
	local corner = left and "TOPRIGHT" or "TOPLEFT"
	local lines = self.opts and self.opts.tooltip and self.opts.tooltip(d.graph, i) or View.NodeTooltip(d.graph, i)
	Widgets.Tooltip.Show(b, lines, { corner, canvas, corner, left and -8 or 8, -8 })
end

-- Advances the layout for at most STEP_MS; true when it is finished.
local function runLayout(layout)
	local GM = ns.GroupMap
	local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
	local t0 = clock and clock()
	repeat
		GM.StepLayout(layout, 5)
	until layout.done or not clock or clock() - t0 > View.STEP_MS
	return layout.done
end

-- Shows drawing `d` (nil: none): the layout runs (over several frames when it is large), then the dots appear.
function Graph:SetDrawing(d)
	local canvas = self.frame.canvas
	if d ~= self.drawing then
		self.drawing, self.ready, self.hover, self.near = d, false, nil, nil
		Widgets.Tooltip.Hide()
	end
	if not d or #d.graph.nodes == 0 then
		for _, b in ipairs(canvas.nodes) do b:Hide() end
		for _, l in ipairs(canvas.lines) do l:Hide() end
		self.dotsShown, self.linesShown, self.ready = 0, 0, false
		canvas.status:SetText((self.opts and self.opts.empty) or L["MAP_EMPTY"])
		canvas.status:Show()
		canvas.runner:SetScript("OnUpdate", nil)
		return
	end
	if self.ready then canvas.status:Hide() return end
	if runLayout(d.layout) then
		canvas.status:Hide()
		self:Build()
		return
	end
	-- a large graph: the layout goes on over the next frames, then the graph appears
	canvas.status:SetText(L["MAP_COMPUTING"])
	canvas.status:Show()
	canvas.runner:SetScript("OnUpdate", function(runner)
		if self.drawing ~= d then runner:SetScript("OnUpdate", nil) return end
		if runLayout(d.layout) then
			runner:SetScript("OnUpdate", nil)
			canvas.status:Hide()
			self:Build()
		end
	end)
end

-- The group map is the first instance: View has the Graph methods and its own view.
View.view = { scale = 1, fit = 1, x = 0, y = 0 }   -- world -> canvas: canvas = (x + wx * scale, y - wy * scale)
View.opts = {}
setmetatable(View, Graph)

function View:Draw(f, map)
	local lines = View.Lines(map)
	self.shown = lines
	f.list:SetLines(lines)
	self:SetDrawing(map and ns.GroupMap.Drawing(map) or nil)
end

function mode.refresh(f)
	View:Draw(f, ns.GroupMap and ns.GroupMap:Current() or nil)
end

function View:Scroll(delta)
	local f = self.frame
	return f ~= nil and f.list:Scroll(delta)
end

if ns.ReputationView then
	ns.ReputationView.AddMode("groups", { label = L["REP_MODE_GROUPS"], icon = "hub", order = 30, build = mode.build, refresh = mode.refresh,
		available = function() return ns.Social ~= nil and ns.Social:CanSeeOthers() end })
end

if ns.addon then ns.addon.GroupMapView = View end
