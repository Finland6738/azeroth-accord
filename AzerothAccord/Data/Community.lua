-- Community: the switches of the community features of M15 and the data set `community` (M15.2; SPEC-19 §2;
-- SPEC-10 Q66; ADR 0030). Lua 5.1.
--
-- The guild switches a feature of M15 on or off (COM-01): officers, the record "G" of the set `community`. A member has
-- no switch of a feature (owner, 2026-11-30, ADR 0031): a value an older version saved is ignored. What a member sends by
-- choice keeps a switch (GuildKey:Data().community.me, per account): the rare sightings ("rares", "raresAuto") and the
-- bingo results ("bingoShare"). Community.On(feature) is the only place that decides, for the interface, the writes and
-- the sync. A feature's own data set says so with `active` in its rules: while the feature is off the set takes and
-- sends nothing and its summary field is not sent (SPEC-19 §2.2).
--   G   { off = { names of the features switched off for the guild } }   officers (NET-12, `authorAny`); no record, or
--       no `off`: every feature on. A name this client does not know is kept and ignored.
--
--   Community.Enabled()                   the switch `community` (Core/Features.lua)
--   Community.GuildOn(feature), Community.MeOn(feature), Community.On(feature)
--   Community.Me(key), Community:SetMe(key, on)         a player's choice: "rares", "raresAuto" or "bingoShare"; every
--                                         other feature is always on for the player
--   Community:SetGuild(feature, on)       officers; true, or nil and why
--   Community.ValidRecord(rec)
-- Bus: COMMUNITY_CHANGED() (the guild's switches or the player's choices).
local ADDON_NAME, ns = ...
ns = ns or {}
local Community = {}
ns.Community, ns.modules = Community, ns.modules or {}
ns.modules.Community = Community

local type, pairs, ipairs = type, pairs, ipairs
local sort = table.sort

Community.SET = "community"
Community.ID = "G"
Community.FEATURES = { "rares", "legacy", "bingo", "quiz", "santa", "builds" }
-- The features this version has: the Settings page offers these. A later step of M15 adds its own.
Community.AVAILABLE = { "rares", "legacy", "bingo", "quiz", "santa", "builds" }
-- The player's choices and their defaults: rare sightings are opt-in (SPEC-19 §2.2) and asked before they are sent, the
-- bingo results go to the guild only when chosen. A key that is not here has no switch of the player.
Community.DEFAULTS = { rares = false, raresAuto = false, bingoShare = false }
Community.OFF_MAX = 10            -- names in `off`
Community.NAME_MAX = 16

local KNOWN = {}
for _, name in ipairs(Community.FEATURES) do KNOWN[name] = true end
local FIELDS = { id = true, author = true, rev = true, time = true, off = true }

local function store() return ns.Store end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end

function Community.Enabled() return ns.Features ~= nil and ns.Features.On("community") end

ns.Store.Define("community", {   -- the guild's switches of the community features (M15.2, SPEC-19 §2.2): "G"
	feature = "community",
	maxBytes = 256,
	authority = function() return true end,    -- written and passed on only by officers (NET-12)
	authorAny = true,                          -- the choice stays valid after its officer was demoted
	owner = function(rec) return Community.ValidRecord(rec) end,
})

function Community.ValidRecord(rec)
	if type(rec) ~= "table" or rec.id ~= Community.ID then return false end
	for k in pairs(rec) do if not FIELDS[k] then return false end end
	local off = rec.off
	if off == nil then return true end
	if type(off) ~= "table" then return false end
	local n = 0
	for k, name in pairs(off) do
		n = n + 1
		if type(k) ~= "number" or type(name) ~= "string" or #name > Community.NAME_MAX or not name:find("^%l+$") then
			return false
		end
	end
	return n == #off and n <= Community.OFF_MAX
end

-- The local data of this guild: { me = { [key] = bool }, ... }; nil while the switch is off or without a guild.
function Community.Book()
	local data = Community.Enabled() and inGuild() and ns.GuildKey:Data() or nil
	if not data then return nil end
	if type(data.community) ~= "table" then data.community = {} end
	local b = data.community
	if type(b.me) ~= "table" then b.me = {} end
	return b
end

local function offList()
	local rec = Community.Enabled() and store() and store():Get(Community.SET, Community.ID) or nil
	return rec and Community.ValidRecord(rec) and rec.off or {}
end

function Community.GuildOn(feature)
	if not KNOWN[feature] then return false end
	for _, name in ipairs(offList()) do
		if name == feature then return false end
	end
	return true
end

function Community.Me(key)
	if Community.DEFAULTS[key] == nil then return KNOWN[key] == true end
	local b = Community.Book()
	local v = b and b.me[key]
	if type(v) == "boolean" then return v end
	return Community.DEFAULTS[key]
end

function Community.MeOn(feature) return KNOWN[feature] == true and Community.Me(feature) end

function Community.On(feature)
	return Community.Enabled() and inGuild() and Community.GuildOn(feature) and Community.MeOn(feature) or false
end

function Community:SetMe(key, on)
	if Community.DEFAULTS[key] == nil or type(on) ~= "boolean" then return false, "unknown" end
	local b = Community.Book()
	if not b then return false, "off" end
	if Community.Me(key) == on then return true end
	b.me[key] = on
	emit("COMMUNITY_CHANGED")
	return true
end

function Community:SetGuild(feature, on)
	if not Community.Enabled() then return nil, "off" end
	if not KNOWN[feature] then return nil, "unknown" end
	if not (ns.Role and ns.Role:IsOfficer()) then return nil, "authority" end
	if Community.GuildOn(feature) == (on == true) then return true end
	local off = {}
	for _, name in ipairs(offList()) do
		if name ~= feature then off[#off + 1] = name end
	end
	if not on then off[#off + 1] = feature end
	sort(off)
	local rec, why = store():Put(Community.SET, Community.ID, { off = #off > 0 and off or nil })
	if not rec then return nil, why end
	return true
end

-- Restore defaults (#491): the player's choices among `keys`, and, for officers, the guild switches (all on).
function Community.IsMeDefault(keys)
	for _, key in ipairs(keys) do
		if Community.Me(key) ~= Community.DEFAULTS[key] then return false end
	end
	return true
end

function Community:ResetMe(keys)
	for _, key in ipairs(keys) do
		local ok, why = self:SetMe(key, Community.DEFAULTS[key])
		if not ok then return false, why end
	end
	return true
end

function Community.IsGuildDefault()
	for _, feature in ipairs(Community.AVAILABLE) do
		if not Community.GuildOn(feature) then return false end
	end
	return true
end

-- One new record with every feature of this version on; a name this version does not offer stays as it is.
function Community:ResetGuild()
	if not Community.Enabled() then return nil, "off" end
	if not (ns.Role and ns.Role:IsOfficer()) then return nil, "authority" end
	if Community.IsGuildDefault() then return true end
	local mine = {}
	for _, feature in ipairs(Community.AVAILABLE) do mine[feature] = true end
	local off = {}
	for _, name in ipairs(offList()) do
		if not mine[name] then off[#off + 1] = name end
	end
	local rec, why = store():Put(Community.SET, Community.ID, { off = #off > 0 and off or nil })
	if not rec then return nil, why end
	return true
end

if ns.addon then
	ns.addon.Community = Community
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set)
			if set == Community.SET and Community.Enabled() then emit("COMMUNITY_CHANGED") end
		end)
		-- a feature switched on or off enters or leaves its set's summary (SPEC-19 §2.2)
		ns.Bus:On("COMMUNITY_CHANGED", function() if ns.Sync then ns.Sync:Invalidate() end end)
	end
end
