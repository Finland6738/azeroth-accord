-- Engine/Wire: packets, the pace of the channels, and the byte forms of what travels (M29.1, SPEC-29 §9.1). Lua 5.1.
--
-- Two prefixes: control (questions, beacons) and data (lists and revisions), because the client counts each prefix apart: a
-- long transfer never delays a question. The unit of cost is the packet of 255 bytes. A message is at most PARTS packets: a
-- lost packet loses its message, and the next comparison finds the gap (ENG-P4).
--
-- A packet:  "3"  type letter  number of parts  [part  id id]  text
-- The version comes first, in clear: what is not 3 is dropped before anything else is read.
--
-- The text. A message may carry nearly every byte; a few are written with an escape. Every byte is moved by SHIFT first, so that the
-- ones that cost two are not the zeros, which numbers are full of. That is 1.5% more than the bytes, against the 33% of Base64 (the
-- measure B-C). Which bytes the client really loses is one of the measures of M26.6 (/accord measure
-- bytes): Wire.FORBIDDEN is the list, and Wire.Use("base64") the way back.
--
-- The host: send(prefix, text, dist, target) -> the client's result code (0 = accepted); hold() true while only what security
-- needs may go out (a fight, a boss); blocked() while nothing may, because the client lets nothing out; clock() seconds; random() in 0..1; got(type, bytes, dist, sender) a
-- whole message.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Wire = {}
Wire.__index = Wire
ns.Engine.Wire, ns.modules = Wire, ns.modules or {}
ns.modules.EngineWire = Wire

local type, pairs, ipairs, setmetatable, tonumber, tostring = type, pairs, ipairs, setmetatable, tonumber, tostring
local floor, ceil, min = math.floor, math.ceil, math.min
local byte, char, sub, gsub = string.byte, string.char, string.sub, string.gsub
local concat, tinsert, tremove = table.concat, table.insert, table.remove
local Bytes, Sets, Revision, Seal = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal
local num, read = Bytes.Number, Bytes.Read

Wire.PREFIX = { control = "AzAccord3", data = "AzAccord3d" }
Wire.LANES = { "control", "data" }   -- in this order: a question is never behind a long transfer
Wire.PACKET = 255            -- prefix and text together (M26.6 measures it)
Wire.PARTS = 6
Wire.BURST = 10              -- packets the client lets out at once on GUILD and OFFICER, for each prefix ...
Wire.REFILL = 1              -- ... and how many more a second
Wire.WHISPERS = 4            -- whispers a second: the client has no limit for them, we do
Wire.QUEUE = { control = 20, data = 60 }   -- packets waiting; over it the message is not taken
Wire.BACKOFF = 2             -- seconds that a lane rests after the client said no
Wire.NO = { [3] = true, [8] = true, [11] = true }   -- throttled, or a lockdown: the same packet goes again later
Wire.OFFLINE = 12            -- nobody of that name is here
Wire.TRIES = 3               -- of a packet that the client refuses for another reason
Wire.ASSEMBLE = 30           -- seconds for the parts of a message
Wire.OPEN = 100              -- messages half here, of everybody
Wire.OPEN_SENDER = 8
Wire.TYPES = { I = "INTRO", B = "BEACON", L = "LINES", W = "WANT", U = "UNIT", C = "CLAIM", E = "EPHEM", D = "DIRECT", Q = "WHO", R = "REVOKE" }

---------------------------------------------------------------------------------------------------------------------
-- The text
---------------------------------------------------------------------------------------------------------------------
Wire.ESCAPE = 1
Wire.FORBIDDEN = { 0, 10, 13 }
Wire.SHIFT = 97
local out, back = {}, nil
local base64, bad = false, false

-- "escape" (the default) or "base64".
function Wire.Use(form)
	base64 = form == "base64"
	local esc, code = char(Wire.ESCAPE), { [Wire.ESCAPE] = 1 }
	for i, b in ipairs(Wire.FORBIDDEN) do code[b] = i + 1 end
	out, back = {}, setmetatable({}, { __index = function() bad = true return "" end })
	for b = 0, 255 do
		local moved = (b + Wire.SHIFT) % 256
		local said = code[moved] and esc .. char(64 + code[moved]) or char(moved)
		out[char(b)], back[said] = said, char(b)
	end
end
Wire.Use("escape")

function Wire.ToText(bytes)
	if base64 then return Bytes.ToText(bytes) end
	return (gsub(bytes, ".", out))
