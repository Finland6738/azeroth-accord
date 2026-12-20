-- Changeover: the copy of the three things, and what this computer remembers of the old data (M31.1, SPEC-29 §11.2, §11.4). Lua 5.1.
-- The engine is off: every function here answers nil, false or an empty list, nothing is read and nothing waits.
--
-- On the day of the change-over the guild starts from zero (owner, 2026-12-15). One officer brings over, once, ONLY:
--   handbook   the pages that this officer's client shows (title, text, order; templates stay templates), at most Handbook.MAX_PAGES,
--              and the record "seeded" when the old handbook has it or a default page was deleted: with it "Create the default pages"
--              is never offered again, so a default page that was deleted stays deleted. The engine keeps no mark of a record it never had
--   gprofile   the guild page's profile, as it is shown
--   glogo      the guild page's logo, when there is one
--   gblock     every player blocked now (name, and the account token when it is known)
-- Nothing else, ever: not the declined applications (owner, 2026-12-16, SPEC-10 Q290), not the authors, not the numbers of versions.
--
-- Plan() is the preview: what Run() would write, row by row. Run() writes the rows that are new, with Store:Put, so as new versions written
-- and signed by this officer, with their name. A record that is here already is never written over (a template or the record "seeded" of
-- the new engine gives way: nobody wrote it). Twice: nothing more is written.
--
-- The old files are only read: AzerothAccordDB.guilds[key].store and AzerothAccordSyncDB are never written here, and the old records are
-- read straight from the saved table (GuildKey:Data would note the visit). What a hand added to the file carries this officer's name once
-- it is copied, never that of the author the file claims: no author, time or number of the old records is copied.
--
-- A cut: the vault of the guild keeps `copy` { by = the writer, at, todo, done, n }. While `todo` is there, the next start of the same key
-- goes on (it writes what is not here yet: the old data did not change), and it ends when every row is here and nothing is being written.
--
-- Forget() (§11.4): once for each guild, when the new engine first opens it, the memories of the modules that speak of old records go
-- (`forgot` in the vault of the guild). Only those of the table below, in place, in the modules' own tables; never the old records.
local ADDON_NAME, ns = ...
ns = ns or {}
local Live = ns.Engine and ns.Engine.Live
local Copy = {}
ns.Changeover, ns.modules = Copy, ns.modules or {}
ns.modules.Changeover = Copy

local pairs, ipairs, type, next, sort = pairs, ipairs, type, next, table.sort
local state = Live and Live.state or {}

Copy.SETS = { "handbook", "gprofile", "glogo", "gblock" }   -- the three things: nothing else is ever read or written here
Copy.EVERY = 1                                              -- seconds between two looks, with the engine on only
local OWN = { id = true, author = true, rev = true, time = true }

-- §11.4: what goes, by the path in the guild's table of AzerothAccordDB. A table is emptied in place (the modules may hold it).
Copy.FORGET = {
	{ "likes", "given" }, { "likes", "queue" },                                  -- likes given or waiting
	{ "bulletin", "kudosOut" },                                                   -- kudos that wait to be sent (those received stay)
	{ "bulletin", "voted" }, { "bulletin", "pending" }, { "bulletin", "dropped" }, { "bulletin", "pollsTold" },   -- polls voted, told
	{ "bulletin", "read" }, { "bulletin", "notified" },                          -- the read marks of the news, and what was told
	{ "handbook", "read" },                                                       -- the pages read
	{ "bank", "seen" }, { "econ", "auc" }, { "econ", "goalSeen" },               -- what was seen of requests, auctions and goals
}
Copy.KEEP_NOTICES = { update = true }   -- the book of the notices goes, but for new versions and keys: they speak of no record

local function engine() return Live ~= nil and state.session ~= nil and Live.Mode() == "on" end
local function now() return ns.Compat.ServerTime() end
local function g() return engine() and state.g or nil end

-- The old records of a set, read only: { [id] = record } or an empty table.
local function old(set)
	local db = ns.Config and ns.Config.db and ns.Config.db.account
	local data = type(db) == "table" and type(db.guilds) == "table" and state.guild and db.guilds[state.session.name]
	local sets = type(data) == "table" and type(data.store) == "table" and type(data.store.sets) == "table" and data.store.sets
	return type(sets) == "table" and type(sets[set]) == "table" and sets[set] or {}
end
Copy.Old = old

local function fields(rec)
	local out = {}
	for k, v in pairs(rec) do if not OWN[k] then out[k] = ns.Store.Copy(v) end end
	return out
