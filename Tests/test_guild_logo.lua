-- The custom guild logo (issue #401; SPEC-25 §3.8, §5.1, §6.7; ADR 0041; SPEC-10 Q255-Q259): the code the web converter
-- writes (Tests/fixtures/logo_codes.lua, written by tools/logo_code.py with the converter's algorithm) decoded strictly,
-- every malformed code refused with its reason, the pixels every client computes the same and the texture budget, the
-- renderer with its pool, the record `glogo` written only by officers and synced with a summary kind of its own, the
-- fingerprint in the GPROF answer and the logo on demand for a player outside the guild (with its limits and the older
-- clients), the viewer's setting, and the bytes on the wire.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function GL() return AzerothAccord.GuildLogo end
local function D() return AzerothAccord.Discovery end
local function GP() return AzerothAccord.GuildProfile end

local OFF = "Player-1-00000C0C"
local MEMBERS = {
	{ name = "Bob", class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
	{ name = "Boss", class = "PALADIN", rank = 1, guid = OFF },
	{ name = "Cora", class = "PRIEST", rank = 3, guid = "Player-1-00000C0D" },
}

local function inGuild(rank)
	return function(Mk)
		Mk.features = { discovery = true }
		Mk.player.name, Mk.player.guid = "Aria", "Player-1-0000A001"
		Mk.guild.Set{ name = "Accord", myRank = rank, members = MEMBERS }
	end
end

local function outsider(Mk)
	Mk.features = { discovery = true }
	Mk.player.name, Mk.player.guid = "Seeker", "Player-1-0000A001"
	Mk.guild.Leave()
	Mk.players.Set("target", { name = "Bob", second = "Stone", guid = "Player-1-00000B0B", faction = "Horde",
		guild = "Accord", members = 42, points = 0 })
end

-- The fixtures written by tools/logo_code.py.
local FIX
local function fixtures()
	if not FIX then FIX = assert(loadstring(assert(Mock.ReadFixture("logo_codes.lua")), "@logo_codes.lua"))() end
	return FIX
end

-- The Adler-32 of the cells, one byte a cell in reading order (the fixtures carry it, tools/logo_code.py cells_sum).
local function cellsSum(cells)
	local parts = {}
	for i = 1, #cells, 4000 do
		parts[#parts + 1] = string.char(unpack(cells, i, math.min(#cells, i + 3999)))
	end
	return GL().Adler32(table.concat(parts))
end

-- A code made here, with the same format, from cells and a palette; `over` changes the header or the bytes.
local function encode(cells, palette, over)
	over = over or {}
	local C = A().Compat
	local b = { over.version or 2, over.w or 48, over.n or #palette }
	for _, c in ipairs(palette) do
		b[#b + 1] = math.floor(c / 65536) % 256; b[#b + 1] = math.floor(c / 256) % 256; b[#b + 1] = c % 256
	end
	local i, total = 1, #cells
	while i <= total do
		local v, n = cells[i], 1
		while i + n <= total and cells[i + n] == v and n < 255 do n = n + 1 end
		b[#b + 1] = v; b[#b + 1] = n
		i = i + n
	end
	for _, x in ipairs(over.extra or {}) do b[#b + 1] = x end
	local chars = {}
	for k, x in ipairs(b) do chars[k] = string.char(x) end
	local body = table.concat(chars)
	local s = GL().Adler32(body)
	if over.checksum then s = (s + 1) % 4294967296 end
	body = body .. string.char(math.floor(s / 16777216) % 256, math.floor(s / 65536) % 256, math.floor(s / 256) % 256, s % 256)
	return GL().PREFIX .. assert(C.Base64.Encode(assert(C.Compress.DeflateZlib(body))))
end

-- Every cell inside the shield of a w-wide grid set to `fill(x, y)`.
local function shieldCells(fill, w)
	w = w or 48
	local h, cells = GL().Height(w), {}
	for y = 0, h - 1 do
		for x = 0, w - 1 do cells[y * w + x + 1] = GL().Inside(x, y, w, h) and fill(x, y) or 0 end
	end
	return cells
end

local function putLogo(code, author)
	local rec = { id = "logo", author = author or OFF, rev = 1, time = GetServerTime(), v = 1, c = code }
	truthy(GL().ValidRecord(rec), "a valid logo record")
	S():Records("glogo")["logo"] = rec
	return rec
end

local function content()
	return { sub = "Friendly raiders", emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D },
		desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [11] = 1 + 2 },
		newb = true, minL = 20, minI = 0, note = "Be kind", disc = "accord-guild" }
end

local function putProfile(fields)
	local rec = { id = "profile", author = OFF, rev = 3, time = GetServerTime(), on = true, pub = 31,
		first = 1767225600, upd = 1767312000, v = 1 }
	for k, v in pairs(content()) do rec[k] = v end
	for k, v in pairs(fields or {}) do rec[k] = v end
	truthy(GP().ValidRecord(rec))
	S():Records("gprofile")["profile"] = rec
	return rec
end

local function capture()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		out[#out + 1] = { dist = dist, msg = msg, target = opts and opts.target, opts = opts }
		return original(self, dist, msg, opts)
	end
	return out
end

local function ofKind(list, k)
	local out = {}
	for _, e in ipairs(list) do if e.msg.t == "GPROF" and e.msg.k == k then out[#out + 1] = e end end
	return out
end

local function deliver(sender, fields)
	fields.t = "GPROF"
	local text = assert(A().Codec:Encode("GPROF", fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
end

local function wire(msg)
	return assert(A().Codec:Decode(assert(A().Codec:Encode(msg.t, msg))))
end

---------------------------------------------------------------------------------------------------------------------
describe("the code (SPEC-25 §3.8)", function()
	before_boot(inGuild(1))

	it("decodes the converter's codes: size, palette, every cell, the rectangles and the field colour", function()
		for name, f in pairs(fixtures()) do
			local logo, why = GL().Decode(f.code)
			notNil(logo, name .. ": " .. tostring(why))
			eq(logo.w, f.width, name); eq(logo.h, GL().Height(f.width), name)
			deepEq(logo.colors, f.palette, name)
			eq(#logo.cells, logo.w * logo.h, name)
			eq(cellsSum(logo.cells), f.cells, name .. ": every cell")
			eq(#GL().RectsOf(logo.cells, logo.w, logo.h), f.rects, name)
			eq(logo.edge, f.edge, name)
			eq(logo.n, f.colors, name)
			for y = 0, logo.h - 1 do
				for x = 0, logo.w - 1 do
					if not GL().Inside(x, y, logo.w, logo.h) then
						eq(logo.cells[y * logo.w + x + 1], 0, name .. " outside the shield")
					end
				end
			end
			truthy(GL().Print(f.code):match("^%x%x%x%x%x%x%x%x$") ~= nil)
			T.log(("logo %-12s %3dx%-3d %5d characters, %3d colours, %4d rectangles, %4d drawn at 150 (x1), %4d at 150 (x2)")
				:format(name, logo.w, logo.h, #f.code, logo.n, f.rects, #GL().Placed(logo, 150, 1), #GL().Placed(logo, 150, 2)))
		end
		local big = fixtures().photo_max
		truthy(big.width == GL().MAX_W and big.colors == 255 and #big.code <= GL().MAX_CODE, "the largest grid, 255 colours")
		truthy(fixtures().star_center.width == GL().MAX_W)
	end)

	it("ignores spaces and line breaks, and the cleaned code is the same code", function()
		local f = fixtures().star_center
		local broken = "  " .. f.code:sub(1, 40) .. "\n" .. f.code:sub(41, 300) .. " \r\n\t" .. f.code:sub(301) .. "\n"
		eq(GL().Clean(broken), f.code)
		eq(GL().Print(broken), GL().Print(f.code))
		deepEq(GL().Decode(broken).cells, GL().Decode(f.code).cells)
	end)

	it("refuses every malformed code with its reason, and never raises", function()
		local f = fixtures().photo_few
		local logo = GL().Decode(f.code)
		local cells, pal = logo.cells, logo.colors
		local function why(code) local x, w = GL().Decode(code) isNil(x) return w end
		eq(why(nil), "empty"); eq(why(""), "empty"); eq(why("   \n"), "empty"); eq(why(42), "empty")
		eq(why(GL().PREFIX .. string.rep("A", GL().MAX_CODE)), "long")
		eq(why("ACL1:" .. f.code:sub(6)), "prefix", "the first format")
		eq(why("XYZ1:" .. f.code:sub(6)), "prefix")
		eq(why(f.code:sub(6)), "prefix", "without the prefix")
		eq(why(GL().PREFIX .. "abc|def="), "encoding", "a character outside Base64")
		eq(why(GL().PREFIX .. "abcde"), "encoding", "a length that is not a multiple of 4")
		eq(why(GL().PREFIX .. A().Compat.Base64.Encode("not zlib at all")), "encoding")
		eq(why(f.code:sub(1, #f.code - 8) .. "AAAAAAAA"), "encoding", "cut short")
		notNil(GL().Decode(encode(cells, pal)), "the test's own encoder writes a valid code")
		eq(why(encode(cells, pal, { checksum = true })), "checksum")
		eq(why(encode(cells, pal, { version = 3 })), "version")
		eq(why(encode(cells, pal, { w = GL().MIN_W - 1 })), "size")
		eq(why(encode(cells, pal, { w = GL().MAX_W + 1 })), "size")
		eq(why(encode(cells, pal, { w = 47 })), "runs", "another width: the cells do not add up")
		eq(why(encode(cells, pal, { n = 0 })), "palette")
		local bad = {}
		for i, v in ipairs(cells) do bad[i] = v end
		bad[200] = #pal + 1
		eq(why(encode(bad, pal)), "index", "an index past the palette")
		eq(why(encode(cells, pal, { extra = { 1, 1 } })), "runs", "one cell too many")
		local short = {}
		for i = 1, #cells - 1 do short[i] = cells[i] end
		eq(why(encode(short, pal)), "runs", "one cell missing")
		eq(why(encode(cells, pal, { extra = { 1 } })), "runs", "half a run")
		local out = {}
		for i, v in ipairs(cells) do out[i] = v end
		out[1] = 1                                   -- the top left corner is outside the shield
		eq(why(encode(out, pal)), "outside")
		eq(#Mock.errors, 0)
	end)

	it("has a message for every reason in the editor", function()
		for _, w in ipairs({ "empty", "long", "prefix", "encoding", "size", "checksum", "version", "palette", "runs", "index",
			"outside" }) do
			local key = GL().Reason(w)
			truthy(key:match("^GLOGO_BAD_"), w)
			local text = LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)[key]
			truthy(type(text) == "string" and text ~= key, key)
		end
	end)

	it("keeps the payload and the code within their caps, and the longest code fits one message", function()
		eq(GL().MAX_PAYLOAD, 3 + 3 * 255 + 2 * 192 * 259 + 4)
		eq(GL().Height(GL().MAX_W), 259); eq(GL().Height(48), 65)
		local long = GL().PREFIX .. string.rep("A", GL().MAX_CODE - #GL().PREFIX)
		local rec = { id = "logo", author = OFF, rev = 1, time = GetServerTime(), v = 2, c = long }
		truthy(A().Config.EstimateSize(rec) <= GL().BYTES, "a record with the longest code fits " .. A().Config.EstimateSize(rec))
		eq(S().SETS.glogo.maxBytes, GL().BYTES)
		-- the logo travels alone: the answer to an outsider with the longest code is one message within Codec.MAX_DECODED
		notNil(A().Codec:Encode("GPROF", { t = "GPROF", k = "logo", h = "0123abcd", c = long }), "one GPROF logo message")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("drawing the logo", function()
	before_boot(inGuild(1))

	it("draws at most one cell a pixel, snapped to the pixels, within the texture budget", function()
		for _, name in ipairs({ "star_center", "photo_max", "photo_few" }) do
			local logo = GL().Decode(fixtures()[name].code)
			for _, size in ipairs({ 150, 96, 48, 28 }) do
				for _, scale in ipairs({ 1, 1.5, 2 }) do
					local rects, field = GL().Placed(logo, size, scale)
					deepEq(rects, (GL().Placed(logo, size, scale)), "the same every time")
					truthy(#rects > 0 and #rects <= GL().MAX_DRAW, name .. " " .. size .. " x" .. scale .. ": " .. #rects)
					local level = GL().Level(logo, size * GL().BOX[3] * scale)
					truthy(level.w <= math.max(GL().MIN_DRAW, math.floor(size * GL().BOX[3] * scale)) and level.w <= logo.w,
						"never more cells than pixels")
					for _, r in ipairs(rects) do
						truthy(r[1] >= 0 and r[2] >= 0 and r[1] + r[3] <= size + 1e-9 and r[2] + r[4] <= size + 1e-9, "inside")
						for k = 1, 4 do
							local px = r[k] * scale
							truthy(math.abs(px - math.floor(px + 0.5)) < 1e-6, "on the pixel grid")
						end
						for k = 5, 7 do truthy(r[k] >= 0 and r[k] <= 1) end
					end
					deepEq(field, logo.rgb[logo.edge])
				end
			end
		end
		local big = GL().Decode(fixtures().photo_max.code)
		truthy(#GL().RectsOf(big.cells, big.w, big.h) > GL().MAX_DRAW, "the full grid is over the budget")
		truthy(GL().Level(big, 192).w < 192, "so it is drawn coarser")
		local row = GL().Level(big, 28 * GL().BOX[3])
		truthy(row.w <= 18 and #GL().Placed(big, 28, 1) <= row.w * row.h, "a list row draws a small grid")
	end)

	it("draws the logo in the metal frame with pooled textures, and the emblem again without it", function()
		local e = A().Emblem.Create(UIParent, 150, { framed = true })
		local code = fixtures().star_black.code
		local emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D }
		local drawn = e:SetEmblem(emb, "Accord", code)
		eq(drawn.emblem, "logo")
		eq(drawn.logo, #GL().Placed(GL().Decode(code), 150, 1 / A().Theme.PixelSize(e.shield)))
		eq(drawn.frame, "media"); eq(drawn.gloss, "media"); eq(drawn.field, "media")
		local pool = #e.logoTex
		local shown = 0
		for _, t in ipairs(e.logoTex) do if t:IsShown() then shown = shown + 1 end end
		eq(shown, drawn.logo)
		e:SetEmblem(emb, "Accord", code)
		eq(#e.logoTex, pool, "a redraw creates no texture")
		drawn = e:SetEmblem(emb, "Accord", fixtures().photo_few.code)
		eq(#e.logoTex, pool, "a smaller logo reuses the pool")
		drawn = e:SetEmblem(emb, "Accord", nil)
		truthy(drawn.emblem ~= "logo" and drawn.logo == nil, "no logo: the emblem's pieces")
		for _, t in ipairs(e.logoTex) do falsy(t:IsShown()) end
		drawn = e:SetEmblem(emb, "Accord", "ACL2:broken")
		truthy(drawn.emblem ~= "logo", "an invalid code: the emblem")
		local small = A().Emblem.Create(UIParent, 48)
		drawn = small:SetEmblem(nil, "Accord", code)
		eq(drawn.emblem, "logo")
		truthy(drawn.logo <= #GL().Level(GL().Decode(code), 48 * GL().BOX[3] / A().Theme.PixelSize(small.shield)).rects)
		eq(#Mock.errors, 0)
	end)

	it("shows the initial, and no game emblem, where the client has not the file of a piece (G11)", function()
		local P = A().TabardParts
		Mock.MissingFile(A().Assets.Media("emblem_sym_crown"), P.EMBLEM_SHEET.path)
		local e = A().Emblem.Create(UIParent, 96)
		local drawn = e:SetEmblem({ t = 2, e = 1006, gc = 0x1F3A58, ec = 0xE3B43D }, "Accord")
		eq(drawn.emblem, "initial"); eq(e.initial:GetText(), "A")
		eq(drawn.field, "media")
		A().Emblem.gameLoads = nil
		falsy(A().Emblem.GameEmblemsLoad())
		eq(#Mock.errors, 0)
	end)

	it("shows the standard emblem to a viewer who switched custom logos off", function()
		truthy(GL().Shown(), "on by default")
		local e = A().Emblem.Create(UIParent, 96)
		local code = fixtures().star_black.code
		eq(e:SetEmblem(nil, "Accord", code).emblem, "logo")
		local heard
		A().Bus:On("SETTINGS_CHANGED", function(key) heard = key end)
		truthy(A().SettingsModel.SetLook("logos", false))
		eq(heard, "logos")
		falsy(GL().Shown())
		isNil(GL().ForView(code))
		eq(e:SetEmblem(nil, "Accord", code).emblem, "initial", "the neutral shield, not the logo")
		truthy(A().SettingsModel.SetLook("logos", true))
		eq(e:SetEmblem(nil, "Accord", code).emblem, "logo")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the record `glogo` (SPEC-25 §5.1)", function()
	before_boot(inGuild(1))

	it("an officer saves a valid code, a bad one is refused with its reason, and removes it", function()
		local code = fixtures().star_white.code
		isNil(GL():Get())
		local rec, why, bad = GL():Save("nonsense")
		isNil(rec); eq(why, "invalid"); eq(bad, "prefix")
		rec = GL():Save(code .. "\n")
		notNil(rec)
		eq(rec.c, code, "saved without the line break")
		eq(GL():Get(), code)
		local rev = rec.rev
		eq(GL():Save(code).rev, rev, "the same code: nothing written")
		rec = GL():Remove()
		notNil(rec); isNil(rec.c)
		isNil(GL():Get())
		local _, none = GL():Remove()
		eq(none, "none")
		isNil(S():Get("gprofile", "profile"), "the profile record is not touched")
	end)

	it("accepts a valid record from an officer and refuses the others", function()
		local code = fixtures().photo_few.code
		local function rec(over)
			local r = { id = "logo", author = OFF, rev = 1, time = GetServerTime(), v = 1, c = code }
			for k, v in pairs(over or {}) do r[k] = v end
			return r
		end
		eq(S():Receive("glogo", { rec({ zz = 1 }) }, "Boss", "GUILD"), 0, "an unknown field")
		eq(S():Receive("glogo", { rec({ c = "ACL2:AAAA" }) }, "Boss", "GUILD"), 0, "a code that does not decode")
		eq(S():Receive("glogo", { rec({ c = code .. " " }) }, "Boss", "GUILD"), 0, "a code not cleaned")
		eq(S():Receive("glogo", { rec({ id = "other" }) }, "Boss", "GUILD"), 0, "another id")
		eq(S():Receive("glogo", { rec({ author = "Player-1-00000B0B" }) }, "Bob", "GUILD"), 0, "a member's own record")
		eq(S():Receive("glogo", { rec() }, "Boss", "GUILD"), 1)
		eq(GL():Get(), code)
		for i = 2, GL().PER_HOUR do eq(S():Receive("glogo", { rec({ rev = i }) }, "Boss", "GUILD"), 1, i) end
		eq(S():Receive("glogo", { rec({ rev = 99 }) }, "Boss", "GUILD"), 0, "more than PER_HOUR an hour")
	end)
end)

describe("the record `glogo`: a member and the switch", function()
	before_boot(inGuild(3))

	it("a member cannot write it", function()
		local _, why = GL():Save(fixtures().star_black.code)
		eq(why, "authority")
		falsy(GL():CanWrite())
	end)

	it("with `discovery` off the logo is neither written nor read", function()
		A().Features.discovery = false
		local _, why = GL():Save(fixtures().star_black.code)
		eq(why, "off")
		isNil(GL():Get())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the member who answers (SPEC-25 §6.7)", function()
	before_boot(inGuild(3))

	it("carries the logo's fingerprint in data and same, and sends the logo only to whom it answered", function()
		local code = fixtures().star_black.code
		putProfile()
		putLogo(code)
		local sent = capture()
		deliver("Stranger-Far", { k = "ask" })
		local data = wire(ofKind(sent, "data")[1].msg)
		eq(data.lg, GL().Print(code))
		isNil(data.c, "never the code itself in the answer")
		truthy(deliver("Stranger-Far", { k = "lask", h = data.lg }))
		local logo = ofKind(sent, "logo")
		eq(#logo, 1)
		eq(logo[1].target, "Stranger-Far"); eq(logo[1].dist, "WHISPER"); eq(logo[1].opts.ttl, D().LOGO_TTL)
		local msg = wire(logo[1].msg)
		eq(msg.c, code); eq(msg.h, data.lg)
		local bytes = #A().Codec:Encode("GPROF", logo[1].msg)
		T.log(("logo: the answer `logo` with the star is %d B encoded, %d pieces of %d B"):format(bytes,
			math.ceil(bytes / A().Transport.WIRE_LIMIT), A().Transport.WIRE_LIMIT))
		truthy(bytes <= GL().MAX_CODE + 200)
		local most = #A().Codec:Encode("GPROF", { t = "GPROF", k = "logo", h = data.lg, c = fixtures().photo_max.code })
		T.log(("logo: the answer with the 192x259 photo of 255 colours is %d B encoded, %d pieces"):format(most,
			math.ceil(most / A().Transport.WIRE_LIMIT)))
		deliver("Stranger-Far", { k = "lask", h = data.lg })
		eq(#ofKind(sent, "logo"), 1, "once per sender in 10 minutes")
		deliver("Other-Far", { k = "lask", h = data.lg })
		eq(#ofKind(sent, "logo"), 1, "never to a sender it did not answer")
		deliver("Third-Far", { k = "ask", h = data.h })
		deliver("Third-Far", { k = "lask", h = "00000000" })
		eq(#ofKind(sent, "logo"), 1, "never another logo than the one asked")
		Mock.Advance(61)
		deliver("Third-Far", { k = "lask", h = data.lg })
		eq(#ofKind(sent, "logo"), 1, "only within a minute of the answer")
		eq(#Mock.errors, 0)
	end)

	it("no logo, or the profile not published: no fingerprint and no logo", function()
		putProfile()
		local sent = capture()
		deliver("Stranger-Far", { k = "ask" })
		isNil(wire(ofKind(sent, "data")[1].msg).lg)
		putProfile({ on = false })
		putLogo(fixtures().star_black.code)
		deliver("Other-Far", { k = "ask" })
		eq(#ofKind(sent, "none"), 1)
		deliver("Other-Far", { k = "lask", h = GL().Print(fixtures().star_black.code) })
		eq(#ofKind(sent, "logo"), 0)
	end)

	it("at most LOGO_LIMIT logos an hour", function()
		local code = fixtures().photo_few.code
		putProfile()
		putLogo(code)
		local sent = capture()
		local lg = GL().Print(code)
		for i = 1, D().LOGO_LIMIT[1] + 3 do
			deliver("Asker" .. i .. "-Far", { k = "ask" })
			deliver("Asker" .. i .. "-Far", { k = "lask", h = lg })
		end
		eq(#ofKind(sent, "logo"), D().LOGO_LIMIT[1])
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the player outside the guild (SPEC-25 §6.7)", function()
	before_boot(outsider)

	local function dataAnswer(over)
		local p = { sub = "Friendly raiders", desc = "We raid twice a week and help everyone level.", lang1 = 5, pace = 2,
			tags = { 1 }, rec = 1, first = 1767225600, upd = 1767312000, v = 1 }
		local msg = { k = "data", g = "Accord", f = "Horde", p = p, at = 1767312000 }
		for k, v in pairs(over or {}) do msg[k] = v end
		return msg
	end

	it("asks for the logo it does not hold, checks it and keeps it with the copy", function()
		local code = fixtures().star_black.code
		local lg = GL().Print(code)
		local sent = capture()
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", dataAnswer({ lg = lg }))
		local ask = ofKind(sent, "lask")
		eq(#ask, 1); eq(ask[1].msg.h, lg); eq(ask[1].target, "Bob-Stone"); truthy(ask[1].opts.guildless)
		deliver("Bob-Stone", { k = "logo", h = lg, c = fixtures().photo_few.code })
		isNil(D():Held("Accord").lc, "another code than the fingerprint asked")
		deliver("Eve-Stone", { k = "logo", h = lg, c = code })
		isNil(D():Held("Accord").lc, "from another player")
		deliver("Bob-Stone", { k = "logo", h = lg, c = code })
		local held = D():Held("Accord")
		eq(held.lc, code); eq(held.lh, lg)
		-- the list and the page draw it
		local rows = A().DiscoverModel.Rows(A().Discovered:List(), { now = GetServerTime() })
		eq(rows[1].logo, code)
		eq(#Mock.errors, 0)
	end)

	it("keeps the logo it holds when the fingerprint is the same, and drops it when the guild has none", function()
		local code = fixtures().star_black.code
		local lg = GL().Print(code)
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", dataAnswer({ lg = lg }))
		deliver("Bob-Stone", { k = "logo", h = lg, c = code })
		Mock.Advance(601)
		local sent = capture()
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", { k = "same", h = D():Held("Accord").h, lg = lg })
		eq(#ofKind(sent, "lask"), 0, "held already: not asked again")
		eq(D():Held("Accord").lc, code)
		Mock.Advance(601)
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", dataAnswer())
		isNil(D():Held("Accord").lc, "an answer without `lg`: the guild has no logo now")
	end)

	it("a late logo is dropped, and a viewer with logos off does not ask", function()
		local code = fixtures().star_black.code
		local lg = GL().Print(code)
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", dataAnswer({ lg = lg }))
		Mock.Advance(31)
		deliver("Bob-Stone", { k = "logo", h = lg, c = code })
		isNil(D():Held("Accord").lc, "late")
		Mock.Advance(601)
		truthy(A().SettingsModel.SetLook("logos", false))
		local sent = capture()
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", dataAnswer({ lg = lg, p = { sub = "Changed", desc = "We raid twice a week and help everyone.",
			lang1 = 5, pace = 2, tags = { 1 }, rec = 1, first = 1767225600, upd = 1767312001, v = 1 } }))
		eq(#ofKind(sent, "lask"), 0)
	end)

	it("keeps the logo in the Discovered file only as a plausible code", function()
		local code = fixtures().photo_few.code
		local clean = A().Discovered.Clean({ g = "Accord", f = "Horde", p = { sub = "x", v = 1 }, lc = code, got = 1 })
		eq(clean.lc, code); eq(clean.lh, GL().Print(code))
		clean = A().Discovered.Clean({ g = "Accord", f = "Horde", p = { sub = "x", v = 1 }, lc = "<script>", got = 1 })
		isNil(clean.lc); isNil(clean.lh)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("older clients (Q257)", function()
	before_boot(inGuild(3))

	it("an answer with `lg` still decodes with the GPROF schema, and `lask` alone is a kind they drop", function()
		putProfile()
		putLogo(fixtures().star_black.code)
		local sent = capture()
		deliver("Stranger-Far", { k = "ask" })
		local m = wire(ofKind(sent, "data")[1].msg)
		-- what a client up to 0.23 reads: the closed list of the profile; `lg` is a field it never looks at
		local p = D().CleanProfile(m.p)
		notNil(p)
		isNil(p.lg)
		-- the logo never enters the profile record or its fingerprint: an old member's answer stays the same
		eq(m.h, GP().Print(GP().Public(S():Get("gprofile", "profile"))))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the logo between clients", function()
	it("reaches the members inside the guild and an outsider who asks, inside the traffic limits", function()
		local function roster(i)
			local list = {}
			for j = 1, 2 do
				if j ~= i then list[#list + 1] = { name = Sim.nameOf(j), guid = Sim.guidOf(j), rank = j == 1 and 1 or 3 } end
			end
			return list
		end
		local sim = Sim.new{ clients = 3, officers = { 1 }, latency = { 0.05, 0.2 }, seed = 43,
			setup = function(Mk, i)
				Mk.features = { discovery = true }
				if i == 3 then Mk.guild.Leave()
				else Mk.guild.Set{ name = "Sim Guild", myRank = i == 1 and 1 or 3, officerRanks = 1, members = roster(i) } end
			end }
		sim:advance(200)
		local a1, a2, a3 = sim:client(1):addon(), sim:client(2):addon(), sim:client(3):addon()
		local code = fixtures().star_black.code
		notNil(a1.GuildProfile:Commit(content(), nil, { pub = 31, on = true }))
		sim:advance(60)
		sim:resetStats()
		notNil(a1.GuildLogo:Save(code), "the officer saves the logo")
		sim:advance(60)
		local inside = sim:stats()
		eq(a2.GuildLogo:Get(), code, "synced to the member")
		T.log(("logo: saving the star sent %d B in %d messages inside the guild (GUILD %d B, WHISPER %d B)"):format(
			inside.sent.bytes, inside.sent.msgs, inside.byDist.GUILD.bytes, inside.byDist.WHISPER.bytes))
		truthy(inside.sent.bytes <= 4 * 1024, "one logo inside the guild " .. inside.sent.bytes)
		sim:resetStats()
		local req = a3.Discovery:Ask({ name = Sim.nameOf(2) })
		notNil(req)
		sim:advance(15)
		local held = a3.Discovery:Held("Sim Guild")
		notNil(held)
		eq(held.lc, code, "the outsider got the logo")
		isNil(a3.Store:Get("glogo", "logo"), "nothing enters the outsider's store")
		local out = sim:stats()
		T.log(("logo: an outsider's request with the logo moved %d B in %d messages (WHISPER %d B)"):format(out.sent.bytes,
			out.sent.msgs, out.byDist.WHISPER.bytes))
		truthy(out.byDist.WHISPER.bytes <= 8 * 1024, "the profile and the logo " .. out.byDist.WHISPER.bytes)
		eq(#Mock.errors, 0)
	end)
end)
