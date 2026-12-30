-- The records in a message of the sync engine, for the tests that ask what of a set travels: Sim:records (Tests/sim/sim.lua) and the
-- traffic of the kit (Tests/test_buildkit.lua). A record of a set never passes Transport:Send, so a counter there sees nothing.
-- `Eng`: the engine of the client that sends. `fn(set, id, size, first, author)` is called for each one: its bytes in this message, false
-- for a later slice of a content that is cut, and the GUID of who wrote it (nil in a short-lived set: there it is who sends). Not told: what a list, a claim or a question says of records that are not in it.
local named = {}   -- the name of a content -> { set, id, author }: a slice says only the name. A name is made from the content, so it is good for every client

local function find(Eng, name)
	if not named[name] then
		local node = Eng.Live.state.node
		for leaf, rev in pairs(node and node.ledger.revs or {}) do
			if Eng.Revision.Name(leaf) == name then named[name] = { rev.s, rev.i, rev.a } break end
		end
	end
	return named[name]
end

return function(Eng, kind, bytes, fn)
	local form = kind == "U" and bytes:byte(1)
	if form == 1 or form == 3 then              -- a list with contents, or contents
		local at, writer = 11, Eng.Bytes.ToText(bytes:sub(2, 10))
		if form == 1 then at, writer = Eng.Exchange.ContentsAt(bytes) end
		while at and at <= #bytes do
			local rev, nextAt = Eng.Wire.ReadRevision(bytes, at, writer)
			if not rev then error("a content that cannot be read, at byte " .. at) end
			fn(rev.s, rev.i, nextAt - at, true, rev.a)
			at = nextAt
		end
	elseif form == 4 then                       -- a slice of one content
		local what = find(Eng, Eng.Bytes.ToText(bytes:sub(7, 15)))
		if not what then error("a slice of a content that its sender does not hold") end
		fn(what[1], what[2], #bytes, bytes:byte(17) == 1, what[3])
	elseif kind == "E" then                     -- a record of a short-lived set
		local set = Eng.Sets.ByCode(bytes:byte(1))
		fn(set and set.name, bytes:sub(3, 2 + bytes:byte(2)), #bytes, true)
	end
end
