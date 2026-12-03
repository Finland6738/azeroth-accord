-- Keyboard in dialogs and forms (#494, review A-03; docs/specs/ui-style.md §9.19): Widgets.FormKeys declares the order
-- Tab takes and the default button of Enter.

local function Widgets() return AzerothAccord.Widgets end

local function enter(edit) Mock.RunScript(edit, "OnEnterPressed") end
local function tab(edit, shift)
	Mock.world.shift = shift == true
	Mock.RunScript(edit, "OnTabPressed")
	Mock.world.shift = false
end

-- A form of three one-line fields and a default button that counts its clicks.
local function form(extra)
	local f = CreateFrame("Frame", nil, UIParent)
	local W = Widgets()
	f.a, f.b, f.c = W.EditBox(f, extra), W.EditBox(f), W.EditBox(f)
	f.clicks = 0
	f.ok = W.Button(f, { text = "Save", onClick = function() f.clicks = f.clicks + 1 end })
	return f
end

-- A text of several lines, as the dialogs build it: an edit box of the game, set to more than one line.
local function area(parent)
	local edit = CreateFrame("EditBox", nil, parent)
	edit:SetMultiLine(true)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	return edit
end

describe("form keys: Tab", function()
	it("goes to the next field and from the last back to the first", function()
		local f = form()
		Widgets().FormKeys({ f.a, f.b, f.c }, f.ok)
		f.a.edit:SetFocus()
		tab(f.a.edit)
		truthy(f.b.edit:HasFocus())
		tab(f.b.edit)
		truthy(f.c.edit:HasFocus())
		tab(f.c.edit)
		truthy(f.a.edit:HasFocus(), "wraps")
		eq(f.clicks, 0)
		eq(#Mock.errors, 0)
	end)

	it("goes back with Shift, and from the first to the last", function()
		local f = form()
		Widgets().FormKeys({ f.a, f.b, f.c }, f.ok)
		f.a.edit:SetFocus()
		tab(f.a.edit, true)
		truthy(f.c.edit:HasFocus(), "wraps backwards")
		tab(f.c.edit, true)
		truthy(f.b.edit:HasFocus())
	end)

	it("skips a field that is hidden or off", function()
		local f = form()
		Widgets().FormKeys({ f.a, f.b, f.c }, f.ok)
		f.b:Hide()
		f.a.edit:SetFocus()
		tab(f.a.edit)
		truthy(f.c.edit:HasFocus(), "hidden skipped")
		f.b:Show()
		f.b:SetEnabled(false)
		tab(f.c.edit, true)
		truthy(f.a.edit:HasFocus(), "off skipped")
	end)

	it("stays where it is when no other field can be used", function()
		local f = form()
		Widgets().FormKeys({ f.a }, f.ok)
		f.a.edit:SetFocus()
		tab(f.a.edit)
		truthy(f.a.edit:HasFocus())
		eq(#Mock.errors, 0)
	end)

	it("takes a text of several lines in its place", function()
		local f = form()
		local edit = area(f)
		Widgets().FormKeys({ f.a, edit, f.b }, f.ok)
		f.a.edit:SetFocus()
		tab(f.a.edit)
		truthy(edit:HasFocus())
		tab(edit)
		truthy(f.b.edit:HasFocus())
		tab(f.b.edit, true)
		truthy(edit:HasFocus())
	end)

	it("scrolls a field of a scroll frame into view", function()
		local scroll = CreateFrame("ScrollFrame", nil, UIParent)
		local page = CreateFrame("Frame", nil, scroll)
		local told = 0
		scroll.onReveal = function() told = told + 1 end
		local first, last = Widgets().EditBox(page), Widgets().EditBox(page)
		scroll.GetTop, scroll.GetBottom = function() return 200 end, function() return 100 end
		first.GetTop, first.GetBottom = function() return 190 end, function() return 150 end
		last.GetTop, last.GetBottom = function() return 60 end, function() return 20 end
		Widgets().FormKeys({ first, last })
		first.edit:SetFocus()
		tab(first.edit)
		eq(scroll:GetVerticalScroll(), 80, "the field below the page moves up into it")
		first.GetTop, first.GetBottom = function() return 230 end, function() return 190 end
		tab(last.edit)
		eq(scroll:GetVerticalScroll(), 50, "the field above the page moves down into it")
		eq(told, 2)
	end)
end)

describe("form keys: Enter", function()
	it("clicks the default button and leaves the field", function()
		local f = form()
		Widgets().FormKeys({ f.a, f.b, f.c }, f.ok)
		f.b.edit:SetFocus()
		enter(f.b.edit)
		eq(f.clicks, 1)
		falsy(f.b.edit:HasFocus())
	end)

	it("does nothing while the button is off or hidden", function()
		local entered = 0
		local f = form({ onEnter = function() entered = entered + 1 end })
		Widgets().FormKeys({ f.a, f.b, f.c }, f.ok)
		f.ok:SetEnabled(false)
		f.a.edit:SetFocus()
		enter(f.a.edit)
		eq(f.clicks, 0); eq(entered, 0)
		truthy(f.a.edit:HasFocus(), "the field keeps the keyboard")
		f.ok:SetEnabled(true)
		f.ok:Hide()
		enter(f.a.edit)
		eq(f.clicks, 0); eq(entered, 0)
	end)

	it("asks a function for the button of the moment; without one the field does what it did", function()
		local entered = 0
		local f = form({ onEnter = function() entered = entered + 1 end })
		local now = nil
		Widgets().FormKeys({ f.a, f.b }, function() return now end)
		enter(f.a.edit)
		eq(entered, 1); eq(f.clicks, 0)
		now = f.ok
		enter(f.a.edit)
		eq(entered, 1); eq(f.clicks, 1)
	end)

	it("keeps what a field did when the form has no default button", function()
		local entered = 0
		local f = form({ onEnter = function() entered = entered + 1 end })
		Widgets().FormKeys({ f.a, f.b })
		f.a.edit:SetFocus()
		enter(f.a.edit)
		eq(entered, 1); falsy(f.a.edit:HasFocus())
	end)

	it("gives one field another button", function()
		local f = form()
		local other = 0
		local go = Widgets().Button(f, { text = "Go", onClick = function() other = other + 1 end })
		Widgets().FormKeys({ f.a, f.b }, f.ok)
		Widgets().DefaultButton(f.b, go)
		enter(f.b.edit)
		eq(other, 1); eq(f.clicks, 0)
		enter(f.a.edit)
		eq(other, 1); eq(f.clicks, 1)
	end)

	it("leaves Enter to a text of several lines: a new line, no click", function()
		local f = form()
		local edit = area(f)
		Widgets().FormKeys({ f.a, edit }, f.ok)
		Widgets().DefaultButton(edit, f.ok)
		eq(edit:GetScript("OnEnterPressed"), nil, "the game writes the new line")
		eq(f.clicks, 0)
	end)

	it("keeps the script a one-line box of the game already had", function()
		local f = form()
		local edit, before = CreateFrame("EditBox", nil, f), 0
		edit:SetScript("OnEnterPressed", function() before = before + 1 end)
		local now = nil
		Widgets().FormKeys({ edit }, function() return now end)
		enter(edit)
		eq(before, 1)
		now = f.ok
		enter(edit)
		eq(before, 1); eq(f.clicks, 1)
	end)

	it("leaves Esc and the hooks of a field as they were", function()
		local f = form()
		local hooked = 0
		f.a.edit:HookScript("OnEnterPressed", function() hooked = hooked + 1 end)
		local edit = area(f)
		local escape = edit:GetScript("OnEscapePressed")
		local boxEscape = f.a.edit:GetScript("OnEscapePressed")
		Widgets().FormKeys({ f.a, edit }, f.ok)
		eq(edit:GetScript("OnEscapePressed"), escape)
		eq(f.a.edit:GetScript("OnEscapePressed"), boxEscape)
		enter(f.a.edit)
		eq(hooked, 1); eq(f.clicks, 1)
	end)
end)
