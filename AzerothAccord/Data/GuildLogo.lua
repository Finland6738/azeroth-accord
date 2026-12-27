-- GuildLogo: the guild's custom logo in the emblem shield (issue #401; SPEC-25 §3.8, ADR 0041; SPEC-10 Q255-Q259). Lua 5.1.
-- An addon cannot read a file or decode an image, so the GM makes a text code with the converter of the author's site
-- (the tool "Create guild emblem", linked from the wiki, never from the addon) and pastes it here. The code holds only
-- pixel colours: no file, no script, nothing that runs. The same format is written by tools/logo_code.py (the reference)
-- and the converter's guild-logo.ts; this file only reads it, strictly, and draws it.
--
--   The code    PREFIX .. Base64(zlib(payload)); at most MAX_CODE characters (spaces and line breaks are ignored).
--   The payload version (2), W (MIN_W..MAX_W), n (1..255), n x (r, g, b), then (index, length 1..255) runs over the
--               W x Height(W) cells in reading order (index 0 = empty, 1..n = the palette), then the Adler-32 of all
--               that (4 bytes, big-endian). The grid is scalable: square cells over the shield box, at most 192 x 259.
--               The cells outside the shield (ROWS, GuildLogo.Inside) are empty.
--   GuildLogo.Decode(code) -> logo | nil, why    why: "empty" "long" "prefix" "encoding" "size" "checksum" "version"
--                                                "palette" "runs" "index" "outside" (cached per code)
--     logo = { code, print, w, h, n, colors = { 0xRRGGBB }, rgb = { { r, g, b } 0..1 }, cells = { [1..w*h] = index },
--              edge = index of the field colour (0: none) }
--   GuildLogo.Clean(code) -> the code without spaces | nil, why;  GuildLogo.Print(code) -> 8 hex ("" for nothing)
--   GuildLogo.Plausible(code) -> the code without spaces | nil, why (the cheap checks, without decoding)
--   GuildLogo.Level(logo, px) -> the grid drawn for a shield `px` physical pixels wide: { w, h, rects = {
--                                { x, y, w, h, i } } }: at most one cell a pixel, at most MAX_DRAW rectangles
--   GuildLogo.Placed(logo, size, scale) -> { { x, y, w, h, r, g, b } } in UI units of an emblem `size` units square,
--                                 snapped to the pixels (`scale` physical pixels a unit, 1 by default), and the field
--                                 colour { r, g, b } or nil
--   GuildLogo.Reason(why) -> the locale key of the message the editor shows
--   GuildLogo.Shown() -> the viewer's setting "Show custom guild logos" (on by default)
--   GuildLogo.ForView(code) -> logo | nil: nil when the setting is off or the code is not valid (the emblem shows)
--
-- The record (set `glogo`, id "logo", SPEC-25 §5.1): { v = 2, c = code } or { v = 2 } (no logo), written and passed on only
-- by officers (NET-12, authorAny, as `gprofile`), at most PER_HOUR revisions of an author an hour, synced only inside the
-- guild with a summary kind of its own (Net/Sync.lua `glogo`), never in `gprofile` (Q158: its 2560 B; Q230: older clients
-- refuse an unknown field). What leaves the guild is the code alone, on request (Net/Discovery.lua, k = "logo").
--   GuildLogo:Get() -> code | nil   GuildLogo:CanWrite()   GuildLogo:Save(code) -> rec | nil, why[, detail]
--   GuildLogo:Remove() -> rec | nil, why   GuildLogo.ValidRecord(rec)   GuildLogo.Within(rec)
-- Switch: Features.On("discovery"). Demo mode writes nothing.
-- Bus: GLOGO_CHANGED() the record changed (a local write or one received).
local ADDON_NAME, ns = ...
ns = ns or {}
local GL = {}
ns.GuildLogo, ns.modules = GL, ns.modules or {}
ns.modules.GuildLogo = GL

local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring
local floor, huge, max, min = math.floor, math.huge, math.max, math.min
local byte, sub, gsub, format, find = string.byte, string.sub, string.gsub, string.format, string.find
local HOUR = 3600

