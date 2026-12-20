-- ItemLevel: the average item level in the own `accounts` record, and a guildmate's equipment on request (M19.6;
-- SPEC-23 §6). Lua 5.1.
--
-- The one datum of the Personal section that travels (PER-01), behind the switch `personal` of Core/Features.lua (no
-- switch of the player, ADR 0031):
--   Item level  the average item level of what the character WEARS (Compat.Player.ItemLevel: the second value of
--               GetAverageItemLevel, rounded down, 1-1000). Read READ_DELAY seconds after login (the equipment links are
--               not ready at login) and EVENT_DELAY seconds after PLAYER_EQUIPMENT_CHANGED / PLAYER_AVG_ITEM_LEVEL_UPDATE.
--               Data/Accounts.lua puts it in the field `il` of the own record (ItemLevel:ForRecord); a value that differs
--               from the one published calls Accounts:ItemLevelChanged (at most one publication per Accounts.IL_MIN).
--               Others read it with ItemLevel:Of(guid): the member card, the roster, the line-up of M10 and the requests
--               of the M18 finder. Nothing new is sent for it: it rides on the record the character already publishes.
--   Equipment   on request only (SPEC-23 §6.2, Q109): the member card's *Ask for equipment* whispers GEAR k = "ask" to a
--               member who is online with Accord (one request per member every ASK_EVERY seconds). The other player gets a
--               notice whose button *Share* accepts, every time (no "always"); the box closed without it, or PENDING
--               seconds without an answer, declines. Accept whispers GEAR k = "data" with the worn items
--               ({ s = slot, i = item, e = enchantment }, at most MAX_ITEMS) and the item level; decline whispers
--               k = "no". The asker keeps an answer only in memory, only for a request it made, and drops the items when
--               the card closes (ItemLevel:Forget). An answer nobody asked for, or from outside the guild, is dropped.
-- Off: nothing is read, written, shown, sent or answered.
-- Bus: ITEM_LEVEL_CHANGED(il) the own value read changed; GEAR_UPDATED(guid) a request or its answer changed.
local ADDON_NAME, ns = ...
ns = ns or {}
local IL = {}
ns.ItemLevel, ns.modules = IL, ns.modules or {}
ns.modules.ItemLevel = IL

local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber
local floor, min, sort = math.floor, math.min, table.sort

IL.READ_DELAY = 10      -- seconds after login before the first reading (the links are not ready at login)
IL.EVENT_DELAY = 2      -- seconds after a change of equipment
IL.ASK_EVERY = 600      -- one request per member every 10 minutes, in both directions (SPEC-23 §6.2)
IL.PENDING = 120        -- seconds the asked player has to accept; then the request is declined
IL.ANSWER_WAIT = 150    -- seconds the asker waits for an answer
IL.SHARE_SECONDS = 30   -- the box of the request stays this long
IL.MAX_ITEMS = 19       -- the game's equipment slots
IL.ITEM_MAX = 2 ^ 31    -- an item or enchantment number above this is not one
IL.MODULE = "gear"
IL.TYPE = "GEAR"

local state = {
	il = nil, readAt = nil, started = false, timer = false,
	asked = {},     -- guid -> { status = "asked" | "no" | "data" | "timeout" | "seen", at, name, items?, il?, answeredAt? }
	pending = {},   -- guid -> { name, at }: the requests this player has not answered yet
	heard = {},     -- guid -> when its last request was heard (the receiving side of ASK_EVERY)
	stats = { reads = 0, changes = 0, asks = 0, asksHeard = 0, shared = 0, declined = 0, answers = 0, ignored = 0 },
}
IL.state = state

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function L(key) return ns.L and ns.L[key] or key end
local function say(text) if ns.addon and text then ns.addon:Print(text) end end
local function me() return compat() and compat().Player.GUID() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

function IL.Enabled() return ns.Features ~= nil and ns.Features.On("personal") end

-- A whole number between 1 and 1000, else nil.
function IL.Valid(v)
	if type(v) ~= "number" or v ~= floor(v) or v < 1 or v > ((ns.Accounts and ns.Accounts.IL_MAX) or 1000) then return nil end
	return v
end

---------------------------------------------------------------------------------------------------------------------
-- The own item level
---------------------------------------------------------------------------------------------------------------------
-- The value of the own record as published (nil before the first one with `il`).
local function published()
	local S, guid = ns.Store, me()
	local rec = S and guid and S:Get("accounts", guid)
	return rec and IL.Valid(rec.il) or nil
