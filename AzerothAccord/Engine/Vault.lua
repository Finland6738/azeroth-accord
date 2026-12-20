-- Engine/Vault: the saved file of the new sync engine, AzerothAccordVaultDB (M27.6, SPEC-29 §8.8). Lua 5.1. The engine is off:
-- the table is not made until somebody opens it, and the files of the present sync are never written from here.
--
--   { format = 1,
--     key = { seed = text, pk = text },                        this computer's key, in plain text (ENG-X7)
--     guilds = { [the guild's number, "#123"] = {
--       seals   = { [writer] = { [shelf] = { open lists } } }  Engine/Ledger.lua
--       revs    = { [leaf] = revision }
--       writer  = { last, full, part, good, past, at }         Engine/Writer.lua
--       keep    = { going, missing, closed }                   Engine/Retention.lua
--       writers = { [writer] = { pk, characters ... } }        who speaks for whom (M28)
--       refused = { [leaf] = { reason, day } }, waiting = { }  Engine/Gate.lua (M28.6)
--       half    = { [audience] = { lists that came in part } } Engine/Exchange.lua (M29.3): of the last minutes only
--       later   = { [set] = { [id] = record } }                Engine/Facade.lua (M30.1): own records that wait for their moment
--     } } }
--
-- Plain tables whose contents are one text each (Engine/Revision.lua): the measures of Tests/test_engine_vault.lua chose
-- (SPEC-29 §8.8).
--
-- The parts that work change these tables themselves, and only when a piece of work is complete: at every moment the file is
-- one that opens, so a logout in the middle of a job, or a crash, loses at most that job.
--
-- Format. A file written by a newer Accord is opened read only: nothing is changed, and the sync stays off. An older one is
-- brought up by the steps of Vault.STEPS.
--
-- Check (at login, in slices): every list is compared with its own fingerprints and every revision with its leaf. What is
-- damaged is set aside and counted; the others still have it, and the next comparison asks for it again. Before the modules know their guild
-- only the own lists are compared, and of the others' the shape is looked at: the fingerprints are the longest part of a login (M31.7).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Vault = {}
ns.Engine.Vault, ns.modules = Vault, ns.modules or {}
ns.modules.EngineVault = Vault

local type, pairs, next = type, pairs, next
local Bytes, Revision, Seal, Sets = ns.Engine.Bytes, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Sets

Vault.VARIABLE = "AzerothAccordVaultDB"
Vault.FORMAT = 1
Vault.STEPS = {}             -- [n] = function(db): brings a file of format n to n + 1
Vault.LEAVES_A_LOGIN = 800   -- revisions compared with their leaf at one login: all of them in some days

local function tableIn(t, key)
	if type(t[key]) ~= "table" then t[key] = {} end
	return t[key]
end

-- The saved table, made when `create` is true. Returns it, or nil and "none" or "newer".
function Vault.DB(create)
	local db = _G[Vault.VARIABLE]
	if type(db) ~= "table" then
		if not create then return nil, "none" end
		db = { format = Vault.FORMAT }
		_G[Vault.VARIABLE] = db
	end
	if type(db.format) ~= "number" then db.format = Vault.FORMAT end
	if db.format > Vault.FORMAT then return nil, "newer" end
	while db.format < Vault.FORMAT do
		local step = Vault.STEPS[db.format]
		if step then step(db) end
		db.format = db.format + 1
	end
	tableIn(db, "guilds")
	return db
end

-- The data of one guild, with every part there; nil and a reason as Vault.DB.
function Vault.Guild(key, create)
	local db, why = Vault.DB(create)
	if not db then return nil, why end
	local g = db.guilds[key]
	if type(g) ~= "table" then
		if not create then return nil, "none" end
		g = {}
		db.guilds[key] = g
	end
	for _, part in ipairs({ "seals", "revs", "writer", "keep", "writers", "refused", "waiting", "half", "later" }) do tableIn(g, part) end
	return g
end

