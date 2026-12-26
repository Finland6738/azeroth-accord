-- Diagnostics: the structured report behind `/accord debug` (SPEC-04 §4), plus a small ring buffer of the addon's own
-- Lua errors. Adapted from Azeroth Guild Finder (Core/Diagnostics.lua), same owner, GPL-3.0 (ADR 0018).
-- Pure Lua: Diagnostics.Format() turns plain data into text and touches no frame. Diagnostics.Show() hands the text to
-- the copy box when the interface has one (ns.DiagnosticsBox), else prints it in the chat.
-- The report never holds a player name, a guild name, a token or a folder of the player's PC: every section only counts
-- and names states, and the errors are cleaned (Diagnostics.CleanError) before they are kept.
local ADDON_NAME, ns = ...
ns = ns or {}
local Diag = {}
ns.Diagnostics, ns.modules = Diag, ns.modules or {}
ns.modules.Diagnostics = Diag

local type, tostring, pcall, ipairs = type, tostring, pcall, ipairs
local concat = table.concat

Diag.MAX_ERRORS = 10        -- distinct errors kept (the oldest goes first)
Diag.MAX_LENGTH = 300       -- characters kept of one error
Diag.MAX_COUNT = 9999

local errors = {}           -- { { text, count, at }, ... } oldest first
Diag.errors = errors

---------------------------------------------------------------------------------------------------------------------
-- Error ring buffer
---------------------------------------------------------------------------------------------------------------------
-- The error text without the player's folders: `Interface\AddOns\AzerothAccord\Net\Sync.lua:12: boom` becomes
-- `AzerothAccord/Net/Sync.lua:12: boom`; a saved-variables folder loses the account's name, any other drive or home
-- path becomes `<path>`, spaces included, up to the next `:` or quote; no newlines, a length limit.
function Diag.CleanError(message)
	local text = tostring(message == nil and "" or message)
	text = text:gsub("\r", ""):gsub("\n", " | ")
	text = text:gsub("\\", "/")                                  -- one kind of separator from here on
	text = text:gsub("%a:/[^\n]-/AddOns/", "")                   -- C:/Games/WoW/_classic_/Interface/AddOns/
	text = text:gsub("/[^%s:]-/Interface/AddOns/", "")           -- a Unix home folder before Interface/AddOns/
	text = text:gsub("Interface/AddOns/", "")
	text = text:gsub("Account/[^/:\"'|]+", "Account/<account>")  -- WTF/Account/<name>/...
	text = text:gsub("%f[%a]%a:/[^:\"'|]*", "<path>")            -- any other drive path, spaces included
	text = text:gsub("/[Uu]sers/[^:\"'|]*", "<path>")
	text = text:gsub("/[Hh]ome/[^:\"'|]*", "<path>")
	if #text > Diag.MAX_LENGTH then text = text:sub(1, Diag.MAX_LENGTH - 3) .. "..." end
	return text
end

local function now()
	local c = ns.Compat
	return c and c.Now and c.Now() or 0
end

