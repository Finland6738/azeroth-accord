-- AddonPins: the addons the officers pin for the whole guild, "everyone should have these" (SPEC-13 §8.8, ADR 0033).
-- Lua 5.1.
--
-- Record    "pins" of the data set `addonpins` (Net/Store.lua): { l = { { folder, title | nil }, ... } sorted by folder },
--           at most MAX entries; an empty list unpins everything. Written and passed on only by officers and the Guild
--           Master (NET-12, authorAny). One record for the whole list: of two changes made at the same moment the later
--           revision wins and the other is lost; the officer sees the list and pins again. A summary kind of its own, so a
--           client without the set compares the same summaries as before.
-- Writing   :Set(folder, on, title) by an officer, from the list of the addons that members use.
-- Missing   :Missing(folder): the accounts that share their addon list and lack a pinned one, as the officers see them,
--           with the character that is online.
-- Asking    :Ask(folder, account) sends APIN { f = folder } by WHISPER to that character; its client shows a notice
--           (`addons.pin`) when the sender is an officer, the addon is pinned there, it is not loaded there and no notice
--           for it came in the last EVERY seconds. The officer's client asks one account for one addon once per EVERY.
--           The whisper of the game is never sent by the addon: :Whisper opens the chat box with the text typed in.
-- Kept      GuildKey:Data().addonPins = { sent = { [folder] = { [account] = t } }, got = { [folder] = t } }, local.
-- Switch: Features.On("census"). Demo mode sends nothing.
-- Bus: PINS_CHANGED() the pinned list changed, or a request went out.
local ADDON_NAME, ns = ...
ns = ns or {}
local Pins = {}
ns.AddonPins, ns.modules = Pins, ns.modules or {}
ns.modules.AddonPins = Pins

local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring
local floor, huge = math.floor, math.huge
local sort = table.sort

Pins.SET = "addonpins"
Pins.ID = "pins"
Pins.MAX = 20
Pins.EVERY = 86400       -- one request per account and addon, and one notice per addon, in this many seconds

local function compat() return ns.Compat end
local function store() return ns.Store end
local function census() return ns.Census end
local function serverTime() return compat().ServerTime() end
local function emit(event) if ns.Bus then ns.Bus:Emit(event) end end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function lower(s) return type(s) == "string" and s:lower() or "" end

function Pins.Enabled() return census() ~= nil and census().Enabled() end

-- true when this character may pin and ask: an officer or the Guild Master.
function Pins.CanPin()
	return Pins.Enabled() and ns.Role ~= nil and ns.Role:IsOfficer() == true
end

ns.Store.Define("addonpins", {   -- the addons the officers pin for the guild (SPEC-13 §8.8): "pins", { l = { { folder, title } } }
	feature = "census",
	maxBytes = 3072,
	authority = function() return true end,    -- written and passed on only by officers (NET-12)
	authorAny = true,                          -- the list stays valid after its officer was demoted
	owner = function(rec) return Pins.ValidRecord(rec) end,
})

-- The owner rule of the set (Net/Store.lua).
function Pins.ValidRecord(rec)
	local C = census()
	if not C or type(rec) ~= "table" or rec.id ~= Pins.ID then return false end
	local l = rec.l
	if type(l) ~= "table" or #l > Pins.MAX then return false end
	local keys = 0
	for k in pairs(l) do
		if type(k) ~= "number" or k ~= floor(k) or k < 1 or k > #l then return false end
		keys = keys + 1
	end
	if keys ~= #l then return false end
	local seen = {}
	for i = 1, #l do
		local e = l[i]
		if type(e) ~= "table" or not C.ValidFolder(e[1]) or seen[e[1]] then return false end
		seen[e[1]] = true
		for k in pairs(e) do
			if k ~= 1 and k ~= 2 then return false end
		end
		if e[2] ~= nil and not C.ValidTitle(e[2]) then return false end
	end
	return true
end