GL.SET, GL.ID = "glogo", "logo"
GL.VERSION = 2
GL.PREFIX = "ACL2:"
GL.MIN_W, GL.MAX_W = 16, 192   -- the grid's width in cells; its height is Height(w)
GL.MAX_COLORS = 255
GL.MAX_CODE = 15000            -- characters of a code (a REC or a whisper holds 16384 bytes, Net/Codec.lua MAX_DECODED)
GL.BOX_W, GL.BOX_H = 86, 116   -- the shield box in pixels of the 128 px field texture (Media/emblem_field.tga): x 21..107, y 8..124
GL.BOX = { 21 / 128, 8 / 128, 86 / 128, 116 / 128 }
GL.MAX_PAYLOAD = 3 + 3 * GL.MAX_COLORS + 2 * GL.MAX_W * 259 + 4
GL.MAX_DRAW = 3000             -- textures of one logo at most: a finer grid is drawn coarser (Level)
GL.MIN_DRAW = 8                -- the coarsest grid drawn
GL.BYTES = 15360               -- Config.EstimateSize of the record; Net/Store.lua refuses a bigger one
GL.PER_HOUR = 10               -- revisions of one author an hour
-- For each pixel row of the shield box (0..115), the pixels cut on each side (44: the row is outside); measured on
-- emblem_field.tga (tools/logo_code.py mask).
GL.ROWS = { 44, 44, 44, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
	2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 6, 6,
	6, 7, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 13, 14, 14, 15, 16, 17, 18, 19, 19, 20, 22, 23, 24, 25, 26, 28, 29, 30,
	32, 34, 35, 37, 39, 41, 44, 44, 44 }

local ROWS, BOX_W, BOX_H = GL.ROWS, GL.BOX_W, GL.BOX_H

local function compat() return ns.Compat end
local function store() return ns.Store end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function isInt(v) return type(v) == "number" and v == v and v ~= huge and v ~= -huge and v == floor(v) end

function GL.Enabled() return ns.Features ~= nil and ns.Features.On("discovery") end

-- The height of a grid `w` cells wide (square cells over the shield box).
function GL.Height(w) return floor(w * BOX_H / BOX_W + 0.5) end

-- Whether the cell x, y (0-based) of a w x h grid is inside the shield (48 x 65 when w and h are not given).
function GL.Inside(x, y, w, h)
	w = w or 48
	h = h or GL.Height(w)
	local cut = ROWS[floor((y + 0.5) * BOX_H / h) + 1]
	if not cut then return false end
	local tx = (x + 0.5) * BOX_W / w
	return tx >= cut and tx <= BOX_W - cut
end

-- The first and last cell inside the shield of row y of a w x h grid, or nil.
local function rowSpan(y, w, h)
	local cut = ROWS[floor((y + 0.5) * BOX_H / h) + 1]
	if not cut or cut * 2 > BOX_W then return nil end
	local a, b
	for x = 0, w - 1 do
		local tx = (x + 0.5) * BOX_W / w
		if tx >= cut and tx <= BOX_W - cut then
			a = a or x
			b = x
		end
	end
	return a, b
end

---------------------------------------------------------------------------------------------------------------------
-- Decoding
---------------------------------------------------------------------------------------------------------------------
function GL.Adler32(s, last)
	local a, b = 1, 0
	last = last or #s
	local i = 1
	while i <= last do
		local j = i + 15
		if j > last then j = last end
		local t = { byte(s, i, j) }
		for k = 1, #t do
			a = (a + t[k]) % 65521
			b = (b + a) % 65521
		end
		i = j + 1
	end
	return b * 65536 + a
end

