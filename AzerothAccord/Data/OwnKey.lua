-- OwnKey: the key of this computer on the new sync engine, as its page asks for it (M30.4, SPEC-29 §10.3). Lua 5.1. The engine is off, and
-- then every function here answers nil or an empty list.
--
-- In the part `key` of the saved file, beside the key itself ({ seed, pk, made }):
--   old    { [writer] = day }: the keys that this computer had before. Only their names: the private part goes when a new one comes
--   mine   { [writer] = true }: keys of the player's other computers, as the player said
--   tag    a fingerprint of the BattleTag of the player whose file this is (owner, 2026-12-16): only here, never sent
--   chars  { [GUID] = true }: the characters that played with this file and that BattleTag
--   equal  { made = n, heard = n }: keys equal to one known in the guild, for the measure B-K; no key in it
--   clash  the name of the own key after a character of another player announced it
-- Nothing here gives the private part to anybody: not to the page, not to the report, not to a backup.
--
-- The check at login (Own.Verify), every EVERY seconds until it has an answer:
--   no BattleTag or no character from the game yet   wait: never a mismatch
--   the same BattleTag, or another one on a character of `chars`   the player's file: the new BattleTag is taken without a question
--   another BattleTag on a character that this file does not know  a copied file: the engine stops, and the only window is UI/CopyWindow.lua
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

local pairs, ipairs, type = pairs, ipairs, type
local state, Part = Live.state, Live.Part

Own.TAG_WAIT = 120     -- seconds of the session that a key ready to be made waits for the BattleTag, then it is made without it
Own.EVERY = 5          -- seconds between two looks: the BattleTag at login, the own key announced by somebody else
-- What "Start again" empties, after its confirmation: every table of the account that Accord saves. The vault keeps its format and the
-- development switch; the file of the character that plays now (AzerothAccordCharDB) is this player's own, and stays.
Own.WIPE = { "AzerothAccordDB", "AzerothAccordPersonalDB", "AzerothAccordDiagDB", "AzerothAccordSyncDB" }

local function saved() local db = state.session and Eng.Vault.DB(true) return db and db.key end   -- never made while the engine is off
local function today() return Eng.Revision.Day(ns.Compat.ServerTime()) end
local function emit() if ns.Bus and not state.side then ns.Bus:Emit("KEY_CHANGED") end end
local function making() return not state.foreign and (state.fresh or not state.keys:Get() and state.keys) or nil end

local function swap(key)
	local db, old = saved(), state.keys:Get()
	if old and old.writer == key:Get().writer then return nil, "same" end
	Part.stop()
	db.old, db.mine = db.old or {}, db.mine or {}
	if old then db.old[old.writer], db.mine[old.writer] = today(), true end
	db.seed, db.pk, db.made = key.db.seed, key.db.pk, key.db.made
	state.keys, state.fresh = Eng.Keys.New(db), nil
	Part.open()
	emit()
	return true
end
Part.swap = swap

---------------------------------------------------------------------------------------------------------------------
-- No key twice in the guild (owner, 2026-12-16)
---------------------------------------------------------------------------------------------------------------------
local function count(kind)
	local db = saved()
	db.equal = type(db.equal) == "table" and db.equal or {}
	db.equal[kind] = (db.equal[kind] or 0) + 1
	return true
end

-- A character of the player: this one, one that played with this file, one of the account's list, or one that may be (not known yet is no
-- "no": alts and a second computer share a key on purpose, NET-10).
function Own.Mine(guid)
	local db, me = saved(), ns.Compat.Player.GUID()
	if guid == me or db and type(db.chars) == "table" and db.chars[guid] then return true end
	for _, c in ipairs(ns.Accounts and ns.Accounts:OwnChars() or {}) do if c.guid == guid then return true end end
	return me ~= nil and Live.SameAccount(me, guid) ~= false
end

-- A character that is not the player's among those that the key was heard from first hand.
local function stranger(w)
	for _, list in ipairs({ w.chars or {}, w.asks or {} }) do
		for guid in pairs(list) do if not Own.Mine(guid) then return guid end end
	end
