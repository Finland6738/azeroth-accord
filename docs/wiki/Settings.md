# Settings

Open it with `/accord settings`, or from the **Settings** icon at the bottom of the rail of the panel (its pages: **General**, **What I share**, **Community** and **Info**; without a guild there is no **Community** page). The same page is also in the game's own settings window, under *Options → AddOns → Azeroth Accord*. A change made in one place shows in the other at once, and every change is saved as you make it.

The cards fill the width of the window: **three columns** in a wide window, two in a narrower one, one inside the guild window and in the game's settings window (*Info* has at most two). The page scrolls with the mouse wheel.

![The Settings page: the Appearance card, then contacts and the main character](../specs/mockups/previews/settings.webp)

![The lower part of the page: notifications, Roster columns, the saved data sizes](../specs/mockups/previews/settings-saved-data.webp)

*Design previews, not screenshots (they still show the single column and the larger switches used up to `v0.18.0`): drawn from the addon's own layout and texts with invented characters and items, because the addon has not been run in the game yet ([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## Restore defaults

*(next version)* The cards that hold options (**Appearance**, **Notifications**, **Roster columns**, and on the **Community** page the cards with your own switches) have a **Restore defaults** button. It puts back **that card only**: press it, then press **Confirm**. It is off while everything there is already at its default. It never touches your data (contacts, main character, absence, saved data, backup), and it changes only what you can change: the officers' guild card on the Community page has its own button, which only officers see, and switches every feature on again for the whole guild. In **Notifications** it also restores the quiet hours, how long the on-screen notices stay and their place.

## Appearance

The first card sets how Azeroth Accord looks. The choice is saved **per account**, so every character of yours looks the same, and a change shows at once, without `/reload`.

