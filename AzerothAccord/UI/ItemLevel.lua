-- ItemLevelCard: the Equipment section of the member card (M19.6; SPEC-23 §6). Lua 5.1.
-- The member's average item level (its `accounts` record, or the player's own reading) with where it comes from, and for
-- another member of the guild who is online with Accord the button *Ask for equipment* (Data/ItemLevel.lua): the state
-- of the request, and the worn items once the other player shared them. The items stay only while the card is open.
-- Behind the switch `personal`; off, the card has no such section.
local ADDON_NAME, ns = ...
ns = ns or {}
local UI = {}
ns.ItemLevelCard, ns.modules = UI, ns.modules or {}
ns.modules.ItemLevelCard = UI

local L = ns.L
local type, ipairs, tostring, floor, max = type, ipairs, tostring, math.floor, math.max

local function IL() return ns.ItemLevel end
local function escape(text) return (tostring(text):gsub("|", "||")) end

-- "Head: Lionheart Helm (enchanted)": the slot, the item's name when the client has it (asked for otherwise), and
-- whether it carries an enchantment.
function UI.ItemText(x)
	-- locale-key: GEAR_SLOT_1 GEAR_SLOT_2 GEAR_SLOT_3 GEAR_SLOT_4 GEAR_SLOT_5 GEAR_SLOT_6 GEAR_SLOT_7 GEAR_SLOT_8 GEAR_SLOT_9
	-- locale-key: GEAR_SLOT_10 GEAR_SLOT_11 GEAR_SLOT_12 GEAR_SLOT_13 GEAR_SLOT_14 GEAR_SLOT_15 GEAR_SLOT_16 GEAR_SLOT_17
	-- locale-key: GEAR_SLOT_18 GEAR_SLOT_19
	local slot = L["GEAR_SLOT_" .. x.s] or tostring(x.s)
	local C = ns.Compat
	local info = C and C.Item.Info(x.i)
	if not info and C then C.Item.Request(x.i) end
	local name = info and info.name and escape(info.name) or L["GEAR_ITEM_UNKNOWN"]:format(x.i)
	local text = L["GEAR_ITEM_LINE"]:format(slot, name)
	if x.e then text = text .. " " .. L["GEAR_ENCHANTED"] end
	return text
end

local function minutes(seconds) return max(1, floor((seconds + 59) / 60)) end

function UI.CardSection(e)
	local I = IL()
	if not (I and I.Enabled()) or type(e) ~= "table" or type(e.guid) ~= "string" then return nil end
	local guid = e.guid
	local isSelf = guid == ns.Compat.Player.GUID()
	local lines = {}
	local v, src = I:Of(guid)
	if v then
		lines[1] = { text = L["CARD_ITEM_LEVEL"]:format(v),
			prov = src.own and { source = "own", observedAt = src.time }
				or { source = "shared", observedAt = src.time, author = src.author, set = "accounts" } }
	elseif isSelf or e.hasAddon then
		lines[1] = { text = L["CARD_ITEM_LEVEL_UNKNOWN"], muted = true }
	else
		return nil   -- without Accord nothing is known
	end
	if isSelf or e.notInGuild then return { id = "gear", title = L["CARD_GEAR"], lines = lines } end
	local a = I:Status(guid)
	if a then
		if a.status == "asked" then lines[#lines + 1] = { text = L["GEAR_WAITING"], muted = true }
		elseif a.status == "no" then lines[#lines + 1] = { text = L["GEAR_DECLINED"], muted = true }
		elseif a.status == "timeout" then lines[#lines + 1] = { text = L["GEAR_NO_ANSWER"], muted = true }
		elseif a.status == "data" then
			lines[#lines + 1] = { text = a.il and L["GEAR_RECEIVED_IL"]:format(a.il) or L["GEAR_RECEIVED"], muted = true }
			for _, x in ipairs(a.items or {}) do lines[#lines + 1] = { text = UI.ItemText(x) } end
			if #(a.items or {}) == 0 then lines[#lines + 1] = { text = L["GEAR_NOTHING_WORN"], muted = true } end
		end
	end
	local ok, why, left = I:CanAsk(guid)
	if ok then
		local ask = { text = L["GEAR_ASK"], action = true, button = true, icon = "apparel", onClick = function()
			local done, reason = I:Ask(guid)
			if not done and ns.addon then ns.addon:Print(L["GEAR_ASK_FAILED"]) end
			if ns.MemberCard then ns.MemberCard:Refresh() end
			return done, reason
		end }
		lines[#lines + 1] = ask
	elseif why == "offline" then
		lines[#lines + 1] = { text = L["GEAR_ASK_OFFLINE"], muted = true }
	elseif why == "wait" and not (a and a.status == "asked") then
		lines[#lines + 1] = { text = L["GEAR_ASK_WAIT"]:format(minutes(left or 0)), muted = true }
	end
	return { id = "gear", title = L["CARD_GEAR"], lines = lines }
end

if ns.MemberCard then
	ns.MemberCard.AddSection("gear", 3.5, UI.CardSection)
	ns.MemberCard.SECTION_ICONS.gear = "apparel"
end

if ns.addon then
	ns.addon.ItemLevelCard = UI
	if ns.Bus then
		ns.Bus:On("GEAR_UPDATED", function() if ns.MemberCard then ns.MemberCard:Refresh() end end)
		ns.Bus:On("ITEM_LEVEL_CHANGED", function() if ns.MemberCard then ns.MemberCard:Refresh() end end)
		-- the items of an answer are kept only while the card is open (SPEC-23 §6.2)
		ns.Bus:On("MEMBER_CARD_CLOSED", function(guid) if ns.ItemLevel then ns.ItemLevel:Forget(guid) end end)
	end
end
