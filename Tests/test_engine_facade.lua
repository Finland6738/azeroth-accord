-- Today's calls on top of the new sync engine (M30.1; Engine/Facade.lua): the records, the events and the reasons that the modules
-- know from Net/Store.lua.
local Net = include("engine_net.lua")
local function E() return AzerothAccord.Engine end

-- The sets as Store.SETS describes them, small ones made for these tests.
local DEFS = {
	accounts = { maxBytes = 4096, owner = function(rec) return rec.id == rec.author and type(rec.n) == "number" end },
	recipecat = { maxBytes = 300 },
	bank = { maxBytes = 1000 },
	likes = { maxBytes = 512, immutable = true },
	news = { maxBytes = 1024 },
	contacts = { maxBytes = 512 },
}
local function guild(n, officers, seed, slices)
	local net = Net.new{ clients = n, officers = officers, seed = seed or 3, slices = slices }
	for i = 1, n do
		local c = net.clients[i]
		c.opened.all, c.heard = true, {}
		c.rule = function(rev) if c.facade then return c.facade:Rule(rev) end end
		c.never = function(rev) if c.facade then return c.facade:Rule(rev, true) end end
		c.standing = function(rev) return c.facade ~= nil and c.facade:Standing(rev) end
		c.ready = function(node)
			c.facade = E().Facade.New{ node = node, defs = DEFS, store = {}, active = function(set) return DEFS[set] ~= nil and c.off ~= set end,
				size = function(rec) return AzerothAccord.Config.EstimateSize(rec) end,
				emit = function(set, id, origin, what) c.heard[#c.heard + 1] = set .. " " .. id .. " " .. origin c.what = what end,
				sameAccount = c.same, failed = function(err) c.failed = err end }
		end
		c:Login()
	end
	net:advance(60)
	return net
end

describe("the facade", function()
	it("gives a record as today: its author, its time, a number that grows, and an event on every client", function()
		local net = guild(3, { 1 })
		local a, b = net.clients[2], net.clients[3]
		b.facade:Records("recipecat")
		local table1 = b.facade:Records("recipecat")
		local rec = a.facade:Put("recipecat", "171", { skillLine = 171, ids = { 1, 2 } })
		eq(rec.rev, 1, "a first version: the modules ask for it")
		eq(rec.id, "171") eq(rec.author, a.guid) eq(rec.ids[2], 2) eq(rec.time, net.epoch + net.t)
		eq(a.heard[#a.heard], "recipecat 171 local")
		net:advance(60)
		local got = b.facade:Get("recipecat", "171")
		deepEq(got, rec)
		eq(b.facade:Records("recipecat"), table1, "the same table, changed in place")
		eq(b.heard[#b.heard], "recipecat 171 remote")
		net:advance(10)
		local again = a.facade:Put("recipecat", "171", { skillLine = 171, ids = { 3 } })
		truthy(again.rev > rec.rev)
		net:advance(60)
		eq(b.facade:Get("recipecat", "171").ids[1], 3)
		isNil(b.facade:State("recipecat", "171"))
	end)

	it("a deletion is the record that the modules know, and can be written again", function()
		local net = guild(3, { 1 })
		local a, b = net.clients[1], net.clients[3]
		a.facade:Put("news", "N:1", { text = "hello" })
		net:advance(60)
		eq(b.facade:Get("news", "N:1").text, "hello")
		eq(a.facade:Put("news", "N:1", { del = true }).del, true)
		net:advance(60)
		local gone = b.facade:Get("news", "N:1")
		eq(gone.del, true) isNil(gone.text) eq(gone.author, a.guid)
		a.facade:Put("news", "N:1", { text = "back" })
		net:advance(60)
		eq(b.facade:Get("news", "N:1").text, "back") isNil(b.facade:Get("news", "N:1").del)
	end)

	it("refuses with today's reasons", function()
		local net = guild(2, { 1 })
		local a = net.clients[2]
		local function why(...) local rec, reason = a.facade:Put(...) isNil(rec) return reason end
		eq(why("nothing", "1", {}), "set") eq(why("recipecat", "", {}), "id") eq(why("recipecat", ("x"):rep(200), {}), "id")
		eq(why("recipecat", "1", { text = ("y"):rep(400) }), "size")
		eq(why("accounts", net.clients[1].guid, { n = 1 }), "owner") eq(why("accounts", a.guid, { n = "x" }), "owner")
		a.off = "recipecat" eq(why("recipecat", "1", {}), "set")
		eq(why("likes", "L:1", { n = 1 }), "authority")
		eq(#a.heard, 0)
		local rights = net.clients[1].facade
		truthy(rights:Put("likes", "L:1", { n = 1 }))
		local rec, reason = rights:Put("likes", "L:1", { n = 2 }) isNil(rec) eq(reason, "immutable")
	end)

	it("the officers' bank sheets are in `bank`, marked, and no member holds one", function()
		local net = guild(4, { 1, 2 })
		local o = net.clients[1]
		eq(o.facade:Put("bank", o.guid .. ":t1", { kind = "tab", tab = 1 }).restricted, nil)
		eq(o.facade:Put("bank", o.guid .. ":t7", { kind = "tab", tab = 7, restricted = true }).restricted, true)
		net:advance(120)
		local other, member = net.clients[2].facade:Records("bank"), net.clients[3].facade:Records("bank")
		eq(other[o.guid .. ":t7"].tab, 7) eq(other[o.guid .. ":t7"].restricted, true) isNil(other[o.guid .. ":t1"].restricted)
		eq(member[o.guid .. ":t1"].tab, 1) isNil(member[o.guid .. ":t7"])
	end)

	it("two versions that do not know each other: one is shown, and the other one is told", function()
		local net = guild(3, { 1, 2 })
		local a, b, c = net.clients[1], net.clients[2], net.clients[3]
		a.facade:Put("news", "N:2", { text = "first" })
		b.facade:Put("news", "N:2", { text = "second" })
		net:advance(180)
		local shown = c.facade:Get("news", "N:2").text
		for _, x in ipairs({ a, b, c }) do
			eq(x.facade:Get("news", "N:2").text, shown)
			local state = x.facade:State("news", "N:2")
			eq(state.others, 1) eq(state.conflict, true)
		end
		local one, two = a.facade:Get("news", "N:2"), b.facade:Get("news", "N:2")
		truthy(one.rev ~= 1 or two.rev ~= 1, "a page that keeps the number it opened sees that there is another")
		a.facade:Put("news", "N:2", { text = "chosen" })
		net:advance(120)
		for _, x in ipairs({ a, b, c }) do eq(x.facade:Get("news", "N:2").text, "chosen") isNil(x.facade:State("news", "N:2")) end
	end)

	it("two first versions have the same number on every computer, whichever came first (ENG-F10)", function()
		local net = guild(3, { 1, 2 })
		local a, b, c = net.clients[1], net.clients[2], net.clients[3]
		for _, x in ipairs({ a, b, c }) do x.facade:Records("news") end
		a.facade:Put("news", "N:1", { text = "of the first" })
		b.facade:Put("news", "N:1", { text = "of the second" })          -- before either has heard of the other
		net:advance(120)
		local shown = c.facade:Get("news", "N:1")
		truthy(shown.rev > 1, "a page that keeps the number it opened sees that there is another one")
		for _, x in ipairs({ a, b }) do
			eq(x.facade:Get("news", "N:1").text, shown.text, x.name)
			eq(x.facade:Get("news", "N:1").rev, shown.rev, x.name)
		end
	end)

	it("after a /reload the same records are there, with no event", function()
		local net = guild(2, { 1 })
		local a = net.clients[2]
		for k = 1, 30 do a.facade:Put("recipecat", tostring(k), { n = k }) end
		net:advance(60)
		local before = a.facade:Records("recipecat")
		a:Logout() a.heard = {} a:Login()
		deepEq(a.facade:Records("recipecat"), before)
		eq(#a.heard, 0)
	end)

	it("what a record may not change, it cannot: the version before stays, for who names it and for who does not", function()
		DEFS.contacts.transition = function(held, rec) if rec.price ~= held.price then return false, "locked" end return true end
		local net = guild(3, { 1 })
		local a, b = net.clients[2], net.clients[3]
		a.facade:Put("contacts", a.guid, { price = 5, note = "x" })
		net:advance(90)
		a.facade:Put("contacts", a.guid, { price = 5, note = "y" })
		net:advance(90)
		eq(b.facade:Get("contacts", a.guid).note, "y", "what may change does")
		-- one step at a time: a new one is not measured against what was replaced rightly
		DEFS.contacts.transition = function(held, rec) if rec.price ~= held.price and (held.step or 0) + 1 ~= rec.step then return false, "locked" end return true end
		a.facade:Put("contacts", a.guid, { price = 6, note = "y", step = 1 })
		net:advance(90)
		a.facade:Put("contacts", a.guid, { price = 6, note = "w", step = 5 })
		net:advance(90)
		eq(b.facade:Get("contacts", a.guid).note, "w")
		a.node:Write("contacts", a.guid, { price = 1, note = "bad", step = 9 })       -- a wrong step ...
		a.node:Write("contacts", a.guid, { price = 1, note = "worse", step = 9 })     -- ... excuses nothing after it
		net:advance(90)
		local shown = b.facade:Get("contacts", a.guid)
		truthy(shown == nil or shown.note == "w", "never after a wrong step")
		a.facade:Put("contacts", a.guid, { price = 6, note = "y", step = 5 })
		net:advance(90)
		DEFS.contacts.transition = function(held, rec) if rec.price ~= held.price then return false, "locked" end return true end
		a.node:Write("contacts", a.guid, { price = 1, note = "z" })
		net:advance(90)
		local got = b.facade:Get("contacts", a.guid)
		truthy(got == nil or got.price ~= 1, "never the other price")
		DEFS.contacts.transition = nil
	end)

	it("ballots come out after a pause, together, and with the time of their poll; a login finds what waited", function()
		DEFS.ballots = { maxBytes = 256, publishDelay = { 60, 300 }, stamp = function() return 1000 end }
		local net = guild(3, { 1 })
		local a, b = net.clients[1], net.clients[3]
		for _, c in ipairs(net.clients) do
			c.waiting = {}
			c.facade.host.later, c.facade.host.after = c.waiting, function(s, fn) c.due, c.fn = net.t + s, fn end
		end
		eq(a.facade:Put("ballots", "B:1:b", { o = 1 }).time, 1000)
		eq(a.facade:Put("ballots", "B:1:a", { o = 2 }).rev, 1)
		eq(select(2, a.facade:Put("ballots", "B:1:a", { o = 1 })), "owner", "written once")
		eq(a.facade:Records("ballots")["B:1:b"].o, 1, "shown here at once")
		local from = net.t
		net:advance(59)
		eq(E().Policy.View(b.node.ledger, "ballots", "B:1:a").rev, nil)
		truthy(a.due >= from + 60 and a.due <= from + 300, "a pause")
		-- another start of the facade, as after a login, has what waited
		local again = E().Facade.New{ node = a.node, defs = DEFS, store = {}, active = function() return true end, later = a.waiting,
			after = function(_, fn) a.fn = fn end, size = function() return 1 end, emit = function() end }
		eq(again:Records("ballots")["B:1:b"].o, 1)
		a.fn()
		isNil(next(a.waiting))
		net:advance(90)
		local stamps = {}
		for id, o in pairs({ ["B:1:a"] = 2, ["B:1:b"] = 1 }) do
			local rec = b.facade:Get("ballots", id)
			eq(rec.o, o) eq(rec.time, 1000) eq(rec.rev, 1)
			stamps[id] = E().Policy.View(b.node.ledger, "ballots", id).rev.t
			truthy(E().Revision.Time(stamps[id]) >= net.epoch + from + 59, "the stamp is the moment it came out, not the vote's")
		end
		truthy(stamps["B:1:a"] < stamps["B:1:b"], "in the order of the ids")
		DEFS.ballots = nil
	end)

	it("a record that came before its author's key is shown as soon as the key is heard", function()
		local net = guild(2, { 1 })
		local a, b = net.clients[1], net.clients[2]
		local authority = b.node.authority
		local writer = a.node.writer.key.writer
		local w, said = authority.writers[writer], authority.said._bind[writer]
		local chars = w.chars
		b.facade:Records("recipecat")
		w.chars, authority.said._bind[writer] = {}, nil          -- the announcement was lost
		a.facade:Put("recipecat", "7", { skillLine = 7 })
		net:advance(20)
		isNil(b.facade:Get("recipecat", "7"))
		w.chars, authority.said._bind[writer] = chars, said
		b.heard = {}
		b.facade:Waited()
		net:advance(2)
		eq((b.facade:Get("recipecat", "7") or {}).skillLine, 7)
		eq(b.heard[1], "recipecat 7 remote")
	end)

	it("a record that waits for another one is shown as soon as that one comes", function()
		local net = guild(3, { 1 })
		local a, b = net.clients[2], net.clients[3]
		DEFS.contacts.owner = function(rec, s) if not b.facade:Get("recipecat", rec.of) and not a.facade:Get("recipecat", rec.of) then return false, "wait" end return true end
		b.facade:Records("contacts") b.facade:Records("recipecat")
		a.node:Write("contacts", a.guid, { of = "7" })
		net:advance(90)
		isNil(b.facade:Get("contacts", a.guid))
		a.facade:Put("recipecat", "7", { skillLine = 7 })
		net:advance(90)
		eq((b.facade:Get("contacts", a.guid) or {}).of, "7")
		DEFS.contacts.owner = nil
	end)

	it("an end that the module gives is found by the engine, and the record goes on that day", function()
		DEFS.news.expires = function(rec, t) return t > rec.till end
		local net = guild(2, { 1 })
		local a, b = net.clients[1], net.clients[2]
		a.facade:Put("news", "N:9", { text = "short", till = net.epoch + net.t + 3 * 86400 })
		a.facade:Put("news", "N:8", { text = "long", till = net.epoch + net.t + 5000 * 86400 })
		net:advance(60)
		eq(b.facade:Get("news", "N:9").text, "short")
		local day = E().Revision.Day(net.epoch + net.t)
		for _, rev in pairs(b.node.ledger.revs) do if rev.i == "N:9" then eq(rev.e, day + 3) elseif rev.i == "N:8" then isNil(rev.e) end end
		net.epoch = net.epoch + 5 * 86400
		isNil(b.facade:Get("news", "N:9")) truthy(b.facade:Get("news", "N:8"))
		DEFS.news.expires = nil
	end)

	it("a decision inside a set of the members is an officer's, and stays when that officer is one no more", function()
		DEFS.bankreq = { maxBytes = 1536, authority = function(rec) return rec.status == "fulfilled" end }
		local net = guild(4, { 1, 2 })
		local boss, second, a, b = net.clients[1], net.clients[2], net.clients[3], net.clients[4]
		a.facade:Put("bankreq", "r1", { status = "open" }) a.facade:Put("bankreq", "r2", { status = "open" })
		net:advance(90)
		isNil(a.facade:Put("bankreq", "r1", { status = "fulfilled" }))
		a.node:Write("bankreq", "r1", { status = "fulfilled" })                      -- a modified addon
		truthy(second.facade:Put("bankreq", "r2", { status = "fulfilled" }))
		net:advance(90)
		local one = b.facade:Get("bankreq", "r1")
		truthy(one == nil or one.status == "open", "a member decides nothing")
		eq(b.facade:Get("bankreq", "r2").status, "fulfilled")
		net.officers[2] = nil
		for _, c in ipairs(net.clients) do c.node:RightsChanged() c.facade:All() end
		net:advance(1200)
		eq((b.facade:Get("bankreq", "r2") or {}).status, "fulfilled", "confirmed by the officers that are left")
		DEFS.bankreq = nil
	end)

	it("a version that its module refuses is never shown", function()
		local net = guild(3, { 1 })
		local a, b = net.clients[2], net.clients[3]
		a.node:Write("accounts", a.guid, { n = "not a number" })
		net:advance(120)
		isNil(b.facade:Get("accounts", a.guid))
		a.facade:Put("accounts", a.guid, { n = 5 })
		net:advance(120)
		eq(b.facade:Get("accounts", a.guid).n, 5)
	end)

	it("the event says what changed: new, changed, deleted, gone", function()
		local net = guild(2, { 1 })
		local a, b = net.clients[1], net.clients[2]
		b.facade:Records("news")
		local function both(what) eq(a.what, what, "here") net:advance(60) eq(b.what, what, "there") end
		a.facade:Put("news", "N:1", { text = "x" }) both("new")
		a.facade:Put("news", "N:1", { text = "y" }) both("changed")
		a.facade:Put("news", "N:1", { del = true }) both("deleted")
		a.facade:Put("news", "N:1", { text = "z" }) both("new")
	end)

	it("a record that grows is shown as it grows, goes out at once the first time, and then at most so often", function()
		DEFS.timeline = { maxBytes = 900, publishEvery = 600 }
		local net = guild(2, { 1, 2 })
		local a, b = net.clients[1], net.clients[2]
		local due, fn
		a.facade.host.later, a.facade.host.after = {}, function(s, f) due, fn = s, f end
		a.facade:Put("timeline", "T:1", { ev = { 1 } })
		truthy(due <= 5, "the first one after " .. due .. " s")
		a.facade:Put("timeline", "T:1", { ev = { 1, 2 } })
		eq(#a.facade:Get("timeline", "T:1").ev, 2, "not only ten minutes later")
		fn() net:advance(90)
		eq(#(b.facade:Get("timeline", "T:1") or { ev = {} }).ev, 2)
		a.facade:Put("timeline", "T:1", { ev = { 1, 2, 3 } })
		truthy(due > 400 and due <= 600, "the next one after " .. due .. " s")
		DEFS.timeline = nil
	end)

	it("a write of this client is told once, as its own", function()
		DEFS.glogo = { maxBytes = 15360 }
		local net = guild(1, { 1 })
		local a = net.clients[1]
		a.facade:Records("news") a.facade:Records("glogo")
		a.facade:Put("news", "N:1", { text = "x" })
		a.facade:Put("glogo", "logo", { px = ("x"):rep(3000) })
		a.facade:Put("news", "N:1", { text = "y" })
		a.facade:Put("news", "N:1", { del = true })
		net:advance(30)
		deepEq(a.heard, { "news N:1 local", "glogo logo local", "news N:1 local", "news N:1 local" })
		DEFS.glogo = nil
	end)

	it("a deletion of what was not written into the engine yet takes it away, and one of nothing is no error", function()
		DEFS.timeline = { maxBytes = 900, publishEvery = 600 }
		local net = guild(2, { 1 })
		local a = net.clients[1]
		a.facade.host.later, a.facade.host.after = {}, function() end
		local ev = { 1 }
		truthy(a.facade:Put("timeline", "T:1", { ev = ev }))
		ev[1] = "changed by its module afterwards"
		eq(a.facade:Get("timeline", "T:1").ev[1], 1) eq(a.facade.host.later.timeline["T:1"].ev[1], 1)
		local gone, why = a.facade:Put("timeline", "T:1", { del = true })
		eq((gone or {}).del, true, tostring(why))
		isNil(a.facade:Get("timeline", "T:1")) eq(a.what, "gone")
		isNil(a.facade.host.later.timeline["T:1"])
		a.heard = {}
		eq(a.facade:Put("news", "N:7", { del = true }).del, true)
		eq(#a.heard, 0) isNil(a.facade:Get("news", "N:7"))
		DEFS.timeline = nil
	end)

	it("a long content is shown at once and written in slices; what happens meanwhile loses nothing", function()
		DEFS.glogo, DEFS.handbook = { maxBytes = 15360 }, { maxBytes = 6144 }
		local net = guild(2, { 1 }, 3, 1)
		local a, b = net.clients[1], net.clients[2]
		net:advance(60)
		local steps, leaf = 0, E().Revision.Leaf
		-- the hash of the tests is one step: here it stops after each block of 64 bytes, as the real one may
		E().Revision.Leaf = function(rev, yield)
			if yield then for _ = 1, #(rev.b or "") / 64 do steps = steps + 1 yield() end end
			return leaf(rev)
		end
		local rec = a.facade:Put("glogo", "logo", { px = ("x"):rep(14000) })
		eq(#rec.px, 14000) eq(a.facade:Get("glogo", "logo"), rec) eq(a.heard[#a.heard], "glogo logo local")
		eq(steps, 0, "nothing is hashed in the frame of the click")
		truthy(a.facade:Put("news", "N:1", { text = "short" }))            -- the same shelf or not: a list is signed while the hash waits
		truthy(a.facade:Put("handbook", "P:a", { body = ("y"):rep(2000) }))
		truthy(a.facade:Put("handbook", "P:a", { body = ("z"):rep(2000) }))  -- again, before the first one is there
		net:advance(5)
		truthy(steps > 5 and not a.node.ledger.at.glogo, "in slices: " .. steps)
		a.node.sealAt = net.t
		net:advance(700)
		truthy(steps >= 14000 / 64, "steps " .. steps)
		isNil(next(a.facade.long))
		for _, c in ipairs({ a, b }) do
			eq(#((c.facade:Get("glogo", "logo") or {}).px or ""), 14000, c.name)
			eq(((c.facade:Get("handbook", "P:a") or {}).body or ""):sub(1, 1), "z", c.name) isNil(c.facade:State("handbook", "P:a"))
		end
		-- deleted while it is being written
		a.facade:Put("handbook", "P:b", { body = ("y"):rep(5000) })
		net:advance(3)
		eq(a.facade:Put("handbook", "P:b", { del = true }).del, true)
		net:advance(400)
		for _, c in ipairs({ a, b }) do local r = c.facade:Get("handbook", "P:b") truthy(r == nil or r.del == true, c.name) end
		-- a logout in the middle: the file has it
		a.facade:Put("handbook", "P:c", { body = ("w"):rep(5000) })
		net:advance(1)
		a.facade:Close()
		a:Logout() a:Login()
		eq(#a.facade:Get("handbook", "P:c").body, 5000)
		E().Revision.Leaf = leaf
		DEFS.glogo, DEFS.handbook = nil, nil
	end)

	it("a list signed while a long content is hashed does not say that this one is out", function()
		DEFS.handbook = { maxBytes = 6144 }
		local net = guild(1, { 1 })
		local w, leaf = net.clients[1].node.writer, E().Revision.Leaf
		local job
		E().Revision.Leaf = function(rev, yield) if yield then yield() end return leaf(rev) end
		job = coroutine.create(function() return w:Write("handbook", "P:x", { body = "long" }, nil, coroutine.yield) end)
		coroutine.resume(job)
		w:Write("handbook", "P:y", { body = "short" })
		local signing = coroutine.create(function() return w:Seal(2, false, coroutine.yield) end)
		coroutine.resume(signing)                                              -- it has begun, and waits
		while coroutine.status(job) ~= "dead" do assert(coroutine.resume(job)) end
		while coroutine.status(signing) ~= "dead" do assert(coroutine.resume(signing)) end
		E().Revision.Leaf = leaf
		truthy(w:Pending(2), "still to be signed")
		w:Seal(2)
		eq(net.clients[1].node:View("handbook", "P:x").body.body, "long")
		eq(net.clients[1].node:View("handbook", "P:y").body.body, "short")
		DEFS.handbook = nil
	end)

	it("an error in the rule of one set costs its record, and the others are shown", function()
		DEFS.contacts.expires = function(rec) if rec.bad then error("a module's own error") end return false end
		local net = guild(2, { 1 })
		local a, b = net.clients[1], net.clients[2]
		b.facade:Records("contacts") b.facade:Records("news")
		local ends = a.node.host.ends
		a.node.writer.host.ends = function() return nil end
		a.node:Write("contacts", a.guid, { bad = true })
		net:advance(60)
		truthy(b.failed, "it is told")
		a.facade:Put("news", "N:3", { text = "after it" })
		net:advance(60)
		eq((b.facade:Get("news", "N:3") or {}).text, "after it")
		a.node.writer.host.ends = ends
		DEFS.contacts.expires = nil
	end)

	it("a record of another character of its author waits until the two are known as one player, and is not refused for a month", function()
		local alt = "Player-1-0000FFFF"
		DEFS.avail = { maxBytes = 256, owner = function(rec, s) return s:SameAccount(rec.id, rec.author) end }
		DEFS.recipecat.owner = function(rec, s) return rec.char == nil or s:SameAccount(rec.char, rec.author) end
		local net = guild(2, { 1 })
		local a, b, known = net.clients[1], net.clients[2], nil
		for _, c in ipairs(net.clients) do
			c.same = function(x, y) if x == y or c == a then return true end return known end
			c.facade.host.sameAccount = c.same
			c.node.authority.host.sameAccount = c.same
			c.facade:Records("recipecat") c.facade:Records("accounts")
		end
		a.node:Write("avail", alt, { p = 1 })
		a.node:Write("recipecat", "5", { char = alt, skillLine = 5 })
		net:advance(90)
		isNil(b.facade:Get("avail", alt)) isNil(b.facade:Get("recipecat", "5"))
		known = true
		a.facade:Put("accounts", a.guid, { n = 1 })                              -- the list that says so
		net:advance(200)
		eq((b.facade:Get("avail", alt) or {}).p, 1) eq((b.facade:Get("recipecat", "5") or {}).skillLine, 5)
		-- a no that is known may change too: another list of characters, and it is asked for again
		known = false
		a.node:Write("recipecat", "6", { char = alt, skillLine = 6 })
		net:advance(90)
		isNil(b.facade:Get("recipecat", "6"))
		known = true
		a.facade:Put("accounts", a.guid, { n = 2 })
		net:advance(300)
		eq((b.facade:Get("recipecat", "6") or {}).skillLine, 6)
		DEFS.avail, DEFS.recipecat.owner = nil, nil
	end)

	it("a deletion is judged by what it deletes, when its module looks at the content", function()
		DEFS.recipes = { maxBytes = 8192, owner = function(rec) return rec.char == rec.author and rec.id == rec.char .. ":" .. tostring(rec.skillLine) end }
		local net = guild(3, { 1 })
		local a, b = net.clients[2], net.clients[3]
		local id = a.guid .. ":171"
		b.facade:Records("recipes")
		a.facade:Put("recipes", id, { char = a.guid, skillLine = 171 })
		net:advance(60)
		truthy(b.facade:Get("recipes", id))
		truthy(a.facade:Put("recipes", id, { char = a.guid, skillLine = 171, del = true }))
		net:advance(60)
		eq(b.facade:Get("recipes", id).del, true)
		DEFS.recipes = nil
	end)

	it("a bank sheet that becomes the officers' own is shown once, and deleting it deletes what is shown", function()
		local net = guild(2, { 1, 2 })
		local a, b = net.clients[1], net.clients[2]
		local id = a.guid .. ":t3"
		a.facade:Put("bank", id, { tab = 3, n = 1 })
		net:advance(60)
		a.facade:Put("bank", id, { tab = 3, n = 2, restricted = true })
		net:advance(60)
		for _, c in ipairs({ a, b }) do eq(c.facade:Get("bank", id).n, 2) eq(c.facade:Get("bank", id).restricted, true) c.facade:All() end
		net:advance(5)
		for _, c in ipairs({ a, b }) do eq(c.facade:Get("bank", id).n, 2, "whatever is looked at first") end
		a.facade:Put("bank", id, { del = true })
		net:advance(60)
		eq(b.facade:Get("bank", id).n, 1, "the members' sheet is another record")
	end)

	it("contents joined from two writers are one record: no event while nothing changes", function()
		local net = guild(3, { 1 })
		local a, b, c = net.clients[1], net.clients[2], net.clients[3]
		a.facade:Put("recipecat", "8", { one = 1 }) b.facade:Put("recipecat", "8", { two = 2 })
		net:advance(180)
		local rec = c.facade:Get("recipecat", "8")
		eq(rec.one, 1) eq(rec.two, 2)
		c.heard = {}
		c.facade:All()
		net:advance(5)
		deepEq(c.heard, {}) eq(c.facade:Get("recipecat", "8"), rec)
	end)

	it("a newer version that is named and not here yet takes nothing away: the one before stays until it comes", function()
		local net = guild(3, { 1, 2 })
		local a, b, c = net.clients[1], net.clients[2], net.clients[3]
		a.facade:Put("news", "N:5", { text = "one" }) net:advance(90)
		b.facade:Put("news", "N:5", { text = "two" }) net:advance(90)
		eq(c.facade:Get("news", "N:5").text, "two")
		c.heard = {}
		local add = c.node.ledger.AddRevision
		c.node.ledger.AddRevision = function() return nil, "unlisted" end        -- the content is lost on the way
		b.facade:Put("news", "N:5", { text = "three" }) net:advance(30)
		eq(c.facade:Get("news", "N:5").text, "two", "not nothing, and not \"one\" again") deepEq(c.heard, {})
		eq(c.facade:State("news", "N:5").missing, 1)
		c.node.ledger.AddRevision = add
		net:advance(300)
		eq(c.facade:Get("news", "N:5").text, "three") deepEq(c.heard, { "news N:5 remote" }) eq(c.what, "changed")
	end)

	it("records that wait for others of their set are shown whatever is looked at first, also at a login", function()
		local net = guild(2, { 1 })
		local a, b = net.clients[1], net.clients[2]
		DEFS.news.owner = function(rec, s)
			local n = tonumber(rec.id:match("%d+"))
			if n == 1 or (s.of or a.facade):Get("news", "N:" .. n - 1) then return true end
			return false, "wait"
		end
		for k = 1, 12 do a.facade:Put("news", "N:" .. k, { text = "after the one before" }) end
		net:advance(120)
		b.facade.host.store = { of = b.facade } b.facade.asks = nil
		b.facade.views, b.facade.leaves = {}, {}
		local n = 0
		for _ in pairs(b.facade:Records("news")) do n = n + 1 end
		eq(n, 12)
		DEFS.news.owner = nil
	end)

	it("what ends in the middle of a day goes at the hourly look", function()
		local net = guild(1, { 1 })
		local a = net.clients[1]
		DEFS.news.expires = function(rec, t) return t > rec.till end
		a.facade:Put("news", "N:1", { till = net.epoch + net.t + 600 }) a.facade:Put("news", "N:2", { till = net.epoch + net.t + 6000 })
		eq(a.facade:Prune(), 0)
		net:advance(700, 5)
		eq(a.facade:Prune(), 1) isNil(a.facade:Get("news", "N:1")) truthy(a.facade:Get("news", "N:2"))
		DEFS.news.expires = nil
	end)

	it("two records that wait for each other are shown, for who was here and for who comes later", function()
		local net = guild(3, { 1 })
		local a, b, late = net.clients[1], net.clients[2], net.clients[3]
		DEFS.news.owner = function(rec, s)      -- a sold auction needs the bid that won it, and the bid its auction
			local other = rec.id == "A" and rec.sold and "B" or rec.id == "B" and "A"
			if other and not s:Get("news", other) then return false, "wait" end
			return true
		end
		for _, c in ipairs(net.clients) do c.facade.host.store = { Get = function(_, set, id) return c.facade:Get(set, id) end, SameAccount = function() return true end } end
		late:Logout()
		a.facade:Put("news", "A", { n = 1 }) net:advance(30)
		a.facade:Put("news", "B", { n = 2 }) net:advance(30)
		a.facade:Put("news", "A", { n = 1, sold = true }) net:advance(90)
		eq(b.facade:Get("news", "A").sold, true) truthy(b.facade:Get("news", "B"))
		late:Login()
		late.facade.host.store = { Get = function(_, set, id) return late.facade:Get(set, id) end, SameAccount = function() return true end }
		late.facade:Records("news")
		net:advance(300)
		eq((late.facade:Get("news", "A") or {}).sold, true) truthy(late.facade:Get("news", "B"))
		isNil(late.facade:State("news", "A"))
		DEFS.news.owner = nil
	end)

	it("an end that depends on another record of the set is judged when all of them are there", function()
		local net = guild(2, { 1 })
		local a, b = net.clients[1], net.clients[2]
		for k = 1, 20 do a.facade:Put("news", "O:" .. k, { text = "order" }) a.facade:Put("news", "P:" .. k, { text = "part" }) end
		net:advance(120)
		DEFS.news.expires = function(rec) return rec.id:sub(1, 1) == "P" and b.facade:Get("news", "O" .. rec.id:sub(2)) == nil end
		b.facade.views, b.facade.leaves = {}, {}                              -- as at a login
		local n = 0
		for _ in pairs(b.facade:Records("news")) do n = n + 1 end
		eq(n, 40)
		-- and at the hourly look: the part goes with its order, though without it the part would not end
		DEFS.news.expires = function(rec) local order = b.facade:Get("news", "O" .. rec.id:sub(2)) return rec.id == "O:1" or rec.id == "P:1" and order ~= nil end
		eq(b.facade:Prune(), 2)
		isNil(b.facade:Get("news", "O:1")) isNil(b.facade:Get("news", "P:1"))
		DEFS.news.expires = nil
	end)

	it("what is written before the right to it is known is shown to its writer, and is no error", function()
		local net = guild(2, { 1 })
		local a, member = net.clients[2], net.roster.Member
		net.roster.Member = function() return "unknown" end
		local rec, why = a.facade:Put("recipecat", "4", { n = 4 })
		eq((rec or {}).n, 4, tostring(why)) eq((a.facade:Get("recipecat", "4") or {}).n, 4)
		net.roster.Member = member
		a.facade:All() net:advance(60)
		eq(a.facade:Get("recipecat", "4").n, 4) isNil(a.facade:State("recipecat", "4"))
		eq(net.clients[1].facade:Get("recipecat", "4").n, 4)
	end)

	it("what many see at the same moment is written by few: who hears it from another keeps quiet", function()
		DEFS.legacy = { maxBytes = 3072, settle = function(rec, held) if held == nil then return false end return held.at <= rec.at + 120 end }
		local net = guild(3, { 1 })
		local fns = {}
		for i, c in ipairs(net.clients) do
			c.facade.host.later = {}
			c.facade.host.after = function(_, fn) fns[i] = fn end
			truthy(c.facade:Put("legacy", "L:kill:1", { at = 100 + i }))
			eq(c.facade:Get("legacy", "L:kill:1").at, 100 + i, "shown here at once")
		end
		-- in an instance nothing is written, and no job is left waiting for its end: each takes another pause of its own
		local jobs, c = 0, net.clients[2]
		local job, after, wait = c.node.job, c.facade.host.after, nil
		c.node.job = function(...) jobs = jobs + 1 return job(...) end
		c.facade.host.after = function(s, fn) wait = s return after(s, fn) end
		c.held = true
		fns[2]()
		eq(jobs, 0) truthy(wait >= 60 and wait <= 300, "another pause: " .. tostring(wait))
		c.held, c.node.job = false, job
		fns[1]()
		net:advance(90)
		fns[2]() fns[3]()
		net:advance(90)
		for _, c in ipairs(net.clients) do eq(c.facade:Get("legacy", "L:kill:1").at, 101) isNil(next(c.facade.host.later)) end
		local n = 0
		for _, rev in pairs(net.clients[1].node.ledger.revs) do if rev.s == "legacy" then n = n + 1 end end
		eq(n, 1)
		DEFS.legacy = nil
	end)
end)
