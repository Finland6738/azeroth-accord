-- Widgets.LineChart: lines over time on the graphs' canvas (M19.11; SPEC-23 §2.8; ui-style §9). Lua 5.1.
--   chart = Widgets.LineChart(parent, { yText = fn(value) -> text, tooltip = fn(i) -> tooltip lines })
--   chart:SetData({ x = { ascending numbers }, labels = { [i] = text under point i }, scale = fn(n) | nil,
--                   series = { { id, name, token, width, values = { [i] = number | nil } } } })
-- The points sit by their x, so uneven steps keep their size; the y axis starts at 0 with round steps. A segment joins
-- two points that follow each other and both have a value; dots mark the points while they are few, and a line's last
-- one always (a single value is a dot). A legend names the series, in their colours. The pointer over a column shows
-- opts.tooltip(i) and a vertical guide. chart.drawn = { [series id] = { segments = n, dots = n } } of the last drawing.
-- Pure: Widgets.LineChart.Scale(max, ticks) -> top, step; .Places(x, width) -> { pixel, ... }
local ADDON_NAME, ns = ...
ns = ns or {}
local Widgets, Theme = ns.Widgets, ns.Theme
local type, ipairs, floor, max, min, ceil = type, ipairs, math.floor, math.max, math.min, math.ceil

local Chart = setmetatable({}, { __call = function(self, parent, opts) return self.New(parent, opts) end })
Widgets.LineChart = Chart

Chart.LEFT, Chart.RIGHT, Chart.TOP, Chart.BOTTOM = 56, 12, 8, 22
Chart.LEGEND_ROW, Chart.LEGEND_GAP, Chart.SWATCH = 18, 14, 10
Chart.TICKS = 4
Chart.DOTS_MAX = 24        -- more points than this: only a line's last one has a dot
Chart.DOT = 5
Chart.LABEL_GAP = 64       -- the least distance between two labels under the axis
Chart.WIDTH, Chart.HEIGHT = 600, 220   -- used while the frame is not laid out

-- The top of the axis and its step: a step of 1, 2 or 5 times a power of ten, at most `ticks` of them.
function Chart.Scale(value, ticks)
	ticks = ticks or Chart.TICKS
	value = max(value or 0, ticks)
	local raw = value / ticks
	local power = 1
	while power * 10 <= raw do power = power * 10 end
	local step = power * 10
	for _, m in ipairs({ 1, 2, 5 }) do
		if power * m >= raw then step = power * m break end
	end
	return step * ceil(value / step), step
end

-- The pixel of each x in a plot `width` wide: the first at 0, the last at `width`; one point alone in the middle.
function Chart.Places(x, width)
	local out, n = {}, #x
	if n == 0 then return out end
	local first, span = x[1], x[n] - x[1]
	for i = 1, n do out[i] = span > 0 and (x[i] - first) / span * width or width / 2 end
	return out
end

local function pooled(pool, i, make)
	local v = pool[i]
	if not v then v = make() pool[i] = v end
	v:Show()
	return v
end

local function hideFrom(pool, i)
	for k = i, #pool do pool[k]:Hide() end
end

