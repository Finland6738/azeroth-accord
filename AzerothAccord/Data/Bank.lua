-- Bank: snapshots of the guild bank, captured while the player has the vault open (SPEC-08 BANK-01..03, ADR 0009). Lua 5.1.
--
-- The game gives the bank contents only while the vault window is open, and only for the tabs the player's rank may view
-- [verify S9]. When the window opens (GUILDBANKFRAME_OPENED) the capture reads, one query at a time with a pause between
-- them (the client throttles the guild bank queries), every viewable tab and the money, and publishes:
--
--   tab    id "<GUID>:t<tab>"   { kind = "tab", tab, name, icon, rank, restricted, it = <items text>, n, h }
--   money  id "<GUID>:money"    { kind = "money", money, viewerRank, views }
--
-- `it` lists the items as "slot.itemID.count" or "slot.itemID.count.variant" separated by commas (Bank.EncodeItems /
-- Bank.DecodeItems; a compact text, one record per tab fits a few KB). `variant` keeps the item string fields after the
-- id that differ between two items of one kind (enchant, gems, suffix), colons written as "_". `h` is a hash of the
-- items: an unchanged tab is published again only after REPUBLISH seconds (so its "seen ... ago" stays honest without a
-- message per visit). Every record belongs to the character that captured it: other captures of the same tab are other
-- records, and the newest one wins in the view (Bank:Snapshot, BANK-03).
--
-- Permissions (ADR 0009 rule 2, SPEC-10 Q4 proposal): the game does not tell a client which RANKS may view a tab, only
-- whether its own rank can. So a snapshot carries `rank`, a rank index: it may be shown to members of that rank or above
-- (a lower index). A member's snapshot carries the reader's own rank. An officer's carries the lowest rank that a member's
-- own reading of the tab, of the last SHARE_WINDOW, shows may view it; with no such reading it is `restricted` (officers
-- only, sent on OFFICER, never on GUILD). A member's money record says what their rank views (`viewerRank`, `views`: bit
-- tab - 1): a member who says that theirs does not view a tab stops the sharing at that rank and below, whatever other
-- readings say. The item log of a tab follows the same rule (Bank:Audience).
--
-- Capture states: a tab with no readable item is published as empty only when the vault stayed open and delivered data
-- at least once during this capture (an event arrived); a tab that never loaded is not published, so a slow or throttled
-- vault can never wipe a good snapshot.
local ADDON_NAME, ns = ...
ns = ns or {}
local Bank = {}
ns.Bank, ns.modules = Bank, ns.modules or {}
ns.modules.Bank = Bank

local type, pairs, ipairs, tostring, tonumber, floor = type, pairs, ipairs, tostring, tonumber, math.floor
local concat, sort = table.concat, table.sort

Bank.EVENTS = { "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "GUILDBANKBAGSLOTS_CHANGED", "GUILDBANKLOG_UPDATE", "GUILDBANK_UPDATE_MONEY",
	-- WoW Forever's client opens the vault through the interaction manager (found in game, 2026-11-27: the vault was opened
	-- and the bank was never read); the type of the guild banker is Enum.PlayerInteractionType.GuildBanker (10 on retail)
	"PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }
Bank.GUILD_BANKER = 10

local function isGuildBanker(kind)
	local enum = Enum and Enum.PlayerInteractionType
	local banker = type(enum) == "table" and enum.GuildBanker or Bank.GUILD_BANKER
	return kind == banker
