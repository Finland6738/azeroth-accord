-- The on-screen boxes of the notices (UI/Toast.lua; SPEC-13 §3.4, ui-style §9.12): the default place at the bottom left,
-- the place the player chose, the stack, the pause under the mouse, the icon of each module, the look.
local W = T.include("widgets.lua")
before_boot(function() W.record() end)
local function A() return AzerothAccord end
local function Notify() return A().Notify end
local function Toast() return A().Toast end
local function C() return A().Config end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local function guild(Mk)
	Mk.features = { actions = true, groups = true, econ = true, season = true, raid = true, recruit = true,
		bulletin = true, community = true }
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B", online = true },
	} }
end

local function late() Mock.Advance(Notify().LOGIN_MAX + 5) end

-- An entry as Data/Notify.lua pushes it.
local function entry(n, extra)
	local e = { module = "bank", kind = "officer", level = "normal", text = "BANKNOTE_NEW", args = { "N" .. n, "thing" },
		time = GetServerTime() }
	for k, v in pairs(extra or {}) do e[k] = v end
	return e
end
local function push(n, extra) local e = entry(n, extra) Toast():Push(e) return e end
local function shown() return Toast().shown end
local function says(i) return shown()[i].text:GetText() end

-- The point of a box: point, the frame it hangs on, x, y.
local function pointOf(box)
	local point, rel, _, x, y = box:GetPoint(1)
	return point, rel, x, y
end

local function drag(box, point, x, y)
	Mock.RunScript(box, "OnDragStart", "LeftButton")
	local a = Toast().anchor
	local _, _, _, from = a:GetPoint(1)
	Mock.MoveCursor(Mock.cursor.x + 30, Mock.cursor.y)
	local _, _, _, to = a:GetPoint(1)
	near(to - from, 30, 0.01, "the stack moves with the pointer")
	a:ClearAllPoints()
	a:SetPoint(point, UIParent, point, x, y)
	Mock.RunScript(box, "OnDragStop")
end

