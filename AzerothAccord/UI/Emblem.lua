-- Emblem: the guild emblem on screen and the guild tabard as the game gives it (M20.3; SPEC-25 §3.5). Lua 5.1.
-- Adapted from Azeroth Guild Finder (UI/Emblem.lua, its SPEC-08 §2 and ADR 0007), same owner, GPL-3.0 (ADR 0018). Guild
-- Finder's gloss and metal frame (its Albion look) are not ported: the shield sits in Accord's container (ui-style §9.3),
-- a rounded square in the theme's colours, so it reads in the three themes.
--
--   Emblem.Create(parent, size [, opts])  a `size` point frame (48, 64, 96 and 150 are the sizes it is drawn for); opts:
--                                          bare (no container: the designer's tiles), framed (Guild Finder's gloss
--                                          and metal frame, no container: the guild page, M20.7)
--       e:SetEmblem(emb, name [, logo])   draws a profile's emblem (nil or invalid: the neutral shield with the initial);
--                                         `logo` (the guild's custom logo, #401: a code of Data/GuildLogo.lua) is drawn
--                                         instead of the tabard's pieces when it is valid and the viewer shows logos
--       e.drawn                           what each layer shows now: { field = "media", border = "file" | "media",
--                                         emblem = "file" | "path" | "media" | "initial" | "logo", logo = textures }
--                                         (tests, /accord debug)
--   The logo is one texture of one colour per rectangle (GuildLogo.Placed: the runs of a row joined with the same runs
--   below, never more cells than the shield has physical pixels and at most GuildLogo.MAX_DRAW textures), snapped to
--   the pixels of this frame, from a pool kept with the frame.
--   Emblem.ReadTabard([noWait])           -> emb (t = 1) | nil, state: "ok" | "noguild" | "pending" (the client has not
--                                         sent the tabard yet: wait for GUILDTABARD_UPDATE) | "none" (no tabard)
--   Emblem.GameEmblemsLoad()              whether this client draws the game's emblem sheet (else only the addon's symbols)
--   Emblem.Available()                    the emblem indices the designer offers on this client
--   Emblem.ApplyPiece(texture, piece)     one piece of TabardParts on a texture: true, or false when the client cannot load it
-- Bus: TABARD_UPDATED() when GUILDTABARD_UPDATE (or a change of guild) may have changed what ReadTabard answers.
-- The layers, their sizes and colours come from Data/Emblems.lua (Emblems.Layers, pure and tested): the same emblem looks
-- the same on every client. Nothing here ever changes the real tabard.
local ADDON_NAME, ns = ...
ns = ns or {}
local Emblem = {}
ns.Emblem, ns.modules = Emblem, ns.modules or {}
ns.modules.Emblem = Emblem

local Theme, Assets = ns.Theme, ns.Assets
local type, ipairs, pairs, pcall, floor = type, ipairs, pairs, pcall, math.floor

local function Emblems() return ns.Emblems end
local function Logo() return ns.GuildLogo end
local function Parts() return ns.TabardParts end

Emblem.TABARD_WAIT = 10       -- seconds after the first look before "pending" becomes "none" without a GUILDTABARD_UPDATE
Emblem.INSET = 0.08           -- the shield inside its container, as a share of the size at each side

---------------------------------------------------------------------------------------------------------------------
-- One piece on a texture
---------------------------------------------------------------------------------------------------------------------
local function setTexture(tex, value)
	if value == nil then return false end
	local ok = pcall(tex.SetTexture, tex, value)
	return ok and tex:GetTexture() ~= nil   -- SetTexture answers true for a file that is not there (G11)
end

-- piece = { media = key } | { file = fileID } | { path = "...", coords = { l, r, t, b } }. Returns true and the kind used.
function Emblem.ApplyPiece(tex, piece)
	if type(piece) ~= "table" then return false end
	local ok, kind
	if piece.file then ok, kind = setTexture(tex, piece.file), "file"
	elseif piece.path then ok, kind = setTexture(tex, piece.path), "path"
	elseif piece.media then ok, kind = setTexture(tex, Assets.Media(piece.media)), "media"
	else return false end
	local c = piece.coords
	if ok and c then tex:SetTexCoord(c[1], c[2], c[3], c[4]) else tex:SetTexCoord(0, 1, 0, 1) end
	return ok, kind
end

-- Whether the game's emblem sheet loads in this client (asked once).
function Emblem.GameEmblemsLoad()
	if Emblem.gameLoads == nil then
		local probe = Emblem.probeFrame or CreateFrame("Frame")
		Emblem.probeFrame = probe
		local tex = probe:CreateTexture(nil, "ARTWORK")
		Emblem.gameLoads = Emblem.ApplyPiece(tex, Parts().Emblem(0)) and true or false
	end
	return Emblem.gameLoads