-- The rectangles of a grid (cells[1 + y * w + x], 0 = empty): the runs of one index in a row, joined with the same run
-- in the rows below. Each { x, y, w, h, i } (0-based). The same walk as rects() of tools/logo_code.py.
local function rectsOf(cells, w, h)
	local out, open = {}, {}
	for y = 0, h - 1 do
		local now_, x, base = {}, 0, y * w
		while x < w do
			local v = cells[base + x + 1]
			if v == 0 then
				x = x + 1
			else
				local x1 = x
				while x1 + 1 < w and cells[base + x1 + 2] == v do x1 = x1 + 1 end
				local key = x * 65536 + x1 * 256 + v
				local r = open[key]
				if r then r[4] = r[4] + 1
				else
					r = { x, y, x1 - x + 1, 1, v }
					out[#out + 1] = r
				end
				now_[key] = r
				x = x1 + 1
			end
		end
		open = now_
	end
	return out
end
GL.RectsOf = rectsOf

-- The index the field takes under the logo: the one most used by the first and last cell inside the shield of each row
-- (lowest on a tie).
local function edgeOf(cells, w, h)
	local count = {}
	for y = 0, h - 1 do
		local a, b = rowSpan(y, w, h)
		if a then
			local v = cells[y * w + a + 1]
			if v ~= 0 then count[v] = (count[v] or 0) + 1 end
			if b ~= a then
				v = cells[y * w + b + 1]
				if v ~= 0 then count[v] = (count[v] or 0) + 1 end
			end
		end
	end
	local best, most = 0, 0
	for v = 1, GL.MAX_COLORS do
		if (count[v] or 0) > most then best, most = v, count[v] end
	end
	return best
end

-- The code without spaces and line breaks, or nil plus why (the cheap checks only).
local function normalize(code)
	if type(code) ~= "string" then return nil, "empty" end
	if #code > GL.MAX_CODE * 2 then return nil, "long" end
	code = gsub(code, "%s+", "")
	if code == "" then return nil, "empty" end
	if #code > GL.MAX_CODE then return nil, "long" end
	if sub(code, 1, #GL.PREFIX) ~= GL.PREFIX then return nil, "prefix" end
	local body = sub(code, #GL.PREFIX + 1)
	if body == "" or #body % 4 ~= 0 or not find(body, "^[A-Za-z0-9+/]+=?=?$") then return nil, "encoding" end
	return code
end

-- The cheap checks only (prefix, length, alphabet): the copies of Discovered guilds read at login; drawing decodes fully.
GL.Plausible = normalize

local function parse(code)
	local C = compat()
	local bin = C.Base64.Decode(sub(code, #GL.PREFIX + 1))
	if type(bin) ~= "string" or bin == "" then return nil, "encoding" end
	local raw = C.Compress.InflateZlib(bin)
	if type(raw) ~= "string" then return nil, "encoding" end
	local len = #raw
	if len < 7 or len > GL.MAX_PAYLOAD then return nil, "size" end
	local s1, s2, s3, s4 = byte(raw, len - 3, len)
	if GL.Adler32(raw, len - 4) ~= ((s1 * 256 + s2) * 256 + s3) * 256 + s4 then return nil, "checksum" end
	local version, w, n = byte(raw, 1, 3)
	if version ~= GL.VERSION then return nil, "version" end
	if w < GL.MIN_W or w > GL.MAX_W then return nil, "size" end
	local h = GL.Height(w)
	if n < 1 or n > GL.MAX_COLORS or 3 + 3 * n > len - 4 then return nil, "palette" end
	local logo = { w = w, h = h, n = n, colors = {}, rgb = {}, cells = {}, levels = {} }
	for i = 1, n do
		local r, g, b = byte(raw, 1 + 3 * i, 3 + 3 * i)
		logo.colors[i] = (r * 256 + g) * 256 + b
		logo.rgb[i] = { r / 255, g / 255, b / 255 }
	end
	local total = w * h
	local cells, filled, at, last = logo.cells, 0, 4 + 3 * n, len - 4
	if (last - at + 1) % 2 ~= 0 then return nil, "runs" end
	while at <= last do
		local v, m = byte(raw, at, at + 1)
		if v > n then return nil, "index" end
		if m == 0 or filled + m > total then return nil, "runs" end
		for k = filled + 1, filled + m do cells[k] = v end
		filled = filled + m
		at = at + 2
	end
	if filled ~= total then return nil, "runs" end
	for y = 0, h - 1 do
		local a, b = rowSpan(y, w, h)
		local base = y * w
		for x = 0, w - 1 do
			if (not a or x < a or x > b) and cells[base + x + 1] ~= 0 then return nil, "outside" end
		end
	end
	logo.edge = edgeOf(cells, w, h)
	return logo
end

-- A few codes decoded (the editor, the guild page and the list ask for the same ones again and again).
local cache, cached = {}, 0
GL.CACHE = 12

function GL.Decode(code)
	local clean, why = normalize(code)
	if not clean then return nil, why end
	local hit = cache[clean]
	if hit then
		if hit.why then return nil, hit.why end
		return hit
	end
	local ok, logo, bad = pcall(parse, clean)
	if not ok then logo, bad = nil, "encoding" end
	if cached >= GL.CACHE then cache, cached = {}, 0 end
	cached = cached + 1
	if not logo then
		cache[clean] = { why = bad }
		return nil, bad
	end
	logo.code, logo.print = clean, GL.Print(clean)
	cache[clean] = logo
	return logo
end

function GL.ResetCache() cache, cached = {}, 0 end

-- The code ready to save (no spaces), or nil plus why.
function GL.Clean(code)
	local logo, why = GL.Decode(code)
	if not logo then return nil, why end
	return logo.code
end

-- The fingerprint of a code: 8 hexadecimal characters, "" for nothing.
function GL.Print(code)
	if type(code) ~= "string" or code == "" then return "" end
	return format("%08x", ns.Hash.Fast((gsub(code, "%s+", ""))))
end

local REASON = { empty = "GLOGO_BAD_EMPTY", long = "GLOGO_BAD_LONG", prefix = "GLOGO_BAD_PREFIX",
	checksum = "GLOGO_BAD_CHECKSUM", version = "GLOGO_BAD_VERSION" }
function GL.Reason(why) return REASON[why] or "GLOGO_BAD_DAMAGED" end

---------------------------------------------------------------------------------------------------------------------
-- Drawing (pure: the pixels every client with the same screen computes the same)
---------------------------------------------------------------------------------------------------------------------
-- The grid `tw` cells wide drawn from the logo: each cell takes the cell under its centre.
local function resample(logo, tw)
	if tw >= logo.w then return logo.cells, logo.w, logo.h end
	local th = GL.Height(tw)
	local out, w, h, cells = {}, logo.w, logo.h, logo.cells
	for y = 0, th - 1 do
		local base = floor((y + 0.5) * h / th) * w
		for x = 0, tw - 1 do
			out[y * tw + x + 1] = cells[base + floor((x + 0.5) * w / tw) + 1]
		end
	end
	return out, tw, th
end

function GL.Level(logo, px)
	if type(logo) ~= "table" or not logo.cells then return nil end
	local tw = floor(tonumber(px) or 0)
	tw = max(GL.MIN_DRAW, min(logo.w, tw))
	while true do
		local hit = logo.levels[tw]
		if not hit then
			local cells, w, h = resample(logo, tw)
			hit = { w = w, h = h, rects = rectsOf(cells, w, h) }
			logo.levels[tw] = hit
		end
		if #hit.rects <= GL.MAX_DRAW or tw <= GL.MIN_DRAW then return hit end
		tw = max(GL.MIN_DRAW, floor(tw * 0.85))
	end
end

function GL.Placed(logo, size, scale)
	if type(logo) ~= "table" or not logo.cells or type(size) ~= "number" or size <= 0 or size ~= size then return {}, nil end
	scale = tonumber(scale)
	if not scale or scale <= 0 or scale ~= scale or scale == huge then scale = 1 end
	local bx, by, bw, bh = size * GL.BOX[1], size * GL.BOX[2], size * GL.BOX[3], size * GL.BOX[4]
	local level = GL.Level(logo, bw * scale)
	local cw, ch = bw / level.w, bh / level.h
	local function snap(v) return floor(v * scale + 0.5) / scale end
	local out = {}
	for _, r in ipairs(level.rects) do
		local left, right = snap(bx + r[1] * cw), snap(bx + (r[1] + r[3]) * cw)
		local top, bottom = snap(by + r[2] * ch), snap(by + (r[2] + r[4]) * ch)
		if right > left and bottom > top then
			local c = logo.rgb[r[5]]
			out[#out + 1] = { left, top, right - left, bottom - top, c[1], c[2], c[3] }
		end
	end
	local field = logo.edge > 0 and logo.rgb[logo.edge] or nil
	return out, field
end

-- The viewer's setting (Settings > Appearance, "Show custom guild logos"): on unless switched off.
function GL.Shown()
	local M = ns.SettingsModel
	if M and M.GetLook then return M.GetLook("logos") ~= false end
	return true
end

function GL.ForView(code)
	if code == nil or not GL.Shown() then return nil end
	if type(code) == "table" then return code.cells and code or nil end
	return (GL.Decode(code))
end

---------------------------------------------------------------------------------------------------------------------
-- The record
---------------------------------------------------------------------------------------------------------------------
local KNOWN = { id = true, author = true, rev = true, time = true, v = true, c = true }

ns.Store.Define("glogo", {   -- the guild's custom logo (issue #401, SPEC-25 §3.8, §5.1): "logo", one record
	-- { v, c = the converter's code } or { v } (no logo)
	feature = "discovery",                     -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	maxBytes = 15360,                          -- GuildLogo.BYTES: a code of 15000 characters at most
	authority = function() return true end,    -- written and passed on only by officers (NET-12, as gprofile)
	authorAny = true,                          -- the logo stays valid after its officer was demoted
	owner = function(rec) return GL.ValidRecord(rec) end,
	rate = function(rec) return GL.Within(rec) end,
})

function GL.ValidRecord(rec)
	if type(rec) ~= "table" or rec.id ~= GL.ID then return false end
	for k in pairs(rec) do if not KNOWN[k] then return false end end
	if not isInt(rec.v) or rec.v < 1 then return false end
	if rec.c ~= nil and GL.Clean(rec.c) ~= rec.c then return false end
	return ns.Config.EstimateSize(rec) <= GL.BYTES
end

local rates, mine = {}, {}
function GL.Reset() rates, mine = {}, {} end

-- A revision written within the last hour counts against its author, at most PER_HOUR (as the profile, Q155).
function GL.Within(rec)
	local t, at = now(), type(rec) == "table" and rec.time or 0
	if at <= t - HOUR then return true end
	local keep = {}
	for _, x in ipairs(rates[rec.author] or {}) do if x > t - HOUR then keep[#keep + 1] = x end end
	if #keep >= GL.PER_HOUR then
		rates[rec.author] = keep
		return false
	end
	keep[#keep + 1] = at
	rates[rec.author] = keep
	return true
end

-- The guild's logo code, or nil (none, removed, or the switch off).
function GL:Get()
	if not GL.Enabled() then return nil end
	local rec = store() and store():Get(GL.SET, GL.ID)
	if rec and rec.c and GL.ValidRecord(rec) then return rec.c end
	return nil
end

function GL:Record()
	if not GL.Enabled() then return nil end
	return store() and store():Get(GL.SET, GL.ID) or nil
end

function GL:CanWrite()
	return GL.Enabled() and me() ~= nil and inGuild() and not demo() and officer()
end

local function mayWrite()
	if not GL.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if not officer() then return false, "authority" end
	local t, keep = now(), {}
	for _, x in ipairs(mine) do if x > t - HOUR then keep[#keep + 1] = x end end
	mine = keep
	if #mine >= GL.PER_HOUR then return false, "rate" end
	return true
end

local function put(f)
	local rec, why = store():Put(GL.SET, GL.ID, f)
	if not rec then return nil, why end
	mine[#mine + 1] = rec.time
	emit("GLOGO_CHANGED")
	return rec
end

-- Saves `code` as the guild's logo. Returns the record, or nil and why: "off", "guild", "demo", "authority", "rate",
-- "invalid" (the third value is the decoder's why), or what Store:Put says.
function GL:Save(code)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local clean, bad = GL.Clean(code)
	if not clean then return nil, "invalid", bad end
	local held = store():Get(GL.SET, GL.ID)
	if held and held.c == clean then return held end
	return put({ v = GL.VERSION, c = clean })
end

-- Takes the logo away (the emblem shows again). Returns the record, or nil and why (as Save, "none" with no logo).
function GL:Remove()
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local held = store():Get(GL.SET, GL.ID)
	if not (held and held.c) then return nil, "none" end
	return put({ v = GL.VERSION })
end

if ns.addon then
	ns.addon.GuildLogo = GL
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, _, origin)
			if set == GL.SET and origin == "remote" then emit("GLOGO_CHANGED") end
		end)
	end
end
