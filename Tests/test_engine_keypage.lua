-- The page Key of Settings on the new sync engine (UI/KeyPage.lua, Data/OwnKey.lua; M30.4, SPEC-29 §10.3). T16. Whole addons, each with the engine.
local TEXT = "AZK1-AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8-Wuxz"
local function guild(opts)
	opts.setup = function(M, _, c) M.useEngine = true c.E.AzerothAccordVaultDB = { format = 1, run = "on" } end
	opts.latency, opts.accounts = { 0.05, 0.5 }, true
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	sim:advance(240)
	return sim
end

describe("the page Key", function()
	it("the page Key: an officer's key made in the game counts; pasting one is optional, and the box is empty at once", function()
		local sim = guild{ clients = 2, officers = { 1 }, seed = 35 }
		local c = sim:client(1)
		local a = c:addon()
		truthy(a.Shell:OpenView("settings:key"))
		local info = a.SettingsView.frame.key
		truthy(a.OwnKey.State().here, "made in the game")
		truthy(info.officer.card:IsShown()) truthy(info.own.new:IsShown(), "an officer makes a new key in the game too")
		matches(info.officer.state:GetText(), "do not need")
		for _, r in ipairs(a.Actions:Refresh()) do ne(r.provider, "key", "nothing is missing") end
		info.paste:SetText("no key")
		info.officer.use:Click()
		eq(info.paste:GetText(), "") sim:advance(1)
		matches(info.said:GetText(), "AZK1")
		info.paste:SetText(TEXT)
		info.officer.use:Click()
		eq(info.paste:GetText(), "")
		sim:advance(60)
		matches(info.officer.state:GetText(), "outside the game")
		for _, r in ipairs(a.Actions:Refresh()) do ne(r.provider, "key") end
		eq(info.others[1].key.kind, "old")
		info.others[1].back:Click()
		local d = a.KeyPage.dialog
		truthy(d:IsShown()) eq(#d.choices, 5) falsy(d.go:IsEnabled())
		d.rows[5]:Click() sim:advance(1)
		matches(d.status:GetText(), "Nothing")
		d.go:Click() eq(d.go:GetLabel(), "Confirm")
		sim:advance(1) d.go:Click() sim:advance(5)
		falsy(d:IsShown())
		eq(a.OwnKey.Others()[1].revoked, true)
		-- the member sees no officer's card
		local b = sim:client(2):addon()
		truthy(b.Shell:OpenView("settings:key"))
		falsy(b.SettingsView.frame.key.officer.card:IsShown()) truthy(b.SettingsView.frame.key.own.new:IsShown())
		eq(#c.Mock.errors, 0) eq(#sim:client(2).Mock.errors, 0)
	end)

	it("an unknown key on the player's own character: one notice, a row of the highest urgency, and the two answers", function()
		local sim = guild{ clients = 3, officers = { 1 }, seed = 36 }
		sim:client(1):addon().OwnKey.Paste(TEXT, function() end)
		sim:advance(1200)
		local c = sim:client(3)
		c:logout()
		c.saved.AzerothAccordVaultDB = nil
		c:login()
		sim:advance(900)
		local a = c:addon()
		a.OwnKey.Check() a.OwnKey.Check()
		sim:advance(1)
		local n = 0
		for _, e in ipairs(a.Notify:Entries()) do if e.kind == "key" then n = n + 1 end end
		eq(n, 1)
		a.Notify:Clear()
		a.OwnKey.Check()
		for _, e in ipairs(a.Notify:Entries()) do ne(e.kind, "key", "read and cleared: not told again") end
		local found for _, r in ipairs(a.Actions:Refresh()) do if r.provider == "key" then found = r end end
		eq(found.urgency, 3)
		found.open()
		local info = a.SettingsView.frame.key
		local k = info.others[1]
		eq(k.key.kind, "unknown") truthy(k.mine:IsShown()) truthy(k.back:IsShown())
		matches(k.title:GetText(), a.KeyPage.Name(k.key.writer))
		matches(k.text:GetText(), "Sima")
		k.back:Click()
		eq(a.KeyPage.dialog.choices[1].days, nil, "an unknown key: never mine comes first")
		a.KeyPage.dialog:Close()
		k.mine:Click()
		falsy(k.mine:IsShown()) eq(#a.OwnKey.Strange(), 0)
		for _, r in ipairs(a.Actions:Refresh()) do ne(r.provider, "key") end
		eq(#c.Mock.errors, 0)
	end)
end)

describe("with the engine off", function()
	before_boot(function(M) M.guild.Set{ name = "Accord", myRank = 1, members = {} } end)
	it("there is no page Key, no row, no notice and no setting for it", function()
		if Mock.engine then return end
		local a = AzerothAccord
		falsy(a.KeyPage.Visible())
		for _, p in ipairs(a.Shell.views.settings.pages()) do ne(p.id, "key") end
		for _, r in ipairs(a.Actions:Refresh()) do ne(r.provider, "key") end
		a.OwnKey.Check()
		isNil(a.OwnKey.State()) eq(#a.OwnKey.Others(), 0) eq(#a.OwnKey.Strange(), 0)
		isNil(AzerothAccordVaultDB)
		eq(#Mock.errors, 0)
	end)
end)
