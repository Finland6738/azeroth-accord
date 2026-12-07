# Azeroth Accord

![Azeroth Accord logo](../../assets/logo-source.webp)

**A richer guild window for World of Warcraft: Forever.** Azeroth Accord adds an **Accord** tab to the game's guild window: an extended roster with professions and recipes, the characters of each account, contacts, likes, a social index and the guild bank with requests.

> **Status: test version, in-game checks open.** The first release is `v0.8.0` (2026-11-25): the Accord tab, the standalone window, the roster, professions, likes, the guild bank, the settings, the officer tools and the Italian interface. It has been tested offline only; nobody has checked it in the game yet. Download it from the repository's *Releases* page ([[Installation|Installation]]). `v0.9.0` (2026-11-25) added the [[Action Center|Action-Center]] with notices, quiet hours and a summary at login, the guild's [[group finder|Groups]] and the [[Guild addons|Guild-Addons]] table. `v0.10.0` (2026-11-26) added the [[season roster|Season-Roster]], [[events|Events]] on the game calendar with bench and composition and PvP and world rallies, the import of [[Raid-Helper events|Raid-Helper]] and the [[availability map|Availability]], with the in-game checks pending. `v0.15.0` (2026-11-29) adds [[rare sightings|Rare-Sightings]], the [[guild legacy|Guild-Legacy]], [[bingo and bounties|Bingo-and-Bounties]], [[quizzes and Secret Santa|Quiz-and-Secret-Santa]], [[guild builds|Guild-Builds]] and peer-to-peer guild auctions, with the in-game checks pending. `v0.11.0` (2026-11-26) added the [[guild handbook|Guild-Handbook]] with its loot page and the [[Raid view|Raid-and-Loot-Addons]], with the in-game checks pending too. `v0.12.0` (2026-11-27) added the [[recruitment text|Season-Roster]] for officers, [[trials|Guild-Roster]] of new members, a [[welcome checklist|Action-Center]] and [[mentors|Likes-and-Social-Index]], in the Material 3 look, with the in-game checks pending. `v0.13.0` (2026-11-28) added the guild economy: [[craft orders, a wishlist, the material demand, a shopping list and a buy and sell board|Professions-and-Recipes]] and [[guild goals|Guild-Bank]], with sortable tables, Material Symbols icons and a navigation rail; nothing of it has been checked in the game. Each later milestone is released as `v0.<milestone>.0`; `v1.0.0` comes when every planned milestone, up to M25 (sync v2), is done. The pictures in this manual are design previews, not screenshots. `v0.14.0` (2026-11-28) adds the [[announcement board|Announcements]], the [[history of the guild message|MOTD-History]], [[polls|Polls]] and [[kudos|Kudos]], with the in-game checks pending. `v0.15.0` (2026-11-29) adds [[rare sightings|Rare-Sightings]], the [[guild legacy|Guild-Legacy]], [[bingo and bounties|Bingo-and-Bounties]], [[quizzes and Secret Santa|Quiz-and-Secret-Santa]], [[guild builds|Guild-Builds]] and guild auctions on the board, also with the in-game checks pending. `v0.16.0` (2026-11-29) adds the [[guild quests|Quests]]: the quests in every guild character's log, with who has them, also with the in-game checks pending. `v0.17.0` (2026-11-30) adds the [[professions assistant|Professions-and-Recipes]]: a route to 300 with the materials you own and need, a tracker, and where to gather, also with the in-game checks pending. `v0.18.0` (2026-11-30) makes the [[group finder|Groups]] as simple as the game's *Looking For Group*: one page with the groups and *Create group*, the size and the roles set by themselves, requests and answers with a message, and their notices, also with the in-game checks pending. `v0.18.1` (2026-12-01) adds the **Builds** destination of the [[guild builds|Guild-Builds]]: talent trees drawn like the game's, gear sets with the game's tooltips and a mark on what you have, stat priorities and guides by class, spec and content, also with the in-game checks pending. `v0.19.0` (2026-12-01) adds the [[Personal|Personal]] destination: all the characters of your WoW account in one place, a search over their bags, banks and mail, item tooltips that say who holds an item, cooldowns, lockouts and resets, reputations, currencies and quest logs, kept on your computer only; your average item level is shared with the guild. Also with the in-game checks pending. `v0.19.1` (2026-12-01) adds five more [[Personal|Personal]] pages, all kept on your computer and never sent: **Over time** (gold and hours played), a **Diary** per character, **Played with**, **To-do** with reminders and a private **Blacklist**. Also with the in-game checks pending. `v0.20.0` (2026-12-01) adds [[guild discovery|Guild-Discovery]]: a player without a guild right-clicks a member and reads the public profile the guild's officers wrote, and the officers write it in **Officers → Public profile**. Also with the in-game checks pending. `v0.21.0` (2026-12-01) adds [[guild security|Guild-Security]] for officers: a light and a score that say how unusual a character's activity is, a hint and never proof; members are told what is observed. Also with the in-game checks pending. `v0.22.0` (2026-12-02) adds [[guild applications|Guild-Applications]]: a player without a guild applies with a message from a guild's page, and the officers answer from a table. It also switches the names in the side bar off once, for everyone (turn them back on in *Settings → Appearance*). Also with the in-game checks pending. `v0.23.0` (2026-12-02) adds [[nine languages|Languages]]: English, Italian, French, German, Spanish, Portuguese (Brazil), Russian, Korean and Simplified Chinese, chosen in *Settings → General → Language* or from the globe button in the title bar. The translations are a first version, open to corrections; the in-game checks are pending too. `v0.24.0` adds the [[realm guild catalogue|Guild-Discovery]]: guilds that choose it reach players without a guild when these meet one of their members; it is tagged after its in-game checks.

