# Commands

Type them in the chat box. `/acc` works everywhere `/accord` does. The answers appear only in your own chat window;
nothing is posted to other players.

## The window

| Command | What it does |
|---|---|
| `/accord` | opens or closes the Accord window. Without a guild it opens the short window of [Guild discovery](Guild-Discovery) |
| `/accord <page>` | opens the page with that id: see [Pages by id](#pages-by-id) |
| `/accord resetwindow` | puts the window back to its default size, in the middle of the screen |
| `/accord settings` | opens the [Settings](Settings) |
| `/accord backup` | opens the [Backup](Settings#backup-and-restore) card of the Settings |
| `/accord about` | opens the [Info](About) page; `/accord about chat` prints the credits in the chat |
| `/accord demo` | fills every page with an invented guild: see [Demo mode](#demo-mode) |
| `/accord help` | lists the commands; `/accord help bank` lists only the lines with that word |

## Pages

| Command | What it opens |
|---|---|
| `/accord inbox` | the [Action Center](Action-Center): what waits for you |
| `/accord welcome` | the [welcome checklist](Action-Center#welcome-checklist) for new members |
| `/accord news`, `/accord motd` | the [Announcements](Announcements), the [MOTD history](MOTD-History) |
| `/accord roster` | the [Guild roster](Guild-Roster) |
| `/accord reputation` | [likes, the social index and people to meet](Likes-and-Social-Index) |
| `/accord addons` | the [Guild addons](Guild-Addons) |
| `/accord schedule`, `/accord events` | the guild [Events](Events) |
| `/accord groups` | the [Group finder](Groups) |
| `/accord quests` | the [Quests](Quests) of your guildmates; `/accord quests deadmines` searches |
| `/accord availability` | [when the guild usually plays](Availability) |
| `/accord professions` | the [guild recipes](Professions-and-Recipes) |
| `/accord shopping` | your [shopping list](Professions-and-Recipes#shopping-list) |
| `/accord level` | [Levelling](Professions-and-Recipes#levelling); `/accord level tailoring` opens it on a profession |
| `/accord bank`, `/accord goals` | the [Guild bank](Guild-Bank), the [guild goals](Guild-Bank#guild-goals) |
| `/accord market` | the [Market](Professions-and-Recipes#the-market): wishlist, demand, board and auctions |
| `/accord builds` | the talent trees of the [Guild builds](Guild-Builds) |
| `/accord handbook` | the [Guild handbook](Guild-Handbook); `/accord handbook rules` opens that page |
| `/accord polls`, `/accord kudos`, `/accord legacy` | the [Polls](Polls), your [Kudos](Kudos), the [Guild legacy](Guild-Legacy) |
| `/accord rares` | the [Rare sightings](Rare-Sightings) |
| `/accord bingo`, `/accord quiz`, `/accord santa` | the [Bingo and bounties](Bingo-and-Bounties), the [Quiz, the Secret Santa](Quiz-and-Secret-Santa) |
| `/accord blacklist` | your private [Blacklist](Personal#blacklist); `/accord blacklist guild` the [Guild blacklist](Guild-Blacklist) |

## Commands that do something

| Command | What it does |
|---|---|
| `/accord away 2026-12-31` | declares that you are away until that day, for the officers only; `/accord away off` clears it, `/accord away` shows it ([Declared absences](Guild-Roster#declared-absences)) |
| `/accord blacklist Name` | opens the form of your private blacklist with that name; the reason is still to write |
| `/accord guild Name Surname` (or `Name-Realm`) | asks a player for their guild's public profile, from a character without a guild; without a name, the player you target ([Guild discovery](Guild-Discovery)) |
| `/accord rares share` | shares your target, or the rare that waits, with the guildmates who want it ([Rare sightings](Rare-Sightings)) |
| `/accord recruit` | officers: the [recruitment text](Season-Roster#recruitment-text), to copy and post yourself |

## For a bug report

| Command | What it does |
|---|---|
| `/accord debug` | opens the [diagnostic report](Reporting-Bugs-and-Feedback#the-report), already selected: Ctrl+C, then paste it. It holds no player, guild, BattleTag or Discord names |
| `/accord debug save` | keeps the whole report and a sample of the counters in the saved data, for a problem that builds up over a long session |
| `/accord debug wire` | sends a long message (about 6 KB) to your own character and says whether it came back whole, damaged or not at all, and after how many seconds. Only you receive it, and nothing of it is kept. Not in demo mode, in a fight or while the chat is closed to addons |
| `/accord debug talents` | shows the talent trees as your client gives them, for a problem with the [Guild builds](Guild-Builds) |
| `/accord debug gc` | frees unused memory once and prints the memory before and after; it can freeze the game for a moment |
| `/accord debug cap 2` | for this session, how many milliseconds of each frame Accord's background work may use out of combat (0.5 to 4; 2 by default; 4 is what all the addons that use the same shared library have together, so Accord cannot take more); without a number it prints the value. A tool to study stutters, not a setting to keep |

An unknown word prints one line that points to `/accord help`.

## Pages by id

`/accord <page>` opens any page you can see, also those without a command of their own. The ids are the same in every
language; `view:page` opens one page of a view that has several.

| Place | Ids |
|---|---|
| Home | `actions` (`actions:inbox`, `actions:notices`), `news`, `motd` |
| Personal | `characters`, `search`, `timers`, `progress`, `todo`, `collections`, `overtime`, `diary`, `partners`, `blacklist` |
| Guild | `roster`, `reputation`, `mentors`, `addons`, `gblacklist`, `profile` |
| Events | `schedule`, `groups`, `quests`, `rallies`, `availability`, `repeats` |
| Professions | `professions`, `orders`, `shopping`, `levelling` |
| Economy | `bank`, `market`, `goals` |
| Builds | `build`, `talents`, `gear`, `stats`, `guides` |
| Raid | `season` |
| Community | `handbook`, `polls`, `kudos`, `legacy`, `rares`, `bingo`, `quiz`, `santa` |
| Officers | `officers:toreview`, `officers:queue`, `officers:inactive`, `officers:timeline`, `officers:attendance`, `officers:warnings`, `officers:security`, `officers:accounts`, `officers:applications`, `officers:trials`, `officers:profile` |
| Settings | `settings`, `settings:share`, `settings:key`, `settings:community`, `settings:info`; officers also `settings:changeover`, the Guild Master also `settings:officerkeys` |
| Guilds (without a guild) | `discover`, `discovered`, `applications` |

Where a word is both a command and an id (`blacklist`, `builds`, `shopping`), the command wins. The id of a page you
cannot see counts as an unknown command.

## Other ways to open Accord

- the **minimap button**: a left click opens or closes the window (*Settings → Appearance → Minimap button* hides it);
- the **AddOn Compartment**, the addon list button next to the minimap: click *Azeroth Accord*;
- a **key binding**: *Options → Keybindings → AddOns → Azeroth Accord*. One opens or closes the window; four more open
  the Action Center, the Group finder, My characters and Search. None is bound until you choose a key;
- the **Accord tab** of the guild window.

## Demo mode

`/accord demo` fills every page from an **invented guild**, "Demo Guild", of 60 members. It works without a guild and
without a connection, so it is also the way to look at the addon before you join one. Type it again, or press *Exit
demo*, to leave.

- **Nothing is sent**: not a message to the guild, not a whisper, not an invitation. A strip at the top says so.
- **Nothing is saved**: you play on a copy of your data. A like, a request or a theme you choose in the demo disappears
  when it ends, and your real data comes back exactly as it was. A `/reload` also ends the demo.
- You are an officer of the invented guild, so the officers' pages are there too.
- Profession and recipe names come from the game; one the game does not know shows its number.