end

-- The bytes of a text, or nil when it is not one.
function Wire.FromText(text)
	if base64 then return Bytes.FromText(text) end
	bad = false
	local bytes = gsub(text, "\1?.", back)
	if bad then return nil end
	return bytes
end

---------------------------------------------------------------------------------------------------------------------
-- Byte forms
---------------------------------------------------------------------------------------------------------------------
-- A GUID "Player-<server>-<8 hex>": 3 bytes and 4; another shape as a text, after the byte 255.
function Wire.PackGuid(guid)
	local server, id = guid:match("^Player%-(%d+)%-(%x%x%x%x%x%x%x%x)$")
	local n = server and tonumber(server)
	if n and n < 255 * 65536 and tostring(n) == server and id == id:upper() then return num(n, 3) .. num(tonumber(id, 16), 4) end
	return "\255" .. num(#guid, 1) .. guid
end
local function readGuid(s, at)
	if byte(s, at) == 255 then
		local n = byte(s, at + 1)
		if not n or at + 1 + n > #s then return nil end
		return sub(s, at + 2, at + 1 + n), at + 2 + n
	end
	local server, id = read(s, at, 3), read(s, at + 3, 4)
	if not id then return nil end
	return ("Player-%d-%08X"):format(server, id), at + 7
end
Wire.ReadGuid = readGuid

local function text(s, at, size)   -- `size` bytes as the engine's text
	if at + size - 1 > #s then return nil end
	return Bytes.ToText(sub(s, at, at + size - 1)), at + size
end

-- The ids of `_bind` and `_revoke` are "<writer>:<character>:<who says it>", and who says it is who writes: 16 bytes, not 43. The
-- length 255, which no id has, says that this form follows.
local SAID, SHORT = { _bind = true, _revoke = true }, 255
-- The id of what a player writes about themselves is the GUID of the author, or begins with it ("<GUID>:self"): then only the rest is
-- said, after this number.
local OWN = 254
local function packId(rev)
	if sub(rev.i, 1, #rev.a) == rev.a and #rev.i - #rev.a < 100 then return char(OWN, #rev.i - #rev.a) .. sub(rev.i, #rev.a + 1) end
	if SAID[rev.s] then
		local writer, guid, by = rev.i:match("^([%w+/]+):(Player%-%d+%-%x+):([%w+/]+)$")
		if writer and #writer == 12 and by == rev.w then
			local packed = Wire.PackGuid(guid)
			if readGuid(packed, 1) == guid then return char(SHORT) .. Bytes.FromText(writer) .. packed end
		end
	end
	return num(#rev.i, 1) .. rev.i
end

-- A number that is nearly always small: one byte up to 254, else 255 and three.
function Wire.Count(n) return n < 255 and char(n) or "\255" .. num(n, 3) end
function Wire.ReadCount(s, at)
	local n = byte(s, at)
	if n ~= 255 then return n, at + 1 end
	return read(s, at + 1, 3), at + 4
end

-- A revision. Flags: 1 a mark, 2 an end, 4 names, 8 its writer is `writer`, which the message says once for all.
function Wire.PackRevision(rev, writer)
	local same = writer ~= nil and rev.w == writer
	local flags = (rev.k and 1 or 0) + (rev.e and 2 or 0) + (rev.r and 4 or 0) + (same and 8 or 0)
	local o = { num(Sets.Get(rev.s).code, 1), char(flags), packId(rev), Wire.PackGuid(rev.a), same and "" or Bytes.FromText(rev.w), num(rev.t, 5), num(rev.n, 3) }
	if rev.e then o[#o + 1] = num(rev.e, 2) end
	if rev.r then
		o[#o + 1] = num(#rev.r, 1)
		for _, name in ipairs(rev.r) do o[#o + 1] = Bytes.FromText(name) end
	end
	if rev.b then o[#o + 1] = Wire.Count(#rev.b) o[#o + 1] = rev.b end
	return concat(o)
end

-- Reads one at `at`. Returns it and where the next thing starts, or nil: the bytes are not one. What it says is checked by the
-- gate. `writer`: the one of the message. Of a set that is not known here `s` is its number: who reads goes on after it.
function Wire.ReadRevision(s, at, writer)
	local set, flags, n = Sets.Name(byte(s, at)), byte(s, at + 1), byte(s, at + 2)
	if not set or not n or flags > 15 then return nil end
	local same = flags >= 8
	if same then flags = flags - 8 if not writer then return nil end end
	local rev, about, guid, rest = { s = set }, nil, nil, nil
	if n == OWN then
		local size = byte(s, at + 3)
		if not size or at + 3 + size > #s then return nil end
		rest = sub(s, at + 4, at + 3 + size)
		at = at + 4 + size
	elseif n == SHORT then
		if not SAID[rev.s] then return nil end
		about, at = text(s, at + 3, 9)
		if not about then return nil end
		guid, at = readGuid(s, at)
		if not guid then return nil end
	else
		if at + 2 + n > #s then return nil end
		rev.i = sub(s, at + 3, at + 2 + n)
		at = at + 3 + n
	end
	rev.a, at = readGuid(s, at)
	if not rev.a then return nil end
	if rest then rev.i = rev.a .. rest end
	if same then rev.w = writer
	else
		rev.w, at = text(s, at, 9)
		if not rev.w then return nil end
	end
	if about then rev.i = about .. ":" .. guid .. ":" .. rev.w end
	rev.t, rev.n = read(s, at, 5), read(s, at + 5, 3)
	if not rev.n then return nil end
	at = at + 8
	if flags % 4 >= 2 then
		rev.e = read(s, at, 2)
		if not rev.e then return nil end
		at = at + 2
	end
	if flags >= 4 then
		local count = byte(s, at)
		if not count or count == 0 or at + count * 9 > #s then return nil end
		rev.r = {}
		for i = 1, count do rev.r[i] = Bytes.ToText(sub(s, at + 1 + (i - 1) * 9, at + i * 9)) end
		at = at + 1 + count * 9
	end
	if flags % 2 == 1 then rev.k = 1
	else
		local size
		size, at = Wire.ReadCount(s, at)
		if not size or at + size - 1 > #s then return nil end
		rev.b = sub(s, at, at + size - 1)
		at = at + size
	end
	return rev, at
end

-- The head of a list: everything but its entries and its sessions.
function Wire.PackHead(seal)
	return num(seal.h, 1) .. Bytes.FromText(seal.w) .. num(seal.t, 5) .. num(seal.n, 3) .. num(seal.L.c, 2) .. Bytes.FromText(seal.g)
end
Wire.HEAD = 1 + 9 + 5 + 3 + 2 + 64
function Wire.ReadHead(s, at)
	if at + Wire.HEAD - 1 > #s then return nil end
	local shelf = byte(s, at)
	if not Sets.SHELF[shelf] then return nil end
	return { h = shelf, w = Bytes.ToText(sub(s, at + 1, at + 9)), t = read(s, at + 10, 5), n = read(s, at + 15, 3), count = read(s, at + 18, 2),
		g = Bytes.ToText(sub(s, at + 20, at + 83)) }, at + Wire.HEAD
end

---------------------------------------------------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------------------------------------------------
function Wire.New(host)
	-- the numbers of the messages begin anywhere: after a /reload they must not meet those of a message that was cut
	local self = setmetatable({ host = host, lanes = {}, open = {}, nOpen = 0, id = floor(host.random() * 8464) % 8464,
		stats = { packets = 0, bytes = 0, byType = {}, full = 0, refused = {}, received = 0, dropped = {}, lost = 0 } }, Wire)
	for lane in pairs(Wire.PREFIX) do self.lanes[lane] = { queue = {}, tokens = Wire.BURST, at = host.clock(), whispers = 1, whisperAt = host.clock(), rest = 0 } end
	return self
end

-- The letter that says how the bytes go: compressed when that is shorter.
local function squeeze(bytes)
	local U = C_EncodingUtil
	if #bytes > 60 and U and U.CompressString then
		local ok, small = pcall(U.CompressString, bytes, Enum.CompressionMethod.Deflate, Enum.CompressionLevel.OptimizeForSize)
		if ok and type(small) == "string" and #small + 4 < #bytes then return "z" .. small end
	end
	return "-" .. bytes
end
local function loosen(bytes)
	local how = sub(bytes, 1, 1)
	if how == "-" then return sub(bytes, 2) end
	if how ~= "z" then return nil end
	local ok, full = pcall(C_EncodingUtil.DecompressString, sub(bytes, 2), Enum.CompressionMethod.Deflate)
	if ok and type(full) == "string" and #full <= 65536 then return full end
	return nil
end
Wire.Squeeze, Wire.Loosen = squeeze, loosen

-- The packets of a message, or nil when it is too long. `kind`: a key of Wire.TYPES.
function Wire:Packets(kind, bytes, lane)
	local body = Wire.ToText(squeeze(bytes))
	local room = Wire.PACKET - #Wire.PREFIX[lane]
	if #body <= room - 3 then return { "3" .. kind .. "1" .. body } end
	local part = room - 6
	local n = ceil(#body / part)
	if n > Wire.PARTS then return nil end
	self.id = (self.id + 1) % 8464   -- two characters of 92
	local id = char(35 + floor(self.id / 92), 35 + self.id % 92)
	local list = {}
	for i = 1, n do list[i] = "3" .. kind .. n .. i .. id .. sub(body, (i - 1) * part + 1, i * part) end
	return list
end

-- The bytes that still fit in one message of `parts` packets, about: for who fills one.
function Wire.Room(parts, lane)
	local text = (parts or Wire.PARTS) * (Wire.PACKET - #Wire.PREFIX[lane or "data"] - 6)
	return floor(base64 and text * 3 / 4 - 1 or text * 0.975 - 1)
end

-- Puts a message in its lane. Returns true, or false and "full" or "long", or "closed": what the officers wrote stays here until their
-- channel was seen to work (OFF-07); the beacons, which show it, tell them afterwards what is missing. `key`: a waiting message with the
-- same key is taken out first (the newer one says more). `always`: security needs it, as all on OFFICER and a revocation: it goes in a fight too, and before the rest.
function Wire:Send(kind, bytes, dist, target, lane, key, always)
	always = always or dist == "OFFICER" or kind == "R"
	if kind == "U" and dist == "OFFICER" and self.host.closed and self.host.closed() then return false, "closed" end
	lane = lane or "control"
	local packets = self:Packets(kind, bytes, lane)
	if not packets then return false, "long" end
	local queue = self.lanes[lane].queue
	if key then for i = #queue, 1, -1 do if queue[i].key == key and not queue[i].started then tremove(queue, i) end end end
	local waiting = 0
	for _, m in ipairs(queue) do if m.always or not always then waiting = waiting + #m.packets - m.sent end end
	if waiting + #packets > Wire.QUEUE[lane] then self.stats.full = self.stats.full + 1 return false, "full" end
	local at = #queue + 1
	while always and at > 1 and not (queue[at - 1].always or queue[at - 1].started) do at = at - 1 end
	tinsert(queue, at, { kind = kind, packets = packets, sent = 0, dist = dist, target = target, key = key, always = always })
	return true
end

-- Packets waiting in a lane, of those that may go out now, and how many of them are no whispers.
function Wire:Waiting(lane)
	local n, open, held = 0, 0, self.host.hold()
	for _, m in ipairs(self.lanes[lane].queue) do
		local left = (m.always or not held) and #m.packets - m.sent or 0
		n, open = n + left, open + (m.dist ~= "WHISPER" and left or 0)
	end
	return n, open
end

-- Takes out every message for a player who is not here.
local function gone(self, target)
	for _, l in pairs(self.lanes) do
		for i = #l.queue, 1, -1 do
			if l.queue[i].dist == "WHISPER" and l.queue[i].target == target then tremove(l.queue, i) self.stats.lost = self.stats.lost + 1 end
		end
	end
end

local function count(self, kind, size)
	local s = self.stats
	s.packets, s.bytes = s.packets + 1, s.bytes + size
	local by = s.byType[kind]
	if not by then by = { 0, 0 } s.byType[kind] = by end
	by[1], by[2] = by[1] + 1, by[2] + size
end

-- One lane: each rests by itself when the client says no to it. `held`: only what security needs.
local function pump(self, lane, t, held)
	local host, l, went, i = self.host, self.lanes[lane], 0, 1
	l.tokens = min(Wire.BURST, l.tokens + (t - l.at) * Wire.REFILL)
	l.whispers = min(Wire.WHISPERS, l.whispers + (t - l.whisperAt) * Wire.WHISPERS)
	l.at, l.whisperAt = t, t
	if t < l.rest then return 0 end
	while l.queue[i] do
		local m = l.queue[i]
		local whisper = m.dist == "WHISPER"
		if held and not m.always or (whisper and l.whispers or l.tokens) < 1 then i = i + 1     -- the other kind may still go
		else
			local packet = m.packets[m.sent + 1]
			local code = host.send(Wire.PREFIX[lane], packet, m.dist, m.target)
			if code == 0 then
				if whisper then l.whispers = l.whispers - 1 else l.tokens = l.tokens - 1 end
				m.sent, m.started, m.tries, went = m.sent + 1, true, 0, went + 1
				count(self, m.kind, #packet + #Wire.PREFIX[lane])
				if m.sent >= #m.packets then tremove(l.queue, i) end
			else
				local key = tostring(code)
				self.stats.refused[key] = (self.stats.refused[key] or 0) + 1
				if whisper and code == Wire.OFFLINE then gone(self, m.target) i = 1
				else
					if not Wire.NO[code] then
						m.tries = (m.tries or 0) + 1
						if m.tries >= Wire.TRIES then tremove(l.queue, i) self.stats.lost = self.stats.lost + 1 end
					end
					l.rest = t + Wire.BACKOFF
					return went
				end
			end
		end
	end
	return went
end

-- Sends what the pace allows now: called a few times a second. Returns the packets that went out.
function Wire:Pump()
	local held = self.host.hold()
	if held and self.host.blocked() then return 0 end
	local t, went = self.host.clock(), 0
	for _, lane in ipairs(Wire.LANES) do went = went + pump(self, lane, t, held) end
	return went
end

-- Takes out the waiting messages that `gone(message)` says yes to.
function Wire:Drop(gone)
	for _, l in pairs(self.lanes) do for i = #l.queue, 1, -1 do if gone(l.queue[i]) then tremove(l.queue, i) end end end
end

-- Drops what waits (another guild; the guild lost).
function Wire:Clear()
	for _, l in pairs(self.lanes) do l.queue = {} end
	self.open, self.nOpen = {}, 0
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------------------------------------------------
local function drop(self, why)
	self.stats.dropped[why] = (self.stats.dropped[why] or 0) + 1
	return nil, why
end

-- A message is whole, or given up.
local function close(self, sender, key)
	local mine = self.open[sender]
	mine.by[key] = nil
	mine.n, self.nOpen = mine.n - 1, self.nOpen - 1
	if mine.n == 0 then self.open[sender] = nil end
end

local function finish(self, kind, body, dist, sender)
	local packed = Wire.FromText(body)
	local bytes = packed and loosen(packed)
	if not bytes then return drop(self, "text") end
	self.stats.received = self.stats.received + 1
	self.host.got(kind, bytes, dist, sender)
	return true
end

-- A packet of one of the two prefixes. Returns true when a message is complete.
function Wire:Receive(packet, dist, sender)
	if type(packet) ~= "string" or sub(packet, 1, 1) ~= "3" then return drop(self, "version") end
	local kind, total = sub(packet, 2, 2), tonumber(sub(packet, 3, 3))
	if not Wire.TYPES[kind] then return drop(self, "type") end
	if total == 1 then return finish(self, kind, sub(packet, 4), dist, sender) end
	local part = tonumber(sub(packet, 4, 4))
	if not total or total < 2 or total > Wire.PARTS or not part or part < 1 or part > total or #packet < 7 then return drop(self, "shape") end
	local key, text, t = kind .. dist .. sub(packet, 5, 6), sub(packet, 7), self.host.clock()
	local mine = self.open[sender]
	local m = mine and mine.by[key]
	-- the same number as another message, cut before its end: the newer one counts
	if m and (m.total ~= total or t - m.at > Wire.ASSEMBLE or (m.parts[part] and m.parts[part] ~= text)) then
		close(self, sender, key)
		drop(self, "parts")
		m = nil
	end
	if not m then
		self:Expire()
		mine = self.open[sender]
		if (mine and mine.n or 0) >= Wire.OPEN_SENDER or self.nOpen >= Wire.OPEN then return drop(self, "open") end
		if not mine then mine = { n = 0, by = {} } self.open[sender] = mine end
		mine.n, self.nOpen = mine.n + 1, self.nOpen + 1
		m = { total = total, have = 0, parts = {}, at = t }
		mine.by[key] = m
	end
	if not m.parts[part] then m.parts[part], m.have = text, m.have + 1 end
	if m.have < total then return false end
	close(self, sender, key)
	return finish(self, kind, concat(m.parts), dist, sender)
end

-- Forgets the messages whose other parts did not come.
function Wire:Expire()
	local t = self.host.clock()
	for sender, mine in pairs(self.open) do
		for key, m in pairs(mine.by) do
			if t - m.at > Wire.ASSEMBLE then
				close(self, sender, key)
				drop(self, "parts")
			end
		end
	end
end