end

local function blank(set, rec)
	local def = ns.Store.SETS[set]
	return rec ~= nil and def ~= nil and def.blank ~= nil and def.blank(rec) == true
end

-- One row: new, here (not written over) or off (the set is switched off on this computer).
local function row(rows, set, id, kind, label, f)
	local held, st, probe = ns.Store:Get(set, id), "new", ns.Store.Copy(f)
	probe.id = id
	if not ns.Store.IsActive(set) then st = "off"
	elseif held ~= nil and not (blank(set, held) and not blank(set, probe)) then st = "here" end
	rows[#rows + 1] = { set = set, id = id, kind = kind, label = label, fields = f, state = st }
end

local function handbook(rows)
	local H, D = ns.Handbook, ns.HandbookDefaults
	if not H then return 0 end
	local recs, pages, deleted = old(H.SET), {}, {}
	for id, rec in pairs(recs) do
		if type(rec) == "table" and rec.id == id and H.SlugOf(id) and rec.del ~= true and H.ValidRecord(rec) then pages[#pages + 1] = rec end
	end
	sort(pages, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		if a.title ~= b.title then return a.title < b.title end
		return a.id < b.id
	end)
	for i = 1, math.min(#pages, H.MAX_PAGES) do
		local p = pages[i]
		row(rows, H.SET, p.id, "page", p.title, { title = p.title, body = p.body, order = p.order, tpl = p.tpl })
	end
	for _, def in ipairs(D and D.PAGES or {}) do
		local rec = recs[H.PageId(def.slug)]
		if type(rec) == "table" and rec.del == true then deleted[#deleted + 1] = ns.L[def.title] end
	end
	local seeded = recs[H.SEEDED_ID]
	seeded = type(seeded) == "table" and seeded.id == H.SEEDED_ID and H.ValidRecord(seeded) and fields(seeded) or nil
	if seeded or #deleted > 0 then row(rows, H.SET, H.SEEDED_ID, "seeded", table.concat(deleted, ", "), seeded or { at = 0 }) end
	return math.max(0, #pages - H.MAX_PAGES)
end

local function guildPage(rows)
	local GP, GL = ns.GuildProfile, ns.GuildLogo
	local p = GP and old(GP.SET)[GP.ID]
	if type(p) == "table" and p.id == GP.ID and not p.del and GP.ValidRecord(p) then row(rows, GP.SET, GP.ID, "profile", p.name, fields(p)) end
	local l = GL and old(GL.SET)[GL.ID]
	if type(l) == "table" and l.id == GL.ID and l.c and GL.ValidRecord(l) then row(rows, GL.SET, GL.ID, "logo", nil, { v = l.v, c = l.c }) end
end

local function blocks(rows)
	local I = ns.AppInbox
	if not I then return end
	local list = {}
	for id, rec in pairs(old(I.BLOCKS)) do
		if type(rec) == "table" and rec.id == id and not rec.del and I.ValidBlock(rec) then list[#list + 1] = rec end
	end
	sort(list, function(a, b) return a.id < b.id end)
	for _, rec in ipairs(list) do row(rows, I.BLOCKS, rec.id, "block", rec.who, { who = rec.who, ac = rec.ac }) end
end

-- Why this computer cannot bring the old data over now, or nil: "off" (the engine does not run), "opening", "key", "officer".
function Copy.Why()
	if not engine() then return "off" end
	if not (state.ready and state.facade and ns.Store:OnEngine()) then return "opening" end
	if not (state.node and state.node.writer) then return "key" end
	if not (ns.Role and ns.Role:IsOfficer()) then return "officer" end
	return nil
end

-- The preview: { why, writer, rows = { { set, id, kind (page, seeded, profile, logo, block), label, fields, state } }, over = pages over the
-- limit, new = n, here = n, off = n, copy = the vault's record of an earlier copy }. Nil while the engine is off.
function Copy.Plan()
	if not engine() then return nil end
	local out = { why = Copy.Why(), rows = {}, new = 0, here = 0, off = 0, over = 0, copy = state.g and state.g.copy or nil }
	if out.why == "off" or out.why == "opening" then return out end
	out.writer = state.node.writer and state.node.writer.key.writer or nil
	out.over = handbook(out.rows)
	guildPage(out.rows)
	blocks(out.rows)
	for _, r in ipairs(out.rows) do out[r.state] = out[r.state] + 1 end
	return out
end

local function emit(name, ...) if ns.Bus then ns.Bus:Emit(name, ...) end end

-- Writes the new rows of the preview. Returns { written = n, failed = { [id] = why }, plan }, or nil and why (Copy.Why, or "nothing").
function Copy.Run()
	local plan = Copy.Plan()
	if not plan then return nil, "off" end
	if plan.why then return nil, plan.why end
	if plan.new == 0 then Copy.Settle() return nil, "nothing" end
	local vault = state.g
	vault.copy = vault.copy or {}
	vault.copy.by, vault.copy.at, vault.copy.todo, vault.copy.done = plan.writer, vault.copy.at or now(), true, nil
	local out = { written = 0, failed = {}, plan = plan }
	for _, r in ipairs(plan.rows) do
		if r.state == "new" then
			local rec, why = ns.Store:Put(r.set, r.id, r.fields)
			if rec then out.written = out.written + 1 else out.failed[r.id] = why or "?" end
		end
	end
	vault.copy.n = (vault.copy.n or 0) + out.written
	emit("HANDBOOK_CHANGED") emit("GPROFILE_CHANGED") emit("GLOGO_CHANGED") emit("APPINBOX_BLOCKS")
	emit("CHANGEOVER_CHANGED")
	Copy.Settle()
	return out
end

-- Ends a copy whose rows are all here and none of which is still being written (Engine/Facade.lua `long`). Returns true when it ended.
function Copy.Settle()
	local vault = g()
	local c = vault and vault.copy
	if not (c and c.todo and state.facade) then return false end
	for _, set in ipairs(Copy.SETS) do if next(state.facade.long[set] or {}) then return false end end
	local plan = Copy.Plan()
	if not plan or plan.why or plan.new > 0 then return false end
	c.todo, c.done = nil, now()
	emit("CHANGEOVER_CHANGED")
	return true
end

-- A copy cut by a crash or a /reload goes on at the next start of the same key, once in a session.
local resumed = false
function Copy.Resume()
	local vault = g()
	local c = vault and vault.copy
	if not (c and c.todo) or Copy.Why() then return false end
	if c.by ~= state.node.writer.key.writer then return false end   -- another key: that officer's own click
	if Copy.Settle() then return false end
	if resumed then return false end
	resumed = true
	return Copy.Run() ~= nil
end

---------------------------------------------------------------------------------------------------------------------
-- §11.4: once for each guild, when the new engine first opens it
---------------------------------------------------------------------------------------------------------------------
local function empty(t) for k in pairs(t) do t[k] = nil end end

-- Returns true when it put the memories back now.
function Copy.Forget()
	local vault = g()
	if not (vault and state.guild) or vault.forgot then return false end
	vault.forgot = now()
	local db = ns.Config and ns.Config.db and ns.Config.db.account
	local data = type(db) == "table" and type(db.guilds) == "table" and db.guilds[state.session.name]
	if type(data) ~= "table" then return true end   -- this computer never had old data of this guild
	for _, path in ipairs(Copy.FORGET) do
		local t = type(data[path[1]]) == "table" and data[path[1]][path[2]]
		if type(t) == "table" then empty(t) elseif t ~= nil and t ~= false then data[path[1]][path[2]] = nil end
	end
	local hb = type(data.handbook) == "table" and data.handbook
	if hb and type(hb.draft) == "table" then hb.draft.base = 0 end                -- the text stays; the editor says the page changed
	for _, list in pairs(hb and type(hb.revs) == "table" and hb.revs or {}) do  -- the past versions stay; an old conflict is not told
		for _, r in ipairs(type(list) == "table" and list or {}) do if type(r) == "table" then r.open = nil end end
	end
	local seen = type(data.notify) == "table" and type(data.notify.seen) == "table" and data.notify.seen
	for module, book in pairs(seen or {}) do if not Copy.KEEP_NOTICES[module] and type(book) == "table" then empty(book) end end
	return true
end

if ns.addon then
	ns.addon.Changeover = Copy
	if ns.Bus then ns.Bus:On("KEY_CHANGED", function() Copy.Forget() end) end   -- the guild's file was opened, before its records show
end
-- With the engine on only: nothing of this runs, shows or waits while it is off.
if ns.OnEnable then
	ns.OnEnable(function()
		if not engine() then return end
		ns.Compat.NewTicker(Copy.EVERY, function()
			Copy.Forget()
			if state.ready then Copy.Resume() Copy.Settle() end
		end)
	end)
end