end

-- Engine/Keys.lua asks it of a new key: does the guild know it already, on a character that is not the player's or on nobody yet? A key that
-- this computer has or had counts too: the readings were poor.
function Own.Taken(writer)
	local db, own = saved(), state.keys:Get()
	if own and own.writer == writer or type(db.old) == "table" and db.old[writer] then return count("made") end
	local w = (state.node and state.node.authority.writers or state.g and state.g.writers or {})[writer]
	if not w then return false end
	if stranger(w) or next(w.chars or {}) == nil and next(w.asks or {}) == nil then return count("made") end
	return false
end
Live.taken = Own.Taken

-- The BattleTag for the seed; false while it is worth waiting for it.
function Live.tag()
	local tag = ns.Compat.Player.BattleTag()
	if tag then return tag end
	if ns.Compat.Now() - (state.startedAt or 0) < Own.TAG_WAIT then return false end
	return nil
end

-- Looked at again later: a character of another player announced the key of this computer. A file copied between two people, or poor
-- readings: counted once for each key, and a new key is made; the old one is shown on the page, to be taken back.
function Own.Clash()
	local node = state.session and state.node
	local key, db = node and state.keys:Get(), node and saved()
	if not (key and db) or db.clash == key.writer then return false end
	local w = node.authority.writers[key.writer]
	if not (w and stranger(w)) then return false end
	db.clash = key.writer
	count("heard")
	Own.New()
	emit()
	return true
end

function Own.Equal()
	local db = saved()
	local e = db and type(db.equal) == "table" and db.equal or {}
	return { made = e.made or 0, heard = e.heard or 0 }
end

---------------------------------------------------------------------------------------------------------------------
-- Whose file this is (owner, 2026-12-16)
---------------------------------------------------------------------------------------------------------------------
local function fingerprint(tag)
	local h = ns.Hash.SHA256("AzAccord/tag/1\0" .. tag)
	return h and Eng.Bytes.ToText(h:sub(1, 9)) or nil
end

-- "wait", "ok" or "foreign" (also in Own.verdict); nil while the engine is off. Nothing is deleted here: only the window's button does, after
-- its confirmation.
local function verify()
	if not state.session then return nil end
	if state.foreign then return "foreign" end
	local tag, me, db = ns.Compat.Player.BattleTag(), ns.Compat.Player.GUID(), saved()
	local print = tag and fingerprint(tag)
	if not (print and me and db) then return "wait" end
	db.chars = type(db.chars) == "table" and db.chars or {}
	if db.tag ~= nil and db.tag ~= print and not db.chars[me] then
		state.foreign = true
		Part.stop()
		emit()
		if ns.CopyWindow and not state.side then ns.CopyWindow:Open() end   -- side by side the engine only stops
		return "foreign"
	end
	db.tag, db.chars[me] = print, true
	return "ok"
end
function Own.Verify() Own.verdict = verify() return Own.verdict end
function Own.Foreign() return state.session ~= nil and state.foreign == true and not state.side end

-- "Start again", confirmed in the window: the tables of Own.WIPE go, the interface is loaded again, and a new key is made from nothing.
function Own.StartAgain()
	if not Own.Foreign() then return false end
	local vault = Eng.Vault.DB(true)
	for _, name in ipairs(Own.WIPE) do _G[name] = nil end
	_G[Eng.Vault.VARIABLE] = { format = vault.format, run = vault.run }
	if type(ReloadUI) == "function" then ReloadUI() end
	return true
end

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

-- A new key is made from new readings, while the old one goes on: members and officers.
function Own.New()
	if not state.session or state.foreign or not state.keys:Get() then return false end
	state.fresh = state.fresh or Eng.Keys.New({})
	return true
end

-- Some seconds of mouse movement on the page Key: each new position is one reading of the key being made. Never written anywhere.
function Own.Stir(x, y)
	local k = state.session and making()
	if not k then return false end
	k:Stir(("%.6f %s %s"):format(ns.Compat.Millis(), tostring(x), tostring(y)))
	return true
