-- MemberCard: the card of the selected member (SPEC-05 §2). Lua 5.1.
-- A click on a row of the Roster table (Bus: ROSTER_SELECT) opens the card. In the Accord window it is a detail window of
-- its own beside the window (owner, 2026-11-27: the table keeps its whole width), on the right, or on the left when the
-- screen has no room; in the guild window's panel it goes to the right of the table in a wide panel, over the table in a
-- narrow one, with a Back button there.
--
-- Card.Describe(entry) is a plain function of the roster entry, the account groups and the notes permission, so the
-- content is covered by offline tests; the frame only draws what it returns:
--   { guid, title, subtitle, classFile, notInGuild, badges = { { text, tone } },
--     actions = { { id, label, icon, tip?, note?, onClick } },
--     sections = { { id, title, count?, lines = { { text, muted, guid } } } } }
-- Commands are buttons (usability pass, 2026-11-30): the row under the badges (Whisper and Invite for another member of
-- the guild, then the lines a section marks `top`), and in a section every line marked `button`. A line that opens or
-- copies something is a line of at least 32 points with an icon before it.
-- Drawn with the widget kit (M6.13) as a side sheet of Material 3 (M12.7, docs/specs/ui-style.md §9.6): Widgets.SideSheet
-- (surface-1, radius 16, a header of 72, padding 24, 16 in the guild window's panel) with the class mark, the name in the
-- class colour, Widgets.Badges (online, main, alt, addon) and one inner Widgets.Card per section; a long card scrolls with
-- the mouse wheel.
-- Sections: Details (zone, last online, rank, public note, the officers' note only when the game lets the player read it,
-- the addon), Professions (each with where it comes from: the game, the member's own addon, the player's own),
-- Characters of the same account (all of them, also outside the guild; a line with a `guid` opens that character's card),
-- and what later steps add with Card.AddSection (contacts, likes, social index).
local ADDON_NAME, ns = ...
ns = ns or {}
local Card = {}
ns.MemberCard, ns.modules = Card, ns.modules or {}
ns.modules.MemberCard = Card

local L, Widgets, Theme, Model = ns.L, ns.Widgets, ns.Theme, ns.RosterModel
local type, ipairs, pairs, max, min, floor = type, ipairs, pairs, math.max, math.min, math.floor

Card.WIDTH = 290           -- beside or over the table in the guild window's panel
Card.ROLE_ICON = 16
Card.INDENT = 20             -- the room of the mark before the name
Card.DETACHED_WIDTH = 400  -- the detail window beside the Accord window (a side sheet: at most 400)
Card.DETACH = true         -- in the Accord window the card is a window of its own (the tests switch it off for the panel)
Card.GAP = 8
Card.WIDE = 760            -- a panel at least this wide has room for the card beside the table
Card.PAD = 24              -- the side sheet's padding
Card.DENSE_PAD = 16        -- in the narrower panel of the guild window
Card.INNER = 16            -- padding inside a section card
Card.LINE_GAP = 4
Card.SECTION_GAP = 12
Card.BADGES = 28           -- the room of the badges' row under the header
Card.WHEEL = 36            -- pixels per wheel notch
Card.BAR = 12              -- the scroll bar's width, inside the sheet's right padding
Card.BAR_INSET = 2         -- from the sheet's right edge
Card.BUTTON = Widgets.HEIGHT.small   -- a command's button, and the smallest height of a line that can be clicked
Card.ICON = 16             -- the icon before a line that can be clicked, and before a section's heading
-- The picture of each section's heading, by its id; a section without one has "info".
Card.SECTION_ICONS = { details = "info", professions = "construction", account = "group", contacts = "contacts",
	likes = "favorite", social = "forum", onotes = "menu_book", trial = "hourglass_top", absence = "event_busy",
	mentors = "school", market = "storefront", timeline = "timeline", fdcp = "paid", security = "security",
	warnings = "warning" }   -- the number of warnings of the guild events (M32.9)

Card.CONTACTS_ORDER = 4    -- the contacts' place among the added sections (the equipment comes before them, #492)
Card.extra = {}            -- later steps: { { id, order, fn(entry) -> section | nil } }

-- A module adds a section to every card: fn(entry) returns { id, title, lines } or nil.
function Card.AddSection(id, order, fn)
	for _, s in ipairs(Card.extra) do
		if s.id == id then s.order, s.fn = order, fn return end
	end
	Card.extra[#Card.extra + 1] = { id = id, order = order, fn = fn }
end

-- A line of a section: text, muted (grey), guid (a click opens that character's card) or onClick (any other action;
-- `action` colours it as one); a line may also carry `tip` (tooltip lines shown on hover), `prov` (a provenance info,
-- Data/Provenance.lua: the line gets the label of its source at the right, M7.2), `icon` (before a line that can be
-- clicked, instead of the chevron; the button's own), `button` (the line is a command: a button with `text`) and `top` (an
-- id: the command is a button of the top row, with `label` as its short text and `note` as a warning under the row).
local function line(text, muted, guid, onClick, action, prov)
	return { text = text, muted = muted or nil, guid = guid, onClick = onClick, action = action or nil, prov = prov }
end

local function now() return ns.Compat and ns.Compat.ServerTime() or time() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text):gsub("|", "||")) end

---------------------------------------------------------------------------------------------------------------------
-- Whisper and Invite
---------------------------------------------------------------------------------------------------------------------
-- Another member of the guild, as the roster has them at the moment of the click.
local function member(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if not e or e.notInGuild or not e.name or guid == ns.Compat.Player.GUID() then return nil end
	return e
end

-- Opens the chat box with a whisper to the member typed in: the player writes it and sends it (Data/Reach.lua, the one
-- door of every view, issue #455).
function Card:Whisper(guid)
	if not member(guid) then return false end
	return ns.Reach.WhisperSay(guid)
end

-- Invites the member to the player's group; says in chat why it cannot, also when the game refused the call.
function Card:Invite(guid)
	if not member(guid) then return false end
	return ns.Reach.InviteSay(guid)
end

---------------------------------------------------------------------------------------------------------------------
-- The rows of the tables (review U-06): left click opens the member card, right click the row's menu
---------------------------------------------------------------------------------------------------------------------
-- The GUID of a card for `ref`, a GUID or a character's name; nil when there is none (not in the guild any more).
function Card.Resolve(ref)
	if type(ref) ~= "string" or ref == "" then return nil end
	if Card.EntryFor(ref) then return ref end
	local e = ns.Roster and ns.Roster:ByName(ref)
	return e and e.guid or nil
end

-- Opens the card of `ref` from any view: the card stands on the Roster, which is opened first.
function Card:Open(ref)
	local guid = Card.Resolve(ref)
	if not guid then return false end
	if ns.Shell then ns.Shell:OpenView("roster") end
	return self:ShowGUID(guid)
end

-- The menu items for the members a row names: one member has its card, Whisper and Invite (the two only for another
-- member of the guild) and gives its name for the menu's header; several have one card each.
function Card.MenuItems(refs)
	local found, seen = {}, {}
	for _, ref in ipairs(refs or {}) do
		local guid = Card.Resolve(ref)
		if guid and not seen[guid] then
			seen[guid] = true
			local e = Card.EntryFor(guid)
			found[#found + 1] = { guid = guid, name = escape(e.short or e.name or "?") }
		end
	end
	local items = {}
	if #found == 1 then
		local guid = found[1].guid
		items[1] = { text = L["ROW_MENU_CARD"], onClick = function() Card:Open(guid) end }
		if member(guid) then
			items[2] = { text = L["NEW_WHISPER"], onClick = function() Card:Whisper(guid) end }
			items[3] = { text = L["NEW_INVITE"], onClick = function() Card:Invite(guid) end }
		end
		return items, found[1].name
	end
	for _, m in ipairs(found) do
		local guid = m.guid
		items[#items + 1] = { text = L["ROW_MENU_CARD_OF"]:format(m.name), onClick = function() Card:Open(guid) end }
	end
	return items, nil
end

-- Adds to a row's tooltip what its clicks do, when `ref` has a card.
function Card.ClickHint(lines, ref)
	if lines and Card.Resolve(ref) then lines[#lines + 1] = { text = L["ROW_TIP_CLICK"], token = "text-3" } end
	return lines
end

---------------------------------------------------------------------------------------------------------------------
-- Content
---------------------------------------------------------------------------------------------------------------------
local function detailsSection(e)
	local lines = {}
	if e.notInGuild then
		lines[#lines + 1] = line(L["CARD_NOT_IN_GUILD"], true)
		-- the guild the character's own account says it is in, and when it last logged in (SPEC-11 §2.4)
		local P = ns.Provenance
		if e.altGuild and e.altGuild.guild ~= nil then
			lines[#lines + 1] = line(P.AltGuildText(e.altGuild), true, nil, nil, nil, P.AltGuildInfo(e.altGuild))
		end
	else
		if e.zone and e.zone ~= "" then lines[#lines + 1] = line(L["CARD_ZONE"]:format(e.zone)) end
		if e.online then lines[#lines + 1] = line(L["CARD_ONLINE"])
		else lines[#lines + 1] = line(L["CARD_LAST_ONLINE"]:format(Model.LastOnlineText(e.lastOnlineHours)), true) end
		if e.rankName then lines[#lines + 1] = line(L["CARD_RANK"]:format(e.rankName)) end
		local role = Model.RoleLine(e)
		if role then lines[#lines + 1] = line(role) end
		if e.note and e.note ~= "" then lines[#lines + 1] = line(L["CARD_NOTE"]:format(e.note)) end
		-- the officers' note only for those the game lets read it (the client may hand it over anyway)
		local canView = ns.Compat and ns.Compat.Guild.CanViewOfficerNote()
		if canView and e.officerNote and e.officerNote ~= "" then lines[#lines + 1] = line(L["CARD_OFFICER_NOTE"]:format(e.officerNote)) end
	end
	if e.hasAddon then
		lines[#lines + 1] = line(e.addonVersion and L["CARD_ADDON_VERSION"]:format(e.addonVersion) or L["CARD_ADDON"], true, nil, nil, nil,
			e.addonVersion and { source = "shared", observedAt = e.addonTime, author = e.addonAuthor, set = "addonVersion" } or nil)
	elseif not e.notInGuild then
		lines[#lines + 1] = line(L["CARD_NO_ADDON"], true)
	end
	return { id = "details", title = L["CARD_DETAILS"], lines = lines }
end

local function professionsSection(e)
	local lines, count = {}, 0
	for _, p in ipairs(e.professions or {}) do
		-- a click opens the member's recipes for this profession (PRO-02)
		local open = e.guid and function()
			if ns.RecipeView then ns.RecipeView:Open(e.guid, ns.RecipeView.SkillLineOf(e, p)) end
		end or nil
		lines[#lines + 1] = line(Model.ProfessionText(p), p.source == "shared", nil, open, nil, ns.Provenance.ProfessionInfo(p))
		count = count + 1
		-- an order with this member for this profession (#479): the New order window, the recipe picked there
		local Orders = ns.OrdersView
		local skill = Orders and not e.notInGuild and ns.RecipeView and ns.RecipeView.SkillLineOf(e, p) or nil
		if skill and Orders:CanAsk(e.guid, skill) then
			local guid = e.guid
			local ask = line(L["CR_REQUEST"], false, nil, function() Orders:RequestFrom(guid, skill) end, true)
			ask.button, ask.icon = true, ns.Assets.ActionIcon("CR_REQUEST")
			lines[#lines + 1] = ask
		end
	end
	if #lines == 0 then lines[1] = line(e.hasAddon and L["CARD_NO_PROF_ADDON"] or L["CARD_NO_PROF"], true) end
	return { id = "professions", title = L["CARD_PROFESSIONS"], lines = lines, count = count > 0 and count or nil }
end

local function accountSection(e)
	local g = ns.Accounts and e.guid and ns.Accounts:GroupOf(e.guid) or nil
	local lines = {}
	if g then
		for _, m in ipairs(g.members) do
			if m.guid ~= e.guid then
				local re = ns.Roster and ns.Roster:ByGUID(m.guid)
				local classFile = m.classFile or (re and re.classFile) or (m.classID and ns.Roster.ClassFile(m.classID)) or nil
				-- the name in the class colour with only the level; main, guild and hint on a smaller line under it
				-- (owner, 2026-11-27: the class name was redundant with the colour, the guild status crowded the line)
				local text = (m.name or "?") .. (m.level and (" (" .. tostring(m.level) .. ")") or "")
				local tags = {}
				if m.isMain then tags[#tags + 1] = L["CARD_MAIN"] end
				local ag = not m.inGuild and not m.hint and m.altGuild or nil
				if not m.inGuild then tags[#tags + 1] = ns.Provenance.AltGuildText(ag) end
				if m.hint then tags[#tags + 1] = L["CARD_HINT"] end
				-- joined by the BattleTag alone (review DAT-06): what a client says, not proved
				if ns.Accounts.ByBattleTagOnly and ns.Accounts:ByBattleTagOnly(e.guid, m.guid) then tags[#tags + 1] = L["CARD_BY_BATTLETAG"] end
				local ln = line(text, not m.inGuild, m.guid, nil, nil,
					m.hint and { source = "note", member = m.name } or ns.Provenance.AltGuildInfo(ag)
					or { source = "shared", observedAt = g.time, author = g.author })
				ln.classFile = classFile
				ln.sub = #tags > 0 and table.concat(tags, " · ") or nil
				lines[#lines + 1] = ln
			end
		end
	end
	local others = #lines
	if #lines == 0 then
		lines[1] = line(L["CARD_NO_ALTS"], true)
	elseif g.main == e.guid then
		table.insert(lines, 1, line(L["CARD_THIS_IS_MAIN"], true))
	end
	-- one of the player's own characters: it can be made the main of the account (Accounts:SetMain, shared at once)
	local A = ns.Accounts
	if A and e.guid and A:Main() ~= e.guid then
		for _, c in ipairs(A:OwnChars()) do
			if c.guid == e.guid then
				local make = line(L["CARD_MAKE_MAIN"], false, nil, function()
					if A:SetMain(e.guid) then Card:Refresh() end
				end, true)
				make.button, make.icon = true, "star"
				lines[#lines + 1] = make
				break
			end
		end
	end
	return { id = "account", title = L["CARD_ACCOUNT"], lines = lines, count = others > 0 and others or nil }
end

-- Contacts (SPEC-05 §4): the BattleTag and Discord name a click copies, whether they are already a friend, and the
-- friend request button.
local function contactsSection(e)
	local C = ns.Contacts
	if not C or e.notInGuild then return nil end
	local lines = {}
	local c = C:Of(e.guid)
	local function copy(text, title) return function() if ns.CopyBox then ns.CopyBox:Open(text, title) end end end
	if c and c.battleTag then
		lines[#lines + 1] = line(L["CARD_BATTLETAG"]:format(C.Escape(c.battleTag)), false, nil, copy(c.battleTag, L["COPY_TITLE_BATTLETAG"]), nil,
			{ source = "shared", observedAt = c.battleTagTime, author = c.battleTagAuthor, set = "contacts" })
		lines[#lines].icon = "person_add"   -- the name to add as a friend: a click copies it (owner, 2026-11-30)
	end
	if c and c.discord then
		local fmt = c.discordSource == "native" and L["CARD_DISCORD_NATIVE"] or L["CARD_DISCORD"]
		lines[#lines + 1] = line(fmt:format(C.Escape(c.discord)), false, nil, copy(c.discord, L["COPY_TITLE_DISCORD"]), nil,
			c.discordSource == "native" and { source = "native" }
			or { source = "shared", observedAt = c.discordTime, author = c.discordAuthor, set = "contacts" })
		lines[#lines].icon = "person_add"   -- the name to add as a friend: a click copies it (owner, 2026-11-30)
	end
	if #lines == 0 then lines[1] = line(e.hasAddon and L["CARD_NO_CONTACTS"] or L["CARD_NO_CONTACTS_ADDON"], true) end
	local friend = C:Friendship(e.guid)
	if friend then lines[#lines + 1] = line(L[friend == "bnet" and "CARD_FRIEND_BNET" or "CARD_FRIEND_CHARACTER"]) end
	if C:CanSendFriendRequest(e) then
		local add = line(L["CARD_ADD_FRIEND"], false, nil, function() C:SendFriendRequest(e) end, true)
		add.top, add.label, add.icon = "friend", L["CARD_ACT_FRIEND"], "person_add"
		lines[#lines + 1] = add
	end
	return { id = "contacts", title = L["CARD_CONTACTS"], lines = lines }
end

-- The badges under the name: where the member stands (online / not in the guild), their place in the account (main / alt)
-- and the addon. Texts are short and shown in capitals by the badge.
function Card.Badges(e)
	local out = {}
	if e.notInGuild then out[#out + 1] = { text = L["NOT_IN_GUILD_SHORT"], tone = "warn" }
	elseif e.online then out[#out + 1] = { text = L["ONLINE"], tone = "ok" } end
	local g = ns.Accounts and e.guid and ns.Accounts:GroupOf(e.guid) or nil
	if g and #g.members > 1 then
		if g.main == e.guid then out[#out + 1] = { text = L["CARD_MAIN"], tone = "accent" }
		else out[#out + 1] = { text = L["CARD_ALT"], tone = "neutral" } end
	end
	if e.hasAddon then out[#out + 1] = { text = e.addonVersion or L["COL_ADDON"], tone = "neutral" } end
	return out
end

-- The commands of the top row: Whisper and Invite for another member of the guild, then the lines of the sections that
-- are marked `top`, in the order of the sections.
local function actionsOf(e, sections)
	local out = {}
	if e.guid and e.name and not e.notInGuild and not e.isSelf and e.guid ~= ns.Compat.Player.GUID() then
		local guid = e.guid
		out[#out + 1] = { id = "whisper", label = L["NEW_WHISPER"], icon = "chat", onClick = function() Card:Whisper(guid) end }
		out[#out + 1] = { id = "invite", label = L["NEW_INVITE"], icon = "person_check",
			tip = not e.online and L["QUESTS_INVITE_OFFLINE"]:format(escape(e.short or e.name)) or nil,
			onClick = function() Card:Invite(guid) end }
	end
	for _, s in ipairs(sections) do
		for _, ln in ipairs(s.lines) do
			if ln.top then
				out[#out + 1] = { id = ln.top, label = ln.label or ln.text, icon = ln.icon, tip = ln.text, note = ln.note,
					onClick = ln.onClick }
			end
		end
	end
	return out
end

function Card.Describe(e)
	if type(e) ~= "table" then return nil end
	local classColor = e.classFile
	local className = ns.Roster.ClassName(e.classFile)
	local parts = {}
	if e.level then parts[#parts + 1] = L["CARD_LEVEL"]:format(e.level) end
	if className then parts[#parts + 1] = className end
	local d = {
		guid = e.guid, title = e.short or e.name or "?", subtitle = table.concat(parts, " "), classFile = classColor,
		notInGuild = e.notInGuild == true, sections = {},
	}
	d.badges = Card.Badges(e)
	local Model = ns.RosterModel
	d.roles = Model and Model.RoleIcons(e) or nil
	d.sections[1] = detailsSection(e)
	d.sections[2] = professionsSection(e)
	d.sections[3] = accountSection(e)
	local extras = { { order = Card.CONTACTS_ORDER, fn = contactsSection } }
	for _, x in ipairs(Card.extra) do extras[#extras + 1] = x end
	table.sort(extras, function(a, b) return a.order < b.order end)
	for _, x in ipairs(extras) do
		local ok, section = pcall(x.fn, e)
		if ok and type(section) == "table" and type(section.lines) == "table" then d.sections[#d.sections + 1] = section end
	end
	d.actions = actionsOf(e, d.sections)
	-- a section that holds only commands of the top row draws no card of its own (the blacklist's Add, M19.10)
	for i = #d.sections, 1, -1 do
		local only = #d.sections[i].lines > 0
		for _, ln in ipairs(d.sections[i].lines) do if not ln.top then only = false end end
		if only then table.remove(d.sections, i) end
	end
	return d
end

-- The entry to describe for a GUID: the roster's, else a character the account lists outside the guild.
function Card.EntryFor(guid)
	if type(guid) ~= "string" then return nil end
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if e then return e end
	local g = ns.Accounts and ns.Accounts:GroupOf(guid)
	local m = g and g.byGUID[guid]
	if m then return Model.PseudoEntry(m) end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------------------------------------------------
local function classColor(classFile)
	local c = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

function Card:Build(parent)
	local f = Widgets.SideSheet(parent, { width = Card.WIDTH, height = 200, indent = Card.INDENT, onClose = function() Card:Close() end,
		closeLabel = L["WINDOW_CLOSE"] })
	f:Hide()
	f:EnableMouse(true)
	f:EnableMouseWheel(true)
	f.mark = Widgets.ClassMark(f, 12)
	f.role = ns.RosterView.NewRoleIcons(f, Card.ROLE_ICON)   -- the table's role icons, in the square's place (owner, 2026-11-28)
	-- on a narrow panel, the Back button takes the place of the close button
	f.back = Widgets.Button(f, { icon = ns.Assets.ActionIcon("CARD_BACK"), text = L["CARD_BACK"], style = "text", dense = true, onClick = function() Card:Close() end })
	f.badges = {}
	f.actions = {}   -- the buttons of the top row, one per command id
	f.buttons = {}   -- the buttons of the commands inside the sections, pooled
	f.note = Theme.NewText(f, "Small", "warn")
	f.note:SetJustifyH("LEFT")
	f.note:SetWordWrap(true)
	f.note:Hide()
	-- the sections scroll under the header: a clipping frame holds them and their lines
	f.content = CreateFrame("Frame", nil, f)
	if f.content.SetClipsChildren then f.content:SetClipsChildren(true) end
	f.sections, f.items = {}, {}
	-- the kit's scroll bar (#460), in points: in the right padding, so it covers no section
	f.bar = Widgets.ScrollBar(f, function() return Card.contentHeight or 0, f.content:GetHeight() or 0, Card.scroll or 0 end,
		function(offset) Card:ScrollTo(offset) end, { hit = Card.BAR, page = true })
	f.bar:SetPoint("TOPRIGHT", f.content, "TOPRIGHT", -Card.BAR_INSET, 0)
	f.bar:Hide()
	f:SetScript("OnMouseWheel", function(_, delta) Card:ScrollBy(-delta * Card.WHEEL) end)
	f:SetScript("OnShow", function() Card:Layout() end)
	self.frame = f
	return f
end

-- An inner card per section, pooled: a surface-2 card with the heading (and a count badge) at its top.
local function section(f, i)
	local s = f.sections[i]
	if s then return s end
	s = Widgets.Card(f.content, { fill = "surface-2" })
	s:SetFrameLevel((f.content:GetFrameLevel() or 1) + 1)
	s.heading = Theme.NewText(s, "label-medium", "accent-text")
	s.heading:SetJustifyH("LEFT")
	s.heading:SetPoint("TOPLEFT", s, "TOPLEFT", Card.INNER + Card.ICON + 6, -Card.INNER)
	s.icon = Widgets.Icon(s, "info", Card.ICON, "accent-text")
	s.icon:SetPoint("RIGHT", s.heading, "LEFT", -6, 0)
	s.count = Widgets.Badge(s, "", "neutral")
	s.count:SetPoint("TOPRIGHT", s, "TOPRIGHT", -Card.INNER, -Card.INNER + 2)
	s.count:Hide()
	f.sections[i] = s
	return s
end

-- Items are pooled: a line of a section is a button (a link to another character, an action, a tooltip) with its text.
local function item(f, i)
	local it = f.items[i]
	if it then return it end
	it = CreateFrame("Button", nil, f.content)
	it:SetFrameLevel((f.content:GetFrameLevel() or 1) + 3)
	it.text = Theme.NewText(it, "Small", "text-1")
	it.text:SetJustifyH("LEFT")
	it.text:SetPoint("TOPLEFT", it, "TOPLEFT", 0, 0)
	it.sub = Theme.NewText(it, "MonoSmall", "text-3")   -- the second, smaller line of a character (guild, main)
	it.sub:SetJustifyH("LEFT")
	it.sub:SetPoint("TOPLEFT", it.text, "BOTTOMLEFT", 0, -2)
	it.sub:Hide()
	it.prov = Widgets.Provenance(it)   -- the label of the source, at the right of a line that has `prov` (M7.2)
	it.prov:SetPoint("TOPRIGHT", it, "TOPRIGHT", 0, 0)
	it.icon = Widgets.Icon(it, "chevron", Card.ICON, "accent-text")   -- what a click on the line does
	it.icon:Hide()
	Widgets.RowHover(it)   -- a line that can be clicked or has a tooltip takes the mouse (a state layer)
	it:SetScript("OnClick", function(self)
		if self.guid then Card:ShowGUID(self.guid)
		elseif self.onClick then self.onClick(self) end
	end)
	Widgets.Tooltip.Attach(it, function(self) return self.tip end, "LEFT")
	f.items[i] = it
	return it
end

-- The button of a command inside a section (the i-th of the layout).
local function lineButton(f, i)
	local b = f.buttons[i]
	if b then return b end
	b = Widgets.Button(f.content, { text = "", style = "tonal", height = Card.BUTTON, icon = "chevron",
		onClick = function(self) if self.onAction then self.onAction(self) end end })
	b:SetFrameLevel((f.content:GetFrameLevel() or 1) + 3)
	f.buttons[i] = b
	return b
end

-- Places the commands of the top row from `y` down, wrapping at `width`, and the warning of an armed one under them.
-- Returns where the room after them starts.
local function layoutActions(f, d, pad, width, y)
	local shown, used, note = {}, {}, nil
	for _, a in ipairs(d.actions or {}) do
		local b = f.actions[a.id]
		if not b then
			b = Widgets.Button(f, { text = a.label, style = "tonal", height = Card.BUTTON, icon = a.icon,
				onClick = function(self) if self.onAction then self.onAction(self) end end })
			Widgets.Tooltip.Attach(b, function(self) return self.tip end, "BOTTOM")
			f.actions[a.id] = b
		end
		b.onAction, b.tip = a.onClick, a.tip
		b:SetLabel(a.label)
		b:Show()
		shown[#shown + 1], used[a.id] = b, true
		note = note or a.note
	end
	for id, b in pairs(f.actions) do if not used[id] then b:Hide() end end
	if #shown > 0 then y = y + Widgets.Flow(f, shown, width, Card.BUTTON, Card.GAP, pad, y) + Card.SECTION_GAP end
	f.note:SetShown(note ~= nil)
	if note then
		f.note:ClearAllPoints()
		f.note:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y + 4)
		f.note:SetWidth(width)
		f.note:SetText(note)
		y = y + max(14, f.note:GetStringHeight() or 14) + Card.GAP
	end
	return y
end

-- The token of a line: actions and links to other characters are the accent, muted lines text-3, the rest text-1.
local function lineToken(ln)
	if ln.token then return ln.token end
	if ln.action or ln.guid then return "accent-text" end
	return ln.muted and "text-3" or "text-1"
end

local function layoutBadges(f, d, pad, y)
	local x = pad
	for i, b in ipairs(d.badges or {}) do
		local badge = f.badges[i]
		if not badge then
			badge = Widgets.Badge(f, ns.Normalize.Upper(b.text), b.tone)
			f.badges[i] = badge
		end
		badge:SetBadge(ns.Normalize.Upper(b.text), b.tone)
		badge:ClearAllPoints()
		badge:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
		badge:Show()
		x = x + (badge:GetWidth() or 40) + 8
	end
	for i = #(d.badges or {}) + 1, #f.badges do f.badges[i]:Hide() end
end

function Card:Layout()
	local f, d = self.frame, self.description
	if not f or not d then return end
	local width = (f:GetWidth() or 0)
	if width < 100 then width = Card.WIDTH end
	local pad = self.detached and Card.PAD or Card.DENSE_PAD
	if f.pad ~= pad then f:SetPad(pad) end
	local inner = width - 2 * pad
	local text = inner - 2 * Card.INNER
	f.mark:ClearAllPoints()
	f.mark:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -20)
	f.back:ClearAllPoints()
	f.back:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(pad - 8), -(f.header - 36) / 2)
	f.title:SetText(d.title)
	f.indent = Card.INDENT + (d.roles and d.roles[2] and Card.ROLE_ICON + ns.RosterView.ROLE_GAP or 0)   -- room for the second icon
	-- the name ends before the close button, or before the Back button
	f:SetTitleEnd(self.narrow and (pad + (f.back:GetWidth() or 64)) or (pad + 32))
	Theme.ClassText(f.title, classColor(d.classFile))
	f.role:ClearAllPoints()
	f.role:SetPoint("TOPLEFT", f, "TOPLEFT", pad - 2, -18)
	if ns.RosterView.ShowRoleIcons(f.role, d) then
		Widgets.ClearClassMark(f.mark)
	else
		if d.classFile then Widgets.PaintClassMark(f.mark, classColor(d.classFile)) else Widgets.ClearClassMark(f.mark) end
	end
	f.subtitle:SetText(d.subtitle or "")
	f.back:SetShown(self.narrow == true)
	f.close:SetShown(self.narrow ~= true)
	layoutBadges(f, d, pad, f.header)
	-- the sections start under the header, the badges and the commands, when there are some
	self.top = layoutActions(f, d, pad, inner, f.header + ((d.badges and #d.badges > 0) and Card.BADGES or 0))
	f.content:ClearAllPoints()
	f.content:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -self.top)
	f.content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 12)
	local y, n, m = 0, 0, 0
	for si, sec in ipairs(d.sections) do
		local card = section(f, si)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", f.content, "TOPLEFT", pad, -(y - (self.scroll or 0)))
		card:SetWidth(inner)
		card.heading:SetText(ns.Normalize.Upper(sec.title or ""))
		ns.Assets.SetIcon(card.icon, Card.SECTION_ICONS[sec.id] or "info")
		if sec.count then card.count:SetBadge(tostring(sec.count), "neutral") card.count:Show() else card.count:Hide() end
		local top = y
		local ly = y + Card.INNER + 20
		for _, ln in ipairs(sec.lines) do
			if ln.top then   -- a button of the top row
			elseif ln.button then
				m = m + 1
				local b = lineButton(f, m)
				b.onAction = ln.onClick
				ns.Assets.SetIcon(b.icon, ln.icon or "chevron")
				b.fit = true
				b:SetLabel(ln.text)
				if b:GetWidth() > text then b:SetWidth(text) end
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", f.content, "TOPLEFT", pad + Card.INNER, -(ly - (self.scroll or 0)))
				b:Show()
				ly = ly + Card.BUTTON + Card.LINE_GAP
			else
				n = n + 1
				local it = item(f, n)
				it.guid, it.onClick, it.tip = ln.guid, ln.onClick, ln.tip
				local click = ln.guid ~= nil or ln.onClick ~= nil
				local lead = click and (Card.ICON + 6) or 0
				local room = text - lead
				-- what comes straight from the game is the usual case and has no label (owner, 2026-11-30): its source is
				-- in the tooltip of the line
				local prov = ln.prov
				if prov and prov.source == "native" then
					it.tip, prov = it.tip or ns.Provenance.TipLines(prov), nil
				end
				it.prov:SetSource(prov)
				local dim = it.prov:IsDim()
				it.text:SetWidth(prov and max(60, room - (it.prov:GetWidth() or 0) - 8) or room)
				it.text:SetText(ln.text)
				if ln.classFile and not dim then Theme.ClassText(it.text, classColor(ln.classFile))
				else Theme.Text(it.text, dim and "text-3" or lineToken(ln)) end
				local h = max(14, it.text:GetStringHeight() or 14)
				if ln.sub then
					it.sub:SetWidth(it.text:GetWidth())
					it.sub:SetText(ln.sub)
					it.sub:Show()
					h = h + 2 + max(12, it.sub:GetStringHeight() or 12)
				else
					it.sub:SetText("")
					it.sub:Hide()
				end
				-- a line that can be clicked is at least as high as a button, its text in the middle
				local height = click and max(Card.BUTTON, h) or h
				local inset = floor((height - h) / 2)
				it.text:ClearAllPoints()
				it.text:SetPoint("TOPLEFT", it, "TOPLEFT", lead, -inset)
				it.prov:ClearAllPoints()
				it.prov:SetPoint("TOPRIGHT", it, "TOPRIGHT", 0, -inset)
				it.icon:SetShown(click)
				if click then
					ns.Assets.SetIcon(it.icon, ln.icon or "chevron")
					it.icon:ClearAllPoints()
					it.icon:SetPoint("LEFT", it, "LEFT", 0, 0)
				end
				it:ClearAllPoints()
				it:SetPoint("TOPLEFT", f.content, "TOPLEFT", pad + Card.INNER, -(ly - (self.scroll or 0)))
				it:SetSize(text, height)
				local live = click or it.tip ~= nil
				it:EnableMouse(live)
				if not live then it.hot, it.pressed = false, false Widgets.SetState(it.hover, nil) end   -- a reused line
				it:Show()
				ly = ly + height + Card.LINE_GAP
			end
		end
		local h = ly - top + Card.INNER - Card.LINE_GAP
		card:SetHeight(h)
		card:Show()
		y = top + h + Card.SECTION_GAP
	end
	for si = #d.sections + 1, #f.sections do f.sections[si]:Hide() end
	for i = n + 1, #f.items do f.items[i]:Hide() end
	for i = m + 1, #f.buttons do f.buttons[i]:Hide() end
	self.contentHeight = y
	self:PaintBar()
end

-- How far the sections can scroll: what does not fit under the header.
function Card:MaxScroll()
	local f = self.frame
	local view = f and f.content and f.content:GetHeight() or 0
	if not view or view <= 0 or not self.contentHeight then return 0 end
	return max(0, self.contentHeight - view)
end

-- The bar shows only while the sections do not fit.
function Card:PaintBar()
	local f = self.frame
	if not f then return end
	if self:MaxScroll() <= 0 then f.bar:Hide() return end
	f.bar:Paint(f.content:GetHeight())
end

function Card:ScrollBy(delta) return self:ScrollTo((self.scroll or 0) + delta) end

function Card:ScrollTo(offset)
	local target = max(0, min(offset, self:MaxScroll()))
	if target == (self.scroll or 0) then return false end
	self.scroll = target
	self:Layout()
	return true
end

-- The Accord window a detail window can stand beside, or nil (in the guild window's panel, or without a window).
function Card.DetachedHost()
	local host = ns.Shell and ns.Shell.host
	local win = ns.Window and ns.Window.frame
	if Card.DETACH and host ~= nil and host.mode == "window" and win ~= nil and win:IsShown() == true then return win end
	return nil
end

-- A detail window of its own, beside the Accord window `win`, as tall as it; it follows the window when it moves and
-- takes the side with room again once the window stops (Window.WhenMoved). Up to 400 wide: less when the screen leaves
-- less, never under the panel card's width. With room on neither side (a window almost as wide as the screen) it stands
-- over the window's right edge, on the screen, instead of hanging off it (fix 2026-11-29). Also the Quests page's panel.
function Card.PlaceDetached(f, win)
	local right, screen = win:GetRight(), UIParent and UIParent:GetWidth()
	-- the window may have a size of its own (Window.Scale): the screen in the window's units
	local own = win.GetEffectiveScale and win:GetEffectiveScale()
	local ui = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
	if type(own) == "number" and type(ui) == "number" and own > 0 and ui > 0 and type(screen) == "number" then
		screen = screen * ui / own
	end
	local room = Card.DETACHED_WIDTH
	if type(right) == "number" and type(screen) == "number" and screen > 0 then room = screen - right - Card.GAP end
	local side = room >= Card.WIDTH and "right" or nil
	if not side then
		local left = win:GetLeft()
		local leftRoom = type(left) == "number" and left - Card.GAP or Card.DETACHED_WIDTH
		if leftRoom >= Card.WIDTH then side, room = "left", leftRoom end
	end
	f:SetWidth(side and max(Card.WIDTH, min(Card.DETACHED_WIDTH, room)) or Card.WIDTH)
	if side == "right" then
		f:SetPoint("TOPLEFT", win, "TOPRIGHT", Card.GAP, 0)
		f:SetPoint("BOTTOMLEFT", win, "BOTTOMRIGHT", Card.GAP, 0)
	elseif side == "left" then
		f:SetPoint("TOPRIGHT", win, "TOPLEFT", -Card.GAP, 0)
		f:SetPoint("BOTTOMRIGHT", win, "BOTTOMLEFT", -Card.GAP, 0)
	else
		f:SetPoint("TOPRIGHT", win, "TOPRIGHT", -Card.GAP, -Card.GAP)
		f:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -Card.GAP, Card.GAP)
	end
	if f.SetFrameStrata and win.GetFrameStrata then f:SetFrameStrata(win:GetFrameStrata()) end
	f:SetFrameLevel((win:GetFrameLevel() or 1) + 5)
end

-- Where the card goes: beside the table when the panel is wide, over it when narrow.
function Card:Place()
	local f, v = self.frame, ns.RosterView and ns.RosterView.frame
	if not f or not v then return end
	local win = Card.DetachedHost()
	self.detached = win ~= nil
	f:ClearAllPoints()
	if win then
		self.narrow = false
		Card.PlaceDetached(f, win)
		return
	end
	local width = v:GetWidth() or 0
	self.narrow = width > 0 and width < Card.WIDE
	if self.narrow then
		f:SetPoint("TOPLEFT", v.toolbar, "BOTTOMLEFT", 0, -8)
		f:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0)
	else
		f:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, 0)
		f:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0)
		f:SetWidth(Card.WIDTH)
	end
	f:SetFrameLevel((v:GetFrameLevel() or 1) + 20)
end

function Card:Inset()
	if self.frame and self.frame:IsShown() and not self.narrow and not self.detached then return Card.WIDTH + 8 end
	return 0
end

function Card:Show(entry)
	local v = ns.RosterView
	if not (v and v.frame) or not entry then return false end
	if not self.frame then self:Build(v.frame) end
	if not self.entry or self.entry.guid ~= entry.guid then
		self.scroll = 0
		-- another member: what the card held only while it was open goes (the equipment of M19.6)
		if self.entry and self.entry.guid and ns.Bus then ns.Bus:Emit("MEMBER_CARD_CLOSED", self.entry.guid) end
		-- the wishes and the mentor's offer that it shows: only this member's (M39); a profession asks for its recipes when it is clicked
		if entry.guid and ns.Sync and ns.Sync.WantOf and not (ns.Demo and ns.Demo:IsActive()) then ns.Sync:WantOf(entry.guid, { "wish", "mentor" }) end
	end
	self.entry = entry
	self.description = Card.Describe(entry)
	self:Place()
	self.frame:Show()
	self:Layout()
	v:Reflow()
	return true
end

function Card:ShowGUID(guid)
	local e = Card.EntryFor(guid)
	if not e then return false end
	if ns.RosterView then ns.RosterView.selected = guid end
	return self:Show(e)
end

function Card:Close()
	if not self.frame then return end
	self.frame:Hide()
	local guid = self.entry and self.entry.guid
	self.entry, self.description = nil, nil
	if guid and ns.Bus then ns.Bus:Emit("MEMBER_CARD_CLOSED", guid) end
	if ns.RosterView then
		ns.RosterView.selected = nil
		ns.RosterView:Reflow()
		ns.RosterView:Redraw()
	end
end

function Card:IsShown() return self.frame ~= nil and self.frame:IsShown() end

-- The data behind the open card changed: describe it again.
function Card:Refresh()
	if not self:IsShown() or not self.entry then return end
	local e = Card.EntryFor(self.entry.guid)
	if not e then self:Close() return end
	self.entry = e
	self.description = Card.Describe(e)
	self:Layout()
end

-- The Accord window moved or changed size: the detail window takes the side with room again.
function Card:Replace()
	if not (self.detached and self:IsShown()) then return end
	self:Place()
	self:Layout()
end

if ns.addon then
	ns.addon.MemberCard = Card
	if ns.Window and ns.Window.WhenMoved then ns.Window.WhenMoved(function() Card:Replace() end) end
	if ns.Bus then
		ns.Bus:On("ROSTER_SELECT", function(_, entry) Card:Show(entry) end)
		ns.Bus:On("ROSTER_UPDATED", function() Card:Refresh() end)
		ns.Bus:On("ACCOUNTS_UPDATED", function() Card:Refresh() end)
		ns.Bus:On("ROLE_ICONS_CHANGED", function() Card:Refresh() end)
		ns.Bus:On("GUILD_CHANGED", function() Card:Close() end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("member", function(guid) return ns.MemberCard and guid and ns.MemberCard:Open(guid) end)
if ns.Bus then
	ns.Bus:On("FRIENDS_CHANGED", function() if ns.MemberCard then ns.MemberCard:Refresh() end end)
end
