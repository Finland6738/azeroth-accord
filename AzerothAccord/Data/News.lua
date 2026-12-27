-- News: the guild board of announcements, the set `news` (M14.2; SPEC-18 §3, NEWS-01..NEWS-05; SPEC-10 Q57; ADR 0029).
-- Lua 5.1. ("Board" is the buy and sell board of M13: Data/Board.lua.)
--
-- An ordinary set of the guild (GUILD, with the summary kind `bt`, SPEC-18 §9.2) with three kinds of record:
--   N:<author GUID>:<n>   an announcement of a writer, written only by the character named in the id: { title, body,
--                         pin? (true), until (a day YYYYMMDD, UTC), created, edited? (times), state = open | withdrawn }
--   W                     the ranks the officers chose besides themselves: { r = { { i, n } } } (officers, NET-12). The
--                         choice lives here and not in `guildcfg`: a v0.13 client refuses an id of it that it does not know
--   X:<announcement id>   an officer removed it: { why? } (officers, NET-12). Nobody changes another's text (BUL-04)
-- Writers: the Guild Master, the officers and the chosen ranks (News.IsWriter, the one place that decides). A post that
-- arrives first hand must come from a writer of this client's roster (NEWS-01); relayed by an officer it stays valid
-- after its author lost the rank. After the first write `created` does not change and a withdrawn post stays withdrawn
-- (NEWS-03). A post disappears from every view the day after `until`, from the date (§3.4); its record goes KEEP_DAYS
-- after that day, withdrawn or removed too, so a client that was away cannot bring it back; a removal stays
-- REMOVAL_DAYS.
--
--   News.ValidRecord(rec, store)   the owner rule of the set
--   News.IsWriter(member), News.CanWrite(), News:ChosenRanks(), News:SetWriters(indexes)
--   News:List(opts)    opts = { search, sort = "newest" | "expires" | "author", desc, t }: the announcements a viewer sees,
--                      pinned first (MAX_PINNED), SHOWN at most
--   News:Get(id), News:NewCount(), News:MarkRead(id), News:MarkAllRead()
--   News:Post({ title, body, pin, days }), News:Edit(id, spec), News:Withdraw(id), News:Remove(id, why)
--                      the record written, or nil and why
-- Local data, never sent (GuildKey:Data().bulletin): { next, since, read = { [id] = rev }, notified }.
-- Switch: Core/Features.lua "bulletin" (store def `feature = "bulletin"`). Bus: NEWS_CHANGED(id).
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local News = {}
ns.News, ns.modules = News, ns.modules or {}
ns.modules.News = News

local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber
local floor, max = math.floor, math.max
local sort, concat = table.sort, table.concat
local DAY, HOUR = 86400, 3600

News.SET = "news"
News.WRITERS = "officers"     -- who writes without a choice of the officers (SPEC-10 Q57)
News.WRITERS_ID = "W"
News.TITLE_MAX = 60           -- bytes
News.BODY_MAX = 600           -- bytes
News.LINES_MAX = 12
News.WHY_MAX = 80             -- bytes
News.DAYS = 14                -- how long an announcement holds by default
News.MAX_DAYS = 60
News.MAX_OPEN = 10            -- open announcements of one account
News.MAX_PINNED = 3
News.SHOWN = 30
News.RANKS_MAX = 10
News.RANK_NAME_MAX = 32       -- bytes
News.KEEP_DAYS = 7            -- after the end of the day `until`
News.REMOVAL_DAYS = 70        -- a removal outlives every announcement it can name (MAX_DAYS + KEEP_DAYS and more)
News.FRESH_DAYS = 7           -- the first time, older announcements count as read
News.WRITES_PER_HOUR = 20
News.POST_BYTES = 1024        -- estimated sizes (Config.EstimateSize)
News.WRITERS_BYTES = 768
News.REMOVAL_BYTES = 256
News.DELAY = 1                -- seconds the changes are collected before the notices go out
News.SORTS = { "newest", "expires", "author" }

local FIELDS = { id = true, author = true, rev = true, time = true, title = true, body = true, pin = true,
	["until"] = true, created = true, edited = true, state = true }
