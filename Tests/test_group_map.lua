-- The group map (M4.6; SPEC-07 SOC-10..SOC-12, SPEC-10 Q3): weighted label propagation, modularity and its reading, the
-- communities with minutes inside and outside, the graph and its force layout (owner 2026-11-30: Obsidian's graph view),
-- and the Bonds mode of the Reputation view for officers.
local function A() return AzerothAccord end
local function G() return AzerothAccord.GroupMap end
local function V() return AzerothAccord.GroupMapView end
local function S() return AzerothAccord.Store end

-- A symmetric graph from a list of { a, b, minutes }.
local function graph(edges)
	local g = {}
	for _, e in ipairs(edges) do
		g[e[1]] = g[e[1]] or {}
		g[e[2]] = g[e[2]] or {}
		g[e[1]][e[2]] = (g[e[1]][e[2]] or 0) + e[3]
		g[e[2]][e[1]] = (g[e[2]][e[1]] or 0) + e[3]
	end
	return g
end

-- Two triangles of 10-minute pairs joined by a 1-minute bridge.
local function twoTriangles()
	return graph({ { "a", "b", 10 }, { "b", "c", 10 }, { "a", "c", 10 }, { "d", "e", 10 }, { "e", "f", 10 }, { "d", "f", 10 }, { "c", "d", 1 } })
end

local function sets(communities)
	local out = {}
	for i, c in ipairs(communities) do
		local m = {}
		for j, k in ipairs(c.members) do m[j] = k end
		table.sort(m)
		out[i] = table.concat(m, "")
	end
	table.sort(out)
	return out
end

describe("communities and modularity", function()
	it("finds the two triangles", function()
		local g = twoTriangles()
		local labels = G().Propagate(g)
		deepEq(sets(G().Communities(g, labels)), { "abc", "def" })
	end)

	it("computes the modularity of the partition: Q = Σ L/m − (d/2m)²", function()
		local g = twoTriangles()
		local labels = G().Propagate(g)
		-- m = 61; each triangle: L = 30, d = 61 → Q = 2 × (30/61 − 1/4)
		near(G().Modularity(g, labels), 2 * (30 / 61 - 0.25), 1e-12)
		near(G().Modularity(g, labels), 0.483607, 1e-6)
	end)

	it("one community is a modularity of 0, and a graph without pairs too", function()
		local g = graph({ { "a", "b", 5 }, { "b", "c", 5 }, { "a", "c", 5 } })
		near(G().Modularity(g, { a = 1, b = 1, c = 1 }), 0, 1e-12)
		eq(G().Modularity({}, {}), 0)
		local m = G().Build(g)
		eq(#m.communities, 1)
		eq(m.mixing, "low")
	end)

	it("reads the modularity: low, medium, high", function()
		eq(G().Mixing(0.1), "low"); eq(G().Mixing(0.3), "medium"); eq(G().Mixing(0.49), "medium"); eq(G().Mixing(0.5), "high")
		eq(G().Build(twoTriangles()).mixing, "medium")
	end)

	it("counts the minutes inside each community (each pair once) and towards the others", function()
		local m = G().Build(twoTriangles())
		eq(#m.communities, 2)
		for _, c in ipairs(m.communities) do eq(c.inside, 30); eq(c.outside, 1) end
		eq(m.minutes, 61); eq(m.accounts, 6)
		eq(m.communities[1].members[1], "c", "the bridge player has the most minutes of its group")
	end)

	it("four separate cliques are cliques", function()
		local edges = {}
		for c = 0, 3 do
			local base = string.char(97 + c * 4)
			for i = 0, 3 do
				for j = i + 1, 3 do edges[#edges + 1] = { string.char(97 + c * 4 + i), string.char(97 + c * 4 + j), 60 } end
			end
		end
		edges[#edges + 1] = { "a", "e", 1 }
		local m = G().Build(graph(edges))
		eq(#m.communities, 4)
		eq(m.mixing, "high")
	end)

	it("is deterministic: the same data gives the same groups on every client", function()
		local a = G().Build(twoTriangles())
		local b = G().Build(graph({ { "d", "f", 10 }, { "c", "d", 1 }, { "e", "f", 10 }, { "a", "c", 10 }, { "b", "c", 10 }, { "d", "e", 10 }, { "a", "b", 10 } }))
		deepEq(a.labels, b.labels)
		eq(a.modularity, b.modularity)
	end)

	it("200 accounts in a few milliseconds", function()
		local edges = {}
		for i = 1, 200 do
			for k = 1, 6 do
				local j = (i * 7 + k * 31) % 200 + 1
				if j ~= i then edges[#edges + 1] = { ("P%03d"):format(i), ("P%03d"):format(j), (i + k) % 90 + 10 } end
			end
		end
		local t0 = Mock.RealClock()
		local m = G().Build(graph(edges))
		local ms = (Mock.RealClock() - t0) * 1000
		T.log(("group map of 200 accounts: %d communities in %d rounds, %.0f ms offline"):format(#m.communities, m.rounds, ms))
		truthy(ms < 2000)
	end)
end)

describe("the graph and its layout", function()
	-- three hubs with their circles of partners, a bridge between two of them, a pair under an hour
	local function star()
		local edges = {}
		for h, hub in ipairs({ "H1", "H2", "H3" }) do
			for i = 1, 6 do edges[#edges + 1] = { hub, hub .. "p" .. i, 120 + i * 10 } end
		end
		edges[#edges + 1] = { "H1", "H2", 90 }
		edges[#edges + 1] = { "x", "y", 30 }
		return graph(edges)
	end

	it("has a node per account and an edge per pair of an hour or more, the hubs bigger", function()
		local g0 = star()
		local m = G().Build(g0)
		local g = G().Graph(g0, m.communities)
		eq(#g.nodes, 23)
		eq(#g.edges, 19, "the 30-minute pair has no line")
		local hub, leaf, loose = g.nodes[g.index.H1], g.nodes[g.index.H1p1], g.nodes[g.index.x]
		eq(hub.degree, 7); eq(leaf.degree, 1); eq(loose.degree, 0)
		truthy(hub.r > leaf.r and leaf.r > loose.r)
		eq(hub.minutes, 120 + 130 + 140 + 150 + 160 + 170 + 180 - 120 + 90)
		for _, e in ipairs(g.edges) do truthy(e.a < e.b and e.minutes >= 60) end
		local p = G().Partners(g, g.index.H1)
		eq(#p, 7)
		eq(g.nodes[p[1].node].key, "H1p6", "the strongest partner first")
	end)

	it("lays the graph out the same way every time, with no two dots touching", function()
		local m = G().Build(star())
		local a = G().ForceLayout(G().Graph(m.graph, m.communities))
		local b = G().ForceLayout(G().Graph(m.graph, m.communities))
		truthy(a.done)
		deepEq(a.x, b.x); deepEq(a.y, b.y)
		local nodes = a.g.nodes
		for i = 1, #nodes - 1 do
			for j = i + 1, #nodes do
				local d = math.sqrt((a.x[i] - a.x[j]) ^ 2 + (a.y[i] - a.y[j]) ^ 2)
				truthy(d >= nodes[i].r + nodes[j].r, ("%s and %s overlap"):format(nodes[i].key, nodes[j].key))
			end
		end
		for i in ipairs(nodes) do
			truthy(a.x[i] - nodes[i].r >= a.bounds[1] - 1e-9 and a.x[i] + nodes[i].r <= a.bounds[3] + 1e-9)
			truthy(a.y[i] - nodes[i].r >= a.bounds[2] - 1e-9 and a.y[i] + nodes[i].r <= a.bounds[4] + 1e-9)
		end
		-- a hub's partners are nearer to it than to another hub
		local function dist(k1, k2)
			local i, j = a.g.index[k1], a.g.index[k2]
			return math.sqrt((a.x[i] - a.x[j]) ^ 2 + (a.y[i] - a.y[j]) ^ 2)
		end
		truthy(dist("H3", "H3p1") < dist("H3p1", "H1"))
	end)

	it("runs in steps: a few at a time reach the same picture", function()
		local m = G().Build(star())
		local whole = G().ForceLayout(G().Graph(m.graph, m.communities))
		local s = G().NewLayout(G().Graph(m.graph, m.communities))
		local calls = 0
		repeat calls = calls + 1 until G().StepLayout(s, 7)
		truthy(calls > 10)
		deepEq(s.x, whole.x)
		deepEq(s.bounds, whole.bounds)
	end)

	it("an empty graph is done at once", function()
		local s = G().ForceLayout(G().Graph({}, {}))
		truthy(s.done)
		deepEq(s.bounds, { 0, 0, 0, 0 })
	end)

	it("200 accounts: the layout in a few seconds offline (the client spreads it over frames)", function()
		local edges = {}
		for i = 1, 200 do
			for k = 1, 6 do
				local j = (i * 7 + k * 31) % 200 + 1
				if j ~= i then edges[#edges + 1] = { ("P%03d"):format(i), ("P%03d"):format(j), (i + k) % 90 + 50 } end
			end
		end
		local m = G().Build(graph(edges))
		local t0 = Mock.RealClock()
		local s = G().ForceLayout(G().Graph(m.graph, m.communities))
		local ms = (Mock.RealClock() - t0) * 1000
		T.log(("graph layout of 200 accounts: %d edges, %d collision rounds, %.0f ms offline"):format(#s.g.edges, s.round, ms))
		truthy(s.done)
		truthy(ms < 20000)
	end)
end)

describe("the Bonds mode", function()
	local ME = "Player-1-0000A001"
	local BOB, CAT, DAN, EVE = "Player-1-00000B0B", "Player-1-00000CA7", "Player-1-00000DA1", "Player-1-00000E0E"
	local function guild(rank)
		Mock.guild.Set{ name = "Accord", myRank = rank, members = {
			{ name = "Bob", class = "MAGE", rank = 3, guid = BOB }, { name = "Cat", class = "ROGUE", rank = 3, guid = CAT },
			{ name = "Dan", class = "HUNTER", rank = 3, guid = DAN }, { name = "Eve", class = "PRIEST", rank = 3, guid = EVE },
		} }
	end
	local function pk(a, b) if a > b then a, b = b, a end return a .. ":" .. b end
	local function data()
		S():Records("coplay")["x"] = { id = "x", author = ME, rev = 1, time = GetServerTime(), day = A().Compat.ServerDay(), observer = ME,
			pairs = { [pk(ME, BOB)] = 300, [pk(ME, CAT)] = 300, [pk(BOB, CAT)] = 300, [pk(DAN, EVE)] = 400, [pk(CAT, DAN)] = 10 } }
		A().Social:ComputeNow()
	end

	describe("for an officer", function()
		before_boot(function() guild(1) end)

		it("summarises the mixing and lists the groups with their players and minutes", function()
			data()
			local lines = V().Lines(G():Current())
			contains(lines[1].text, "modularity")
			eq(lines[2].text, "5 players with group play in the last 30 days, 2 groups, 21.8 h together in all")
			eq(lines[3].text, "Group 1 (3): Cat, Bob, Testchar")
			deepEq(lines[3].cells, { n = "1", size = "3", who = "Cat, Bob, Testchar", inside = "15.0 h", outside = "0.2 h" })
			eq(lines[4].text, "Group 2 (2): Dan, Eve")
		end)

		local function open()
			data()
			Mock.Slash("/accord reputation")
			truthy(A().ReputationView:SetMode("groups"))
			return V().frame.canvas
		end
		local function nodeOf(canvas, key)
			for _, b in ipairs(canvas.nodes) do if b:IsShown() and b.key == key then return b end end
		end

		it("draws a dot per player and a line per pair of an hour or more; a click opens the card", function()
			local canvas = open()
			eq(V().dotsShown, 5)
			eq(V().linesShown, 4, "Cat and Dan played 10 minutes: no line")
			local dan = nodeOf(canvas, DAN)
			eq(dan.name, "Dan")
			eq(dan.label:GetText(), "Dan")
			local line = canvas.lines[1]
			eq(line:GetThickness(), 1)
			local from, to = Mock.Look(line).startPoint[2], Mock.Look(line).endPoint[2]
			truthy(from:GetObjectType() == "Button" and to:GetObjectType() == "Button", "a line hangs on two dots")
			dan:Click()
			eq(A().MemberCard.entry.guid, DAN)
		end)

		it("the pointer on a dot: it and its partners stay, the rest dims, a tooltip names the partners", function()
			local canvas = open()
			local bob = nodeOf(canvas, BOB)
			Mock.RunScript(bob, "OnEnter")
			eq(V().hover, bob.index)
			eq(nodeOf(canvas, EVE).dot:GetAlpha(), V().DIM)
			eq(nodeOf(canvas, CAT).dot:GetAlpha(), 1)
			local lit = 0
			for k = 1, V().linesShown do if canvas.lines[k]:GetThickness() > 1 then lit = lit + 1 end end
			eq(lit, 2, "Bob's two lines are lit")
			local tip = A().Widgets.Tooltip.Lines()
			eq(tip[1], "Bob")
			eq(tip[2], "Group 1 · 2 partners · 10.0 h in all")
			eq(#tip, 4)
			Mock.RunScript(bob, "OnLeave")
			isNil(V().hover)
			eq(nodeOf(canvas, EVE).dot:GetAlpha(), 1)
			falsy(A().Widgets.Tooltip.IsShown())
		end)

		it("zooms towards a point and back to the whole graph; the names come with the zoom", function()
			local canvas = open()
			local fit = V().view.fit
			eq(V().view.scale, fit)
			falsy(nodeOf(canvas, DAN).label:IsShown(), "far away: no names")
			Mock.RunScript(canvas, "OnMouseWheel", 1)
			near(V().view.scale, fit * V().ZOOM_STEP, 1e-9)
			for _ = 1, 20 do Mock.RunScript(canvas, "OnMouseWheel", 1) end
			near(V().view.scale, fit * V().ZOOM_MAX, 1e-9, "the zoom stops at its limit")
			truthy(nodeOf(canvas, DAN).label:IsShown(), "close up: the names")
			canvas.fitButton:Click()
			eq(V().view.scale, fit)
			canvas.zoomOut:Click(); canvas.zoomOut:Click(); canvas.zoomOut:Click()
			near(V().view.scale, fit * V().ZOOM_MIN, 1e-9)
			eq(V().Fade(1), 0); eq(V().Fade(2), 1)
		end)

		it("a drag moves the view by the pointer's way", function()
			local canvas = open()
			local x, y = V().view.x, V().view.y
			Mock.RunScript(canvas, "OnMouseDown", "LeftButton")
			V().Pan(V(), x + 30, y - 12)
			Mock.RunScript(canvas, "OnMouseUp", "LeftButton")
			eq(V().view.x, x + 30); eq(V().view.y, y - 12)
			isNil(V().drag)
		end)

		it("is built once per social result", function()
			data()
			local first = G():Current()
			eq(G():Current(), first)
			A().Social:ComputeNow()
			ne(G():Current(), first)
		end)

		it("says so when there is no data", function()
			eq(V().Lines(nil)[1].text, "The group map needs the social index: it is being computed, or there is no confirmed group play in the last 30 days.")
		end)
	end)

	describe("for a member", function()
		before_boot(function() guild(3) end)

		it("has no Bonds mode and no map (SPEC-10 Q3)", function()
			data()
			isNil(G():Current())
			Mock.Slash("/accord reputation")
			falsy(A().ReputationView:SetMode("groups"))
			for _, id in ipairs(A().ReputationView.frame.menu.ids) do ne(id, "groups") end
		end)
	end)
end)
