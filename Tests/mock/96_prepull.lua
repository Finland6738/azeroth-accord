-- Mock client, part 6g: the player's own durability and buffs (Accord, #516; SPEC-13 §12).
--
-- Imitates what the pre-pull check reads: GetInventoryItemDurability(slot) (a global of the Forever dump without a
-- signature: current, maximum, as the game's character window does), C_UnitAuras.GetAuraDataByIndex(unit, index, filter)
-- and C_Secrets.ShouldAurasBeSecret(), the last two with the dump's names. Only the unit "player" has auras: a call for
-- another unit is counted in Mock.prepull.others, so a test can say that Accord never asked.
--
-- Missing by default (the other tests see a client without it). Configure (kept across Mock.Reload):
--   Mock.prepull.Set{ durability = { [5] = { 30, 100 } }, auras = { { spellId = 17626, expirationTime = 1500 } },
--                     secretAuras = false }   expirationTime is in GetTime's clock; 0 or nil: no end
--   Mock.prepull.Off()
--   Mock.prepull.refuse = true               C_UnitAuras.GetAuraDataByIndex raises a "restricted" error
--   Mock.prepull.hideSpellId = true          the spellId of every aura is a secret value
--   Mock.prepull.others                      calls for a unit that is not "player"
local Mock, H = ...
local W = Mock.world

W.prepull = W.prepull or { on = false }
local pre = W.prepull
Mock.prepull = pre
pre.others = pre.others or 0

local function copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = copy(v) end
	return out
end

local function install()
	GetInventoryItemDurability = function(slot)
		local d = (pre.durability or {})[slot]
		if not d then return nil end
		return d[1], d[2]
	end
	C_Secrets = C_Secrets or {}
	C_Secrets.ShouldAurasBeSecret = function() return pre.secretAuras == true end
	C_UnitAuras = C_UnitAuras or {}
	C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
		if unit ~= "player" then pre.others = pre.others + 1 return nil end
		if pre.refuse then error("action restricted: secret values") end
		local a = (pre.auras or {})[index]
		if not a then return nil end
		local out = copy(a)
		if pre.hideSpellId then out.spellId = Mock.SECRET end
		return out
	end
end

function pre.Set(config)
	config = config or {}
	pre.on = true
	pre.durability = copy(config.durability or {})
	pre.auras = copy(config.auras or {})
	pre.secretAuras = config.secretAuras == true
	pre.refuse, pre.hideSpellId = nil, nil
	install()
end

function pre.Off()
	pre.on, pre.durability, pre.auras = false, nil, nil
	GetInventoryItemDurability = nil
	if C_Secrets then C_Secrets.ShouldAurasBeSecret = nil end
	if C_UnitAuras then C_UnitAuras.GetAuraDataByIndex = nil end
end

if pre.on then install() end