local WRITER_FIELDS = { id = true, author = true, rev = true, time = true, r = true }
local REMOVAL_FIELDS = { id = true, author = true, rev = true, time = true, why = true }
local STATES = { open = true, withdrawn = true }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end

function News.Enabled() return ns.Features ~= nil and ns.Features.On("bulletin") end

---------------------------------------------------------------------------------------------------------------------
-- Days and texts
---------------------------------------------------------------------------------------------------------------------
local function dayNumber(day) return ns.Timeline.DayNumber(day) end
local function dayOf(t) return ns.Timeline.DayOf(t) end

-- The first second after the day `day` (UTC), or nil.
function News.DayEnd(day)
	local n = dayNumber(day)
	return n and (n + 1) * DAY or nil
end

-- A title or a reason: one line, no control characters and no "|" (SPEC-15 §4.4), trimmed.
function News.CleanLine(value)
	if type(value) ~= "string" then return "" end
	value = value:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return value
end

-- A text of several lines: the same, but the line breaks stay; no space at the end of a line, no empty line at the ends.
function News.CleanBody(value)
	if type(value) ~= "string" then return "" end
	value = value:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("\t", " "):gsub("|", " ")
	value = value:gsub("%c", function(c) return c == "\n" and c or " " end)
	value = value:gsub(" +\n", "\n"):gsub("^[ \n]+", ""):gsub("[ \n]+$", "")
	return value
end

local function lines(text)
	local n = 1
	for _ in text:gmatch("\n") do n = n + 1 end
	return n
end

local function validLine(v, limit)
	return type(v) == "string" and v ~= "" and #v <= limit and not v:find("[%c|]")
end

local function validBody(v)
	return type(v) == "string" and #v <= News.BODY_MAX and not v:find("|", 1, true)
		and not (v:gsub("\n", " ")):find("%c") and lines(v) <= News.LINES_MAX
end

---------------------------------------------------------------------------------------------------------------------
-- Ids
---------------------------------------------------------------------------------------------------------------------
-- "N" with the author's GUID and the number; "X" with the same of the announcement removed; "W". Nil for anything else.
function News.Parse(id)
	if id == News.WRITERS_ID then return "W" end
	if type(id) ~= "string" then return nil end
	local kind, author, n = "N", id:match("^N:(Player%-%d+%-%x+):([1-9]%d*)$")
	if not author then
		kind, author, n = "X", id:match("^X:N:(Player%-%d+%-%x+):([1-9]%d*)$")
	end
	if not author or #author > 40 or #n > 9 then return nil end
	return kind, author, tonumber(n)
end

function News.PostId(author, n) return "N:" .. tostring(author) .. ":" .. tostring(n) end
function News.RemovalId(postId) return "X:" .. tostring(postId) end

---------------------------------------------------------------------------------------------------------------------
-- Trust: the rules Net/Store.lua applies (NEWS-01..NEWS-05)
---------------------------------------------------------------------------------------------------------------------
local function onlyFields(rec, fields)
	for k in pairs(rec) do if not fields[k] then return false end end
	return true
end

local function validRanks(list)
	if type(list) ~= "table" then return false end
	local n, seen = 0, {}
	for k in pairs(list) do
		if type(k) ~= "number" then return false end
		n = n + 1
	end
	if n > News.RANKS_MAX then return false end
	for i = 1, n do
		local r = list[i]
		if type(r) ~= "table" then return false end
		for k in pairs(r) do if k ~= "i" and k ~= "n" then return false end end
		if not int(r.i, 1, 9) or seen[r.i] or not validLine(r.n, News.RANK_NAME_MAX) then return false end
		seen[r.i] = true
	end
	return true
end

