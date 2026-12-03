-- QuizView: the "Quiz" page of the Community destination and the Decks window (M15.5; SPEC-19 §6.4; ui-style §9.9,
-- §9.11). Lua 5.1.
-- On top, a card with the quiz running now. A member sees the question, the time left, the answer field and Answer (the
-- one filled button), what the host answered ("Answer received", "Too late", "You already answered") and, when the
-- question ends, the right answer. A line says the answer goes only to the officer who runs the quiz. The host sees the
-- question, how many answered and how many are right, the other answers given, a field with Accept this answer, Next
-- question (the filled button), End question and End quiz. Under the card the recent results, a sortable table (Quiz,
-- Date, Players, Winner); the chosen row shows its ranking. Officers have Decks: a window with a chip per deck, the deck
-- as text (to edit, or to copy to another officer and paste there), Save, Delete (with Confirm) and Start quiz.
--   View.QuestionText(c), View.LeftText(seconds), View.ResultText(r), View.RankingText(row), View.ErrorText(why)
--   View:Answer(text), View:Next(), View:Accept(text), View:EndQuestion(), View:EndQuiz(), View:Select(id)
--   View:OpenDecks(), View:PickDeck(index), View:SaveDeck(), View:DeleteDeck(), View:StartDeck(), View:Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.QuizView, ns.modules = View, ns.modules or {}
ns.modules.QuizView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, floor, max, min = ipairs, tostring, math.floor, math.max, math.min
local concat = table.concat

View.TOOLBAR_HEIGHT = 44
View.CARD_HEIGHT = 196
View.ROW_HEIGHT = 32
View.DETAIL_HEIGHT = 64
View.GAP = 8
View.PAD = 16
View.WRONG_SHOWN = 6
View.DIALOG_WIDTH, View.DIALOG_HEIGHT = 560, 520

View.search = ""
View.selected = nil         -- the result whose ranking shows
View.deck = nil             -- the deck the window edits (nil: a new one)
View.armed = nil            -- "delete" while Delete waits for its Confirm

local function Q() return ns.Quiz end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.LeftText(seconds) return L["QUIZ_LEFT"]:format(max(0, floor(seconds + 0.5))) end

function View.QuestionText(c) return L["QUIZ_QUESTION"]:format(c.i, escape(c.hostName or "?")) end

local RECEIPTS = { sent = "QUIZ_SENT", ok = "QUIZ_RECEIVED", late = "QUIZ_LATE", dup = "QUIZ_DUP" }

function View.ResultText(r)
	return r.winner and L["QUIZ_WINNER"]:format(escape(r.winner), r.top[1].pts) or L["QUIZ_NO_WINNER"]
end

function View.RankingText(row)
	local out = {}
	for i, e in ipairs(row.top) do out[i] = L["QUIZ_RANK"]:format(i, escape(e.name), e.pts) end
	if #out == 0 then return L["QUIZ_NO_WINNER"] end
	return L["QUIZ_RANKING"]:format(escape(row.title), row.q, escape(row.host)) .. "\n" .. concat(out, "   ")
end

local ERRORS = { off = "QUIZ_ERR_OFF", authority = "QUIZ_ERR_AUTHORITY", guild = "NOT_IN_GUILD", demo = "QUIZ_ERR_DEMO",
	running = "QUIZ_ERR_RUNNING", missing = "QUIZ_ERR_MISSING", gap = "QUIZ_ERR_GAP", open = "QUIZ_ERR_OPEN",
	done = "QUIZ_ERR_DONE", closed = "QUIZ_ERR_CLOSED", answer = "QUIZ_ERR_ANSWER", many = "QUIZ_ERR_MANY",
	answered = "QUIZ_ERR_ANSWERED", name = "QUIZ_ERR_NAME", empty = "QUIZ_ERR_EMPTY", question = "QUIZ_ERR_QUESTION",
	answers = "QUIZ_ERR_ANSWERS", time = "QUIZ_ERR_TIME", decks = "QUIZ_ERR_DECKS", header = "QUIZ_ERR_HEADER" }

