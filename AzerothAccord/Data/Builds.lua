-- Builds: the guild's talent builds, the set `builds` (M15.6; SPEC-19 §8.1-§8.2, BLD-01..BLD-05; SPEC-10 Q72, R28;
-- ADR 0030). Lua 5.1.
--
-- An ordinary set of the guild (GUILD, with the summary kind `bd` of its own, SPEC-19 §10.2), written only by the officers
-- and the Guild Master, as the handbook pages are (BLD-01): any officer edits any build (NET-12, `authorAny`).
--   T:<n>   { cls, spec, ctx = raid | dungeon | level | pvp, title, note, code, created, edited, state = open | removed }
--           n is the second it was created; a build removed stays 30 days (hidden), so an offline client does not bring
--           it back.
-- `code` is Accord's own code (Data/TalentCode.lua). A code whose print is the one of the trees this client knows must fit
-- them (BLD-02); a code of other trees is kept and shown as "Made for other talent trees", without the tree (R28).
-- Accord never applies a build: nothing here or in the view buys, refunds, saves or loads a talent (BLD-05, §8.6).
--
--   Builds.Enabled()                    Community.On("builds")
--   Builds.Parse(id), Builds.ValidRecord(rec), Builds.Owner(rec), Builds.Transition(held, rec), Builds.Within(rec)
--   Builds:CanWrite()                   true for an officer (Builds.WRITERS)
--   Builds:Save(id, spec, baseRev)      officers: a new build (id nil) or an edit; spec = { cls, spec, ctx, title, note,
--                                       code }; baseRev = the revision the editor opened. The record, or nil and why:
--                                       "off", "guild", "demo", "authority", "title", "note", "lines", "class", "spec",
--                                       "context", "code" / "damaged" / "format", "mismatch" (the code's class is not
--                                       `cls`), "trees" (does not fit the trees it claims), "limit", "missing", "locked",
--                                       "changed" (another officer saved meanwhile: the third value is that author),
--                                       "rate" (PER_HOUR revisions of this client in the last hour: peers would refuse more);
--                                       with the switch buildkit on a new `dungeon` build is "context" (SPEC-24 §4.1)
--   Builds:Remove(id)                   officers; the record, or nil and why
--   Builds:Get(id), Builds:List({ cls, spec, ctx }), Builds:Count(filter), Builds.Read(code)
--   Builds:Notices()                    a notice per new build of the character's class (module "builds", kind "new")
--   Builds.Command()                    /accord builds: the page (UI/Builds.lua), else the settings
-- Switch: Core/Features.lua "community" and the guild's switch (Data/Community.lua). No local data.
-- Bus: BUILDS_CHANGED(id).
local ADDON_NAME, ns = ...
ns = ns or {}
local Builds = {}
ns.Builds, ns.modules = Builds, ns.modules or {}
ns.modules.Builds = Builds

local type, pairs, ipairs, tostring, tonumber, floor = type, pairs, ipairs, tostring, tonumber, math.floor
local sort, concat = table.sort, table.concat
local DAY, HOUR = 86400, 3600

Builds.SET = "builds"
Builds.WRITERS = "officers"       -- who writes (SPEC-10 Q72): the Guild Master and the officers
Builds.CONTEXTS = { "raid", "dungeon", "level", "pvp" }
Builds.PER_SLOT = 5               -- open builds per class, spec and context
Builds.MAX = 100                  -- open builds of the guild
Builds.TITLE_MAX = 40
Builds.NOTE_MAX = 300
Builds.LINES_MAX = 6
Builds.KEEP_REMOVED = 30 * DAY
Builds.PER_HOUR = 20              -- revisions of one author (BLD-04)
Builds.SLACK = DAY                -- `created` and `edited` at most this long before the record's time
Builds.BYTES = 768                -- every field at its longest (Tests/test_builds.lua)
Builds.MODULE = "builds"          -- of the notices
Builds.NOTICE_DAYS = 7            -- a build written longer ago is not news
Builds.DELAY = 1                  -- seconds the changes are collected before the notices go out

local CONTEXT = {}
for _, c in ipairs(Builds.CONTEXTS) do CONTEXT[c] = true end
local FIELDS = { id = true, author = true, rev = true, time = true, cls = true, spec = true, ctx = true, title = true,
	note = true, code = true, created = true, edited = true, state = true }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function int(v) return type(v) == "number" and v == floor(v) and v > 0 end

function Builds.Enabled() return ns.Community ~= nil and ns.Community.On("builds") end

---------------------------------------------------------------------------------------------------------------------
-- Shape and trust (BLD-01..BLD-04): the rules Net/Store.lua applies
---------------------------------------------------------------------------------------------------------------------
-- The creation second of a build id "T:<n>", or nil.
function Builds.Parse(id)
	if type(id) ~= "string" then return nil end
	local n = id:match("^T:([1-9]%d*)$")
	if not n or #n > 10 then return nil end
	return tonumber(n)
