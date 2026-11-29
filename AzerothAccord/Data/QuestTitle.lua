-- QuestTitle: the title shown for a quest (M16.3; SPEC-20 §6.3; SPEC-10 Q79, Q80, R33). Lua 5.1.
--
-- Order          1. the client's own title: from the own quest log, else C_QuestLog.GetTitleForQuestID; 2. the sender's
--                title (`t` of a quest log record: the most frequent among the records in the client's language, else the
--                most frequent of all); 3. "Quest #<id>". The titles come only from the game (the owner's answer to Q79):
--                no table, no other addon. Nothing is cached: the client's title shows as soon as the game has it.
-- Requests       for a quest the client does not know, C_QuestLog.RequestLoadQuestByID: only for the rows a view says it
--                shows (QuestTitle:Rows), at most PER_MINUTE in any 60 seconds and once per id per session. The rows over
--                the limit wait for room while they stay shown; QuestTitle:Rows(nil) (the view closed) drops them. The
--                answer is the event QUEST_DATA_LOAD_RESULT(questID, success). Whether Forever answers for every id, and
--                in which language, is [verify] in M16.6 (R33).
-- Switch: Features.On("quests"), off until M16.6: nothing is asked. In demo mode the client is not asked and its titles
-- are not read: the demo's invented titles are the senders'.
-- Bus: QUEST_TITLES_CHANGED() when the game loaded a title that was asked for or is shown.
local ADDON_NAME, ns = ...
ns = ns or {}
local QuestTitle = {}
ns.QuestTitle, ns.modules = QuestTitle, ns.modules or {}
ns.modules.QuestTitle = QuestTitle

local type, pairs, ipairs, tonumber = type, pairs, ipairs, tonumber
local floor, max = math.floor, math.max
local sort = table.sort

QuestTitle.PER_MINUTE = 20
QuestTitle.WINDOW = 60           -- seconds
QuestTitle.EMIT_DELAY = 0.5      -- answers that come together are announced once

local asked = {}                 -- quest id -> true: asked in this session
local times = {}                 -- Compat.Now() of the requests inside the window, oldest first
local queue = {}                 -- ids shown and unknown that wait for room
local shown = {}                 -- quest id -> true: the rows a view shows now
local timer, emitting
QuestTitle.stats = { asked = 0, loaded = 0, failed = 0 }

local function compat() return ns.Compat end
local function enabled() return ns.Features ~= nil and ns.Features.On("quests") end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

local function questId(v)
	v = tonumber(v)
	if v and v >= 1 and v == floor(v) and v <= ns.QuestLog.MAX_ID then return v end
	return nil
end

-- The client's own title: the own quest log's, else the one the client holds for the id; nil when it knows neither.
function QuestTitle:Client(id)
	local C = compat()
	local Q = C and C.Quest
	id = questId(id)
	if not (id and Q) or demo() then return nil end
	local L = ns.QuestLog
	return L.Clean(Q.LogTitle(id), L.TITLE_MAX) or L.Clean(Q.Title(id), L.TITLE_MAX)
end

-- The senders' title: from `records` ({ [guid] = record }, default every live record of the guild). Records in the
-- client's language come first; among equals the most frequent title wins, then the first in order.
function QuestTitle:Sender(id, records)
	id = questId(id)
	if not id then return nil end
	records = records or ns.QuestLog:All()
	local locale = compat().Quest.Locale()
	local mine, all = {}, {}
	for _, rec in pairs(records) do
		local title = type(rec) == "table" and type(rec.t) == "table" and rec.t[id]
		if title then
			title = ns.QuestLog.Clean(title, ns.QuestLog.TITLE_MAX)
		end
		if title then
			all[title] = (all[title] or 0) + 1
			if locale and rec.lc == locale then mine[title] = (mine[title] or 0) + 1 end
		end
	end
	local counts = next(mine) and mine or all
	local list = {}
	for title in pairs(counts) do list[#list + 1] = title end
	sort(list, function(a, b)
		if counts[a] ~= counts[b] then return counts[a] > counts[b] end
		return a < b
	end)
	return list[1]
end

-- The title to show and where it comes from: "client", "sender" or "id". Asks nothing (see Rows).
function QuestTitle:Get(id, records)
	local title = self:Client(id)
	if title then return title, "client" end
	title = self:Sender(id, records)
	if title then return title, "sender" end
	return ns.L["QUEST_UNTITLED"]:format(tonumber(id) or 0), "id"
end

---------------------------------------------------------------------------------------------------------------------
-- Asking the client (only for the rows shown)
---------------------------------------------------------------------------------------------------------------------
local function stop()
	if timer and timer.Cancel then timer:Cancel() end
	timer = nil
end

local function pump()
	stop()
	if not enabled() or demo() then return end
	local Q, t = compat().Quest, compat().Now()
	while times[1] and times[1] <= t - QuestTitle.WINDOW do table.remove(times, 1) end
	while queue[1] and #times < QuestTitle.PER_MINUTE do
		local id = table.remove(queue, 1)
		if not asked[id] and not QuestTitle:Client(id) and Q.RequestLoad(id) then
			asked[id] = true
			times[#times + 1] = t
			QuestTitle.stats.asked = QuestTitle.stats.asked + 1
		end
	end
	if queue[1] then
		timer = compat().NewTimer(max(times[1] + QuestTitle.WINDOW - t, 0.1), function()
			timer = nil
			pump()
		end)
	end
end

-- The quest ids of the rows a view shows now, in their order; nil or an empty list when it shows none (closed). Replaces
-- what was waiting, so only shown rows are ever asked for.
function QuestTitle:Rows(ids)
	queue, shown = {}, {}
	if not enabled() or demo() then return stop() end
	for _, v in ipairs(ids or {}) do
		local id = questId(v)
		if id and not shown[id] then
			shown[id] = true
			if not asked[id] and not self:Client(id) then queue[#queue + 1] = id end
		end
	end
	pump()
end

function QuestTitle:OnLoadResult(id, success)
	id = questId(id)
	if not enabled() or not id or not (asked[id] or shown[id]) then return end
	if not success then
		self.stats.failed = self.stats.failed + 1
		return
	end
	self.stats.loaded = self.stats.loaded + 1
	if emitting then return end
	emitting = true
	compat().After(QuestTitle.EMIT_DELAY, function()
		emitting = false
		if ns.Bus then ns.Bus:Emit("QUEST_TITLES_CHANGED") end
	end)
end

function QuestTitle:DebugLines()
	local s = self.stats
	return { ("  titles: asked the client %d, loaded %d, failed %d, waiting %d"):format(s.asked, s.loaded, s.failed, #queue) }
end

if ns.addon then
	ns.addon.QuestTitle = QuestTitle
	LibStub("AceEvent-3.0"):Embed(QuestTitle)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not enabled() then return end
			QuestTitle:RegisterEvent("QUEST_DATA_LOAD_RESULT", function(_, id, success) QuestTitle:OnLoadResult(id, success) end)
		end)
	end
end
