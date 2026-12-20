-- Engine/Guild: which guild this is, as a state with proofs and not as one reading (M28.1, SPEC-29 §10.2). Lua 5.1. The
-- engine is off.
--
--   unknown     no guild known yet in this login                  confirmed   the guild is known and the client gives it
--   uncertain   a known guild is not given, or another one is     none        proven: no guild
--
-- A guild IS its number, the one the game's server gives its club: a guild that changes name has the same one, another guild with the
-- same name has not (M31.8). The name is only what the modules call it.
--
-- A missing reading is never an exit (#683). What ends a doubt:
--   the same guild again, or its name while the number is not given     confirmed, nothing happened
--   in a guild, and no name or no number                                no time ends it
--   not in a guild                            none, after EXIT seconds in a row in which every source agrees
--   another number, or the same with another name       that guild, or the new name, after CHANGE seconds with the same answer (EXIT while
--                                             the client gives two names at once) and the player's own character in the roster
-- The first answer of a login is believed at once; without a number, after EXIT seconds, as the guild that had this name here last.
-- A loading screen starts the seconds again.
--
-- What each state allows is in one place, Guild:May. While the guild is not certain nothing goes out, nothing is taken in and
-- nothing is deleted; what the player writes is kept under the known guild and goes out at the return (owner, 2026-12-12).
--
-- The host: read() -> { inGuild, name ("realm/name"), key (of the number), kept (the key known for this name, when there is no number), torn (two
-- names at once), me (the own character is in the roster: true, false, nil = no roster) }; clock() seconds; told(event, key, old):
-- "changed" when the guild is another or none, "renamed" when only its name is.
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
	return setmetatable({ host = host, state = "unknown", key = nil, name = nil, why = nil, since = nil, other = nil,
		stats = { doubts = 0, longest = 0, changes = 0, exits = 0, renamed = 0 } }, Guild)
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

local function settle(self, state, key, name)
	local old, was, called = self.key, self.state, self.name
	if was == "uncertain" and self.began then
		local lasted = self.host.clock() - self.began
		if key == old and lasted > self.stats.longest then self.stats.longest = lasted end
	end
	self.state, self.key, self.name, self.why, self.other, self.since, self.began = state, key, name, nil, nil, nil, nil
	local event = (key ~= old or was ~= state and state == "none") and "changed" or name ~= called and "renamed" or was ~= state and "state" or nil
	if event == "changed" then
		if state == "none" then self.stats.exits = self.stats.exits + 1 else self.stats.changes = self.stats.changes + 1 end
	elseif event == "renamed" then self.stats.renamed = self.stats.renamed + 1 end
	if event and self.host.told then self.host.told(event, key, old) end
end

local function plain(name) return name and name:match("/(.+)$") end   -- the realm is told at one moment and not at another

-- Reads the client once: on the guild's events, and every second or so while the state is not confirmed. Returns the state.
function Guild:Look()
	local r = self.host.read()
	if r.name and (r.name == self.name and not r.key or r.key == self.key and plain(r.name) == plain(self.name)) then
		if self.state ~= "confirmed" then settle(self, "confirmed", self.key, self.name) end
	elseif r.name and self.key == nil and (r.key or r.kept) then   -- the first one of this login
		if r.key and not r.torn or doubt(self, "number", r.name) >= Guild.EXIT then settle(self, "confirmed", r.key or r.kept, r.name) end
	elseif r.name and r.key then
		local lasted = doubt(self, r.key == self.key and "renamed" or "other", r.key .. r.name)
		if lasted >= (r.torn and Guild.EXIT or Guild.CHANGE) and r.me == true then settle(self, "confirmed", r.key, r.name) end
	elseif r.inGuild then
		local why = r.name and "number" or "name"
		if self.state ~= "none" then doubt(self, why, nil) else self.state, self.why, self.since = "unknown", why, self.host.clock() end
	elseif r.key ~= nil or r.me == true then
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
	return ("guild session: %s%s; doubts %d (longest that came back %.0f s), changes %d, exits %d, new names %d"):format(self.state,
		self.why and " (" .. self.why .. ")" or "", s.doubts, s.longest, s.changes, s.exits, s.renamed)
end