describe("the place of the notices", function()
	before_boot(guild)

	it("is the bottom left corner, above the chat, by default", function()
		late()
		push(1)
		local point, rel, relPoint, x, y = Toast().anchor:GetPoint(1)
		eq(point, "BOTTOMLEFT"); eq(rel, UIParent); eq(relPoint, "BOTTOMLEFT")
		eq(x, Toast().LEFT); eq(y, Toast().BOTTOM)
		local p, on, _, offset = pointOf(shown()[1])
		eq(p, "BOTTOMLEFT"); eq(on, Toast().anchor); eq(offset, 0)
		falsy(Toast():Moved())
		isNil(C():Get("account.settings.toastPos"))
	end)

	it("goes higher over a taller chat in that corner, and no higher than half the screen", function()
		local chat = ChatFrame1
		local top, left, bottom = 420, 32, 90
		chat.GetTop = function() return top end
		chat.GetLeft = function() return left end
		chat.GetBottom = function() return bottom end
		eq(Toast().DefaultBottom(), 420 + Toast().CHAT_GAP)
		top = 200
		eq(Toast().DefaultBottom(), Toast().BOTTOM, "a small chat changes nothing")
		top = 1000
		eq(Toast().DefaultBottom(), UIParent:GetHeight() / 2)
		top, left = 420, 900
		eq(Toast().DefaultBottom(), Toast().BOTTOM, "a chat elsewhere is not in the way")
		chat.GetTop, chat.GetLeft, chat.GetBottom = nil, nil, nil
	end)

	it("is the one the player dragged it to, saved per account and restored after /reload", function()
		late()
		push(1)
		drag(shown()[1], "BOTTOMRIGHT", -40, 200)
		deepEq(C():Get("account.settings.toastPos"), { point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = -40, y = 200 })
		truthy(Toast():Moved())
		falsy(Toast():GrowsDown())
		Mock.Reload()
		late()
		push(2)
		local point, _, _, x, y = Toast().anchor:GetPoint(1)
		eq(point, "BOTTOMRIGHT"); eq(x, -40); eq(y, 200)
	end)

	it("grows downwards in the upper half of the screen", function()
		late()
		push(1)
		push(2)
		drag(shown()[1], "TOPLEFT", 100, -50)
		truthy(Toast():GrowsDown())
		local p1, _, _, y1 = pointOf(shown()[1])
		local p2, _, _, y2 = pointOf(shown()[2])
		eq(p1, "TOPLEFT"); eq(p2, "TOPLEFT"); eq(y1, 0)
		eq(y2, -(shown()[1]:GetHeight() + Toast().GAP))
	end)

	it("goes back to the bottom left with Reset position, from Settings", function()
		late()
		push(1)
		drag(shown()[1], "CENTER", 0, 0)
		Mock.Slash("/accord settings")
		local f = A().SettingsView.frame
		truthy(f.toastReset:IsShown())
		truthy(f.toastReset:IsEnabled())
		f.toastReset:Click()
		isNil(C():Get("account.settings.toastPos"))
		falsy(f.toastReset:IsEnabled())
		local point, _, _, x, y = Toast().anchor:GetPoint(1)
		eq(point, "BOTTOMLEFT"); eq(x, Toast().LEFT); eq(y, Toast().BOTTOM)
		eq(#Mock.errors, 0)
	end)

	it("a damaged saved place is dropped", function()
		AzerothAccordDB.settings.toastPos = { point = 3 }
		Mock.Reload()
		isNil(C():Get("account.settings.toastPos"))
		falsy(Toast():Moved())
	end)

	it("Settings shows an example to drag, which stays longer and opens nothing", function()
		late()
		Mock.Slash("/accord settings")
		A().SettingsView.frame.toastSample:Click()
		A().SettingsView.frame.toastSample:Click()
		eq(#shown(), 1)
		eq(says(1), L()["NOTICE_TOAST_SAMPLE"])
		falsy(shown()[1].view:IsShown())
		Mock.Advance(Toast().SECONDS + 1)
		eq(#shown(), 1)
		shown()[1]:GetScript("OnClick")(shown()[1], "LeftButton")
		eq(#shown(), 0)
		eq(A().Shell.selected, "settings")
	end)
end)

describe("the stack of notices", function()
	before_boot(guild)

	it("shows three, one above the other, without overlapping; three wait, the rest are summed up", function()
		late()
		for n = 1, 8 do push(n) end
		eq(#shown(), Toast().VISIBLE)
		eq(#Toast().queue, Toast().QUEUE)
		eq(Toast().over, 2)
		local bottom = 0
		for i, box in ipairs(shown()) do
			local point, rel, _, y = pointOf(box)
			eq(point, "BOTTOMLEFT"); eq(rel, Toast().anchor)
			eq(y, bottom, "box " .. i)
			truthy(box:IsShown())
			contains(says(i), "N" .. i)
			bottom = y + box:GetHeight() + Toast().GAP
		end
		eq(Toast().frame, shown()[1])
		Mock.Advance(Toast().SECONDS)
		eq(#shown(), 3)
		contains(says(1), "N4")
		Mock.Advance(Toast().SECONDS)
		eq(says(1), "2 more notices")
		Mock.Advance(Toast().SECONDS)
		eq(#shown(), 0)
		for _, box in ipairs(Toast().boxes) do falsy(box:IsShown()) end
		eq(#Toast().boxes, 3, "the boxes are used again")
	end)

	it("closing one moves the others down and brings the next", function()
		late()
		for n = 1, 4 do push(n) end
		shown()[2].close:Click()
		eq(#shown(), 3)
		contains(says(1), "N1"); contains(says(2), "N3"); contains(says(3), "N4")
		local _, _, _, y = pointOf(shown()[2])
		eq(y, shown()[1]:GetHeight() + Toast().GAP)
	end)

	it("the time stops while the mouse is on a box, and the boxes do not move from under it", function()
		late()
		push(1)
		Mock.Advance(2)
		push(2)
		local first, second = shown()[1], shown()[2]
		local _, _, _, y = pointOf(second)
		local l, b, w, h = second:GetRect()
		local s = second:GetEffectiveScale() / UIParent:GetEffectiveScale()
		Mock.MoveCursor((l + w / 2) * s, (b + h / 2) * s)
		truthy(second:IsMouseOver()); falsy(first:IsMouseOver())
		Mock.Advance(Toast().SECONDS * 3)
		eq(#shown(), 1)
		eq(shown()[1], second)
		falsy(first:IsShown())
		eq(select(3, pointOf(second)), 0)
		eq(select(4, pointOf(second)), y, "it stays where the mouse is")
		push(3)
		eq(select(4, pointOf(shown()[2])), y + second:GetHeight() + Toast().GAP, "a new one goes above it")
		Mock.MoveCursor(UIParent:GetWidth() - 1, UIParent:GetHeight() - 1)
		Mock.Advance(0.1)
		eq(select(4, pointOf(second)), 0, "the stack closes the gap")
		Mock.Advance(Toast().SECONDS - 0.2)
		truthy(second:IsShown(), "it had its whole time left")
		Mock.Advance(0.3)
		falsy(second:IsShown())
	end)

	it("goes empty on a reset", function()
		late()
		for n = 1, 8 do push(n) end
		Toast():Reset()
		eq(#shown(), 0); eq(#Toast().queue, 0); eq(Toast().over, 0); isNil(Toast().current)
		Mock.Advance(Toast().SECONDS)
		eq(#shown(), 0)
		eq(#Mock.errors, 0)
	end)
end)

describe("the look of a notice", function()
	before_boot(guild)

	it("every module with a notice that can come out has its own icon of the atlas", function()
		local seen = 0
		for _, def in ipairs(Notify():Modules()) do
			if Notify().HasOutputs(def) then
				local icon = Toast().ICONS[def.id]
				truthy(icon, def.id .. " has no icon")
				truthy(A().Assets.IconCoords(icon), icon .. " is not in the atlas")
				seen = seen + 1
			end
		end
		truthy(seen >= 15, "the modules are registered: " .. seen)
		truthy(A().Assets.IconCoords(Toast().FALLBACK_ICON))
	end)

	it("draws the module's icon, its name, the text, View and the close button", function()
		late()
		local expected = { groups = "group_eye", bank = "account_balance", orders = "handyman", auctions = "gavel",
			board = "storefront", news = "campaign", polls = "ballot", kudos = "volunteer_activism" }
		for module, icon in pairs(expected) do
			Toast():Reset()
			Toast():Push(entry(1, { module = module, view = "bank" }))
			local box = Toast().frame
			eq(box.iconName, icon, module)
			deepEq(Mock.Look(box.icon).texCoord, { A().Assets.IconCoords(icon) })
			eq(box.title:GetText(), L()[Notify():Module(module).label])
			truthy(box.icon:IsShown()); truthy(box.close:IsShown()); truthy(box.view:IsShown())
		end
		Toast():Reset()
		Toast():Push(entry(1, { module = "unknown" }))
		eq(Toast().frame.iconName, Toast().FALLBACK_ICON)
		falsy(Toast().frame.view:IsShown(), "nothing to open")
	end)

	it("View opens the notice and closes it; the cross closes it unread", function()
		late()
		push(1, { view = "bank" })
		Toast().frame.view:Click()
		eq(A().Shell.selected, "bank")
		eq(#shown(), 0)
		local e = push(2, { view = "roster" })
		Toast().frame.close:Click()
		eq(#shown(), 0)
		falsy(e.read)
		eq(A().Shell.selected, "bank")
	end)

	it("is a dark box with an orange ring and glow in every theme", function()
		late()
		push(1)
		local box, Theme = Toast().frame, A().Theme
		eq(box.parts.ring._asset, "rr_ring2_16")
		for _, id in ipairs(Theme.List()) do
			truthy(Theme.Apply(id))
			deepEq({ box.parts.ring:GetVertexColor() }, { Theme.Color("toast-accent", id) })
			deepEq({ box.parts.fill:GetVertexColor() }, { Theme.Color("toast-surface", id) })
			local r, g, b = box.text:GetTextColor()
			deepEq({ r, g, b }, { (Theme.Color("toast-text", id)), select(2, Theme.Color("toast-text", id)),
				(select(3, Theme.Color("toast-text", id))) })
		end
	end)

	it("pulses on arrival, and is simply there with the animations off", function()
		late()
		push(1)
		local box = Toast().frame
		truthy(box.pulsing)
		truthy(box.pulse.group:IsPlaying())
		Mock.Advance(Toast().PULSE_SECONDS + 0.1)
		falsy(box.pulsing)
		falsy(box.pulse.group:IsPlaying())
		eq(box.glow:GetAlpha(), Toast().GLOW)
		Toast():Reset()
		C():Set("account.settings.animations", false)
		local before = #W.every()
		push(2)
		falsy(box.pulsing)
		eq(box.glow:GetAlpha(), Toast().GLOW)
		eq(box:GetAlpha(), 1)
		for i = before + 1, #W.every() do falsy(W.every()[i]:IsPlaying()) end
	end)

	it("comes out without an error when the icon atlas does not load", function()
		late()
		Mock.missingTextures[A().Assets.textures.icons.path] = true
		push(1, { view = "bank" })
		local box = Toast().frame
		truthy(box:IsShown())
		falsy(box.icon:IsShown())
		isNil(box.iconName)
		contains(box.text:GetText(), "N1")
		Mock.Advance(Toast().SECONDS)
		falsy(box:IsShown())
		eq(#Mock.errors, 0)
	end)
end)
