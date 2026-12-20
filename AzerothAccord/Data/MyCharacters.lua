-- MyCharacters: the parts of the Personal registry that the page "My characters" shows (M19.2; SPEC-23 §2, §4, §5).
-- Lua 5.1. Accord's own code: Altoholic, DataStore and BagSync were inspiration only, nothing of them is copied or read.
--
-- Four parts of Data/Characters.lua, each kept per GUID in AzerothAccordPersonalDB with its own `at` (SPEC-23 PER-03),
-- read from the game's events while the character plays, never needing a window (PER-02):
--   money    { copper }                                        GetMoney: login, PLAYER_MONEY, logout
--   slots    { free, total }                                   the bags 0-5: login, BAG_UPDATE_DELAYED, logout
--   profs    { list = { { id, n, r, m, p }, ... } }            the Skills panel (C_SkillInfo, else GetProfessions), primary
--                                                              (p = true) and secondary, in the game's order: login,
--                                                              SKILL_LINES_CHANGED, logout
--   recipes  { [skill line] = { n, at } }                      how many recipes the game's profession window showed as
--                                                              learned (Data/RecipeScan.lua calls :RecipesRead): only with
--                                                              that window, so each profession keeps its own time
--   rest     { xp, max, resting, level }                       GetXPExhaustion, UnitXPMax, IsResting: login,
--                                                              PLAYER_UPDATE_RESTING, PLAYER_XP_UPDATE, UPDATE_EXHAUSTION,
--                                                              PLAYER_LEVEL_UP, logout
-- No read in combat: it waits for PLAYER_REGEN_ENABLED. Nothing here is ever sent, put in a record, the backup or an
-- export (PER-01); the demo reads and writes nothing (its page shows invented characters, PER-08).
--
--   My:ReadMoney(), :ReadSlots(), :ReadProfs(), :ReadRest(), :ReadAll()   the logged-in character (true when written);
--                               money, rest and all take `leaving` (logout): an empty answer never replaces a good one
--   My:RecipesRead(read)        a profession window was read (RecipeScan): its count of learned recipes
--   My:Rows(opts)               Characters:List(opts) with the parts: row.money, row.moneyAt, row.free, row.slots,
--                               row.slotsAt, row.bankFree, row.bankSlots, row.bankAt (the bank, only when it was read, #514), row.mailAt, row.il, row.ilAt (the average item level read here, #504), row.profs = { { id, name, rank, maxRank, primary, recipes, recipesAt } },
--                               row.profsAt, row.rest, row.restAt, row.mailMoney, row.mailMoneyAt (#453), row.ages (Characters:Ages); the demo's invented rows
--   My.Total(rows)              the copper of those rows, how many of them have never had their gold read, and the copper
--                               waiting in their mail (not part of the first)
--   My:Summary(t)               the account's gold and its change in a week, the cooldowns ready, the mail about to expire
--                               and the reminders due, cached (#506); My.SummaryLines(data) the lines for the icon's tooltip
--   My.RestNow(row, t)          the rested experience now, in % of a level (0-150), and whether it is an estimate;
--                               nil for a character at the highest level or never read
-- Switch: Core/Features.lua "personal" (off: nothing is read, written or shown).
local ADDON_NAME, ns = ...
ns = ns or {}
local My = {}
ns.MyCharacters, ns.modules = My, ns.modules or {}
ns.modules.MyCharacters = My

local type, pairs, ipairs, tonumber, floor, min, max = type, pairs, ipairs, tonumber, math.floor, math.min, math.max

My.PARTS = { "money", "slots", "profs", "recipes", "rest" }
My.EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_MONEY", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "PLAYER_UPDATE_RESTING",
	"PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT" }
My.LOGIN_DELAY = 1          -- seconds after the registry's own login read (Characters.LOGIN_DELAY)
My.DELAY = { slots = 0.5, profs = 2, rest = 1 }   -- seconds a burst of events is gathered
My.MONEY_MAX = 99999999999  -- copper: the game's cap is far below
My.PROFS_MAX = 5
My.RANK_MAX = 1000
My.REST_CAP = 150           -- % of a level: the game keeps at most a level and a half of rested experience
My.REST_RATE = 5 / (8 * 3600)   -- % of a level per second in an inn or a city: 5 % per 8 hours [verify on Forever]
My.REST_OUTSIDE = 0.25      -- the share of that rate outside one
My.REST_ESTIMATE = 3600     -- seconds after the read from which the rested value is an estimate ("≈")

local state
local function resetState()
	state = { epoch = ((state and state.epoch) or 0) + 1, pending = {}, timers = {},
		reads = { money = 0, slots = 0, profs = 0, recipes = 0, rest = 0 } }
	My.state = state
end
resetState()

local function compat() return ns.Compat end
local function Chars() return ns.Characters end
local function now() return compat() and compat().ServerTime() or time() end
local function num(v) return type(v) == "number" and v == v and v or nil end

function My.Enabled() return Chars() ~= nil and Chars().Enabled() end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

-- The logged-in character's GUID once its registry entry exists (the registry writes it first when it does not).
local function mine()
	local C, R = compat(), Chars()
	if not (C and R and My.Enabled()) or demo() then return nil end
	local guid = C.Player.GUID()
	if not guid then return nil end
	if not R:Get(guid) and not R:RecordSelf() then return nil end
	return guid
end

-- In combat a read waits for PLAYER_REGEN_ENABLED.
local function ready(part)
	if not My.Enabled() or demo() then return false end
	if compat().InCombat() then
		state.pending[part] = true
		return false
	end
	return true
end

local function write(part, data)
	local guid = mine()
	if not guid then return false end
	if not Chars():SetPart(guid, part, data) then return false end
	state.reads[part] = state.reads[part] + 1
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Reading the logged-in character
---------------------------------------------------------------------------------------------------------------------
-- `leaving`: the read of PLAYER_LOGOUT, when the client may already answer zeros (#563)
function My:ReadMoney(leaving)
	if not ready("money") then return false end
	local copper = compat().Player.Money()
	if not copper then return false end
	if leaving and copper == 0 then
		-- a character that really spent everything was saved by PLAYER_MONEY: a zero now never replaces gold
		local guid = compat().Player.GUID()
		local old = guid and Chars():Part(guid, "money")
		if old and (num(old.copper) or 0) > 0 then return false end
	end
	copper = min(copper, My.MONEY_MAX)
	if not write("money", { copper = copper }) then return false end
	if ns.GoldHistory then ns.GoldHistory:Record(compat().Player.GUID(), copper) end   -- the day's value (M19.11)
	return true
end

function My:ReadSlots()
	if not ready("slots") then return false end
	local free, total = compat().Container.BagSpace()
	if total <= 0 then return false end   -- the bags have not loaded yet
	return write("slots", { free = free, total = total })
end

local function rank(v)
	v = num(v)
	if v and v >= 0 and v <= My.RANK_MAX then return floor(v) end
	return nil
end

function My:ReadProfs()
	if not ready("profs") then return false end
	local list = {}
	for _, p in ipairs(compat().TradeSkill.OwnSkills() or {}) do
		local id, r = num(p.skillLine), rank(p.rank)
		if id and r and r >= 1 then
			local m = rank(p.maxRank)
			list[#list + 1] = { id = floor(id), n = type(p.name) == "string" and ns.Normalize.Cut(p.name, 40) or nil, r = r,
				m = m and m >= r and m or nil, p = p.primary == true or nil }
			if #list == My.PROFS_MAX then break end
		end
	end
	-- C_SkillInfo can be empty for a moment at login: an empty read never replaces a good one
	if #list == 0 then
		local guid = compat().Player.GUID()
		if guid and Chars():Part(guid, "profs") then return false end
	end
	return write("profs", { list = list })
end

function My:ReadRest(leaving)
	if not ready("rest") then return false end
	local rest = compat().Player.Rest()
	if not rest.max or (leaving and rest.xp == 0) then
		local guid = compat().Player.GUID()
		local old = guid and Chars():Part(guid, "rest")
		-- without the level's experience, or with nothing rested at logout, a good read is kept (#563)
		if old and num(old.max) and (not rest.max or (num(old.xp) or 0) > 0) then return false end
	end
	return write("rest", { xp = rest.xp, max = rest.max, resting = rest.resting or nil, level = compat().Player.Level() })
end

function My:ReadAll(leaving)
	local done = 0
	for _, read in ipairs({ "ReadMoney", "ReadSlots", "ReadProfs", "ReadRest" }) do
		if self[read](self, leaving) then done = done + 1 end
	end
	return done
end

-- A profession window was read (Data/RecipeScan.lua): its count of learned recipes, per profession with its own time.
-- A read from the window's filtered list may be partial: it never lowers the count.
function My:RecipesRead(read)
	if type(read) ~= "table" or not num(read.skillLine) or type(read.ids) ~= "table" then return false end
	if not My.Enabled() or demo() then return false end
	local guid = mine()
	if not guid then return false end
	local old = Chars():Part(guid, "recipes") or {}
	local data, t = {}, now()
	for id, e in pairs(old) do
		if type(id) == "number" and type(e) == "table" then data[id] = { n = e.n, at = e.at } end
	end
	local line = floor(read.skillLine)
	local n = #read.ids
	if read.filtered and data[line] and (data[line].n or 0) > n then n = data[line].n end
	data[line] = { n = n, at = t }
	return write("recipes", data)
end

---------------------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------------------
local READS = { money = "ReadMoney", slots = "ReadSlots", profs = "ReadProfs", rest = "ReadRest" }

local function after(delay, fn)
	local C = compat()
	if not (C and C.After and C.After(delay, fn)) then fn() end
end

-- Gathers a burst of events: one read `DELAY[part]` seconds after the first.
local function soon(part)
	if state.timers[part] then return end
	state.timers[part] = true
	local epoch = state.epoch
	after(My.DELAY[part] or 0, function()
		if epoch ~= state.epoch then return end
		state.timers[part] = nil
		My[READS[part]](My)
	end)
end

function My:OnEvent(event)
	if not My.Enabled() then return end
	if event == "PLAYER_ENTERING_WORLD" then
		local epoch = state.epoch
		local delay = (Chars().LOGIN_DELAY or 3) + My.LOGIN_DELAY
		after(delay, function() if epoch == state.epoch then My:ReadAll() end end)
	elseif event == "PLAYER_MONEY" then
		self:ReadMoney()
	elseif event == "BAG_UPDATE_DELAYED" then
		soon("slots")
	elseif event == "SKILL_LINES_CHANGED" then
		soon("profs")
	elseif event == "PLAYER_REGEN_ENABLED" then
		local pending = state.pending
		state.pending = {}
		for part in pairs(pending) do self[READS[part]](self) end
	elseif event == "PLAYER_LOGOUT" then
		self:ReadAll(true)
	else   -- PLAYER_UPDATE_RESTING, PLAYER_XP_UPDATE, UPDATE_EXHAUSTION, PLAYER_LEVEL_UP
		soon("rest")
	end
end

function My:Reset() resetState() end

---------------------------------------------------------------------------------------------------------------------
-- The rows of the page
---------------------------------------------------------------------------------------------------------------------
-- The rested experience now, in % of a level: what the game said at the last read, plus what the time since then gives
-- (5 % per 8 hours resting, a quarter of it elsewhere [verify]), at most 150 %. Returns pct, estimated; nil, "max" at
-- the highest level; nil when never read.
function My.RestNow(row, t)
	local rest = type(row) == "table" and row.rest or nil
	if type(row) == "table" and num(row.level) and compat() and row.level >= compat().Player.MaxLevel() then return nil, "max" end
	if type(rest) ~= "table" or not num(rest.max) or rest.max <= 0 then return nil end
	local pct = (num(rest.xp) or 0) / rest.max * 100
	local elapsed = max(0, (t or now()) - (num(row.restAt) or (t or now())))
	if not row.isSelf and elapsed > 0 then
		pct = pct + elapsed * My.REST_RATE * (rest.resting and 1 or My.REST_OUTSIDE)
	end
	pct = min(My.REST_CAP, max(0, pct))
	return floor(pct + 0.5), (not row.isSelf) and elapsed >= My.REST_ESTIMATE
end

local function fill(row, R)
	local money, moneyAt = R:Part(row.guid, "money")
	row.money, row.moneyAt = money and num(money.copper), money and moneyAt
	local slots, slotsAt = R:Part(row.guid, "slots")
	row.free, row.slots, row.slotsAt = slots and num(slots.free), slots and num(slots.total), slots and slotsAt
	local profs, profsAt = R:Part(row.guid, "profs")
	local recipes = R:Part(row.guid, "recipes") or {}
	row.profs, row.profsAt = {}, profs and profsAt
	for _, p in ipairs(profs and type(profs.list) == "table" and profs.list or {}) do
		if type(p) == "table" and num(p.id) then
			local rec = type(recipes[p.id]) == "table" and recipes[p.id] or nil
			row.profs[#row.profs + 1] = { id = p.id, name = p.n, rank = num(p.r), maxRank = num(p.m), primary = p.p == true,
				recipes = rec and num(rec.n), recipesAt = rec and num(rec.at) }
		end
	end
	local il, ilAt = R:Part(row.guid, "il")   -- #504: the local reading, never the `il` of the guild's record
	row.il = il and ns.ItemLevel and ns.ItemLevel.Valid(il.v) or nil
	row.ilAt = row.il and ilAt or nil
	local rest, restAt = R:Part(row.guid, "rest")
	row.rest, row.restAt = rest, rest and restAt
	if ns.Inventory then
		local free, total, at = ns.Inventory:BankSpace(row.guid)   -- #514: only when the bank was read
		if free then row.bankFree, row.bankSlots, row.bankAt = free, total, at end
		row.mailAt = ns.Inventory:PartAt(row.guid, "mail")
		local copper, at = ns.Inventory:MailMoney(row.guid)
		if copper > 0 then row.mailMoney, row.mailMoneyAt = copper, at end
	end
	row.ages = R:Ages(row.guid)
	return row
end

-- Invented characters for the demo (PER-08): two factions, one outside the guild, one never seen with its bags.
local function demoRows()
	local t = now()
	local key = ns.GuildKey and ns.GuildKey:Current() or "Forever/Nebula"
	local function prof(id, name, r, m, primary, recipes, age)
		return { id = id, name = name, rank = r, maxRank = m, primary = primary, recipes = recipes, recipesAt = recipes and t - age or nil }
	end
	local rows = {
		{ guid = "Player-0-00DE0001", name = "Aria Dawnsong", realm = "Forever", faction = "Alliance", classFile = "PALADIN",
			race = "Human", level = 60, guild = key, seen = t, isSelf = true, money = 4235075, moneyAt = t, free = 23,
			slots = 88, slotsAt = t, profsAt = t, profs = { prof(164, "Blacksmithing", 300, 300, true, 211, 3600),
				prof(186, "Mining", 300, 300, true, nil), prof(185, "Cooking", 225, 300, false, 41, 86400) },
			rest = { xp = 0, max = 1 }, restAt = t },
		{ guid = "Player-0-00DE0002", name = "Grom Ashfang", realm = "Forever", faction = "Horde", classFile = "WARRIOR",
			race = "Orc", level = 34, guild = "", seen = t - 3 * 86400, money = 128940, moneyAt = t - 3 * 86400, free = 4,
			slots = 52, slotsAt = t - 3 * 86400, profsAt = t - 3 * 86400, profs = { prof(182, "Herbalism", 165, 225, true, nil),
				prof(171, "Alchemy", 140, 225, true, 38, 3 * 86400) }, rest = { xp = 9000, max = 20000, resting = true },
			restAt = t - 3 * 86400 },
		{ guid = "Player-0-00DE0003", name = "Lys Moonwhisper", realm = "Forever", faction = "Alliance", classFile = "PRIEST",
			race = "NightElf", level = 58, guild = "Forever/Silver Dawn", seen = t - 12 * 86400, money = 2210500,
			moneyAt = t - 12 * 86400, free = 30, slots = 80, slotsAt = t - 12 * 86400, profsAt = t - 12 * 86400,
			profs = { prof(197, "Tailoring", 280, 300, true, 96, 12 * 86400), prof(333, "Enchanting", 265, 300, true, nil) },
			rest = { xp = 50000, max = 160000 }, restAt = t - 12 * 86400 },
		{ guid = "Player-0-00DE0004", name = "Bankie Coinsworth", realm = "Forever", faction = "Alliance", classFile = "MAGE",
			race = "Gnome", level = 5, guild = key, seen = t - 40 * 86400, money = 15000000, moneyAt = t - 40 * 86400, profs = {} },
	}
	rows[1].bankFree, rows[1].bankSlots, rows[1].bankAt = 41, 98, t - 2 * 86400
	rows[1].mailAt = t - 3600
	rows[1].il, rows[1].ilAt = 62, t
	rows[2].il, rows[2].ilAt = 31, t - 3 * 86400
	rows[3].il, rows[3].ilAt = 55, t - 12 * 86400
	rows[3].bankFree, rows[3].bankSlots, rows[3].bankAt = 6, 98, t - 12 * 86400
	for _, r in ipairs(rows) do
		r.demo = true
		r.ages = { { part = "money", at = r.moneyAt }, { part = "slots", at = r.slotsAt }, { part = "bags", at = r.slotsAt },
			{ part = "bank", at = r.bankAt }, { part = "mail", at = nil },
			{ part = "profs", at = r.profsAt }, { part = "rest", at = r.restAt }, { part = "il", at = r.ilAt } }
	end
	return rows
end

function My:Rows(opts)
	if demo() then return demoRows() end
	local R = Chars()
	if not (R and My.Enabled()) then return {} end
	local out = {}
	for i, row in ipairs(R:List(opts)) do out[i] = fill(row, R) end
	return out
end

function My.Total(rows)
	local copper, unknown, mail = 0, 0, 0
	for _, r in ipairs(rows or {}) do
		if num(r.money) then copper = copper + r.money else unknown = unknown + 1 end
		mail = mail + (num(r.mailMoney) or 0)
	end
	return copper, unknown, mail
end

---------------------------------------------------------------------------------------------------------------------
-- The account's summary for the icon's tooltip and the digest (#506, SPEC-23 §2.12)
---------------------------------------------------------------------------------------------------------------------
My.SUMMARY_TTL = 60          -- seconds a summary is kept: cooldowns end and mail expires with time alone
local summary = { version = 0, builds = 0 }   -- version moves with every change of the data behind it
function My.SummaryChanged() summary.version = summary.version + 1 end
function My.SummaryBuilds() return summary.builds end   -- how many times it was built (the tests)

-- { gold, week, cooldowns, mail, due, things } of the characters not hidden, or nil (off, demo, nothing to say). A part
-- with nothing to say is nil or 0 and has no line. Read from what the other modules already hold: nothing is asked of
-- the game. Cached: the same answer until the data changes or SUMMARY_TTL passes.
function My:Summary(t)
	if not My.Enabled() or demo() then return nil end
	t = t or now()
	local c = summary.cache
	if c and c.version == summary.version and t >= c.at and t - c.at < My.SUMMARY_TTL then return c.data end
	summary.builds = summary.builds + 1
	local data = { cooldowns = 0, mail = 0, due = 0 }
	if ns.GoldHistory then
		local gold, week, any = 0, 0, false
		for _, row in ipairs(ns.GoldHistory:Rows()) do
			if num(row.now) then gold = gold + row.now end
			if num(row.week) then week, any = week + row.week, true end
		end
		if gold > 0 then data.gold, data.week = gold, any and week or nil end
	end
	if ns.Timers then
		for _, r in ipairs(ns.Timers:Rows(t)) do
			if r.kind == "cooldown" and r.ready then data.cooldowns = data.cooldowns + 1 end
		end
	end
	if ns.Todo and ns.Todo.Enabled() then
		for _, r in ipairs(ns.Todo:Reminders(t)) do
			if r.kind == "mail" then data.mail = data.mail + 1 else data.due = data.due + 1 end
		end
		local day = compat().ServerDay()
		for _, task in ipairs(ns.Todo:List()) do
			if num(task.due) and task.due <= day then data.due = data.due + 1 end
		end
	end
	data.things = data.cooldowns + data.mail + data.due
	if not data.gold and data.things == 0 then data = nil end
	summary.cache = { at = t, version = summary.version, data = data or false }
	return data
end

-- The lines of the tooltip, each only when it has something to say: { text, token } (token "text" or "gold").
function My.SummaryLines(data)
	local out = {}
	if type(data) ~= "table" then return out end
	local function money(c) return ns.BankView and ns.BankView.MoneyText(c) or tostring(c) end
	local L = ns.L
	if data.gold then
		if data.week and data.week ~= 0 then
			local diff = (data.week < 0 and "-" or "+") .. money(math.abs(data.week))
			out[#out + 1] = { text = L["PERS_TIP_GOLD_WEEK"]:format(money(data.gold), diff), token = "gold" }
		else
			out[#out + 1] = { text = L["PERS_TIP_GOLD"]:format(money(data.gold)), token = "gold" }
		end
	end
	local function counted(n, key)
		if n > 0 then out[#out + 1] = { text = L[ns.Locales.PluralKey(n, key .. "_ONE", key)]:format(n), token = "text" } end
	end
	counted(data.cooldowns, "PERS_TIP_CD")
	counted(data.mail, "PERS_TIP_MAIL")
	counted(data.due, "PERS_TIP_DUE")
	return out
end

-- Counts only (SPEC-09 §6): never names, GUIDs or amounts.
function My:DebugLines()
	local r = state.reads
	return { ("My characters: reads money %d, slots %d, profs %d, recipes %d, rest %d; summaries built %d; waiting for combat %d"):format(
		r.money, r.slots, r.profs, r.recipes, r.rest, summary.builds, (function() local n = 0 for _ in pairs(state.pending) do n = n + 1 end return n end)()) }
end

if ns.Characters then
	local DEF = {
		money = { reads = "login, PLAYER_MONEY, logout" },
		slots = { reads = "login, BAG_UPDATE_DELAYED, logout" },
		profs = { reads = "login, SKILL_LINES_CHANGED, logout" },
		recipes = { reads = "the game's profession window" },
		rest = { reads = "login, PLAYER_UPDATE_RESTING, PLAYER_XP_UPDATE, UPDATE_EXHAUSTION, logout" },
	}
	-- a deleted character loses its gold and time-played histories, its diary and its tasks too (M19.11-M19.14, SPEC-23 §3.6)
	DEF.money.forget = function(guid)
		if ns.GoldHistory then ns.GoldHistory:Forget(guid) end
		if ns.Played then ns.Played:Forget(guid) end
		if ns.Diary then ns.Diary:Forget(guid) end   -- and its diary (M19.13)
		if ns.Todo then ns.Todo:Forget(guid) end     -- and the tasks written for it (M19.14)
	end
	for _, part in ipairs(My.PARTS) do
		ns.Characters:RegisterPart(part, { reads = DEF[part].reads, shows = "M19.2 My characters", forget = DEF[part].forget })
	end
end

if ns.addon then
	ns.addon.MyCharacters = My
	if ns.Bus then
		for _, event in ipairs({ "CHARACTERS_CHANGED", "INVENTORY_CHANGED", "TODO_CHANGED" }) do ns.Bus:On(event, My.SummaryChanged) end
	end
	ns.EmbedEvents(My)
	for _, event in ipairs(My.EVENTS) do
		pcall(My.RegisterEvent, My, event, function(ev, arg) My:OnEvent(ev, arg) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if My.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("My characters", function() return My:DebugLines() end)
			end
		end)
	end
end
