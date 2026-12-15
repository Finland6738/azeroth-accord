-- What of the officers' shelf is in a message of the new sync engine for the members' channel, or for one who is no officer (T27, ENG-S6);
-- nil: nothing. Asked about every message of every test with Tests/lib/engine_net.lua, and of the simulator's clients on the engine.
-- `officer`: is the one who gets this whisper an officer?
return function(Eng, kind, bytes, dist, officer)
	if dist == "OFFICER" then return nil end
	local W, Sets, X = Eng.Wire, Eng.Sets, Eng.Exchange
	local function contents(at)
		local writer = Eng.Bytes.ToText(bytes:sub(2, 10))
		while at and at <= #bytes do
			local rev, nextAt = W.ReadRevision(bytes, at, writer)
			if rev and Sets.Get(rev.s).shelf == "officer" then return rev.s .. " on " .. dist end
			at = nextAt
		end
	end
	if kind == "U" then
		local form = bytes:byte(1)
		if form == 1 and select(2, X.HeadOf(bytes)) == 3 or form == 2 and bytes:byte(11) == 3 or form == 4 and bytes:byte(6) == 3 then
			return "a list or a slice of the officers on " .. dist
		end
		return form == 3 and contents(11) or nil
	elseif kind == "C" then for at = 5, #bytes, 5 do if bytes:byte(at) % 16 == 3 then return "a claim of the officers" end end
	elseif kind == "L" then for at = 2 + bytes:byte(1), #bytes, 13 do if bytes:byte(at + 4) == 3 then return "a line of the officers" end end
	elseif kind == "W" then
		local at = 1
		while at <= #bytes do
			local q
			q, at = X.ReadItem(bytes, at)
			if q.shelf == 3 then return "a question of the officers" end
		end
	elseif kind == "D" and bytes:find("hand", 1, true) == 6 and not officer then return "handed to a member" end
	return nil
end