end

function Emblem.Available() return Parts().EmblemList(Emblem.GameEmblemsLoad()) end

---------------------------------------------------------------------------------------------------------------------
-- The emblem frame
---------------------------------------------------------------------------------------------------------------------
local LAYER = { field = { "ARTWORK", 0 }, border = { "ARTWORK", 1 }, emblem = { "ARTWORK", 2 }, gloss = { "OVERLAY", 0 },
	frame = { "OVERLAY", 1 } }

local function place(region, frame, rect, at)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", frame.shield, "TOPLEFT", rect[1], -rect[2])
	region:SetSize(rect[3], rect[4])
end

local function showInitial(frame, layer)
	local fs = frame.initial
	place(fs, frame, layer.rect)
	local font = Assets.fonts and Assets.fonts.display and Assets.fonts.display.path
	local px = floor(layer.fontPx or 16)
	if px < 8 then px = 8 end
	if not (font and fs:SetFont(font, px, "OUTLINE")) then fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", px, "OUTLINE") end
	local c = layer.color
	fs:SetTextColor(c[1], c[2], c[3], 1)
	fs:SetText(layer.text)
	fs:Show()
	frame.drawn.emblem = "initial"
end

local function texFor(frame, id)
	local tex = frame.tex[id]
	if not tex then
		local spec = LAYER[id] or { "ARTWORK", 0 }
		tex = frame.shield:CreateTexture(nil, spec[1], nil, spec[2])
		frame.tex[id] = tex
	end
	return tex
end

local Methods = {}

-- The custom logo's textures (#401): taken from the frame's pool, created only when the pool is short.
local function hideLogo(frame)
	for _, tex in ipairs(frame.logoTex) do tex:Hide() end
end

-- Physical pixels in one UI unit of the shield (the logo is drawn at most one cell a pixel, snapped to them).
local function pixelScale(frame)
	local Theme = ns.Theme
	local ok, unit = pcall(function() return Theme and Theme.PixelSize and Theme.PixelSize(frame.shield) end)
	if ok and type(unit) == "number" and unit > 0 and unit == unit then return 1 / unit end
	return 1
end

local function drawLogo(frame, spec, logo)
	local rects, field = Logo().Placed(logo, frame.shieldSize, pixelScale(frame))
	for _, layer in ipairs(spec.layers) do
		if layer.id == "field" or layer.id == "gloss" or layer.id == "frame" then
			local tex = texFor(frame, layer.id)
			if Emblem.ApplyPiece(tex, layer) then
				place(tex, frame, layer.rect)
				-- the logo's own colour under it (data of the code, the same on every client), not the theme's  theme-ok
				local c = layer.id == "field" and (field or layer.color) or nil
				if c then tex:SetVertexColor(c[1], c[2], c[3], 1) else tex:SetVertexColor(1, 1, 1, 1) end   -- theme-ok
				tex:Show()
				frame.drawn[layer.id] = "media"
			end
		end
	end
	local pool = frame.logoTex
	for i, r in ipairs(rects) do
		local tex = pool[i]
		if not tex then
			tex = frame.shield:CreateTexture(nil, "ARTWORK", nil, 2)
			pool[i] = tex
		end
		tex:ClearAllPoints()
		tex:SetPoint("TOPLEFT", frame.shield, "TOPLEFT", r[1], -r[2])
		tex:SetSize(r[3], r[4])
		tex:SetColorTexture(r[5], r[6], r[7], 1)   -- the logo's pixel colours (data, not the theme's)  theme-ok
		tex:Show()
	end
	frame.drawn.emblem, frame.drawn.logo = "logo", #rects
	return frame.drawn
end

-- Draws `emb` for the guild `name` (or the custom `logo`). Safe with any input: an invalid emblem is the neutral shield
-- with the initial; an invalid logo, or a viewer who switched logos off, draws the emblem.
function Methods:SetEmblem(emb, name, logo)
	local custom = Logo() and logo ~= nil and Logo().ForView(logo) or nil
	local spec = Emblems().Layers(not custom and emb or nil, self.shieldSize, name, self.framed)
	self.spec, self.drawn = spec, {}
	for _, tex in pairs(self.tex) do tex:Hide() end
	self.initial:Hide()
	hideLogo(self)
	if custom then return drawLogo(self, spec, custom) end
	for _, layer in ipairs(spec.layers) do
		if layer.id == "initial" then
			showInitial(self, layer)
		elseif LAYER[layer.id] then
			local tex = texFor(self, layer.id)
			local ok, kind = Emblem.ApplyPiece(tex, layer)
			if not ok and layer.fallback then
				if layer.fallback.id == "initial" then
					showInitial(self, layer.fallback)
				else
					ok, kind = Emblem.ApplyPiece(tex, layer.fallback)
				end
			end
			if ok then
				place(tex, self, layer.rect)
				local c = layer.color
				-- the emblem's own colours (data of the profile, the same on every client), not the theme's  theme-ok
				if c then tex:SetVertexColor(c[1], c[2], c[3], 1) else tex:SetVertexColor(1, 1, 1, 1) end   -- theme-ok
				tex:Show()
				self.drawn[layer.id] = kind
			end
		end
	end
	return self.drawn
