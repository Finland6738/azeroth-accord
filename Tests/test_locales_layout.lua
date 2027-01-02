-- The numbers behind the layout pass of M34.18 (SPEC-27 LANG-60, LANG-61): under each of the 25 languages every view is drawn and
-- the mock measures (1) how wide the texts are against English (the buttons need no number of their own: a button grows with
-- its label and its width is a minimum, Widgets.Button, UI-11, and the width check measures every box that does not grow), and (2) how much room the one-line texts have above them in their row (the height of the row less the
-- size of the font, in points), which is what Vietnamese (stacked diacritics) and Japanese and Chinese (a line about 20% taller)
-- draw into. The test reports the numbers (they are written in LANG-60) and keeps one limit: a row
-- with at least 4 points to spare, because the tallest case, Vietnamese, wants 2 and the Japanese and Chinese lines about 3.

local VIEWS = { "actions", "roster", "professions", "reputation", "bank", "groups", "season", "availability", "raid",
	"handbook", "addons", "settings", "orders", "shopping", "levelling", "market", "goals", "news", "motd", "polls", "kudos",
	"builds", "legacy", "bingo", "quiz", "santa", "quests", "characters", "search", "timers", "progress", "overtime", "diary",
	"partners", "todo", "blacklist" }
local ALL = { "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "ukUA", "elGR", "viVN",
	"idID", "jaJP", "plPL", "csCZ", "roRO", "huHU", "trTR", "nlNL", "svSE", "daDK", "nbNO", "fiFI" }

local W = T.include("widgets.lua")

-- the estimate of LANG-61: 6 a letter, 12 for the wide letters of Hangul, kana and Han
local function estimate(text)
	local w = 0
	for ch in text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		w = w + ((#ch >= 3 and ch:byte(1) >= 0xE3 and ch:byte(1) <= 0xED) and 12 or 6)
	end
	return w
end

describe("the layout numbers of the 25 languages (LANG-60, M34.18)", function()
	before_boot(function(M)
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B", professions = { { name = "Alchemy", rank = 285, max = 300 } } },
		} }
	end)

	it("are measured: the width against English and the room above a line", function()
		local A = AzerothAccord
		local english, rows = nil, {}
		local worstSlack = 999
		for _, code in ipairs(ALL) do
			AzerothAccordDB.settings.language = code
			Mock.Reload()
			A = AzerothAccord
			eq(A.Locales.current, code)
			local total, slack, texts = 0, 999, 0
			for _, view in ipairs(VIEWS) do
				truthy(A.Shell:OpenView(view), code .. ": " .. view)
				Mock.Advance(2)
				W.regions(UIParent, function(r, frame)
					local text = r:GetObjectType() == "FontString" and r:GetText()
					if text and text ~= "" and Mock.Look(r).wordWrap ~= true and r:IsVisible() then
						local w = estimate(text)
						total, texts = total + w, texts + 1
						local size, height = select(2, r:GetFont()), frame:GetHeight()
						if size and height > 0 and height < 60 then slack = math.min(slack, height - size) end
					end
				end)
			end
			eq(#Mock.errors, 0, code .. ": every view")
			truthy(texts > 100, code .. ": the texts of the views were really read")
			english = english or total
			worstSlack = math.min(worstSlack, slack)
			rows[#rows + 1] = ("%s: %d texts, %.2f times the width of English, room above a line %d pt"):format(code, texts, total / english, slack)
		end
		for _, line in ipairs(rows) do log("  " .. line) end
		truthy(worstSlack >= 4, "every row has at least 4 points above a line")
	end)
end)
