-- ChatWords: a notice when a word the player chose, or their character's name, appears in guild chat (#510, review I-15;
-- SPEC-13 §11). Lua 5.1.
--
-- OFF until the player adds a word or turns the name on (there is no switch: with no word there is nothing to look for).
-- It reads the event CHAT_MSG_GUILD (an event handler, not a chat filter: nothing is returned to the game, no line is
-- changed or hidden) and tells the match through the notification centre (module "words", kind "word": a chat line and a
-- toast, a sound if the player chose it, with the rules of combat, instances and quiet hours of Data/Notify.lua).
--
-- LOCAL ONLY. No message text is ever saved or sent: the notice carries only the WORD that matched and the sender's
-- name; the notices of this module are never kept in the saved variables (`session`), and nothing here calls the network.
-- The words and the name's switch are the player's own setting (account.settings.chatWords, a list of at most MAX_WORDS
-- texts of 2..MAX_LEN characters).
--
--   * whole words only, the case ignored (also for accents, Greek and Cyrillic: Normalize.Fold); a Han or Hangul word,
--     which has no spaces around it, is found inside a sentence;
--   * never the player's own messages (the character, an alt of the account, the name the client gives);
--   * a pause of PAUSE seconds between two notices of the same word; one notice at most per message;
--   * a message or a sender the client hides (a secret value) or gives as something else than text is not read.
--
--   ChatWords:Words() -> { word, ... } a copy; ChatWords:NameOn()
--   ChatWords:Add(text) -> true, or false and why ("empty" | "short" | "long" | "bad" | "full" | "dup")
--   ChatWords:Remove(word) -> true when it was there; ChatWords:SetName(on)
--   ChatWords.Match(text, folded) -> true when the folded word is a whole word of the message
--   ChatWords:OnChat(text, author, guid) -> the word that was told, or nil
-- Bus: CHATWORDS_CHANGED().
local ADDON_NAME, ns = ...
ns = ns or {}
local W = {}
ns.ChatWords, ns.modules = W, ns.modules or {}
ns.modules.ChatWords = W

local type, ipairs, pairs, pcall, tostring = type, ipairs, pairs, pcall, tostring
local byte, sub = string.byte, string.sub

W.MODULE = "words"
W.MAX_WORDS = 10
W.MIN_LEN = 2
W.MAX_LEN = 24     -- characters of a word
W.PAUSE = 120      -- seconds between two notices of the same word
W.TEXT_MAX = 512   -- bytes of a message that are looked at

local state
local function resetState()
	state = { compiled = nil, at = {}, told = 0, read = 0, skipped = 0 }
	W.state = state
end
resetState()

local function compat() return ns.Compat end
local function Fold(s) return ns.Normalize.Fold(s) end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

local function setting()
	local v = ns.Config and ns.Config:Get("account.settings.chatWords")
	return type(v) == "table" and v or { words = {}, name = false }
end

