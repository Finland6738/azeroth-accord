-- FloatIconModel: the floating notification icon, without frames (issue #529; SPEC-25 §9.4 and §15.9). Lua 5.1.
-- Ported from Azeroth Guild Finder (UI/NotifyModel.lua), same owner, GPL-3.0 (ADR 0018), for two players:
--   * "officer"   the Guild Master and the officers, with the switch `applications` on: the guild emblem in miniature, the
--                 badge counts the applications waiting for an answer; left click opens or closes Accord, right click the
--                 quick list (the latest open applications with Invite and Decline, Open all applications, Open Accord);
--   * "guildless" a player without a guild, with the switch `discovery` on: the Guild Finder artwork, the badge counts the
--                 answers to the player's applications not seen yet; left click opens Guilds > Discover, right click a
--                 short list of the player's applications (Open my applications, Open Accord).
-- A member's client never has a mode. UI/FloatIcon.lua draws what this file says; the tests run it without a client.
--
--   Model.Mode()                    -> "officer" | "guildless" | nil
--   Model.Visible(mode, ctx)        -> shown, why  ctx = { enabled, onlyPending, count, combat }; why = "role" | "off" |
--                                      "combat" | "idle" | nil
--   Model.Count(mode)               -> the number on the badge     Model.Badge(count) -> "" | "7" | "99+"
--   Model.Click(mode, button)       -> "toggle" | "discover" | "list" | nil (what a click does)
--   Model.Quick(now)                -> { rows = { id, who, line, canInvite }, total, more } the officers' quick list
--   Model.Answers(now)              -> { rows = { id, guild, status, token, icon, unseen }, total, more } the guild-less list
--   Model.Tooltip(mode, count)      -> the lines of the icon's tooltip
--   Model.Emblem()                  -> emb, name, logo: what the officers' icon draws (the published profile's emblem, the
--                                      custom logo when it is shown; nil emb = the neutral shield with the initial)
--   Model.FromSaved(pos), Model.DEFAULT_POS   the position saved per character (char.ui.floatPos)
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.FloatIconModel, ns.modules = Model, ns.modules or {}
ns.modules.FloatIconModel = Model

local type, ipairs, tostring, floor, min, max = type, ipairs, tostring, math.floor, math.min, math.max
local sort = table.sort

Model.QUICK_MAX = 5
Model.SIZE = 44
Model.DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = 360, y = 120 }
Model.POS_PATH = "char.ui.floatPos"

local function L(key) return ns.L and ns.L[key] or key end
local function Desk() return ns.AppDesk end
local function Apply() return ns.ApplyModel end
local function serverNow() return ns.Compat.ServerTime() end

local function inGuild()
	return ns.Role ~= nil and ns.Role:InGuild() and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil
end

function Model.Mode()
	if inGuild() then
		if Desk() and Desk().CanSee() then return "officer" end
		return nil
	end
	if ns.Shell and ns.Shell.Guildless and ns.Shell.Guildless() then return "guildless" end
	return nil
end

function Model.Count(mode)
	if mode == "officer" then return Desk() and Desk().OpenCount() or 0 end
	if mode == "guildless" then return Apply() and Apply().Unseen() or 0 end
	return 0
end

function Model.Visible(mode, ctx)
	ctx = ctx or {}
	if mode ~= "officer" and mode ~= "guildless" then return false, "role" end
	if ctx.enabled == false then return false, "off" end
	if ctx.combat then return false, "combat" end
	-- "Only when something is pending" is the officers' switch: the guild-less icon is the way into Guild Finder
	if mode == "officer" and ctx.onlyPending ~= false and (tonumber(ctx.count) or 0) < 1 then return false, "idle" end
	return true
end

function Model.Badge(count)
	if type(count) ~= "number" or count ~= count or count < 1 then return "" end
	if count > 99 then return "99+" end
	return tostring(floor(count))
end