local function validPost(rec, author)
	if not (onlyFields(rec, FIELDS) and rec.author == author) then return false end
	if not (validLine(rec.title, News.TITLE_MAX) and validBody(rec.body) and STATES[rec.state]) then return false end
	if rec.pin ~= nil and rec.pin ~= true then return false end
	local t, created, edited = rec.time, rec.created, rec.edited
	if not (type(t) == "number" and type(created) == "number" and created > 0 and created <= t) then return false end
	if edited ~= nil and not (type(edited) == "number" and edited >= created and edited <= t) then return false end
	local last, first = dayNumber(rec["until"]), dayNumber(dayOf(created))
	if not (last and first and last >= first and last - first <= News.MAX_DAYS) then return false end
	if rec.rev == 1 and rec["until"] < dayOf(t) then return false end
	return true
end

ns.Store.Define("news", {   -- the board of announcements (M14.2, SPEC-18 §3): "N:<GUID>:<n>" an announcement of a
	feature = "bulletin",                      -- writer, "W" the chosen ranks, "X:<id>" an officer's removal of one
	maxBytes = 1024,                           -- an announcement; "W" and "X:" are held smaller by News.ValidRecord
	authority = function(rec) return News.Authority(rec) end,   -- "W", "X:" (NET-12)
	authorAny = true,                          -- a choice and a removal stay valid after their officer was demoted
	writer = function(rec, member) return News.IsWriter(member) end,   -- NEWS-01
	owner = function(rec) return News.ValidRecord(rec) end,   -- NEWS-02, 04
	transition = function(held, rec) return News.Transition(held, rec) end,   -- NEWS-03: "locked"
	rate = function(rec) return News.Within(rec) end,   -- NEWS-05
	expires = function(rec, t) return News.Expired(rec, t) end,   -- 7 days after
})

function News.ValidRecord(rec)
	if type(rec) ~= "table" then return false end
	local kind, author = News.Parse(rec.id)
	local size = News.POST_BYTES
	if kind == "N" then
		if not validPost(rec, author) then return false end
	elseif kind == "W" then
		if not (onlyFields(rec, WRITER_FIELDS) and validRanks(rec.r)) then return false end
		size = News.WRITERS_BYTES
	elseif kind == "X" then
		if not (onlyFields(rec, REMOVAL_FIELDS) and (rec.why == nil or validLine(rec.why, News.WHY_MAX))) then return false end
		size = News.REMOVAL_BYTES
	else
		return false
	end
	return ns.Config.EstimateSize(rec) <= size
end

-- true for the records only officers write (NET-12).
function News.Authority(rec)
	local kind = News.Parse(type(rec) == "table" and rec.id or nil)
	return kind == "W" or kind == "X"
end

function News.Transition(held, rec)
	if News.Parse(rec.id) ~= "N" then return true end
	if type(held) ~= "table" or store().Compare(rec, held) <= 0 then return true end   -- the store keeps the one it holds
	if held.rev == 1 and rec.rev == 1 then return true end   -- the same number made on two computers: the newer one wins
	if rec.created ~= held.created then return false, "locked" end
	if held.state == "withdrawn" and rec.state ~= "withdrawn" then return false, "locked" end
	return true
end

function News.Expired(rec, t)
	local kind = News.Parse(type(rec) == "table" and rec.id or nil)
	if kind == "W" then return false end
	if kind == "X" then return (rec.time or 0) < t - News.REMOVAL_DAYS * DAY end
	if kind ~= "N" then return true end
	local last = News.DayEnd(rec["until"])
	return last == nil or last < t - News.KEEP_DAYS * DAY
end

local received, written = {}, {}   -- author -> times (received); the times this client wrote an announcement

