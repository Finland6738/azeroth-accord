-- The guild security's views (M21.5; SPEC-26 §8, SPEC-10 Q203, Q204, Q216, ADR 0037): the Security page's rows and filters,
-- the empty state before enough coverage, the roster's column and its tooltip, the facts of the mock spy alt, the labels set
-- from the page and from the member card, a label that reaches another officer, the accessibility rules (the light is never
-- a colour alone) and a member that sees nothing.
local function A() return AzerothAccord end
local function Sec() return AzerothAccord.Security end
local function SS() return AzerothAccord.SecurityScore end
local function X() return AzerothAccord.SecurityCross end
local function S() return AzerothAccord.Store end

local ME = "Player-1-0000A001"
local LURKER, RAIDER, CASUAL = "Player-1-00007001", "Player-1-00007002", "Player-1-00007003"
local BANKER, MAIN, HIDDEN = "Player-1-00007004", "Player-1-00007005", "Player-1-00007006"
local MEMBER, NEWBIE, FRIEND = "Player-1-00007007", "Player-1-00007008", "Player-1-00007009"
local OFFICER2, OFFICER3, OFFICER4 = "Player-1-0000B002", "Player-1-0000B003", "Player-1-0000B004"
local DAY, MONDAY = 86400, 1795996800   -- 2026-11-30 00:00 UTC, a Monday: ISO week 2026-49
local NOW = MONDAY + 3 * DAY + 20 * 3600
local WEEKS = { 202646, 202647, 202648, 202649 }   -- the window of NOW, oldest first

local CHARS = { { LURKER, "Lurker", 30 }, { RAIDER, "Raider", 60 }, { CASUAL, "Casual", 25 }, { BANKER, "Banker", 60 },
	{ MAIN, "Main", 60 }, { HIDDEN, "Hidden", 60 }, { MEMBER, "Member", 60 }, { NEWBIE, "Newbie", 12 },
	{ FRIEND, "Friend", 60 }, { OFFICER2, "Second", 60, 1 }, { OFFICER3, "Third", 60, 1 }, { OFFICER4, "Fourth", 60, 1 } }

local function guild(myRank)
	local members = {}
	for i, c in ipairs(CHARS) do members[i] = { name = c[2], level = c[3], rank = c[4] or 3, guid = c[1], online = false } end
	Mock.guild.Set{ name = "Accord", myRank = myRank or 1, members = members }
	if A() then A().Role:Refresh() end
end

local function setup(myRank)
	return function()
		Mock.SetServerTime(NOW)
		guild(myRank)
	end
end

local function start()
	A().Features.security = true
	A().Features.securityv2 = false   -- these tests are about the first version of the data and the score (v2 is on by default since M21.12)
	Sec().AUTO = false
	local ok = Sec():Start()
	AzerothAccord.SecurityZones:Build(function(id) return ({ [1454] = "Orgrimmar" })[id] end, {})
	return ok
end

-- Spreads 4-week totals over the window's weeks in this observer's own data: the counters split evenly, the level from
-- `l0` in the first week to `l1` in the last, the known zone in each week.
local ADD = { "c", "h1", "h2", "h3", "h4", "h5", "m", "zc", "zn", "zw", "zi", "g", "ro", "ri" }
local function spread(guid, total, cov)
	local data = Sec():Data()
	for i, code in ipairs(WEEKS) do
		local w = data.w[code]
		if not w then w = { cov = 0, r = {} } data.w[code] = w end
		w.cov = cov or 300
		local r = Sec().Decode(nil, Sec().FIELDS)
		for _, f in ipairs(ADD) do
			local n = total[f] or 0
			r[f] = math.floor(n * i / 4) - math.floor(n * (i - 1) / 4)
		end
		local l0, l1 = total.l0 or 0, total.l1 or total.l0 or 0
		r.l0 = l0 + math.floor((l1 - l0) * (i - 1) / 4)
		r.l1 = i == 4 and l1 or l0 + math.floor((l1 - l0) * i / 4)
		if total.zt then r.zt, r.zq = total.zt, r.zc end
		if r.m > 0 or r.c + r.h1 + r.h2 + r.h3 + r.h4 + r.h5 > 0 then w.r[guid] = Sec().Encode(r, Sec().FIELDS) end
	end
	SS():Changed()
