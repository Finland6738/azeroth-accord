# Guild discovery

> **New in `v0.20.0`**. Nothing on these pages has been checked in the real game.

**Guild discovery** lets a player **without a guild** find out about a guild that uses Accord: they right-click a member (or, from `v0.24.0`, simply meet one of a guild that lists itself), and Accord shows the **public profile** that the guild's officers wrote. It is the one thing Accord shows to people **outside** a guild, so it is built to give away as little as possible.

- **Only between two players.** Nothing is broadcast, there is no channel and there is no list of all guilds. The profile travels only as the answer to a request, in a private addon whisper. The request is your right-click or, from `v0.24.0`, one your Accord sends when you meet a member; only a guild whose officers [listed it](#list-the-guild-in-the-realm-catalogue) answers that one.
- **Only what the officers chose.** The profile has parts (Identity, About, Activity, Recruitment, Requirements, Contact, Members); the officers switch each one on or off, and only the parts switched on are ever sent.
- **Never a member.** No member's name, rank, note, zone, level or login time is in an answer, and the panel has no *Whisper* button to a member.

From `v0.22.0` the page also has **Apply**, the one way to contact a guild: see [[Guild applications|Guild-Applications]].

## If you have no guild

Accord now opens for a character **without a guild**: `/accord`, the minimap button and the addons compartment open the window with a short rail: **Guilds**, **Personal** and **Settings**.

From `v0.24.0` the **Guilds** destination has the **Guild Finder** picture (a tower with three banners), and the same picture is a small round **Guild Finder icon on your screen**:

- **Left click** opens **Guilds → Discover**.
- **Right click** shows a short list of your applications, the new answers first, with **Open my applications** and **Open Accord**.
- The red badge counts the **answers you have not seen yet** ([[Guild applications|Guild-Applications]]).
- **Shift-drag** moves it; each character keeps its own place. It hides during combat.
- *Settings → Notices → Notification icon on screen* hides it ([[Settings|Settings]]).

### Discover a guild

1. **Right-click a player** of your faction (in the world, on the target frame, in a party or raid frame, on a name in the chat) and choose **Discover guild**.
2. The window opens on **Discover** with *Asking …*; the answer takes a few seconds, up to 15.
3. The page shows the guild's profile on two pages, laid out like Azeroth Guild Finder's guild page, in Accord's colours. The left page has the large **emblem** (or the guild's custom logo, see below), the name, the subtitle, the language, faction and commitment tags, **Contact**, *Listed since* and *Updated*, and how old your answer is. The right page has the guild's **banner** with the **Looking for** card over it, then **About**, **Activity**, **Requirements** and, when the officers switched them on, **Members**, **Raid progress**, **Activity numbers** and **Contact** (a Discord invite you can select and copy with Ctrl+C).
   - **Looking for** starts with a badge: green **Recruiting**, yellow **Recruiting: selected classes only**, red **Not recruiting**, always with its icon and word. Each wanted class shows the icons of the specs the guild looks for, ringed in the role's colour (blue tank, green healer, red DPS); hover one for its name.
   - **Activity** shows the guild's activities as coloured badges with their icons: blue for PvE, red for PvP, gold for the economy, purple for social life. The first one is the most important and is a little larger. The commitment has its own colour; the days the guild plays are filled, the others only outlined. Days and hours are in **your** time zone.
   - **Members** shows how many characters were active in the last 7 days and a bar per class, in the class colours, with the class icon under it; hover a bar for the count and the share.
   - **Raid progress** has a row per raid, the newest first: how many bosses the guild has killed, a bar, and a tick when the raid is cleared. Hover a raid for each boss and the day it was **first killed**. The kills come from the guild's [Legacy](Guild-Legacy): a kill shows when at least two guild members were in the group.
   - **Activity numbers** shows dungeon runs, battlegrounds won, enemy players killed in the open world, quests completed and groups with players outside the guild: the last 7 days in large, the total under it, and from how many members with Accord and since when they are counted.
4. **Requirements** are checked against your character: the level and the item level, each with a ✓ or ✗ and the word *met* or *not met*; what your client does not know shows no sign. When the guild looks for your class and role, the panel says **They are looking for your class**.

