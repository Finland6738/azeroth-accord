-- Creatures a unit token can show, and the zone the player is in (the rare sightings, M15.2).
-- Imitates: UnitClassification, UnitIsDead and GetRealZoneText / GetSubZoneText, and UnitGUID / UnitName / UnitExists
-- for the units a test sets (they win over the player and group mocks for those tokens only).
-- Dump: UnitClassification, UnitIsDead, GetRealZoneText and GetSubZoneText are api.json globals; PLAYER_TARGET_CHANGED
-- and NAME_PLATE_UNIT_ADDED are events.
--
--   Mock.creatures.Set(unit, { id, name, class, dead, secretGUID, guid })   nil: the unit goes
--   Mock.creatures.Zone(name, subzone)
local Mock = ...
local W = Mock.world

W.creatures = W.creatures or {}
W.zone = W.zone or "Elwynn Forest"

Mock.creatures = {
	Set = function(unit, creature) W.creatures[unit] = creature end,
	Zone = function(name, subzone) W.zone, W.subzone = name, subzone end,
	GUID = function(id) return ("Creature-0-1465-0-2105-%d-000043F59F"):format(id) end,
}

local function creature(unit) return W.creatures[unit] end

local playerGUID, playerName, playerExists = UnitGUID, UnitName, UnitExists

function UnitGUID(unit)
	local c = creature(unit)
	if c then
		if c.secretGUID then return Mock.SECRET end
		return c.guid or Mock.creatures.GUID(c.id)
	end
	return playerGUID(unit)
end

function UnitName(unit)
	local c = creature(unit)
	if c then return c.name end
	return playerName(unit)
end

function UnitExists(unit)
	if creature(unit) then return true end
	return playerExists(unit)
end

function UnitClassification(unit)
	local c = creature(unit)
	if c then return c.class end
	if UnitExists(unit) then return "normal" end
end

function UnitIsDead(unit)
	local c = creature(unit)
	return c ~= nil and c.dead == true
end

function GetRealZoneText(mapID)
	if mapID ~= nil then return nil end
	return W.zone
end

function GetSubZoneText() return W.subzone or "" end