local function recent(list, t)
	local keep = {}
	for _, at in ipairs(list or {}) do if at > t - HOUR then keep[#keep + 1] = at end end
	return keep
end

-- NEWS-05: at most WRITES_PER_HOUR revisions of announcements per author in an hour.
function News.Within(rec)
	if type(rec) ~= "table" or News.Parse(rec.id) ~= "N" then return true end
	local t, at = now(), rec.time or 0
	if at <= t - HOUR then return true end
	local list = recent(received[rec.author], t)
	received[rec.author] = list
	if #list >= News.WRITES_PER_HOUR then return false end
	list[#list + 1] = at
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Writers
---------------------------------------------------------------------------------------------------------------------
-- The ranks the officers chose ({ { i, n } }, possibly empty).
function News:ChosenRanks()
	local rec = store() and store():Get(News.SET, News.WRITERS_ID)
	if rec and News.ValidRecord(rec) then return rec.r end
	return {}
end

local function rankNames()
	local out = {}
	for _, r in ipairs(compat() and compat().Guild.Ranks() or {}) do out[r.index] = r.name end
	return out
end

-- true when a chosen rank still names the rank it was chosen for (index and name), in this client's roster.
function News:RankStillValid(r, names)
	names = names or rankNames()
	return type(r) == "table" and names[r.i] ~= nil and names[r.i]:sub(1, News.RANK_NAME_MAX) == r.n
end

-- true when `member` ({ rankIndex, officer }) writes the board: the Guild Master, an officer, or a chosen rank.
function News.IsWriter(member)
	if type(member) ~= "table" then return false end
	if member.rankIndex == 0 or member.officer == true then return true end
	if member.rankIndex == nil then return false end
	local names
	for _, r in ipairs(News:ChosenRanks()) do
		if r.i == member.rankIndex then
			names = names or rankNames()
			if News:RankStillValid(r, names) then return true end
		end
	end
	return false
end

local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end

function News.CanWrite()
	if not (News.Enabled() and inGuild() and me()) then return false end
	return officer() or News.IsWriter(store():MemberByGUID(me()))
end

---------------------------------------------------------------------------------------------------------------------
-- Local data (never sent)
---------------------------------------------------------------------------------------------------------------------
function News.Book()
	local data = News.Enabled() and inGuild() and ns.GuildKey:Data() or nil
	if not data then return nil end
	if type(data.bulletin) ~= "table" then data.bulletin = {} end
	local b = data.bulletin
	if type(b.read) ~= "table" then b.read = {} end
	if type(b.since) ~= "number" then b.since = now() end
	return b
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
local function own(guid)
	local mine = me()
	return mine ~= nil and store():SameAccount(mine, guid)
end

-- The author as the views show it: name, class, and whether it left the guild.
local function authorOf(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if e then return e.short or e.name, e.classFile, false end
	local rec = store():Get("accounts", guid)
	for _, c in ipairs(rec and rec.chars or {}) do
		if type(c) == "table" and c.guid == guid and type(c.name) == "string" then return c.name, nil, true end
	end
	return "?", nil, ns.Roster ~= nil and ns.Roster:Count() > 0
end

local function removalOf(id)
	local x = store():Get(News.SET, News.RemovalId(id))
	return x and not x.del and News.ValidRecord(x) and x or nil
end

-- The row of an announcement the viewer sees now, or nil (withdrawn, expired, or removed and none of the viewer's).
local function row(rec, t, book)
	if News.Parse(rec.id) ~= "N" or rec.del or not News.ValidRecord(rec) then return nil end
	local today = dayOf(t)
	if rec.state ~= "open" or rec["until"] < today then return nil end
	local mine, removal = own(rec.author), removalOf(rec.id)
	if removal and not (mine or officer()) then return nil end
	local name, classFile, gone = authorOf(rec.author)
	local state
	if book and not mine and not removal then
		local seen = book.read[rec.id]
		if seen == nil then
			if rec.created >= book.since - News.FRESH_DAYS * DAY then state = "new" end
		elseif seen < rec.rev then
			state = "updated"
		end
	end
	local character = rec.author == me()
	return {
		id = rec.id, rec = rec, title = rec.title, body = rec.body, author = rec.author, name = name,
		classFile = classFile, gone = gone, pin = rec.pin == true, pinned = false, created = rec.created,
		edited = rec.edited, ends = rec["until"], daysLeft = dayNumber(rec["until"]) - dayNumber(today), state = state,
		mine = mine, removed = removal ~= nil, why = removal and removal.why or nil,
		canEdit = character and not removal and News.CanWrite(),
		canWithdraw = character and not removal and News.CanWrite(),
		canRemove = not removal and officer(),
	}
end

local function newer(a, b)
	if a.created ~= b.created then return a.created > b.created end
	return a.id < b.id
end

-- Every row the viewer sees: the pinned ones marked, SHOWN at most (the pinned first, then the newest).
local function rows(t)
	local out = {}
	if not (News.Enabled() and inGuild()) then return out end
	t = t or now()
	local book = News.Book()
	for _, rec in pairs(store():Records(News.SET)) do
		local r = type(rec) == "table" and row(rec, t, book)
		if r then out[#out + 1] = r end
	end
	sort(out, newer)
	local pinned = 0
	for _, r in ipairs(out) do
		if r.pin and not r.removed and pinned < News.MAX_PINNED then
			r.pinned = true
			pinned = pinned + 1
		end
	end
	local shown, room = {}, News.SHOWN - pinned
	for _, r in ipairs(out) do
		if r.pinned then
			shown[#shown + 1] = r
		elseif room > 0 then
			shown[#shown + 1] = r
			room = room - 1
		end
	end
	return shown
end

local COMPARE = {
	newest = function(a, b)
		if a.created ~= b.created then return a.created > b.created end
		return nil
	end,
	expires = function(a, b)
		if a.ends ~= b.ends then return a.ends < b.ends end
		return nil
	end,
	author = function(a, b)
		local x, y = a.name:lower(), b.name:lower()
		if x ~= y then return x < y end
		return nil
	end,
}

-- The announcements in the chosen order, the pinned ones always on top.
function News:List(opts)
	opts = opts or {}
	local needle = type(opts.search) == "string" and opts.search ~= "" and Fold(opts.search) or nil
	local out = {}
	for _, r in ipairs(rows(opts.t)) do
		if not needle or Fold(r.title):find(needle, 1, true) or Fold(r.body):find(needle, 1, true)
			or Fold(r.name):find(needle, 1, true) then
			out[#out + 1] = r
		end
	end
	local by = COMPARE[opts.sort] or COMPARE.newest
	sort(out, function(a, b)
		if a.pinned ~= b.pinned then return a.pinned end
		local first = by(a, b)
		if first == nil then return newer(a, b) end
		if opts.desc then return not first end
		return first
	end)
	return out
end

function News:Get(id)
	if not (News.Enabled() and inGuild() and id) then return nil end
	for _, r in ipairs(rows()) do
		if r.id == id then return r end
	end
	return nil
end

function News:NewCount()
	local n = 0
	for _, r in ipairs(rows()) do if r.state then n = n + 1 end end
	return n
end

function News:MarkRead(id)
	local book = News.Book()
	local rec = book and store():Get(News.SET, id)
	if not rec or News.Parse(id) ~= "N" or (book.read[id] or 0) >= rec.rev then return false end
	book.read[id] = rec.rev
	emit("NEWS_CHANGED", id)
	return true
end

function News:MarkAllRead()
	local book = News.Book()
	if not book then return 0 end
	local n = 0
	for _, r in ipairs(rows()) do
		if r.state then
			book.read[r.id] = r.rec.rev
			n = n + 1
		end
	end
	if n > 0 then emit("NEWS_CHANGED", nil) end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
local function ready()
	if not News.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	return true
end

local function texts(title, body)
	title, body = News.CleanLine(title), News.CleanBody(body)
	if title == "" or #title > News.TITLE_MAX then return nil, "title" end
	if #body > News.BODY_MAX then return nil, "body" end
	if lines(body) > News.LINES_MAX then return nil, "lines" end
	return title, body
end

local function inRate()
	written = recent(written, now())
	return #written < News.WRITES_PER_HOUR
end

-- The open announcements of this account.
function News:OpenCount()
	local t, n = now(), 0
	local today = dayOf(t)
	for _, rec in pairs(store():Records(News.SET)) do
		if type(rec) == "table" and News.Parse(rec.id) == "N" and rec.state == "open" and own(rec.author)
			and type(rec["until"]) == "number" and rec["until"] >= today and not removalOf(rec.id) then
			n = n + 1
		end
	end
	return n
end

local function put(id, fields)
	local rec, why = store():Put(News.SET, id, fields)
	if rec then written[#written + 1] = rec.time end
	return rec, why
end

-- A new announcement of this character. Why: "off", "guild", "authority", "title", "body", "lines", "days", "limit"
-- (MAX_OPEN), "rate", or a reason of Store:Put.
function News:Post(spec)
	local ok, why = ready()
	if not ok then return nil, why end
	if not News.CanWrite() then return nil, "authority" end
	spec = type(spec) == "table" and spec or {}
	local title, body = texts(spec.title, spec.body)
	if not title then return nil, body end
	local days = spec.days == nil and News.DAYS or tonumber(spec.days)
	if not int(days, 1, News.MAX_DAYS) then return nil, "days" end
	if self:OpenCount() >= News.MAX_OPEN then return nil, "limit" end
	if not inRate() then return nil, "rate" end
	local book, mine, t = News.Book(), me(), floor(now())
	local n = tonumber(book.next) or 0
	for id in pairs(store():Records(News.SET)) do
		local kind, author, held = News.Parse(id)
		if kind == "N" and author == mine then n = max(n, held) end
	end
	n = n + 1
	local rec, failed = put(News.PostId(mine, n), { title = title, body = body, pin = spec.pin and true or nil,
		["until"] = dayOf(t + days * DAY), created = t, state = "open" })
	if rec then book.next = n end
	return rec, failed
end

-- This character's own open announcement, or nil and why ("authority", "missing").
local function editable(id)
	local ok, why = ready()
	if not ok then return nil, why end
	if not News.CanWrite() then return nil, "authority" end
	local r = News:Get(id)
	if not r then return nil, "missing" end
	if not r.canEdit then return nil, "authority" end
	if not inRate() then return nil, "rate" end
	return r
end

local function rewrite(id, change)
	local fields = store().Copy(store():Get(News.SET, id))
	fields.id, fields.author, fields.rev, fields.time = nil, nil, nil, nil
	for k, v in pairs(change) do fields[k] = v end
	if change.pin == false then fields.pin = nil end
	return put(id, fields)
end

-- Changes the title, the text, the pin and the end (`days` from today, at most MAX_DAYS after the first writing) of an
-- own announcement; what `spec` does not say stays. Why also: "missing".
function News:Edit(id, spec)
	local r, why = editable(id)
	if not r then return nil, why end
	spec = type(spec) == "table" and spec or {}
	local title, body = r.title, r.body
	if spec.title ~= nil then title = spec.title end
	if spec.body ~= nil then body = spec.body end
	title, body = texts(title, body)
	if not title then return nil, body end
	local last = r.ends
	if spec.days ~= nil then
		local days = tonumber(spec.days)
		if not int(days, 0, News.MAX_DAYS) then return nil, "days" end
		last = dayOf(now() + days * DAY)
		if dayNumber(last) - dayNumber(dayOf(r.created)) > News.MAX_DAYS then return nil, "days" end
	end
	local change = { title = title, body = body, ["until"] = last }
	if spec.pin ~= nil then change.pin = spec.pin and true or false end
	if title ~= r.title or body ~= r.body then change.edited = floor(now()) end
	return rewrite(id, change)
end

function News:Withdraw(id)
	local r, why = editable(id)
	if not r then return nil, why end
	return rewrite(id, { state = "withdrawn" })
end

-- An officer removes an announcement; the reason is shown to its author and to officers only.
function News:Remove(id, why)
	local ok, no = ready()
	if not ok then return nil, no end
	if not officer() then return nil, "authority" end
	if News.Parse(id) ~= "N" or not store():Get(News.SET, id) then return nil, "missing" end
	why = News.CleanLine(why)
	if #why > News.WHY_MAX then return nil, "why" end
	return store():Put(News.SET, News.RemovalId(id), { why = why ~= "" and why or nil })
end

-- The ranks that write besides the officers (their indexes). Why: "off", "guild", "authority", "rank".
function News:SetWriters(indexes)
	local ok, why = ready()
	if not ok then return nil, why end
	if not officer() then return nil, "authority" end
	local names, ranks, seen = rankNames(), {}, {}
	for _, i in ipairs(indexes or {}) do
		if not (int(i, 1, 9) and names[i]) then return nil, "rank" end
		if not seen[i] then
			seen[i] = true
			ranks[#ranks + 1] = { i = i, n = names[i]:sub(1, News.RANK_NAME_MAX) }
		end
	end
	sort(ranks, function(a, b) return a.i < b.i end)
	return store():Put(News.SET, News.WRITERS_ID, { r = ranks })
end

---------------------------------------------------------------------------------------------------------------------
-- Notices (SPEC-18 §3.5): once per new announcement
---------------------------------------------------------------------------------------------------------------------
local function centre()
	local N = ns.Notify
	return N and N.Enabled() and N or nil
end

-- Tells about the new announcements not told yet. Returns how many.
function News:Notices()
	if not News.Enabled() then return 0 end
	local b = News.Book()
	if not b then return 0 end
	local N, told = centre(), nil
	if N then
		told = N:Seen("news")
	else
		if type(b.notified) ~= "table" then b.notified = {} end
		told = b.notified
	end
	if not told then return 0 end
	local list = rows()
	sort(list, function(a, c) return newer(c, a) end)   -- the oldest first
	local posted = 0
	for _, r in ipairs(list) do
		if r.state == "new" and not told[r.id] then
			told[r.id] = true
			posted = posted + 1
			if N then
				N:Post("news", "new", { key = r.id, text = "NEWS_NOTE_NEW", args = { r.name, r.title }, view = "news" })
			elseif ns.addon then
				local esc = ns.Contacts and ns.Contacts.Escape or tostring
				ns.addon:Print(ns.L["NEWS_NOTE_NEW"]:format(esc(r.name), esc(r.title)))
			end
		end
	end
	return posted
end

---------------------------------------------------------------------------------------------------------------------
-- Debug and wiring
---------------------------------------------------------------------------------------------------------------------
-- Counts only (SPEC-09 §6).
function News:DebugLines()
	local posts, removals, writers = 0, 0, 0
	for id, rec in pairs(store():Records(News.SET)) do
		local kind = News.Parse(id)
		if kind == "N" then posts = posts + 1
		elseif kind == "X" then removals = removals + 1
		elseif kind == "W" and type(rec.r) == "table" then writers = #rec.r end
	end
	local reasons = {}
	for why, n in pairs(store().stats.bySet[News.SET] or {}) do reasons[#reasons + 1] = why .. " " .. n end
	sort(reasons)
	return { ("Announcements: %d record(s), %d shown (%d new), %d removal(s), %d writer rank(s); refused: %s"):format(
		posts, #rows(), self:NewCount(), removals, writers, #reasons > 0 and concat(reasons, ", ") or "none") }
end

local pending, epoch = false, 0

-- The announcements changed: after a pause the notices of the new ones go out.
function News:Changed()
	if pending or not News.Enabled() then return end
	pending = true
	local mine = epoch
	local function fire()
		if mine ~= epoch then return end
		pending = false
		News:Notices()
	end
	if not (compat() and compat().After(News.DELAY, fire)) then fire() end
end

function News:Reset() pending, epoch, received, written = false, epoch + 1, {}, {} end

if ns.Notify then
	ns.Notify:Register("news", { label = "ACT_PROVIDER_NEWS", order = 24, feature = "bulletin",
		open = function() ns.Pages.Ask("news") end,
		kinds = { { id = "new", level = "normal", off = "SET_NOTICE_NEWS_NEW", group = "NEWS_NOTICE_NEW_MANY" } } })
end

if ns.addon then
	ns.addon.News = News
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set ~= News.SET or not News.Enabled() then return end
			emit("NEWS_CHANGED", id)
			News:Changed()
		end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			News:Reset()
			if key then News:Changed() end
		end)
		-- the authors' names, and who is a writer, come with the roster
		ns.Bus:On("ROSTER_UPDATED", function() News:Changed() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not News.Enabled() then return end
			News.Book()   -- the day the board starts: older announcements count as read
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Announcements", function() return News:DebugLines() end) end
			News:Changed()
		end)
	end
end