-- The pinned addons: { { folder = , title = | nil }, ... } by folder.
function Pins:List()
	local out = {}
	if not Pins.Enabled() then return out end
	local rec = store() and store():Get(Pins.SET, Pins.ID)
	if not (rec and Pins.ValidRecord(rec)) then return out end
	for _, e in ipairs(rec.l) do out[#out + 1] = { folder = e[1], title = e[2] } end
	return out
end

function Pins:Entry(folder)
	for _, p in ipairs(self:List()) do
		if p.folder == folder then return p end
	end
	return nil
end

function Pins:IsPinned(folder) return self:Entry(folder) ~= nil end

-- Pins (`on`) or unpins an addon. Returns true, or false and a reason: "off", "officer", "folder", "full", or one of
-- Store:Put. `title`: the one the list shows, kept so the addon keeps its name when nobody uses it any more.
function Pins:Set(folder, on, title)
	if not Pins.Enabled() then return false, "off" end
	if not Pins.CanPin() then return false, "officer" end
	local C = census()
	if not C.ValidFolder(folder) then return false, "folder" end
	local l, found = {}, false
	for _, p in ipairs(self:List()) do
		if p.folder == folder then found = true
		else l[#l + 1] = { p.folder, p.title } end
	end
	if on then
		if found then return true end
		if #l >= Pins.MAX then return false, "full" end
		l[#l + 1] = { folder, C.CleanTitle(title, folder) }
	elseif not found then
		return true
	end
	sort(l, function(a, b) return a[1] < b[1] end)
	local rec, why = store():Put(Pins.SET, Pins.ID, { l = l })
	if not rec and why == "size" then   -- twenty long titles do not fit: the folder names alone do
		for _, e in ipairs(l) do e[2] = nil end
		rec, why = store():Put(Pins.SET, Pins.ID, { l = l })
	end
	if not rec then return false, why end
	emit("PINS_CHANGED")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Who lacks a pinned addon, and asking them
---------------------------------------------------------------------------------------------------------------------
local function book()
	local data = ns.GuildKey and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.addonPins) ~= "table" then data.addonPins = {} end
	local b = data.addonPins
	if type(b.sent) ~= "table" then b.sent = {} end
	if type(b.got) ~= "table" then b.got = {} end
	return b
end

-- When this client asked `account` for `folder`, if that was in the last EVERY seconds.
function Pins:AskedAt(folder, account)
	local b = book()
	local t = b and type(b.sent[folder]) == "table" and b.sent[folder][account]
	if t and serverTime() - t < Pins.EVERY then return t end
	return nil
end

-- The characters of every account in the roster: account key -> { online = entry | nil, hours = since seen }.
local function presence()
	local out = {}
	for _, e in ipairs(ns.Roster and ns.Roster:Members() or {}) do
		if e.guid and not e.notInGuild then
			local key = ns.Accounts and ns.Accounts:AccountKey(e.guid) or e.guid
			local p = out[key]
			if not p then p = { hours = huge } out[key] = p end
			if e.online then
				local main = ns.Accounts and ns.Accounts:MainOf(e.guid)
				if not p.online or (main and main.guid == e.guid) then p.online = e end
			end
			if (e.lastOnlineHours or huge) < p.hours then p.hours = e.lastOnlineHours end
		end
	end
	return out
end

-- The accounts that share their addon list and lack `folder` (Census:Without: for a member only the own one):
-- { { account, name, own, online, char (the full name of the online character, else nil), as (its short name when it is
--     not `name`), hours (since last seen, offline, or nil), asked (when this client asked, or nil) }, ... }, the
-- online ones first, then by name.
function Pins:Missing(folder)
	local out = {}
	if not Pins.Enabled() then return out end
	local here = presence()
	for _, w in ipairs(census():Without(folder)) do
		local p = here[w.account] or {}
		local on = p.online
		local short = on and (on.short or on.name)
		out[#out + 1] = { account = w.account, name = w.name, own = w.own, online = on ~= nil, char = on and on.name,
			as = (short and short ~= w.name) and short or nil, hours = (not on and p.hours ~= huge) and p.hours or nil,
			asked = self:AskedAt(folder, w.account) }
	end
	sort(out, function(a, b)
		if a.online ~= b.online then return a.online end
		local c = ns.Normalize.Collate(a.name, b.name) if c ~= 0 then return c < 0 end
		return tostring(a.account) < tostring(b.account)
	end)
	return out
end

local function send(target, folder)
	if demo() or not ns.Transport then return nil, "off" end
	return ns.Transport:Send("WHISPER", { t = "APIN", f = folder },
		{ target = target, key = "APIN|" .. folder .. "|" .. lower(target) })
end

local function ask(self, folder, w)
	if w.own then return false, "own" end
	if not w.online then return false, "offline" end
	if w.asked then return false, "asked" end
	local ok, why = send(w.char, folder)
	if not ok then return false, why or "off" end
	local b = book()
	if b then
		if type(b.sent[folder]) ~= "table" then b.sent[folder] = {} end
		b.sent[folder][w.account] = serverTime()
	end
	return true
end

-- Asks one account that lacks the pinned `folder` to install it. Returns true, or false and a reason: "officer",
-- "pin", "missing" (it does not lack it), "own", "offline", "asked", or a Transport reason.
function Pins:Ask(folder, account)
	if not Pins.CanPin() then return false, "officer" end
	if not self:IsPinned(folder) then return false, "pin" end
	for _, w in ipairs(self:Missing(folder)) do
		if w.account == account then
			local ok, why = ask(self, folder, w)
			if ok then emit("PINS_CHANGED") end
			return ok, why
		end
	end
	return false, "missing"
end

-- Asks everybody online who lacks `folder` and was not asked lately. Returns how many requests went out.
function Pins:AskAll(folder)
	if not (Pins.CanPin() and self:IsPinned(folder)) then return 0 end
	local n = 0
	for _, w in ipairs(self:Missing(folder)) do
		if ask(self, folder, w) then n = n + 1 end
	end
	if n > 0 then emit("PINS_CHANGED") end
	return n
end

-- The name of the addon as the guild pinned it.
function Pins:Name(folder)
	local p = self:Entry(folder)
	return p and p.title or folder
end

-- Opens the chat box with a whisper to `char` about `folder` typed in; the officer sends it. Runs in a click.
function Pins:Whisper(char, folder)
	local name = (self:Name(folder):gsub("|", ""))
	return compat().Chat.OpenWhisper(char, ns.L["ADDONS_WHISPER"]:format(name))
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------------------------------------------------
-- true when this character has `folder` loaded.
local function loaded(folder)
	for _, e in ipairs(census():Own() or {}) do
		if e[1] == folder then return true end
	end
	return false
end

function Pins:OnAsk(msg, sender, dist)
	if dist ~= "WHISPER" or not Pins.Enabled() or demo() then return false end
	local member = store() and store():Member(sender)
	if not (member and member.officer) then return false end
	local folder = msg.f
	if not self:IsPinned(folder) or loaded(folder) then return false end
	local b = book()
	if not b then return false end
	local t = serverTime()
	if b.got[folder] and t - b.got[folder] < Pins.EVERY then return false end
	b.got[folder] = t
	local N = ns.Notify
	if N then
		local short = (member.name:match("^[^%-]+") or member.name)
		N:Post("addons", "pin", { key = "pin#" .. folder, view = "addons", text = "ADDONS_NOTICE_PIN",
			args = { short, (self:Name(folder):gsub("|", "")) },
			still = function() return Pins:IsPinned(folder) and not loaded(folder) end })
	end
	return true
end

if ns.Codec then ns.Codec:RegisterType("APIN", { f = "string" }) end

if ns.Notify then
	ns.Notify:Register("addons", { label = "VIEW_ADDONS", order = 28, feature = "census",
		mute = { on = function() return Pins.Enabled() end, done = "ADDONS_NOTICE_MUTED" },
		kinds = { { id = "pin", level = "alert", off = "SET_NOTICE_ADDONS_PIN", group = "ADDONS_NOTICE_PIN_MANY" } } })
end

if ns.addon then
	ns.addon.AddonPins = Pins
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) == "table" and msg.t == "APIN" then Pins:OnAsk(msg, sender, dist) end
		end)
		ns.Bus:On("STORE_CHANGED", function(set) if set == Pins.SET then emit("PINS_CHANGED") end end)
	end
end