If the menu has no *Discover guild* entry, use **`/accord guild Name-Realm`** (or `/accord guild` with the player targeted), or the **Discover *Name*'s guild** button in the panel while you target a player.

You can ask the same player **once every 10 minutes** (before that you see the copy you kept) and about six players in 10 minutes. A player who sends no answer at all stops counting among the six after 2 minutes, so players without Accord do not stop your search. You cannot ask a player of the other faction: a whisper does not reach them.

### When there is no answer

If nothing arrives in 15 seconds the panel says *No answer from this player's Accord*. That does **not** mean the guild has no Accord: the player may not have it, or may be busy, and another member may have it. Under it Accord shows what the game itself says about the player: the guild's name and, when the game lets Accord inspect the player, the number of members. From the chat, without a target, the game gives no guild: target the player.

A guild that uses Accord but has not published a profile answers *uses Accord but has not published a profile*.

### Your guild list

Every guild you ask about stays in **Find a guild** (until `v0.23.0` the page was *Discovered guilds*), a table on your computer: emblem, name, faction, commitment, activities, recruiting, whether you meet the requirements, when you discovered it and how old your copy is. Click a column to sort, click a row to read the profile in **Discover**, and use **Remove** (click twice) to take a guild out. It shows the ones of your realm and marks a copy older than 30 days. **Filters** narrow the list: *Recruiting only*, *Looking for my class*, *Requirements met*, *New player friendly*, and menus for role, language, commitment, activity, day and play time. The language menus here and on the application form can be searched by typing, with your game's language first and *Other* last. A language added by a newer version of the addon is not shown until you update.

The list is kept in your personal file, **not** in the guild's data, and it is never sent or exported.

Joining a guild brings the usual rail back; leaving one shows this home again.

### Find a guild

> **From `v0.24.0`** (the realm guild catalogue).

Guilds that chose to be listed also arrive in **Find a guild** on their own: when you **target**, **mouse over** or **group with** one of their members who has Accord, your Accord asks them for the public profile in a private whisper, without a right-click. Nameplates do not count, only your own faction, and a guild is asked at most once a day. The member learns that you use Accord and have no guild; their Accord neither shows nor saves it. *Settings → What I share* says the same in its **Guild catalogue** row.

- **All · Discovered · Catalogue** above the filters: *Discovered* are the guilds you asked for with *Discover guild*, *Catalogue* the ones that arrived on their own. Every filter works on both.
- A guild of the catalogue has a megaphone and the word **Catalogue** in the **Source** column, and shows its emblem, not its custom logo, in the list.
- Opening the page or a guild asks nobody for anything. The custom logo of a guild of the catalogue is downloaded **only** by **Load full profile** on its page, never by a right-click. The button asks the member who has just answered, or else the member you target, when they are of that guild, or a member who answered since you logged in, with the same limits as *Discover guild*. When nobody can be asked, the button is greyed out and its tooltip tells you to right-click a member and choose **Discover guild**.
- The line under the filters says how many guilds arrived **since you last looked**. There is no pop-up for a new guild.
- There is **no limit** on the number of guilds (until `v0.23.0` the list kept 100) and none leaves with age; a copy older than 30 days is still marked.
- **Remove** (click twice) takes a guild out for good: it does **not** come back on its own. A right-click on one of its members and *Discover guild* brings it back.
- A right-click on a member whose Accord has just answered on its own shows that answer at once: in the 10 minutes after it, they do not answer again.

## If you are an officer

