-- Features: the switches that keep an unfinished feature out of a release. Lua 5.1.
-- A release carries no half-finished feature (owner's decision, 2026-11-25): code that landed ahead of its milestone
-- stays in the addon, tested, with its switch off. While a switch is off, nothing of the feature is visible, it
-- registers no callback and it writes nothing, but the engine may pass on the records of others (SPEC-29 §6.5): "sent" below
-- means the own ones. The modules ask Features.On(name) when they act, never once at load.
--
--   season the M10 features (docs/roadmap/M10-calendar-raids.md, SPEC-14): the detection of the raid and loot addons and
--          the guild's choice of the source of the season roster (M10.2, the data set `guildcfg`), the seasons and the
--          declarations (M10.3, the data set `season`, the Season view and `/accord season`), and the steps of M10 that
--          follow (the last one the rallies, M10.9, the data set `rally`). Off: nothing of it is detected, shown, written,
--          accepted or sent. On since M10.10.
--   raid   the M11 features read from FDCP (M11.7: the Raid view, `/accord raid`, the member card's "Loot (FDCP)", the
--          choice of the loot source) and the guild handbook (M11.2-M11.6: the data set `handbook`, the Handbook view and
--          `/accord handbook`). It builds on M10, so while it is on `season` is on too (Features.IMPLIES).
--          On since M11.8.
--   actions  the Action Center, the notices, quiet hours and the login digest (M9.2-M9.5, SPEC-13): the view,
--          `/accord inbox`, the line in the Compartment tooltip and the craft reminders. On since M9.10.
--   groups   the guild group finder (M9.6-M9.8, SPEC-13 §6): the data set `groups`, the applications (GAPP), the
--          question of who comes later (GASK), the Groups view and `/accord groups`. Off: nothing of it is shown,
--          written, accepted, sent or answered. Its Action Center rows and notices also need `actions`. On since M9.10.
--   census  the addon census (M9.9, SPEC-13 §8): the data set `addons` (the list of its own loaded addons that each
--          character publishes), the "Guild addons" view, `/accord addons` and its row
--          in "What I share". Off: the list is not read, and nothing of it is written, accepted, sent or shown.
--          On since M9.10.
--          The officers' pinned addons (`addonpins`, SPEC-13 §8.8) and their requests (APIN) are behind it too.
--   recruit the M12 features (docs/roadmap/M12-recruitment.md, SPEC-16): the recruitment text (M12.2: its button in the
--          Season view, its window and `/accord recruit`) and the steps that follow (trials, M12.3; the welcome checklist
--          and `/accord welcome`, M12.4; the mentors, M12.5: the data set `mentor`, the Mentors mode of Reputation,
--          the suggested pairs and the row of "What I share"). It turns on no other switch: each part asks `season`, `raid`
--          or `actions` itself and says what is missing.
--          Off: nothing of it is shown, written, accepted or sent. On since M12.9.
--   econ   the M13 features (docs/roadmap/M13-economy.md, SPEC-17, ADR 0028): the craft orders (M13.2: the data set
--          `orders` and its summary `ec`, the Market view and `/accord market`, the New order window behind Request craft,
--          the Action Center rows, the notices, the row of "What I share") and the steps that follow (wishlist, shopping
--          list, board, guild goals: the set `goals`, its page and `/accord goals`). It turns on no other switch; the rows of the Action Center also need `actions`.
--          Off: nothing of it is shown, written, accepted or sent, and Request craft is the whisper of M3. On since M13.11.
--   bulletin the M14 features (docs/roadmap/M14-board-polls.md, SPEC-18, ADR 0029): the board of announcements
--          (M14.2: the data set `news` and its summary `bt`, the Announcements page of Home and `/accord news`, the
--          New announcement window, the notice, the row of "What I share") the history of the guild message (M14.3: the set
--          `motd`, the MOTD history page of Home and `/accord motd`, its row of "What I share"), the polls (M14.4: the sets
--          `polls` and `ballots`, the message BALLOT to the notary, the Polls page of Community and `/accord polls`, the
--          rows of the Action Center, the notices, the rows of "What I share") and the kudos (M14.5: the message KUDOS through the notary, the
--          reason field in the confirmation of a like, the Kudos page of Community and `/accord kudos`, the notice, the rows
--          of "What I share", the notes received in the personal backup). It turns on no other switch; without `actions` the notice is a chat line.
--          Off: nothing of it is shown, written, accepted or sent. On since M14.6.
--   auctions the guild auctions, peer to peer (M13.10, SPEC-17 §9): the data set `auction` and its summary `au`, the
--          Auctions chip of the Board mode, the New auction window, the bids, the Action Center rows, the notices, the
--          row of "What I share". It needs `econ` (Features.REQUIRES): with `econ` off it is off too.
--          Off: nothing of it is shown, written, accepted or sent. On since M13.10 (for v0.15.0).
--   community the M15 features (docs/roadmap/M15-community.md, SPEC-19, ADR 0030): rare sightings (M15.2: the data set
--          `community` with the guild's switches and its summary `cm`, the message RARE, the field `rs` of the HELLO, the
--          Sightings page of Community and `/accord rares`, the Community page of Settings, the notices, the row of "What I
--          share"), the guild legacy
--          (M15.3: the set `legacy` and its summary `lg`, the Legacy page of Community and `/accord legacy`, the New
--          entry window, the notice, the row of "What I share"), the weekly bingo and the bounties (M15.4: the set `bingo`
--          and its summary `bg`, the Bingo page of Community and `/accord bingo`, its windows, the notices, the rows of
--          "What I share"), the quizzes and the Secret Santa (M15.5: the sets `quiz` and `santa` and their summaries `qz`
--          and `ss`, the messages QUIZ and SANTA, the Quiz and Secret Santa pages of Community, `/accord quiz` and
--          `/accord santa`, their windows, the notices, the rows of "What I share"), the guild builds' data (M15.6: the set
--          `builds` and its summary `bd`, Accord's own build code, the tree shapes read from the client,
--          `/accord debug talents`) and their view (M15.7: the Builds page of Community, `/accord builds`, its windows,
--          the notice of a new build, the switch and the "What I share" row).
--          It turns on no other switch; the notices need `actions`. Each feature also has a switch of the guild and one of
--          the player (Data/Community.lua).
--          Off: nothing of it is shown, written, accepted or sent. On since M15.8.
--   quests the M16 features (docs/roadmap/M16-quests.md, SPEC-20): the quest log data (M16.2: the data set `quests` and its
--          summary `qs`, the reading of the own quest log, its row in "What I share"),
--          the quest titles from the game (M16.3), the Quests page of Groups and `/accord quests` (M16.4) and the step that
--          follows (the holders panel, M16.5). It turns on no other switch. Off: the quest log is not read, and nothing of
--          it is written, accepted, sent or shown. On since M16.6.
--   professions the M17 features (docs/roadmap/M17-professions.md, SPEC-21): the profession tables (M17.2:
--          Data/ProfTables.lua generated from CMaNGOS Classic-DB, read by Data/ProfData.lua) and the steps that follow (the
--          route engine, the Levelling page and `/accord level`, the tracker and Create, the pages of the gathering and
--          Forever skills with what the game shows of them, Data/ProfSeen.lua). It needs
--          `econ` (Features.REQUIRES): the owned counts, the prices and the shopping list are of M13. Off: nothing of it
--          is shown, read, written or sent, and the tables are not decoded. On since M17.7.
--   groupfinder the M18 guild group finder (docs/roadmap/M18-group-finder.md, SPEC-22): the automatic size and the roles
--          templates, Flex, the leader's role and the playstyle of a listing (`lr`, `fx`, `ps`), the leader's checks of a
--          request, the messages of the answers (GAPP `m`, `w`, `a`), the wait after a decline on the leader's client
--          and the steps that follow (the split tab, Create group, the notices). It needs
--          `groups` (Features.REQUIRES). Off: the finder is M9's in everything, and Groups:Post writes M9 records; the new
--          fields of a listing and of a GAPP are read anyway. On since M18.6.
--   buildkit the M18 extra, the Builds destination (docs/roadmap/M18-builds.md, SPEC-24, ADR 0034): the destination of
--          the rail and its five pages (Builds, Talent trees, Equipment, Stats, Guides; M18.8), the class list and the
--          chips shared by the pages, the talent trees drawn like the game's window, the trees of the other classes
--          through the game's view configuration (C_ClassTalents.InitializeViewLoadout, SPEC-24 §3.2), and the steps
--          that follow (the talent editor and the Wowhead import, the data set `buildkit` with the gear sets, the stat
--          priorities and the guides). It needs `community` (Features.REQUIRES): the talent builds stay in the set
--          `builds` of M15. Off: the M15 Builds page stays in Community exactly as it is, and nothing of it is shown,
--          read, written or sent. On since M18.14.
--   personal the M19 Personal section (docs/roadmap/M19-personal.md, SPEC-23): the registry of the account's characters
--          (M19.1, Data/Characters.lua: one entry per GUID in AzerothAccordPersonalDB, filled at login, level-up, change of
--          guild and logout, with the parts the Personal modules register) and the steps that follow (the Personal destination
--          of the rail and its pages, the item tooltips, the timers, reputations and currencies, the item level). It turns
--          on no other switch. Off: nothing of it is read, written, shown or sent. On since M19.7.
--   discovery the M20 guild discovery for players without a guild (docs/roadmap/M20-guild-discovery.md, SPEC-25,
--          ADR 0035): the public profile (M20.2: the data set `gprofile` written by the Guild Master and the officers, its
--          summary `gp`, Data/GuildProfile.lua with the profile's lists, emblem and checks, Data/GuildStats.lua) and the
--          steps that follow (the officers' editor, the request GPROF and its answer, the right-click entry, the home
--          without a guild and its Discovered guilds). It turns on no other switch. Off: nothing of it is shown, written,
--          accepted, sent or answered. On since M20.6.
--   security the M21 guild security for officers (docs/roadmap/M21-guild-security.md, SPEC-26, ADR 0037): the observation
--          on an officer's client (M21.2, Data/Security.lua and Data/SecurityZones.lua: sessions, zone classes, levels, the
--          count of guild chat messages, never their text, the weekly aggregates and their fold, in the officer's own data),
--          the cross signals (M21.3, Data/SecurityCross.lua: group time read from the co-play records, the account link,
--          the alternation candidates, the minutes during a guild raid) and the steps that follow (the score, the
--          officer-only sets, the Security page) and the notice to members (M21.6, row "What officers observe" of "What I share").
--          It turns on no other switch. Off: the module does not start, nothing is observed, saved, shown or sent. On since M21.6.
--   applications the M22 guild applications (docs/roadmap/M22-guild-applications.md, SPEC-25 §15, ADR 0038): the
--          application and the applicant's copies (M22.1, Data/Applications.lua), the officers' copies and the blocked
--          players (the sets `gapp` and `gblock` with their summary `ap`, Data/AppInbox.lua), the message GAPPLY and its
--          delivery through a member to an online officer (Net/AppDelivery.lua), and the steps that follow (Apply and My
--          applications, the officers' table). It needs `discovery` (Features.REQUIRES). Off: nothing of it is shown,
--          written, accepted, sent, held or answered. Off until M22.4.
--   catalog the M24 realm guild catalogue (docs/roadmap/M24-realm-guild-catalogue.md, SPEC-25 §16, ADR 0044): the
--          officers' choice (M24.2: the data set `gcat` and its summary `gc`, Data/GuildCatalog.lua, and the list of
--          discovered guilds without its cap) and the steps that follow (the automatic requests by proximity, who answers
--          them, the page Find a guild, the officers' switch). It needs `discovery` (Features.REQUIRES). Off: `gcat` is
--          neither written, accepted nor sent, and the discovered guilds are those of M20. On since M24.7.
--   guildblacklist the M33 shared blacklist (docs/roadmap/M33-shared-blacklist.md, SPEC-31, ADR 0051): the notes that members
--          choose to share about players outside the guild (M33.1: the data set `bnotes`, Data/GuildBlacklist.lua) and the
--          steps that follow (the two pages, the box, the officers' part). It needs `personal` (Features.REQUIRES) and the
--          new sync engine (Store:OnEngine). Off: the blacklist is private in everything, and `bnotes` is neither written,
--          shown nor sent. On since M33.4.
--   auctionhouse the M35 Auction house page (docs/roadmap/M35-auction-house.md, SPEC-32, ADR 0055): the saved scans of the houses
--          (M35.2, Data/AuctionHouse/Store.lua) and the steps that follow (the read of a scan, the claim in the engine, the lane,
--          the page, the popup). It needs `econ` (Features.REQUIRES). Off until M35.9, and then only with the owner's word, after
--          v1.0.0: nothing of it is read, kept, announced, served or shown, and no page exists.
--   schedule  the M32 guild events (docs/roadmap/M32-guild-events.md, SPEC-30, ADR 0049): events, sign-ups and line-ups inside Accord
--          (M32.2: the data set `events`, Data/GuildEvents.lua; M32.4: the page Schedule and `/accord schedule`) and the steps that follow. It needs `season` (Features.REQUIRES) and the
--          new sync engine (Store:OnEngine): on the old engine there are no guild events at all. Off: nothing of them is shown, and `events`
--          and `eventlog` are neither written, accepted nor sent. M32.7a: the notices, the Action Center rows. M32.8: the officers' attendance
--          (the set `eventlog`, Data/GuildEventLog.lua, the page Attendance of the officers). On since M32.7b, which took the old page Events, the
--          reading of the game calendar and the set `raidev` out of the source (SPEC-30 §12).
--   securityv2 the format 2 of the guild security data and the integration score v2 (docs/roadmap/M21-guild-security.md
--          M21.7 onward, issue #829, SPEC-26 §3.9, §4.2, §4.5, ADR 0053): the check-in day states, the observed days, the prime
--          band minutes, the login buckets, the realm offset, the version field and the hard 1024 B limit (M21.7,
--          Data/Security.lua), and the steps that follow (the score of rule 2, the officers' prime-band setting). It needs
--          `security` (Features.REQUIRES) and is an officers' tool. Off: weeks are recorded in format 1 as before, nothing of
--          format 2 is counted, written or shown. A change of format reaches the guild only with the new sync engine
--          (M31.4). On since M21.12 (owner, 2026-12-22); the in-game checks follow after v1.0.0.
--   memberRecipes  one member's own recipe list in the Professions view (SPEC-06 §2.1). Off since 2026-11-27 (owner): a
--          click on a member's profession shows the guild's recipes of that profession instead, and a crafter's row
--          opens nothing. The code and its tests stay (the tests switch it on).
local ADDON_NAME, ns = ...
local ipairs = ipairs
ns = ns or {}
local Features = { season = true, raid = true, actions = true, groups = true, census = true, recruit = true, econ = true,
	bulletin = true, auctions = true, community = true, quests = true, professions = true,
	groupfinder = true, buildkit = true, personal = true, discovery = true, security = true, applications = true, catalog = true,
	guildblacklist = true, schedule = true, securityv2 = true, auctionhouse = false, memberRecipes = false }
ns.Features, ns.modules = Features, ns.modules or {}
ns.modules.Features = Features

-- A switch that is also on while another one is: the M11 features need those of M10 under them.
local IMPLIES = { season = { "raid" } }
Features.IMPLIES = IMPLIES

-- A switch that is on only while other ones are: the auctions are part of the board of M13, the professions assistant
-- counts with the inventory, the prices and the shopping list of M13, the M18 finder is the M9 one made simple, the
-- Builds destination holds the guild builds of M15.
local REQUIRES = { auctions = { "econ" }, professions = { "econ" }, groupfinder = { "groups" },
	buildkit = { "community" }, applications = { "discovery" }, catalog = { "discovery" },
	guildblacklist = { "personal" }, schedule = { "season" }, securityv2 = { "security" }, auctionhouse = { "econ" } }
Features.REQUIRES = REQUIRES

-- True while the switch `name` is on (or a switch that implies it) and the switches it requires are; false for a name
-- without a switch.
function Features.On(name)
	for _, other in ipairs(REQUIRES[name] or {}) do
		if not Features.On(other) then return false end
	end
	if Features[name] == true then return true end
	for _, other in ipairs(IMPLIES[name] or {}) do
		if Features[other] == true then return true end
	end
	return false
end

if ns.addon then ns.addon.Features = Features end