function View.ErrorText(why, at)
	local M = Q()
	local text = L[ERRORS[why] or "QUIZ_ERR_OTHER"]
	if why == "gap" then return text:format(M.GAP) end
	if why == "many" then return text:format(M.QUESTIONS_MAX) end
	if why == "decks" then return text:format(M.DECKS_MAX) end
	if why == "time" then return text:format(at or 0, M.TIME[1], M.TIME[2]) end
	if why == "question" or why == "answers" then return text:format(at or 0) end
	return text
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
end

function View:Changed()
	if self.frame and self.frame:IsVisible() then self:Redraw() end
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:Redraw()
end

local function result(ok, why, at)
	View.error = not ok and View.ErrorText(why, at) or nil
	View:Redraw()
	if ok then return ok end
	return nil, why
end

function View:Answer(text)
	local f = self.frame
	text = text or (f and f.card.box:GetText()) or ""
	local ok, why = Q():Answer(text)
	if ok and f then f.card.box:SetText("") end
	return result(ok, why)
end

function View:Next() return result(Q():Next()) end

function View:Accept(text)
	local f = self.frame
	text = text or (f and f.card.box:GetText()) or ""
	local ok, why = Q():AcceptAnswer(text)
	if ok and f then f.card.box:SetText("") end
	return result(ok, why)
end

function View:EndQuestion() return result(Q():EndQuestion()) end
function View:EndQuiz() return result(Q():End()) end

function View:Select(id)
	self.selected = id
	self:Redraw()
end

function View:Open()
	if not (Q() and Q().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("quiz") and true or false
	self:Redraw()
	return shown
end

function View:Rows()
	local out = {}
	local needle = self.search ~= "" and Fold(self.search) or nil
	for _, r in ipairs(Q() and Q():Results() or {}) do
		if not needle or Fold(r.title):find(needle, 1, true) or Fold((r.winner or "")):find(needle, 1, true) then
			out[#out + 1] = r
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	return {
		col("quiz", "QUIZ_COL_QUIZ", { flex = 1, text = function(r) return escape(r.title) end,
			value = function(r) return r.title end }),
		col("date", "QUIZ_COL_DATE", { width = 110, text = function(r) return ns.Orders.DayText(ns.Timeline.DayOf(r.at)) end,
			value = function(r) return r.at end, token = function() return "text-2" end }),
		col("players", "QUIZ_COL_PLAYERS", { width = 80, text = function(r) return tostring(r.p) end,
			value = function(r) return r.p end, token = function() return "text-2" end }),
		col("winner", "QUIZ_COL_WINNER", { width = 160, text = View.ResultText, value = function(r) return r.winner or "" end }),
	}
end

local function buildCard(f)
	local c = Widgets.Card(f, { fill = "surface-1" })
	local P = View.PAD
	c.head = Widgets.Text(c, "Small", "text-2", "LEFT")
	c.head:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P)
	c.head:SetPoint("RIGHT", c, "RIGHT", -P - 80, 0)
	c.left = Widgets.Text(c, "Small", "text-2", "RIGHT")
	c.left:SetPoint("TOPRIGHT", c, "TOPRIGHT", -P, -P)
	c.q = Widgets.Text(c, "H1", "text-1", "LEFT")
	c.q:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P - 22)
	c.q:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.q:SetWordWrap(true)
	c.q:SetJustifyV("TOP")
	c.info = Widgets.Text(c, "Small", "text-2", "LEFT")
	c.info:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P - 70)
	c.info:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.info:SetWordWrap(true)
	c.box = Widgets.EditBox(c, { width = 260, dense = true, maxLetters = Q().ANSWER_MAX,
		placeholder = L["QUIZ_ANSWER_HINT"], onEnter = function()
			if Q():Hosting() then View:Accept() else View:Answer() end
		end })
	c.box:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", P, P + 20)
	local function button(key, style, onClick)
		return Widgets.Button(c, { icon = ns.Assets.ActionIcon(key), text = L[key], style = style, dense = true, onClick = onClick })
	end
	c.answer = button("QUIZ_ANSWER", "filled", function() View:Answer() end)
	c.answer:SetPoint("LEFT", c.box, "RIGHT", 8, 0)
	c.accept = button("QUIZ_ACCEPT", "text", function() View:Accept() end)
	c.accept:SetPoint("LEFT", c.box, "RIGHT", 8, 0)
	c.next = button("QUIZ_NEXT", "filled", function() View:Next() end)
	c.next:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -P, P + 20)
	c.endq = button("QUIZ_END_QUESTION", "text", function() View:EndQuestion() end)
	c.endq:SetPoint("RIGHT", c.next, "LEFT", -8, 0)
	c.endQuiz = button("QUIZ_END", "outlined", function() View:EndQuiz() end)
	c.endQuiz:SetPoint("RIGHT", c.endq, "LEFT", -8, 0)
	c.note = Widgets.Text(c, "Small", "text-3", "LEFT")
	c.note:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", P, 8)
	c.note:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.note:SetWordWrap(true)   -- LANG-60: a longer text wraps instead of leaving its box
	if c.note.SetMaxLines then c.note:SetMaxLines(2) end
	return c