end

function Builds.Id(n) return "T:" .. tostring(n) end

local function line(v, lo, hi)
	return type(v) == "string" and #v >= lo and #v <= hi and not v:find("[%c|]")
end

local function lines(text)
	local n = 1
	for _ in text:gmatch("\n") do n = n + 1 end
	return n
end

local function specOf(cls, spec)
	for _, row in ipairs(ns.Specs.BuildOf(cls)) do   -- the trees and the builds' own specs
		if row.spec == spec then return true end
	end
	return false
end

function Builds.ValidRecord(rec)
	if type(rec) ~= "table" or not Builds.Parse(rec.id) then return false end
	for k in pairs(rec) do if not FIELDS[k] then return false end end
	if not (ns.Specs.Known(rec.cls) and specOf(rec.cls, rec.spec) and CONTEXT[rec.ctx]) then return false end
	if not line(rec.title, 1, Builds.TITLE_MAX) then return false end
	local note = rec.note
	if not (type(note) == "string" and #note <= Builds.NOTE_MAX and note == ns.News.CleanBody(note)
		and lines(note) <= Builds.LINES_MAX) then
		return false
	end
	if type(rec.code) ~= "string" or #rec.code > ns.TalentCode.MAX_BYTES then return false end
	local build = ns.TalentCode.Decode(rec.code)
	if not build or build.code ~= rec.code or build.cls ~= rec.cls then return false end
	local t = rec.time
	if not (type(t) == "number" and int(rec.created) and int(rec.edited) and rec.created <= rec.edited
		and rec.edited <= t and rec.edited >= t - Builds.SLACK) then
		return false
	end
	if rec.state ~= "open" and rec.state ~= "removed" then return false end
	return ns.Config.EstimateSize(rec) <= Builds.BYTES
end

ns.Store.Define("builds", {   -- the guild builds (M15.6, SPEC-19 §8.1): "T:<n>" a build, written by officers as the
	feature = "community",                     -- handbook pages; its code is Accord's own (Data/TalentCode.lua)
	active = function() return Builds.Enabled() end,   -- the guild's switch
	maxBytes = 768,
	authority = function() return true end,    -- written and passed on only by officers (NET-12, BLD-01)
	authorAny = true,                          -- any officer edits any build; it stays valid after its author was demoted
	owner = function(rec) return Builds.Owner(rec) end,   -- BLD-02
	transition = function(held, rec) return Builds.Transition(held, rec) end,   -- BLD-03
	rate = function(rec) return Builds.Within(rec) end,   -- BLD-04
	expires = function(rec, t) return Builds.Expired(rec, t) end,   -- 30 days removed
})

-- BLD-02: a code of the trees this client knows must fit them; a code of other trees is kept (R28).
function Builds.Owner(rec)
	if not Builds.ValidRecord(rec) then return false end
	local shape = ns.TalentShape and ns.TalentShape.Of(rec.cls)
	local build = ns.TalentCode.Decode(rec.code)
	if shape and build.print == shape.print and not ns.TalentCode.Fits(build, shape) then return false end
	return true
end

-- BLD-03: the class, the context and the creation never change; a removed build never opens again.
function Builds.Transition(held, rec)
	if type(held) ~= "table" then return true end
	if held.cls ~= rec.cls or held.ctx ~= rec.ctx or held.created ~= rec.created then return false, "locked" end
	if held.state == "removed" and rec.state ~= "removed" then return false, "locked" end
	return true
end

local rates = {}   -- author GUID -> times of its revisions of the last hour (in memory, per session)
local mine = {}    -- the times of this client's own revisions of the last hour: Save refuses what peers would