-- Keeps one error. The same text as the latest one only raises its counter.
function Diag.Record(message)
	local text = Diag.CleanError(message)
	local last = errors[#errors]
	if last and last.text == text then
		if last.count < Diag.MAX_COUNT then last.count = last.count + 1 end
		last.at = now()
		return
	end
	errors[#errors + 1] = { text = text, count = 1, at = now() }
	while #errors > Diag.MAX_ERRORS do table.remove(errors, 1) end
end

function Diag.Errors() return errors end
function Diag.ClearErrors() for i = #errors, 1, -1 do errors[i] = nil end end

-- Keeps an error Accord caught itself (a Bus listener, a module's start, a view that would not draw...). The caller still
-- hands it to the game's error handler. Never raises.
-- The game's error handler is NOT wrapped (issue #571): a wrapper runs for every error of the whole interface, and the
-- game then charges Accord's name and execution-time budget for showing errors that are not its own. So an error raised
-- outside these catch points (a frame script, a timer) is not listed.
function Diag.Capture(message)
	pcall(Diag.Record, message)
end

---------------------------------------------------------------------------------------------------------------------
-- The report
---------------------------------------------------------------------------------------------------------------------
-- data = { header = { "line", ... }, sections = { { title, lines }, ... } }  ->  the report text.
function Diag.Format(data)
	local out = {}
	for _, line in ipairs(data.header or {}) do out[#out + 1] = line end
	for _, section in ipairs(data.sections or {}) do
		out[#out + 1] = ""
		out[#out + 1] = "== " .. tostring(section.title) .. " =="
		for _, line in ipairs(section.lines or {}) do out[#out + 1] = tostring(line) end
	end
	return concat(out, "\n")
end

local function addonVersion()
	local c = ns.Compat
	if not (c and c.Call) then return nil end
	local ok, _, version = pcall(c.Call, "C_AddOns.GetAddOnMetadata", ADDON_NAME, "Version")
	if ok and type(version) == "string" then return version end
	return nil
end

-- The same facts, in the same order, as the fields of the bug report form (.github/ISSUE_TEMPLATE/bug_report.yml):
-- addon version, game client and language, role. Plus the size of the guild, which is a number and not a name.
function Diag.HeaderLines()
	local c = ns.Compat
	local build = c and c.BuildInfo and c.BuildInfo() or {}
	local version = addonVersion()
	local role = ns.Role and ns.Role:Get() or "?"
	local members = ns.Roster and ns.Roster.Count and ns.Roster:Count() or nil
	return {
		"Azeroth Accord diagnostics",
		("addon: %s"):format(tostring(version or "unknown")),
		("client: %s (build %s)"):format(tostring(build.version or "?"), tostring(build.build or "?")),
		("interface: %s"):format(tostring(build.interface or "?")),
		("project id: %s%s"):format(tostring(build.projectID or "?"), build.isForever and " (WoW Forever)" or ""),
		("locale: %s"):format(type(GetLocale) == "function" and tostring(GetLocale()) or "?"),
		ns.Locales and ns.Locales.DebugLine() or "language: ?",   -- SPEC-27 LANG-50 (M23.2)
		("role: %s"):format(role == "gm" and "guild master" or tostring(role)),
		("guild size: %s"):format(members and tostring(members) or "unknown"),
	}
end

-- Whether the addon can send right now: lockdown, restrictions, read-only (the Transport section has the details).
function Diag.SendingLines()
	local C = ns.Compat
	if not (C and C.Chat) then return { "sending: unknown (Compat not loaded)" } end
	local lockdown, restriction = C.Chat.InChatLockdown(), C.Chat.RestrictionAny()
	-- read-only is what the Transport decided (the client's flag alone does not stop it: Net/Transport.lua)
	local T = ns.Transport
	local readOnly = T and T.IsReadOnly and T:IsReadOnly() or false
	local flagged = C.Chat.OutgoingAddonRestricted()
	if not lockdown and not readOnly and not restriction then
		return { flagged and "sending: allowed (the client says restricted, but its sends go through)" or "sending: allowed" }
	end
	return { ("sending: held (lockdown %s, read-only %s, restriction %s)"):format(lockdown and "yes" or "no",
		readOnly and "yes" or "no", tostring(restriction or "none")) }
end

---------------------------------------------------------------------------------------------------------------------
-- Names: the one free text of the report is an error message. Everything else is built from fixed words and numbers
-- (tests/test_report.lua fills a guild with names and checks it), and the error lines are scrubbed of every name this
-- client knows: the character, the guild, the guildmates, the BattleTag and the Discord name.
---------------------------------------------------------------------------------------------------------------------
Diag.MIN_NAME = 3        -- a shorter name would turn ordinary words into placeholders

local function knownNames()
	local out, seen = {}, {}
	local function add(name, placeholder)
		if type(name) == "string" and #name >= Diag.MIN_NAME and not seen[name] then
			seen[name] = true
			out[#out + 1] = { name = name, placeholder = placeholder }
		end
	end
	local C = ns.Compat
	if C then
		pcall(function()
			add(C.Guild.GuildName(), "<guild>")
			add(C.Player.Name(), "<player>")
			add(C.Player.BattleTag and C.Player.BattleTag(), "<player>")
		end)
	end
	pcall(function()
		if ns.Contacts then add(ns.Contacts:OwnDiscord(), "<player>") end
		for _, m in ipairs(ns.Roster and ns.Roster:Members() or {}) do
			add(m.short, "<player>")
			add(m.name, "<player>")
			add(m.discord, "<player>")
		end
	end)
	-- a Forever full name with a space ("Name Surname"): the whole name first, then each word of at least MIN_NAME
	-- characters on its own (SPEC-11 §6.6), so "Surname" alone in a message is hidden too
	local words = {}
	for _, n in ipairs(out) do
		if n.placeholder == "<player>" and n.name:find("%s") then
			for w in ((ns.Compat and ns.Compat.SplitName(n.name)) or n.name):gmatch("[^%s]+") do words[#words + 1] = w end
		end
	end
	for _, w in ipairs(words) do add(w, "<player>") end
	table.sort(out, function(a, b) return #a.name > #b.name end)   -- "Name Surname-Realm" before "Name Surname" before "Name"
	return out
end

-- `text` with every known name replaced by <player> or <guild>, whole words only.
function Diag.Redact(text)
	if type(text) ~= "string" or text == "" then return text end
	text = text:gsub("[%w_]+#%d%d%d%d+", "<player>")   -- anything shaped like a BattleTag
	for _, n in ipairs(knownNames()) do
		local word = "%f[%w_]" .. n.name:gsub("%p", "%%%0")
		text = text:gsub(word .. "%-[%w']+", n.placeholder)   -- "Name-Realm"
		text = text:gsub(word .. "%f[^%w_]", n.placeholder)
	end
	return text
end

function Diag.ErrorLines()
	if #errors == 0 then return { "no addon errors recorded this session" } end
	local lines = {}
	for i = #errors, 1, -1 do   -- latest first
		local e = errors[i]
		lines[#lines + 1] = Diag.Redact(("%s%s"):format(e.count > 1 and ("x" .. e.count .. " ") or "", e.text))
	end
	return lines
end

---------------------------------------------------------------------------------------------------------------------
-- The new sync engine (M30.5): the main tool of the checks in the game, and the text that is pasted in an issue
---------------------------------------------------------------------------------------------------------------------
-- The state of the guild and of the roster, the key, whether the first data were ready at this login and after how long, the lists, what
-- waits, what was refused by set and by reason, what the exchange ignored, the slowest steps. Counts and labels only: no name, no key, no
-- leaf, no content, nothing of who voted or liked, and a member is told nothing of the officers' shelf. `false` while the engine is off:
-- then the report is as it was.
local function engineLines()
	local Live = ns.Engine and ns.Engine.Live
	local state = Live and Live.state
	if not (state and state.session and Live.Mode()) then return false end
	local Sets = ns.Engine.Sets
	local node, officer = state.node, state.node ~= nil and state.node:IsOfficer()
	local function mine(set) local def = Sets.Get(set) return officer or not (def and def.shelf == "officer") end   -- not told to a member
	local lines = { state.session:DebugLine(), state.roster:DebugLine() }
	-- the guild's number is in every signature: two clients of one guild must show the same mark, or neither can read the other (M31.8)
	local number = state.session:Key()
	lines[#lines + 1] = "guild number: " .. (number and "here, mark " .. ns.Engine.Bytes.ToText(ns.Engine.Seal.Guild(number)):sub(1, 4) .. " (the same on every client of the guild)"
		or ns.GuildKey.Number() and "here, the guild is not certain yet" or "not given by the game")
	local t = ns.Compat.Now()
	local first = not state.node and "the guild's file is not open yet" or state.ready and ("ready %.0f s after the login"):format(state.readyAfter or 0)
		or ("not ready yet, waiting for %.0f s"):format(t - (state.openAt or t))
	lines[#lines + 1] = ("key: %s; first data: %s"):format(state.keys and state.keys:Get() and "here" or "not made yet", first)
	local O = ns.OwnKey
	if O then   -- for the measure B-K: how many, never which (owner, 2026-12-16)
		local equal = O.Equal()
		lines[#lines + 1] = ("keys equal to one known in the guild: %d when made, %d announced later; whose file: %s"):format(equal.made, equal.heard,
			state.foreign and "another player's (copied)" or O.verdict == "ok" and "this player's" or "waiting for the BattleTag")
	end
	if not node then return lines end
	local nLists, nRevs, bytes = ns.Engine.Vault.Size(state.g)
	local writers = 0
	for _ in pairs(node.authority.writers) do writers = writers + 1 end
	lines[#lines + 1] = ("file: %d list(s), %d version(s), %.0f KB; %d key(s) known"):format(nLists, nRevs, bytes / 1024, writers)
	local later, sets = 0, {}   -- what others wrote with a later version of Accord: kept in their lists, not read (SPEC-30 EVT-43)
	for _, shelves in pairs(node.ledger.by) do
		for shelf, entries in pairs(shelves) do
			for _, e in pairs((officer or shelf ~= Sets.SHELVES.officer) and entries or {}) do
				if type(e.s) == "number" then later, sets[e.s] = later + 1, true end
			end
		end
	end
	if later > 0 then
		local list = {}
		for code in pairs(sets) do list[#list + 1] = code end
		table.sort(list)
		lines[#lines + 1] = ("of a later version: %d entr(ies) in the lists, kept and not read; set(s) %s"):format(later, table.concat(list, ", "))
	end
	local kinds = { conflict = 0, missing = 0, waiting = 0 }
	for set, states in pairs(state.facade.states) do
		if mine(set) then
			for _, s in pairs(states) do
				for kind in pairs(kinds) do
					local v = s[kind]
					if v == true or type(v) == "number" and v > 0 then kinds[kind] = kinds[kind] + 1 end
				end
			end
		end
	end
	lines[#lines + 1] = ("waits: %d version(s) wait for a list, %d record(s) wait for a right or a key, %d with a version missing, %d with two to choose from"):format(
		node.gate.nWaiting, kinds.waiting, kinds.missing, kinds.conflict)
	for _, line in ipairs(node.gate:DebugLines()) do lines[#lines + 1] = line end
	local refused = {}   -- by set and by reason: no writer, no leaf
	for set, by in pairs(node.gate.stats.sets) do
		if mine(set) then
			local list = {}
			for why, n in pairs(by) do list[#list + 1] = why .. " " .. n end
			table.sort(list)
			refused[#refused + 1] = set .. " (" .. table.concat(list, ", ") .. ")"
		end
	end
	table.sort(refused)
	lines[#lines + 1] = "  refused by set: " .. (#refused > 0 and table.concat(refused, ", ") or "nothing")
	for _, audience in ipairs({ "GUILD", "OFFICER" }) do
		local x = node.exchanges[audience]
		if x and (audience == "GUILD" or officer) then
			local list = {}
			for why, n in pairs(x.stats.ignored) do list[#list + 1] = why .. " " .. n end
			table.sort(list)
			lines[#lines + 1] = ("exchange %s: asked %d, heard %d, useless %d; ignored: %s"):format(audience, x.stats.wants, x.stats.heard, x.stats.useless,
				#list > 0 and table.concat(list, ", ") or "nothing")
		end
	end
	local slow = {}
	for label, s in pairs(ns.Executor and ns.Executor:Stats().byLabel or {}) do
		if label:sub(1, 7) == "engine " then slow[#slow + 1] = { label = label, s = s } end
	end
	table.sort(slow, function(a, b) if a.s.worst ~= b.s.worst then return a.s.worst > b.s.worst end return a.label < b.label end)
	local steps = {}
	for i = 1, math.min(3, #slow) do
		steps[i] = ("%s %.1f ms (%d job(s), %.0f ms in all)"):format(slow[i].label, slow[i].s.worst, slow[i].s.jobs, slow[i].s.total)
	end
	lines[#lines + 1] = "slowest steps: " .. (#steps > 0 and table.concat(steps, ", ") or "none yet")
	return lines
end
Diag.EngineLines = engineLines

-- Collects the header and every /accord debug section (a failing section is reported, never raised).
function Diag.Collect()
	local sections = {}
	local addon = ns.addon
	local list = addon and addon.debugSections or {}
	local first = { { title = "Sending", lines = Diag.SendingLines() },
		{ title = "Last errors", lines = Diag.ErrorLines() } }
	for _, s in ipairs(first) do sections[#sections + 1] = s end
	for _, section in ipairs(list) do
		local ok, lines = pcall(section.linesFn)
		if not ok then lines = { "error: " .. Diag.CleanError(lines) } end
		if lines ~= false then sections[#sections + 1] = { title = section.title, lines = lines or {} } end   -- false: nothing to say (the engine is off)
	end
	return { header = Diag.HeaderLines(), sections = sections }
end

-- The text a bug report holds is capped: a box with hundreds of KB is slow, and an issue on GitHub takes 65,536
-- characters at most. Today's whole report has room to spare: 31,000 to 34,000 characters in the owner's guild of 73
-- (2026-12-10). Were it to grow past the cap, the cut falls on the last sections, never on the first ones (header,
-- sending, last errors). /accord debug save does not go through here: it keeps the whole text (Core/DiagLog.lua).
Diag.MAX_CHARS = 60000
local NL = string.char(10)
function Diag.Report()
	local text = Diag.Format(Diag.Collect())
	if #text > Diag.MAX_CHARS then
		local cut = text:sub(1, Diag.MAX_CHARS):gsub("[^" .. NL .. "]*$", "")
		text = cut .. (NL .. "... report cut at %d characters"):format(Diag.MAX_CHARS)
	end
	return text
end

-- /accord debug: the copy box when there is one, else the report line by line in the chat.
function Diag.Show()
	local text = Diag.Report()
	if ns.DiagnosticsBox and ns.DiagnosticsBox.Open then return ns.DiagnosticsBox:Open(text) end
	local addon = ns.addon
	for line in (text .. "\n"):gmatch("(.-)\n") do
		if addon and addon.Print then addon:Print(line) else print(line) end
	end
end

if ns.addon then
	ns.addon.Diagnostics = Diag
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("New sync engine", function() return Diag.EngineLines() end) end
end
