-- ApplyModel: what the player's side of the guild applications shows, without frames (M22.2; SPEC-25 §15.8; ADR 0038;
-- SPEC-10 Q224-Q229, Q233). Lua 5.1. The data and the rules are Data/Applications.lua (M22.1); this file only reads them and
-- says what the Apply area, the form and *My applications* draw, so the tests check it without a window.
--
--   Model.Button(guildSpec, now) -> { show, enabled, label, note, token, why, day, rec }
--       the Apply button of a guild (a name or { g, f, gid }): hidden while the switch is off or in a guild; off, with the
--       reason (and the day) in `note`, while Applications:CanApply refuses; on otherwise. A guild whose last answer was
--       "not accepted" keeps the button on (a block is no decline, APP-08) and says so.
--   Model.AskNow(guildSpec) -> request | false, why     *Ask now* (#481): the existing Discovery request to the player
--       targeted, when the game does not say they are in another guild (Accord keeps no member's name: Q147)
--   Model.AskState(guildSpec) -> { text, token, busy } | nil     what the last *Ask now* for that guild is doing
--   Model.Check(text) -> clean message | nil, error text           the form's message (APP-05)
--   Model.Count(text) -> "n/300"                                     the counter under the message
--   Model.Details() -> text                                          what the application carries besides the message
--   Model.RoleChoices() -> { { bit, text, on } }                     the roles the character's class can play
--   Model.Status(rec, now) -> { st, text, detail, token, icon, open, left, soon, warning }
--       a record as *My applications* shows it (`soon`: within Applications.WARN of the expiry, `warning` says what it means)
--   Model.Rows(now) -> { row }, newest first                         the rows of *My applications* (`resendVia`: the
--       member *Send again through this member* would use for a "sent" one, review M-12; `canResend`)
--   Model.ResendTip(row) -> text                                     that button's tooltip
--   Model.Unseen() -> n                                              the badge (the notices of APPLICATION_NOTICE)
--   Model.ErrorText(why, info) -> text                               an Apply that was refused, in words
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.ApplyModel, ns.modules = Model, ns.modules or {}
ns.modules.ApplyModel = Model

local type, ipairs, tostring = type, ipairs, tostring

local function L(key) return ns.L and ns.L[key] or key end
local function A() return ns.Applications end
local function E() return ns.ProfileEnums end
local function serverNow() return ns.Compat.ServerTime() end

-- The icon and the colour of each state: never the colour alone (the icon and the word go with it).
Model.STATE_LOOK = {
	sent = { icon = "hourglass_top", token = "text-2" },
	received = { icon = "hourglass_top", token = "text-1" },
	accepted = { icon = "check", token = "ok" },
	declined = { icon = "close", token = "err" },
	notaccepted = { icon = "close", token = "err" },
	refused = { icon = "close", token = "err" },
	expired = { icon = "close", token = "text-3" },
	withdrawn = { icon = "cancel", token = "text-3" },
}

function Model.Enabled() return A() ~= nil and A().Enabled() end

-- The day a time falls on, as the form and the list write it.
function Model.Day(t) return A() and A().DayText(t) or "?" end

-- An Apply that was refused (Applications:Apply or CanApply), in words.
function Model.ErrorText(why, info)
	if why == "wait" then return L("APP_WHY_WAIT"):format(Model.Day(info)) end
	if why == "applied" then
		local st = type(info) == "table" and Model.Status(info, serverNow()) or nil
		return L("APP_WHY_APPLIED"):format(Model.Day(type(info) == "table" and info.at or nil), st and st.text or "?")
	end
	if why == "busy" then return L("APP_WHY_BUSY"):format(A() and A().OPEN_MAX or 5) end
	if why == "message" then return L("APP_ERR_MESSAGE") end
	local key = "APP_WHY_" .. tostring(why):upper()
	local text = L(key)
	if text ~= key then return text end
	return L("APP_ERR_FAILED"):format(tostring(why))
end

-- The Apply button of the guild `guildSpec`.
function Model.Button(guildSpec, now)
	local out = { show = false, enabled = false, label = L("APP_APPLY") }
	local Ap = A()
	if not (Ap and Ap.Enabled()) or type(guildSpec) == "nil" then return out end
	local guild = Ap.Guild(guildSpec)
	if not guild then return out end
	now = now or serverNow()
	local ok, why, info = Ap:CanApply(guild, now)
	if not ok and (why == "off" or why == "guild") then return out end
	out.show, out.why = true, why
	if ok then
		-- the application goes through a member asked this session (Q225): without one there is nobody to give it to
		local D = ns.Discovery
		local asked = D and D.AskedFor and D:AskedFor(guild.g) or {}
		if #asked == 0 then
			out.why, out.note, out.token = "contact", L("APP_WHY_CONTACT"), "warn"
			local state = Model.AskState(guild)
			out.askNow, out.askBusy = true, state ~= nil and state.busy
			if state then out.note, out.token = state.text, state.token end
			return out
		end
		out.enabled = true
		local recs = Ap:OfGuild(guild.gid)
		local last = recs[#recs]
		if last and Ap.Effective(last, now) == "notaccepted" then
			out.note, out.token = L("APP_WHY_NOTACCEPTED"), "err"
		else
			out.note, out.token = L("APP_ONCE_SHORT"), "text-3"
		end
		return out
	end
	if why == "applied" then
		out.label, out.rec = L("APP_APPLIED"), info
		out.note, out.token = Model.ErrorText(why, info), "text-2"
	elseif why == "wait" then
		out.day = info
		out.note, out.token = Model.ErrorText(why, info), "warn"
	else
		out.note, out.token = Model.ErrorText(why, info), why == "never" and "err" or "warn"
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Ask now (#481)
---------------------------------------------------------------------------------------------------------------------
Model.asked = nil    -- the last *Ask now*: { g, request } or { g, text } (refused before anything left); in memory only
Model.asking = false -- true while its request is being made: the Discover page stays on the guild (UI/Discover.lua)

local function sameGuild(a, b) return type(a) == "string" and type(b) == "string" and a:lower() == b:lower() end

function Model.AskNow(guildSpec)
	local Ap, D = A(), ns.Discovery
	local guild = Ap and Ap.Guild(guildSpec)
	if not (guild and D) then return false, "off" end
	local function refuse(why, text)
		Model.asked = { g = guild.g, text = text }
		return false, why
	end
	local u = ns.Compat.Unit.Player("target")
	if not u then return refuse("target", L("APP_ASK_TARGET"):format(guild.g)) end
	if u.guild and not sameGuild(u.guild, guild.g) then
		return refuse("other", L("APP_ASK_OTHER"):format(ns.Compat.ShownName(u.name), guild.g))
	end
	Model.asking = true
	local request, why, left = D:Ask({ unit = "target" }, true)
	Model.asking = false
	if not request then
		local minutes = math.max(1, math.ceil((left or 0) / 60))
		if why == "wait" then return refuse(why, L("DISC_WAIT"):format(ns.Compat.ShownName(u.name), minutes)) end
		if why == "busy" then return refuse(why, L("DISC_BUSY"):format(minutes)) end
		if why == "faction" then return refuse(why, L("DISC_FACTION")) end
		if why == "demo" then return refuse(why, L("DISC_DEMO")) end
		return refuse(why, Model.ErrorText(why))
	end
	Model.asked = { g = guild.g, request = request }
	return request
end

function Model.AskState(guildSpec)
	local Ap, last = A(), Model.asked
	local guild = Ap and Ap.Guild(guildSpec)
	if not (guild and last and sameGuild(last.g, guild.g)) then return nil end
	local r = last.request
	if not r then return { text = last.text, token = "warn", busy = false } end
	local name = ns.Compat.ShownName(r.name)
	if r.status == "asking" then return { text = L("DISC_PANEL_ASKING"):format(name), token = "text-2", busy = true } end
	if r.status == "noanswer" then return { text = L("APP_ASK_NONE"):format(name), token = "warn", busy = false } end
	if sameGuild(r.guildName, guild.g) then return nil end   -- found: Apply is on
	return { text = L("APP_ASK_OTHER"):format(name, guild.g), token = "warn", busy = false }
end

-- The message of the form (APP-05): the clean text, or nil and why.
function Model.Check(text)
	local Ap = A()
	local clean = Ap and Ap.CleanMessage(text)
	if not clean then return nil, L("APP_ERR_MESSAGE") end
	return clean
end

function Model.Count(text)
	local n = ns.Normalize.Utf8Len(text)   -- characters, like the limit (UI-06)
	return L("APP_FORM_COUNT"):format(n, A() and A().MSG_MAX or 300)
end

-- What goes with the message, read from the character (never typed: Q224).
function Model.Details()
	local me = A() and A().ReadPlayer() or {}
	local class = E() and E().ClassLabel(me.c) or nil
	local text = L("APP_FORM_DETAILS"):format(me.who or "?", class or "?", me.lv or 0)
	if type(me.il) == "number" then text = text .. " · " .. L("APP_FORM_ILVL"):format(me.il) end
	return text
end

-- The roles the character's class can play, for the chips of the form; a class with one role has it chosen (Q233).
function Model.RoleChoices()
	local out = {}
	local En = E()
	if not En then return out end
	local c = ns.Compat.Player.ClassID()
	local valid = En.ValidRoles(c)
	local list = En.RoleList(valid)
	for _, bit in ipairs(list) do out[#out + 1] = { bit = bit, text = En.RoleLabel(bit), on = #list == 1 } end
	return out
end

-- The languages of the form's menu: "Not said" first (Q233), then in the profile's order (E.LanguageOrder, #406).
function Model.LanguageChoices()
	local out = { { id = 0, text = L("APP_FORM_LANG_NONE") } }
	local En = E()
	if not En then return out end
	for _, i in ipairs(En.LanguageOrder()) do out[#out + 1] = { id = i, text = En.LanguageLabel(i) } end
	return out
end

-- A record as *My applications* shows it: the state now (expiry worked out), its word, a detail line, the look.
function Model.Status(rec, now)
	local Ap = A()
	now = now or serverNow()
	local st, why = Ap.Effective(rec, now)
	local look = Model.STATE_LOOK[st] or { icon = "info", token = "text-2" }
	local out = { st = st, why = why, icon = look.icon, token = look.token, open = Ap.IsOpen(st) }
	local key = "APP_ST_" .. tostring(st):upper()
	if st == "declined" and why == "closed" then key = "APP_ST_CLOSED" end
	if st == "expired" and why == "undelivered" then key = "APP_ST_UNDELIVERED" end
	if st == "refused" and (why == "closed" or why == "wait" or why == "never" or why == "dup") then
		key = "APP_ST_REFUSED_" .. why:upper()
	end
	out.text = L(key)
	-- #507: only what this client knows. A member said they hold it; nothing records whether an officer has read it.
	if st == "sent" and rec.q and rec.qs then out.text = L("APP_ST_HELD"):format(Model.Day(rec.qs)) end
	-- the detail: what the player can do next with that guild
	local objection, untilAt = Ap.Objection(rec, now)
	if out.open then
		local _, days, soon = Ap.Left(rec, now)
		out.left, out.soon = days, soon
		out.detail = L("APP_DETAIL_EXPIRES"):format(Model.Day((rec.at or now) + Ap.EXPIRY), days)
		if soon then
			-- a received one that expires means "never again" (APP-04); one still "sent" counts as not delivered
			out.warning = L(st == "received" and "APP_WARN_NEVER" or "APP_WARN_UNDELIVERED")
		end
	elseif st == "refused" and why == "wait" then
		out.detail = L("APP_DETAIL_WAIT"):format(Model.Day(rec.u))
	elseif objection == "wait" then
		out.detail = L("APP_DETAIL_WAIT"):format(Model.Day(untilAt))
	elseif objection == "never" or (st == "refused" and why == "never") then
		out.detail = L("APP_DETAIL_NEVER")
	elseif st == "accepted" then
		out.detail = L("APP_DETAIL_ACCEPTED")
	elseif st ~= "refused" then
		out.detail = L("APP_DETAIL_AGAIN")
	end
	return out
end

-- The rows of *My applications*, newest first.
function Model.Rows(now)
	local Ap = A()
	local out = {}
	if not Ap then return out end
	now = now or serverNow()
	local list = Ap:List()
	for i = #list, 1, -1 do
		local rec = list[i]
		local s = Model.Status(rec, now)
		out[#out + 1] = { id = rec.id, guild = rec.g, who = rec.who or "", at = rec.at, sentText = Model.Day(rec.at),
			st = s.st, status = s.text, detail = s.detail or "", token = s.token, icon = s.icon, open = s.open,
			canWithdraw = s.open, soon = s.soon == true, warning = s.warning, unseen = rec.unseen == true, message = rec.m, rank = s.open and 1 or 2 }
		local via = Ap.ResendVia and Ap:ResendVia(rec, now)
		out[#out].resendVia, out[#out].canResend = via, via ~= nil
		out[#out].expires = (rec.at or now) + Ap.EXPIRY
	end
	return out
end

function Model.Unseen()
	local Ap = A()
	if not (Ap and Ap.Enabled()) then return 0 end
	return #Ap:Unseen()
end

-- The tooltip of *Send again through this member*: who, and that it stays the same application with the same expiry.
function Model.ResendTip(row)
	return L("APP_SEND_AGAIN_TIP"):format(row and row.resendVia or "?", Model.Day(row and row.expires))
end

-- The withdrawal's confirmation: the guild and the day a new application opens (now + WAIT).
function Model.WithdrawText(rec, now)
	now = now or serverNow()
	return L("APP_WITHDRAW_TEXT"):format(rec and rec.g or "?", Model.Day(now + (A() and A().WAIT or 7 * 86400)))
end

if ns.addon then ns.addon.ApplyModel = Model end
