-- GroupMap: the communities of the guild and how mixed it is (SPEC-07 SOC-10..SOC-12; ADR 0008). Lua 5.1.
--
-- Input: the account graph of the social index (Data/Social.lua): graph[a][b] = minutes accounts a and b played together in
-- the last 30 days (symmetric). Output:
--   communities  weighted label propagation: every account starts with its own label; in rounds, each account (in a
--                fixed order) takes the label with the largest total of minutes among its partners, keeping its own label
--                on a tie with it, else the smallest label on a tie; it stops when a round changes nothing (at most
--                MAX_ROUNDS). Deterministic: every client with the same data finds the same groups.
--   modularity   Q = Σ_c [ L_c / m − (d_c / 2m)² ] with m the total minutes of all pairs, L_c the minutes inside c and d_c
--                the sum of the minutes of c's accounts. Near 0: everyone plays with everyone; high (≥ HIGH): cliques.
--   list         per community: its accounts (by minutes), minutes inside and minutes towards the rest of the guild.
--   graph        the drawing (owner 2026-11-30: a graph like Obsidian's graph view): one node per account (its community,
--                its partners of an hour or more, a radius that grows with them) and one edge per pair of an hour or more.
--   layout       a force-directed layout of that graph with Obsidian's forces (centre 0.52, repel 10, link force 1, link
--                distance 250), d3-style, then a collision pass so that no two dots touch. Deterministic (a phyllotaxis
--                start, a fixed number of ticks, sorted inputs): the picture is the same at every opening and on every
--                client. It runs in steps (StepLayout), so a large guild spreads it over a few frames; it is computed once
--                per social result and kept with the map. Two options serve the graph of Played with (M19.9, SPEC-23
--                §2.6): `g.pinned` (a node held at the centre, which the collision pass never moves) and an edge's own
--                `distance` (else FORCES.distance).
-- Computed on demand from the last social result, once per result. SOC-12 / SPEC-10 Q3: the view shows it only to those
-- who may see the others' index (officers and the Guild Master until the owner answers Q3).
local ADDON_NAME, ns = ...
ns = ns or {}
local GroupMap = {}
ns.GroupMap, ns.modules = GroupMap, ns.modules or {}
ns.modules.GroupMap = GroupMap

local type, pairs, ipairs, tostring, next = type, pairs, ipairs, tostring, next
local floor, ceil, sqrt, max, min, cos, sin, pi = math.floor, math.ceil, math.sqrt, math.max, math.min, math.cos, math.sin, math.pi
local sort = table.sort

GroupMap.MAX_ROUNDS = 30
GroupMap.LOW, GroupMap.HIGH = 0.3, 0.5     -- modularity: below LOW well mixed, from HIGH cliques

