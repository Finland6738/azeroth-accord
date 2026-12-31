# Guild discovery

The **public page** of a guild that uses Accord, for players **without a guild**: what the guild does, when it plays,
whom it looks for. It is the one thing Accord shows to people outside a guild, so it gives away as little as possible.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

| | |
|---|---|
| **Between two players only** | there is no channel, no server and no list of all guilds. The page travels in a private addon whisper, as the answer to a request |
| **Only what the officers chose** | each part of the page has a switch |
| **Never a member** | no member's name, rank, note, zone, level or login time is in an answer |

## If you have no guild

`/accord` or the minimap button opens a window with **Guilds**, **Personal** and **Settings**.

### Discover a guild

1. **Right-click a player** of your faction and choose **Discover guild**. If the entry is not there, type
   `/accord guild Name Surname` (`Name-Realm` where the game has realms), or `/accord guild` with the player targeted.
2. The answer takes a few seconds, up to 15.
3. Read the page: the emblem and the banner, **Looking for** with the classes and specs they want, **About**,
   **Activity** with days and hours in **your** time zone, **Requirements** checked against your character, and, when
   the officers show them, members, raid progress, activity numbers and a Discord invite.
4. If you like it, press **Apply**: see [[Guild applications|Guild-Applications]].

You can ask the same player once every 10 minutes, and about six players in 10 minutes. A player of the other faction
cannot be asked.

| The answer | What it means |
|---|---|
| *No answer from this player's Accord* | the player may not have Accord, or may be busy. Another member may have it |
| *uses Accord but has not published a profile* | the officers have not published a page |

### Find a guild

*Guilds → Find a guild* is a table of the guilds you know, on your computer. Sort it by any column, filter it
(recruiting, looking for my class, requirements met, language, days…), click a row to read the page.

- **Discovered** are the guilds you asked for.
- **Catalogue** are guilds that chose to be listed. When you **target**, **mouse over** or **group with** one of their
  members with Accord, your Accord asks for the public page by itself, at most once a day for each guild. The member's
  addon learns that you use Accord and have no guild; it neither shows nor saves it.
- **Load full profile** downloads the custom logo of a guild of the catalogue.
- A copy older than 30 days is marked. **Remove** takes a guild out for good; only *Discover guild* brings it back.

The list is never sent or exported.

### The Guild Finder icon

A small round icon on your screen, with a badge for the answers to your applications that you have not seen. **Left
click** opens the page, **right click** your applications, **Shift** and drag moves it. *Settings → Notifications →
Notification icon on screen* hides it.

## If you are an officer

*Officers → Public profile* has an editor, step by step, with a **preview** built from the very answer an outsider
receives.

| Step | What you write |
|---|---|
| **Identity** | subtitle, emblem (from the tabard, designed, or a [custom logo](#a-custom-logo)), banner |
| **About** | the description and every language spoken in the guild |
| **Activity** | activities, the most important first; commitment; days and hours |
| **Recruitment** | recruiting or not, and the classes and roles you look for |
| **Requirements** | level and item level |
| **Contact** | a Discord invite |
| **Publish** | a switch for each part, then **Publish** |

- **Publish** needs a subtitle, a description of at least 30 characters, language, commitment, activity and recruitment.
- **Contact** and **Members** start **off**. *Members* shows only numbers, and only when at least 5 characters were
  active in the last 7 days. *Raid progress* and *Activity numbers* carry only numbers too.
- **Save changes** updates the page. **Take back** stops showing it and keeps the text.
- If another officer saved meanwhile, Accord says who, and asks before saving over theirs.

### List the guild in the realm catalogue

**List in the realm catalogue**, in the *Publish* step, puts your guild in **Find a guild** of players without a guild
who meet your members. It is **off** until an officer switches it on.

- On: a player without a guild, of your faction, who targets, mouses over or groups with one of your members with Accord
  receives the public page.
- Off, or after **Take back**, members stop answering by themselves. Copies that players already hold stay with them.

### A custom logo

Your own image in the emblem's shield. An addon cannot open image files, so the image becomes a text code first:

1. Open **[Create guild emblem](https://finland6738.github.io/en/tools/wow-guild-logo/)** and choose a PNG, JPG or WebP
   image; a square one with a transparent background works best. The image never leaves your browser.
2. Choose how it fits the shield, the detail and the colours. The preview shows it as Accord draws it.
3. Press **Copy**. In Accord, *Officers → Public profile → Identity*, paste the code under **Custom logo** and press
   **Save logo**.

The logo has up to 192 × 259 pixels and 255 colours. **Remove logo** brings the emblem back. A code holds only pixel
colours: nothing in it can run. Any player can hide custom logos in *Settings → Appearance*. Use only an image you have
the right to use.

## If you are a member

*Guild → Public profile* shows what players outside the guild see. You do not need to do anything: your Accord answers
with its copy of the officers' page, and nothing else.

Your Accord also counts dungeon runs, battlegrounds won, enemy players killed, quests completed and groups with players
outside the guild, and shares these **numbers only** with the guild, for the page's *Activity numbers*.

## What leaves the guild

Only the public page, only in a whisper, with the parts the officers switched on: to a player who asks with *Discover
guild*, or, for a guild listed in the catalogue, to a player without a guild who meets one of its members.