-- Compares the lists (`only`: of this writer) with their own fingerprints and sets the damaged ones aside. `gone(writer, shelf)` is told where.
-- The guild may be open already, and others may come meanwhile.
function Vault.Lists(g, yield, gone, only)
	local todo = {}
	for writer, shelves in pairs(g.seals) do for shelf in pairs((only or writer) == writer and shelves or {}) do todo[#todo + 1] = { writer, shelf } end end
	for _, at in ipairs(todo) do
		local writer, shelf, bad, good = at[1], at[2], {}, {}
		for _, seal in ipairs(g.seals[writer] and g.seals[writer][shelf] or {}) do
			local ok, prints = Seal.CheckShape(seal, yield)
			for i = 1, ok and 2 ^ seal.L.k or 0 do if seal.L.q[i] ~= prints[i] then ok = false end end
			if not ok or seal.d ~= Seal.Known(seal.f, seal.p, seal.o, yield) then bad[seal] = true end
		end
		local shelves = g.seals[writer]
		if shelves and next(bad) then
			for _, seal in ipairs(shelves[shelf] or {}) do if not bad[seal] then good[#good + 1] = seal end end
			shelves[shelf] = #good > 0 and good or nil
			gone(writer, shelf)
		end
	end
end

-- Looks at the lists and at some of the revisions of a guild. Returns { lists = n, revisions = n, hurt = { [writer] = { [shelf] =
-- true } } } of what was set aside. For the own key the caller then calls Writer:Forget: what that list knew is not known now.
-- `g.looked` is where the next login goes on. `own`, a writer: only what has to be known to open the guild, and Vault.Lists and Vault.Leaves
-- later, when it is open.
function Vault.Check(g, yield, own)
	local out = { lists = 0, revisions = 0, hurt = {} }
	local function hurt(writer, shelf)
		out.lists, out.hurt[writer] = out.lists + 1, out.hurt[writer] or {}
		out.hurt[writer][shelf] = true
	end
	for writer, shelves in pairs(g.seals) do   -- what has not the shape of a list, or of a revision, would stop who reads the file
		if type(shelves) ~= "table" or not Bytes.IsText(writer, Revision.WRITER) then g.seals[writer] = nil out.lists = out.lists + 1
		else
			for shelf, open in pairs(shelves) do
				local good = {}
				for _, seal in pairs(type(open) == "table" and open or {}) do
					if Seal.CheckShape(seal, yield, true) and seal.w == writer and seal.h == shelf then good[#good + 1] = seal else hurt(writer, shelf) end
				end
				shelves[shelf] = Sets.SHELF[shelf] and #good > 0 and good or nil
			end
		end
	end
	Vault.Lists(g, yield, hurt, own)
	for writer, shelves in pairs(g.seals) do if next(shelves) == nil then g.seals[writer] = nil end end
	local n = 0
	for leaf, rev in pairs(g.revs) do
		if type(leaf) ~= "string" or not Revision.Check(rev) then g.revs[leaf] = nil out.revisions = out.revisions + 1 end
		n = n + 1
		if yield and n % 50 == 0 then yield() end
	end
	if not own then out.revisions = out.revisions + Vault.Leaves(g, yield) end
	return out
end

-- Compares some of the revisions with their leaves: two seconds of work, in slices. `drop(leaf)` takes a damaged one out (nil: only
-- from the table). Returns how many were.
function Vault.Leaves(g, yield, drop)
	local leaves, damaged = {}, 0
	for leaf in pairs(g.revs) do leaves[#leaves + 1] = leaf end
	table.sort(leaves)
	local from, n = type(g.looked) == "string" and g.looked or "", 0
	local last
	for _, leaf in ipairs(leaves) do
		if leaf > from then
			if n >= Vault.LEAVES_A_LOGIN then break end
			n, last = n + 1, leaf
			local rev = g.revs[leaf]
			if rev and Revision.Leaf(rev, yield) ~= leaf then
				if drop then drop(leaf) else g.revs[leaf] = nil end
				damaged = damaged + 1
			end
			if yield then yield() end
		end
	end
	g.looked = n >= Vault.LEAVES_A_LOGIN and last or nil   -- at the end: from the start next time
	return damaged
end

-- How many lists, revisions and bytes (as Config.EstimateSize counts) a guild has.
function Vault.Size(g)
	local lists, revs = 0, 0
	for _, shelves in pairs(g.seals) do for _, open in pairs(shelves) do lists = lists + #open end end
	for _ in pairs(g.revs) do revs = revs + 1 end
	return lists, revs, ns.Config.EstimateSize(g)
end

-- The tables of a guild may have been written with another key (Data/OwnKey.lua): that one's sessions mean nothing to `writer`. Returns what
-- it had written and never signed, the oldest first, to be written again.
function Vault.Rekey(g, writer)
	local w, out = g.writer, {}
	if w.of and w.of ~= writer then
		for _, s in pairs(w.shelves or {}) do
			for leaf in pairs(s.fresh or {}) do
				out[#out + 1] = g.revs[leaf]
				g.revs[leaf] = nil
			end
		end
		table.sort(out, function(a, b) return a.t < b.t end)
		w = { last = w.last, past = w.past }
		g.writer, g.held, g.handed = w, nil, nil
	end
	w.of = writer
	return out
end