Officers and the Guild Master write the profile in **Officers → Public profile**. A step by step editor has **Identity** (with the **emblem**: taken from the guild tabard, or designed; and the **banner**: *Default* or one of six pictures, shown at the top of the guild's page), **About**, **Activity**, **Recruitment**, **Requirements**, **Contact** and **Publish**, and a **preview** beside it, built from the very answer an outsider receives.

- **Publish** writes the profile for everyone; it needs a complete profile (subtitle, a description of at least 30 characters, language, commitment, activity, recruitment). **Save changes** updates it, **Discard changes** (click twice) drops the draft, and **Take back** (click twice) stops showing it while keeping the text for the next publication.
- **About**: tick every **language** spoken in the guild (29 languages, yours first); there is no main language.
- **Recruitment**: choose **Recruiting** or **Not recruiting**. When recruiting, tick the classes and roles you want in the grid (**Tank**, **Healer**, **DPS**; a role a class cannot play is greyed out); the icons of the matching specs appear beside each class. *Any class* with every role makes the badge green; anything less makes it yellow.
- Each **part has a switch** in the Publish step. *Identity* is always on. **Contact** and **Members** start **off**: you decide. *Members* shows only numbers (never names) and only when at least 5 characters were active in the last 7 days. **Raid progress** and **Activity numbers** start **on** in a new profile (a profile written before shows them once you switch them on); they too carry only numbers.
- Your draft is kept on your computer until you publish or discard it. If another officer saved meanwhile, Accord says who, and offers **Save over theirs**.
- At most 20 revisions an hour per officer.
- Until you publish, an outsider's request is answered *uses Accord but has not published a profile*.

### List the guild in the realm catalogue

> **From `v0.24.0`** (the realm guild catalogue).

In **Officers → Public profile → Publish**, under the part switches, **List in the realm catalogue** puts your guild in **Find a guild** of players without a guild without their asking. It is **off** until an officer switches it on, and it can be switched only while the profile is published.

- On: a player without a guild, of your faction, who targets, mouses over or groups with one of your members with Accord receives your public profile (the parts switched on, nothing more) in a private whisper. Members answer as soon as they have received the change.
- It is saved at once, apart from the profile's draft; at most 10 changes an hour per officer.
- Off again, or **Take back**: members stop answering on their own. After a Take back the choice is kept, so publishing again lists the guild again. Copies that players already hold stay with them until they remove them.

### A custom logo

The Guild Master and the officers can put **their own image** in the emblem shield instead of the tabard. An addon cannot open image files, so the image becomes a text code first:

1. Open **[Create guild emblem](https://finland6738.github.io/en/tools/wow-guild-logo/)**, the logo converter on the author's site (in nine languages). Drop, paste or choose a PNG, JPG or WebP image there (a square image with a transparent background works best). The image never leaves your browser: nothing is uploaded.
2. Choose **Whole image** (the image fits inside the shield), **Fill the shield** (it covers the shield and its edges are cut) or **Centered** (the whole image, smaller, in the middle of the shield), whether **transparent areas become black or white**, the **detail** and how many colours (both start at the most; less makes a shorter code). The preview shows the shield as Accord draws it, on the guild page and in the lists.
3. Press **Copy**. In Accord, open **Officers → Public profile → Identity**, paste the code under **Custom logo** and press **Save logo**. The status line says whether the code is valid, with its size in pixels and its colours, or what is wrong with it (cut short, changed, made by a newer converter).

The logo is up to **192 × 259 pixels with up to 255 colours**, and Accord draws it as sharp as your screen allows (one pixel of the logo per pixel of the screen at most). It is saved at once, apart from the profile's draft, and members get it with the guild's data. Players outside the guild get it with the public profile when they discover your guild, once the profile is published. **Remove logo** (click twice) brings the emblem back; to use the logo again, paste its code again. Use only an image you have the right to use.

A code holds only pixel colours: no file, no text, nothing that can run. Any player can switch custom logos off in **Settings → Appearance → Show custom guild logos**; they then see the guild's normal emblem. Older versions of Accord (up to 0.23) always show the normal emblem.

## If you are a member

**Guild → Public profile** (the last page of Guild) shows what players outside the guild see, read only, with *This is what players outside the guild see*; or *Not published*. Members never edit it. You do not need to do anything: your Accord answers a request about the guild, from its copy of the officers' profile, and nothing else.

Your Accord also counts, for your own characters, the dungeon runs, battlegrounds won, enemy players killed outside battlegrounds, quests completed and groups with players outside the guild, and shares these **numbers only** with the guild (at most every half hour), so the profile can show the guild's **Activity numbers**. It counts from the day you have this version.

## What leaves the guild

Only the officers' public profile, only in a whisper, with the parts the officers switched on: when a player outside asks for it with *Discover guild* or, for a guild listed in the realm catalogue, when a player without a guild meets one of its members. If you prefer, the officers can take the profile back at any time.

## Commands

| Command | What it does |
|---|---|
| `/accord guild Name-Realm` | Asks that player for their guild's public profile (also with the player targeted) |
