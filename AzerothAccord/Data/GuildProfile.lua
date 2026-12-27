-- GuildProfile: the guild's public profile, the set `gprofile` (M20.2; SPEC-25 §3-§5, DIS-01, DIS-04, DIS-05; ADR 0035;
-- SPEC-10 Q141, Q142, Q146, Q149, Q151, Q155-Q157). Lua 5.1.
-- The model and the validation are adapted from Azeroth Guild Finder (Data/Listing.lua, its SPEC-03 §2-§3 and §6, and
-- ADR 0023 for Discord), same owner, GPL-3.0 (ADR 0018): the same short field names, the summary and the detail of a
-- Guild Finder listing in one record.
--
-- One record per guild, id "profile", written only by the Guild Master and the officers (NET-12, `authorAny`, as
-- `guildcfg`) and synced INSIDE the guild like every set, with a summary kind of its own (`gp`, Net/Sync.lua). Nothing of
-- it leaves the guild in M20.2: the answer to a player outside the guild (GPROF) comes in M20.4, built by GuildProfile.Answer.
--
--   part          bit  fields                             default (Q142)
--   identity        1  sub, emb, bg                       on, cannot be switched off
--   about           2  desc, lang1, lang                  on
--   activity        4  pace, tags, days, t0, t1           on
--   recruitment     8  rec, want, newb                    on
--   requirements   16  minL, minI, note                   on
--   contact        32  disc (the invite code only)        off
--   members        64  the 7-day statistics (Data/GuildStats.lua), computed by who answers, never in the record   off
--   raids         128  the raid progress (Data/RaidProgress.lua, #399), computed by who answers, never in the record  on
--   numbers       256  the guild's activity numbers (Data/GuildActivity.lua, #400), computed by who answers           on
-- `lang1` is no longer chosen (#395): the editor writes the lowest language of `lang` there, so that a client up to 0.23
-- still reads the record. A client up to 0.23 knows neither the languages after the ninth (#406) nor the parts 128 and
-- 256: inside the guild it keeps the previous revision until it updates, as for `bg` (SPEC-10 Q230, Q247).
-- Service fields: on (published, false until an officer publishes), pub (the mask of the parts switched on), first (the
-- first publication: "Listed since", kept for ever), upd (the last change of the content), v (the format, 1). `apps` is
-- reserved for M22 (applications): known already, so a client of this version accepts M22's records, never public here.
-- A field this version does not know makes the record invalid, like every set; the public answer is COPIED from the
-- closed list of the parts switched on (GuildProfile.Public), never a copy of the record with fields taken out (DIS-01).
--
--   GuildProfile.Enabled()                   the switch `discovery` (Core/Features.lua)
--   GuildProfile.Sanitize(raw [, opts])      -> clean, issues: only the known fields that passed (Guild Finder's rules)
--   GuildProfile.ValidRecord(rec)            the owner rule of the set: the known fields, already clean, within BYTES
--   GuildProfile.Within(rec)                 at most PER_HOUR revisions of an author an hour (Q155)
--   GuildProfile.Missing(rec)                the checklist of a publication: the keys still missing
--   GuildProfile.Public(rec)                 the parts switched on, copied from the closed list; nil when not published
--   GuildProfile.Answer(rec, stats)          { p, h, at, st } for the answer of M20.4, or nil (the answer is `none`)
--   GuildProfile.Print(p)                    the fingerprint of a public profile (8 hex characters)
--   GuildProfile:CanWrite(), :Get(), :Save(fields, baseRev), :Publish(on), :SetPart(key, on)
--   GuildProfile:Commit(fields, baseRev, { pub, on })   the editor's Publish and Save changes in one revision (M20.3)
-- Switch: Features.On("discovery"), off until M20.6. Off: the record is neither written, accepted nor sent. Demo mode
-- writes nothing.
-- Bus: GPROFILE_CHANGED() the record changed (a local write or one received).
local ADDON_NAME, ns = ...
ns = ns or {}
local GP = {}
ns.GuildProfile, ns.modules = GP, ns.modules or {}
ns.modules.GuildProfile = GP

local type, pairs, ipairs, tostring, next, rawget = type, pairs, ipairs, tostring, next, rawget
local floor, ceil, huge = math.floor, math.ceil, math.huge
local find, sub, gsub, rep, lower, format = string.find, string.sub, string.gsub, string.rep, string.lower, string.format
local sort, concat = table.sort, table.concat
local HOUR = 3600

GP.SET = "gprofile"
GP.ID = "profile"
GP.VERSION = 1
GP.BYTES = 2560                -- Config.EstimateSize of the record (SPEC-25 §3.3, Q158); Net/Store.lua refuses a bigger one
GP.PER_HOUR = 20               -- revisions of one author an hour (Q155)
GP.STATS_MIN = 5               -- fewer active characters: the statistics never leave (SPEC-25 §3.4)

-- Limits of Guild Finder's SPEC-03 (characters count as UTF-8 characters, not bytes).
GP.LIMITS = {
	SUB = 60, DESC = 500, DESC_LINES = 12, DESC_MIN = 30, NOTE = 120, WANT = 30, MIN_ILVL = 999,
	DISCORD_MIN = 2, DISCORD_MAX = 32, EPOCH = 4102444800,   -- 2100-01-01
	FALLBACK_MAX_LEVEL = 60,
	BG = 255,   -- the banner index (M20.7, Guild Finder's LIM.BG): any 1..255 is kept, an unknown one draws the default
}
local LIM = GP.LIMITS

-- The parts, in the order the editor and the panel show them. `fields` is the closed list of what each part makes public.
GP.PARTS = {
	{ key = "identity", bit = 1, fields = { "sub", "emb", "bg" } },
	{ key = "about", bit = 2, fields = { "desc", "lang1", "lang" } },
	{ key = "activity", bit = 4, fields = { "pace", "tags", "days", "t0", "t1" } },
	{ key = "recruitment", bit = 8, fields = { "rec", "want", "newb" } },
	{ key = "requirements", bit = 16, fields = { "minL", "minI", "note" } },
	{ key = "contact", bit = 32, fields = { "disc" } },
	{ key = "members", bit = 64, fields = {} },
	{ key = "raids", bit = 128, fields = {} },
	{ key = "numbers", bit = 256, fields = {} },
}
GP.PART_MASK = 511
GP.IDENTITY = 1
GP.DEFAULT_PUB = 1 + 2 + 4 + 8 + 16 + 128 + 256   -- Q142: Contact and Members off until an officer switches them on;
                                                   -- the raid progress and the numbers on (#399, #400, Q247)
local PART = {}
for _, p in ipairs(GP.PARTS) do PART[p.key] = p end

-- What an officer writes (the content), and the service fields; with id, author, rev and time, nothing else is valid.
GP.CONTENT = { "sub", "emb", "bg", "desc", "lang1", "lang", "pace", "tags", "days", "t0", "t1", "rec", "want", "newb", "minL",
	"minI", "note", "disc" }
GP.SERVICE = { "on", "pub", "first", "upd", "v", "apps" }
GP.PUBLIC_SERVICE = { "first", "upd", "v" }   -- the service fields the answer carries ("Listed since", "Updated")
local KNOWN = { id = true, author = true, rev = true, time = true }
for _, f in ipairs(GP.CONTENT) do KNOWN[f] = true end
for _, f in ipairs(GP.SERVICE) do KNOWN[f] = true end

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function enums() return ns.ProfileEnums end
local function utf8Len(s) return ns.Normalize.Utf8Len(s) end
local function utf8Sub(s, i, j) return ns.Normalize.Utf8Sub(s, i, j) end

function GP.Enabled() return ns.Features ~= nil and ns.Features.On("discovery") end

---------------------------------------------------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------------------------------------------------
local function isInt(v) return type(v) == "number" and v == v and v ~= huge and v ~= -huge and v == floor(v) end
local function intIn(v, lo, hi) return isInt(v) and v >= lo and v <= hi end
local function issue(issues, field, why) issues[#issues + 1] = field .. ": " .. why end
local function hasBit(mask, bit) return floor(mask / bit) % 2 == 1 end

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end

local function same(a, b)
	if type(a) ~= type(b) then return false end
	if type(a) ~= "table" then return a == b end
	for k, x in pairs(a) do if not same(x, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
GP.Same = same

local function maxLevel(opts)
	if opts and isInt(opts.maxLevel) and opts.maxLevel >= 1 then return opts.maxLevel end
	local C = compat()
	local v = C and C.Player and C.Player.MaxLevel and C.Player.MaxLevel()
	if isInt(v) and v >= 1 then return v end
	return LIM.FALLBACK_MAX_LEVEL
end

---------------------------------------------------------------------------------------------------------------------
-- Text (Guild Finder's SPEC-03 §6): control characters out (but "\n" in the description), `|` always doubled (no colour,
-- link or texture can be built), trimmed, cut to the length in characters (and to the lines). Idempotent.
---------------------------------------------------------------------------------------------------------------------
local function trim(s) return (gsub(gsub(s, "^%s+", ""), "%s+$", "")) end

local function stripControls(s, keepNewline)
	if keepNewline then
		s = gsub(s, "\r\n", "\n")
		s = gsub(s, "[%z\1-\9\11-\31\127]", "")
	else
		s = gsub(s, "[%z\1-\31\127]", "")
	end
	return (gsub(s, "\194[\128-\159]", ""))   -- C1 controls (U+0080-U+009F)
end
GP.StripControls = stripControls   -- the editor cuts what is typed with the same rule (M20.3)

local function escapePipes(s)
	return (gsub(s, "|+", function(run) return rep("|", ceil(#run / 2) * 2) end))
end

-- An odd run of pipes at the end (a cut escape) loses its last pipe.
local function fixTail(s)
	local run = s:match("(|+)$")
	if run and #run % 2 == 1 then return sub(s, 1, #s - 1) end
	return s
end

function GP.CleanText(s, max, multiline, maxLines)
	if type(s) ~= "string" then return nil end
	s = stripControls(s, multiline)
	if multiline then
		local lines, n = {}, 0
		for line in (s .. "\n"):gmatch("(.-)\n") do
			n = n + 1
			if n > (maxLines or LIM.DESC_LINES) then break end
			lines[n] = line
		end
		s = concat(lines, "\n")
	end
	s = escapePipes(trim(s))
	if utf8Len(s) > max then s = trim(fixTail(utf8Sub(s, 1, max))) end
	return s
end

local function textField(out, raw, field, max, issues, multiline)
	local v = raw[field]
	if v == nil then return end
	if type(v) ~= "string" then issue(issues, field, "not a string") return end
	local clean = GP.CleanText(v, max, multiline)
	if clean ~= v then issue(issues, field, "text cleaned") end
	if clean ~= "" then out[field] = clean end
end

local function intField(out, raw, field, lo, hi, issues)
	local v = raw[field]
	if v == nil then return end
	if intIn(v, lo, hi) then out[field] = v else issue(issues, field, "out of range or not an integer") end
end

local function boolField(out, raw, field, issues)
	local v = raw[field]
	if v == nil then return end
	if type(v) == "boolean" then out[field] = v else issue(issues, field, "not a boolean") end
end

local function epochField(out, raw, field, issues) intField(out, raw, field, 0, LIM.EPOCH, issues) end

---------------------------------------------------------------------------------------------------------------------
-- Discord (Guild Finder's ADR 0023): the profile carries the invite code only; the prefix lives here.
---------------------------------------------------------------------------------------------------------------------
GP.DISCORD_PREFIX = "https://discord.gg/"

-- true when `code` is a valid invite code: ^[A-Za-z0-9-]{2,32}$
function GP.IsValidDiscordCode(code)
	return type(code) == "string" and #code >= LIM.DISCORD_MIN and #code <= LIM.DISCORD_MAX
		and code:match("^[A-Za-z0-9%-]+$") ~= nil
end

-- The link a player is shown, rebuilt from a valid code only; nil otherwise.
function GP.DiscordUrl(code)
	if not GP.IsValidDiscordCode(code) then return nil end
	return GP.DISCORD_PREFIX .. code
end

-- The invite code from what an officer typed: the code itself, `discord.gg/x`, `discord.com/invite/x`,
-- `discordapp.com/invite/x`, with or without `https://` and `www.`, and with a trailing `/`, `?query` or `#hash`.
-- Returns the code, or nil plus "empty" or "invalid". Nothing but printable ASCII is accepted, nothing is "cleaned up".
function GP.ExtractDiscordCode(text)
	if type(text) ~= "string" then return nil, "invalid" end
	local s = trim(text)
	if s == "" then return nil, "empty" end
	if #s > 200 or find(s, "[^ -~]") then return nil, "invalid" end
	local rest = s:gsub("^[Hh][Tt][Tt][Pp][Ss]?://", ""):gsub("^[Ww][Ww][Ww]%.", "")
	local low = lower(rest)
	local code
	for _, prefix in ipairs({ "discord.gg/", "discord.com/invite/", "discordapp.com/invite/" }) do
		if sub(low, 1, #prefix) == prefix then
			code = sub(rest, #prefix + 1):match("^([^/?#%s]*)")
			break
		end
	end
	if not code then
		if find(rest, "[/.:%s]") then return nil, "invalid" end   -- some other link or text
		code = rest
	end
	if GP.IsValidDiscordCode(code) then return code end
	return nil, "invalid"
end

---------------------------------------------------------------------------------------------------------------------
-- The fields with more than one value
---------------------------------------------------------------------------------------------------------------------
-- `want`: { [classID] = rolesMask }, at most WANT entries, class 0 = any class, masks reduced to the roles of the class.
local function sanitizeWant(v, issues)
	if type(v) ~= "table" then issue(issues, "want", "not a table") return nil end
	local ids = {}
	for id in pairs(v) do
		if intIn(id, 0, 1000) then ids[#ids + 1] = id else issue(issues, "want", "invalid class id dropped") end
	end
	sort(ids)
	local out, n = {}, 0
	for _, id in ipairs(ids) do
		local mask = v[id]
		if not isInt(mask) then
			issue(issues, "want", "invalid role mask dropped")
		else
			local clean = enums().FilterRoles(id, mask)
			if clean ~= mask then issue(issues, "want", "roles filtered for class " .. id) end
			if clean > 0 then
				if n >= LIM.WANT then issue(issues, "want", "more than 30 entries, rest dropped") break end
				out[id] = clean
				n = n + 1
			end
		end
	end
	if n == 0 then return nil end
	return out
end

-- `tags`: 1 to 3 activity ids, unique, in order. Invalid or repeated ones are dropped, the rest cut to three.
local function sanitizeTags(v, issues)
	if type(v) ~= "table" then issue(issues, "tags", "not a table") return nil end
	local E = enums()
	local out, seen = {}, {}
	for k in pairs(v) do
		if not intIn(k, 1, #v) then issue(issues, "tags", "not a list") break end
	end
	for i = 1, #v do
		local id = v[i]
		if not E.IsActivity(id) then
			issue(issues, "tags", "invalid activity dropped")
		elseif seen[id] then
			issue(issues, "tags", "repeated activity dropped")
		elseif #out >= E.MAX_TAGS then
			issue(issues, "tags", "more than 3 activities, rest dropped")
			break
		else
			out[#out + 1] = id
			seen[id] = true
		end
	end
	if #out == 0 then issue(issues, "tags", "no valid activity") return nil end
	return out
end

-- Languages: `lang1` is the main one (index), `lang` the mask of all (always with the main one).
local function sanitizeLanguages(out, raw, issues)
	local E = enums()
	local main, mask = raw.lang1, raw.lang
	if main ~= nil and not E.LanguageBit(main) then issue(issues, "lang1", "invalid language") main = nil end
	if mask ~= nil then
		if not isInt(mask) or mask < 0 then
			issue(issues, "lang", "invalid mask")
			mask = nil
		elseif mask > E.LANGUAGE_MASK then
			issue(issues, "lang", "unknown languages removed")
			mask = mask % (E.LANGUAGE_MASK + 1)
		end
	end
	if not main and mask and mask > 0 then   -- the main language defaults to the lowest bit of the mask
		for i = 1, E.LANGUAGE_COUNT do
			if hasBit(mask, E.LanguageBit(i)) then main = i break end
		end
	end
	if main then
		local bit = E.LanguageBit(main)
		out.lang1 = main
		mask = mask or 0
		if not hasBit(mask, bit) then mask = mask + bit issue(issues, "lang", "main language added") end
		out.lang = mask
	elseif raw.lang1 ~= nil or raw.lang ~= nil then
		issue(issues, "lang", "no valid language")
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Sanitize: a NEW table with only the known profile fields that passed (never id, author, rev or time). A field that is
-- invalid is left out, never repaired into something else, except texts (cleaned) and the language mask (the main one
-- added). `issues` lists "field: reason", empty when nothing changed. Never raises. Idempotent.
---------------------------------------------------------------------------------------------------------------------
function GP.Sanitize(raw, opts)
	local issues = {}
	if type(raw) ~= "table" then issue(issues, "record", "not a table") return {}, issues end
	local out = {}
	-- identity
	textField(out, raw, "sub", LIM.SUB, issues)
	if raw.emb ~= nil then out.emb = ns.Emblems.Sanitize(raw.emb, issues) end
	intField(out, raw, "bg", 1, LIM.BG, issues)   -- the banner of the guild page (M20.7); nil: the default
	-- about
	textField(out, raw, "desc", LIM.DESC, issues, true)
	sanitizeLanguages(out, raw, issues)
	-- activity
	intField(out, raw, "pace", 1, enums().PACE_COUNT, issues)
	if raw.tags ~= nil then out.tags = sanitizeTags(raw.tags, issues) end
	intField(out, raw, "days", 0, 127, issues)
	if raw.t0 ~= nil or raw.t1 ~= nil then
		if intIn(raw.t0, 0, 1439) and intIn(raw.t1, 0, 1439) then
			out.t0, out.t1 = raw.t0, raw.t1
		else
			issue(issues, "t0/t1", "both must be minutes 0-1439")
		end
	end
	-- recruitment
	intField(out, raw, "rec", 0, 2, issues)
	if raw.want ~= nil then out.want = sanitizeWant(raw.want, issues) end
	boolField(out, raw, "newb", issues)
	-- requirements
	intField(out, raw, "minL", 1, maxLevel(opts), issues)
	intField(out, raw, "minI", 0, LIM.MIN_ILVL, issues)
	textField(out, raw, "note", LIM.NOTE, issues)
	-- contact
	if raw.disc ~= nil then
		if GP.IsValidDiscordCode(raw.disc) then
			out.disc = raw.disc
		else
			local code = GP.ExtractDiscordCode(raw.disc)
			if code then out.disc = code issue(issues, "disc", "the code taken from a link")
			else issue(issues, "disc", "not a valid Discord invite code") end
		end
	end
	-- service
	boolField(out, raw, "on", issues)
	if raw.pub ~= nil then
		if intIn(raw.pub, 0, GP.PART_MASK) then
			out.pub = raw.pub
			if not hasBit(out.pub, GP.IDENTITY) then out.pub = out.pub + GP.IDENTITY issue(issues, "pub", "identity is always on") end
		else
			issue(issues, "pub", "invalid mask")
		end
	end
	epochField(out, raw, "first", issues)
	epochField(out, raw, "upd", issues)
	intField(out, raw, "v", 1, 1000, issues)
	boolField(out, raw, "apps", issues)
	for k in pairs(raw) do
		if not KNOWN[k] then issue(issues, tostring(k), "unknown field dropped") end
	end
	return out, issues
end

---------------------------------------------------------------------------------------------------------------------
-- The owner rule (Net/Store.lua) and the rate
---------------------------------------------------------------------------------------------------------------------
ns.Store.Define("gprofile", {   -- the guild's public profile (M20.2, SPEC-25 §3-§5): "profile", one record
	feature = "discovery",                     -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	maxBytes = 2560,                           -- SPEC-25 §3.3 (GuildProfile.BYTES, Q158)
	authority = function() return true end,    -- written and passed on only by officers (NET-12, DIS-05, Q141)
	authorAny = true,                          -- the profile stays valid after its officer was demoted
	owner = function(rec) return GP.ValidRecord(rec) end,
	rate = function(rec) return GP.Within(rec) end,   -- Q155
})

-- true when `rec` is a profile record as Save writes it: the id, only known fields, `on`, `pub` and `v` present, every
-- field already clean (Sanitize changes nothing), within BYTES.
function GP.ValidRecord(rec)
	if type(rec) ~= "table" or rec.id ~= GP.ID then return false end
	for k in pairs(rec) do if not KNOWN[k] then return false end end
	if type(rec.on) ~= "boolean" or not isInt(rec.pub) or not isInt(rec.v) then return false end
	local clean = GP.Sanitize(rec)
	for _, f in ipairs(GP.CONTENT) do if not same(clean[f], rec[f]) then return false end end
	for _, f in ipairs(GP.SERVICE) do if not same(clean[f], rec[f]) then return false end end
	return ns.Config.EstimateSize(rec) <= GP.BYTES
end

-- Q155: a revision written within the last hour counts against its author, at most PER_HOUR (as the builds, BLD-04).
local rates, mine = {}, {}
function GP.Within(rec)
	local t, at = now(), type(rec) == "table" and rec.time or 0
	if at <= t - HOUR then return true end
	local keep = {}
	for _, x in ipairs(rates[rec.author] or {}) do if x > t - HOUR then keep[#keep + 1] = x end end
	if #keep >= GP.PER_HOUR then
		rates[rec.author] = keep
		return false
	end
	keep[#keep + 1] = at
	rates[rec.author] = keep
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Parts, the checklist and what is public
---------------------------------------------------------------------------------------------------------------------
-- The mask of the parts switched on (identity always), the default ones for a record without `pub`.
function GP.Mask(rec)
	local pub = type(rec) == "table" and rec.pub
	if not intIn(pub, 0, GP.PART_MASK) then pub = GP.DEFAULT_PUB end
	if not hasBit(pub, GP.IDENTITY) then pub = pub + GP.IDENTITY end
	return pub
end

-- The name of the part `key` in the language of who looks.
function GP.PartLabel(key)
	return PART[key] and ns.L and ns.L["GPROF_PART_" .. key:upper()] or nil
end

-- true when the part `key` is switched on in `rec` (the defaults when nil).
function GP.PartOn(rec, key)
	local p = PART[key]
	return p ~= nil and hasBit(GP.Mask(rec), p.bit)
end

-- The checklist of a publication (SPEC-25 §4): the keys still missing, in the editor's order; empty when it may be
-- published. "sub" a subtitle, "desc" a description of at least DESC_MIN characters, "lang1" a main language, "pace" a
-- commitment, "tags" 1 to 3 activities, "want" the classes and roles looked for (or the recruitment closed). A Discord
-- code that is not valid never reaches the record (Sanitize leaves it out).
function GP.Missing(rec)
	local c = GP.Sanitize(type(rec) == "table" and rec or {})
	local out = {}
	if not c.sub then out[#out + 1] = "sub" end
	if not (c.desc and utf8Len(c.desc) >= LIM.DESC_MIN) then out[#out + 1] = "desc" end
	if not c.lang1 then out[#out + 1] = "lang1" end
	if not c.pace then out[#out + 1] = "pace" end
	if not (c.tags and #c.tags >= 1) then out[#out + 1] = "tags" end
	if not (c.rec == 0 or (c.rec ~= nil and c.want ~= nil)) then out[#out + 1] = "want" end
	return out
end

-- The public profile (DIS-01): nil while the record is not published; else a NEW table COPIED from the closed list of
-- the parts switched on (GP.PARTS) and the public service fields, every value sanitized again. Nothing of the record
-- outside that list is ever in it: not its author, revision or time, not a part switched off, not a field this version
-- does not know.
function GP.Public(rec)
	if type(rec) ~= "table" or rawget(rec, "on") ~= true then return nil end
	local clean = GP.Sanitize(rec)
	local pub = GP.Mask(clean)
	local out = {}
	for _, part in ipairs(GP.PARTS) do
		if hasBit(pub, part.bit) then
			for _, f in ipairs(part.fields) do out[f] = copy(clean[f]) end
		end
	end
	for _, f in ipairs(GP.PUBLIC_SERVICE) do out[f] = clean[f] end
	out.v = out.v or GP.VERSION
	return out
end

-- A canonical text of a value: the same table gives the same text on every client (keys sorted).
local function canonical(v, buf)
	local t = type(v)
	if t == "table" then
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		sort(keys, function(a, b)
			if type(a) ~= type(b) then return type(a) < type(b) end
			return a < b
		end)
		buf[#buf + 1] = "{"
		for _, k in ipairs(keys) do
			canonical(k, buf)
			buf[#buf + 1] = "="
			canonical(v[k], buf)
			buf[#buf + 1] = ";"
		end
		buf[#buf + 1] = "}"
	elseif t == "string" then
		buf[#buf + 1] = #v .. ":" .. v
	elseif t == "number" then
		buf[#buf + 1] = format("%.17g", v)
	else
		buf[#buf + 1] = tostring(v)
	end
end

-- The fingerprint of a public profile (SPEC-25 §6.1 `h`): 8 hexadecimal characters; "" for nothing.
function GP.Print(p)
	if type(p) ~= "table" then return "" end
	local buf = {}
	canonical(p, buf)
	return format("%08x", ns.Hash.Fast(concat(buf)))
end

-- What the answer of M20.4 carries (SPEC-25 §6.1, without the guild's name and faction, which the game gives):
-- { p = the public profile, h = its fingerprint, at = its `upd`, st = the statistics when the part Members is on and
-- GuildStats.ForAnswer lets them out, rp = the raid progress when the part Raids is on (RaidProgress.ForAnswer), gs = the
-- activity numbers when the part Numbers is on (GuildActivity.ForAnswer) }; nil when nothing is published (`none`).
-- `extra`: { rp, gs } as computed by who answers. A client up to 0.23 ignores rp and gs (it reads a closed list).
function GP.Answer(rec, stats, extra)
	local p = GP.Public(rec)
	if not p then return nil end
	local out = { p = p, h = GP.Print(p), at = p.upd }
	if GP.PartOn(rec, "members") and ns.GuildStats then out.st = ns.GuildStats.ForAnswer(stats) end
	extra = type(extra) == "table" and extra or {}
	if GP.PartOn(rec, "raids") and ns.RaidProgress then out.rp = ns.RaidProgress.ForAnswer(extra.rp) end
	if GP.PartOn(rec, "numbers") and ns.GuildActivity then out.gs = ns.GuildActivity.ForAnswer(extra.gs) end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
-- The guild's profile record, or nil (none yet, or the switch off).
function GP:Get()
	if not GP.Enabled() then return nil end
	local rec = store() and store():Get(GP.SET, GP.ID)
	if rec and GP.ValidRecord(rec) then return rec end
	return nil
end

-- true when the guild has published its profile.
function GP:IsPublished()
	local rec = self:Get()
	return rec ~= nil and rec.on == true
end

---------------------------------------------------------------------------------------------------------------------
-- Writing (the Guild Master and the officers, DIS-05, Q141)
---------------------------------------------------------------------------------------------------------------------
function GP:CanWrite()
	return GP.Enabled() and me() ~= nil and inGuild() and not demo() and officer()
end

local function mayWrite()
	if not GP.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if not officer() then return false, "authority" end
	local t, keep = now(), {}
	for _, x in ipairs(mine) do if x > t - HOUR then keep[#keep + 1] = x end end
	mine = keep
	if #mine >= GP.PER_HOUR then return false, "rate" end
	return true
end

-- The record held now as the base of a write: its fields (without id, author, rev, time), or the defaults (Q142).
local function base(held)
	local f = {}
	if held then
		for k, v in pairs(held) do
			if k ~= "id" and k ~= "author" and k ~= "rev" and k ~= "time" then f[k] = copy(v) end
		end
	end
	if type(f.on) ~= "boolean" then f.on = false end
	f.pub = GP.Mask(f)
	f.v = GP.VERSION
	return f
end

local function put(f)
	local rec, why = store():Put(GP.SET, GP.ID, f)
	if not rec then return nil, why end
	mine[#mine + 1] = rec.time
	emit("GPROFILE_CHANGED")
	return rec
end

local function contentOf(f)
	local out = {}
	for _, k in ipairs(GP.CONTENT) do out[k] = f[k] end
	return out
end

-- Saves the content an officer wrote (the editor's Publish and Save changes, M20.3). `fields` holds the content fields
-- (GP.CONTENT; others are ignored): Discord may be a link, texts are cleaned. A published profile must still pass the
-- checklist. Returns the record and the list of what was cleaned, or nil and why: "off", "guild", "demo", "authority",
-- "rate", "changed" (another officer saved meanwhile: the third value is that author), "incomplete" (the third value
-- the missing keys), "size", or one of Store:Put. Content equal to the one held writes nothing.
function GP:Save(fields, baseRev)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local held = store():Get(GP.SET, GP.ID)
	if held and baseRev ~= nil and held.rev ~= baseRev then return nil, "changed", held.author end
	local clean, issues = GP.Sanitize(contentOf(type(fields) == "table" and fields or {}))
	local f = base(held)
	for _, k in ipairs(GP.CONTENT) do f[k] = clean[k] end
	if f.on then
		local missing = GP.Missing(f)
		if #missing > 0 then return nil, "incomplete", missing end
	end
	if held and same(contentOf(f), contentOf(held)) then return held, issues end
	f.upd = floor(now())
	local rec, bad = put(f)
	if not rec then return nil, bad end
	return rec, issues
end

-- The editor's Publish and Save changes (M20.3): the content, the parts switched on and `on` in ONE revision (one write
-- against the 20 an hour of Q155), computed as ProfileEditorModel.Record computes the live preview. `opts`: pub (the mask
-- of the parts; identity is added), on (true: publish or keep published; false: save without publishing; nil: as held).
-- A first publication sets `first`; `upd` changes only with the content (Q156). Returns the record and the list of what
-- was cleaned, or nil and why as Save.
function GP:Commit(fields, baseRev, opts)
	opts = type(opts) == "table" and opts or {}
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local held = store():Get(GP.SET, GP.ID)
	if held and baseRev ~= nil and held.rev ~= baseRev then return nil, "changed", held.author end
	local clean, issues = GP.Sanitize(contentOf(type(fields) == "table" and fields or {}))
	local f = base(held)
	for _, k in ipairs(GP.CONTENT) do f[k] = clean[k] end
	if opts.pub ~= nil then f.pub = GP.Mask({ pub = opts.pub }) end
	if opts.on ~= nil then f.on = opts.on == true end
	if f.on then
		local missing = GP.Missing(f)
		if #missing > 0 then return nil, "incomplete", missing end
		f.first = f.first or floor(now())
	end
	local changed = not (held and same(contentOf(f), contentOf(held)))
	if held and not changed and f.pub == GP.Mask(held) and f.on == (held.on == true) then return held, issues end
	if changed then f.upd = floor(now()) elseif f.on then f.upd = f.upd or f.first end
	local rec, bad = put(f)
	if not rec then return nil, bad end
	return rec, issues
end

-- Publishes (`on`) the profile, or takes it back; the fields stay for the next publication. A first publication sets
-- `first` ("Listed since"), kept for ever after (Q156). Returns the record, or nil and why: as Save, "missing" (no
-- profile written yet), "incomplete" (the third value the missing keys).
function GP:Publish(on)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local held = store():Get(GP.SET, GP.ID)
	if not held then return nil, "missing" end
	on = on == true
	if held.on == on then return held end
	local f = base(held)
	if on then
		local missing = GP.Missing(f)
		if #missing > 0 then return nil, "incomplete", missing end
		f.first = f.first or floor(now())
		f.upd = f.upd or f.first
	end
	f.on = on
	return put(f)
end

-- Switches the part `key` on or off (SPEC-25 §3.2). Identity is always on. Returns the record, or nil and why: as Save,
-- "part" (no such part), "identity", "missing" (no profile written yet).
function GP:SetPart(key, on)
	local p = PART[key]
	if not p then return nil, "part" end
	if p.bit == GP.IDENTITY and not on then return nil, "identity" end
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local held = store():Get(GP.SET, GP.ID)
	if not held then return nil, "missing" end
	local f = base(held)
	if hasBit(f.pub, p.bit) == (on == true) then return held end
	f.pub = on and (f.pub + p.bit) or (f.pub - p.bit)
	return put(f)
end

-- The tests start again from nothing.
function GP.Reset() rates, mine = {}, {} end

if ns.addon then
	ns.addon.GuildProfile = GP
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, _, origin)
			if set == GP.SET and origin == "remote" then emit("GPROFILE_CHANGED") end
		end)
	end
end
