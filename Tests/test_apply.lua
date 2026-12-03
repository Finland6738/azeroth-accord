-- Apply, the player's side of the guild applications (M22.2; SPEC-25 §15.8; ADR 0038; SPEC-10 Q224-Q229, Q233). Its done-when:
--   * the form cannot send without a message;
--   * the status follows the officers' answer;
--   * after Withdraw the guild's Apply button stays off for 7 days, with the date shown.
-- Also: after a decline Apply stays off for ever; a blocked player reads only "Not accepted" (Q229) and the notice badge;
-- the Apply area on the Discover page; the switch `applications` off hides it all.
local function A() return AzerothAccord end
local function Ap() return AzerothAccord.Applications end
local function D() return AzerothAccord.Discovery end
local function M() return AzerothAccord.ApplyModel end
local function F() return AzerothAccord.ApplyForm end
local function V() return AzerothAccord.DiscoverView end
local function MV() return AzerothAccord.MyApplicationsView end
local function Sh() return AzerothAccord.Shell end

local DAY = 86400
local ME, BOB = "Player-1-0000A001", "Player-1-00000B0B"
local FEATURES = { discovery = true, applications = true }

-- A level-10 mage without a guild, with Bob (guild "Accord", same faction) targeted.
local function outsider(features)
	return function(Mk)
		Mk.features = features or FEATURES
		Mk.player.name, Mk.player.guid, Mk.player.level = "Seeker", ME, 10
		Mk.player.classFile, Mk.player.classId = "MAGE", 8
		Mk.guild.Leave()
		Mk.players.Set("target", { name = "Bob", second = "Stone", guid = BOB, faction = "Horde", guild = "Accord",
			members = 42, points = 0 })
	end
end