function Model.Click(mode, button)
	if mode ~= "officer" and mode ~= "guildless" then return nil end
	if button == "RightButton" then return "list" end
	if button == "LeftButton" or button == nil then return mode == "officer" and "toggle" or "discover" end
	return nil
end

-- The officers' quick list: the open applications, newest first.
function Model.Quick(now)
	local out = { rows = {}, total = 0, more = 0 }
	if not (Desk() and Desk().CanSee()) then return out end
	local open = Desk().Rows("open", nil, now or serverNow())
	sort(open, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.id < b.id end)
	out.total = #open
	for i = 1, min(#open, Model.QUICK_MAX) do
		local r = open[i]
		out.rows[i] = { id = r.id, who = r.who, canInvite = r.canInvite == true,
			line = L("FLOAT_LINE"):format(L("APPDESK_CLASS_LEVEL"):format(r.class or "?", r.level or 0), r.day or "") }
	end
	out.more = max(0, out.total - #out.rows)
	return out
end

-- The guild-less list: the player's applications, the answers not seen yet first, then newest first.
function Model.Answers(now)
	local out = { rows = {}, total = 0, more = 0 }
	local M = Apply()
	if not (M and ns.Applications and ns.Applications.Enabled()) then return out end
	local rows = M.Rows(now or serverNow())   -- newest first
	local list = {}
	for i, r in ipairs(rows) do list[#list + 1] = { r = r, i = i } end
	sort(list, function(a, b)
		if a.r.unseen ~= b.r.unseen then return a.r.unseen == true end
		return a.i < b.i
	end)
	out.total = #list
	for i = 1, min(#list, Model.QUICK_MAX) do
		local r = list[i].r
		out.rows[i] = { id = r.id, guild = r.guild, status = r.status, token = r.token, icon = r.icon, unseen = r.unseen == true }
	end
	out.more = max(0, out.total - #out.rows)
	return out
end

function Model.Tooltip(mode, count)
	count = tonumber(count) or 0
	if mode == "officer" then
		return { L("FLOAT_TIP_TITLE_OFFICER"),
			{ text = count > 0 and L("FLOAT_TIP_PENDING"):format(count) or L("FLOAT_TIP_NONE"), token = count > 0 and "warn" or "text-2" },
			{ text = L("FLOAT_TIP_LEFT_TOGGLE"), token = "text-2" },
			{ text = L("FLOAT_TIP_RIGHT_APPS"), token = "text-2" },
			{ text = L("FLOAT_TIP_MOVE"), token = "text-3" } }
	elseif mode == "guildless" then
		return { L("FLOAT_TIP_TITLE_GUILDLESS"),
			{ text = count > 0 and L("FLOAT_TIP_ANSWERS"):format(count) or L("FLOAT_TIP_NO_ANSWERS"), token = count > 0 and "warn" or "text-2" },
			{ text = L("FLOAT_TIP_LEFT_DISCOVER"), token = "text-2" },
			{ text = L("FLOAT_TIP_RIGHT_ANSWERS"), token = "text-2" },
			{ text = L("FLOAT_TIP_MOVE"), token = "text-3" } }
	end
	return nil
end

-- The officers' icon: the guild's published emblem (none published: the neutral shield with the initial) and its custom
-- logo, drawn instead when the viewer shows logos (Emblem:SetEmblem decides).
function Model.Emblem()
	local GP, GL = ns.GuildProfile, ns.GuildLogo
	local rec = GP and GP:Get()
	local emb = rec and rec.on == true and rec.emb or nil
	local name = ns.Compat and ns.Compat.Guild and ns.Compat.Guild.GuildName and ns.Compat.Guild.GuildName() or nil
	local logo = GL and GL:Get() or nil
	return emb, name, logo
end

function Model.FromSaved(pos)
	if not (ns.Config and ns.Config.IsPos and ns.Config.IsPos(pos)) then pos = Model.DEFAULT_POS end
	return pos.point, pos.relPoint or pos.point, pos.x, pos.y
end

if ns.addon then ns.addon.FloatIconModel = Model end