-- BLD-04: a revision written within the last hour counts against its author, at most PER_HOUR.
function Builds.Within(rec)
	local t, at = now(), type(rec) == "table" and rec.time or 0
	if at <= t - HOUR then return true end
	local keep = {}
	for _, x in ipairs(rates[rec.author] or {}) do if x > t - HOUR then keep[#keep + 1] = x end end
	if #keep >= Builds.PER_HOUR then
		rates[rec.author] = keep
		return false
	end
	keep[#keep + 1] = at
	rates[rec.author] = keep
	return true
end

function Builds.Expired(rec, t)
	return type(rec) == "table" and rec.state == "removed" and type(rec.edited) == "number"
		and t >= rec.edited + Builds.KEEP_REMOVED
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
local function held(id)
	local rec = store():Get(Builds.SET, id)
	return rec ~= nil and Builds.ValidRecord(rec) and rec or nil
end

-- A code as the view shows it: { build, shape, fits = "ok" | "other" | "none" (no trees for the class) | "bad",
-- warnings, points, level }, or nil and the reason of TalentCode.Decode.
function Builds.Read(code)
	local build, why = ns.TalentCode.Decode(code)
	if not build then return nil, why end
	local shape = ns.TalentShape and ns.TalentShape.Of(build.cls)
	local out = { build = build, shape = shape, points = ns.TalentCode.Points(build), level = ns.TalentCode.Level(build),
		warnings = {} }
	if not shape then
		out.fits = "none"
	else
		local ok, bad = ns.TalentCode.Fits(build, shape)
		out.fits = ok and "ok" or (bad == "other" and "other" or "bad")
		if ok then out.warnings = ns.TalentCode.Warnings(build, shape) end
	end
	return out
end

function Builds:Get(id)
	if not Builds.Enabled() then return nil end
	local rec = held(id)
	return rec and rec.state == "open" and rec or nil
end

local function matches(rec, filter)
	if rec.state ~= "open" then return false end
	return (filter.cls == nil or rec.cls == filter.cls) and (filter.spec == nil or rec.spec == filter.spec)
		and (filter.ctx == nil or rec.ctx == filter.ctx)
end

-- The open builds that match `filter` ({ cls, spec, ctx }, each optional), the latest edit first.
function Builds:List(filter)
	filter = type(filter) == "table" and filter or {}
	local out = {}
	if not Builds.Enabled() then return out end
	for id in pairs(store():Records(Builds.SET)) do
		local rec = held(id)
		if rec and matches(rec, filter) then out[#out + 1] = rec end
	end
	sort(out, function(a, b)
		if a.edited ~= b.edited then return a.edited > b.edited end
		return a.id > b.id
	end)
	return out
end

function Builds:Count(filter) return #self:List(filter) end

---------------------------------------------------------------------------------------------------------------------
-- Writing (officers, BLD-01)
---------------------------------------------------------------------------------------------------------------------
function Builds:CanWrite()
	return Builds.Enabled() and me() ~= nil and inGuild() and not demo() and officer()
end

local function mayWrite()
	if not Builds.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if not officer() then return false, "authority" end
	local t, keep = now(), {}
	for _, x in ipairs(mine) do if x > t - HOUR then keep[#keep + 1] = x end end
	mine = keep
	if #mine >= Builds.PER_HOUR then return false, "rate" end
	return true
end

local function put(id, f)
	local rec, why = store():Put(Builds.SET, id, f)
	if rec then mine[#mine + 1] = rec.time end
	return rec, why
end

-- The fields of a build as an officer typed them, cleaned; nil and why.
local function fields(spec)
	spec = type(spec) == "table" and spec or {}
	if not ns.Specs.Known(spec.cls) then return nil, "class" end
	if not specOf(spec.cls, spec.spec) then return nil, "spec" end
	if not CONTEXT[spec.ctx] then return nil, "context" end
	local title = ns.News.CleanLine(spec.title)
	if title == "" or #title > Builds.TITLE_MAX then return nil, "title" end
	local note = ns.News.CleanBody(spec.note or "")
	if #note > Builds.NOTE_MAX then return nil, "note" end
	if lines(note) > Builds.LINES_MAX then return nil, "lines" end
	local build, why = ns.TalentCode.Decode(spec.code)
	if not build then return nil, why == "format" and "format" or (why == "damaged" and "damaged" or "code") end
	if build.cls ~= spec.cls then return nil, "mismatch" end
	local shape = ns.TalentShape and ns.TalentShape.Of(spec.cls)
	if shape and build.print == shape.print and not ns.TalentCode.Fits(build, shape) then return nil, "trees" end
	return { cls = spec.cls, spec = spec.spec, ctx = spec.ctx, title = title, note = note, code = build.code }
end

local function full(cls, spec, ctx, except)
	local slot, all = 0, 0
	for _, rec in ipairs(Builds:List()) do
		if rec.id ~= except then
			all = all + 1
			if rec.cls == cls and rec.spec == spec and rec.ctx == ctx then slot = slot + 1 end
		end
	end
	return slot >= Builds.PER_SLOT or all >= Builds.MAX
end

function Builds:Save(id, spec, baseRev)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local f, bad = fields(spec)
	if not f then return nil, bad end
	local t = floor(now())
	if id == nil then
		-- no new Dungeons build once the Builds destination is on (SPEC-24 §4.1, Q112); receivers still accept them
		if f.ctx == "dungeon" and ns.Features and ns.Features.On("buildkit") then return nil, "context" end
		if full(f.cls, f.spec, f.ctx) then return nil, "limit" end
		local n = t                -- two in one second take the next number; `created` stays the time it was written
		while store():Get(Builds.SET, Builds.Id(n)) do n = n + 1 end
		id = Builds.Id(n)
		f.created = t
	else
		local rec = held(id)
		if not rec or rec.state ~= "open" then return nil, "missing" end
		if rec.cls ~= f.cls or rec.ctx ~= f.ctx then return nil, "locked" end
		-- an officer who saves over a revision that arrived while editing knows it (as the handbook's conflicts)
		if baseRev ~= nil and rec.rev ~= baseRev then return nil, "changed", rec.author end
		if (rec.spec ~= f.spec) and full(f.cls, f.spec, f.ctx, id) then return nil, "limit" end
		f.created = rec.created
	end
	f.edited = t > f.created and t or f.created
	f.state = "open"
	return put(id, f)
end

function Builds:Remove(id)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local rec = held(id)
	if not rec or rec.state ~= "open" then return nil, "missing" end
	local f = { cls = rec.cls, spec = rec.spec, ctx = rec.ctx, title = rec.title, note = rec.note, code = rec.code,
		created = rec.created, state = "removed" }
	local t = floor(now())
	f.edited = t > rec.created and t or rec.created
	return put(id, f)
end

---------------------------------------------------------------------------------------------------------------------
-- Notices (§8.7): once per new build of the character's class
---------------------------------------------------------------------------------------------------------------------
function Builds:Notices()
	local N = ns.Notify
	if not (Builds.Enabled() and N and N.Enabled()) or demo() then return 0 end
	local told = N:Seen(Builds.MODULE)
	if not told then return 0 end
	local list = self:List({ cls = compat().Player.ClassFile() })
	sort(list, function(a, b) return a.id < b.id end)
	local t, posted, mineGUID = now(), 0, me()
	for _, rec in ipairs(list) do
		if not told[rec.id] and rec.author ~= mineGUID and rec.created > t - Builds.NOTICE_DAYS * DAY then
			told[rec.id] = true
			posted = posted + 1
			N:Post(Builds.MODULE, "new", { key = rec.id, text = "BUILDS_NOTE_NEW", args = { rec.title }, view = "builds" })
		end
	end
	return posted
end

local waiting, epoch = false, 0

-- The set changed: after a pause the notices of the new builds go out.
function Builds:Changed()
	if waiting or not Builds.Enabled() then return end
	waiting = true
	local started = epoch
	local function post()
		if started ~= epoch then return end
		waiting = false
		Builds:Notices()
	end
	if not (compat() and compat().After(Builds.DELAY, post)) then post() end
end

---------------------------------------------------------------------------------------------------------------------
-- The command and diagnostics
---------------------------------------------------------------------------------------------------------------------
-- /accord builds: the page, or the settings while the feature is not available (no guild, or off for the guild).
function Builds.Command()
	if not ns.addon then return end
	if Builds.Enabled() then ns.addon:OpenView("builds") return end
	ns.addon:Print(ns.L["BUILDS_ERR_OFF"])
	ns.addon:OpenView("settings:community")
end

-- Counts only: never a name, a title or a code (SPEC-09 §6).
function Builds:DebugLines()
	local open, removed = 0, 0
	for _, rec in pairs(store():Records(Builds.SET)) do
		if type(rec) == "table" and rec.state == "removed" then removed = removed + 1 else open = open + 1 end
	end
	local reasons = {}
	for why, n in pairs(store().stats.bySet[Builds.SET] or {}) do reasons[#reasons + 1] = why .. " " .. n end
	sort(reasons)
	return { ("Guild builds: %s; %d open, %d removed; refused: %s"):format(Builds.Enabled() and "on" or "off", open,
		removed, #reasons > 0 and concat(reasons, ", ") or "none") }
end

function Builds:ResetRates()
	rates, mine = {}, {}
end

if ns.Notify then
	ns.Notify:Register(Builds.MODULE, { label = "NOTICE_MODULE_BUILDS", order = 63, feature = "community",
		open = function() Builds.Command() end,
		kinds = { { id = "new", level = "normal", off = "SET_NOTICE_BUILDS_NEW", group = "BUILDS_NOTICE_NEW_MANY" } } })
end

if ns.addon then
	ns.addon.Builds = Builds
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set ~= Builds.SET or not Builds.Enabled() then return end
			emit("BUILDS_CHANGED", id)
			Builds:Changed()
		end)
		ns.Bus:On("COMMUNITY_CHANGED", function() emit("BUILDS_CHANGED") end)
		ns.Bus:On("GUILD_CHANGED", function() waiting, epoch = false, epoch + 1 end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not (ns.Community and ns.Community.Enabled()) then return end
			if ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Guild builds", function()
					local out = Builds:DebugLines()
					if ns.TalentShape then
						for _, l in ipairs(ns.TalentShape:DebugLines()) do out[#out + 1] = l end
					end
					return out
				end)
			end
		end)
	end
end
