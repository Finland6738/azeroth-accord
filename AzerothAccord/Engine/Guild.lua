-- Engine/Guild: which guild this is, as a state with proofs and not as one reading (M28.1, SPEC-29 §10.2). Lua 5.1. The
-- engine is off.
--
--   unknown     no guild known yet in this login                  confirmed   the guild is known and the client gives it
--   uncertain   a known guild is not given, or another one is     none        proven: no guild
--
-- A missing reading is never an exit (#683). What ends a doubt:
--   the same guild again                      confirmed, nothing happened
--   in a guild, and no name                   no time ends it
--   not in a guild                            none, after EXIT seconds in a row in which every source agrees
--   another guild's name                      that guild, after CHANGE seconds with the same answer and the player's own
--                                             character in the roster
--   the same name with another realm          the same guild when the guild's club is the same one; with no realm told a doubt
--                                             that no time ends; else as another guild
-- A loading screen starts the seconds again.
--
-- What each state allows is in one place, Guild:May. While the guild is not certain nothing goes out, nothing is taken in and
-- nothing is deleted; what the player writes is kept under the known guild and goes out at the return (owner, 2026-12-12).
--
-- The host: read() -> { inGuild, name, realm (as told, nil when not), key (of the two), club, me (the own character is in the
-- roster: true, false, nil = no roster) }; clock() seconds; told(event, key, old): "changed" when the guild is another or none.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Guild = {}
Guild.__index = Guild
ns.Engine.Guild, ns.modules = Guild, ns.modules or {}
ns.modules.EngineGuild = Guild

local setmetatable = setmetatable

Guild.EXIT = 60       -- seconds (PROPOSAL: the losses measured in M26.6 set it)
Guild.CHANGE = 5

function Guild.New(host)
	return setmetatable({ host = host, state = "unknown", key = nil, club = nil, why = nil, since = nil, other = nil,
		stats = { doubts = 0, longest = 0, changes = 0, exits = 0 } }, Guild)
end

local function doubt(self, why, other)
	local t = self.host.clock()
	if self.state == "confirmed" then   -- with no guild known yet there is nothing to doubt: it stays "unknown"
		self.stats.doubts = self.stats.doubts + 1
		self.state, self.began = "uncertain", t
	end
	if self.why ~= why or self.other ~= other then self.why, self.other, self.since = why, other, t end
	return t - self.since
end

local function settle(self, state, key, club)
	local old, was = self.key, self.state
	if was == "uncertain" and self.began then
		local lasted = self.host.clock() - self.began
		if key == old and lasted > self.stats.longest then self.stats.longest = lasted end
	end
	self.state, self.key, self.why, self.other, self.since, self.began = state, key, nil, nil, nil, nil
	self.club = key and (club or (key == old and self.club)) or nil
	if key ~= old or (was ~= state and state == "none") then
		if state == "none" then self.stats.exits = self.stats.exits + 1 else self.stats.changes = self.stats.changes + 1 end
		if self.host.told then self.host.told("changed", key, old) end
	elseif was ~= state and self.host.told then self.host.told("state", key, old) end
end

-- Reads the client once: on the guild's events, and every second or so while the state is not confirmed. Returns the state.
function Guild:Look()
	local r = self.host.read()
	if r.name and r.key then
		if r.key == self.key then
			if self.state ~= "confirmed" then settle(self, "confirmed", r.key, r.club) elseif r.club then self.club = r.club end
		elseif self.key == nil then settle(self, "confirmed", r.key, r.club)   -- the first one of this login
		else
			local sameName = r.name == self.key:match("^[^/]+/(.+)$")
			if sameName and r.club and self.club and r.club == self.club then
				if self.state ~= "confirmed" then settle(self, "confirmed", self.key, self.club) end
			elseif sameName and r.realm == nil then doubt(self, "realm", nil)
			elseif doubt(self, "other", r.key) >= Guild.CHANGE and r.me == true then settle(self, "confirmed", r.key, r.club) end
		end
	elseif r.inGuild then
		if self.state ~= "none" then doubt(self, "name", nil) else self.state, self.why, self.since = "unknown", "name", self.host.clock() end
	elseif r.club ~= nil or r.me == true then
		if self.state ~= "none" then doubt(self, "sources", nil) end           -- they do not agree
	elseif self.state ~= "none" and doubt(self, "exit", nil) >= Guild.EXIT then settle(self, "none", nil) end
	return self.state
end

-- A loading screen: what was counted so far does not count.
function Guild:Loading() if self.since then self.since = self.host.clock() end end

function Guild:State() return self.state end

-- The known guild: also while it is uncertain. Nil when unknown or none.
function Guild:Key() return self.key end

-- what: "send" and "take" (messages), "own" (the player writes), "officer" (acts as one), "delete" (sweeps, judges others,
-- drops secrets). True, or false and why.
function Guild:May(what)
	if self.state == "confirmed" then return true end
	if what == "own" and self.state == "uncertain" then return true end
	return false, self.state
end

function Guild:DebugLine()
	local s = self.stats
	return ("guild session: %s%s; doubts %d (longest that came back %.0f s), changes %d, exits %d"):format(self.state,
		self.why and " (" .. self.why .. ")" or "", s.doubts, s.longest, s.changes, s.exits)
end
