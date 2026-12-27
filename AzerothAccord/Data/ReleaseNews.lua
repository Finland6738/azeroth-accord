-- ReleaseNews: the news of each release, for the window that opens once after an update (issue #753, SPEC-04 §11). Lua 5.1.
-- The data and its model; the window is UI/ReleaseNewsWindow.lua and the decision "is it due now" is Updates:WhatsNew
-- (Data/Updates.lua). Nothing runs here: the file is read at login with the locale tables, and that is all.
--
-- * RELEASES, newest first: { version = "X.Y.Z", items = { { icon, title, text, open?, name? }, ... } }. A release has one to
--   five pieces (four before SPEC-10 Q334); an entry with none says that the release has nothing to tell a player
--   (tools/release_notes.py is satisfied and no window opens). `title` and `text` are locale keys, RN_V<version without dots>_<ID>_T and
--   RN_V<...>_<ID>, written in all 25 tables in the same pull request. A title is at most 34 characters in English (38 in
--   the other languages), a line at most 100 (135): the window shows a line in two lines at most. `icon` is the icon of what
--   the news talk about (docs/specs/ui-icons.md, never a new one). `open` is the key of a page ("view" or "view:page"), `name`
--   the locale key of its name for the tooltip "Open <name>": a piece with `open` has a button that opens the page.
-- * Three releases stay in the addon (KEEP): the running one and the two before. Older news are in CHANGELOG.md, the only
--   place that has them: the addon cannot reach the internet. docs/RELEASING.md says how to add one.
-- * A release is due when it is newer than account.seenVersion and not newer than the release that runs (a `+dev` build
--   counts as its tag, SPEC-04 §8.3). By hand, from the Info page, the window shows every kept release, whatever was seen.
--
--   ReleaseNews.Releases()          the kept releases that have pieces, newest first (the order of the pages)
--   ReleaseNews.Due(seen, running)  the ones due: version numbers (Updates.Number) in, releases out
--   ReleaseNews.Newest()            the first kept release that has pieces (the Info page lists its titles), or nil
local ADDON_NAME, ns = ...
ns = ns or {}
local ReleaseNews = {}
ns.ReleaseNews, ns.modules = ReleaseNews, ns.modules or {}
ns.modules.ReleaseNews = ReleaseNews
if ns.addon then ns.addon.ReleaseNews = ReleaseNews end   -- also reachable from tests

local ipairs = ipairs

ReleaseNews.KEEP = 3        -- releases kept in the data
ReleaseNews.MAX_ITEMS = 5   -- pieces of news on a page
ReleaseNews.MAX_TITLE, ReleaseNews.MAX_TEXT = 34, 100               -- English (SPEC-04 §11.2)
ReleaseNews.MAX_TITLE_OTHER, ReleaseNews.MAX_TEXT_OTHER = 38, 135   -- the other eight languages

-- locale-key: RN_V1001_PRICE_T RN_V1001_PRICE RN_V1001_LEFT_T RN_V1001_LEFT
-- locale-key: RN_V1000_ENGINE_T RN_V1000_ENGINE RN_V1000_MENU_T RN_V1000_MENU RN_V1000_EVENTS_T RN_V1000_EVENTS RN_V1000_AVAIL_T RN_V1000_AVAIL RN_V1000_NARROW_T RN_V1000_NARROW
-- locale-key: RN_V0300_DOT_T RN_V0300_DOT RN_V0300_INPUT_T RN_V0300_INPUT RN_V0300_ENGINE_T RN_V0300_ENGINE RN_V0300_NEXT_T RN_V0300_NEXT
ReleaseNews.RELEASES = {
	{ version = "1.0.1", items = {
		{ icon = "storefront", title = "RN_V1001_PRICE_T", text = "RN_V1001_PRICE", open = "market", name = "VIEW_MARKET" },
		{ icon = "person_off", title = "RN_V1001_LEFT_T", text = "RN_V1001_LEFT" },
	} },
	{ version = "1.0.0", items = {
		{ icon = "upload", title = "RN_V1000_ENGINE_T", text = "RN_V1000_ENGINE" },
		{ icon = "tune", title = "RN_V1000_MENU_T", text = "RN_V1000_MENU", open = "settings:settings", name = "NAV_SETTINGS" },
		{ icon = "calendar_month", title = "RN_V1000_EVENTS_T", text = "RN_V1000_EVENTS", open = "groups", name = "NAV_GROUPS" },
		{ icon = "schedule", title = "RN_V1000_AVAIL_T", text = "RN_V1000_AVAIL", open = "availability", name = "VIEW_AVAILABILITY" },
		{ icon = "list_alt", title = "RN_V1000_NARROW_T", text = "RN_V1000_NARROW", open = "professions", name = "PAGE_RECIPES" },
	} },
	{ version = "0.30.0", items = {
		{ icon = "fiber_manual_record", title = "RN_V0300_DOT_T", text = "RN_V0300_DOT", open = "roster", name = "VIEW_ROSTER" },
		{ icon = "sports_esports", title = "RN_V0300_INPUT_T", text = "RN_V0300_INPUT", open = "roster", name = "VIEW_ROSTER" },
		{ icon = "info", title = "RN_V0300_ENGINE_T", text = "RN_V0300_ENGINE" },
		{ icon = "groups", title = "RN_V0300_NEXT_T", text = "RN_V0300_NEXT" },
	} },
}

local function number(version) return ns.Updates and ns.Updates.Number(version) or nil end

-- The kept releases that have something to show, newest first.
function ReleaseNews.Releases()
	local out = {}
	for i, release in ipairs(ReleaseNews.RELEASES) do
		if i > ReleaseNews.KEEP then break end
		if #release.items > 0 then out[#out + 1] = release end
	end
	return out
end

function ReleaseNews.Newest()
	return ReleaseNews.Releases()[1]
end

-- The releases newer than `seen` (a version number, 0 for none) and not newer than `running`, newest first.
function ReleaseNews.Due(seen, running)
	local out = {}
	if type(seen) ~= "number" or type(running) ~= "number" then return out end
	for _, release in ipairs(ReleaseNews.Releases()) do
		local n = number(release.version)
		if n and n > seen and n <= running then out[#out + 1] = release end
	end
	return out
end