function Chart.New(parent, opts)
	opts = opts or {}
	local c = CreateFrame("Frame", nil, parent)
	c.opts, c.drawn = opts, {}
	c.parts = Theme.Panel(c, { radius = "medium", fill = "graph-bg", border = false })
	c.legend = CreateFrame("Frame", nil, c)
	c.legend:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -8)
	c.legend:SetPoint("TOPRIGHT", c, "TOPRIGHT", -12, -8)
	c.legend:SetHeight(Chart.LEGEND_ROW)
	c.legend.items = {}
	c.plot = CreateFrame("Frame", nil, c)
	local grid, yLabels, xLabels, lines, dots, columns = {}, {}, {}, {}, {}, {}
	c.lines, c.dots, c.columns, c.xLabels, c.yLabels = lines, dots, columns, xLabels, yLabels
	c.guide = c.plot:CreateTexture(nil, "BORDER")
	Theme.Fill(c.guide, "graph-line")
	c.guide:SetWidth(1)
	c.guide:Hide()

	-- The legend's entries from the left, on as many lines as they need; returns the height they take.
	local function drawLegend(series, width)
		local x, y, n = 0, 0, 0
		for _, s in ipairs(series) do
			if s.name then
				n = n + 1
				local item = pooled(c.legend.items, n, function()
					local f = CreateFrame("Frame", nil, c.legend)
					f:SetHeight(Chart.LEGEND_ROW)
					f.swatch = f:CreateTexture(nil, "ARTWORK")
					f.swatch:SetSize(Chart.SWATCH, 3)
					f.swatch:SetPoint("LEFT", f, "LEFT", 0, 0)
					f.text = Widgets.Text(f, "Small", "graph-text", "LEFT")
					f.text:SetPoint("LEFT", f.swatch, "RIGHT", 5, 0)
					return f
				end)
				item.id = s.id
				Theme.Fill(item.swatch, s.token)
				item.text:SetText(s.name)
				local w = Chart.SWATCH + 5 + (item.text:GetStringWidth() or 0)
				if x > 0 and x + w > width then x, y = 0, y + Chart.LEGEND_ROW end
				item:SetWidth(max(w, 1))
				item:ClearAllPoints()
				item:SetPoint("TOPLEFT", c.legend, "TOPLEFT", x, -y)
				x = x + w + Chart.LEGEND_GAP
			end
		end
		hideFrom(c.legend.items, n + 1)
		local height = n > 0 and y + Chart.LEGEND_ROW or 0
		c.legend:SetHeight(max(height, 1))
		return height
	end

	local function column(i)
		return pooled(columns, i, function()
			local f = CreateFrame("Frame", nil, c.plot)
			f:EnableMouse(true)
			f:SetScript("OnEnter", function(self)
				c.guide:ClearAllPoints()
				c.guide:SetPoint("BOTTOMLEFT", c.plot, "BOTTOMLEFT", self.at or 0, 0)
				c.guide:SetPoint("TOPLEFT", c.plot, "TOPLEFT", self.at or 0, 0)
				c.guide:Show()
				local content = c.opts.tooltip and c.opts.tooltip(self.index)
				if content then Widgets.Tooltip.Show(self, content, "RIGHT") end
			end)
			f:SetScript("OnLeave", function() c.guide:Hide() Widgets.Tooltip.Hide() end)
			f:SetScript("OnHide", function(self) if Widgets.Tooltip.Owner() == self then Widgets.Tooltip.Hide() end end)
			return f
		end)
	end

	function c:Draw()
		local data = self.data
		if not data then return end
		local width, height = self:GetWidth() or 0, self:GetHeight() or 0
		if width < 80 then width = Chart.WIDTH end
		if height < 60 then height = Chart.HEIGHT end
		local legend = drawLegend(data.series or {}, width - 24)
		local top = 8 + legend + Chart.TOP
		local w = max(1, width - Chart.LEFT - Chart.RIGHT)
		local h = max(1, height - top - Chart.BOTTOM)
		self.plot:ClearAllPoints()
		self.plot:SetPoint("TOPLEFT", self, "TOPLEFT", Chart.LEFT, -top)
		self.plot:SetSize(w, h)
		-- the y axis
		local highest = 0
		for _, s in ipairs(data.series or {}) do
			for _, v in pairs(s.values or {}) do if v > highest then highest = v end end
		end
		local peak, step = Chart.Scale(highest)
		self.peak, self.step = peak, step
		local n = 0
		for v = 0, peak, step do
			n = n + 1
			local line = pooled(grid, n, function()
				local t = self.plot:CreateTexture(nil, "BACKGROUND")
				Theme.Fill(t, "graph-line")
				t:SetHeight(1)
				return t
			end)
			local y = v / peak * h
			line:ClearAllPoints()
			line:SetPoint("BOTTOMLEFT", self.plot, "BOTTOMLEFT", 0, y)
			line:SetPoint("BOTTOMRIGHT", self.plot, "BOTTOMRIGHT", 0, y)
			local label = pooled(yLabels, n, function() return Widgets.Text(self, "Small", "graph-text", "RIGHT") end)
			label:ClearAllPoints()
			label:SetPoint("RIGHT", self.plot, "BOTTOMLEFT", -6, y)
			label:SetText(self.opts.yText and self.opts.yText(v) or tostring(v))
		end
		hideFrom(grid, n + 1)
		hideFrom(yLabels, n + 1)
		-- the points
		local x = data.x or {}
		local places = Chart.Places(x, w)
		self.places = places
		-- the labels under the axis, from the last point back so today's is always there
		local used, lastAt = 0, nil
		for i = #x, 1, -1 do
			local text = data.labels and data.labels[i]
			if text and (not lastAt or lastAt - places[i] >= Chart.LABEL_GAP) then
				used, lastAt = used + 1, places[i]
				local label = pooled(xLabels, used, function() return Widgets.Text(self, "Small", "graph-text", "CENTER") end)
				label:ClearAllPoints()
				label:SetPoint("TOP", self.plot, "BOTTOMLEFT", min(max(places[i], 16), w - 16), -5)
				label:SetText(text)
			end
		end
		hideFrom(xLabels, used + 1)
		-- the series
		local nl, nd = 0, 0
		self.drawn = {}
		for _, s in ipairs(data.series or {}) do
			local count = { segments = 0, dots = 0 }
			self.drawn[s.id] = count
			local last
			for i = 1, #x do if s.values[i] then last = i end end
			for i = 1, #x do
				local v = s.values[i]
				if v then
					local py = v / peak * h
					local before = i > 1 and s.values[i - 1]
					if before then
						nl = nl + 1
						count.segments = count.segments + 1
						local l = pooled(lines, nl, function() return self.plot:CreateLine(nil, "ARTWORK") end)
						Theme.Fill(l, s.token)
						l:SetThickness(s.width or 1.5)
						l:SetStartPoint("BOTTOMLEFT", self.plot, places[i - 1], before / peak * h)
						l:SetEndPoint("BOTTOMLEFT", self.plot, places[i], py)
					end
					if #x <= Chart.DOTS_MAX or i == last then
						nd = nd + 1
						count.dots = count.dots + 1
						local dot = pooled(dots, nd, function()
							local t = self.plot:CreateTexture(nil, "OVERLAY")
							t:SetTexture(ns.Assets.textures.circle.path)
							return t
						end)
						local size = Chart.DOT + (s.width or 1.5) - 1.5
						dot:SetSize(size, size)
						Theme.Tint(dot, s.token)
						dot:ClearAllPoints()
						dot:SetPoint("CENTER", self.plot, "BOTTOMLEFT", places[i], py)
					end
				end
			end
		end
		hideFrom(lines, nl + 1)
		hideFrom(dots, nd + 1)
		-- one column per point, from half way to the one before to half way to the one after
		for i = 1, #x do
			local left = i > 1 and floor((places[i - 1] + places[i]) / 2) or 0
			local right = i < #x and floor((places[i] + places[i + 1]) / 2) or w
			local f = column(i)
			f.index, f.at = i, places[i]
			f:ClearAllPoints()
			f:SetPoint("BOTTOMLEFT", self.plot, "BOTTOMLEFT", left, 0)
			f:SetSize(max(1, right - left), h)
		end
		hideFrom(columns, #x + 1)
		self.guide:Hide()
	end

	function c:SetData(data)
		self.data = data
		self:Draw()
	end

	c:SetScript("OnSizeChanged", function(self) self:Draw() end)
	return c
end