end


local function MV() return AzerothAccord.SecurityModel end
local function V() return AzerothAccord.SecurityView end
local function RM() return AzerothAccord.RosterModel end

local function on() A().Features.security = true end

-- The same fixed weeks of SPEC-26 §5.5 that the score's tests use: the spy alt, a casual player, one seen twice only.
local ORGRIMMAR = 4
local function profiles()
	spread(LURKER, { h2 = 14, m = 35, zc = 34, zw = 1, l0 = 30, l1 = 30, zt = ORGRIMMAR })
	spread(CASUAL, { h4 = 12, m = 720, zc = 144, zw = 576, l0 = 25, l1 = 28 })
	spread(NEWBIE, { h3 = 2, m = 40, zw = 40, l0 = 12, l1 = 13 })
	SS():Changed()
end

local function names(rows)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r.name end
	return out
end

local function entry(guid) return A().Roster:ByGUID(guid) end

describe("SPEC-26 §8.1: the Security page", function()
	before_boot(setup())

	it("lists the characters from the highest score down, the grey ones last, with the light, the word and the score", function()
		truthy(start()); on()
		profiles()
		local rows = MV().Rows()
		local got = names(rows)
		eq(got[1], "Lurker"); eq(got[2], "Casual")
		T.log("rows: " .. table.concat(got, ", "))
		local lurker = rows[1]
		contains(MV().Text(lurker, "light"), "Unusual activity · 74")
		contains(MV().Text(lurker, "facts"), "14 logins, average 2m 30s")
		eq(MV().Text(lurker, "label"), "")
		eq(MV().Text(lurker, "coverage"), "35 min")
		local newbie
		for i, r in ipairs(rows) do if r.name == "Newbie" then newbie = i end end
		truthy(newbie > 2, "grey after the scored ones")
		contains(MV().Text(rows[newbie], "light"), "Not enough data")
		falsy(MV().Text(rows[newbie], "light"):find("%d/100"), "no number when grey")
		eq(#Mock.errors, 0)
	end)

	it("a left click on a row opens the member card, a right click the labels and the card (review U-06)", function()
		truthy(start()); on()
		profiles()
		truthy(A().Shell:OpenView("officers"))
		truthy(A().OfficersView:ShowPage("security"))
		Mock.Advance(1)
		local row = A().OfficersView.frame.holders.security.table:VisibleRows()[1]
		row:Click("RightButton")
		local menu = A().Widgets.Menu
		truthy(menu.IsOpen())
		local texts = {}
		for i, item in ipairs(menu.frame.items) do texts[i] = item.text end
		contains(table.concat(texts, "|"), "Open member card")
		eq(texts[1], row.data.name)
		menu.Hide()
		row:Click()
		eq(A().Shell.selected, "roster")
		eq(A().MemberCard.entry.guid, row.data.guid)
	end)

	it("filters by light and by label, hides the cleared ones until asked, and searches by name", function()
		truthy(start()); on()
		profiles()
		eq(names(MV().Rows({ light = "red", label = "any" }))[1], "Lurker")
		eq(#MV().Rows({ light = "red", label = "any" }), 1)
		eq(#MV().Rows({ light = "yellow", label = "any" }), 0)
		for _, r in ipairs(MV().Rows({ light = "grey", label = "any" })) do eq(r.res.light, "grey") end
		truthy(SS():SetLabel(CASUAL, "suspected"))
		eq(names(MV().Rows({ light = "all", label = "suspected" }))[1], "Casual")
		eq(#MV().Rows({ light = "all", label = "suspected" }), 1)
		for _, r in ipairs(MV().Rows({ light = "all", label = "none" })) do isNil(r.label) end
		truthy(SS():SetLabel(LURKER, "legit", "A bank alt"))
		for _, r in ipairs(MV().Rows({ light = "all", label = "any" })) do falsy(r.name == "Lurker", "cleared: hidden") end
		local shown = MV().Rows({ light = "all", label = "any", cleared = true })
		local last = shown[#shown]
		eq(last.name, "Lurker", "the cleared ones come after the grey ones")
		eq(MV().Text(last, "label"), "Legitimate")
		eq(#MV().Rows({ light = "all", label = "any", search = "casu" }), 1)
	end)

	it("says it is still observing before the guild has 10 hours of officer time (the empty state)", function()
		truthy(start()); on()
		truthy(MV().Observing())
		contains(V().InfoText(NOW), "Observed by officers for 0 h")
		profiles()
		falsy(MV().Observing())
		local L = LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)
		contains(L["SEC_EMPTY_OBSERVING"], "Accord is still observing.")
		contains(L["SEC_EMPTY_OBSERVING"], "10 hours")
	end)

	it("the page is in the Officers tab only for an officer with the switch on, and the channel state is told", function()
		truthy(start())
		local page
		for _, p in ipairs(A().OfficersView.pages) do if p.id == "security" then page = p end end
		notNil(page)
		truthy(page.visible())
		A().Features.security = false
		falsy(page.visible(), "the switch is off")
		on()
		guild(3)
		falsy(page.visible(), "a member")
		guild(1)
		truthy(page.visible())
		contains(V().InfoText(NOW), "Officer channel: ")
		contains(V().InfoText(NOW), "A hint, not proof: check before acting.")
	end)

	it("drops the narrow columns first and keeps the name and the light", function()
		truthy(start()); on()
		local function ids(width)
			local out = {}
			for _, c in ipairs(V().Columns(width)) do out[#out + 1] = c.id end
			return table.concat(out, ",")
		end
		eq(ids(1200), "name,main,light,facts,label,coverage")
		eq(ids(900), "name,main,light,label,coverage")
		eq(ids(700), "name,main,light,label")
		eq(ids(500), "name,light,label")
	end)

	it("opens as a page of the Officers tab and draws, on the real frames", function()
		truthy(start()); on()
		profiles()
		truthy(A().OfficersView:OpenPage("security"))
		eq(A().OfficersView.pageId, "security")
		A().OfficersView:Redraw()
		eq(#Mock.errors, 0)
	end)
end)

describe("SPEC-26 §5.4, §8.2: the tooltip and the roster's column", function()
	before_boot(setup())

	it("the tooltip of the mock spy alt gives the facts of decision 4, in neutral words, ending with the hint", function()
		truthy(start()); on()
		profiles()
		local lines = MV().Tip(LURKER, "Lurker")
		eq(lines[1], "Lurker")
		local text = table.concat(lines, "\n")
		T.log("tooltip:\n" .. text)
		contains(text, "Unusual activity · 74/100")
		contains(text, "Last 4 weeks, observed by officers for 20 h")
		contains(text, "14 logins · average 2m 30s · 14 under 5 minutes · 0 over 30 minutes")
		contains(text, "Online 0.6 h · level 30 -> 30")
		contains(text, "Zones: 97% in a capital, always in Orgrimmar · 0% in instances")
		contains(text, "Grouped with members: 0 min")
		contains(text, "Guild chat: 0 messages")
		contains(text, "Account: no known link")
		eq(lines[#lines], "A hint, not proof: check before acting.")
		local lower = text:lower()
		falsy(lower:find("spy", 1, true)); falsy(lower:find("suspect", 1, true))
		-- the roster's cell hands out the same tooltip
		local tip = A().RosterView.SecurityTip({ entry = entry(LURKER) })
		eq(table.concat(tip, "\n"), text)
	end)

	it("the column shows the light with the score, and only the picture for grey; it sorts by score", function()
		truthy(start()); on()
		profiles()
		local text = RM().Cell("security", entry(LURKER))
		contains(text, "74"); contains(text, "|T", nil, "the picture of the light")
		local grey = RM().Cell("security", entry(NEWBIE))
		contains(grey, "|T"); falsy(grey:gsub("|T.-|t", ""):find("%d"), "no number")
		truthy(RM().SortValue("security", entry(LURKER)) > RM().SortValue("security", entry(CASUAL)))
		isNil(RM().SortValue("security", entry(NEWBIE)))
		truthy(RM().ColumnOn(RM().COLUMN.security))
		local shown = false
		for _, c in ipairs(RM().new({}):VisibleColumns()) do if c.id == "security" then shown = true end end
		falsy(shown, "off until the officer chooses it")
	end)

	it("a member sees no column, no cell, no sort value, no tooltip, no card section and no page rows", function()
		truthy(start()); on()
		profiles()
		guild(3)
		falsy(MV().Allowed())
		falsy(RM().ColumnOn(RM().COLUMN.security))
		eq(RM().Cell("security", entry(LURKER)), "")
		isNil(RM().SortValue("security", entry(LURKER)))
		isNil(MV().Tip(LURKER, "Lurker"))
		isNil(A().RosterView.SecurityTip({ entry = entry(LURKER) }))
		isNil(MV().Section(entry(LURKER)))
		eq(#MV().Rows(), 0)
		isNil(V():OpenLabel(LURKER, "Lurker"))
		local ok, why = MV().Apply(LURKER, "suspected")
		falsy(ok); eq(why, "officer")
		for _, s in ipairs(A().MemberCard.Describe(entry(LURKER)).sections) do falsy(s.id == "security") end
	end)

	it("with the switch off nothing shows, even to an officer", function()
		truthy(start())
		profiles()
		A().Features.security = false
		falsy(MV().Allowed())
		eq(RM().Cell("security", entry(LURKER)), "")
		eq(#MV().Rows(), 0)
	end)
end)

describe("SPEC-26 §5.3, §8.4: the light is never a colour alone", function()
	before_boot(setup())

	it("every light has its own shape and its own word, and the cell tells the word", function()
		truthy(start()); on()
		local seen, words = {}, {}
		for _, light in ipairs({ "green", "yellow", "red", "grey", "cleared", "malicious" }) do
			local res = { light = light, score = (light == "green" or light == "yellow" or light == "red") and 50 or nil }
			local shape = MV().Shape(res)
			falsy(seen[shape], light .. " shares its shape")
			seen[shape] = true
			local word = MV().WordText(res)
			falsy(words[word] and light ~= "malicious", "one word per light")
			words[word] = true
			contains(MV().FullText(res), word)
			contains(MV().FullText(res), "|T", nil, "a picture")
		end
		eq(MV().Shape({ light = "green" }), "fiber_manual_record"); eq(MV().Shape({ light = "red" }), "report")
		eq(MV().Shape({ light = "grey" }), "radio_button_unchecked")
		for _, glyph in pairs(MV().SHAPES) do truthy(A().Assets.IconCoords(glyph), glyph .. " is in the atlas") end
	end)

	it("the tones are the theme's tokens, which the colour modes already change; Normal is untouched", function()
		truthy(MV().TONES.green == "ok" and MV().TONES.yellow == "warn" and MV().TONES.red == "err")
		for _, token in pairs(MV().TONES) do notNil(A().Theme.Color(token), token) end
	end)
end)

describe("SPEC-26 §7, §8.1, §8.3: the labels, from the page and from the member card", function()
	before_boot(setup())

	it("the dialog sets a label with a reason; Malicious asks for one first", function()
		truthy(start()); on()
		profiles()
		local d = V():OpenLabel(CASUAL, "Casual")
		notNil(d)
		truthy(V():Choose("malicious"))
		local ok, why = V():Save()
		falsy(ok); eq(why, "reason")
		isNil(SS():Label(CASUAL))
		d.reason:SetText("Passed our raid plans to a rival guild")
		truthy(V():Save())
		local label = SS():Label(CASUAL)
		eq(label.label, "malicious"); eq(label.by, ME); eq(label.reason, "Passed our raid plans to a rival guild")
		local row
		for _, r in ipairs(MV().Rows()) do if r.name == "Casual" then row = r end end
		eq(row.res.light, "malicious"); eq(MV().Text(row, "label"), "Malicious")
		contains(MV().Text(row, "light"), "Malicious")
		eq(row.res.score, 31, "the computed score stays")
		-- remove it
		V():OpenLabel(CASUAL, "Casual")
		local ok, why = V():PressRemove()
		falsy(ok); eq(why, "armed"); eq(V().dialog.remove:GetLabel(), "Confirm")
		notNil(SS():Label(CASUAL))
		Mock.Advance(1)
		truthy(V():PressRemove())
		isNil(SS():Label(CASUAL))
		eq(#Mock.errors, 0)
	end)

	it("the member card has a section with the facts and the commands to set and clear the label", function()
		truthy(start()); on()
		profiles()
		local sec
		for _, s in ipairs(A().MemberCard.Describe(entry(LURKER)).sections) do if s.id == "security" then sec = s end end
		notNil(sec)
		eq(sec.title, "Security")
		local texts, buttons = {}, {}
		for _, ln in ipairs(sec.lines) do
			texts[#texts + 1] = ln.text
			if ln.button then buttons[#buttons + 1] = ln end
		end
		local all = table.concat(texts, "\n")
		contains(all, "Unusual activity · 74")
		contains(all, "Guild chat: 0 messages")
		contains(all, "A hint, not proof: check before acting.")
		eq(#buttons, 1); eq(buttons[1].text, "Set label...")
		buttons[1].onClick()
		truthy(V().dialog:IsShown())
		V():Choose("suspected")
		truthy(V():Save())
		eq(SS():Label(LURKER).label, "suspected")
		for _, s in ipairs(A().MemberCard.Describe(entry(LURKER)).sections) do
			if s.id == "security" then
				local clear
				for _, ln in ipairs(s.lines) do if ln.text == "Remove label" then clear = ln end end
				notNil(clear)
				clear.onClick()
			end
		end
		notNil(SS():Label(LURKER), "the first click only asks (#488)")
		Mock.Advance(1)
		for _, s in ipairs(A().MemberCard.Describe(entry(LURKER)).sections) do
			for _, ln in ipairs(s.id == "security" and s.lines or {}) do
				if ln.button and ln.text == "Confirm" then ln.onClick() end
			end
		end
		isNil(SS():Label(LURKER))
	end)

	it("a label set by one officer reaches another officer's page, with who and when", function()
		truthy(start()); on()
		profiles()
		local label = { id = LURKER, author = OFFICER2, rev = 1, time = NOW, l = "suspected", r = "Joined the same day as a rival" }
		eq(S():Receive("seclabel", { label }, "Second", "WHISPER"), 1)
		SS():Changed()
		local row
		for _, r in ipairs(MV().Rows()) do if r.name == "Lurker" then row = r end end
		notNil(row)
		eq(MV().Text(row, "label"), "Suspected")
		eq(row.label.by, OFFICER2)
		local text = table.concat(MV().Tip(LURKER, "Lurker"), "\n")
		contains(text, "Label: Suspected · by Second, ")
		contains(text, "Reason: Joined the same day as a rival")
		eq(#MV().Rows({ light = "all", label = "suspected" }), 1)
		-- and on this client the same record comes from the officer who set it, not from this one
		truthy(SS():SetLabel(LURKER, "verified"))
		eq(SS():Label(LURKER).label, "verified", "the newest write wins")
	end)

	it("the dialog refuses a member and the switch off", function()
		truthy(start()); on()
		guild(3)
		isNil(V():OpenLabel(LURKER, "Lurker"))
		guild(1)
		A().Features.security = false
		isNil(V():OpenLabel(LURKER, "Lurker"))
	end)
end)
