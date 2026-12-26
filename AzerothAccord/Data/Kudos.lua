-- Kudos: a short note sent with a NEW like, kept only by the one who receives it (M14.5; SPEC-18 §6, KUD-01..KUD-04;
-- SPEC-10 Q61; ADR 0029). Lua 5.1.
--
-- The like stays the one of SPEC-07 (anonymous, irreversible, one per account). The note never travels on GUILD and is in
-- no record (BUL-03): it goes by WHISPER through the notary of the likes, who already sees the voter when it records the
-- like, so the one who receives it sees the notary as the sender, never the voter (a direct whisper would carry the
-- voter's name, given by the server). The message is KUDOS:
--
--   voter -> notary    k = "send"  { e = ledger entry id, r = note, s = true when signed, n = nonce }
--   notary -> target   k = "give"  { e, r, s = the voter's roster name only when signed, n = the notary's nonce,
--                                    l = the ledger entry, so the target holds it at once }
--   target -> notary   k = "ack"   { n, r = "ok" | "bad" }
--   notary -> voter    k = "r"     { n = the voter's nonce, r = "ok" | "offline" | "bad" | "rate" | "unknown" }
--
-- Voter    Kudos:Give(guid, note, signed) puts the note in the queue of this computer (GuildKey:Data().bulletin.kudosOut,
--          every character of the account) and gives the like; the note waits for the like's receipt "ok" (the id of the
--          ledger entry, Likes' LIKE_RESULT). Any other end of the like drops it. Then every TICK seconds it goes to a notary
--          whose client speaks M14; "offline" and "rate" try again after RETRY (any notary), for at most KEEP_DAYS after
--          the like; then it is dropped and the chat says so once.
-- Notary   checks (KUD-02, KUD-04): the entry is in its ledger and is the sender's (a pseudonym of one of its tokens or the
--          tag of one of its characters, under any salt of the ring), the note's shape, RATE per sender; finds a character
--          of the target's account online with M14 and passes the note on. It keeps nothing but the two nonces and the
--          names for ACK_WAIT seconds (in memory), never the note.
-- Target   takes a "give" only from an officer of its roster (KUD-01), one per ledger entry whose target is a character of
--          its account (KUD-03; an entry not arrived yet waits ENTRY_WAIT seconds), and keeps it in
--          GuildKey:Data().bulletin.kudos[e] = { r, s, day, at } (MAX_KEPT at most, the oldest go): only on this computer
--          and in the personal backup (Data/Backup.lua). It can delete them; it cannot answer.
-- Switch: Core/Features.lua "bulletin". Bus: KUDOS_RECEIVED(e), KUDOS_CHANGED().
local ADDON_NAME, ns = ...
ns = ns or {}
local Kudos = {}
ns.Kudos, ns.modules = Kudos, ns.modules or {}
ns.modules.Kudos = Kudos

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, random, sort = math.floor, math.random, table.sort
local DAY = 86400

Kudos.MAX = 120                   -- bytes of a note, one line (SPEC-10 Q61)
Kudos.AUTO = true                 -- the offline tests switch the delivery ticker off (Tests/lib/harness.lua)
Kudos.TICK = 15                   -- seconds between two delivery passes while notes wait
Kudos.WAIT_REPLY = 45             -- seconds without an answer of the notary before it is skipped for a while
Kudos.RETRY = 15 * 60             -- "offline" and "rate": the next try
Kudos.RETRY_SOON = 60             -- "unknown" (the notary has no salt, or not that entry yet) and no answer
Kudos.RETRY_SILENT = 300          -- a notary that did not answer is skipped this long
Kudos.KEEP_DAYS = 14              -- a note that could not be delivered after this long is dropped
Kudos.TTL = 40                    -- a KUDOS that could not leave in time is dropped (the queue stays)
Kudos.ACK_WAIT = 30               -- the notary waits this long for the target's answer, then says "offline"
Kudos.RATE = { 10, 3600 }         -- a notary passes on at most 10 notes per sender per hour
Kudos.ENTRY_WAIT = 600            -- a note whose ledger entry has not arrived waits this long (KUD-03)
Kudos.MAX_KEPT = 100              -- notes received kept on this computer
Kudos.ENTRY_PATTERN = "^%x+:Player%-%d+%-%x+$"
Kudos.RESULTS = { ok = true, offline = true, bad = true, rate = true, unknown = true }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function isGUID(v) return type(v) == "string" and #v <= 40 and v:find("^Player%-%d+%-%x+$") ~= nil end
local function L() return ns.L end

function Kudos.Enabled() return ns.Features ~= nil and ns.Features.On("bulletin") end

local state
local function resetState()
	if state then
		if state.ticker then state.ticker:Cancel() end
		for _, r in pairs(state.relays or {}) do if r.timer and r.timer.Cancel then r.timer:Cancel() end end
	end
	state = {
		inflight = {},    -- target GUID -> { name, at }
		tried = {},       -- target GUID -> { [officer name] = time until which it is skipped }
		answered = {},    -- sender name -> { start, count } (the notary's rate)
		relays = {},      -- the notary's nonce -> { from (name, or true for this client), n, to, timer }
		waiting = {},     -- notes whose ledger entry has not arrived: { { e, r, s, sender, at } }
		ticker = nil,
		stats = { queued = 0, sent = 0, replies = {}, dropped = 0, relayed = 0, refused = 0, received = 0, ignoredGive = 0,
			ignored = 0 },
	}
	Kudos.state = state
end
resetState()

---------------------------------------------------------------------------------------------------------------------
-- The note (KUD-04)
---------------------------------------------------------------------------------------------------------------------
-- One line, no control characters and no "|" (SPEC-15 §4.4), trimmed.
function Kudos.Clean(text)
	if type(text) ~= "string" then return "" end
	text = text:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return text
end

-- true when `r` is a note as it travels: 1..MAX bytes, already clean.
function Kudos.ValidNote(r)
	return type(r) == "string" and r ~= "" and #r <= Kudos.MAX and Kudos.Clean(r) == r
end

function Kudos.ValidEntryId(e)
	return type(e) == "string" and #e <= 64 and e:find(Kudos.ENTRY_PATTERN) ~= nil
end

---------------------------------------------------------------------------------------------------------------------
-- Local data (never sent): bulletin.kudosOut (the queue) and bulletin.kudos (the notes received)
---------------------------------------------------------------------------------------------------------------------
function Kudos.Book()
	local data = Kudos.Enabled() and inGuild() and ns.GuildKey:Data() or nil
	if not data then return nil end
	if type(data.bulletin) ~= "table" then data.bulletin = {} end
	local b = data.bulletin
	if type(b.kudosOut) ~= "table" then b.kudosOut = {} end
	if type(b.kudos) ~= "table" then b.kudos = {} end
	return b
end

local function nonce() return ("%08x"):format(floor(random() * 4294967295)) end

local function nameOf(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	return e and (e.short or e.name) or "?"
end

---------------------------------------------------------------------------------------------------------------------
-- The voter
---------------------------------------------------------------------------------------------------------------------
local function startTicker()
	if state.ticker or not Kudos.AUTO then return end
	state.ticker = compat().NewTicker(Kudos.TICK, function() Kudos:Flush() end)
end

-- Gives the like of this account to the account of `guid`, with `note` (optional) and `signed`. Without a note, or with
-- the switch off, it is the like of SPEC-07 alone. Returns what Likes:Give returns, or false and "note" (too long).
function Kudos:Give(guid, note, signed)
	local Lk = ns.Likes
	if not Lk then return false, "guild" end
	note = Kudos.Clean(note)
	if note == "" or not Kudos.Enabled() or demo() then return Lk:Give(guid) end
	if #note > Kudos.MAX then return false, "note" end
	-- only with a new like (SPEC-10 Q61): a like already given has no button any more
	local st = Lk:StateOf(guid)
	if st ~= "can" then return false, st end
	local book = Kudos.Book()
	if not book then return Lk:Give(guid) end
	book.kudosOut[guid] = { r = note, s = signed == true or nil, n = nonce(), at = now() }
	local ok, why = Lk:Give(guid)
	if not ok then
		book.kudosOut[guid] = nil
		return false, why
	end
	state.stats.queued = state.stats.queued + 1
	emit("KUDOS_CHANGED")
	return true
end

-- The notes waiting: a list of { target, r, s, e (once the like has its receipt), at }.
function Kudos:Outgoing()
	local out = {}
	local book = Kudos.Book()
	for g, q in pairs(book and book.kudosOut or {}) do
		out[#out + 1] = { target = g, r = q.r, s = q.s, e = q.e, at = q.at }
	end
	sort(out, function(a, b) return a.target < b.target end)
	return out
end

-- A kudos still waiting for a character that is gone is not sent any more (#886). The notes received stay, as the likes given do.
function Kudos:Forget()
	local book, D = Kudos.Book(), ns.Departed
	if not (book and D) then return end
	local gone = {}
	for guid, q in pairs(book.kudosOut) do
		if D:Erased(guid, type(q) == "table" and q.at or nil) then gone[#gone + 1] = guid end
	end
	for _, guid in ipairs(gone) do book.kudosOut[guid], state.inflight[guid], state.tried[guid] = nil, nil, nil end
	if #gone > 0 then emit("KUDOS_CHANGED") end
end

local function drop(target, why)
	local book = Kudos.Book()
	local q = book and book.kudosOut[target]
	if not q then return end
	book.kudosOut[target] = nil
	state.inflight[target], state.tried[target] = nil, nil
	if why == "bad" or why == "old" then
		state.stats.dropped = state.stats.dropped + 1
		if ns.addon then ns.addon:Print(L()[why == "bad" and "KUDOS_REFUSED" or "KUDOS_UNDELIVERED"]:format(nameOf(target))) end
	end
	emit("KUDOS_CHANGED")
end

-- The like of a note in the queue has its receipt (LIKE_RESULT).
function Kudos:OnLikeResult(target, result, entryId)
	local book = Kudos.Book()
	local q = book and book.kudosOut[target]
	if not q then return end
	if result == "ok" and Kudos.ValidEntryId(entryId) then
		q.e = entryId
		q.next = nil
		self:Flush()
		startTicker()
	elseif result == "ok" or result == "dup" or result == "self" or result == "target" or result == "conflict" then
		-- "dup": the like was already given (from another computer): no note without a new like
		drop(target, nil)
	end
end

-- Only the officers whose client speaks M14 pass a note on (a v0.13 notary does not know KUDOS).
local function speaksBulletin(peer) return peer.bulletin == true end

-- Delivers the notes whose like has its receipt. Returns the number of notes handed to a notary.
function Kudos:Flush()
	local book = Kudos.Book()
	if not book or not next(book.kudosOut) then
		if state.ticker then state.ticker:Cancel() state.ticker = nil end
		return 0
	end
	if demo() then return 0 end
	local mine, t, n = me(), now(), 0
	local targets = {}
	for g in pairs(book.kudosOut) do targets[#targets + 1] = g end
	sort(targets)
	for _, target in ipairs(targets) do
		local q = book.kudosOut[target]
		if type(q) ~= "table" or type(q.at) ~= "number" or not Kudos.ValidNote(q.r) then
			book.kudosOut[target] = nil
		elseif t - q.at > Kudos.KEEP_DAYS * DAY then
			drop(target, "old")
		elseif q.e and t >= (q.next or 0) then
			local fly = state.inflight[target]
			if fly and t - fly.at >= Kudos.WAIT_REPLY then
				state.tried[target] = state.tried[target] or {}
				state.tried[target][fly.name] = t + Kudos.RETRY_SILENT
				state.inflight[target], fly = nil, nil
				q.next = t + Kudos.RETRY_SOON
			end
			if not fly and t >= (q.next or 0) then
				local exclude = {}
				for name, untilT in pairs(state.tried[target] or {}) do if t < untilT then exclude[name] = true end end
				local notary = ns.Notary and ns.Notary:Choose(mine, exclude, speaksBulletin)
				local msg = { t = "KUDOS", k = "send", e = q.e, r = q.r, s = q.s, n = q.n }
				if notary == "self" then
					state.inflight[target] = { name = true, at = t }
					n = n + 1
					Kudos:Relay(msg, nil)
				elseif notary then
					local item = ns.Transport and ns.Transport:Send("WHISPER", msg,
						{ target = notary, ttl = Kudos.TTL, key = "KUDOS|" .. target })
					if item then
						state.inflight[target] = { name = notary, at = t }
						state.stats.sent = state.stats.sent + 1
						n = n + 1
					end
				end
			end
		end
	end
	return n
end

-- The notary's answer about the note with the nonce `n` (from `sender`, nil for this client's own relay).
local function onReply(n, result, sender)
	local book = Kudos.Book()
	if not book or not Kudos.RESULTS[result] then state.stats.ignored = state.stats.ignored + 1 return end
	local target
	for g, q in pairs(book.kudosOut) do if q.n == n then target = g end end
	if not target then state.stats.ignored = state.stats.ignored + 1 return end
	local r = state.stats.replies
	r[result] = (r[result] or 0) + 1
	local q = book.kudosOut[target]
	state.inflight[target] = nil
	if result == "ok" then
		drop(target, nil)
	elseif result == "bad" then
		drop(target, "bad")
	else
		q.next = now() + ((result == "offline" or result == "rate") and Kudos.RETRY or Kudos.RETRY_SOON)
		if result == "unknown" and sender then
			state.tried[target] = state.tried[target] or {}
			state.tried[target][sender] = now() + Kudos.RETRY_SOON
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The notary (KUD-02, KUD-04)
---------------------------------------------------------------------------------------------------------------------
local function withinRate(sender)
	local t = now()
	local w = state.answered[sender]
	if not w or t - w.start >= Kudos.RATE[2] then
		w = { start = t, count = 0 }
		state.answered[sender] = w
	end
	w.count = w.count + 1
	return w.count <= Kudos.RATE[1]
end

-- true when the ledger entry `rec` is the like of `voter` (GUID): a pseudonym of one of its account's tokens, or the tag
-- of one of its characters, under any salt of the ring.
function Kudos.IsVoterOf(rec, voter)
	local N, Lk, S = ns.Notary, ns.Likes, store()
	if not (N and Lk and S and type(rec) == "table") then return false end
	local chars = Lk:AccountChars(voter)
	local tokens = Lk.TokensOf(chars)
	for _, s in ipairs(N:Salts()) do
		for _, tok in ipairs(tokens) do if Lk.Pseudonym(s.raw, tok) == rec.pseudonym then return true end end
		if rec.tag then
			for _, g in ipairs(chars) do if Lk.Tag(s.raw, g) == rec.tag then return true end end
		end
	end
	return false
end

-- The character of the account of `target` that can take a note now: "self" (this client), or the name of a peer heard
-- recently whose client speaks M14, or nil.
local function reachable(target)
	local Lk = ns.Likes
	local chars = {}
	for _, g in ipairs(Lk and Lk:AccountChars(target) or { target }) do chars[g] = true end
	if chars[me()] then return "self" end
	local best
	for name, p in pairs(ns.Sync and ns.Sync:Peers() or {}) do
		if p.bulletin and chars[p.guid] and (not best or name < best) then best = name end
	end
	return best
end

-- Checks a "send" and passes the note on. `sender` = the voter's name, nil when this client is the voter. Returns the
-- result when it is known at once (anything but "ok": the answer of the target comes later).
function Kudos:Relay(msg, sender)
	local function answer(result)
		if result ~= "ok" then state.stats.refused = state.stats.refused + 1 end
		if sender == nil then onReply(msg.n, result, nil)
		elseif ns.Transport then
			ns.Transport:Send("WHISPER", { t = "KUDOS", k = "r", n = msg.n, r = result }, { target = sender, ttl = Kudos.TTL })
		end
		return result
	end
	local N, S = ns.Notary, store()
	if not (N and N:CanNotarize()) then return answer("unknown") end
	local voter
	if sender == nil then voter = me()
	else
		local member = S:Member(sender)
		voter = member and member.guid
	end
	if not isGUID(voter) then return answer("bad") end
	if sender ~= nil and not withinRate(sender) then return answer("rate") end
	if not (Kudos.ValidNote(msg.r) and Kudos.ValidEntryId(msg.e)) or (msg.s ~= nil and msg.s ~= true) then
		return answer("bad")
	end
	local rec = S:Get("likes", msg.e)
	if not rec then return answer("unknown") end
	if not Kudos.IsVoterOf(rec, voter) then return answer("bad") end   -- KUD-02
	local to = reachable(rec.target)
	if not to then return answer("offline") end
	local n2 = nonce()
	local give = { t = "KUDOS", k = "give", e = msg.e, r = msg.r, s = msg.s and nameOf(voter) or nil, n = n2, l = rec }
	state.stats.relayed = state.stats.relayed + 1
	if to == "self" then
		state.relays[n2] = { from = sender or true, n = msg.n, to = true }
		Kudos:Take(give, nil)
		return nil
	end
	local item = ns.Transport and ns.Transport:Send("WHISPER", give, { target = to, ttl = Kudos.TTL })
	if not item then return answer("offline") end
	local relay = { from = sender or true, n = msg.n, to = to }
	relay.timer = compat().NewTimer(Kudos.ACK_WAIT, function()
		if state.relays[n2] == relay then
			state.relays[n2] = nil
			answer("offline")
		end
	end)
	state.relays[n2] = relay
	return nil
end

-- The same player: the server may spell a sender's name in another way than the roster.
local function same(a, b)
	if a == b then return true end
	local x, y = store():Member(a), store():Member(b)
	return x ~= nil and y ~= nil and x.guid ~= nil and x.guid == y.guid
end

-- The target's answer (k = "ack") to the relay with the notary's nonce `n2`.
local function onAck(msg, sender)
	local relay = type(msg.n) == "string" and state.relays[msg.n]
	if not relay or (relay.to ~= true and not same(relay.to, sender)) then state.stats.ignored = state.stats.ignored + 1 return end
	state.relays[msg.n] = nil
	if relay.timer and relay.timer.Cancel then relay.timer:Cancel() end
	local result = msg.r == "bad" and "bad" or "ok"
	if relay.from == true then onReply(relay.n, result, nil)
	elseif ns.Transport then
		ns.Transport:Send("WHISPER", { t = "KUDOS", k = "r", n = relay.n, r = result }, { target = relay.from, ttl = Kudos.TTL })
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The target (KUD-01, KUD-03, KUD-04)
---------------------------------------------------------------------------------------------------------------------
local function keep(book, e, r, s)
	book.kudos[e] = { r = r, s = s, day = compat().ServerDay(), at = now() }
	-- MAX_KEPT at most: the oldest go
	local list = {}
	for id, k in pairs(book.kudos) do list[#list + 1] = { id = id, at = type(k) == "table" and k.at or 0 } end
	if #list > Kudos.MAX_KEPT then
		sort(list, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.id < b.id end)
		for i = 1, #list - Kudos.MAX_KEPT do book.kudos[list[i].id] = nil end
	end
	state.stats.received = state.stats.received + 1
	emit("KUDOS_RECEIVED", e)
	emit("KUDOS_CHANGED")
	Kudos:Notice(e)
end

-- Files a note whose entry is held: "ok" (kept, or already held), "bad" (the entry is not for this account).
local function file(book, e, r, s)
	local rec = store():Get("likes", e)
	if not rec then return nil end
	if not (ns.Likes and ns.Likes:StateOf(rec.target) == "self") then return "bad" end
	if book.kudos[e] then return "ok" end   -- one per like (KUD-03)
	keep(book, e, r, s)
	return "ok"
end

-- A "give" from the notary `sender` (nil: this client relayed it to itself).
function Kudos:Take(msg, sender)
	local book = Kudos.Book()
	if not book then return end
	local function ack(result)
		if sender == nil then onAck({ n = msg.n, r = result }, nil)
		elseif ns.Transport then
			ns.Transport:Send("WHISPER", { t = "KUDOS", k = "ack", n = type(msg.n) == "string" and msg.n:sub(1, 16) or nil, r = result },
				{ target = sender, ttl = Kudos.TTL })
		end
	end
	if sender ~= nil then
		local member = store():Member(sender)
		if not (member and member.officer) then state.stats.ignoredGive = state.stats.ignoredGive + 1 return end   -- KUD-01
	end
	local signer = msg.s
	local signed = type(signer) == "string" and #signer <= 48 and ns.Roster and ns.Roster:ByName(signer)
	-- as the game says now (#685): the list may be behind, in both directions
	if signed and signed.guid then signed = ns.Roster:Member(signed.guid)
	elseif type(signer) == "string" and #signer <= 48 then signed = store():Member(signer) end
	if signer ~= nil and not signed then
		return ack("bad")
	end
	if not (Kudos.ValidNote(msg.r) and Kudos.ValidEntryId(msg.e)) then return ack("bad") end
	-- the ledger entry rides along: it is checked like any record
	if sender ~= nil and type(msg.l) == "table" then store():Receive("likes", { msg.l }, sender, "WHISPER") end
	local result = file(book, msg.e, msg.r, signer)
	if not result then
		-- the entry has not arrived yet: the note waits for it (KUD-03)
		local list = state.waiting
		list[#list + 1] = { e = msg.e, r = msg.r, s = signer, at = compat().Now() }
		while #list > 20 do table.remove(list, 1) end
		result = "ok"
	end
	ack(result)
end

-- The notes that waited for their entry are filed again (STORE_CHANGED "likes"). Returns how many were kept.
function Kudos:RetryWaiting()
	local book = Kudos.Book()
	if not book or #state.waiting == 0 then return 0 end
	local keepList, n, t = {}, 0, compat().Now()
	for _, w in ipairs(state.waiting) do
		if t - w.at <= Kudos.ENTRY_WAIT then
			local result = file(book, w.e, w.r, w.s)
			if result == "ok" then n = n + 1 elseif result == nil then keepList[#keepList + 1] = w end
		end
	end
	state.waiting = keepList
	return n
end

-- The notes received, newest first: { e, r, s (the signed name, or nil), day, at }.
function Kudos:Received()
	local out = {}
	local book = Kudos.Book()
	for e, k in pairs(book and book.kudos or {}) do
		if type(k) == "table" and type(k.r) == "string" then
			out[#out + 1] = { e = e, r = k.r, s = type(k.s) == "string" and k.s or nil, day = k.day, at = k.at or 0 }
		end
	end
	sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.e < b.e end)
	return out
end

function Kudos:Count()
	local n = 0
	local book = Kudos.Book()
	for _ in pairs(book and book.kudos or {}) do n = n + 1 end
	return n
end

function Kudos:Delete(e)
	local book = Kudos.Book()
	if not (book and book.kudos[e]) then return false end
	book.kudos[e] = nil
	emit("KUDOS_CHANGED")
	return true
end

function Kudos:DeleteAll()
	local book = Kudos.Book()
	if not (book and next(book.kudos)) then return false end
	book.kudos = {}
	emit("KUDOS_CHANGED")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The notice (SPEC-18 §6.4)
---------------------------------------------------------------------------------------------------------------------
-- The locale key and the arguments of the notice of a note received ({ r, s }).
function Kudos.NoticeText(k)
	if k.s then return "KUDOS_NOTE_GOT_SIGNED", { k.s, k.r } end
	return "KUDOS_NOTE_GOT", { k.r }
end

function Kudos:Notice(e)
	local book = Kudos.Book()
	local k = book and book.kudos[e]
	if not k then return nil end
	local N = ns.Notify
	local text, args = Kudos.NoticeText(k)
	if N and N.Enabled() then
		return N:Post("kudos", "got", { key = "got:" .. e, text = text, args = args, view = "kudos" })
	elseif ns.addon then
		ns.addon:Print(L()[text]:format(unpack(args)))
	end
	return nil
end

if ns.Notify then
	ns.Notify:Register("kudos", { label = "VIEW_KUDOS", order = 27, feature = "bulletin",
		open = function() if ns.KudosView then ns.KudosView:Open() end end,
		kinds = { { id = "got", level = "normal", off = "SET_NOTICE_KUDOS", group = "KUDOS_NOTICE_MANY" } } })
end

---------------------------------------------------------------------------------------------------------------------
-- Messages, debug, wiring
---------------------------------------------------------------------------------------------------------------------
function Kudos:OnMessage(msg, sender, dist)
	if type(msg) ~= "table" or msg.t ~= "KUDOS" then return end
	-- never on GUILD (BUL-03): a note that came any other way is ignored
	if dist ~= "WHISPER" or not (Kudos.Enabled() and inGuild()) then state.stats.ignored = state.stats.ignored + 1 return end
	if msg.k == "send" then
		if not officer() then state.stats.ignored = state.stats.ignored + 1 return end
		self:Relay(msg, sender)
	elseif msg.k == "give" then
		self:Take(msg, sender)
	elseif msg.k == "ack" then
		onAck(msg, sender)
	elseif msg.k == "r" then
		local member = store():Member(sender)
		if not (member and member.officer) then state.stats.ignored = state.stats.ignored + 1 return end
		onReply(msg.n, msg.r, sender)
	else
		state.stats.ignored = state.stats.ignored + 1
	end
end

-- Counts only (SPEC-09 §6): never names, GUIDs, notes or pseudonyms.
function Kudos:DebugLines()
	local s = state.stats
	local book = Kudos.Book()
	local queued, ready = 0, 0
	for _, q in pairs(book and book.kudosOut or {}) do
		queued = queued + 1
		if type(q) == "table" and q.e then ready = ready + 1 end
	end
	local replies = {}
	for r, n in pairs(s.replies) do replies[#replies + 1] = r .. " " .. n end
	sort(replies)
	local relays = 0
	for _ in pairs(state.relays) do relays = relays + 1 end
	return {
		("Kudos: %d queued (%d with their like), %d sent, replies %s, %d dropped; %d received here"):format(queued, ready,
			s.sent, #replies > 0 and table.concat(replies, ", ") or "none", s.dropped, self:Count()),
		("  as notary: passed on %d, refused %d, %d waiting for an answer; as target: kept %d, give ignored %d; ignored %d"):format(
			s.relayed, s.refused, relays, s.received, s.ignoredGive, s.ignored),
	}
end

function Kudos:Start()
	if not Kudos.AUTO then return false end
	local b = Kudos.Book()
	if b and next(b.kudosOut) then startTicker() end
	return true
end

function Kudos:Reset() resetState() end

if ns.Codec then ns.Codec:RegisterType("KUDOS", { k = "string" }) end

if ns.addon then
	ns.addon.Kudos = Kudos
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) == "table" and msg.t == "KUDOS" then Kudos:OnMessage(msg, sender, dist) end
		end)
		ns.Bus:On("LIKE_RESULT", function(target, result, entryId)
			if Kudos.Enabled() then Kudos:OnLikeResult(target, result, entryId) end
		end)
		ns.Bus:On("STORE_CHANGED", function(set)
			if set == "likes" and Kudos.Enabled() then Kudos:RetryWaiting() end
		end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			Kudos:Reset()
			if key then Kudos:Start() end
		end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not Kudos.Enabled() then return end
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Kudos", function() return Kudos:DebugLines() end) end
			Kudos:Start()
		end)
	end
end
