-- The memory of the 25 language tables (SPEC-27 LANG-25, M34.18): the heap the 24 files hold at login, until `Locales.Apply`
-- drops them, and what is left after it. The numbers are those of the offline Lua 5.1 (the same string and function sizes as
-- the client's, none of its other allocations); the real peak is measured in the game after v1.0.0 (docs/checklists/M34.md).
-- The test reports and keeps a wide ceiling: it does not pin the number.

local function heap()
	collectgarbage() collectgarbage() collectgarbage()
	return collectgarbage("count")
end

local CODES = { "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "ukUA", "elGR", "viVN", "idID", "jaJP",
	"plPL", "csCZ", "roRO", "huHU", "trTR", "nlNL", "svSE", "daDK", "nbNO", "fiFI" }

describe("the heap of the language tables (LANG-25, M34.18)", function()
	it("is measured: the files held at login, and what stays after Apply", function()
		local bytes = 0
		local pending = {}
		local ns = { Locales = { Register = function(code, _, fn) pending[code] = fn return true end } }
		local base = heap()
		-- the load at login: each file is compiled and its function kept by Register until Apply
		for _, code in ipairs(CODES) do
			local text = Mock.ReadSource("AzerothAccord/Locale/" .. code .. ".lua")   -- the client reads the file, the source is not kept
			truthy(text, code)
			bytes = bytes + #text
			local chunk = assert(loadstring(text, "@Locale/" .. code .. ".lua"))
			text = nil
			chunk("AzerothAccord", ns)
		end
		local held = heap() - base
		local each = {}
		for _, code in ipairs(CODES) do
			local one = {}
			local before = heap()
			pending[code](one)
			each[#each + 1] = ("%s %d KB"):format(code, math.floor(heap() - before + 0.5))
			one = nil
		end
		-- Apply: the chosen table is run into the addon's own table, then the others (and the English copy) are let go
		local app = {}
		local before = heap()
		pending.ukUA(app)
		local chosen = heap() - before
		pending = {}
		local after = heap() - base
		local count = 0
		for _ in pairs(app) do count = count + 1 end
		log(("language tables: %d KB of source in 24 files; held after loading all 24 files: %.1f MB; one table run into the addon's table (%d keys): %.1f MB; after Apply (the others dropped, the chosen one kept): %.1f MB"):format(
			math.floor(bytes / 1024), held / 1024, count, chosen / 1024, after / 1024))
		log("  each table when run (the strings it adds): " .. table.concat(each, ", "))
		truthy(held > 0)
		truthy(held < 64 * 1024, "the 24 files hold less than 64 MB offline")   -- a wide ceiling, not the number
		truthy(after < held, "Apply gives memory back")
	end)
end)
