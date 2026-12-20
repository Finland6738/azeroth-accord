-- AccountLinksModel: what the officers' "Account links" page lists (#520, review I-25; SPEC-05 §7). Lua 5.1.
--
-- A READ-ONLY list of the places where the grouping of characters into players (Data/Accounts.lua) rests on little, for the
-- officers to look at. A thing to check, never an accusation, and it changes nothing: how characters are joined is decided in
-- Accounts:Rebuild and is not touched here. Three kinds, each from what this client already holds (the `accounts` records and
-- the groups built from them): no new record, no new message.
--
--   tokens     a group in which one part, joined by lists that confirm each other, holds records with two different account
--              keys (Accounts' `conflict`): a new computer, or two game accounts of one player. It says how many keys, never
--              the keys.
--   battletag  a group whose parts are joined only because their `contacts` records carry the same BattleTag (the member
--              `proof` differs, review DAT-06). It lists the characters of each part, never the BattleTag.
--   oneway     an `accounts` record lists a guild member as its own character, but that member's record does not list it
--              back (or the member has no record): the claim is ignored by the grouping (ADR 0006), so the two are not joined.
--
-- Never shown: a BattleTag, an account key, a GUID. Seen only by an officer (Officer.CanSee("accountlinks")): a member's client
-- gets an empty list and no page.
--   Model.Allowed()                    true for an officer
--   Model.Rows(filter)                 { { kind, key, guid, guids, parts, claimer, other, hasRecord, keys, names }, ... }
--                                      filter = { kind = "all" | kind, search = text }, at most MAX_ROWS, in a stable order
--   Model.Text(row, column)            "kind" | "chars" | "fact": the plain words of a cell
--   Model.Tip(row)                     the lines of the row's tooltip
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.AccountLinksModel, ns.modules = Model, ns.modules or {}
ns.modules.AccountLinksModel = Model

local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring

Model.KINDS = { "tokens", "battletag", "oneway" }
Model.ORDER = { tokens = 1, battletag = 2, oneway = 3 }
Model.KIND_KEYS = { tokens = "AL_KIND_TOKENS", battletag = "AL_KIND_BTAG", oneway = "AL_KIND_ONEWAY" }
Model.MAX_ROWS = 200      -- a list longer than an officer can read
Model.MAX_NAMES = 6       -- characters named in a cell; the rest are counted

local function L(key) return ns.L and ns.L[key] or key end
local function Fold(s) return ns.Normalize.Fold(s) end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

-- true for an officer (the one place the visibility is chosen: Officer.VISIBLE_TO).
function Model.Allowed()
	return ns.Officer ~= nil and ns.Officer.CanSee("accountlinks") == true
end

local function nameOf(guid)
	local A, R = ns.Accounts, ns.Roster
	local g = A and A:GroupOf(guid)
	local m = g and g.byGUID[guid]
	if m and m.name then return m.name end
	local e = R and R:ByGUID(guid)
	return e and e.name or nil
end

local function recordsOf()
	local S = ns.Store
	local recs = {}
	for id, rec in pairs(S and S:Records("accounts") or {}) do
		if type(rec) == "table" and rec.id == id and rec.author == id and type(rec.chars) == "table" and rec.del ~= true then
			recs[id] = rec
		end
	end
	return recs
end

local function names(guids)
	local out = {}
	for _, guid in ipairs(guids) do out[#out + 1] = nameOf(guid) or L("AL_UNKNOWN") end
	return out
end

local function sorted(guids)
	table.sort(guids, function(a, b)
		local na, nb = Fold(nameOf(a) or ""), Fold(nameOf(b) or "")
		if na ~= nb then return na < nb end
		return a < b
	end)
	return guids
end

---------------------------------------------------------------------------------------------------------------------
-- The three kinds
---------------------------------------------------------------------------------------------------------------------
local function groupRows(rows, recs)
	for _, g in ipairs(ns.Accounts:Groups()) do
		if not g.hintOnly and #g.members > 1 then
			-- the parts of the group: the members tied together by lists that confirm each other (or by this client's own list)
			local parts, order = {}, {}
			for _, m in ipairs(g.members) do
				if not m.hint and m.guid then
					local p = m.proof or m.guid
					if not parts[p] then parts[p] = { guids = {}, tokens = {} } order[#order + 1] = p end
					local part = parts[p]
					part.guids[#part.guids + 1] = m.guid
					local rec = recs[m.guid]
					if rec and type(rec.token) == "string" then part.tokens[rec.token] = true end
				end
			end
			table.sort(order)
			-- two account keys inside one part: the conflict is not the BattleTag's
			if g.conflict then
				local most, who = 0, nil
				for _, p in ipairs(order) do
					local n = 0
					for _ in pairs(parts[p].tokens) do n = n + 1 end
					if n > most then most, who = n, parts[p] end
				end
				if most > 1 then
					local guids = sorted(who.guids)
					rows[#rows + 1] = { kind = "tokens", key = "tokens:" .. guids[1], guid = guids[1], guids = guids, keys = most }
				end
			end
			if #order > 1 then
				local list, all = {}, {}
				for _, p in ipairs(order) do
					local guids = sorted(parts[p].guids)
					list[#list + 1] = guids
					for _, guid in ipairs(guids) do all[#all + 1] = guid end
				end
				table.sort(list, function(a, b) return a[1] < b[1] end)
				rows[#rows + 1] = { kind = "battletag", key = "battletag:" .. list[1][1], guid = list[1][1], guids = all, parts = list }
			end
		end
	end
end

local function oneWayRows(rows, recs)
	local A, S, R = ns.Accounts, ns.Store, ns.Roster
	if not R then return end
	for claimer, rec in pairs(recs) do
		for _, c in ipairs(rec.chars) do
			local other = type(c) == "table" and c.guid or c
			if type(other) == "string" and other ~= claimer and R:ByGUID(claimer) and R:ByGUID(other) and not (recs[other] and S.Lists(recs[other], claimer)) then
				-- the grouping ignored it: they are in two groups (or none)
				local gc, go = A:GroupOf(claimer), A:GroupOf(other)
				if not (gc and go and gc == go) then
					rows[#rows + 1] = { kind = "oneway", key = "oneway:" .. claimer .. ":" .. other, guid = claimer, claimer = claimer,
						other = other, hasRecord = recs[other] ~= nil, guids = { claimer, other } }
				end
			end
		end
	end
end

local function firstName(row)
	return Fold(nameOf(row.guid) or "")
end

-- The rows, filtered and in a stable order: by kind, then by the name of the first character.
function Model.Rows(filter)
	if not (Model.Allowed() and ns.Accounts and ns.Store and ns.GuildKey and ns.GuildKey:Current()) then return {} end
	filter = filter or {}
	local recs = recordsOf()
	local all = {}
	groupRows(all, recs)
	oneWayRows(all, recs)
	local search = filter.search and filter.search ~= "" and Fold(filter.search) or nil
	local rows = {}
	for _, row in ipairs(all) do
		local ok = filter.kind == nil or filter.kind == "all" or filter.kind == row.kind
		if ok and search then
			ok = false
			for _, guid in ipairs(row.guids) do
				local n = nameOf(guid)
				if n and Fold(n):find(search, 1, true) then ok = true break end
			end
		end
		if ok then
			row.names = names(row.guids)
			rows[#rows + 1] = row
		end
	end
	table.sort(rows, function(a, b)
		if a.kind ~= b.kind then return Model.ORDER[a.kind] < Model.ORDER[b.kind] end
		local fa, fb = firstName(a), firstName(b)
		if fa ~= fb then return fa < fb end
		return a.key < b.key
	end)
	while #rows > Model.MAX_ROWS do rows[#rows] = nil end
	return rows
end

---------------------------------------------------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------------------------------------------------
-- Names joined with commas: at most MAX_NAMES, then "and N more".
local function joined(list)
	local shown = {}
	for i = 1, math.min(#list, Model.MAX_NAMES) do shown[i] = escape(list[i]) end
	local text = table.concat(shown, ", ")
	if #list > Model.MAX_NAMES then text = L("AL_CHARS_MORE"):format(text, #list - Model.MAX_NAMES) end
	return text
end

function Model.CharsText(row)
	if row.kind == "battletag" and row.parts then
		local parts = {}
		for i, guids in ipairs(row.parts) do parts[i] = joined(names(guids)) end
		return table.concat(parts, " / ")
	end
	return joined(row.names or names(row.guids))
end

function Model.FactText(row)
	if row.kind == "tokens" then return L("AL_FACT_TOKENS"):format(row.keys or 2) end
	if row.kind == "battletag" then return L("AL_FACT_BTAG") end
	local a, b = escape(nameOf(row.claimer) or L("AL_UNKNOWN")), escape(nameOf(row.other) or L("AL_UNKNOWN"))
	if row.hasRecord then return L("AL_FACT_ONEWAY"):format(a, b, b, a) end
	return L("AL_FACT_ONEWAY_NONE"):format(a, b, b)
end

function Model.Text(row, column)
	if column == "kind" then return L(Model.KIND_KEYS[row.kind]) end
	if column == "chars" then return Model.CharsText(row) end
	if column == "fact" then return Model.FactText(row) end
	return ""
end

-- The tooltip of a row: the whole fact and the reminder that it is a thing to check.
function Model.Tip(row)
	return { L(Model.KIND_KEYS[row.kind]), { text = Model.CharsText(row), token = "text-2" },
		{ text = Model.FactText(row), token = "text-2" }, { text = L("AL_TIP_NOTE"), token = "text-3" } }
end

function Model.Count(rows) return #rows end

if ns.addon then ns.addon.AccountLinksModel = Model end