---------------------------------------------------------------------------------------------------------------------
-- Pure functions
---------------------------------------------------------------------------------------------------------------------
local function nodesOf(graph)
	local nodes = {}
	for a in pairs(graph) do nodes[#nodes + 1] = a end
	sort(nodes)
	return nodes
end

-- Weighted label propagation. Returns labels { [node] = label } and the number of rounds.
function GroupMap.Propagate(graph)
	local nodes = nodesOf(graph)
	local labels = {}
	for _, a in ipairs(nodes) do labels[a] = a end
	local rounds = 0
	for round = 1, GroupMap.MAX_ROUNDS do
		rounds = round
		local changed = false
		for _, a in ipairs(nodes) do
			local weight = {}
			for b, w in pairs(graph[a]) do
				if b ~= a and w > 0 then
					local l = labels[b] or b
					weight[l] = (weight[l] or 0) + w
				end
			end
			local own = labels[a]
			local best, bestW = own, weight[own] or -1
			for l, w in pairs(weight) do
				if w > bestW or (w == bestW and l ~= own and best ~= own and l < best) then best, bestW = l, w end
			end
			if best ~= own and bestW > (weight[own] or 0) then
				labels[a] = best
				changed = true
			end
		end
		if not changed then break end
	end
	return labels, rounds
end

-- The modularity of a partition (labels) of the graph; 0 for an empty graph.
function GroupMap.Modularity(graph, labels)
	local twoM, inside, degree = 0, {}, {}
	for a, row in pairs(graph) do
		local la = labels[a]
		for b, w in pairs(row) do
			if b ~= a and w > 0 then
				twoM = twoM + w
				degree[la] = (degree[la] or 0) + w
				if labels[b] == la then inside[la] = (inside[la] or 0) + w end
			end
		end
	end
	if twoM <= 0 then return 0 end
	local q = 0
	for c, d in pairs(degree) do
		-- `inside` counts each internal pair twice (a→b and b→a), so it is 2·L_c
		q = q + (inside[c] or 0) / twoM - (d / twoM) ^ 2
	end
	return q
end

-- "low" (well mixed), "medium" or "high" (cliques).
function GroupMap.Mixing(q)
	if q >= GroupMap.HIGH then return "high" end
	if q >= GroupMap.LOW then return "medium" end
	return "low"
end

-- The communities of a partition: a list (largest first) of { id, members = { key, ... } (by minutes), inside, outside },
-- with the minutes inside (each pair once) and towards other communities.
function GroupMap.Communities(graph, labels)
	local byLabel = {}
	local list = {}
	local minutesOf = {}
	for a, row in pairs(graph) do
		local total = 0
		for b, w in pairs(row) do if b ~= a then total = total + w end end
		minutesOf[a] = total
		local l = labels[a]
		local c = byLabel[l]
		if not c then c = { id = l, members = {}, inside = 0, outside = 0 } byLabel[l] = c list[#list + 1] = c end
		c.members[#c.members + 1] = a
		for b, w in pairs(row) do
			if b ~= a then
				if labels[b] == l then c.inside = c.inside + w / 2 else c.outside = c.outside + w end
			end
		end
	end
	for _, c in ipairs(list) do
		sort(c.members, function(x, y) if minutesOf[x] ~= minutesOf[y] then return minutesOf[x] > minutesOf[y] end return x < y end)
	end
	sort(list, function(x, y)
		if #x.members ~= #y.members then return #x.members > #y.members end
		if x.inside ~= y.inside then return x.inside > y.inside end
		return tostring(x.id) < tostring(y.id)
	end)
	return list
end

-- The drawing's graph. Nodes in a fixed order (community, then partners, then key): { key, community, degree, minutes,
-- r }; edges (pairs of MIN_EDGE minutes or more, each once, sorted): { a, b, minutes } with a < b indexes of nodes.
GroupMap.MIN_EDGE = 60
GroupMap.FORCES = { center = 0.52, repel = 10, link = 1, distance = 250, nodeSize = 1 }
GroupMap.TICKS, GroupMap.GAP, GroupMap.COLLIDE_ROUNDS = 300, 8, 60

function GroupMap.Graph(graph, communities)
	local communityOf = {}
	for i, c in ipairs(communities or {}) do
		for _, key in ipairs(c.members) do communityOf[key] = i end
	end
	local degree, minutes, keys = {}, {}, {}
	for a, row in pairs(graph) do
		local d, m = 0, 0
		for b, w in pairs(row) do
			if b ~= a then
				m = m + w
				if w >= GroupMap.MIN_EDGE then d = d + 1 end
			end
		end
		degree[a], minutes[a] = d, m
		keys[#keys + 1] = a
	end
	sort(keys, function(x, y)
		local cx, cy = communityOf[x] or 0, communityOf[y] or 0
		if cx ~= cy then return cx < cy end
		if degree[x] ~= degree[y] then return degree[x] > degree[y] end
		return x < y
	end)
	local nodes, index = {}, {}
	local size = GroupMap.FORCES.nodeSize
	for i, key in ipairs(keys) do
		index[key] = i
		nodes[i] = { key = key, community = communityOf[key] or 0, degree = degree[key], minutes = minutes[key],
			r = size * (6 + 5 * sqrt(degree[key])) }   -- world units: the players with more partners are bigger
	end
	local edges = {}
	for i, a in ipairs(keys) do
		for b, w in pairs(graph[a]) do
			local j = index[b]
			if j and j > i and w >= GroupMap.MIN_EDGE then edges[#edges + 1] = { a = i, b = j, minutes = w } end
		end
	end
	sort(edges, function(x, y) if x.a ~= y.a then return x.a < y.a end return x.b < y.b end)
	return { nodes = nodes, edges = edges, index = index }
end

-- The partners of node i, the strongest first: { { node = j, minutes } }.
function GroupMap.Partners(g, i)
	local out = {}
	for _, e in ipairs(g.edges) do
		if e.a == i then out[#out + 1] = { node = e.b, minutes = e.minutes }
		elseif e.b == i then out[#out + 1] = { node = e.a, minutes = e.minutes } end
	end
	sort(out, function(x, y) if x.minutes ~= y.minutes then return x.minutes > y.minutes end return x.node < y.node end)
	return out
end

local GOLDEN = pi * (3 - sqrt(5))

-- A layout of graph g that StepLayout advances: positions x[i], y[i] in world units (y down), `done` when finished, then
-- `bounds` = { x0, y0, x1, y1 } around the dots.
function GroupMap.NewLayout(g)
	local n = #g.nodes
	local s = { g = g, x = {}, y = {}, vx = {}, vy = {}, alpha = 1, tick = 0, round = 0, done = false, links = {} }
	for i = 1, n do
		local r, a = 10 * sqrt(0.5 + (i - 1)), (i - 1) * GOLDEN
		s.x[i], s.y[i], s.vx[i], s.vy[i] = r * cos(a), r * sin(a), 0, 0
	end
	local pin = g.pinned
	if pin and pin >= 1 and pin <= n then
		s.pin = pin
		s.x[pin], s.y[pin] = 0, 0
	end
	local F = GroupMap.FORCES
	for k, e in ipairs(g.edges) do
		local da, db = g.nodes[e.a].degree, g.nodes[e.b].degree
		s.links[k] = { a = e.a, b = e.b, k = F.link / min(da, db), bias = da / (da + db), distance = e.distance or F.distance }
	end
	if n == 0 then s.done, s.bounds = true, { 0, 0, 0, 0 } end
	return s
end

local function finish(s)
	local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
	for i, node in ipairs(s.g.nodes) do
		local r = node.r
		x0, y0 = min(x0, s.x[i] - r), min(y0, s.y[i] - r)
		x1, y1 = max(x1, s.x[i] + r), max(y1, s.y[i] + r)
	end
	s.bounds, s.done = { x0, y0, x1, y1 }, true
end

-- Runs up to `steps` steps (a tick of the forces, then a round of the collision pass). Returns true when finished.
function GroupMap.StepLayout(s, steps)
	local nodes, n = s.g.nodes, #s.g.nodes
	local x, y, vx, vy = s.x, s.y, s.vx, s.vy
	local F, TICKS = GroupMap.FORCES, GroupMap.TICKS
	local decay = 1 - 0.001 ^ (1 / TICKS)
	while steps > 0 and not s.done do
		steps = steps - 1
		if s.tick < TICKS then
			s.tick = s.tick + 1
			s.alpha = s.alpha - s.alpha * decay
			local alpha = s.alpha
			-- links pull to their distance, the weaker end moving more (d3's forceLink)
			for _, l in ipairs(s.links) do
				local a, b = l.a, l.b
				local dx, dy = x[b] + vx[b] - x[a] - vx[a], y[b] + vy[b] - y[a] - vy[a]
				local d = sqrt(dx * dx + dy * dy)
				if d < 1e-6 then d = 1e-6 end
				local f = (d - l.distance) / d * alpha * l.k
				dx, dy = dx * f, dy * f
				vx[b], vy[b] = vx[b] - dx * l.bias, vy[b] - dy * l.bias
				vx[a], vy[a] = vx[a] + dx * (1 - l.bias), vy[a] + dy * (1 - l.bias)
			end
			-- every pair repels (d3's forceManyBody, exact)
			local rep = -F.repel * 300 * alpha
			for i = 1, n - 1 do
				local xi, yi, fx, fy = x[i], y[i], 0, 0
				for j = i + 1, n do
					local dx, dy = x[j] - xi, y[j] - yi
					local d2 = dx * dx + dy * dy
					if d2 < 25 then d2 = 25 end
					local f = rep / d2
					fx, fy = fx + dx * f, fy + dy * f
					vx[j], vy[j] = vx[j] - dx * f, vy[j] - dy * f
				end
				vx[i], vy[i] = vx[i] + fx, vy[i] + fy
			end
			-- the centre holds everyone (more strongly up and down: the canvas is wider than tall), then the velocities
			local c = F.center * 0.12 * alpha
			for i = 1, n do
				vx[i] = (vx[i] - x[i] * c) * 0.6
				vy[i] = (vy[i] - y[i] * c * 1.6) * 0.6
				x[i], y[i] = x[i] + vx[i], y[i] + vy[i]
			end
			local pin = s.pin
			if pin then x[pin], y[pin], vx[pin], vy[pin] = 0, 0, 0, 0 end
		else
			-- collision: two dots keep GAP world units between their edges
			s.round = s.round + 1
			local moved = false
			for i = 1, n - 1 do
				for j = i + 1, n do
					local dx, dy = x[j] - x[i], y[j] - y[i]
					local d = sqrt(dx * dx + dy * dy)
					local need = nodes[i].r + nodes[j].r + GroupMap.GAP
					if d < need then
						if d < 1e-6 then dx, dy, d = 1e-6, 0, 1e-6 end
						local p = (need - d) / d / 2
						-- a pinned node stays: the other one moves the whole way
						local pi_, pj = p, p
						if i == s.pin then pi_, pj = 0, 2 * p elseif j == s.pin then pi_, pj = 2 * p, 0 end
						x[i], y[i], x[j], y[j] = x[i] - dx * pi_, y[i] - dy * pi_, x[j] + dx * pj, y[j] + dy * pj
						moved = true
					end
				end
			end
			if not moved or s.round >= GroupMap.COLLIDE_ROUNDS then finish(s) end
		end
	end
	return s.done
end

-- The whole layout at once (tests, small guilds).
function GroupMap.ForceLayout(g)
	local s = GroupMap.NewLayout(g)
	GroupMap.StepLayout(s, math.huge)
	return s
end

-- The drawing of a map: its graph and its layout, made once per map (the layout may still be running).
function GroupMap.Drawing(map)
	if not map.drawing then
		local g = GroupMap.Graph(map.graph or {}, map.communities)
		map.drawing = { graph = g, layout = GroupMap.NewLayout(g) }
	end
	return map.drawing
end

-- Everything for one graph: { communities, modularity, mixing, rounds, accounts, minutes }.
function GroupMap.Build(graph)
	local labels, rounds = GroupMap.Propagate(graph)
	local q = GroupMap.Modularity(graph, labels)
	local total, accounts = 0, 0
	for a, row in pairs(graph) do
		accounts = accounts + 1
		for b, w in pairs(row) do if b ~= a then total = total + w end end
	end
	return { communities = GroupMap.Communities(graph, labels), modularity = q, mixing = GroupMap.Mixing(q), rounds = rounds,
		accounts = accounts, minutes = total / 2, labels = labels, graph = graph }
end

---------------------------------------------------------------------------------------------------------------------
-- The module: one map per social result
---------------------------------------------------------------------------------------------------------------------
local cache = { source = nil, map = nil }

-- The map of the last social result, or nil (nothing computed yet, or this player may not see it: SPEC-10 Q3).
function GroupMap:Current()
	local S = ns.Social
	if not (S and S:CanSeeOthers()) then return nil end
	local r = S:Result()
	if not r then return nil end
	if cache.source ~= r then cache.source, cache.map = r, GroupMap.Build(r.graph) end
	return cache.map
end

function GroupMap:Reset() cache.source, cache.map = nil, nil end

function GroupMap:DebugLines()
	local m = cache.map
	if not m then return { "GroupMap: not built yet" } end
	return { ("GroupMap: %d account(s), %d communit%s, modularity %.2f (%s), %d round(s)"):format(m.accounts, #m.communities,
		#m.communities == 1 and "y" or "ies", m.modularity, m.mixing, m.rounds) }
end

if ns.addon then
	ns.addon.GroupMap = GroupMap
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("GroupMap", function() return GroupMap:DebugLines() end) end
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() GroupMap:Reset() end) end
end
