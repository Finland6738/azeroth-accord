-- Adapted from Azeroth Guild Finder (Tests/lib/harness.lua), same owner, GPL-3.0 (ADR 0018).
-- The Lua side of the offline test harness. Tests/run_tests.py loads this chunk with a config table and calls H.run().
--
-- Two Lua "worlds" live in one Lua 5.1 state (lupa.lua51):
--   * the harness (this file, the assertion library, the test files' own helpers) runs in the real globals;
--   * the "game" (mock client, Ace3, the addon) runs in the table E, its global environment, via setfenv.
-- Booting empties E in place and fills it again, so a test that holds `_G` or `Mock` keeps a valid reference, while a
-- value copied out of the game before a reload goes stale, as it would after a real /reload.
--
-- The network simulator (Tests/sim/sim.lua) needs several clients at once: H.newWorld() builds another instance of this
-- harness (own game environment E, own Mock, own SavedVariables) in the same Lua state; the simulator registers each
-- one in H.worlds so a Lua error in any of them fails the test that was running.
--
-- Boot order, as the client does it: the mock client, the addon files in TOC order (each called with the addon name
-- and its private namespace table), the SavedVariables, ADDON_LOADED, PLAYER_LOGIN, PLAYER_ENTERING_WORLD.
local cfg = ...

local H = {
	addonName = cfg.addonName,
	tocFields = cfg.tocFields,
	validEvents = cfg.events,
	zcompress = cfg.zcompress,
	zdecompress = cfg.zdecompress,
	bitop = cfg.bitop,   -- (op 1 and / 2 or / 3 xor, a, b) -> unsigned 32-bit result; nil in a sub-harness
	fineclock = cfg.fineclock,   -- () -> seconds, in steps far under a microsecond; nil in a sub-harness
	traceback = debug.traceback,
	os = os,
	randomseed = math.randomseed or rawget(_G, "__plainRandomseed"),   -- our old mock takes the first away
	loadstring = loadstring,
	optionalNames = {},   -- members that our code asks for first and does without (Tests/lib/optional_names.lua)
	old = false,          -- this test runs on our old mock of the general part (Tests/old_client.json), until M43.4
}

local E, Mock = {}, {}
H.E, H.Mock = E, Mock

local T = assert(loadstring(cfg.readfile(cfg.assertPath), "@Tests/lib/assert.lua"))()
-- the strict CSV reader of the export tests (Tests/lib/csv.lua), for the test files as `CSV`
T.CSV = assert(loadstring(cfg.readfile((cfg.assertPath:gsub("assert%.lua$", "csv.lua"))), "@Tests/lib/csv.lua"))()

for name in assert(loadstring(cfg.readfile((cfg.assertPath:gsub("assert%.lua$", "optional_names.lua"))), "@Tests/lib/optional_names.lua"))():gmatch("%S+") do
	H.optionalNames[#H.optionalNames + 1] = name
end

local STD_GLOBALS = {
	"assert", "error", "ipairs", "pairs", "next", "pcall", "xpcall", "select", "tonumber", "tostring", "type", "unpack",
	"rawget", "rawset", "rawequal", "setmetatable", "getmetatable", "getfenv", "setfenv", "collectgarbage", "newproxy",
}

local function copyTable(t)
	local c = {}
	for k, v in pairs(t) do c[k] = v end
	return c
end

-- A boot loads about 400 files, and to compile them took more than half of the time of a test: the compiled text is kept for the
-- process, and every client loads its own functions from it, as it would from the source.
cfg.compiled = cfg.compiled or {}
local function loadChunk(path, display, env)
	local source = cfg.compiled[path]
	if not source then
		source = cfg.readfile(path)
		if source:sub(1, 3) == "\239\187\191" then source = source:sub(4) end
		local chunk, err = loadstring(source, "@" .. display)
		if not chunk then error(err, 0) end
		source = string.dump(chunk)
		cfg.compiled[path] = source
	end
	local chunk = loadstring(source, "@" .. display)
	setfenv(chunk, env or E)
	return chunk
end

-- The mock client of azeroth-kit (M43.3, ADR 0067): one builder for every client of the process, so that its files are compiled once.
-- It fills `Mock` and the globals of the game anew. It makes its own string library the methods of every text; our old mock, and the
-- files of the tests before the first client, want the plain one.
local textMethods = getmetatable("")
if not cfg.kitClient then
	local lua = copyTable(_G)
	lua.string, lua._G = copyTable(string), _G
	cfg.kitClient = assert(loadstring(cfg.readkit("client.lua"), "@Mock/client.lua"))({
		lua = lua, read = cfg.readfile, readMock = cfg.readkit, prefix = "", zip = cfg.zcompress, unzip = cfg.zdecompress,
	})
end

-- SavedVariables as the client writes them: a table literal per variable. Functions cannot be saved (the client drops
-- them silently; the harness fails, because it is always a bug in the addon).
local function serialize(value, path, seen)
	local t = type(value)
	if t == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			error("SavedVariables: " .. path .. " is not a finite number", 0)
		end
		return string.format("%.17g", value)
	elseif t == "string" then
		return string.format("%q", value)
	elseif t == "boolean" then
		return tostring(value)
	elseif t == "table" then
		seen = seen or {}
		if seen[value] then error("SavedVariables: " .. path .. " is a circular table", 0) end
		seen[value] = true
		local keys = {}
		for k in pairs(value) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b)
			local ta, tb = type(a), type(b)
			if ta ~= tb then return ta < tb end
			if ta == "number" or ta == "string" then return a < b end
			return tostring(a) < tostring(b)
		end)
		local parts = {}
		for _, k in ipairs(keys) do
			local kt = type(k)
			if kt ~= "string" and kt ~= "number" and kt ~= "boolean" then
				error("SavedVariables: " .. path .. " has a key of type " .. kt, 0)
			end
			parts[#parts + 1] = "[" .. serialize(k, path .. ".<key>", seen) .. "]=" .. serialize(value[k], path .. "." .. tostring(k), seen)
		end
		seen[value] = nil
		return "{" .. table.concat(parts, ",") .. "}"
	end
	error("SavedVariables: " .. path .. " is a " .. t .. ", which cannot be saved", 0)
end
H.serialize = serialize

local function deserialize(text)
	local chunk = assert(loadstring("return " .. text, "=SavedVariables"))
	setfenv(chunk, {})
	return chunk()
end

-- Builds a fresh client and loads the addon.
--   opts.carry     keep Mock.world (clock, player, guild, chat, errors): true on /reload
--   opts.setups    functions called with Mock after the mock client is built, before the addon loads
--   opts.saved     { VariableName = "table literal" } restored before ADDON_LOADED
--   opts.isReload  second argument of PLAYER_ENTERING_WORLD
function H.boot(opts)
	opts = opts or {}
	local world = opts.carry and Mock.world or {}
	if opts.carry and Mock.KeepClock then Mock.KeepClock() end

	if H.old then
		textMethods.__index = string
		setmetatable(E, nil)
		for k in pairs(E) do rawset(E, k, nil) end
		for k in pairs(Mock) do Mock[k] = nil end
		E._G = E
		for _, name in ipairs(STD_GLOBALS) do E[name] = _G[name] end
		E.string, E.table, E.math, E.coroutine = copyTable(string), copyTable(table), copyTable(math), copyTable(coroutine)
		E.loadstring = function(source, name)
			local chunk, err = loadstring(source, name)
			if chunk then setfenv(chunk, E) end
			return chunk, err
		end
	else
		cfg.kitClient(Mock, E)
	end
	Mock.world = world

	for _, file in ipairs(H.old and cfg.oldMockFiles or cfg.mockFiles) do
		loadChunk(file.path, file.name)(Mock, H)
	end
	Mock.Reload = H.reload
	Mock.Relog = function(away, change) return H.relog(away, change) end
	Mock.player.loggedIn = false

	for _, setup in ipairs(opts.setups or {}) do setup(Mock) end

	if Mock.Built then Mock.Built() end

	local ns = {}
	Mock.loadedFiles = {}
	local sourcePaths = {}
	-- The text of a file of the addon as it was loaded ("AzerothAccord/UI/Main.lua"), for the source audits (font
	-- sizes, colour literals); nil for a name that was not loaded.
	function Mock.ReadSource(name)
		local path = sourcePaths[name]
		if not path then return nil end
		local source = cfg.readfile(path)
		if source:sub(1, 3) == "98791" then source = source:sub(4) end
		return source
	end
	-- The text of a file of the repository's docs/ ("specs/ui-icons.md"), for the checks of a rule a document holds.
	function Mock.ReadDoc(name)
		return cfg.readfile((cfg.harnessPath:gsub("Tests[/\\]lib[/\\]harness%.lua$", "docs/" .. name)))
	end
	-- The bytes of a file of the addon that the TOC does not load ("Media/Fonts/NotoSans-Regular.ttf"), for Tests/test_fonts.lua.
	function Mock.ReadAddonFile(name)
		return cfg.readfile((cfg.harnessPath:gsub("Tests[/\\]lib[/\\]harness%.lua$", "AzerothAccord/" .. name)))
	end
	-- The text of any file of the repository by its path from the root ("tools/bench/AccordBench/Sha.lua"): the developer
	-- tools are tested without being part of the addon.
	function Mock.ReadRepoFile(name)
		return cfg.readfile((cfg.harnessPath:gsub("Tests[/\\]lib[/\\]harness%.lua$", name)))
	end
	-- The text of a file in Tests/fixtures/ ("TalentTrees-sample.lua"): test files have no `io`. A missing file fails.
	function Mock.ReadFixture(name)
		return cfg.readfile((cfg.harnessPath:gsub("lib([/\\])harness%.lua$", "fixtures%1" .. name)))
	end
	Mock.histories = cfg.histories   -- AZACCORD_HISTORIES: how many random histories Tests/test_engine_validity.lua runs
	-- For the tests of the new sync engine that make thousands of lists: Python's SHA-256 in place of the addon's (the same
	-- digests, Tests/test_engine_validity.lua checks it), and signatures that are a hash of the key and the text. The real
	-- signatures have their own test (Tests/test_ed25519.lua).
	function Mock.FastCrypto()
		ns.Hash.SHA256 = function(text, yield) if yield then yield() end return cfg.sha256(text) end
		ns.Ed25519.PublicKey = function(seed) return cfg.sha256("public" .. seed) end
		ns.Ed25519.Sign = function(text, seed) local h = cfg.sha256(cfg.sha256("public" .. seed) .. text) return h .. h end
		ns.Ed25519.Verify = function(sig, text, pk) local h = cfg.sha256(pk .. text) if sig == h .. h then return true end return false, "signature does not match" end
		ns.Ed25519.CheckKey = function(pk) return #pk == 32 end
	end
	for _, entry in ipairs(cfg.plan) do
		Mock.loadedFiles[#Mock.loadedFiles + 1] = entry.name
		if entry.path then sourcePaths[entry.name] = entry.path end
		if entry.code then
			local chunk, err = loadstring(entry.code, "@" .. entry.name)
			if not chunk then error(err, 0) end
			setfenv(chunk, E)
			chunk(cfg.addonName, ns)
		else
			loadChunk(entry.path, entry.name)(cfg.addonName, ns)
		end
	end

	local addonObject = E.AzerothAccord
	-- The gaps that keep the roster, the Action Center and the login summary from reading again a moment after their
	-- last read (2026-12-06) are off: the tests change something and look at once. Tests/test_read_gaps.lua sets them.
	if addonObject and addonObject.Roster then
		addonObject.Roster.READ_MIN, addonObject.Roster.WATCHED_MIN, addonObject.Roster.CLUB_EVERY = 0, 0, 0
		addonObject.Roster.SHARED_KEEP = false
		addonObject.Roster.PACED_READS = false   -- #685: a reader rebuilds at once; Tests/test_roster_paced.lua sets it
		if addonObject.Compat and addonObject.Compat.Guild then addonObject.Compat.Guild.KEEP = 0 end
	end
	-- A lost guild key counts at once (#683): the tests leave the guild and look. Tests/test_guild_loss.lua sets the waits
	-- of the game back.
	if addonObject and addonObject.Role then addonObject.Role.LOSS_READS = {} end
	-- Executor:Flush(), for the tests only: frames without time, on a clock that goes on only a little, until no job is left.
	if addonObject and addonObject.Executor then
		function addonObject.Executor:Flush()
			local real = E.debugprofilestop
			local ms = real()
			E.debugprofilestop = function() ms = ms + 1e-4 return ms end
			for _ = 1, 100000 do
				if self:Count() == 0 then break end
				Mock.RunOnUpdate(0.01)
			end
			E.debugprofilestop = real
		end
	end
	if addonObject and addonObject.Actions then addonObject.Actions.MIN_GAP = 0 end
	if addonObject and addonObject.Digest then addonObject.Digest.REFRESH_MIN = 0 end
	-- no sample of the diagnostics every five minutes: the tests count timers and saved tables (Tests/test_diag_log.lua)
	if addonObject and addonObject.DiagLog then addonObject.DiagLog.AUTO = false end
	-- the signal to M25's clients and the copy at the first start, which would change what the tests count; the simulator switches
	-- it on (Sim.new option `upgrade`)
	if addonObject and addonObject.Upgrade then addonObject.Upgrade.AUTO = H.autoUpgrade == true end
	-- Likewise Data/Accounts.lua publishes the character's own record by itself after login (Sim.new option `accounts`).
	if addonObject and addonObject.Accounts then addonObject.Accounts.AUTO = H.autoAccounts == true end
	if addonObject and addonObject.Contacts then addonObject.Contacts.AUTO = H.autoContacts == true end
	if addonObject and addonObject.CoPlay then addonObject.CoPlay.AUTO = H.autoCoPlay == true end
	if addonObject and addonObject.Availability then addonObject.Availability.AUTO = H.autoAvailability == true end
	if addonObject and addonObject.Rallies then addonObject.Rallies.AUTO = H.autoRallies == true end
	if addonObject and addonObject.Notary then addonObject.Notary.AUTO = H.autoNotary == true end
	if addonObject and addonObject.Likes then addonObject.Likes.AUTO = H.autoLikes == true end
	if addonObject and addonObject.Polls then addonObject.Polls.AUTO = H.autoLikes == true end   -- the votes of the polls too
	if addonObject and addonObject.Kudos then addonObject.Kudos.AUTO = H.autoLikes == true end   -- and the notes of the likes
	if addonObject and addonObject.Social then addonObject.Social.AUTO = H.autoSocial == true end
	if addonObject and addonObject.Partners then addonObject.Partners.AUTO = H.autoSocial == true end   -- Played with (M19.9) reads like the index
	if addonObject and addonObject.Timeline then addonObject.Timeline.AUTO = H.autoTimeline == true end
	if addonObject and addonObject.Security then   -- on since M21.6: the tests that need the observation start it by hand
		addonObject.Security.AUTO = H.autoSecurity == true
		if not H.autoSecurity and addonObject.Security.Stop then addonObject.Security:Stop() end
	end
	if addonObject and addonObject.Absence then addonObject.Absence.AUTO = H.autoAbsence == true end
	if addonObject and addonObject.FirstRun then addonObject.FirstRun.AUTO = Mock.world.firstRun == true end   -- a setup writes it

	-- The feature switches (Core/Features.lua) a test turns on: a setup writes Mock.features = { raid = true }, and it holds
	-- from before ADDON_LOADED, through /reload too (Mock.world keeps it).
	if Mock.features then Mock.world.features = Mock.features end
	if addonObject and addonObject.Features then
		for name, on in pairs(Mock.world.features or {}) do addonObject.Features[name] = on end
	end

	-- Where the pages of a section are (issue #755): a setup writes Mock.pageMenu = "top" for the tabs, and it holds through
	-- /reload too; AZACCORD_PAGES=top makes the tabs the default of the whole run, so that every test can run with both values.
	if Mock.pageMenu then Mock.world.pageMenu = Mock.pageMenu end
	local pageMenu = Mock.world.pageMenu or cfg.pages
	if pageMenu and addonObject and addonObject.Config then addonObject.Config.defaults.account.settings.pageMenu = pageMenu end

	for name, text in pairs(opts.saved or {}) do E[name] = deserialize(text) end
	-- The modules on the new sync engine, the only one since M31.5 (M30.1): a client of the simulator has the whole engine, with a key
	-- of its own and every shelf, and speaks with the others; a single client has one that a test feeds by hand (Tests/lib/engine_store.lua).
	-- Mock.plain (a setup writes it): none, and the real hashes and signatures, for the tests of those (the engine's tests put fast ones
	-- in their place).
	if Mock.plain then Mock.world.plain = true end   -- through a /reload and the next login too
	local engine = not Mock.world.plain and ns.Engine and ns.Engine.Facade ~= nil   -- the lean clients of the simulator have no engine
	if engine then   -- which version of its record a stamp is: Tests/lib/assert.lua
		local Facade, stamps = ns.Engine.Facade, rawget(_G, "__stamps")
		Mock.world.versions = Mock.world.versions or {}   -- through a /reload too
		local Put, count = Facade.Put, Mock.world.versions
		function Mock.Version(key, rec, n)
			count[key] = n
			if type(rec) == "table" and rec.rev and rec.rev > 1 then stamps[rec.rev] = stamps[rec.rev] or {} stamps[rec.rev][n] = true end
		end
		function Facade:Put(set, id, fields)
			local key = set .. "|" .. tostring(id)
			local before = self:Get(set, id) and (count[key] or 1) or 0
			local rec, why = Put(self, set, id, fields)
			if rec then Mock.Version(key, rec, before + 1) end
			return rec, why
		end
	end
	-- The number that the next version of a record has for a test: one more than the one held, and on the new engine, where `rev` is a
	-- stamp, one more than the versions that the test has seen.
	function Mock.NextRev(set, id)
		local held = addonObject.Store:Get(set, id)
		return (held and (engine and (Mock.world.versions[set .. "|" .. id] or 1) or held.rev) or 0) + 1
	end
	Mock.engine = engine == true   -- a test asks it where today's protocol has a rule that the new one does not need
	if engine and H.simulated then
		Mock.FastCrypto()
		if not E.AzerothAccordVaultDB then
			local seed = cfg.sha256("seed " .. tostring(Mock.player.guid))
			local text = ns.Engine.Bytes.ToText
			E.AzerothAccordVaultDB = { format = 1, run = "on", key = { seed = text(seed), pk = text(ns.Ed25519.PublicKey(seed)), made = "outside" } }
		end
		if not H.syncLevels then    -- as if every page had been opened
			for name, set in pairs(ns.Engine.Sets.LIST) do if set.shelf == "page" then ns.Engine.Live.state.open[name] = { at = -1e9 } end end
		end
		local Send = ns.Engine.Wire.Send   -- Tests/sim/sim.lua looks at every message
		function ns.Engine.Wire:Send(kind, bytes, dist, target, ...)
			local ok, why = Send(self, kind, bytes, dist, target, ...)
			if ok and Mock.world.onWire then Mock.world.onWire(kind, bytes, dist, target) end
			return ok, why
		end
	elseif engine then
		loadChunk((cfg.harnessPath:gsub("harness%.lua$", "engine_store.lua")), "Tests/lib/engine_store.lua")(Mock, E, ns)
	end

	-- The pages Raid and Season are hidden from the interface for the moment (View.HIDDEN in UI/Raid.lua, UI/Season.lua);
	-- the tests of what they show see them, test_features checks the hiding and the values the addon ships.
	T.shipped = { raid = ns.RaidView and ns.RaidView.HIDDEN, season = ns.SeasonView and ns.SeasonView.HIDDEN }
	if ns.RaidView then ns.RaidView.HIDDEN = false end
	if ns.SeasonView then ns.SeasonView.HIDDEN = false end
	-- The shipped talent table (Data/TalentTrees.lua, #994) defines the trees of every class; the tests of the trees build
	-- invented ones in the mock client, so they see it only when a setup writes Mock.talentTable = true.
	if Mock.talentTable then Mock.world.talentTable = true end
	if not Mock.world.talentTable then ns.TalentTrees = nil end
	-- The engine is on for everybody since M31.4. A test starts the real one by writing run = "on" in the vault file, as the
	-- simulator does for its clients; the others feed it by hand, or have none (Mock.plain).
	if ns.Engine and ns.Engine.Live then
		local vault = rawget(E, "AzerothAccordVaultDB")
		ns.Engine.Live.AUTO = type(vault) == "table" and vault.run == "on"
	end
	Mock.Fire("ADDON_LOADED", cfg.addonName)
	Mock.player.loggedIn = true
	Mock.Fire("PLAYER_LOGIN")
	Mock.Fire("PLAYER_ENTERING_WORLD", not opts.isReload, opts.isReload == true)
end

-- /reload: PLAYER_LOGOUT, SavedVariables written out and read back, the Lua state rebuilt, the world (time, player,
-- guild, chat) untouched. Mock.savedText keeps the text that was "written to disk".
function H.reload()
	Mock.Fire("PLAYER_LOGOUT")
	local saved = {}
	for _, name in ipairs(cfg.savedVars) do
		local value = E[name]
		if value ~= nil then saved[name] = serialize(value, name) end
	end
	H.boot({ carry = true, saved = saved, isReload = true })
	Mock.savedText = saved
end

-- Logout without the login that follows (the network simulator, Tests/sim/sim.lua): PLAYER_LOGOUT, then the
-- SavedVariables as the client would write them. H.boot({ carry = true, saved = <that table> }) logs in again later.
function H.logout()
	Mock.Fire("PLAYER_LOGOUT")
	local saved = {}
	for _, name in ipairs(cfg.savedVars) do
		local value = E[name]
		if value ~= nil then saved[name] = serialize(value, name) end
	end
	return saved
end

-- Logout, `away` seconds out of the game, and a new login (not a /reload): the digest of the login (M9.5). `change` runs
-- while out of the game, on the world only (the guild's members, the clock).
function H.relog(away, change)
	local saved = H.logout()
	Mock.SetServerTime(E.GetServerTime() + (away or 0))
	if change then change() end
	H.boot({ carry = true, saved = saved })
end

-- Another independent client: a second copy of this harness without test files. Returns its H (H.boot, H.E, H.Mock).
H.worlds = {}
-- opts.only = function(fileName) -> true for the addon files to load (the network simulator's lean clients load the
-- libraries, Core and the network layer only); nil loads them all.
function H.newWorld(opts)
	local chunk, err = loadstring(cfg.readfile(cfg.harnessPath), "@Tests/lib/harness.lua")
	if not chunk then error(err, 0) end
	local sub = copyTable(cfg)
	sub.testFiles, sub.simPath = {}, nil
	if opts and opts.only then
		local plan = {}
		for _, entry in ipairs(cfg.plan) do
			if opts.only(entry.name) then plan[#plan + 1] = entry end
		end
		sub.plan = plan
	end
	local world = chunk(sub)
	world.old = H.old   -- every client of a test is of the same kind
	return world
end

-- Test files -------------------------------------------------------------------------------------------------------
-- Test files see: the assertion library, Mock, the game's globals, and (while the game is not built, e.g. when the
-- file is first loaded) the plain Lua library.
local plainLua = { string = true, table = true, math = true, coroutine = true }
for _, name in ipairs(STD_GLOBALS) do plainLua[name] = true end

local testEnv = setmetatable({ T = T, Mock = Mock }, {
	__index = function(_, key)
		local v = T[key]
		if v ~= nil then return v end
		v = E[key]
		if v == nil and plainLua[key] then return _G[key] end
		return v
	end,
	__newindex = function(_, key, value) E[key] = value end,
})

-- The pages of the section on screen, wherever they are (issue #755): the tabs at the top or the menu at the side. For the
-- tests that do not care about the form: Pages.Keys() in order, Pages.Open() the key of the open one, Pages.Row(key) its tab
-- or its row (nil when it does not show), with `label`, `badge` and Click.
rawset(testEnv, "Pages", {
	Keys = function()
		local c, out = E.AzerothAccord.Shell.content, {}
		for i, p in ipairs(c.pageList or {}) do out[i] = p.key end
		return out
	end,
	Open = function()
		local c = E.AzerothAccord.Shell.content
		if c.tabs then return c.tabs:Active() end
		return c.menuForm and c.menu.active:match("^[^/]+") or nil   -- the pill may be on a view inside the page
	end,
	Row = function(key)
		local c = E.AzerothAccord.Shell.content
		if c.tabs then return c.tabs.buttons[key] end
		for i, id in ipairs(c.menuForm and c.menu.ids or {}) do if id == key then return c.menu.buttons[i] end end
	end,
})

-- Gives a page the size that a smaller or a larger window would: a page fills its parent, and the client takes no size from a frame that
-- is held at both sides. Without a width or a height the one it has stays.
T.resize = function(frame, width, height)
	width, height = width or frame:GetWidth(), height or frame:GetHeight()
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT")
	frame:SetSize(width, height)
end

-- A helper of several test files: Tests/lib/<name>, run in the environment of the tests. Returns what the file returns.
T.include = function(name)
	return loadChunk((cfg.harnessPath:gsub("harness%.lua$", name)), "Tests/lib/" .. name, testEnv)()
end

-- The simulator module (nil in a sub-harness, or while Tests/sim/ does not exist): test files see it as the global `Sim`.
if cfg.simPath then
	local simEnv = setmetatable({}, { __index = _G })
	rawset(testEnv, "Sim", loadChunk(cfg.simPath, "Tests/sim/sim.lua", simEnv)(H, T))
end

-- true when the long scenarios run too (run_tests.py --long, or AZACCORD_LONG=1; the "Long tests" workflow): a test
-- checks it and logs that it was skipped otherwise.
T.long = cfg.long == true

local currentSetups = {}
T.log = function(...)
	local parts = { ... }
	for i = 1, select("#", ...) do parts[i] = tostring(parts[i]) end
	cfg.log("    " .. table.concat(parts, " ") .. "\n")
end

-- Boots a fresh client again inside a test (new world), keeping the setups of the enclosing groups.
T.boot = function(extraSetup)
	local setups = { unpack(currentSetups) }
	if extraSetup then setups[#setups + 1] = extraSetup end
	H.boot({ setups = setups })
end

local function matchesFilter(name)
	local filter = cfg.filter
	for text in (cfg.skip or ""):gmatch("[^|]+") do if name:lower():find(text:lower(), 1, true) then return false end end
	if filter == "" then return true end
	for text in filter:gmatch("[^|]+") do if name:lower():find(text:lower(), 1, true) then return true end end
	return false
end

local function handler(err)
	return { message = tostring(err), trace = debug.traceback("", 2) }
end

-- The tests that stay on our old mock of the general part: cfg.oldClient[file] = { how a name starts, ... }, "" for the whole file.
local function onOld(file, name)
	local found = false
	for _, entry in ipairs(cfg.oldClient[file] or {}) do
		if name:sub(1, #entry.name) == entry.name then entry.used, found = true, true end
	end
	return found
end

local function runTest(fullName, setups, fn, totals)
	currentSetups = setups
	H.worlds = {}   -- the simulated clients of the test before: kept, they filled the memory (17 GB in one file)
	local ok, failure = xpcall(function()
		H.boot({ setups = setups })
		fn()
		local errors = Mock.errors
		if #errors > 0 then
			local extra = #errors > 1 and (" (+" .. (#errors - 1) .. " more)") or ""
			error("Lua error caught by the client's error handler" .. extra .. ": " .. errors[1].message .. "\n" .. (errors[1].trace or errors[1].stack), 0)
		end
	end, handler)
	if ok then
		totals.passed = totals.passed + 1
		cfg.log("  ok    " .. fullName .. "\n")
	else
		totals.failed = totals.failed + 1
		cfg.log("  FAIL  " .. fullName .. "\n")
		for line in (failure.message .. "\n"):gmatch("(.-)\n") do
			if line ~= "" then cfg.log("          " .. line .. "\n") end
		end
		if cfg.verbose then
			cfg.log("          " .. failure.trace:gsub("\n", "\n          ") .. "\n")
		end
	end
end

local function walk(node, path, setups, fileName, totals)
	local own = { unpack(setups) }
	for _, s in ipairs(node.setups) do own[#own + 1] = s end
	for _, child in ipairs(node.children) do
		local childPath = path
		if child.name ~= "" then childPath = (path ~= "" and path .. " > " or "") .. child.name end
		if child.kind == "group" then
			walk(child, childPath, own, fileName, totals)
		else
			local full = fileName .. " > " .. childPath
			H.old = onOld(fileName, childPath)
			if matchesFilter(full) then
				if H.old then totals.old = totals.old + 1 end
				runTest(childPath, own, child.fn, totals)
			end
		end
	end
end

-- Runs every test file; returns passed, failed, files.
function H.run()
	local totals = { passed = 0, failed = 0, old = 0 }
	local files = 0
	for _, file in ipairs(cfg.testFiles) do
		local root = T._reset()
		-- A file with simulations of 50 clients leaves gigabytes of garbage, and Lua 5.1 starts its next collection cycle
		-- only when the heap has doubled: on the 16 GB runners of CI the part with several such files was shut down
		-- ("The runner has received a shutdown signal", 2026-12-10). Collected between files and before each simulation
		-- (Tests/sim/sim.lua); the heap after each file is printed, to see which one grows.
		collectgarbage("collect")
		local ok, err = pcall(function() loadChunk(file.path, file.name, testEnv)() end)
		cfg.log(file.name .. "\n")
		files = files + 1
		if not ok then
			totals.failed = totals.failed + 1
			cfg.log("  FAIL  (could not load the file)\n          " .. tostring(err) .. "\n")
		else
			walk(root, "", {}, file.name, totals)
			for _, entry in ipairs(cfg.oldClient[file.name] or {}) do
				if not entry.used then
					totals.failed = totals.failed + 1
					cfg.log("  FAIL  Tests/old_client.json names a test that is not here: " .. entry.name .. "\n")
				end
			end
		end
		cfg.log(("  (Lua heap %.0f MB)\n"):format(collectgarbage("count") / 1024))
	end
	if totals.passed + totals.failed == 0 then
		cfg.log(cfg.filter ~= "" and ("No test matches '" .. cfg.filter .. "'.\n") or "No tests found.\n")
	end
	return totals.passed, totals.failed, files, totals.old
end

return H
