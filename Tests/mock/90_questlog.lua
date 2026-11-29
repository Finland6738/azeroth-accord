-- Mock client, part 18: the character's quest log (Accord, M16.2; SPEC-20 §3.1, §3.3, QST-06).
--
-- Imitates, read only (all in the API dump): C_QuestLog.GetNumQuestLogEntries, GetInfo (the QuestInfo fields Accord
-- reads), GetMaxNumQuests, IsEliteQuest, GetQuestTagInfo, GetSuggestedGroupSize, ReadyForTurnIn, IsComplete, IsFailed,
-- GetHeaderIndexForQuest, IsOnQuest, GetTitleForQuestID, GetQuestDifficultyLevel; the events QUEST_ACCEPTED,
-- QUEST_REMOVED, QUEST_TURNED_IN and QUEST_LOG_UPDATE. For the titles (M16.3): GetLogIndexForQuestID,
-- RequestLoadQuestByID (the ids asked are listed in Mock.questlog.requested) and the event QUEST_DATA_LOAD_RESULT.
-- Mock.questlog.client = { [id] = title } are the quests outside the log whose title the client knows;
-- Mock.questlog.Load(id, title) answers a request (title nil: a failure).
-- Every call that changes the log (accept, abandon, share, watch, select, expand or collapse a header: QST-06) fails the
-- test when called; the names called are in Mock.questlog.forbidden.
-- A header the player collapsed (`collapsed = true`) hides the quests under it: numShownEntries leaves them out and
-- GetInfo does not give them, numQuests counts them. Hidden and internal quests are listed (the client shows them to an
-- addon), and counted in numQuests.
-- No log by default: an empty log.
--
-- Configure (kept across Mock.Reload):
--   Mock.questlog.Set(rows)     the log, in order: { header = "Elwynn Forest", collapsed = bool } or a quest
--       { id, title, level, group = n, freq = 0..3, elite, ready, failed, hidden, internal, task, scaling = true (level 0,
--       difficulty = n) }
--   Mock.questlog.Accept(row [, before])   adds a quest (at the end, or before the header `before`) and fires
--       QUEST_ACCEPTED and QUEST_LOG_UPDATE
--   Mock.questlog.Remove(id, turnedIn)     takes it out and fires QUEST_REMOVED (or QUEST_TURNED_IN) and QUEST_LOG_UPDATE
--   Mock.questlog.Update()                 fires QUEST_LOG_UPDATE
--   Mock.questlog.max                      GetMaxNumQuests (default 25); Mock.questlog.missing = true: no C_QuestLog
local Mock, H = ...
local W = Mock.world

W.questlog = W.questlog or { rows = {}, forbidden = {}, max = 25 }
local ql = W.questlog
ql.client, ql.requested = ql.client or {}, ql.requested or {}
Mock.questlog = ql

function ql.Set(rows)
	ql.rows = {}
	for i, r in ipairs(rows or {}) do
		local c = {}
		for k, v in pairs(r) do c[k] = v end
		ql.rows[i] = c
	end
end

local function quest(id)
	for _, r in ipairs(ql.rows) do
		if not r.header and r[1] == id then return r end
	end
	return nil
end