function W:Words()
	local out = {}
	for _, w in ipairs(setting().words or {}) do if type(w) == "string" then out[#out + 1] = w end end
	return out
end

function W:NameOn() return setting().name == true end

local function save(words, name)
	local ok = ns.Config and ns.Config:Set("account.settings.chatWords", { words = words, name = name == true })
	state.compiled = nil
	if ok then emit("CHATWORDS_CHANGED") end
	return ok and true or false
end

-- The text as it is kept: trimmed, spaces squeezed, no control character and no `|`.
function W.Clean(text)
	if type(text) ~= "string" then return "" end
	return (text:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

function W:Add(text)
	text = W.Clean(text)
	if text == "" then return false, "empty" end
	if text:find("[%[%]]") then return false, "bad" end
	local len = ns.Normalize.Utf8Len(text)
	if len < W.MIN_LEN then return false, "short" end
	if len > W.MAX_LEN then return false, "long" end
	local words = self:Words()
	local folded = Fold(text)
	for _, w in ipairs(words) do if Fold(w) == folded then return false, "dup" end end
	if #words >= W.MAX_WORDS then return false, "full" end
	words[#words + 1] = text
	return save(words, self:NameOn()), nil
end

function W:Remove(word)
	local words, out, found = self:Words(), {}, false
	local folded = Fold(tostring(word))
	for _, w in ipairs(words) do
		if not found and Fold(w) == folded then found = true else out[#out + 1] = w end
	end
	if not found then return false end
	return save(out, self:NameOn())
end

function W:SetName(on)
	if (on == true) == self:NameOn() then return true end
	return save(self:Words(), on == true)
end

---------------------------------------------------------------------------------------------------------------------
-- Whole words
---------------------------------------------------------------------------------------------------------------------
-- The code point that starts at byte i of a UTF-8 text, or -1.
local function decode(s, i)
	local b = byte(s, i)
	if not b then return -1 end
	if b < 0x80 then return b end
	local n = b >= 0xF0 and 3 or b >= 0xE0 and 2 or b >= 0xC0 and 1 or 0
	if n == 0 or i + n > #s then return -1 end
	local cp = b - (n == 3 and 0xF0 or n == 2 and 0xE0 or 0xC0)
	for k = 1, n do
		local c = byte(s, i + k)
		if not c or c < 0x80 or c >= 0xC0 then return -1 end
		cp = cp * 64 + (c - 0x80)
	end
	return cp
end

-- A letter or a digit of a script that separates its words with spaces: ASCII, Latin, Greek, Cyrillic.
local function wordCP(cp)
	return (cp >= 48 and cp <= 57) or (cp >= 65 and cp <= 90) or (cp >= 97 and cp <= 122)
		or (cp >= 0xC0 and cp <= 0x24F and cp ~= 0xD7 and cp ~= 0xF7) or (cp >= 0x370 and cp <= 0x52F)
		or (cp >= 0x1E00 and cp <= 0x1FFF)
end

local function startOf(s, i)   -- the first byte of the character that ends at byte i
	while i > 1 do
		local b = byte(s, i)
		if b < 0x80 or b >= 0xC0 then break end
		i = i - 1
	end
	return i
end

-- true when `needle` (folded) is a whole word of `hay` (folded).
function W.Match(hay, needle)
	if type(hay) ~= "string" or type(needle) ~= "string" or needle == "" then return false end
	local from = 1
	while true do
		local a, b = hay:find(needle, from, true)
		if not a then return false end
		local beforeOk = a == 1 or not wordCP(decode(hay, startOf(hay, a - 1)))
		local afterOk = b >= #hay or not wordCP(decode(hay, b + 1))
		if beforeOk and afterOk then return true end
		from = a + 1
	end
end

-- The message without links and colours, folded and cut: what is compared.
local function prepare(text)
	text = text:gsub("|H[^|]*|h", ""):gsub("|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	if #text > W.TEXT_MAX then text = sub(text, 1, W.TEXT_MAX) end
	return Fold(text)
end

---------------------------------------------------------------------------------------------------------------------
-- The event
---------------------------------------------------------------------------------------------------------------------
-- { { word, folded } } the words and, with the name on, the character's name; built again after a change.
local function compiled()
	if state.compiled then return state.compiled end
	local list, seen = {}, {}
	local function add(word)
		local f = type(word) == "string" and word ~= "" and Fold(word) or nil
		if f and not seen[f] then
			seen[f] = true
			list[#list + 1] = { word = word, folded = f }
		end
	end
	local own
	if W:NameOn() then own = compat() and compat().Player.Name() end
	if own then add(own) end
	for _, w in ipairs(W:Words()) do add(w) end
	state.compiled = list
	return list
end

local function isOwn(author, guid)
	local C = compat()
	if type(guid) == "string" then
		if guid == C.Player.GUID() then return true end
		local A = ns.Accounts
		if A and A.OwnGUIDs and A:OwnGUIDs()[guid] then return true end
	end
	return ns.Transport ~= nil and ns.Transport.IsSelf ~= nil and ns.Transport.IsSelf(author) == true
end

local function senderName(author)
	local short = ns.Roster and ns.Roster.SplitName and ns.Roster.SplitName(author)
	local name = type(short) == "string" and short ~= "" and short or author
	return (name:gsub("[%c|]", ""):sub(1, 40))
end

function W:OnChat(text, author, guid)
	local list = compiled()
	if #list == 0 then return nil end   -- nothing chosen: nothing is read, nothing is looked at
	local C = compat()
	if type(text) ~= "string" or type(author) ~= "string" or C.IsSecret(text) or C.IsSecret(author) then
		state.skipped = state.skipped + 1
		return nil
	end
	if C.IsSecret(guid) then guid = nil end
	if isOwn(author, guid) then return nil end
	state.read = state.read + 1
	local hay = prepare(text)
	local t = C.Now()
	for _, e in ipairs(list) do
		if W.Match(hay, e.folded) then
			local last = state.at[e.folded]
			if last and t - last < W.PAUSE then return nil end   -- the pause between two notices of the same word
			state.at[e.folded] = t
			local N = ns.Notify
			if N and N.Post then
				local entry = N:Post(W.MODULE, "word", { key = "w:" .. e.folded, text = "CW_NOTICE", args = { e.word, senderName(author) } })
				if entry then state.told = state.told + 1 end
			end
			return e.word   -- one notice at most per message
		end
	end
	return nil
end

-- Counts only: never a word, a name or a message (SPEC-09 §6).
function W:DebugLines()
	return { ("Chat words: %d word(s), name %s; %d message(s) looked at, %d told, %d not readable")
		:format(#self:Words(), self:NameOn() and "on" or "off", state.read, state.told, state.skipped) }
end

if ns.Notify then
	ns.Notify:Register(W.MODULE, { label = "CW_TITLE", order = 58,
		-- the notices of what was said in the chat are never kept: they leave the history at logout and after a day
		session = 86400,
		open = function() end,
		kinds = { { id = "word", level = "normal" } } })
end

if ns.addon then
	ns.addon.ChatWords = W
	ns.EmbedEvents(W)
	pcall(W.RegisterEvent, W, "CHAT_MSG_GUILD", function(_, ...)
		local text, author = ...
		local guid = select(12, ...)
		pcall(W.OnChat, W, text, author, guid)
	end)
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Chat words", function() return W:DebugLines() end) end
		end)
	end
end