![The Accord tab in the guild window: the roster of the guild with professions and who runs the addon](../specs/mockups/previews/accord-tab-roster.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items, because the addon has not been run in the game yet ([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## Start here

| I want to… | Read |
|---|---|
| Install the addon | [Installation](Installation) |
| Find my way around | [Interface Tour](Interface-Tour) |
| See what waits for me (from `v0.9.0`) | [Action Center](Action-Center) |
| Find or create a guild group (from `v0.9.0`; simple like the game's from `v0.18.0`) | [Groups](Groups) |
| See the quests your guildmates have (from `v0.16.0`) | [Quests](Quests) |
| See which addons the guild uses (from `v0.9.0`) | [Guild addons](Guild-Addons) |
| Say what I play this season (from `v0.10.0`) | [Season roster](Season-Roster) |
| Sign up to a guild event or call a rally (from `v0.10.0`) | [Events](Events) |
| Bring a Discord event into the game (from `v0.10.0`) | [Raid-Helper events](Raid-Helper) |
| Read or write the guild's rules, FAQ and loot page (from `v0.11.0`) | [Guild handbook](Guild-Handbook) |
| Welcome and follow new members (from `v0.12.0`) | [Action Center](Action-Center), [Guild Roster](Guild-Roster), [Likes and Social Index](Likes-and-Social-Index) |
| Order a craft, build a shopping list, buy or sell (from `v0.13.0`) | [Professions and Recipes](Professions-and-Recipes) |
| Level a profession to 300 and find where to gather (from `v0.17.0`) | [Professions and Recipes](Professions-and-Recipes) |
| Follow the guild's goals (from `v0.13.0`) | [Guild Bank](Guild-Bank) |
| Read the guild's announcements and past messages of the day (from `v0.14.0`) | [Announcements](Announcements), [MOTD History](MOTD-History) |
| Vote in a poll, or add a note to a like (from `v0.14.0`) | [Polls](Polls), [Kudos](Kudos) |
| Hear about the rares guildmates see (from `v0.15.0`) | [Rare sightings](Rare-Sightings) |
| Read the guild's firsts and achievements (from `v0.15.0`) | [Guild legacy](Guild-Legacy) |
| Fill the weekly bingo card and take on bounties (from `v0.15.0`) | [Bingo and bounties](Bingo-and-Bounties) |
| Play a guild quiz, or join a Secret Santa (from `v0.15.0`) | [Quiz and Secret Santa](Quiz-and-Secret-Santa) |
| Look at the officers' talent builds and copy them (from `v0.15.0`) | [Guild builds](Guild-Builds) |
| See all your characters, find an item on any of them, follow cooldowns and lockouts (from `v0.19.0`), and your gold and time played over the weeks (from `v0.19.1`) | [Personal](Personal) |
| Find out about a guild as a player without one, or write your guild's public profile (from `v0.20.0`) | [Guild discovery](Guild-Discovery) |
| Find guilds that list themselves in the realm catalogue, or list yours (from `v0.24.0`) | [Guild discovery](Guild-Discovery#find-a-guild) |
| Apply to a guild as a player without one, or answer applications as an officer (from `v0.22.0`) | [Guild applications](Guild-Applications) |
| Change the language of Accord, from the setting or the globe button in the title bar (from `v0.23.0`) | [Languages](Languages) |
| As an officer, see which characters have unusual activity, and set labels (from `v0.21.0`) | [Guild security](Guild-Security) |
| See when the guild usually plays (from `v0.10.0`) | [Availability](Availability) |
| See who plays which character and how to reach them | [Guild Roster](Guild-Roster) |
| Find someone who can craft an item | [Professions and Recipes](Professions-and-Recipes) |
| Understand likes and the social index | [Likes and Social Index](Likes-and-Social-Index) |
| See the bank or ask for an item | [Guild Bank](Guild-Bank) |
| Change my main, my Discord name or the notices | [Settings](Settings) |
| See who made it and the links | [About and credits](About) |
