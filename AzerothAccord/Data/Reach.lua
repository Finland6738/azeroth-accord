-- Reach: the one door for a whisper or an invitation the player starts with a click (review M-02 and M-03, issue #455).
-- Lua 5.1.
--
-- Every view with a Whisper or Invite button goes through here: the member card, the quest holders, orders, the
-- suggestions, the board, mentors, the wishlist, auctions and the officers' applications (SPEC-25 §15.9).
--   who       a GUID (the roster's entry at the moment of the click) or a name (an applicant outside the guild).
--   spelling  for a member of the roster, Transport.WhisperTarget (the sender string the game gave last, then the
--             roster's name and its link form; a spelling the game refused is skipped: the whisper fix of 2026-11-28,
--             SPEC-02 §1.1), else the roster's name. A name outside the roster is used as given: its first name could
--             be a guildmate's, and the whisper must not go to them.
--   Whisper(who, text)  opens the chat box with the whisper typed in; the player reads it and sends it (the addon never
--             whispers). Not refused for an offline member: the game says so itself.
--   Invite(who)         the group invitation. Refused before the call: offline, combat, already in the group, not the
--             leader; after it: "blocked" (the client refused the protected call, Compat.Protected) or "client".
--   GuildInvite(who)    the guild invitation of an officer: "rank", "blocked" or "client".
-- Each answers ok, why, line (why nil when ok): `line` is the chat text that says what happened (Reach.Say prints it).
-- ADR 0023: only a click calls these; nothing here acts by itself.
local ADDON_NAME, ns = ...
ns = ns or {}
local Reach = {}
ns.Reach, ns.modules = Reach, ns.modules or {}
ns.modules.Reach = Reach

local L = ns.L
local function C() return ns.Compat end

local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text):gsub("|", "||")) end

-- The roster's entry for `who` (by GUID, else by name), the name to hand to the client and the name to show; nil for a
-- GUID the roster does not know. A character name never has a digit and a GUID always has one: a GUID is never
-- whispered as a name.
function Reach.Resolve(who)
	if type(who) ~= "string" or who == "" or C().IsSecret(who) then return nil end
	local R = ns.Roster
	local e = R and R:ByGUID(who)
	if not e and R and not who:find("%d") then
		e = R:ByName(who)
		-- only the roster's own spelling or its link form: ByName also matches a first name alone, and an applicant
		-- "Name-Realm" outside the guild is not the guildmate "Name"
		local low, read = who:lower(), C().ShownName(who):lower()
		if e and not (type(e.name) == "string" and (e.name:lower() == low or e.name:lower() == read or (C().LinkName(e.name) or ""):lower() == low)) then
			e = nil
		end
	end
	if e and e.notInGuild then e = nil end
	if e and e.name then return e, Reach.Spelling(e.name), escape(e.short or e.name) end
	if who:find("%d") or not C().PlainName(who) then return nil end
	return nil, C().WithoutForever(who), escape(C().ShownName(who))   -- the game does not know a name with "Forever"
end

-- The spelling a whisper or an invitation to a member of the roster takes now (Transport.WhisperTarget, PR #209), else
-- the roster's name.
function Reach.Spelling(name)
	local form = ns.Transport and ns.Transport.WhisperTarget(name)
	return form or name
end

-- true when the character is in the player's party or raid (by GUID, or by name where the game hides the GUID).
function Reach.InGroup(guid, name)
	local T = ns.Transport
	local id = name and T and T.PeerId(name)
	for _, m in ipairs(C().Group.Members()) do
		if guid and m.guid == guid then return true end
		if id and m.name and T.PeerId(m.name) == id then return true end
	end
	return false
end

local function isMe(e) return e ~= nil and e.guid ~= nil and e.guid == C().Player.GUID() end

-- Opens the chat box on a whisper to `who` with `text` typed in.
function Reach.Whisper(who, text)
	local e, name, shown = Reach.Resolve(who)
	if not name then return false, "unknown", L["REACH_UNKNOWN"] end
	if isMe(e) then return false, "self", nil end
	if C().Chat.OpenWhisper(name, text or "") then return true, nil end
	return false, "chat", L["QUESTS_WHISPER_FAILED"]:format(shown)
end

-- Invites `who` to the player's group.
function Reach.Invite(who)
	local e, name, shown = Reach.Resolve(who)
	if not name then return false, "unknown", L["REACH_UNKNOWN"] end
	if isMe(e) then return false, "self", nil end
	if e and not e.online then return false, "offline", L["QUESTS_INVITE_OFFLINE"]:format(shown) end
	if C().InCombat() then return false, "combat", L["QUESTS_INVITE_COMBAT"] end
	if Reach.InGroup(e and e.guid, e and e.name or name) then return false, "grouped", L["QUESTS_INVITE_GROUPED"]:format(shown) end
	local G = C().Group
	if not G.CanInvite() then return false, "leader", L["GRP_ERR_LEADER"] end
	local ok, state = G.Invite(name)
	if ok then return true, nil, L["NEW_INVITED"]:format(shown) end
	if state == C().RESTRICTED then return false, "blocked", L["REACH_BLOCKED_INVITE"] end
	return false, "client", L["NEW_INVITE_FAILED"]:format(shown)
end

-- Invites `who` to the guild (an officer's click).
function Reach.GuildInvite(who)
	local _, name, shown = Reach.Resolve(who)
	if not name then return false, "unknown", L["REACH_UNKNOWN"] end
	local G = C().Guild
	if not G.CanInvite() then return false, "rank", nil end
	local ok, state = G.Invite(name)
	if ok then return true, nil end
	if state == C().RESTRICTED then return false, "blocked", L["REACH_BLOCKED_GUILD"] end
	return false, "client", nil
end

-- Prints the line of an answer (nothing for an answer without one). Returns ok.
function Reach.Say(ok, _, line)
	if line and ns.addon then ns.addon:Print(line) end
	return ok
end

-- Whisper or Invite with the line printed: true or false (for a button's handler).
function Reach.WhisperSay(who, text) return Reach.Say(Reach.Whisper(who, text)) end
function Reach.InviteSay(who) return Reach.Say(Reach.Invite(who)) end
if ns.addon then ns.addon.Reach = Reach end   -- also reachable from tests