end

-- Keeps the reading also in the character's own registry entry, on this computer only (#504, SPEC-23 §6.3): My characters
-- shows it with its age for every character of the account, in the guild or not. The `il` field of the `accounts` record
-- is untouched. Returns whether the part was written.
local function keepLocal(v)
	local R, guid = ns.Characters, me()
	if not (R and R.Enabled() and guid) or demo() then return false end
	if not R:Get(guid) and not R:RecordSelf() then return false end
	return R:SetPart(guid, "il", { v = v })
end

-- Reads the game's value. A value different from the published one goes out (Accounts:ItemLevelChanged). Returns the
-- value held after the reading.
function IL:Read()
	if not IL.Enabled() then return nil end
	state.stats.reads = state.stats.reads + 1
	local v = compat().Player.ItemLevel()
	if not v then return state.il end
	local before = state.il
	state.il, state.readAt = v, compat().ServerTime()
	keepLocal(v)
	if before ~= v then emit("ITEM_LEVEL_CHANGED", v) end
	if v ~= published() and ns.Accounts and ns.Accounts.ItemLevelChanged then
		state.stats.changes = state.stats.changes + 1
		ns.Accounts:ItemLevelChanged()
	end
	return v
end

-- The value for the own record: the last reading, else the one already published (a publication before the first
-- reading keeps it); nil while the switch is off.
function IL:ForRecord()
	if not IL.Enabled() then return nil end
	return state.il or published()
end

-- A change of equipment: one reading EVENT_DELAY seconds later (not before the first reading after login).
function IL:Soon()
	if state.timer or not state.started or not IL.Enabled() then return false end
	state.timer = true
	local ok = compat().After(IL.EVENT_DELAY, function()
		state.timer = false
		IL:Read()
	end)
	if not ok then state.timer = false end
	return ok and true or false
end

-- At login (and after /reload): the first reading READ_DELAY seconds later.
function IL:Start()
	if not IL.Enabled() then return false end
	return compat().After(IL.READ_DELAY, function()
		state.started = true
		IL:Read()
	end) and true or false
end

-- The item level of a character: its value and where it comes from ({ own = true } for the logged-in character, else
-- its `accounts` record: time and author for the provenance label), or nil.
function IL:Of(guid)
	if not IL.Enabled() or type(guid) ~= "string" then return nil end
	if guid == me() then
		local v = state.il or published()
		return v, { own = true, time = state.readAt }
	end
	local rec = ns.Store and ns.Store:Get("accounts", guid)
	if not rec or rec.del == true then return nil end
	local v = ns.Accounts and ns.Accounts.ItemLevelOf(rec) or IL.Valid(rec.il)
	if not v then return nil end
	return v, { time = rec.time, author = rec.author }
end

-- The average of the known item levels of a list of GUIDs: average (rounded down), how many were known; nil, 0 when
-- none.
function IL:Average(guids)
	local sum, n = 0, 0
	for _, guid in ipairs(guids or {}) do
		local v = self:Of(guid)
		if v then sum, n = sum + v, n + 1 end
	end
	if n == 0 then return nil, 0 end
	return floor(sum / n), n
end

---------------------------------------------------------------------------------------------------------------------
-- The equipment on request (GEAR)
---------------------------------------------------------------------------------------------------------------------
local function send(target, fields)
	if not IL.Enabled() or demo() or not ns.Transport then return nil, "off" end
	fields.t = IL.TYPE
	return ns.Transport:Send("WHISPER", fields, { target = target, key = IL.TYPE .. "|" .. tostring(target):lower() .. "|" .. fields.k })
end