| Option | Choices | Default |
|---|---|---|
| Language | **Automatic (the game's language)**, or one of the languages Accord is translated into, each written in its own language (today **English**, **Italiano**, **Français**, **Deutsch**, **Español**, **Português (Brasil)**, **Русский**, **한국어** and **简体中文**): see [Language](#language) below | Automatic |
| Theme | **Nebula** (dark, violet and orange), **Aurora** (light, blue and teal), **Accord** (dark, green and gold, the colours of the logo) | Nebula |
| Colour vision | **Normal**, **Red-green (deuteranopia, protanopia)** or **Blue-yellow (tritanopia)**: see [Colour vision](#colour-vision) below | Normal |
| Neon effects | on / off: the glows of the dark themes; off gives flat colours, a little lighter for the computer | on |
| Animations | on / off: fades, slides and the press of the buttons; off makes every change immediate | on |
| Interface size | 80% to 130%: draws Accord larger or smaller, see [Interface size](#interface-size) below | 100% |
| Names in the side bar | off (default) / on: off shows icons only, with the name under the mouse; on makes the bar at the left wider and writes the name beside each icon (the arrow button at the top of the bar does the same; the guild window keeps the icons alone; independent of *Pages of a section*) | on |
| Minimap button | on / off: the Accord button by the minimap; a left click opens or closes Accord, and you can drag it | on |
| Pages of a section *(new)* | *At the side*: the pages of each place in a menu at its left, with their names (it closes to icons with the arrow before the place's name, and in a narrow window or the guild window it is icons only). *At the top*: a row of icons at the top, with the name under your mouse. The change shows at once, without `/reload`. It is a choice of look: the rail, the pages and your data stay the same ([Interface tour](Interface-Tour#the-panel)) | At the side |
| Open Accord inside the guild window | on / off: off, the Accord tab of the guild window opens the larger Accord window in its place; on, Accord opens inside the guild window, which is smaller | off |
| Show custom guild logos | on / off: on, a guild that made its own logo shows it in its emblem (see [Guild discovery](Guild-Discovery#a-custom-logo)); off, every guild shows its normal emblem and Accord does not ask other guilds for their logo | on |
| Font | **Accord's fonts** (Orbitron, Outfit, JetBrains Mono) or the **game font** | Accord's fonts |

Hover a switch for a short explanation. A font the game has not loaded yet shows everywhere after `/reload` (the game reads new font files only then). Class colours and item colours are the game's own and do not change with the theme; on the light theme a player's name is dark and the mark next to it (the role icon, or the small square) carries the class colour.

### Interface size

The size applies to everything Accord draws on the screen: the window, its dialogs, drop-down lists and menus, its tooltips, the on-screen notices and the floating icons. A change shows at once, also on what is open.

- No text is drawn smaller than 9 points: at 80% the smallest texts are made a little larger than the rest would suggest.
- A large dialog that would not fit on your screen is drawn smaller than the chosen size (never under 90%, or under your size when that is lower).
- Two things keep the game's size: the Accord panel inside the guild window, and the game's own tooltips for items and spells, which Accord shares with the game and the other addons.

### Language

Accord speaks the language of your game client by default (**Automatic**). The menu lets you pick another one for Accord only; the game keeps its own language.

- The choice is saved **per account** and takes effect **after a reload**: the line under the menu says *Accord switches to … after a reload.* and offers **Reload now** (not during combat).
- **The globe button** in the title bar, left of the bug (*Send feedback*) button (and in the same place of the guild window's row at the top), opens the same menu without going to Settings: *Automatic* and the languages on offer, a check on the current one. Choosing one saves the same setting and prints that a reload is needed; the menu then offers **Reload now** (or type `/reload`).
- The line *Game: … Accord: …* tells which language your client has and which one Accord uses now.
- **Names that come from the game stay in the game's language**: classes, races, zones, items, recipes, ranks and quests are written by the game, not by Accord.
- A language is listed only when its translation is **complete** and your game client can **draw its letters**. The French, German, Spanish, Portuguese, Russian, Korean and Chinese texts are a **first translation** made for Accord (with the words of the game's own interface) and not yet reviewed by native speakers: if one reads wrong or unnatural, or is too long for its box, please report it with the *Translation report* issue template on GitHub (the glossaries are in `docs/translations/` of the repository).
- One table serves the variants of a language: a Mexican Spanish client uses Spanish, a Portuguese client Brazilian Portuguese, and a Traditional Chinese client Simplified Chinese.
- The names of the languages in the menu are each written with a font of their own script, so a Korean player finds *한국어* even when Accord is in English.
- Russian, Korean and Chinese use the Noto fonts that come with Accord (restart the game once after the update; see [Languages](Languages)), or the game's own font on a client of that language. The *Font* choice does not change them.
- Wrong or clumsy translation? Report it with the [Translation report](https://github.com/Finland6738/azeroth-accord/issues/new?template=translation.yml) form.

### Colour vision

For a colour vision deficiency, this menu changes **only the colours that carry a meaning**, in every theme, so they stay apart: the states (done, warning, error), the level of a quest, the difficulty of a recipe and the communities of the group map. Backgrounds, texts and the theme's accent do not change, and **Normal** leaves the theme exactly as it is.

| Mode | Success | Warning | Error | Neutral |
|---|---|---|---|---|
| Red-green (deuteranopia, protanopia) | blue | amber-yellow | vermilion | grey |
| Blue-yellow (tritanopia) | teal | pink | red | grey |

In these two modes a colour is never alone: the level of a quest (in the Quests list and in the card of who has a quest) and the difficulty of a recipe in the profession catalogue get small pips next to them, one to five for a quest (trivial to very hard), none to three for a recipe (no skill-up to a sure one). Every colour keeps the contrast of the theme (4.5:1 for text). In every mode, on a selected row of a list the state colours and the muted text are written in the colour of the selection, so they stay readable. Class colours are the game's and stay as they are, with the class name or icon next to them.

## Contacts shared with your guild

- Your **BattleTag** is read from the game and shown here.
- Type your **Discord name** (user name only, 2 to 32 characters, no spaces, no links) and press *Save*. It is used only when the game does not already show your Discord name to your guildmates.

Both are **always shared with your guild**, so guildmates can reach you: there is no switch. Nothing leaves the guild.

What your addon shares (also your addon list, when you usually play and your quest log) has **no switch**: it is always on, and *What I share* shows it.

## Main character

Pick which of your characters is your **main**. It leads your characters in the grouped Roster and on the member card ([[Guild Roster|Guild-Roster]]). Until you pick one, the highest-level character leads. The menu lists the characters of your account on this realm.

If your account has two or more characters and you never picked a main, opening Accord shows **Choose your main** over the panel: pick the character (the highest one is preselected) and press **Confirm**. It cannot be skipped; you can change the choice here later. It does not appear in combat.

## Absence

Tell your officers when you will be back: type the **return date** (YYYY-MM-DD, at most 180 days ahead) and press **Save**; **Clear** removes it. Until that day, included, officers do not count you as inactive. Only officers see it, and no reason is asked. The card shows what **your** account declared. The same from the chat: `/accord away 2026-12-31`, `/accord away off`. See *Declared absences* in [[Guild Roster|Guild-Roster]].

## Notifications

| Option | Who sees it | Default |
|---|---|---|
| Tell me in chat about new bank requests | officers only | on |
| Tell me in chat when my bank requests are decided | everyone | on |
| Notification icon on screen | every player in a guild, and players without a guild | on |
| Only when something is pending *(next version)* | officers only | on |

The **notification icon** is a small round icon you move with Shift-drag (each character keeps its place); it hides during combat. Officers see the guild emblem and the applications waiting, with a quick list on right click ([[Guild applications|Guild-Applications]]); without a guild it is the Guild Finder icon with the answers to your applications ([[Guild discovery|Guild-Discovery]]). *Only when something is pending* keeps the officers' icon away while no application waits. Everyone else in a guild gets a **bell** instead: it appears while a notice is not seen yet in *Action Center > Notices*, shows how many, lists them by module in its tooltip and opens the Notices page on a click. Officers and players without a guild keep their own icon and see the same count on a small bell at its lower right. The count is on the icon only, not on the minimap button. The sound of a new application is the *Sound* switch of the *Applications* notices below.

Each option is a switch. From `v0.9.0` the same card also lets you choose whether the bank notices come as a chat line, a box on screen or a sound, and every notice is kept in the history ([[Action Center|Action-Center]]). It also has the **quiet hours**: when notices wait ([[Action Center|Action-Center]]), and the switch of the chat line of the **summary at login**. Notices never flood you at login. Switching them off does not hide anything: the counter on the Accord tab and the Bank view always show what is waiting ([[Guild Bank|Guild-Bank]]).

After `v0.16.0` the card also has **Show an example notice** and **Reset position** for the [[on-screen notices|Action-Center]], which come out at the bottom left and can be dragged.

*(next version)* **How long they stay** sets how long a notice stays on screen: **4**, **6** (default) or **10** seconds, or **Until closed**. The time stops while the mouse is on it. A notice that asks you to do something keeps its own time.

From `v0.13.0` the notices of [[craft orders|Professions-and-Recipes]] (a new order for you, a step on your order, an order delivered) and of [[guild goals|Guild-Bank]] (a goal reached) have switches too. If you hid somebody's [[board posts|Professions-and-Recipes]], the data card offers to show them again. From `v0.15.0` the notices of [[guild auctions|Professions-and-Recipes]] (somebody bid more than you, you won an auction, your auction ended) have switches too.

From `v0.15.0` the **box on screen** is on by default for the bank, craft order, board, auction, group and new-version notices, and *New groups that fit my filters* is on. From the next version, **An officer asks me to install a pinned addon** switches that notice ([[Guild addons|Guild-Addons]]). From `v0.18.0` the groups have one more switch, *My listing closed because I lost the lead* (the one for a member's proposal is gone with the proposal), and every group notice can also be stopped from the notice itself ([[Groups|Groups]]). The board has switches for *Somebody wants my post*, *The other side confirmed a deal* and *My post expired*, the auctions one for *A new bid on my auction*, and **Notify me of new versions** (on by default) tells you once when a newer Accord can be downloaded from CurseForge ([[Action Center|Action-Center]]).

*(From `v1.0.0`.)* The guild [[events|Events]] have their own switches: *A new guild event*, *An event I signed up for changed or was cancelled*, *I have a place, or my place changed*, *An event I have a place in starts in 30 minutes* and *I get a warning, or one is taken back*. They are on at first and follow the quiet hours.

From `v0.14.0` there are switches also for **New announcements** ([[Announcements|Announcements]]), **New polls** and **Results of the polls you voted** ([[Polls|Polls]]) and **Notes with likes** ([[Kudos|Kudos]]).

From `v0.15.0` the **Community** page of Settings says what each community feature sends and holds the few things you choose: *Share and receive rare sightings* (off by default) and *Share rares without asking* ([[Rare sightings|Rare-Sightings]]), and *Share my bingo with the guild* (off, [[Bingo and bounties|Bingo-and-Bounties]]). The [[guild legacy|Guild-Legacy]], the bingo and the bounties, the [[quizzes and the Secret Santa|Quiz-and-Secret-Santa]] and the [[guild builds|Guild-Builds]] are always on for you: only the officers can switch a feature off, for the whole guild, on the same page. The notices have switches for **Ask me to share a rare I see**, **Rares seen by guildmates**, **New guild firsts and entries**, **Guildmates who make a bingo**, **New bounties**, **Bounties you won**, **A quiz starts**, **A Secret Santa opens**, **The draw is done** and **New builds for my class**.

From `v0.19.0` the module **Personal** has a switch for **A profession cooldown of one of my characters is ready** ([[Personal|Personal]]). The **Equipment requests** of guildmates have no switch: each one asks you, with **Share**, and closing it declines.

## Words in guild chat

*(From `v1.0.0`.)* The card **Words in guild chat** lets you hear when something you care about is said in guild chat: add a word (*enchanter*, *summon*, your guild's raid night) with the field and **Add**, or turn on **My character's name**. When a guildmate says one of them you get a notice, like the other [[notices|Action-Center]] (a line in the chat and a box on screen, a sound if you chose it, and nothing during a fight or inside an instance). It is **off until you add a word or turn the name on**.

- Only **whole words** count, in any case, also with accents and in Cyrillic: *healer* is found in *Healer?* but not in *healers*. A word in Chinese or Korean is found inside a sentence.
- Up to **10 words** of 2 to 24 characters; remove one with the bin icon. The same word does not notify again for **2 minutes**.
- Never for your **own messages** (any character of your account).
- The notice names the **word** and **who said it**. The message is never saved or sent, and these notices are not kept after you log out. Nothing is sent to anyone.

## What is new

The **Info** page has a **What is new** card with the title of each piece of news of the latest release, each with its icon. A click on a title, or on the megaphone at the top right of the card, opens the **news window** with the news of the last three releases, whatever you have seen. After you update Accord that window opens by itself, once ([[Action Center|Action-Center]]); *Tell me what is new after an update*, in the Notifications card, switches that off, and the news stay on the Info page.

![The Info page: the titles of the news of the release and the icon that opens the news window (design preview)](../specs/mockups/previews/news-about.webp)

## Roster columns

Click the chips of the columns the Roster table shows (a filled chip is shown); the name column is always there. *Restore defaults* puts them back. The choice is saved **per character**.

## Saved data

Shows how big the addon's saved data is on your computer (estimates of the saved file): the account, this character and the current guild, with one line per kind of data of the guild and its number of records. It contains no names.

### When the guild sync waits

*(next version)* The sync pauses by itself so that raids and fights are not disturbed. There is no switch.

- **In a dungeon, raid, battleground, arena or scenario, on a flight path and in a vehicle** Accord stops exchanging guild data. Your own changes are **saved as usual** and sent afterwards, and what your guildmates changed meanwhile reaches you then: a few seconds to a minute later (not all at once, so a whole raid leaving together does not flood the guild channel).
- **In combat** nothing is sent and nothing is lost: the sync goes on a few seconds after the fight.
- Some things **keep working**: raid events and sign-ups, the season, the officers' loot choice, group listings and rallies, what you ask for by hand (a guildmate's recipes, the build guides), likes, kudos, polls and the other features you use with a click. The silence during boss fights stays as it is.
- **On a boat or a zeppelin the sync does not pause**: the game does not tell an addon that you are on one.
- While it pauses outside combat, the top bar of the Accord window says *sync paused for now*, and this card says *Paused now*.

## What I share

The **What I share** page, between *Settings* and *Info* at the top of the panel, shows everything **this character** publishes to your guild, as it was last sent. It does not guess: each card reads the records your client holds under this character's name, the same ones it sent (or is about to send) to your guildmates.

Every card says **who receives** the data, **when it goes out** and **what it contains now**, with how long ago it was updated and its revision number.

| Card | What it shows |
|---|---|
| Contacts | your BattleTag and Discord name; always shared, there is no switch |
| Recipes | each profession: name, rank and the number of recipes |
| Time played together | the last 7 days: how many pairs and minutes per day. The pairs name your guildmates, not only you |
| Loaded addons *(from `v0.9.0`)* | how many addons your list holds and the first five, always shared; the list reaches the whole guild, and Accord shows who uses an addon only to officers ([Guild addons](Guild-Addons)) |
| Quest log *(from `v0.16.0`)* | how many quests your log holds and the first five, always shared ([Quests](Quests)) |
| When you usually play *(from `v0.10.0`)* | how many hours of the week your map holds and over how many weeks, always shared ([Availability](Availability)) |
| Guild events *(from `v1.0.0`)* | the events you made, your sign-ups, the line-ups you saved and, for officers, the marks of the warnings you gave (the character, never why); *Warnings you received* is kept only on this computer ([Events](Events)) |
| Rallies and answers *(from `v0.10.0`)* | your open or just ended [rallies](Events) and your answers; removed 10 minutes after the rally ends |
| Guild bank snapshots | the tabs you read (name, number of items), the money and the logs |
| Your bank requests | your latest 5 requests and their status |
| Likes | how many likes your account has given (kept only on this computer) |
| Sync summary | the addon version, a fingerprint of the records you hold (never their content) and whether you play with a controller or with mouse and keyboard |
| Absence | the return date you declared; to the officers only, no switch (*Clear* removes it) |
| Officer data | officers only: the like-ledger entries and guild settings you wrote |
| Craft orders, Wishlist, Buy and sell posts *(from `v0.13.0`)* | your [orders and crafter steps, wishlist entries, posts and answers](Professions-and-Recipes); to the whole guild |
| Bags, bank and mail counts; Shopping list *(from `v0.13.0`)* | kept **only on this computer** |
| Profession levelling *(from `v0.17.0`)* | your route, what Accord has seen of recipes, nodes and locked boxes, what raised your Forever skills, your choices and the tracker's place: **only on this computer**, never sent |
| Auctions and bids *(from `v0.15.0`)* | your [auctions and bids](Professions-and-Recipes); to the whole guild |
| Rare sightings *(from `v0.15.0`)* | only if you switched it on: the creature, the zone name and the time, to the guildmates who also did, in whispers ([Rare sightings](Rare-Sightings)) |
| Guild legacy *(from `v0.15.0`)* | the guild firsts you were part of, with your name, to the whole guild ([Guild legacy](Guild-Legacy)) |
| Bingo *(from `v0.15.0`)* | a bingo or a full card, only with sharing on, and your claims of bounties, to the whole guild ([Bingo and bounties](Bingo-and-Bounties)) |
| Bounties *(from `v0.15.0`)* | officers only: the cards, bounties and winners you wrote; the whole guild sees them |
| Quiz answers *(from `v0.15.0`)* | your answer, only to the officer who runs the quiz, in a whisper ([Quiz and Secret Santa](Quiz-and-Secret-Santa)) |
| Quiz results *(from `v0.15.0`)* | officers only: the results of the quizzes you ran; the whole guild sees them |
| Secret Santa *(from `v0.15.0`)* | that you joined and your wish, to the whole guild; your key only to the organizer, in a whisper ([Quiz and Secret Santa](Quiz-and-Secret-Santa)) |
| Guild builds *(from `v0.15.0`)* | officers only: the [builds](Guild-Builds) you wrote; the whole guild sees them |
| Guild goals *(from `v0.13.0`)* | officers only: the [goals](Guild-Bank) you wrote; the whole guild sees them |
| MOTD history *(from `v0.14.0`)* | the [guild messages](MOTD-History) this character recorded; to the whole guild |
| Poll votes *(from `v0.14.0`)* | your choice goes to one officer, who publishes it without your name ([Polls](Polls)) |
| Notes with likes; Notes you received *(from `v0.14.0`)* | to the person you like, through one officer; the notes received stay **only on this computer** ([Kudos](Kudos)) |
| Announcements; Polls *(from `v0.14.0`)* | for who can post and for officers: the [announcements](Announcements) and [polls](Polls) you wrote; the whole guild sees them |
| Officer tools | officers only: the roster changes this character observed, the absences you set and the inactivity tiers you chose; to the officers only |

Your other characters are not listed as published by this one: each publishes its own records when you log in with it.

### No switches

The page only shows: nothing here can be switched off, and nothing the addon shares has a switch elsewhere. Time played together, your addon list, when you usually play and your quest log are **always on**, like your recipes, bank snapshots, characters, BattleTag and Discord. If an earlier version had one of them switched off, it is on again after the update, and what had been withdrawn is sent again.

A few things still go out only if **you** choose: rare sightings and your bingo results (Settings, **Community**) and the mentor offer (the **Mentors** page).

## Backup and restore

The **Backup** card at the bottom of the page (or `/accord backup`) moves **your own** data to another computer, for example after you reinstall the game or when you play from a second PC. Most of what Accord shows comes back from your guildmates by itself; the backup carries what only your computer knows.

What is in it:

- your characters (name, class, level, guild and when they were last seen) and the main you chose on each realm;
- these settings: theme, effects, animations, font, notices and your Discord name;
- your own records in each guild you know: your alt list, your contacts and your recipe lists;
- the **account token**, so your likes continue as before (the same pseudonym: a like you already gave is not counted twice);
- the [[kudos|Kudos]] you received, the notes that came with likes *(from `v0.14.0`)*: no other computer has them;
- your **to-do list** and your **blacklist** of [[Personal]], so a new computer gets them back. The blacklist holds **data about other people** (their names and your reasons). Not included: what the reminders already said, when a listed player was last noticed, and tasks ticked more than 30 days ago.

What is **never** in it: other players' data of any kind, apart from what you wrote in your blacklist (their alts, contacts, recipes, likes), the time played together, the bank (snapshots, logs and requests), the guild's settings and the position of the window. They belong to the guild, or to this computer, and come back from the guild.

**Export** opens a box with the whole text already selected: press **Ctrl+C**, then paste it into a text file you keep. It is one long line that starts with `AZACCORD1:` (or `AZACCORD2:` when it holds the kudos you received; an older Accord says that backup is from a newer version). The to-do list and the blacklist do not change that number: an older Accord imports the rest and leaves them out.

> **Keep this text private: it holds your account token.** Someone who publishes your token blocks your likes until they stop. Do not paste it in a chat, a forum or a bug report.
>
> **While your blacklist has somebody on it**, the card and the export box also say that the text holds data about other people. Keep it as private as the list itself. Accord never sends it: it leaves your computer only if you copy it somewhere.

**Import**, on the other computer: log in with any character of the account, open the card, press **Import**, paste the text (**Ctrl+V**) and press **Check**. Nothing changes yet. A valid text shows what it would change: the token (kept or replaced), the characters it adds, the main, each setting that differs (old → new) and, for each guild, how many of your records it restores and how many stay because this computer already has a newer version. A record is never replaced by an older one. Press **Import** to apply it, or **Cancel** to go back. Accord then publishes your own records again.

**The to-do list and the blacklist are merged**: everything on this computer stays as it is, and what the backup has and this computer does not is added. A player is the same by their character (GUID) when both entries know it, else by name and realm: your reason on this computer stays. A task with the same text, character and date, or one you reworded after the export, is not added twice. Something you removed after the export comes back. If a list is full (200 tasks, 500 players), what does not fit is not imported, and the preview and the result say how many.

A text is refused, and nothing changes, when:

| Message | Why |
|---|---|
| *This is not an Azeroth Accord backup.* | the text is empty, too long (over 256 KB) or does not start like a backup |
| *This backup was made by a newer version of Azeroth Accord. Update the addon and try again.* | the text comes from a newer Accord |
| *The backup is damaged or incomplete: copy the whole text again.* | a piece is missing or a character changed in the copy |
| *This backup contains data Accord cannot use (…). Nothing was changed.* | a part of it is not valid (the token, the characters, the main, the settings, the records, the to-do list or the blacklist) |
| *This backup belongs to another account. Nothing was changed.* | the token is not this computer's and this computer knows characters the backup does not list |

Spaces and line breaks added by the copy do not matter. There is no backup in demo mode, and no import while the saved data was written by a newer version of Accord (it is read-only then).
