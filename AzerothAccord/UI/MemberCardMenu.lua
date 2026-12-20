-- MemberCardMenu: the entry *Accord card* in the game's right-click menus of a guildmate (#512, review I-17; SPEC-05 §6).
-- Lua 5.1.
--
-- The model is UI/DiscoveryMenu.lua and UI/Blacklist.lua (Menu): Menu.ModifyMenu with the tags of the unit menus
-- (DiscoveryMenu.TAGS: the world and the target, the party and the raid, a name in the chat) and the two menus of the
-- communities window, where the game's own guild roster opens its menu [the last two tags are a guess: verify on
-- Forever]. The dump has no `Menu` table (SPEC-25 §8, R47): the hook is tried at the start and again at the ADDON_LOADED
-- of Blizzard_Menu; without `Menu.ModifyMenu` nothing is touched and nothing is shown, and the fallback is the roster.
--
-- The entry shows only for a player who is a MEMBER OF THIS GUILD (the roster has them; a stranger, an alt outside the
-- guild and the player themself get nothing) and it opens Accord's own member card (MemberCard:Open). It calls no
-- protected function and changes no game table: it only adds a button to the menu the game is building, inside
-- `pcall`; a menu context field the client hides (a secret value) counts as missing. No switch (ADR 0031). Nothing is sent.
local ADDON_NAME, ns = ...
ns = ns or {}
local M = {}
ns.MemberCardMenu, ns.modules = M, ns.modules or {}
ns.modules.MemberCardMenu = M

local type, ipairs, pcall = type, ipairs, pcall

-- The tags: the unit menus of the discovery, then those of the communities window (the game's guild roster) [verify].
M.EXTRA_TAGS = { "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_COMMUNITIES_MEMBER" }

local state = { hooked = 0, tried = 0, shown = 0, clicked = 0 }
M.state = state

local function compat() return ns.Compat end
local function L(key) return ns.L and ns.L[key] or key end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end

function M.Tags()
	local out = {}
	local DM = ns.DiscoveryMenu
	for _, tag in ipairs(DM and DM.TAGS or {}) do out[#out + 1] = tag end
	for _, tag in ipairs(M.EXTRA_TAGS) do out[#out + 1] = tag end
	return out
end

-- The GUID of the guildmate a menu is for, or nil. A unit is a player (Compat.Unit.Player); a name of the chat or of the
-- communities roster is looked up in the roster; the context's own GUID (a club member) is taken when it is a string.
function M.Who(ctx)
	if type(ctx) ~= "table" or compat().IsSecret(ctx) or not inGuild() then return nil end
	local R = ns.Roster
	if not R then return nil end
	local C = compat()
	local me = C.Player.GUID()
	local read = C.Readable
	local info = read(ctx.clubMemberInfo)
	local clubGUID = type(info) == "table" and read(info.guid) or nil
	local guid
	if type(clubGUID) == "string" and clubGUID ~= "" then
		guid = clubGUID
	else
		local DM = ns.DiscoveryMenu
		local spec = DM and DM.Spec(ctx)
		if not spec then
			local name = type(info) == "table" and read(info.name) or nil
			if type(name) == "string" and name ~= "" then spec = { name = name } end
		end
		if not spec then return nil end
		if spec.unit then
			local u = C.Unit.Player(spec.unit)
			guid = u and u.guid
		else
			local name = spec.name
			if spec.server and spec.server ~= "" and not name:find("-", 1, true) then name = name .. "-" .. spec.server end
			local e = R:ByName(name)
			guid = e and e.guid
		end
	end
	if type(guid) ~= "string" or guid == me then return nil end
	return R:ByGUID(guid) and guid or nil   -- a member of this guild only
end

-- true when the Blacklist's entry has just put its own divider in this menu (one divider for the two entries).
local function blacklistShown(ctx)
	local V = ns.BlacklistView
	local B = ns.Blacklist
	return V ~= nil and V.Menu ~= nil and B ~= nil and B.Enabled() and V.Menu.Who(ctx) ~= nil
end

-- The function Menu.ModifyMenu calls as a menu opens.
function M.OnMenu(owner, root, ctx)
	if type(root) ~= "table" or demo() then return end
	local guid = M.Who(ctx)
	if not guid then return end
	state.shown = state.shown + 1
	if not blacklistShown(ctx) and type(root.CreateDivider) == "function" then pcall(root.CreateDivider, root) end
	if type(root.CreateButton) == "function" then
		pcall(root.CreateButton, root, L("MCM_MENU"), function()
			state.clicked = state.clicked + 1
			if ns.MemberCard then pcall(ns.MemberCard.Open, ns.MemberCard, guid) end
		end)
	end
end

-- Hooks the menus once, when the game has Menu.ModifyMenu. Returns true when hooked (now or before).
function M.Hook()
	if state.hooked > 0 then return true end
	state.tried = state.tried + 1
	if not compat().Menu.Available() then return false end
	local n = 0
	for _, tag in ipairs(M.Tags()) do
		if compat().Menu.Modify(tag, M.OnMenu) then n = n + 1 end
	end
	state.hooked = n
	return n > 0
end

-- For /accord debug: "hooked 8 menus" or "not available".
function M.Status()
	if state.hooked > 0 then return ("hooked %d menus, shown %d, clicked %d"):format(state.hooked, state.shown, state.clicked) end
	return ("not available after %d tries (the roster still opens the card)"):format(state.tried)
end

if ns.addon then
	ns.addon.MemberCardMenu = M
	ns.EmbedEvents(M)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not M.Hook() then
				M:RegisterEvent("ADDON_LOADED", function(_, name)
					if name == (ns.DiscoveryMenu and ns.DiscoveryMenu.BLIZZARD_MENU or "Blizzard_Menu") and M.Hook() then
						M:UnregisterEvent("ADDON_LOADED")
					end
				end)
			end
			if ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Accord card menu", function() return { "Accord card menu: " .. M.Status() } end)
			end
		end)
	end
end