-- The worn items of an answer, made safe: { { s, i, e? }, ... } sorted by slot, at most MAX_ITEMS, one per slot; nil when
-- `g` is not a list. An entry that is not an item is left out.
function IL.ValidItems(g)
	if type(g) ~= "table" then return nil end
	local out, seen = {}, {}
	for n = 1, min(#g, IL.MAX_ITEMS) do
		local x = g[n]
		local s, i, e = type(x) == "table" and x.s, type(x) == "table" and x.i, type(x) == "table" and x.e
		if type(s) == "number" and s == floor(s) and s >= 1 and s <= IL.MAX_ITEMS and not seen[s]
			and type(i) == "number" and i == floor(i) and i >= 1 and i < IL.ITEM_MAX then
			seen[s] = true
			if not (type(e) == "number" and e == floor(e) and e >= 1 and e < IL.ITEM_MAX) then e = nil end
			out[#out + 1] = { s = s, i = i, e = e }
		end
	end
	sort(out, function(a, b) return a.s < b.s end)
	return out
end

-- The request to `guid` and its answer, or nil: { status, at, items?, il?, answeredAt? }.
function IL:Status(guid) return guid and state.asked[guid] or nil end

-- Whether this player can ask `guid` now: true, or false plus a reason ("off", "demo", "self", "member", "offline",
-- "addon", "wait") and, for "wait", the seconds left.
function IL:CanAsk(guid)
	if not IL.Enabled() then return false, "off" end
	if demo() then return false, "demo" end
	if type(guid) ~= "string" or guid == me() then return false, "self" end
	local e = ns.Roster and ns.Roster:Member(guid)
	if not e or e.notInGuild or not e.name then return false, "member" end
	if not (ns.Store and ns.Store:Get("accounts", guid)) then return false, "addon" end
	if not e.online then return false, "offline" end
	local a = state.asked[guid]
	if a then
		local left = IL.ASK_EVERY - (compat().Now() - a.at)
		if left > 0 then return false, "wait", left end
	end
	return true
end

-- *Ask for equipment*: whispers GEAR k = "ask". Returns true, or false plus a reason of CanAsk or of the transport.
function IL:Ask(guid)
	local ok, why, left = self:CanAsk(guid)
	if not ok then return false, why, left end
	local e = ns.Roster:Member(guid)
	local item, err = send(e.name, { k = "ask" })
	if not item then return false, err end
	local t = compat().Now()
	state.asked[guid] = { status = "asked", at = t, name = e.name }
	state.stats.asks = state.stats.asks + 1
	emit("GEAR_UPDATED", guid)
	compat().After(IL.ANSWER_WAIT, function()
		local a = state.asked[guid]
		if a and a.at == t and a.status == "asked" then
			a.status = "timeout"
			emit("GEAR_UPDATED", guid)
		end
	end)
	return true
end

-- The card closed: the items of an answer are not kept (only the time of the request, for ASK_EVERY).
function IL:Forget(guid)
	local a = guid and state.asked[guid]
	if a and a.status == "data" then
		a.items, a.il, a.status = nil, nil, "seen"
		return true
	end
	return false
end

-- The request of `guid` this player has not answered yet, or nil.
function IL:Pending(guid) return guid and state.pending[guid] or nil end

local function guidOfEntry(entry) return type(entry) == "table" and type(entry.key) == "string" and entry.key:match("^gear#(.-)#") or nil end
IL.GuidOfEntry = guidOfEntry

-- *Share*: the worn items go to the player who asked. Returns true, or false plus a reason ("gone", or the transport's).
function IL:Accept(guid)
	local p = guid and state.pending[guid]
	if not p then return false, "gone" end
	state.pending[guid] = nil
	local items = {}
	for n, x in ipairs(compat().Container.WornItems()) do
		if n > IL.MAX_ITEMS then break end
		items[n] = x
	end
	local ok, why = send(p.name, { k = "data", g = items, il = state.il or published() })
	if not ok then return false, why end
	state.stats.shared = state.stats.shared + 1
	return true
end

-- The request declined (the box closed without *Share*, or PENDING passed): k = "no".
function IL:Decline(guid)
	local p = guid and state.pending[guid]
	if not p then return false, "gone" end
	state.pending[guid] = nil
	state.stats.declined = state.stats.declined + 1
	send(p.name, { k = "no" })
	return true
end

local function centre()
	local N = ns.Notify
	return N and N.Enabled() and N or nil
end

local function onAsk(sender, member)
	local guid, t = member.guid, compat().Now()
	local last = state.heard[guid]
	if (last and t - last < IL.ASK_EVERY) or state.pending[guid] then
		state.stats.ignored = state.stats.ignored + 1
		return
	end
	state.heard[guid] = t
	state.stats.asksHeard = state.stats.asksHeard + 1
	state.pending[guid] = { name = sender, at = t }
	local N = centre()
	if not N then   -- nobody can click Share: declined at once
		IL:Decline(guid)
		return
	end
	N:Post(IL.MODULE, "ask", { key = "gear#" .. guid .. "#" .. t, text = "GEAR_NOTICE_ASK",
		args = { member.short or member.name or sender }, char = me(),
		still = function() return state.pending[guid] ~= nil and state.pending[guid].at == t end })
	compat().After(IL.PENDING, function()
		local p = state.pending[guid]
		if p and p.at == t then IL:Decline(guid) end
	end)
end

local function onAnswer(msg, member)
	local a = state.asked[member.guid]
	if not (a and (a.status == "asked" or a.status == "timeout")) then   -- nobody asked for it
		state.stats.ignored = state.stats.ignored + 1
		return
	end
	local who = member.short or member.name or "?"
	if msg.k == "no" then
		a.status = "no"
		say(L("GEAR_ANSWER_NO"):format(who))
	else
		local items = IL.ValidItems(msg.g)
		if not items then
			state.stats.ignored = state.stats.ignored + 1
			return
		end
		a.status, a.items, a.il = "data", items, IL.Valid(msg.il)
		say(L("GEAR_ANSWER_DATA"):format(who))
	end
	a.answeredAt = compat().ServerTime()
	state.stats.answers = state.stats.answers + 1
	emit("GEAR_UPDATED", member.guid)
end

function IL:OnMessage(msg, sender, dist)
	if dist ~= "WHISPER" or not IL.Enabled() then return end
	if ns.Transport and ns.Transport.IsSelf and ns.Transport.IsSelf(sender) then return end
	local member = ns.Store and ns.Store:Member(sender)
	if not (member and type(member.guid) == "string") or member.guid == me() then
		state.stats.ignored = state.stats.ignored + 1
		return
	end
	if msg.k == "ask" then onAsk(sender, member)
	elseif msg.k == "data" or msg.k == "no" then onAnswer(msg, member)
	else state.stats.ignored = state.stats.ignored + 1 end
end

-- A change of guild: nothing of the old one is kept.
function IL:Reset()
	state.asked, state.pending, state.heard = {}, {}, {}
end

-- Counts only: never a name, a GUID or an item (SPEC-09 §6).
function IL:DebugLines()
	local s = state.stats
	return { ("Item level: %s; read %d (%s), changes %d; equipment asked %d, requests heard %d, shared %d, declined %d, answers %d, ignored %d"):format(
		IL.Enabled() and "on" or "off", s.reads, state.il and "known" or "not known", s.changes, s.asks, s.asksHeard, s.shared,
		s.declined, s.answers, s.ignored) }
end

if ns.Codec then ns.Codec:RegisterType(IL.TYPE, { k = "string" }) end

if ns.Notify then
	ns.Notify:Register(IL.MODULE, { label = "NOTICE_MODULE_GEAR", order = 59, feature = "personal",
		-- a request is never saved: its notice leaves the history at logout, and after PENDING
		session = IL.PENDING,
		open = function() end,
		kinds = {
			{ id = "ask", level = "normal",
				action = { label = "GEAR_SHARE", seconds = IL.SHARE_SECONDS,
					valid = function(entry) local g = guidOfEntry(entry) return g ~= nil and IL:Pending(g) ~= nil end,
					run = function(entry)
						local ok = IL:Accept(guidOfEntry(entry))
						say(ok and L("GEAR_SHARED") or L("GEAR_SHARE_FAILED"))
					end,
					dismiss = function(entry) IL:Decline(guidOfEntry(entry)) end } },
		} })
end

-- The local copy of the own reading is a part of the registry (#504): its age is the time of the last reading.
if ns.Characters then
	ns.Characters:RegisterPart("il", { reads = "10 s after login, PLAYER_EQUIPMENT_CHANGED, PLAYER_AVG_ITEM_LEVEL_UPDATE",
		shows = "#504 My characters" })
end

if ns.addon then
	ns.addon.ItemLevel = IL
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) == "table" and msg.t == IL.TYPE then IL:OnMessage(msg, sender, dist) end
		end)
		ns.Bus:On("GUILD_CHANGED", function() IL:Reset() end)
	end
	ns.EmbedEvents(IL)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not IL.Enabled() then return end
			IL:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function() IL:Soon() end)
			IL:RegisterEvent("PLAYER_AVG_ITEM_LEVEL_UPDATE", function() IL:Soon() end)
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Item level", function() return IL:DebugLines() end) end
			IL:Start()
		end)
	end
end