-- The rows the game shows (a collapsed header's quests left out), and numQuests.
local function shown()
	local out, n, hiding = {}, 0, false
	for _, r in ipairs(ql.rows) do
		if r.header then
			hiding = r.collapsed == true
			out[#out + 1] = r
		else
			n = n + 1
			if not hiding then out[#out + 1] = r end
		end
	end
	return out, n
end

function ql.Accept(row, before)
	local at = #ql.rows + 1
	if before then
		for i, r in ipairs(ql.rows) do if r.header == before then at = i + 1 end end
		-- after the header named, before the next one
		while ql.rows[at] and not ql.rows[at].header do at = at + 1 end
	end
	table.insert(ql.rows, at, row)
	Mock.Fire("QUEST_ACCEPTED", row[1])
	Mock.Fire("QUEST_LOG_UPDATE")
end

function ql.Remove(id, turnedIn)
	for i, r in ipairs(ql.rows) do
		if not r.header and r[1] == id then
			table.remove(ql.rows, i)
			break
		end
	end
	if turnedIn then Mock.Fire("QUEST_TURNED_IN", id, 100, 0) else Mock.Fire("QUEST_REMOVED", id, false) end
	Mock.Fire("QUEST_LOG_UPDATE")
end

function ql.Update() Mock.Fire("QUEST_LOG_UPDATE") end

function ql.Load(id, title)
	if title then ql.client[id] = title end
	Mock.Fire("QUEST_DATA_LOAD_RESULT", id, title ~= nil)
end

local function forbid(name)
	return function()
		ql.forbidden[#ql.forbidden + 1] = name
		error("Accord must not call " .. name .. " (SPEC-20 QST-06)", 2)
	end
end

local api = {}
function api.GetNumQuestLogEntries()
	local list, n = shown()
	return #list, n
end
function api.GetInfo(index)
	local r = (shown())[index]
	if not r then return nil end
	if r.header then
		return { title = r.header, questLogIndex = index, questID = 0, level = 0, difficultyLevel = 0, suggestedGroup = 0,
			isHeader = true, isCollapsed = r.collapsed == true, isHidden = false, isInternalOnly = false, isTask = false,
			isBounty = false, questClassification = 0 }
	end
	return { title = r[2], questLogIndex = index, questID = r[1], level = r.scaling and 0 or (r[3] or 1),
		difficultyLevel = r.difficulty or r[3] or 1, suggestedGroup = r.group or 0, frequency = r.freq or 0,
		isHeader = false, isCollapsed = false, isHidden = r.hidden == true, isInternalOnly = r.internal == true,
		isTask = r.task == true, isBounty = false, isScaling = r.scaling == true, questClassification = 0 }
end
function api.GetMaxNumQuests() return ql.max end
function api.IsEliteQuest(id) local r = quest(id) return r ~= nil and r.elite == true end
function api.GetQuestTagInfo(id)
	local r = quest(id)
	if not r then return nil end
	return { tagName = r.elite and "Elite" or "", tagID = r.elite and 1 or 0, isElite = r.elite == true }
end
function api.GetSuggestedGroupSize(id) local r = quest(id) return r and r.group or 0 end
function api.ReadyForTurnIn(id) local r = quest(id) return r ~= nil and r.ready == true end
function api.IsComplete(id) local r = quest(id) return r ~= nil and r.ready == true end
function api.IsFailed(id) local r = quest(id) return r ~= nil and r.failed == true end
function api.IsOnQuest(id) return quest(id) ~= nil end
function api.GetTitleForQuestID(id) local r = quest(id) return r and r[2] or ql.client[id] end
function api.GetLogIndexForQuestID(id)
	for i, r in ipairs((shown())) do if not r.header and r[1] == id then return i end end
	return nil
end
function api.RequestLoadQuestByID(id) ql.requested[#ql.requested + 1] = id end
function api.GetQuestDifficultyLevel(id) local r = quest(id) return r and (r.difficulty or r[3]) or 0 end
function api.GetHeaderIndexForQuest(id)
	local header
	for _, r in ipairs(ql.rows) do
		if r.header then header = r
		elseif r[1] == id then break end
	end
	for i, r in ipairs((shown())) do if r == header then return i end end
	return nil
end
for _, name in ipairs({ "AbandonQuest", "SetAbandonQuest", "AddQuestWatch", "RemoveQuestWatch", "SetSelectedQuest",
	"AddWorldQuestWatch", "RemoveWorldQuestWatch", "SortQuestWatches", "SetMapForQuestPOIs" }) do
	api[name] = forbid("C_QuestLog." .. name)
end

local globalsForbidden = { "ExpandQuestHeader", "CollapseQuestHeader", "AcceptQuest", "AbandonQuest", "SetAbandonQuest",
	"QuestLogPushQuest", "SelectQuestLogEntry", "AddQuestWatch", "RemoveQuestWatch", "CompleteQuest", "GetQuestReward" }

function ql.Install()
	if ql.missing then
		C_QuestLog = nil
	else
		C_QuestLog = api
	end
	for _, name in ipairs(globalsForbidden) do _G[name] = forbid(name) end
end
ql.Install()