end

function View.build(f)
	View.frame = f
	f.decks = Widgets.Button(f, { text = L["QUIZ_DECKS"], style = "tonal", dense = true,
		onClick = function() View:OpenDecks() end })
	f.decks:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -4)
	f.status = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.status:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -14)
	f.status:SetPoint("RIGHT", f.decks, "LEFT", -12, 0)
	f.status:SetWordWrap(false)
	f.card = buildCard(f)
	f.card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.card:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.card:SetHeight(View.CARD_HEIGHT)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 6, maxPool = 20,
		memory = "community.quiz", sort = { id = "date", desc = true }, emptyIcon = "quiz", emptyText = L["QUIZ_NO_RESULTS"],
		isSelected = function(d) return d.id == View.selected end,
		onRowClick = function(d) View:Select(d.id) end, member = function(d) return d.winner end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT - View.CARD_HEIGHT - View.GAP)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.DETAIL_HEIGHT)
	f.detail = Widgets.Text(f, "Small", "text-1", "LEFT")
	f.detail:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 8)
	f.detail:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.detail:SetHeight(View.DETAIL_HEIGHT - 16)
	f.detail:SetJustifyV("TOP")
	f.detail:SetWordWrap(true)
end

local function fillHost(c, h)
	local qs = h.question
	say(c.head, L["QUIZ_HOSTING"]:format(escape(h.title), h.i, h.total), "text-2")
	say(c.q, qs and escape(qs.q) or "", "text-1")
	if qs and qs.open then say(c.left, View.LeftText(qs.ends - ns.Compat.Now()), "text-2") else say(c.left, "") end
	local info = qs and L["QUIZ_COUNTS"]:format(qs.answers, qs.right) or L["QUIZ_READY"]
	if qs and #qs.wrong > 0 then
		local list = {}
		for i = 1, min(#qs.wrong, View.WRONG_SHOWN) do list[i] = ("%s (%d)"):format(escape(qs.wrong[i].text), qs.wrong[i].n) end
		info = info .. "\n" .. L["QUIZ_OTHERS"]:format(concat(list, ", "))
	end
	say(c.info, info, "text-2")
	c.box:SetShown(qs ~= nil and qs.open)
	c.accept:SetShown(qs ~= nil and qs.open)
	c.answer:Hide()
	c.next:SetShown(h.next)
	c.endq:SetShown(qs ~= nil and qs.open)
	c.endQuiz:Show()
	say(c.note, L["QUIZ_HOST_NOTE"])
end

local function fillPlayer(c, cur)
	say(c.head, View.QuestionText(cur), "text-2")
	say(c.q, escape(cur.q), "text-1")
	say(c.left, cur.open and View.LeftText(cur.left) or L["QUIZ_TIME_UP"], "text-2")
	local info = cur.result and L[RECEIPTS[cur.result]] or ""
	if cur.mine then info = L["QUIZ_YOURS"]:format(escape(cur.mine)) .. (info ~= "" and " · " .. info or "") end
	if cur.ended then
		info = (info ~= "" and info .. "\n" or "") .. L["QUIZ_RIGHT"]:format(escape(cur.ended.a or "?"), cur.ended.w)
		if cur.ended.f then info = info .. " " .. L["QUIZ_FIRST"]:format(escape(cur.ended.f)) end
	end
	say(c.info, info, (cur.result == "late" or cur.result == "dup") and "warn" or "text-2")
	local can = cur.open and cur.result ~= "ok"
	c.box:SetShown(can)
	c.answer:SetShown(can)
	c.accept:Hide()
	c.next:Hide()
	c.endq:Hide()
	c.endQuiz:Hide()
	say(c.note, L["QUIZ_PRIVACY"]:format(escape(cur.hostName or "?")))
end

local function fillIdle(c)
	say(c.head, "")
	say(c.left, "")
	say(c.q, L["QUIZ_IDLE"], "text-2")
	say(c.info, officer() and L["QUIZ_IDLE_OFFICER"] or L["QUIZ_IDLE_MEMBER"], "text-3")
	for _, b in ipairs({ c.box, c.answer, c.accept, c.next, c.endq, c.endQuiz }) do b:Hide() end
	say(c.note, L["QUIZ_PRIVACY_ANY"])
end

function View.refresh(f)
	local M = Q()
	local host = M:Hosting()
	local cur = M:Current()
	if host then fillHost(f.card, host) elseif cur then fillPlayer(f.card, cur) else fillIdle(f.card) end
	f.decks:SetShown(officer() and not host)
	say(f.status, View.error or L["QUIZ_STATUS"], View.error and "err" or "text-3")
	local list = View:Rows()
	View.rows = list
	f.table:SetData(list, true)
	local chosen = View.selected and M:Result(View.selected)
	say(f.detail, chosen and View.RankingText(chosen) or (#list > 0 and L["QUIZ_PICK"] or ""), chosen and "text-1" or "text-3")
	View.drawn = (View.drawn or 0) + 1
end

-- The time left moves on while a question runs and the page shows.
local function tick(on)
	if on and not View.ticker then
		View.ticker = ns.Compat.NewTicker(1, function()
			local M = Q()
			local h, c = M and M:Hosting(), M and M:Current()
			if (h and h.question and h.question.open) or (c and c.open) then View:Changed() end
		end)
	elseif not on and View.ticker then
		View.ticker:Cancel()
		View.ticker = nil
	end
end

if ns.Shell then
	ns.Shell:RegisterView("quiz", { label = L["VIEW_QUIZ"], order = 60, dest = "community", search = true,
		visible = function() return Q() ~= nil and Q().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() tick(true) View:Redraw() end)
			f:SetScript("OnHide", function() tick(false) View.error = nil end)
			tick(true)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

---------------------------------------------------------------------------------------------------------------------
-- The Decks window (officers)
---------------------------------------------------------------------------------------------------------------------
local function buildDecks()
	local w = View.DIALOG_WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordQuizDecks", { width = w, height = View.DIALOG_HEIGHT })
	local card = d.card
	d:SetTitle(L["QUIZ_DECKS_TITLE"])
	d.chips = Widgets.ChipRow(card, function(id) View:PickDeck(id ~= "new" and tonumber(id) or nil) end)
	d.chips:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -56)
	d.chips:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.hint = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.hint:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -100)
	d.hint:SetWidth(w - 48)
	d.hint:SetWordWrap(true)
	d.hint:SetText(L["QUIZ_DECK_HINT"])
	d.field = Widgets.TextArea(card)
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -150)
	d.field:SetSize(w - 48, 230)
	local edit = CreateFrame("EditBox", nil, d.field)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(Q().QUESTIONS_MAX * (Q().Q_MAX + Q().ANSWERS_MAX * (Q().ANSWER_MAX + 1) + 8) + 80)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	edit:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() d:Close() end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 70)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.start = Widgets.Button(card, { text = L["QUIZ_START"], style = "filled", onClick = function() View:StartDeck() end })
	d.save = Widgets.Button(card, { icon = ns.Assets.ActionIcon("QUIZ_SAVE"), text = L["QUIZ_SAVE"], style = "tonal", onClick = function() View:SaveDeck() end })
	d.delete = Widgets.Button(card, { icon = ns.Assets.ActionIcon("QUIZ_DELETE"), text = L["QUIZ_DELETE"], style = "text", onClick = function() View:DeleteDeck() end })
	d.cancel = Widgets.Button(card, { text = L["QUIZ_CLOSE"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.delete, d.save, d.start })
	return d
end

local function fillDecks(d)
	local items = {}
	for i, deck in ipairs(Q():Decks()) do items[#items + 1] = { id = tostring(i), text = escape(deck.name) } end
	if #items < Q().DECKS_MAX then items[#items + 1] = { id = "new", text = L["QUIZ_NEW_DECK"] } end
	d.chips:SetItems(items, View.deck and tostring(View.deck) or "new")
	d.delete:SetShown(View.deck ~= nil)
	d.delete:SetLabel(View.armed == "delete" and L["ORD_CONFIRM"] or L["QUIZ_DELETE"])
	d.start:SetShown(View.deck ~= nil)
end

function View:OpenDecks()
	if not (Q() and Q().Enabled() and officer()) then return nil end
	if not self.decksDialog then self.decksDialog = buildDecks() end
	local d = self.decksDialog
	local decks = Q():Decks()
	self.armed = nil
	self:PickDeck(#decks > 0 and 1 or nil)
	d:Open()
	return d
end

function View:PickDeck(index)
	local d = self.decksDialog
	if not d then return end
	local deck = index and Q():Decks()[index]
	self.deck, self.armed = deck and index or nil, nil
	d.edit:SetText(deck and Q().DeckText(deck) or (Q().DECK_HEADER .. "|" .. L["QUIZ_SAMPLE_NAME"] .. "\n"
		.. L["QUIZ_SAMPLE_LINE"]))
	say(d.status, "")
	fillDecks(d)
end

-- Saves what the window says. Returns the deck's index, or false and why.
function View:SaveDeck()
	local d = self.decksDialog
	if not d then return false, "off" end
	local deck, why, at = Q().ReadDeck(d.edit:GetText())
	local index
	if deck then index, why, at = Q():SaveDeck(self.deck, deck) end
	if not index then
		say(d.status, View.ErrorText(why, at), "err")
		return false, why
	end
	self.deck, self.armed = index, nil
	say(d.status, L["QUIZ_SAVED"], "text-2")
	fillDecks(d)
	return index
end

function View:DeleteDeck()
	local d = self.decksDialog
	if not (d and self.deck) then return false, "missing" end
	if self.armed ~= "delete" then
		self.armed = "delete"
		say(d.status, L["QUIZ_ASK_DELETE"], "warn")
		fillDecks(d)
		return "armed"
	end
	Q():DeleteDeck(self.deck)
	self:PickDeck(#Q():Decks() > 0 and 1 or nil)
	return true
end

function View:StartDeck()
	local d = self.decksDialog
	if not (d and self.deck) then return false, "missing" end
	local saved = self:SaveDeck()
	if not saved then return false, "deck" end
	local ok, why = Q():Start(self.deck)
	if not ok then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d:Close()
	self:Open()
	return true
end

if ns.addon then
	ns.addon.QuizView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("QUIZ_QUESTION", changed)
		ns.Bus:On("QUIZ_CHANGED", changed)
		ns.Bus:On("COMMUNITY_CHANGED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.search, View.error, View.selected, View.deck, View.armed = "", nil, nil, nil, nil
			if View.decksDialog then View.decksDialog:Close() end
			changed()
		end)
	end
end
