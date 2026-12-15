-- OwnKey: the key of this computer on the new sync engine, as its page asks for it (M30.4, SPEC-29 §10.3). Lua 5.1. The engine is off, and
-- then every function here answers nil or an empty list.
--
-- In the part `key` of the saved file, beside the key itself ({ seed, pk, made }):
--   old    { [writer] = day }: the keys that this computer had before. Only their names: the private part goes when a new one comes
--   mine   { [writer] = true }: keys of the player's other computers, as the player said
-- Nothing here gives the private part to anybody: not to the page, not to the report, not to a backup.
--
-- A new key takes the place of the old one between two moments of the node: what was written and not signed yet is written again with it
-- (Vault.Rekey), and what the old one signed stays good, because it still speaks for the same characters, until the player takes it back.
local ADDON_NAME, ns = ...
ns = ns or {}
local Eng = ns.Engine
local Live = Eng.Live
local Own = {}
ns.OwnKey, ns.modules = Own, ns.modules or {}
ns.modules.OwnKey = Own

local pairs, ipairs = pairs, ipairs
local state, Part = Live.state, Live.Part

local function saved() local db = Eng.Vault.DB(true) return db and db.key end
local function today() return Eng.Revision.Day(ns.Compat.ServerTime()) end

local function swap(key)
	local db, old = saved(), state.keys:Get()
	if old and old.writer == key:Get().writer then return nil, "same" end
	Part.stop()
	db.old, db.mine = db.old or {}, db.mine or {}
	if old then db.old[old.writer], db.mine[old.writer] = today(), true end
	db.seed, db.pk, db.made = key.db.seed, key.db.pk, key.db.made
	state.keys, state.fresh = Eng.Keys.New(db), nil
	Part.open()
	if ns.Bus then ns.Bus:Emit("KEY_CHANGED") end
	return true
end
Part.swap = swap

-- Takes a key made outside the game. `done(ok, why)`: "shape", "checksum", "same".
function Own.Paste(text, done)
	if not state.session then return done(nil, "off") end
	Live.Job("engine paste", function(yield)
		local key = Eng.Keys.New({})
		local ok, why = key:Paste(text, yield)
		if ok then ok, why = swap(key) end
		done(ok and true or nil, why)
	end)
end

-- A member's new key is made from new readings, while the old one goes on.
function Own.New()
	if not state.session or not state.keys:Get() then return false end
	state.fresh = state.fresh or Eng.Keys.New({})
	return true
end

-- What the page shows: { here, made = "game" | "outside", writer, revoked, making = 0..1 or nil, officer, needs = an officer's key }, or nil: the
-- engine is off.
function Own.State()
	if not state.session then return nil end
	local key, node = state.keys:Get(), state.node
	local making = state.fresh or not key and state.keys
	local officer = ns.Role ~= nil and ns.Role:IsOfficer() == true
	return { here = key ~= nil, writer = key and key.writer, made = key and saved().made, officer = officer, needs = officer and not state.keys:ForOfficers(),
		revoked = key ~= nil and node ~= nil and node.authority:RevokedAt(key.writer) ~= nil,
		making = making and math.min(1, making.readings / Eng.Keys.NEED) or nil }
end

-- The other keys that speak for this character, with what is known of them: { { writer, kind = "old" (this computer had it) | "mine" (the
-- player said so) | "unknown", since = day, by = { GUIDs of the officers who confirm it }, revoked } }. Those nobody knows first.
function Own.Others()
	local node, out = state.node, {}
	if not (node and node.writer) then return out end
	local A, db, me = node.authority, saved(), node.host.me()
	for writer, w in pairs(A.writers) do
		if writer ~= node.writer.key.writer and A:Speaks(writer, me) then
			local by = {}
			for leaf, guid in pairs(A.said._bind[writer] or {}) do
				local rev = guid == me and node.ledger.revs[leaf]
				if rev and node.host.roster:Member(rev.a) == "officer" then by[#by + 1] = rev.a end
			end
			local kind = db.old and db.old[writer] and "old" or db.mine and db.mine[writer] and "mine" or "unknown"
			out[#out + 1] = { writer = writer, kind = kind, since = db.old and db.old[writer] or w.chars[me] or w.seen, by = by, revoked = A:RevokedAt(writer) ~= nil }
		end
	end
	local rank = { unknown = 1, mine = 2, old = 3 }
	table.sort(out, function(a, b) if a.kind ~= b.kind then return rank[a.kind] < rank[b.kind] end return a.writer < b.writer end)
	return out
end

-- The keys that the player has to look at: unknown, and not taken back.
function Own.Strange()
	local out = {}
	for _, k in ipairs(Own.Others()) do if k.kind == "unknown" and not k.revoked then out[#out + 1] = k end end
	return out
end

-- "It is mine": the key of another computer of the player.
function Own.Know(writer)
	local db = saved()
	db.mine = db.mine or {}
	db.mine[writer] = true
	if ns.Bus then ns.Bus:Emit("KEY_CHANGED") end
end

-- Takes a key back: what it signed in the last `days` days is worth nothing, or with nil all of it. `done(ok, why)`.
local function moment(days) return days and Eng.Revision.Stamp(ns.Compat.ServerTime() - days * 86400) or 0 end
function Own.TakeBack(writer, days, done)
	local node = state.node
	if not node then return done(nil, "guild") end
	Live.Job("engine revoke", function(yield)
		local ok, why = node:Revoke(writer, moment(days), yield)
		if ns.Bus then ns.Bus:Emit("KEY_CHANGED") end
		done(ok, why)
	end)
end

-- How many records of the key stay then: done(n).
function Own.Stays(writer, days, done)
	local node = state.node
	if not node then return done(0) end
	Live.Job("engine revoke", function(yield) done(node:Stays(writer, moment(days), yield)) end)
end

-- A key by a short name that two people can compare: the first characters of its public fingerprint.
function Own.Name(writer) return (tostring(writer):sub(1, 6):gsub("[^%w]", "x")):upper() end

-- An unknown key on the player's own character: told once, and in the Action Center until it is dealt with. The notice is one of "New
-- versions" (Data/Updates.lua): a module of its own would be a new switch in Settings, also with the engine off.
Own.NOTICE = "update"
function Own.Check()
	local N = ns.Notify
	if not (N and N.Enabled() and Own.State()) then return end
	local told = N:Seen(Own.NOTICE) or {}
	for _, k in ipairs(Own.Strange()) do
		local key = "key#" .. k.writer
		if not told[key] then
			told[key] = true
			N:Post(Own.NOTICE, "key", { key = key, text = "KEY_NOTICE_STRANGER", args = { Own.Name(k.writer) }, char = ns.Compat.Player.GUID() })
		end
	end
end
-- `open`: what a click on the notice opens (UI/KeyPage.lua).
function Own.Notices(open) ns.Notify:AddKind(Own.NOTICE, { id = "key", level = "alert", group = "KEY_NOTICE_STRANGERS", open = open }) end

if ns.addon then
	ns.addon.OwnKey = Own
	if ns.Bus then
		ns.Bus:On("KEY_CHANGED", function() Own.Check() end)
		ns.Bus:On("SYNC_HELLO", function() Own.Check() end)
	end
end