end

-- What the page shows: { here, made = "game" | "outside", writer, revoked, making = 0..1 or nil, full (no free key after Keys.TRIES), clash,
-- officer }, or nil: the engine is off.
function Own.State()
	if not state.session then return nil end
	local key, node, db = state.keys:Get(), state.node, saved()
	local k = making()
	local revoked = function(writer) return node ~= nil and node.authority:RevokedAt(writer) ~= nil end
	return { here = key ~= nil, writer = key and key.writer, made = key and db.made, officer = ns.Role ~= nil and ns.Role:IsOfficer() == true,
		revoked = key ~= nil and revoked(key.writer), clash = db.clash ~= nil and not revoked(db.clash), foreign = state.foreign == true,
		making = k and math.min(1, k.readings / Eng.Keys.NEED) or nil, full = k ~= nil and (k.tries or 0) >= Eng.Keys.TRIES }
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
	emit()
end

-- Takes a key back: what it signed in the last `days` days is worth nothing, or with nil all of it. `done(ok, why)`. `guid`: the officer whose
-- key the Guild Master takes back; their record `_revoke` counts at once for everybody (Engine/Authority.lua), and the officer makes a new key.
local function moment(days) return days and Eng.Revision.Stamp(ns.Compat.ServerTime() - days * 86400) or 0 end
local function master(node, writer, guid, t, yield)
	local pk = node.authority:PublicKey(writer)
	if not (node.writer and state.roster:Rank(node.host.me()) == 0) then return nil, "authority" end
	if not pk then return nil, "unknown" end
	local names = t > 0 and node.keep:GoodNames(writer, t, pk, node.guild, yield) or ""
	local leaf, why = node:Write("_revoke", writer .. ":" .. guid .. ":" .. node.writer.key.writer, { t = t, g = names })
	return leaf and true or nil, why
end
function Own.TakeBack(writer, days, done, guid)
	local node = state.node
	if not node then return done(nil, "guild") end
	Live.Job("engine revoke", function(yield)
		local ok, why
		if guid and guid ~= node.host.me() then ok, why = master(node, writer, guid, moment(days), yield)
		else ok, why = node:Revoke(writer, moment(days), yield) end
		emit()
		done(ok, why)
	end)
end

-- For the Guild Master's page: the officers of the roster, each with the keys that this computer heard from them first hand or that are
-- confirmed for them: { { guid, name, master, me, keys = { { writer, guid, confirmed, master, n, revoked } } } }, the Guild Master first. nil
-- while the guild or the roster is not here. An officer with no key here may have one that this computer did not hear yet.
function Own.Officers()
	local node, roster = state.node, state.roster
	local picture = node and roster and roster:Current()
	if not picture then return nil end
	local A, me, out = node.authority, node.host.me(), {}
	for guid, m in pairs(picture.members) do
		if roster:Member(guid) == "officer" then
			local row = { guid = guid, name = m.name, master = m.rank == 0, me = guid == me, keys = {} }
			for writer, w in pairs(A.writers) do
				local ok = A:Confirmed(writer, guid)
				if w.chars[guid] or ok then
					local n, gm = A:Voices("_bind", writer, guid)
					row.keys[#row.keys + 1] = { writer = writer, guid = guid, kind = "officer", confirmed = ok == true, master = gm, n = n, revoked = A:RevokedAt(writer) ~= nil }
				end
			end
			table.sort(row.keys, function(a, b) return a.writer < b.writer end)
			out[#out + 1] = row
		end
	end
	table.sort(out, function(a, b) if a.master ~= b.master then return a.master end return tostring(a.name) < tostring(b.name) end)
	return out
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
	if state.side or not (N and N.Enabled() and Own.State()) then return end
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
-- With the engine on only: nothing of this runs, shows or waits while it is off.
if ns.OnEnable then
	ns.OnEnable(function()
		if not state.session then return end
		ns.Compat.NewTicker(Own.EVERY, function() if Own.Verify() ~= "foreign" then Own.Clash() end end)
	end)
end