end
Bank.PAUSE = 1.0          -- seconds between two queries
Bank.WAIT = 4             -- seconds to wait for a tab to load before reading what is there
Bank.TABS_RETRY = 1.5     -- seconds before asking again for the tab count while the vault has not told it yet
Bank.TABS_TRIES = 3
Bank.REPUBLISH = 1800     -- seconds before an unchanged tab is published again
Bank.SHARE_WINDOW = 30 * 86400   -- seconds a member's reading of a tab says that its rank may view it
Bank.UNSURE_RETRY = 1   -- seconds between two looks while the client does not give the guild for a moment (#683)
Bank.MAX_TABS = 8
Bank.MAX_SLOTS = 98
Bank.MAX_ITEMS_TEXT = 3000

local state
local function resetState()
	if state and state.run then state.run.cancelled = true end
	state = {
		open = false,          -- the vault window is open
		run = nil,             -- the capture in progress: { jobs, i, waiting, cancelled, epoch }
		epoch = ((state and state.epoch) or 0) + 1,
		perms = {},            -- tab -> { name, icon, viewable, canDeposit, withdrawals, remaining }: this rank, this session
		published = {},        -- tab -> { h, at }: the last publication of this session (REPUBLISH)
		stats = { captures = 0, tabs = 0, logs = 0, published = 0, unchanged = 0, unreadable = 0, aborted = 0 },
		last = nil,            -- the outcome of the last capture, for /accord debug
		lastCapture = nil,     -- server time of the last complete capture
	}
	Bank.state = state
end
resetState()

local function compat() return ns.Compat end
local function now() return compat() and compat().Now() or 0 end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function ownGUID() return compat() and compat().Player.GUID() or nil end

---------------------------------------------------------------------------------------------------------------------
-- Texts: what the chat lines, the digest and the views say of copper and of an item
---------------------------------------------------------------------------------------------------------------------
-- 123456 copper -> "12g 34s 56c" (the silver and copper left out when zero, "0c" for nothing).
function Bank.MoneyText(copper)
	if type(copper) ~= "number" or copper ~= copper then return "?" end
	copper = math.max(0, floor(copper))
	local g, s, c = floor(copper / 10000), floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = ns.L["BANK_GOLD"]:format(g) end
	if s > 0 then parts[#parts + 1] = ns.L["BANK_SILVER"]:format(s) end
	if c > 0 or #parts == 0 then parts[#parts + 1] = ns.L["BANK_COPPER"]:format(c) end
	return table.concat(parts, " ")
end

-- The item as the client knows it now: { name, quality, icon, link }; asks the client for it when it is not loaded.
-- `name` is nil until the item is known.
local asked = {}
function Bank.ItemInfo(itemID)
	local C = ns.Compat
	if not (C and C.Item) then return {} end
	local info = C.Item.Info(itemID)
	if info then return info end
	if not asked[itemID] then
		asked[itemID] = true
		C.Item.Request(itemID)
	end
	return { icon = C.Item.Icon(itemID) }
end

---------------------------------------------------------------------------------------------------------------------
-- The items text
---------------------------------------------------------------------------------------------------------------------
-- The fields of an item link that tell two items of one kind apart: enchant, four gems and the suffix, as "e_g_g_g_g_s"
-- (trailing empties dropped), or nil when the item is plain. The id, the unique id and the character's level are left out.
function Bank.Variant(link)
	if type(link) ~= "string" then return nil end
	local body = link:match("|Hitem:([^|]+)|h") or link:match("^item:(.+)$")
	if not body then return nil end
	local fields = {}
	for field in (body .. ":"):gmatch("([^:]*):") do fields[#fields + 1] = field end
	local out = {}
	for i = 2, 7 do out[#out + 1] = fields[i] or "" end
	while #out > 0 and (out[#out] == "" or out[#out] == "0") do out[#out] = nil end
	if #out == 0 then return nil end
	for _, v in ipairs(out) do if not v:find("^%-?%d*$") then return nil end end
	return concat(out, "_")
end

-- items = { { slot, itemID, count, variant }, ... } (named fields: slot, itemID, count, variant) -> text.
function Bank.EncodeItems(items)
	local list = {}
	for _, it in ipairs(items or {}) do list[#list + 1] = it end
	sort(list, function(a, b) return a.slot < b.slot end)
	local parts = {}
	for _, it in ipairs(list) do
		local text = ("%d.%d.%d"):format(it.slot, it.itemID, it.count)
		if it.variant then text = text .. "." .. it.variant end
		parts[#parts + 1] = text
	end
	return concat(parts, ",")
end

-- The reader does not trust the text: nothing but digits and underscores, slots 1..98 once each, at most 98 items.
-- Returns the list, or nil and a reason ("shape", "size", "item", "slot", "count").
function Bank.DecodeItems(text)
	if type(text) ~= "string" then return nil, "shape" end
	if #text > Bank.MAX_ITEMS_TEXT then return nil, "size" end
	local out, seen = {}, {}
	if text == "" then return out end
	for part in (text .. ","):gmatch("([^,]*),") do
		local slot, id, count, variant = part:match("^(%d+)%.(%d+)%.(%d+)%.?([%d_%-]*)$")
		if not slot then return nil, "item" end
		slot, id, count = tonumber(slot), tonumber(id), tonumber(count)
		if slot < 1 or slot > Bank.MAX_SLOTS or seen[slot] then return nil, "slot" end
		if id < 1 or id > 2147483647 or count < 1 or count > 2147483647 or #out >= Bank.MAX_SLOTS then return nil, "count" end
		seen[slot] = true
		out[#out + 1] = { slot = slot, itemID = id, count = count, variant = variant ~= "" and variant or nil }
	end
	return out
end

-- The shape rules of a `bank` record (Store owner rule, SPEC-02 §6): its id belongs to its author, so a client cannot
-- write another character's snapshot, and every field has a type and a limit.
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
local function text(v, max) return type(v) == "string" and #v <= max end

ns.Store.Define("bank", {   -- snapshots of tabs, money and logs; id = "<author GUID>:t<tab>" | ":money" | ":log:<tab>"
	maxBytes = 12288,
	authority = function(rec) return rec.restricted == true end,   -- an officer's snapshot: officers only (NET-12)
	restricted = function(rec) return rec.restricted == true end,  -- never on GUILD, never held by a member (SPEC-08 BANK-02)
	owner = function(rec) return Bank.ValidRecord(rec) end,
	expires = function(rec, t) return (rec.time or 0) < t - (rec.kind == "log" and 365 or 90) * 86400 end,
})

function Bank.ValidRecord(rec)
	if type(rec) ~= "table" or type(rec.author) ~= "string" or type(rec.id) ~= "string" then return false end
	if rec.restricted ~= nil and type(rec.restricted) ~= "boolean" then return false end
	if rec.kind == "tab" then
		if rec.id ~= rec.author .. ":t" .. tostring(rec.tab) or not int(rec.tab, 1, Bank.MAX_TABS) then return false end
		if rec.name ~= nil and not text(rec.name, 48) then return false end
		if rec.icon ~= nil and not int(rec.icon, 0, 2147483647) and not text(rec.icon, 160) then return false end
		if rec.rank ~= nil and not int(rec.rank, 0, 40) then return false end
		if not text(rec.it, Bank.MAX_ITEMS_TEXT) or not int(rec.n, 0, Bank.MAX_SLOTS) then return false end
		return Bank.DecodeItems(rec.it) ~= nil
	elseif rec.kind == "money" then
		if rec.viewerRank ~= nil and not int(rec.viewerRank, 0, 40) then return false end
		if rec.views ~= nil and not int(rec.views, 0, 2 ^ Bank.MAX_TABS - 1) then return false end
		return rec.id == rec.author .. ":money" and int(rec.money, 0, 9007199254740991)
	elseif rec.kind == "log" then
		return ns.BankLog ~= nil and ns.BankLog.ValidRecord(rec)
	end
	return false
end

-- A hash of the items text: changes with any slot, item, count or variant.
function Bank.HashOf(text)
	return ns.Hash and ns.Hash.Fast(text or "") or 0
end

---------------------------------------------------------------------------------------------------------------------
-- Reading the open vault
---------------------------------------------------------------------------------------------------------------------
-- The items of one tab as the client shows them now: a list of { slot, itemID, count, variant }.
function Bank:ReadItems(tab)
	local C, items = compat(), {}
	for slot = 1, Bank.MAX_SLOTS do
		local item = C.Bank.Item(tab, slot)
		if item then
			items[#items + 1] = { slot = slot, itemID = item.itemID, count = floor(item.count or 1), variant = Bank.Variant(item.link) }
		end
	end
	return items
end

-- The tab list of the vault: { { tab, name, icon, viewable, canDeposit, withdrawals, remaining }, ... }, the tabs this
-- rank cannot view included (marked viewable = false); empty while the vault has not told the tab count.
function Bank:ReadTabs()
	local C, out = compat(), {}
	for tab = 1, math.min(C.Bank.NumTabs(), Bank.MAX_TABS) do
		local info = C.Bank.TabInfo(tab)
		if info then
			out[#out + 1] = { tab = tab, name = info.name, icon = info.icon, viewable = info.isViewable, canDeposit = info.canDeposit,
				withdrawals = info.numWithdrawals, remaining = info.remainingWithdrawals }
		end
	end
	return out
end

-- The permissions of this character's rank read at the last capture: tab -> { name, icon, viewable, canDeposit,
-- withdrawals, remaining }. For the bank view (what the rank may do) and for the tests.
function Bank:Permissions() return state.perms end
function Bank:IsOpen() return state.open end

---------------------------------------------------------------------------------------------------------------------
-- Publishing
---------------------------------------------------------------------------------------------------------------------
local function myRank()
	local _, _, rank = compat().Guild.PlayerRank()
	return type(rank) == "number" and rank or nil
end

local function officer() return ns.Role and ns.Role:IsOfficer() or false end

-- A guildmate of the roster of now who is not an officer: only their reading says what a rank may view (what an
-- officer's record carries was taken from a member's).
local function memberReader(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if not e or e.notInGuild or type(e.rankIndex) ~= "number" then return false end
	return compat().Guild.RankIsOfficer(e.rankIndex) == false
end

-- The rank that an officer's reading of tab `tab` may be shown to (that rank and those above), or nil: officers only.
-- A member's own record of the tab shows that their rank views it; a member's word that theirs does not (the money
-- record) stops the sharing at that rank and below. Both count for SHARE_WINDOW.
local function sharedRank(tab)
	local S = ns.Store
	if not S then return nil end
	local since, yes, no = compat().ServerTime() - Bank.SHARE_WINDOW, {}, nil
	for _, rec in pairs(S:Records("bank")) do
		if type(rec) == "table" and rec.del ~= true and (rec.time or 0) >= since then
			if rec.tab == tab and rec.restricted ~= true and type(rec.rank) == "number" then
				yes[#yes + 1] = rec
			elseif rec.kind == "money" and type(rec.viewerRank) == "number" and type(rec.views) == "number"
				and floor(rec.views / 2 ^ (tab - 1)) % 2 == 0 and (no == nil or rec.viewerRank < no) and memberReader(rec.author) then
				no = rec.viewerRank
			end
		end
	end
	local lowest = nil
	for _, rec in ipairs(yes) do
		if (no == nil or rec.rank < no) and (lowest == nil or rec.rank > lowest) and memberReader(rec.author) then lowest = rec.rank end
	end
	return lowest
end

-- What this character reads of tab `tab` now goes out with: the rank, and true when it is for officers only.
function Bank:Audience(tab)
	if not officer() then return myRank(), nil end
	local shared = sharedRank(tab)
	if shared then return shared, nil end
	return myRank(), true
end

-- Writes the snapshot of one tab. Returns true, or false and "unchanged", "unreadable" or the store's reason.
function Bank:PublishTab(tab, name, icon, items, force)
	local S, me = ns.Store, ownGUID()
	if not (S and me) then return false, "player" end
	if not (ns.GuildKey and ns.GuildKey:Current()) then return false, "guild" end
	local text = Bank.EncodeItems(items)
	local h = Bank.HashOf(text)
	local id = me .. ":t" .. tab
	local old = S:Get("bank", id)
	local at = state.published[tab]
	local t = now()
	local rank, restricted = self:Audience(tab)
	if not force and old and old.h == h and old.n == #items and old.rank == rank and old.restricted == restricted
		and at and at.h == h and t - at.at < Bank.REPUBLISH then
		state.stats.unchanged = state.stats.unchanged + 1
		return false, "unchanged"
	end
	local rec, why = S:Put("bank", id, {
		kind = "tab", tab = tab, name = name, icon = icon, rank = rank, restricted = restricted,
		it = text, n = #items, h = h,
	})
	if not rec then
		state.stats.unreadable = state.stats.unreadable + 1
		return false, why
	end
	state.published[tab] = { h = h, at = t }
	state.stats.published = state.stats.published + 1
	return true
end

-- What this member says of their own rank, beside the money: the rank and the tabs it views (bit tab - 1). Nothing for an
-- officer, whose word is no proof; before the vault has told the tabs, what was said last for this rank.
local function statement(old)
	local rank = myRank()
	if officer() or not rank then return nil, nil end
	if next(state.perms) == nil then
		if old and old.viewerRank == rank then return rank, old.views end
		return nil, nil
	end
	local views = 0
	for tab, t in pairs(state.perms) do
		if t.viewable then views = views + 2 ^ (tab - 1) end
	end
	return rank, views
end

-- Writes the money (the gold of the guild bank in copper), with what this member says of the tabs, when either changed or
-- the last record is old.
function Bank:PublishMoney(money, force)
	local S, me = ns.Store, ownGUID()
	if not (S and me and type(money) == "number") then return false, "player" end
	if not (ns.GuildKey and ns.GuildKey:Current()) then return false, "guild" end
	local id = me .. ":money"
	local old = S:Get("bank", id)
	local t = now()
	local at = state.published.money
	local viewerRank, views = statement(old)
	if not force and old and old.money == money and old.viewerRank == viewerRank and old.views == views
		and at and t - at < Bank.REPUBLISH then
		return false, "unchanged"
	end
	local rec, why = S:Put("bank", id, { kind = "money", money = floor(money), viewerRank = viewerRank, views = views })
	if not rec then return false, why end
	state.published.money = t
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The capture: one query at a time
---------------------------------------------------------------------------------------------------------------------
local function after(seconds, fn)
	local C = compat()
	local epoch = state.epoch
	local scheduled = C and C.After(seconds, function()
		if epoch ~= state.epoch then return end
		fn()
	end)
	return scheduled and true or false
end

local advance

-- #683: the client does not give the guild for a moment: the vault may be another guild's, so nothing is read.
local function unsure() return ns.Role ~= nil and ns.Role.Unsure ~= nil and ns.Role:Unsure() end

-- The job `job` of `run` has its data (or ran out of time): read it, then go on after the pause.
local function complete(run, how)
	if run.cancelled or run ~= state.run then return end
	local waiting = run.waiting
	if not waiting then return end
	if unsure() then   -- an event is dropped (the timeout reads what is there), the timeout waits
		if how == "timeout" then
			after(Bank.UNSURE_RETRY, function() if run.waiting == waiting then complete(run, how) end end)
		end
		return
	end
	run.waiting = nil
	local C = compat()
	if waiting.kind == "tab" then
		local items = Bank:ReadItems(waiting.tab)
		if #items == 0 and how == "event" then
			-- an event can come from the player's own browsing: an empty tab counts only once the timeout has passed, however
			-- many events come before it (review DAT-04: a second event read the tab as unreadable and skipped it)
			run.waiting = waiting
			return
		end
		if not state.open then
			state.stats.aborted = state.stats.aborted + 1
		elseif #items == 0 and not (how == "timeout" and run.loaded) then
			state.stats.unreadable = state.stats.unreadable + 1
		else
			local info = state.perms[waiting.tab] or {}
			state.stats.tabs = state.stats.tabs + 1
			local ok, why = Bank:PublishTab(waiting.tab, info.name, info.icon, items)
			run.results[#run.results + 1] = ("tab %d: %s%s"):format(waiting.tab, ok and ("%d item(s)"):format(#items) or "not published",
				ok and "" or (" (" .. tostring(why) .. ")"))
			if ok and #items > 0 or why == "unchanged" then
				if C:Feature("bankTabs") ~= "available" then C:SetFeature("bankTabs", "available", "a tab was read from the open vault") end
			end
		end
	end
	if waiting.kind == "log" then
		local rows = waiting.tab == 0 and C.Bank.MoneyLog() or C.Bank.ItemLog(waiting.tab)
		if state.open and #rows > 0 and ns.BankLog then
			local at = C.ServerTime()
			local ok, why = ns.BankLog:Capture(waiting.tab, ns.BankLog.FromGame(waiting.tab, rows, at))
			state.stats.logs = state.stats.logs + 1
			run.results[#run.results + 1] = ("log %s: %d entries%s"):format(waiting.tab == 0 and "money" or waiting.tab, #rows,
				ok and "" or (" (" .. tostring(why) .. ")"))
			if C:Feature("bankLogs") ~= "available" then C:SetFeature("bankLogs", "available", "a log was read from the open vault") end
		end
	end
	if not after(Bank.PAUSE, function() advance(run) end) then advance(run) end
end

local function startJob(run, job)
	local C = compat()
	if job.kind == "tab" then
		run.waiting = { kind = "tab", tab = job.tab }
		C.Bank.QueryTab(job.tab)
		local waiting = run.waiting
		-- the timeout: whatever the client has by then is read
		if not after(Bank.WAIT, function()
			if run.waiting == waiting then complete(run, "timeout") end
		end) then
			complete(run, "timeout")
		end
	elseif job.kind == "log" then
		run.waiting = { kind = "log", tab = job.tab }
		local waiting = run.waiting
		C.Bank.QueryLog(job.tab == 0 and C.Bank.MoneyLogTab() or job.tab)
		if not after(Bank.WAIT, function()
			if run.waiting == waiting then complete(run, "timeout") end
		end) then
			complete(run, "timeout")
		end
	elseif job.kind == "money" then
		local money = C.Bank.Money()
		if money and state.open then
			local ok = Bank:PublishMoney(money)
			run.results[#run.results + 1] = ("money: %s"):format(ok and "published" or "unchanged")
		end
		advance(run)
	else
		advance(run)
	end
end

-- Moves to the next job, or ends the capture.
advance = function(run)
	if run.cancelled or run ~= state.run then return end
	if not state.open then
		state.stats.aborted = state.stats.aborted + 1
		state.last = "closed before the capture ended"
		state.run = nil
		return
	end
	if unsure() and after(Bank.UNSURE_RETRY, function() advance(run) end) then return end
	run.i = run.i + 1
	local job = run.jobs[run.i]
	if not job then
		state.run = nil
		state.lastCapture = compat().ServerTime()
		state.last = ("captured: %s"):format(#run.results > 0 and concat(run.results, "; ") or "nothing to read")
		emit("BANK_CAPTURED")
		return
	end
	startJob(run, job)
end

-- Builds the job list from the tab count the vault gives now, and starts. `tries` counts the waits for the tab count.
local function begin(tries)
	if not state.open or state.run then return end
	if unsure() and after(Bank.UNSURE_RETRY, function() begin(tries) end) then return end
	local tabs = Bank:ReadTabs()
	if #tabs == 0 then
		if tries < Bank.TABS_TRIES and after(Bank.TABS_RETRY, function() begin(tries + 1) end) then return end
		state.last = "the vault told no tab"
		return
	end
	state.perms = {}
	local jobs = {}
	for _, t in ipairs(tabs) do
		state.perms[t.tab] = t
		if t.viewable then jobs[#jobs + 1] = { kind = "tab", tab = t.tab } end
	end
	jobs[#jobs + 1] = { kind = "money" }
	for _, t in ipairs(tabs) do
		if t.viewable then jobs[#jobs + 1] = { kind = "log", tab = t.tab } end
	end
	jobs[#jobs + 1] = { kind = "log", tab = 0 }   -- the money log
	local run = { jobs = jobs, i = 0, results = {}, epoch = state.epoch }
	state.run = run
	state.stats.captures = state.stats.captures + 1
	advance(run)
end

function Bank:OnOpened(via)
	local C = compat()
	if not (C and ns.GuildKey and ns.GuildKey:Current()) then return end
	if state.open and state.run then return end   -- both the old and the new event came: one capture
	state.open = true
	state.openedBy = via or "GUILDBANKFRAME_OPENED"
	if not C.Bank.Enabled() then
		state.last = "the guild bank is off"
		return
	end
	if state.run then state.run.cancelled = true state.run = nil end
	begin(1)
end

function Bank:OnClosed()
	state.open = false
	if state.run then
		state.run.cancelled = true
		state.run = nil
		state.stats.aborted = state.stats.aborted + 1
		state.last = "closed before the capture ended"
	end
end

-- A tab (or the log) loaded: the job that waits for it can read.
function Bank:OnSlotsChanged()
	local run = state.run
	if run then run.loaded = true end   -- the vault does deliver data: an empty tab after a timeout is then really empty
	if run and run.waiting and run.waiting.kind == "tab" then complete(run, "event") end
end

-- A log loaded: the job that waits for it can read.
function Bank:OnLogUpdate()
	local run = state.run
	if run then run.loaded = true end
	if run and run.waiting and run.waiting.kind == "log" then complete(run, "event") end
end

-- The money changed while the vault is open and no capture runs: publish the new amount.
function Bank:OnMoney()
	if not state.open or state.run or unsure() then return end
	local money = compat().Bank.Money()
	if money then Bank:PublishMoney(money) end
end

---------------------------------------------------------------------------------------------------------------------
-- The newest snapshot of each tab (BANK-03) and who may see it (BANK-02)
---------------------------------------------------------------------------------------------------------------------
-- true when this client may show `rec` (a tab snapshot): its own, one for officers only when this client is an officer,
-- else when this character's rank is the rank of the reader or above (a lower index). A record that does not say its
-- rank is for officers (the strict reading of the game's tab permissions, SPEC-10 Q4).
function Bank:CanSee(rec)
	if type(rec) ~= "table" then return false end
	if rec.author == ownGUID() then return true end
	if rec.kind == "log" and rec.tab == 0 then return true end   -- the money log is for every member
	local isOfficer = officer()
	if rec.restricted == true then return isOfficer end
	if isOfficer then return true end
	local mine = myRank()
	return mine ~= nil and type(rec.rank) == "number" and mine <= rec.rank
end

local function newer(a, b)
	if b == nil then return true end
	if (a.time or 0) ~= (b.time or 0) then return (a.time or 0) > (b.time or 0) end
	return tostring(a.author) > tostring(b.author)
end

local function authorName(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if e then return e.short or e.name end
	local m = ns.Store and ns.Store:MemberByGUID(guid)
	return m and m.name or nil
end

local decoded = {}   -- record id -> { rev, items }: the items text is decoded once per revision
local function itemsOf(rec)
	local d = decoded[rec.id]
	if d and d.rev == rec.rev and d.text == rec.it then return d.items end
	local items = Bank.DecodeItems(rec.it) or {}
	decoded[rec.id] = { rev = rec.rev, text = rec.it, items = items }
	return items
end

-- The tabs to show, in tab order: for each tab the newest snapshot this client may see (a read the vault confirmed):
-- { tab, name, icon, items = { { slot, itemID, count, variant }, ... }, n, time, author, authorName, rank, restricted,
--   mine (this character read it) }. A snapshot that is not readable is skipped, never raised on.
function Bank:Tabs()
	local S, best = ns.Store, {}
	if not S then return {} end
	for _, rec in pairs(S:Records("bank")) do
		if type(rec) == "table" and rec.kind == "tab" and type(rec.tab) == "number" and rec.del ~= true and self:CanSee(rec) then
			if newer(rec, best[rec.tab]) then best[rec.tab] = rec end
		end
	end
	local out = {}
	for tab, rec in pairs(best) do
		out[#out + 1] = { tab = tab, name = rec.name, icon = rec.icon, items = itemsOf(rec), n = rec.n or 0, time = rec.time,
			author = rec.author, authorName = authorName(rec.author), rank = rec.rank, restricted = rec.restricted == true,
			mine = rec.author == ownGUID() }
	end
	sort(out, function(a, b) return a.tab < b.tab end)
	return out
end

function Bank:Snapshot(tab)
	for _, t in ipairs(self:Tabs()) do if t.tab == tab then return t end end
	return nil
end

-- The newest guild money record: { money, time, author, authorName } or nil. Every member may see the money.
function Bank:Money()
	local S, best = ns.Store, nil
	if not S then return nil end
	for _, rec in pairs(S:Records("bank")) do
		if type(rec) == "table" and rec.kind == "money" and type(rec.money) == "number" and rec.del ~= true and newer(rec, best) then best = rec end
	end
	if not best then return nil end
	return { money = best.money, time = best.time, author = best.author, authorName = authorName(best.author) }
end

-- A change of guild: nothing waits any more.
function Bank:Reset() resetState() decoded = {} end

---------------------------------------------------------------------------------------------------------------------
-- /accord debug
---------------------------------------------------------------------------------------------------------------------
function Bank:DebugLines()
	local s = state.stats
	return {
		("Bank: vault %s, %d capture(s), %d tab(s) and %d log(s) read, %d published, %d unchanged, %d unreadable, %d aborted"):format(
			state.open and "open" or "closed", s.captures, s.tabs, s.logs, s.published, s.unchanged, s.unreadable, s.aborted),
		("  last: %s%s"):format(state.last or "the vault has not been opened this session",
			state.openedBy and (" (opened by " .. state.openedBy .. ")") or ""),
	}
end

if ns.addon then
	ns.addon.Bank = Bank
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Bank", function() return Bank:DebugLines() end) end
	ns.EmbedEvents(Bank)
	local handlers = {
		GUILDBANKFRAME_OPENED = function() Bank:OnOpened("GUILDBANKFRAME_OPENED") end,
		GUILDBANKFRAME_CLOSED = function() Bank:OnClosed() end,
		PLAYER_INTERACTION_MANAGER_FRAME_SHOW = function(_, kind) if isGuildBanker(kind) then Bank:OnOpened("interaction") end end,
		PLAYER_INTERACTION_MANAGER_FRAME_HIDE = function(_, kind) if isGuildBanker(kind) and state.open then Bank:OnClosed() end end,
		GUILDBANKBAGSLOTS_CHANGED = function() Bank:OnSlotsChanged() end,
		GUILDBANKLOG_UPDATE = function() Bank:OnLogUpdate() end,
		GUILDBANK_UPDATE_MONEY = function() Bank:OnMoney() end,
	}
	for _, event in ipairs(Bank.EVENTS) do pcall(Bank.RegisterEvent, Bank, event, handlers[event]) end
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() Bank:Reset() end) end
end
