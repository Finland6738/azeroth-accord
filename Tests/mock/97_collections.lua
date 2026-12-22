-- Mock client, part 22: the journals of mounts, pets and toys (Accord, issue #526; SPEC-23 §2.13).
--
-- Imitates, read only (names in the API dump; only the mount calls have a signature there, the order of the values of the
-- pet, toy and companion calls is the retail one [verify]): C_MountJournal.GetMountIDs and GetMountInfoByID;
-- C_PetJournal.GetOwnedPetIDs and GetPetInfoByPetID; C_ToyBox.GetNumToys, GetToyFromIndex and GetToyInfo, PlayerHasToy and
-- C_ToyBoxInfo.IsUsingDefaultFilters; GetNumCompanions and GetCompanionInfo. A call that changes the journals (a filter, a
-- summon, a favourite) fails the test when called; the names called are in Mock.collections.forbidden.
-- Nothing is installed until a test calls Mock.collections.Set: a client without the journals is the default.
--
-- Mock.collections.Set{ mounts = { { id, name, icon, collected = true, hidden = false } },
--     pets = { { species, name, icon } },            one row per pet owned (two of a species: two rows)
--     toys = { { id, name, icon, owned = true } },   the toy box's list, in its order
--     toyFilter = true,                              a filter is on in the toy box
--     companions = { MOUNT = { { creature, name, spell, icon } }, CRITTER = { ... } } }
-- A kind that is not in the table has no calls at all; Mock.collections.def.mounts = {} is a journal that is not filled yet.
-- Mock.collections.calls[name] counts the calls.
local Mock, H = ...
local W = Mock.world

W.collections = W.collections or { calls = {}, forbidden = {} }
local co = W.collections
Mock.collections = co

local function bump(name) co.calls[name] = (co.calls[name] or 0) + 1 end

local function forbid(name)
	return function()
		co.forbidden[#co.forbidden + 1] = name
		error("Accord must never call " .. name)
	end
end

function co.Set(def)
	co.def = def
	if def.mounts then
		C_MountJournal = C_MountJournal or {}
		function C_MountJournal.GetMountIDs()
			bump("GetMountIDs")
			local ids = {}
			for _, m in ipairs(co.def.mounts or {}) do ids[#ids + 1] = m.id end
			return ids
		end
		function C_MountJournal.GetMountInfoByID(id)
			bump("GetMountInfoByID")
			for _, m in ipairs(co.def.mounts or {}) do
				if m.id == id then
					return m.name, 1000 + id, m.icon, false, true, 0, false, false, nil, m.hidden == true, m.collected ~= false, id
				end
			end
			return nil
		end
		for _, name in ipairs({ "SetCollectedFilterSetting", "SetAllSourceFilters", "SetAllTypeFilters", "SetDefaultFilters",
			"SetSearch", "SetIsFavorite", "SummonByID", "Pickup", "ClearFanfare" }) do
			C_MountJournal[name] = forbid("C_MountJournal." .. name)
		end
	end
	if def.pets then
		C_PetJournal = C_PetJournal or {}
		function C_PetJournal.GetOwnedPetIDs()
			bump("GetOwnedPetIDs")
			local ids = {}
			for i in ipairs(co.def.pets or {}) do ids[i] = ("BattlePet-0-%012X"):format(i) end
			return ids
		end
		function C_PetJournal.GetPetInfoByPetID(guid)
			bump("GetPetInfoByPetID")
			local i = tonumber(tostring(guid):match("%-(%x+)$") or "", 16)
			local p = i and (co.def.pets or {})[i]
			if not p then return nil end
			return p.species, nil, 1, 0, 0, 0, false, p.name, p.icon, 1, 100 + p.species
		end
		for _, name in ipairs({ "SetFilterChecked", "SetSearchFilter", "ClearSearchFilter", "SetDefaultFilters", "SetFavorite",
			"SummonPetByGUID", "SummonRandomPet", "ReleasePetByID", "CagePetByID", "SetCustomName" }) do
			C_PetJournal[name] = forbid("C_PetJournal." .. name)
		end
	end
	if def.toys then
		C_ToyBox = C_ToyBox or {}
		C_ToyBoxInfo = C_ToyBoxInfo or {}
		function C_ToyBox.GetNumToys()
			bump("GetNumToys")
			return #(co.def.toys or {})
		end
		function C_ToyBox.GetToyFromIndex(i)
			bump("GetToyFromIndex")
			local t = (co.def.toys or {})[i]
			return t and t.id or -1
		end
		function C_ToyBox.GetToyInfo(id)
			bump("GetToyInfo")
			for _, t in ipairs(co.def.toys or {}) do
				if t.id == id then return id, t.name, t.icon, false, false, 1 end
			end
			return nil
		end
		function PlayerHasToy(id)
			bump("PlayerHasToy")
			for _, t in ipairs(co.def.toys or {}) do
				if t.id == id then return t.owned ~= false end
			end
			return false
		end
		function C_ToyBoxInfo.IsUsingDefaultFilters() return co.def.toyFilter ~= true end
		for _, name in ipairs({ "SetCollectedShown", "SetUncollectedShown", "SetUnusableShown", "SetFilterString",
			"SetAllSourceTypeFilters", "SetAllExpansionTypeFilters", "SetIsFavorite", "PickupToyBoxItem" }) do
			C_ToyBox[name] = forbid("C_ToyBox." .. name)
		end
	end
	if def.companions then
		function GetNumCompanions(kind)
			bump("GetNumCompanions")
			return #((co.def.companions or {})[kind] or {})
		end
		function GetCompanionInfo(kind, i)
			bump("GetCompanionInfo")
			local c = ((co.def.companions or {})[kind] or {})[i]
			if not c then return nil end
			return c.creature, c.name, c.spell, c.icon, false
		end
	end
end