local function send(sender, kind, fields)
	fields.t = kind
	local text = assert(A().Codec:Encode(kind, fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
end

local function profile()
	return { sub = "Friendly raiders", desc = "We raid twice a week.", lang1 = 5, lang = 1 + 16, pace = 2, tags = { 1, 11 },
		days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [8] = 8 }, newb = true, minL = 1, first = 1767225600,
		upd = 1767312000, v = 1 }
end

-- Asks Bob for his guild's profile and lets the answer arrive; returns the Discovered entry the page shows.
local function discover()
	truthy(D():Ask({ unit = "target" }))
	send("Bob-Stone", "GPROF", { k = "data", g = "Accord", f = "Horde", p = profile(), at = 1767312000 })
	local entry = V():State().entry
	notNil(entry, "the page shows Accord")
	return entry
end

-- Fills the form and sends it.
local function apply(entry, message)
	truthy(F():Open(entry))
	F():SetMessage(message or "Hello, I am a mage who loves raids.")
	truthy(F():Next())
	local rec = F():Send()
	notNil(rec, "sent")
	return rec
end

local function rowOf(id)
	for _, r in ipairs(MV():Rows()) do if r.id == id then return r end end
	return nil
end

local function output() return table.concat(Mock.PlainOutput(), "\n") end

---------------------------------------------------------------------------------------------------------------------
describe("the form (done-when 1)", function()
	before_boot(outsider())

	it("cannot send without a message; says why; sends after the confirmation", function()
		local entry = discover()
		local b = M().Button(entry)
		truthy(b.show); truthy(b.enabled); eq(b.label, "Apply")
		truthy(F():Open(entry))
		eq(F().state.stage, "form")
		F():SetMessage("   \n  ")
		local ok, err = F():Next()
		falsy(ok)
		eq(err, "Write a message: it is required.")
		eq(F().state.stage, "form", "it stays on the form")
		falsy(F():Send(), "Send only from the confirmation")
		eq(#Ap():List(), 0, "nothing sent")
		F():SetMessage("Hello, I am a mage who loves raids.")
		truthy(F():Next())
		eq(F().state.stage, "confirm")
		F():Back()
		eq(F().state.stage, "form", "Back keeps the message")
		eq(F().state.message, "Hello, I am a mage who loves raids.")
		truthy(F():Next())
		local rec = F():Send()
		notNil(rec)
		eq(rec.st, "sent"); eq(rec.c, 8); eq(rec.lv, 10)
		eq(rec.ro, 8, "a mage plays one role: it is chosen")
		falsy(F():IsOpen(), "the dialog closes")
		contains(output(), "Application sent to Accord.")
	end)

	it("says the limit of one application per guild, and the details the character adds", function()
		local entry = discover()
		truthy(F():Open(entry))
		contains(M().Details(), "Seeker")
		contains(M().Details(), "level 10")
		eq(M().Count("abc"), "3/300 characters")
		eq(M().Count("Жжж"), "3/300 characters", "characters, not bytes (review UI-06)")
		local d = F().dialog
		notNil(d, "the dialog is drawn")
		truthy(d.once:IsShown())
		contains(d.once:GetText(), "only once")
		F():Close()
	end)

	it("a second application to the same guild: the button says Applied and is off", function()
		local entry = discover()
		local rec = apply(entry)
		local b = M().Button(entry)
		truthy(b.show); falsy(b.enabled)
		eq(b.label, "Applied")
		contains(b.note, "You applied on")
		eq(b.rec.id, rec.id)
		local ok, why = F():Open(entry)
		falsy(ok); eq(why, "applied")
	end)

	it("without a member asked this session there is nobody to deliver to: off, with how to fix it", function()
		local b = M().Button("Accord")
		truthy(b.show); falsy(b.enabled)
		eq(b.why, "contact")
		contains(b.note, "Discover this guild again")
		truthy(b.askNow); falsy(b.askBusy)
	end)

	it("Ask now asks the member targeted; waiting, then Apply is on (#481)", function()
		truthy(M().AskNow("Accord"))
		local b = M().Button("Accord")
		truthy(b.askBusy); falsy(b.enabled)
		contains(b.note, "Asking Bob")
		send("Bob-Stone", "GPROF", { k = "data", g = "Accord", f = "Horde", p = profile(), at = 1767312000 })
		b = M().Button("Accord")
		truthy(b.enabled); falsy(b.askNow)
	end)

	it("Ask now says when nobody answers, or the target is of another guild", function()
		local ok, why = M().AskNow("Others")
		falsy(ok); eq(why, "other")
		contains(M().Button("Others").note, "is not in Others")
		truthy(M().AskNow("Accord"))
		Mock.Advance(D().WAIT + 1)
		local b = M().Button("Accord")
		falsy(b.enabled); falsy(b.askBusy)
		contains(b.note, "did not answer")
	end)

	it("closing with a written message asks first; empty closes at once (#481)", function()
		local entry = discover()
		truthy(F():Open(entry))
		F():Dismiss()
		falsy(F():IsOpen())
		truthy(F():Open(entry))
		F():SetMessage("Hello there")
		F():Dismiss()
		truthy(F().state.asking)
		F():Keep()
		falsy(F().state.asking)
		eq(F().state.message, "Hello there")
		F().dialog:Hide()   -- Esc
		Mock.Advance(0.1)
		truthy(F().state.asking); truthy(F().discard:IsShown())
		F():Discard()
		falsy(F():IsOpen()); falsy(F().discard:IsShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("My applications (done-when 2 and 3)", function()
	before_boot(outsider())

	it("the status follows the officers' answer; a decline keeps Apply off for ever", function()
		local entry = discover()
		local rec = apply(entry)
		eq(rowOf(rec.id).status, "On its way")
		contains(rowOf(rec.id).detail, "Expires on")
		truthy(rowOf(rec.id).canWithdraw)
		send("Boss-Stone", "GAPPLY", { k = "s", id = rec.id, s = "received", o = 1 })
		eq(rowOf(rec.id).status, "With the officers")
		send("Boss-Stone", "GAPPLY", { k = "s", id = rec.id, s = "declined", o = 1 })
		local row = rowOf(rec.id)
		eq(row.status, "Declined"); eq(row.icon, "close"); eq(row.token, "err")
		eq(row.detail, "You cannot apply to this guild again")
		falsy(row.canWithdraw)
		truthy(row.unseen, "a notice the player has not seen")
		eq(M().Unseen(), 1)
		local b = M().Button(entry)
		falsy(b.enabled); eq(b.why, "never")
		eq(b.note, "You cannot apply to this guild again.")
		Mock.StepClock(400 * DAY)
		falsy(M().Button(entry).enabled, "a year later too")
	end)

	it("after Withdraw (confirmed) Apply stays off for 7 days, with the date (done-when 3)", function()
		local entry = discover()
		local rec = apply(entry)
		local ok, text = MV():AskWithdraw(rec.id)
		truthy(ok)
		local day = Ap().DayText(GetServerTime() + 7 * DAY)
		contains(text, "You can apply to this guild again only from " .. day)
		eq(rec.st, "sent", "nothing happens before the confirmation")
		truthy(MV():ConfirmWithdraw())
		eq(rec.st, "withdrawn")
		local row = rowOf(rec.id)
		eq(row.status, "Withdrawn"); eq(row.icon, "cancel")
		eq(row.detail, "You can apply again on " .. day)
		local b = M().Button(entry)
		truthy(b.show); falsy(b.enabled)
		eq(b.why, "wait"); eq(b.day, rec.su + 7 * DAY)
		eq(b.note, "You withdrew your application: you can apply again on " .. day .. ".")
		Mock.StepClock(7 * DAY - 10)
		falsy(M().Button(entry).enabled, "still off the day before")
		Mock.StepClock(11)
		truthy(M().Button(entry).enabled, "on again a week later")
		eq(rowOf(rec.id).detail, "You can apply again")
	end)

	it("a blocked player reads only Not accepted, with a notice (Q229)", function()
		local entry = discover()
		local rec = apply(entry)
		send("Boss-Stone", "GAPPLY", { k = "s", id = rec.id, s = "notaccepted", o = 1 })
		local row = rowOf(rec.id)
		eq(row.status, "Not accepted"); eq(row.token, "err"); eq(row.icon, "close")
		truthy(row.unseen)
		falsy(row.detail:find("block", 1, true), "never the reason")
		contains(output(), "Your application to Accord was not accepted.")
		local b = M().Button(entry)
		truthy(b.enabled, "a block is no decline (APP-08)")
		eq(b.note, "Your last application to this guild was not accepted.")
	end)

	it("opening the page marks the notices seen; the badge goes", function()
		local entry = discover()
		local rec = apply(entry)
		send("Boss-Stone", "GAPPLY", { k = "s", id = rec.id, s = "declined", o = 1 })
		eq(Sh().BadgeText(Sh().views.applications), "1")
		Mock.Slash("/accord")
		truthy(Sh():OpenView("applications"))
		eq(M().Unseen(), 0)
		isNil(Sh().BadgeText(Sh().views.applications))
		local t = MV().frame.table
		eq(#t:GetData(), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the pages", function()
	before_boot(outsider())

	it("the rail without a guild has My applications; Discover shows the Apply area under the profile", function()
		Mock.Slash("/accord")
		local keys = {}
		for _, p in ipairs(Sh():PageList("guilds")) do keys[#keys + 1] = p.key end
		deepEq(keys, { "discover", "discovered", "applications" })
		discover()
		Sh():OpenView("discover")
		local area = V().frame.apply
		notNil(area, "the hook")
		local slot = V().frame.panel.applySlot
		eq(area:GetParent(), slot, "in the guild page's Apply slot, under the tags (M20.7)")
		truthy((slot.used or 0) > 0, "the slot takes the area's height")
		truthy(area:IsShown())
		eq(area.button:GetLabel(), "Apply")
		truthy(area.button:IsEnabled())
		F():Close()
	end)

	it("nothing shows with no guild shown", function()
		Mock.Slash("/accord")
		Sh():OpenView("discover")
		local area = V().frame.apply
		falsy(area:IsShown(), "no guild on the page")
	end)
end)

describe("the expiry and the member holding it (#507)", function()
	before_boot(outsider())

	local function held(rec) send("Bob-Stone", "GAPPLY", { k = "s", id = rec.id, s = "sent", q = 1 }) end

	it("days left, and the warning only in the last 7 days", function()
		local rec = apply(discover())
		local row = rowOf(rec.id)
		contains(row.detail, "days left: 30")
		falsy(row.soon)
		isNil(row.warning)
		Mock.StepClock(23 * DAY - 60)
		falsy(rowOf(rec.id).soon, "a minute more than 7 days left")
		Mock.StepClock(60)
		row = rowOf(rec.id)
		truthy(row.soon)
		contains(row.detail, "days left: 7")
		contains(row.warning, "you can apply again", "still \"sent\": it would count as not delivered")
		Mock.StepClock(7 * DAY - 60)
		contains(rowOf(rec.id).detail, "days left: 1", "a started day counts")
		Mock.StepClock(60)
		row = rowOf(rec.id)
		eq(row.st, "expired")
		falsy(row.soon)
		isNil(Ap().Left(rec, rec.at + Ap().EXPIRY))
	end)

	it("with the officers, the warning says never again", function()
		local rec = apply(discover())
		send("Boss-Stone", "GAPPLY", { k = "s", id = rec.id, s = "received", o = 1 })
		Mock.StepClock(25 * DAY)
		contains(rowOf(rec.id).warning, "cannot apply to this guild again")
	end)

	it("held since: only when a member said so, with the first date", function()
		local rec = apply(discover())
		eq(rowOf(rec.id).status, "On its way")
		Mock.StepClock(DAY)
		held(rec)
		local since = rec.qs
		notNil(since)
		eq(rowOf(rec.id).status, "Held by a member since " .. M().Day(since))
		Mock.StepClock(2 * DAY)
		held(rec)
		eq(rec.qs, since, "a repeated answer does not move the date")
		rec.qs = nil
		eq(rowOf(rec.id).status, "On its way", "held without a date (saved before #507): nothing is guessed")
		rec.qs = since
		send("Boss-Stone", "GAPPLY", { k = "s", id = rec.id, s = "received", o = 1 })
		eq(rowOf(rec.id).status, "With the officers")
	end)
end)

describe("with the switch off", function()
	before_boot(outsider({ discovery = true, applications = false }))

	it("no Apply and no My applications", function()
		local entry = discover()
		falsy(M().Button(entry).show)
		falsy(F():Open(entry))
		falsy(MV().Visible())
		Mock.Slash("/accord")
		local keys = {}
		for _, p in ipairs(Sh():PageList("guilds")) do keys[#keys + 1] = p.key end
		deepEq(keys, { "discover", "discovered" })
	end)
end)
