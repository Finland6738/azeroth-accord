-- The news of the releases (issue #753, SPEC-04 §11.2): Data/ReleaseNews.lua and its model. The shape of the data, its words
-- in the 25 tables, and which releases are due. The window is Tests/test_release_news_window.lua.
local function A() return AzerothAccord end
local function R() return AzerothAccord.ReleaseNews end

local CODES = { "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "ukUA", "elGR", "viVN", "idID", "jaJP",
	"plPL", "csCZ", "roRO", "huHU", "trTR", "nlNL", "svSE", "daDK", "nbNO", "fiFI" }

-- The plain table of strings of one locale file (as Tests/test_locales.lua reads it).
local cache = {}
local function loadLocale(code)
	if cache[code] then return cache[code] end
	local tbl = {}
	local ns = { Locales = { Register = function(_, _, fn) fn(tbl) end } }
	local env = { LibStub = function() return { NewLocale = function() return tbl end } end }
	local chunk = assert(loadstring(Mock.ReadSource("AzerothAccord/Locale/" .. code .. ".lua"), "@Locale/" .. code .. ".lua"))
	setfenv(chunk, env)
	chunk("AzerothAccord", ns)
	cache[code] = tbl
	return tbl
end

-- The characters of a UTF-8 text.
local function chars(s)
	local n = 0
	for _ in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
	return n
end

local function number(version) return A().Updates.Number(version) end

describe("the data of the news", function()
	before_boot(function() Mock.guild.Set{ name = "Accord", myRank = 3 } end)

	it("keeps at most three releases, newest first, one to five pieces each, and says the newest first", function()
		local releases = R().RELEASES
		truthy(#releases >= 1 and #releases <= R().KEEP, "three releases at most")
		local last
		for _, release in ipairs(releases) do
			local n = number(release.version)
			notNil(n, release.version .. " is a release number")
			if last then truthy(n < last, "newest first, no release twice") end
			last = n
			truthy(#release.items <= R().MAX_ITEMS, release.version .. ": five pieces at most")
		end
		eq(R().KEEP, 3)
		eq(R().MAX_ITEMS, 5, "four until the owner's answer to Q334")
	end)

	it("has three pieces for 1.0.4, the scan first, and a page to open for the schedule only", function()
		local first = R().RELEASES[1]
		eq(first.version, "1.0.4")
		local en = loadLocale("enUS")
		local titles = {}
		for _, item in ipairs(first.items) do titles[#titles + 1] = en[item.title] end
		deepEq(titles, { "The scan shows its progress", "Schedule opens on all events", "Raid is hidden, Search all is gone" })
		isNil(first.items[1].open, "it is seen at the auction house: no button")
		eq(first.items[2].open, "schedule")
		isNil(first.items[3].open, "nothing to look at: no button")
	end)

	it("has two pieces for 1.0.3, the deposits and the time together, each with the page it opens", function()
		local second = R().RELEASES[2]
		eq(second.version, "1.0.3")
		local en = loadLocale("enUS")
		local titles = {}
		for _, item in ipairs(second.items) do titles[#titles + 1] = en[item.title] end
		deepEq(titles, { "Deposits need a second look", "Time together, confirmed" })
		eq(second.items[1].open, "bank")
		eq(second.items[2].open, "partners")
	end)

	it("has one piece for 1.0.2, the look of the menus, with no page to open, and nothing older", function()
		local third = R().RELEASES[3]
		eq(third.version, "1.0.2")
		eq(#third.items, 1)
		eq(loadLocale("enUS")[third.items[1].title], "One look for every menu")
		isNil(third.items[1].open, "every page has menus: no button")
		isNil(R().RELEASES[4], "1.0.1 left the addon with 1.0.4: three releases stay")
	end)

	it("writes every title and line in the 25 tables, with the same placeholders, inside the lengths", function()
		for _, release in ipairs(R().RELEASES) do
			for _, item in ipairs(release.items) do
				for _, key in ipairs({ item.title, item.text }) do
					for _, code in ipairs(CODES) do
						local text = loadLocale(code)[key]
						notNil(text, code .. " has " .. key)
						falsy(text:find("%%"), key .. " has no placeholder")
						local isTitle = key == item.title
						local most
						if code == "enUS" then most = isTitle and R().MAX_TITLE or R().MAX_TEXT
						else most = isTitle and R().MAX_TITLE_OTHER or R().MAX_TEXT_OTHER end
						truthy(chars(text) <= most, code .. " " .. key .. " is " .. chars(text) .. " characters, at most " .. most)
					end
				end
				if item.open then
					notNil(item.name, "a piece that opens a page says its name")
					for _, code in ipairs(CODES) do notNil(loadLocale(code)[item.name], code .. " has " .. item.name) end
				end
			end
		end
	end)

	it("has the words of the window in the nine tables, one \"%s\" in the tooltip of a page", function()
		for _, key in ipairs({ "RN_BACK", "RN_NEXT", "RN_DONE", "RN_CLOSE", "RN_SHOW", "RN_OPEN", "ABOUT_WHATSNEW" }) do
			for _, code in ipairs(CODES) do notNil(loadLocale(code)[key], code .. " has " .. key) end
		end
		for _, code in ipairs(CODES) do
			local _, n = loadLocale(code)["RN_OPEN"]:gsub("%%s", "")
			eq(n, 1, code .. ": RN_OPEN has one %s")
		end
	end)

	it("no longer has the old lines and notice of what is new, nor the list FirstRun.NEWS", function()
		for _, code in ipairs(CODES) do
			for key in pairs(loadLocale(code)) do
				falsy(key:find("^WHATSNEW_"), code .. " still has " .. key)
			end
			notNil(loadLocale(code)["SET_NOTICE_WHATSNEW"], "the switch stays")
		end
		isNil(A().FirstRun.NEWS)
	end)

	it("uses icons of the atlas, and pages that exist", function()
		local glyphs = {}
		for _, g in ipairs(A().Assets.glyphs) do glyphs[g] = true end
		local shell = A().Shell
		for _, release in ipairs(R().RELEASES) do
			for _, item in ipairs(release.items) do
				truthy(glyphs[item.icon], item.icon .. " is in the atlas")
				if item.open then
					local id, page = shell.SplitKey(item.open)
					local view = shell.views[id]
					notNil(view, item.open .. " is a view")
					if page then
						local found = false
						for _, p in ipairs(shell.PagesOf(view) or {}) do found = found or p.id == page end
						truthy(found, item.open .. " is a page of its view")
					end
				end
			end
		end
	end)

	it("has the news of the newest release of the changelog, which is what tools/release_notes.py asks", function()
		local text = assert(Mock.ReadRepoFile("CHANGELOG.md"), "CHANGELOG.md")
		local newest = text:match("\n## %[(%d+%.%d+%.%d+)%]")
		notNil(newest, "the changelog has a release")
		local found = false
		for _, release in ipairs(R().RELEASES) do found = found or release.version == newest end
		truthy(found, "Data/ReleaseNews.lua has an entry for " .. newest)
	end)
end)

describe("which releases are due", function()
	before_boot(function() Mock.guild.Set{ name = "Accord", myRank = 3 } end)

	local function versions(list)
		local out = {}
		for _, release in ipairs(list) do out[#out + 1] = release.version end
		return out
	end

	it("gives every kept release newer than the last seen and not newer than the running one, newest first", function()
		deepEq(versions(R().Due(number("1.0.1"), number("1.0.4"))), { "1.0.4", "1.0.3", "1.0.2" })
		deepEq(versions(R().Due(number("1.0.2"), number("1.0.4"))), { "1.0.4", "1.0.3" })
		deepEq(versions(R().Due(number("1.0.3"), number("1.0.4"))), { "1.0.4" })
		deepEq(versions(R().Due(0, number("1.0.4"))), { "1.0.4", "1.0.3", "1.0.2" }, "a player who never saw any")
	end)

	it("does not show what the running release has not reached, nor what was seen", function()
		deepEq(versions(R().Due(number("1.0.1"), number("1.0.2"))), { "1.0.2" })
		deepEq(versions(R().Due(number("0.30.0"), number("1.0.1"))), {}, "its news are not kept any more")
		deepEq(versions(R().Due(number("1.0.2"), number("1.0.2"))), {})
		deepEq(versions(R().Due(number("0.20.0"), number("0.29.0"))), {})
		deepEq(versions(R().Due(number("0.30.0"), number("1.0.3"))), { "1.0.3", "1.0.2" }, "a fix release after it")
		deepEq(versions(R().Due(number("1.0.2"), number("1.0.3"))), { "1.0.3" })
		deepEq(versions(R().Due(nil, 5)), {})
	end)

	it("leaves out a release that has nothing to tell a player", function()
		local releases = R().RELEASES
		table.insert(releases, 1, { version = "1.0.5", items = {} })
		deepEq(versions(R().Due(number("0.30.0"), number("1.0.5"))), { "1.0.4", "1.0.3" })
		deepEq(versions(R().Releases()), { "1.0.4", "1.0.3" }, "the empty one is one of the three")
		table.remove(releases, 1)
	end)

	it("counts three releases with an empty one among them, not four", function()
		local releases = R().RELEASES
		table.insert(releases, 1, { version = "1.0.5", items = {} })
		table.insert(releases, 1, { version = "1.0.6", items = {} })
		deepEq(versions(R().Releases()), { "1.0.4" }, "the three newest entries are kept, two of them empty")
		table.remove(releases, 1)
		table.remove(releases, 1)
	end)

	it("lists the first release that has pieces for the Info page", function()
		eq(R().Newest().version, "1.0.4")
	end)
end)
