-- DiscoveryMenu: the entry *Discover guild* in the game's right-click menus of a player (M20.4; SPEC-25 §8; SPEC-10 R47,
-- Q143, Q152, Q165). Lua 5.1.
--
-- The hook is Menu.ModifyMenu with the tags of the unit menus (DiscoveryMenu.TAGS): the world and the target, the party
-- and the raid, a name in the chat (the "friend" menu). The dump has no `Menu` table: an addon of Blizzard
-- (Blizzard_Menu) loads it, so the hook is tried at the start and again at its ADDON_LOADED [verify on Forever]. The entry
-- only calls Accord (Discovery:Ask): no protected button, no change to the game's own menus (no UIDropDownMenu_AddButton,
-- no replacement of UnitPopup_*), so nothing taints them.
-- When it shows (DiscoveryMenu.Shows): the switch `discovery` on, not in demo mode, this character WITHOUT a guild (Q143),
-- the player clicked another player (a unit that is a player, or a name from the chat), and with a unit that player is
-- of the same faction (Q152; from the chat the faction is not known, and a whisper to the other faction does not arrive).
-- The fallbacks are always there: `/accord guild <name>`, `/accord guild` with a player targeted (Net/Discovery.lua), and
-- in M20.5 the button of the Discover tab.
local ADDON_NAME, ns = ...
ns = ns or {}
local M = {}
ns.DiscoveryMenu, ns.modules = M, ns.modules or {}
ns.modules.DiscoveryMenu = M

local type, ipairs, pcall = type, ipairs, pcall

M.TAGS = { "MENU_UNIT_PLAYER", "MENU_UNIT_TARGET", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_FRIEND",
	"MENU_UNIT_ENEMY_PLAYER" }
M.BLIZZARD_MENU = "Blizzard_Menu"

local state = { hooked = 0, tried = 0, shown = 0, clicked = 0 }
M.state = state

local function compat() return ns.Compat end
local function L(key) return ns.L and ns.L[key] or key end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end

-- The target of a menu from its context: { unit } for a unit that is a player, else { name, server } (a chat name);
-- nil when there is none. A secret field counts as missing: it is never compared (API-02).
function M.Spec(ctx)
	if type(ctx) ~= "table" or compat().IsSecret(ctx) then return nil end
	local R = compat().Readable
	local unit, chatTarget, ctxName, server = R(ctx.unit), R(ctx.chatTarget), R(ctx.name), R(ctx.server)
	if type(unit) == "string" and unit ~= "" then   -- a unit menu: only a unit that is another player
		return compat().Unit.Player(unit) and { unit = unit } or nil
	end
	local name = type(chatTarget) == "string" and chatTarget ~= "" and chatTarget or ctxName
	if type(name) ~= "string" or name == "" then return nil end
	return { name = name, server = type(server) == "string" and server or nil }
end

-- Whether the entry shows for this menu context.
function M.Shows(ctx)
	local D = ns.Discovery
	if not (D and D.Enabled()) or demo() or inGuild() then return false end
	local spec = M.Spec(ctx)
	if not spec then return false end
	local target = D.Target(spec)
	if not target then return false end
	local mine = compat().Player.Faction()
	if target.faction and mine and target.faction ~= mine then return false end
	return true, spec
end

-- The function Menu.ModifyMenu calls as a menu opens.
function M.OnMenu(owner, root, ctx)
	local ok, spec = M.Shows(ctx)
	if not ok or type(root) ~= "table" then return end
	state.shown = state.shown + 1
	if type(root.CreateDivider) == "function" then pcall(root.CreateDivider, root) end
	if type(root.CreateButton) == "function" then
		pcall(root.CreateButton, root, L("DISC_MENU"), function()
			state.clicked = state.clicked + 1
			if ns.Discovery then ns.Discovery:Ask(spec) end
		end)
	end
end

-- Hooks the menus once, when the game has Menu.ModifyMenu. Returns true when hooked (now or before).
function M.Hook()
	if state.hooked > 0 then return true end
	state.tried = state.tried + 1
	if not compat().Menu.Available() then return false end
	local n = 0
	for _, tag in ipairs(M.TAGS) do
		if compat().Menu.Modify(tag, M.OnMenu) then n = n + 1 end
	end
	state.hooked = n
	return n > 0
end

-- For /accord debug: "hooked 6 menus" or "not available (fallback: /accord guild)".
function M.Status()
	if state.hooked > 0 then return ("hooked %d menus, shown %d, clicked %d"):format(state.hooked, state.shown, state.clicked) end
	return ("not available after %d tries (fallback: /accord guild)"):format(state.tried)
end

if ns.addon then
	ns.addon.DiscoveryMenu = M
	ns.EmbedEvents(M)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not (ns.Discovery and ns.Discovery.Enabled()) then return end
			if not M.Hook() then
				M:RegisterEvent("ADDON_LOADED", function(_, name)
					if name == M.BLIZZARD_MENU and M.Hook() then M:UnregisterEvent("ADDON_LOADED") end
				end)
			end
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("discovery.menu", function() return ns.DiscoveryMenu and ns.DiscoveryMenu.Status() end)
