-- ActionsQuick: the quick action of a row of the Action Center (issue #490; SPEC-13 §2.5). Lua 5.1.
-- A quick action is one the row's own page already has: each press below calls the page's function, so the permission
-- checks (the four-eyes rule of the bank among them) and the "press, then Confirm" are the page's. Nothing here writes
-- a record or talks to the game by itself. A builder returns nil when the row has no safe quick action: it keeps the
-- click that opens its view.
--   quick = { id,       -- changes when the action itself changes
--             label,    -- translated
--             icon,     -- of the label's key (docs/specs/ui-icons.md)
--             tip,      -- optional: what it does, in the button's tooltip
--             ask,      -- optional: the question, in the tooltip while it waits for Confirm
--             press,    -- function() -> "armed" (press again to confirm), true, or false
--             armed,    -- optional: function() -> true while it waits for Confirm
--             disarm }  -- optional: function(): takes the question back
--   Quick.Group(listingId, name)   Accept a request to the player's own open listing
--   Quick.Bank(request)            Approve, or Fulfilled, for an officer (a row of Data/BankRequests.lua :List)
--   Quick.Poll(pollId)             Open poll
--   Quick.Order(order)             Accept, Handed over or Received (a row of Data/Orders.lua)
--   Quick.Auction(auction, kind)   Sold to <name> ("sell"), Deal done ("won") (a row of Data/Auction.lua)
local ADDON_NAME, ns = ...
ns = ns or {}
local Quick = {}
ns.ActionsQuick, ns.modules = Quick, ns.modules or {}
ns.modules.ActionsQuick = Quick

local L = ns.L
local ipairs, tostring = ipairs, tostring

local function say(text) if ns.addon and text then ns.addon:Print(text) end end
local function icon(key) return ns.Assets.ActionIcon(key) end
local function contains(list, value)
	for _, v in ipairs(list or {}) do if v == value then return true end end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- Groups: Accept
---------------------------------------------------------------------------------------------------------------------
-- The request of `name` as the page shows it, or nil when Accept needs the page: another listing, a request that is
-- gone, several roles to choose among (or no free slot), or a player on the private blacklist, whose mark and reason
-- the page shows next to the button.
local function applicant(listing, name)
	local Model = ns.GroupsModel   -- Requests and Answer come from UI/GroupsCreateModel.lua
	if not (Model and Model.Requests) then return nil end
	local rec = Model.Own()
	if not rec or rec.id ~= listing then return nil end
	for _, r in ipairs(Model.Requests(rec)) do
		if r.name == name then
			if #r.fits ~= 1 or r.black then return nil end
			return r
		end
	end
	return nil
end

-- With the M18 finder the page opens a box and Send invites: the second press here is that Send, without a message. The
-- page before it invites at the first click, and so does this.
function Quick.Group(listing, name)
	local r = applicant(listing, name)
	if not r then return nil end
	local finder = ns.Groups.FinderOn()
	local key = "group:" .. listing .. ":" .. name
	return {
		id = "accept", label = L["GRP_ACCEPT"], icon = icon("GRP_ACCEPT"),
		tip = finder and L["ACT_QUICK_ACCEPT_TIP"]:format(r.short) or nil,
		ask = finder and L["ACT_QUICK_ACCEPT_ASK"]:format(r.short) or nil,
		armed = function() return ns.Widgets.IsArmed(Quick, key) end,
		disarm = function() if ns.Widgets.IsArmed(Quick, key) then Quick.confirmArm = nil end end,
		press = function()
			if finder and not ns.Widgets.Confirmed(Quick, key) then return "armed" end
			if not applicant(listing, name) then
				say(L["ACT_QUICK_CHANGED"])
				return false
			end
			-- the invitation goes out here, in the click (GRP-07)
			local ok, line
			if finder then
				ok, line = ns.GroupsModel.Answer(name, true)
			else
				ok, line = ns.GroupsModel.Accept(name)
			end
			if line ~= L["GRP_ERR_BLOCKED"] then say(line) end   -- a blocked call already said so
			return ok
		end,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- Bank: Approve, Fulfilled
---------------------------------------------------------------------------------------------------------------------
local BANK = { open = { "approved", "BANKREQ_APPROVE" }, approved = { "fulfilled", "BANKREQ_FULFILL" } }

-- `request.moves` is empty for a member; `request.blocked` holds the four-eyes rule (BANK-30). Reject asks for a reason:
-- it stays on the page.
function Quick.Bank(request)
	local step = BANK[request.status]
	if not step then return nil end
	local action, label = step[1], step[2]
	if not contains(request.moves, action) or (request.blocked and request.blocked[action]) then return nil end
	local id = request.id
	local key = id .. ":" .. action
	local function page() return ns.BankRequestsView end
	return {
		id = action, label = L[label], icon = icon(label),
		ask = page() and page().CONFIRMED[action] and L["ACT_QUICK_FULFILL_ASK"] or nil,
		armed = function() return ns.Widgets.IsArmed(page(), key) end,
		disarm = function() if ns.Widgets.IsArmed(page(), key) then page().confirmArm = nil end end,
		-- the page's click: it confirms what the page confirms and says in the chat why it was refused
		press = function() return page().Click({ id = id }, action) end,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- Polls: Open poll
---------------------------------------------------------------------------------------------------------------------
-- A vote needs a choice and cannot be changed: it is given on the page.
function Quick.Poll(id)
	return {
		id = "open", label = L["ACT_OPEN_POLL"], icon = icon("ACT_OPEN_POLL"),
		press = function() return ns.PollsView ~= nil and ns.PollsView:Open(id) end,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- Orders and auctions: the page's next step, with its question
---------------------------------------------------------------------------------------------------------------------
local function pageStep(view, id, action, guid, spec)
	spec.armed = function() local v = view() return v ~= nil and v:IsArmed(id, action, guid) end
	spec.disarm = function()
		local v = view()
		if not (v and v:IsArmed(id, action, guid)) then return end
		v.armed = nil
		if v.Redraw then v:Redraw() end
	end
	spec.press = function()
		local v = view()
		if not v then return false end
		local result = v:Press(id, action, guid)
		if result == false then say(v.error) end
		return result
	end
	return spec
end

local ORDER_STEPS = { accept = true, handed = true, received = true }

function Quick.Order(order)
	local action = order.actions and order.actions[1]
	if not ORDER_STEPS[action] then return nil end
	local label = "ORD_DO_" .. action:upper()
	return pageStep(function() return ns.OrdersView end, order.id, action, nil,
		{ id = action, label = L[label], icon = icon(label), ask = L["ORD_ASK_" .. action:upper()] })
end

local AUCTION_STEPS = { sell = { "sell", "AUC_DO_SELL" }, won = { "confirm", "AUC_DO_CONFIRM" } }

function Quick.Auction(auction, kind)
	local step = AUCTION_STEPS[kind]
	if not step then return nil end
	local action, label = step[1], step[2]
	for _, a in ipairs(auction.actions or {}) do
		if a.action == action then
			local name = a.guid and ns.Auction.NameOf(a.guid) or nil
			local safe = tostring(name or "?"):gsub("|", "||")
			return pageStep(function() return ns.AuctionView end, auction.id, action, a.guid,
				{ id = action, label = ns.AuctionView.ActionText(auction, action, name), icon = icon(label),
					ask = L["AUC_ASK_" .. action:upper()]:format(safe) })
		end
	end
	return nil
end

if ns.addon then ns.addon.ActionsQuick = Quick end

-- The rows of the Action Center ask for their quick action by name (Core/Pages.lua).
local function offer(name, builder)
	ns.Pages.Register(name, function(...)
		local Q = ns.ActionsQuick
		if Q then return Q[builder](...) end
	end)
end
offer("quick.auction", "Auction")
offer("quick.bank", "Bank")
offer("quick.group", "Group")
offer("quick.order", "Order")
offer("quick.poll", "Poll")
