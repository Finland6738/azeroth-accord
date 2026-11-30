-- WowheadLink: a talent-calculator link an officer pastes, read as text into Accord's own build (M18.9; SPEC-24 §6;
-- SPEC-10 Q113, R45). Lua 5.1.
--
-- Owner's decision 4 (2026-11-30): an officer pastes a link of the site's talent calculator for WoW Forever and Accord
-- makes a build of it. The link is only text: Accord never opens it, never contacts the site (it could not), never uses
-- any of the site's data, and never keeps it (no record, no local data, no history, no debug line: SPEC-24 §6.2,
-- BKT-04). What is read, by the reading of SPEC-24 §6.1 (the format is not documented, R45):
--   * `talent-calc/<class>/<build>` anywhere in the text, spaces removed; the domain and the path before it do not
--     count. <class> is the class's English name in lower case and gives the token;
--   * from <build>, what follows the first "/" or "_" and the letters at its start are not read (`skipped`: the order of
--     the points and the site's settings);
--   * what remains is `<tree 1>-<tree 2>-<tree 3>`: one digit per talent, in the order of rows then columns of the tree
--     (the positions of Data/TalentCode.lua), the zeros at the end left out, the trees in the game's order.
-- Each digit goes on the talent at the same position of the client's trees (Data/TalentShape.lua).
--
--   WowheadLink.Read(text)    { cls, trees = { { [position] = rank } x3 }, digits = { n1, n2, n3 }, skipped }, or nil
--                             and "link" (not a talent-calculator link of a known class, or the ranks cannot be read)
--   WowheadLink.Import(text)  { code, cls, read (Builds.Read of the code), skipped }, or nil and why: "link", "shape"
--                             (the game does not give the trees of the class), "talents" (a tree has more digits than
--                             talents), "rank" (a rank above the talent's maximum), "points" (more than 51)
-- No switch, no local data, no Bus event. Never changes a talent (SPEC-19 §8.6).
local ADDON_NAME, ns = ...
ns = ns or {}
local Link = {}
ns.WowheadLink, ns.modules = Link, ns.modules or {}
ns.modules.WowheadLink = Link

local type, tonumber, pairs = type, tonumber, pairs

Link.MAX_TEXT = 512      -- a longer paste is not a link
Link.MARK = "talent%-calc/"

-- The text the officer pasted, read; nil and "link".
function Link.Read(text)
	if type(text) ~= "string" or #text > Link.MAX_TEXT then return nil, "link" end
	text = text:gsub("%s", ""):lower()
	local _, stop = text:find(Link.MARK)
	if not stop then return nil, "link" end
	local name, rest = text:sub(stop + 1):match("^(%a+)/?(.*)$")
	if not name then return nil, "link" end
	local cls = name:upper()
	if not (ns.Specs and ns.Specs.Known(cls)) then return nil, "link" end
	-- the build: up to the first "/", "?" or "#"; after "_" the site's settings
	local build, after = rest:match("^([^/?#]*)(.*)$")
	local skipped = after ~= ""
	local cut = build:find("_", 1, true)
	if cut then
		skipped = true
		build = build:sub(1, cut - 1)
	end
	local letters, ranks = build:match("^(%a*)(.*)$")
	if letters ~= "" then skipped = true end
	if not ranks:find("^[%d%-]*$") then return nil, "link" end
	local parts, n = {}, 0
	for part in (ranks .. "-"):gmatch("([^%-]*)%-") do
		n = n + 1
		parts[n] = part
	end
	if n > ns.TalentCode.TREES then return nil, "link" end
	local out = { cls = cls, trees = {}, digits = {}, skipped = skipped }
	for t = 1, ns.TalentCode.TREES do
		local part = parts[t] or ""
		out.trees[t], out.digits[t] = {}, #part
		for i = 1, #part do
			local rank = tonumber(part:sub(i, i))
			if rank > 0 then out.trees[t][i] = rank end
		end
	end
	return out
end

-- The link made into an Accord code, checked against the client's trees.
function Link.Import(text)
	local link, why = Link.Read(text)
	if not link then return nil, why end
	local shape = ns.TalentShape and ns.TalentShape.Of(link.cls)
	if not shape then return nil, "shape" end
	local total = 0
	for t = 1, ns.TalentCode.TREES do
		local tree = shape.trees[t] or {}
		if link.digits[t] > #tree then return nil, "talents" end
		for pos, rank in pairs(link.trees[t]) do
			if rank > tree[pos].max then return nil, "rank" end
			total = total + rank
		end
	end
	if total > ns.TalentCode.MAX_POINTS then return nil, "points" end
	local code = ns.TalentCode.Encode(link.cls, shape.print, link.trees)
	if not code then return nil, "link" end
	return { code = code, cls = link.cls, read = ns.Builds.Read(code), skipped = link.skipped }
end

if ns.addon then ns.addon.WowheadLink = Link end
