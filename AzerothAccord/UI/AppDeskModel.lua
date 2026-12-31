-- AppDeskModel: what the officers' table of applications shows and does, without frames (M22.3; SPEC-25 §15.9; ADR 0038,
-- ADR 0023; SPEC-10 Q234-Q236; owner's decisions 3, 4, 6, 9 and 10 of docs/roadmap/M22-guild-applications.md). Lua 5.1.
-- The data is Data/AppInbox.lua (M22.1): this file reads it, says what each row and button shows, and does what a button
-- does, so the tests check it without a window. Only the GM and the officers act (the Store refuses the rest).
--
--   Desk.Enabled(), Desk.CanSee()          the switch `applications` is on and the player is an officer
--   Desk.Rows(filter, search, now)         the rows of a filter: "open" | "accepted" | "declined" | "closed" | "all" |
--                                          "archived" (an application no longer open can be archived; `all` leaves them out)
--   Desk.Counts(now)                       { open, accepted, declined, closed, all, archived }
--                                          In every row `who` is the stored name, for what acts or looks up, and `name` the
--                                          one to show (Compat.ShownName)
--   Desk.BlockedRows()                     { who, name, by (name of the officer), at, day, token } newest first
--   Desk:Whisper(id, click), Desk:Invite(id, click)         the player's chat box / the game's guild invite
--   Desk:ReplyText(id), Desk:SaveReply(text), Desk:ResetReply(), Desk:Reply(id, text, click)
--   Desk:Decline(id, click), Desk:Archive(id, click), Desk:Unarchive(id, click)
--   Desk:AskBlock(id) -> text, Desk:ConfirmBlock(click), Desk:Unblock(who, click)
--   Desk.Notice(id)                        the toast of a new application (Notify module "apps", kind "new")
--   Desk.ActionRows(now)                   the Action Center's row of the open applications (provider "apps", #529)
-- Every button that acts on the game or on the roster takes `click`: true from the button's OnClick, nothing else. Without
-- it nothing happens ("click"): the addon never invites, whispers or answers on its own (ADR 0023).
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Desk = {}
ns.AppDesk, ns.modules = Desk, ns.modules or {}
ns.modules.AppDesk = Desk

local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring
local concat = table.concat

Desk.FILTERS = { "open", "accepted", "declined", "closed", "all", "archived" }
Desk.REPLY_MAX = 200           -- characters of the reply text: it is one whisper (255 with "/w <name> ")
Desk.MESSAGE_CELL = 120        -- characters of the message in the cell; the tooltip has it whole
Desk.MODULE = "apps"
Desk.NOTICE_TEXT = "APPDESK_NOTICE"     -- the locale key of the toast (the arguments: the player, class and level)

-- The icon and the colour of each state: never the colour alone (the word goes with it).
Desk.LOOK = {
	received = { key = "APPDESK_ST_OPEN", icon = "hourglass_top", token = "text-1", rank = 1 },
	accepted = { key = "APP_ST_ACCEPTED", icon = "check", token = "ok", rank = 2 },
	declined = { key = "APP_ST_DECLINED", icon = "close", token = "err", rank = 3 },
	withdrawn = { key = "APP_ST_WITHDRAWN", icon = "cancel", token = "text-3", rank = 4 },
	expired = { key = "APP_ST_EXPIRED", icon = "close", token = "text-3", rank = 5 },
	notaccepted = { key = "APPDESK_ST_BLOCKED", icon = "block", token = "err", rank = 6 },
}
Desk.FILTER_OF = { received = "open", accepted = "accepted", declined = "declined", withdrawn = "closed",
	expired = "closed", notaccepted = "closed" }

local function L(key) return ns.L and ns.L[key] or key end
local function Inbox() return ns.AppInbox end
local function Ap() return ns.Applications end
local function E() return ns.ProfileEnums end
local function serverNow() return ns.Compat.ServerTime() end
local function isOfficer() return ns.Role ~= nil and ns.Role:IsOfficer() == true end
local function say(text) if ns.addon and text then ns.addon:Print(text) end end

function Desk.Enabled() return Inbox() ~= nil and Inbox().Enabled() end
function Desk.CanSee() return Desk.Enabled() and isOfficer() end

---------------------------------------------------------------------------------------------------------------------
-- Archive (kept on this computer only: Q234)
---------------------------------------------------------------------------------------------------------------------
local function archive(create)
	local data = ns.GuildKey and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.appArchive) ~= "table" then
		if not create then return nil end
		data.appArchive = {}
	end
	return data.appArchive
