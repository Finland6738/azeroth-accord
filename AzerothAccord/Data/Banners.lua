-- Banners: the pictures at the top of the guild page (M20.7; SPEC-25 §3.1, §9.2; SPEC-10 Q148). Lua 5.1, pure.
-- Ported from Azeroth Guild Finder (Data/Assets.lua BANNERS and Assets.Banner, its SPEC-08 §3), same owner, GPL-3.0
-- (ADR 0018). Guild Finder's list held client fileIDs to verify and stayed empty; its art lived only in the mockups'
-- generator (docs/specs/mockups/html/agf.js). Accord ships that art as its own textures, drawn by tools/make_banners.py
-- with Guild Finder's colours (owner, 2026-12-02: the pictures stay as they are).
-- A profile's `bg` is an index into this list (GuildProfile keeps any 1..255, so a later version may add pictures); nil or
-- an index this version does not know draws the default: no picture, the page's surface (Guild Finder's parchment in
-- Accord's colours).
--
--   Banners.COUNT                  the pictures of this version
--   Banners.List()                 { { index, key, texture } } in order, for the editor's gallery
--   Banners.Get(index)             the entry of `index`, or nil for the default (nil, unknown, out of range)
--   Banners.Index(index)           the index the page draws: `index` when known, else nil (the default)
local ADDON_NAME, ns = ...
ns = ns or {}
local Banners = {}
ns.Banners, ns.modules = Banners, ns.modules or {}
ns.modules.Banners = Banners

local type, floor = type, math.floor

-- agf.js THEMES, in its order; `texture` is the key of Assets.banners (UI/Assets.lua).
Banners.LIST = {
	{ index = 1, key = "emerald", texture = "banner_1" },
	{ index = 2, key = "ember", texture = "banner_2" },
	{ index = 3, key = "frost", texture = "banner_3" },
	{ index = 4, key = "dusk", texture = "banner_4" },
	{ index = 5, key = "gold", texture = "banner_5" },
	{ index = 6, key = "storm", texture = "banner_6" },
}
Banners.COUNT = #Banners.LIST

function Banners.List()
	local out = {}
	for i, e in ipairs(Banners.LIST) do out[i] = e end
	return out
end

function Banners.Get(index)
	if type(index) ~= "number" or index ~= floor(index) then return nil end
	return Banners.LIST[index]
end

function Banners.Index(index)
	local e = Banners.Get(index)
	return e and e.index or nil
end

if ns.addon then ns.addon.Banners = Banners end