end

function Emblem.Create(parent, size, opts)
	opts = opts or {}
	size = size or 64
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.emblemSize = size
	f.tex, f.drawn, f.logoTex = {}, {}, {}
	f.framed = opts.framed == true
	local inset = (opts.bare or f.framed) and 0 or floor(size * Emblem.INSET + 0.5)
	if not (opts.bare or f.framed) then
		-- Accord's container (ui-style §9.3): a rounded square in surface-2 with the theme's outline
		local radius = size >= 96 and "rr_fill_12" or "rr_fill_8"
		f.fill = Theme.Slice(f, radius, "surface-2", "BACKGROUND")
		f.fill:SetAllPoints(f)
		f.ring = Theme.Slice(f, (radius:gsub("fill", "ring")), "outline", "BORDER")
		f.ring:SetAllPoints(f)
	end
	f.shield = CreateFrame("Frame", nil, f)
	f.shield:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
	f.shieldSize = size - 2 * inset
	f.shield:SetSize(f.shieldSize, f.shieldSize)
	f.initial = f.shield:CreateFontString(nil, "ARTWORK")
	f.initial:SetJustifyH("CENTER")
	f.initial:Hide()
	for id in pairs(LAYER) do if f.framed or (id ~= "gloss" and id ~= "frame") then texFor(f, id) end end   -- every texture now: a redraw creates nothing
	for k, fn in pairs(Methods) do f[k] = fn end
	f:SetEmblem(nil, nil)
	return f
end

---------------------------------------------------------------------------------------------------------------------
-- The guild tabard
---------------------------------------------------------------------------------------------------------------------
-- Reads the guild tabard now (see the header for the states). A first "pending" starts the wait: after TABARD_WAIT
-- seconds without a GUILDTABARD_UPDATE the answer becomes "none". `noWait`: only look.
function Emblem.ReadTabard(noWait)
	local G = ns.Compat.Guild
	if not G.InGuild() then return nil, "noguild" end
	local emb = Emblems().FromTabardInfo(G.TabardInfo("player"))
	if emb then return emb, "ok" end
	if Emblem.tabardHeard or Emblem.tabardWaited then return nil, "none" end
	if not Emblem.tabardTimer and not noWait then
		local gen = (Emblem.tabardGen or 0) + 1
		Emblem.tabardGen, Emblem.tabardTimer = gen, true
		ns.Compat.After(Emblem.TABARD_WAIT, function()
			if Emblem.tabardGen ~= gen then return end
			Emblem.tabardWaited, Emblem.tabardTimer = true, nil
			if ns.Bus then ns.Bus:Emit("TABARD_UPDATED") end
		end)
	end
	return nil, "pending"
end

function Emblem.OnTabardEvent(event)
	if event == "PLAYER_GUILD_UPDATE" then
		-- another guild (or none): what was heard about the old tabard does not count any more
		Emblem.tabardHeard, Emblem.tabardWaited, Emblem.tabardTimer = nil, nil, nil
		Emblem.tabardGen = (Emblem.tabardGen or 0) + 1
	else
		Emblem.tabardHeard = true
	end
	if ns.Bus then ns.Bus:Emit("TABARD_UPDATED") end
end

function Emblem.DebugLines()
	local P = Parts()
	local _, state = Emblem.ReadTabard(true)
	Emblem.GameEmblemsLoad()
	return { ("Emblems: catalogue %s, %d game emblems (sheet %s), %d own symbols, %d border styles; tabard %s"):format(
		P.PROVISIONAL and "provisional" or ("verified " .. tostring(P.VERIFIED)), P.EMBLEM_COUNT,
		Emblem.gameLoads and "loads" or "missing", P.OWN_COUNT, P.BORDER_COUNT, tostring(state)) }
end

if ns.addon and CreateFrame then
	ns.addon.Emblem = Emblem
	local events = CreateFrame("Frame")
	events:RegisterEvent("GUILDTABARD_UPDATE")
	events:RegisterEvent("PLAYER_GUILD_UPDATE")
	events:SetScript("OnEvent", function(_, event) Emblem.OnTabardEvent(event) end)
	Emblem.events = events
end