end

function Desk.IsArchived(id)
	local a = archive(false)
	return a ~= nil and a[id] == true
end

---------------------------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------------------------
local function nameOf(guid)
	local e = ns.Roster and guid and ns.Roster:ByGUID(guid)
	return e and (e.short or e.name) or "?"
end

local function roleText(mask)
	local E_ = E()
	if not (E_ and mask) then return "" end
	local out = {}
	for _, bit in ipairs(E_.RoleList(mask)) do out[#out + 1] = E_.RoleLabel(bit) or "?" end
	return concat(out, ", ")
end

local function oneLine(text, limit)
	text = tostring(text or ""):gsub("%s+", " ")
	if ns.Normalize.Utf8Len(text) > limit then text = ns.Normalize.Utf8Sub(text, 1, limit - 1) .. "…" end   -- characters (UI-06)
	return text
end

local function rowOf(rec, now)
	local st = Ap().Effective(rec, now)
	local look = Desk.LOOK[st] or Desk.LOOK.received
	local E_ = E()
	local open = Ap().IsOpen(st)
	local blocked = Inbox():IsBlocked(rec.who, rec.ac) ~= nil
	return { id = rec.id, who = rec.who, name = ns.Compat.ShownName(rec.who), class = E_ and E_.ClassLabel(rec.c) or "?", level = rec.lv or 0,
		roles = roleText(rec.ro), rolesMask = rec.ro or 0, message = rec.m or "", cell = oneLine(rec.m, Desk.MESSAGE_CELL),
		at = rec.at or 0, day = Ap().DayText(rec.at), st = st, status = L(look.key), icon = look.icon, token = look.token,
		rank = look.rank, open = open, archived = Desk.IsArchived(rec.id), blocked = blocked,
		canArchive = not open, canDecline = open, canInvite = open or st == "accepted",
		lang = rec.lg and E_ and E_.LanguageLabel(rec.lg) or nil, ilvl = rec.il }
end

-- The notes of the guild's blacklist about an applicant (SPEC-31 GBL-20; switch `guildblacklist`): { { by, day, text }, the newest first }, or
-- nil. By the whole name: an application carries no GUID. It changes nothing else here.
function Desk.GuildNotes(who)
	local GB = ns.GuildBlacklist
	if not (GB and GB.Enabled() and isOfficer()) then return nil end
	local row = GB:Match({ name = who })
	if not row then return nil end
	local out = {}
	for i, n in ipairs(row.notes) do
		out[i] = { by = n.by or "?", day = ns.Dates.Day(n.rec.time or 0), text = n.rec.w }
	end
	return out
end

-- Whether a row belongs to a filter.
local function inFilter(row, filter)
	if filter == "archived" then return row.archived end
	if row.archived then return false end
	if filter == "all" then return true end
	return Desk.FILTER_OF[row.st] == filter
end

-- The rows of `filter`, with the search of the panel on the name and the message; the first sort is by the table.
function Desk.Rows(filter, search, now, yield)
	local out = {}
	if not (Desk.Enabled() and Inbox() and Ap()) then return out end
	now = now or serverNow()
	local needle = type(search) == "string" and search ~= "" and Fold(search) or nil
	for _, rec in ipairs(Inbox():List()) do   -- a list made for this call; `yield`: between two applications (#686)
		if yield then yield() end
		local row = rowOf(rec, now)
		if inFilter(row, filter or "open") and (not needle
			or Fold(row.name):find(needle, 1, true) or Fold(row.message):find(needle, 1, true)) then
			row.notes = Desk.GuildNotes(row.who)
			out[#out + 1] = row
		end
	end
	return out
end

function Desk.Counts(now)
	local counts = { open = 0, accepted = 0, declined = 0, closed = 0, all = 0, archived = 0 }
	if not (Desk.Enabled() and Inbox() and Ap()) then return counts end
	now = now or serverNow()
	for _, rec in ipairs(Inbox():List()) do
		local row = rowOf(rec, now)
		if row.archived then
			counts.archived = counts.archived + 1
		else
			counts.all = counts.all + 1
			local f = Desk.FILTER_OF[row.st]
			if f then counts[f] = counts[f] + 1 end
		end
	end
	return counts
end

-- The open ones, for the badge on the tab.
function Desk.OpenCount()
	if not Desk.CanSee() then return 0 end
	return Desk.Counts().open
end

-- Who blocked whom and when (the author and the time of the `gblock` record, SPEC-25 §15.4), newest first.
function Desk.BlockedRows()
	local out = {}
	if not (Desk.Enabled() and Inbox() and Ap()) then return out end
	for _, b in ipairs(Inbox():Blocks()) do
		out[#out + 1] = { who = b.who, name = ns.Compat.ShownName(b.who), by = nameOf(b.by), at = b.at or 0, day = Ap().DayText(b.at), id = b.id }
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------------------------------------------------
-- The gate of every button: a click of an officer, the switch on, an application that is there.
local function gate(self, id, click)
	if click ~= true then return nil, "click" end
	if not Desk.CanSee() then return nil, "officer" end
	local rec = id and Inbox():Get(id)
	if not rec then return nil, "unknown" end
	return rec
end

-- The text of a reply as the officer left it, or the default with the guild's name.
function Desk:ReplyText()
	local saved = ns.Config and ns.Config.db and ns.Config.db.account.settings.appReply
	local guild = ns.Compat.Guild.GuildName() or ""
	local text = type(saved) == "string" and saved ~= "" and saved or L("APPDESK_REPLY_DEFAULT")
	return (text:gsub("{guild}", guild))
end

-- Saves the officer's own reply text (kept for the account; `{guild}` becomes the guild's name when it is sent).
function Desk:SaveReply(text)
	local s = ns.Config and ns.Config.db and ns.Config.db.account.settings
	if not s then return false, "data" end
	if type(text) ~= "string" then return false, "text" end
	text = text:gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then return false, "empty" end
	if #text > Desk.REPLY_MAX then return false, "long" end
	s.appReply = text
	return true
end

function Desk:ResetReply()
	local s = ns.Config and ns.Config.db and ns.Config.db.account.settings
	if s then s.appReply = nil end
	return true
end

-- Whisper, Invite and Reply go through the one door of every view (Data/Reach.lua, issue #455).
-- Reach's reasons the desk shows: "chat", "rank", "blocked" (the game refused the protected call: nothing went out, so
-- the desk never says "invited"), "client"; "unknown" stays the desk's own.
local function reached(ok, why)
	if ok then return true end
	if why == "unknown" or why == "self" then why = "client" end
	return false, why
end

-- The chat box on a whisper to the applicant (the officer reads, changes and sends it: the addon never whispers).
function Desk:Whisper(id, click)
	local rec, why = gate(self, id, click)
	if not rec then return false, why end
	return reached(ns.Reach.Whisper(rec.who, ""))
end

-- The game's guild invite, on the officer's click. It does not decide anything: the application closes as accepted when
-- the applicant shows in the roster (AppInbox:Sweep).
function Desk:Invite(id, click)
	local rec, why = gate(self, id, click)
	if not rec then return false, why end
	local ok, err = reached(ns.Reach.GuildInvite(rec.who))
	if not ok then return false, err end
	say(L("APPDESK_INVITED"):format(ns.Compat.ShownName(rec.who)))
	return true
end

-- The reply: the chat box on a whisper with the text (default or saved or `text`), which the officer sends. A text typed
-- in the dialog is saved as the officer's own text.
function Desk:Reply(id, text, click)
	local rec, why = gate(self, id, click)
	if not rec then return false, why end
	if text ~= nil then
		local ok, err = self:SaveReply(text)
		if not ok then return false, err end
	end
	local ok, err = reached(ns.Reach.Whisper(rec.who, self:ReplyText()))
	if not ok then return false, err end
	return true
end

-- Decline an open application (the player may never apply to this guild again: APP-04). The first decision wins.
function Desk:Decline(id, click)
	local rec, why = gate(self, id, click)
	if not rec then return false, why end
	local out, err = Inbox():Decide(id, "declined")
	if not out then return false, err end
	return true
end

-- Archive an application that is no longer open: it leaves the table (this computer only). Unarchive brings it back.
function Desk:Archive(id, click)
	local rec, why = gate(self, id, click)
	if not rec then return false, why end
	if Ap().IsOpen((Ap().Effective(rec, serverNow()))) then return false, "open" end
	local a = archive(true)
	if not a then return false, "data" end
	a[id] = true
	if ns.Bus then ns.Bus:Emit("APPINBOX_CHANGED", id, rec.st) end
	return true
end

function Desk:Unarchive(id, click)
	local rec, why = gate(self, id, click)
	if not rec then return false, why end
	local a = archive(false)
	if a then a[id] = nil end
	if ns.Bus then ns.Bus:Emit("APPINBOX_CHANGED", id, rec.st) end
	return true
end

-- Block: the first step names what happens; the second (ConfirmBlock, a click) blocks. Returns the text.
function Desk:AskBlock(id)
	local rec = Inbox() and Inbox():Get(id)
	if not rec then return nil, "unknown" end
	self.pendingBlock = id
	self.blockText = L("APPDESK_BLOCK_TEXT"):format(ns.Compat.ShownName(rec.who))
	return self.blockText
end

function Desk:ConfirmBlock(click)
	local id = self.pendingBlock
	self.pendingBlock = nil
	local rec, why = gate(self, id, click)
	if not rec then return false, why end
	local block, closed = Inbox():Block(rec.who, rec.ac)
	if not block then return false, closed end
	say(L("APPDESK_BLOCKED"):format(ns.Compat.ShownName(rec.who)))
	return true, closed
end

function Desk:CancelBlock() self.pendingBlock = nil end

-- Unblock: only an officer; the player may apply again under APP-02..APP-04 (owner's decision 10).
function Desk:Unblock(who, click)
	if click ~= true then return false, "click" end
	if not Desk.CanSee() then return false, "officer" end
	local rec, why = Inbox():Unblock(who)
	if not rec then return false, why end
	say(L("APPDESK_UNBLOCKED"):format(ns.Compat.ShownName(who)))
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The toast of a new application (SPEC-13 §3; Q235): one per application, for each officer online
---------------------------------------------------------------------------------------------------------------------
-- Called for every record that reaches this client: the officer who received it and, over officer chat, the others. Each
-- client posts one notice with the key of the application, so it never repeats (NTF-07); an application that arrived
-- before the first look in this guild (the baseline) or is not open is only remembered.
function Desk.Notice(id)
	local N = ns.Notify
	if not (N and Desk.CanSee()) then return false end
	local rec = Inbox():Get(id)
	if not (rec and rec.st == "received") then return false end
	local book = N:Seen(Desk.MODULE)
	if not book then return false end
	if book[id] then return false end
	book[id] = true
	local me = ns.Compat.Player.GUID()
	N:Post(Desk.MODULE, "new", { key = id, text = Desk.NOTICE_TEXT, args = { ns.Compat.ShownName(rec.who), Desk.ClassLevel(rec) },
		view = "officers", page = "applications", char = me, still = function()
			local held = Inbox():Get(id)
			return held ~= nil and held.st == "received"
		end })
	return true
end

function Desk.ClassLevel(rec)
	local E_ = E()
	return L("APPDESK_CLASS_LEVEL"):format(E_ and E_.ClassLabel(rec.c) or "?", rec.lv or 0)
end

local function openNotice() if ns.OfficersView then ns.OfficersView:OpenPage("applications") end end

if ns.Notify then
	ns.Notify:Register(Desk.MODULE, { label = "NOTICE_MODULE_APPS", order = 31, feature = "applications", open = openNotice,
		kinds = { { id = "new", level = "normal", off = "SET_NOTICE_APPS_NEW", group = "APPDESK_NOTICE_MANY" } } })
end

-- The Action Center (issue #529): one row while applications wait for an answer; it opens Officers > Applications. The
-- row reads the inbox each time (ACT-04): a decided, withdrawn or expired application leaves it by itself.
function Desk.ActionRows(now, yield)
	if not Desk.CanSee() then return {} end
	now = now or serverNow()
	local n, oldest = 0, nil
	for _, row in ipairs(Desk.Rows("open", nil, now, yield)) do
		n = n + 1
		if not oldest or row.at < oldest then oldest = row.at end
	end
	if n == 0 then return {} end
	return { { key = "open", urgency = 2, time = oldest or now, title = L("ACT_APPS_OPEN"):format(n), mark = n,
		open = openNotice } }
end

if ns.Actions then
	ns.Actions:Register("apps", { label = "ACT_PROVIDER_APPS", order = 31, feature = "applications",
		visible = function() return Desk.CanSee() end,
		events = { "APPINBOX_CHANGED", "APPINBOX_DECIDED", "STORE_CHANGED", "ROLE_CHANGED" },
		items = function(t, yield) return Desk.ActionRows(t, yield) end })
end

function Desk:DebugLines()
	local c = Desk.Counts()
	return { ("AppDesk: open %d, accepted %d, declined %d, closed %d, archived %d"):format(c.open, c.accepted, c.declined,
		c.closed, c.archived) }
end

if ns.addon then
	ns.addon.AppDesk = Desk
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set == "gapp" and Desk.Enabled() then Desk.Notice(id) end
		end)
	end
end
