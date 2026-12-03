-- The interface size on every frame of Accord that hangs on the screen (issue #457, review A-02; docs/specs/ui-style.md
-- §9.15): dialogs, drop-downs, menus, the addon's tooltip, the notices and the floating icon; the smallest text; the
-- screen's edges; the game's tooltip left alone.
local function A() return AzerothAccord end
local function Theme() return A().Theme end
local function Widgets() return A().Widgets end
local function Toast() return A().Toast end
local function C() return A().Config end

local function guild(Mk)
	Mk.features = { actions = true }
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B", online = true },
	} }
end

local function size(percent) truthy(A().SettingsModel.SetLook("windowScale", percent)) end

local names = 0
local function dialog(opts)
	names = names + 1
	return Widgets().Dialog(UIParent, "AccordScaleTestDialog" .. names, opts)
end

local function anchorFrame()
	local f = CreateFrame("Button", nil, UIParent)
	f:SetSize(200, 32)
	return f
end

local function push()
	Toast():Push({ module = "bank", kind = "officer", level = "normal", text = "BANKNOTE_NEW", args = { "N", "thing" },
		time = GetServerTime() })
	return Toast().shown[#Toast().shown]
end

describe("the interface size on dialogs, menus, tooltips and notices (#457)", function()
	before_boot(guild)

	it("a dialog, a drop-down, a menu, the tooltip and a notice take the window's scale", function()
		size(120)
		Mock.Slash("/accord")
		local window = A().Window.frame:GetScale()
		eq(window, 1.2)
		local d = dialog()
		d:Open()
		eq(d:GetScale(), window, "dialog")
		local sel = Widgets().Select(UIParent, { choices = { { id = 1, text = "One" } } })
		sel:Open()
		eq(sel.popup:GetScale(), window, "drop-down")
		local menu = Widgets().Menu.Show(anchorFrame(), { { text = "One" } })
		eq(menu:GetScale(), window, "menu")
		local tip = Widgets().Tooltip.Show(anchorFrame(), "A line")
		eq(tip:GetScale(), window, "tooltip")
		Mock.Advance(A().Notify.LOGIN_MAX + 5)
		eq(push():GetScale(), window, "notice")
		near(Toast().anchor:GetWidth(), Toast().WIDTH * window, 0.01, "the stack is as wide as its boxes are drawn")
	end)

	it("a new size updates what is open, and what opens later", function()
		Mock.Advance(A().Notify.LOGIN_MAX + 5)
		local d = dialog()
		d:Open()
		local menu = Widgets().Menu.Show(anchorFrame(), { { text = "One" } })
		local box = push()
		eq(d:GetScale(), 1); eq(menu:GetScale(), 1); eq(box:GetScale(), 1)
		size(80)
		eq(d:GetScale(), 0.8, "dialog"); eq(menu:GetScale(), 0.8, "menu"); eq(box:GetScale(), 0.8, "notice")
		near(Toast().anchor:GetWidth(), Toast().WIDTH * 0.8, 0.01)
		size(130)
		eq(d:GetScale(), 1.3); eq(box:GetScale(), 1.3)
		eq(dialog():GetScale(), 1.3, "made after the change")
	end)

	it("a dialog inside another frame inherits that frame's scale", function()
		size(120)
		local host = CreateFrame("Frame", nil, UIParent)
		local d = Widgets().Dialog(host, nil)
		d:Open()
		eq(d:GetScale(), 1, "not scaled twice")
	end)

	it("keeps the smallest text at 9 points as drawn", function()
		eq(Theme().Font("MonoSmall"):GetFont() and select(2, Theme().Font("MonoSmall"):GetFont()), 10)
		size(80)
		for id, spec in pairs(Theme().fontSpecs) do
			local _, points = Theme().Font(id):GetFont()
			truthy(points * 0.8 >= Theme().MIN_FONT - 0.001, id .. ": " .. points)
			truthy(points >= spec[2], id .. " is never smaller than its role")
		end
		eq(select(2, Theme().Font("MonoSmall"):GetFont()), 11.25)
		eq(select(2, Theme().Font("Body"):GetFont()), 13, "a larger text is as before")
		size(90)
		eq(select(2, Theme().Font("MonoSmall"):GetFont()), 10)
		size(100)
		eq(select(2, Theme().Font("MonoSmall"):GetFont()), 10)
	end)

	it("never scales the game's tooltip", function()
		size(130)
		Widgets().Tooltip.Item(anchorFrame(), 2589, "ANCHOR_RIGHT")
		eq(GameTooltip:GetScale(), 1)
	end)

	it("puts a point anchor measured in the owner's units into the tooltip's", function()
		size(80)
		local owner = anchorFrame()   -- at scale 1: the guild window's panel
		local tip = Widgets().Tooltip.Show(owner, "A line", { "LEFT", owner, "LEFT", 100, 0 })
		local _, _, _, x = tip:GetPoint(1)
		near(x, 125, 0.01)
	end)
end)

describe("the interface size stays on the screen (#457)", function()
	before_boot(function(Mk) guild(Mk) Mk.SetScreen(1366, 768, 1) end)

	it("shrinks a dialog that would not fit, never under 90 %", function()
		size(130)
		local d = dialog({ width = 980, height = 620 })
		d:Open()
		near(d:GetScale(), 768 / 620, 0.001, "as large as the screen takes")
		d.card:SetSize(400, 300)
		d:Open()
		eq(d:GetScale(), 1.3, "a smaller card gets the full size")
		local tall = dialog({ width = 980, height = 900 })
		tall:Open()
		eq(tall:GetScale(), Theme().FIT_MIN)
		size(80)
		tall:Open()
		eq(tall:GetScale(), 0.8, "never over the chosen size")
	end)

	it("moves a stack of large notices back onto the screen", function()
		size(130)
		Mock.Advance(A().Notify.LOGIN_MAX + 5)
		push(); push(); push()
		local k = Theme().UIScale()
		local last = Toast().shown[3]
		local _, _, _, _, y = last:GetPoint(1)
		local top = Toast().anchor:GetBottom() + (y + last:GetHeight()) * k
		truthy(top <= 768 + 0.01, "the top of the stack: " .. top)
		isNil(C():Get("account.settings.toastPos"), "nothing is saved")
	end)

	it("the floating icon follows the size and keeps its place", function()
		local Float = A().FloatIcon
		Float:Create()
		local f = Float.frame
		f:ClearAllPoints()
		f:SetPoint("CENTER", UIParent, "CENTER", 200, 100)
		Float:SavePosition()
		size(80)
		eq(f:GetScale(), 0.8)
		local _, _, _, x, y = f:GetPoint(1)
		near(x * 0.8, 200, 0.01); near(y * 0.8, 100, 0.01)
		Float:SavePosition()
		near(C():Get(A().FloatIconModel.POS_PATH).x, 200, 0.01, "saved in the screen's units")
		eq(Float:CreateList():GetScale(), 0.8, "and its list")
	end)
end)
