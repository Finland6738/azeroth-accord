# Guild roster

Every member of the guild in one table, grouped by player, and a **card** for each one: who they are, what they craft,
how to reach them. The officers' pages for inactive players, trials and the timeline are here too.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## At a glance

| I want to… | Do this |
|---|---|
| find somebody | type a name or a profession in the search box, or use the filters |
| see a player's alts | click the chevron before the name (**By account** groups the table by player) |
| know more about a member | click the row: the [member card](#the-member-card) opens |
| whisper or invite | right-click the row |
| know who runs Accord now | read the [Addon dot](#the-addon-dot) |
| choose the columns | the **Columns** button, remembered for each character |

![The Roster table: sortable columns, filters for online, account, class, role, rank and profession, and the column chooser](../specs/mockups/previews/roster-table.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented characters
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## The table

Name, level, class, rank, zone, last online, two professions and the Addon dot. Click a title to sort, click it again to
reverse; members with nothing in that column go last. The item level is on the [member card](#the-member-card).

- **Filters**: *Online*, *By account*, *Class*, *Role*, *Rank* and *Profession*. When they hide everybody, **Clear
  filters** shows the guild again.
- The count above the table (*7 of 31 members*) counts characters, not rows.
- *Columns* also offers **Main spec** while a season is open, and **Warnings**, the number of
  [event warnings](Events#attendance-and-warnings-officers) of a player: the same for every member, never the reason.
- Click a profession to see the guild's recipes of that profession.

### Roles

The mark before a name has the colour of the class. It comes from the character's **talents**, the tree with the most points:

| Mark | Role |
|---|---|
| shield | tank |
| healer's case | healer |
| swords | melee damage |
| bow | ranged damage |
| wand | caster damage |
| small square | not known |

A few talents change the mark. A Feral druid with *Natural Reaction* and *Thick Hide*, or an Enhancement shaman with
*Anticipation*, *Toughness* and *Spirit Weapons*, is a tank. A Holy paladin with *Holy Shock*, without *Healing Light* and
*Illumination*, has the swords. A Discipline priest with *Power in Light* and *Searing Light*, without *Renewed Hope*, has
the wand.

A character with **two sets of talents** has two marks, or one when both sets give the same. The **Role** filter finds it
under both. The tooltip of a row and the member card say the role in words.

You do not write anything: each member's Accord reads its own talents and shares only the mark. After a change of talents
the guild sees the new one within about fifteen minutes. A member without Accord, or with an older version, has the small
square. The public note is no longer read for the role.

### By account

One row for each player. It shows the character who is online now, or the main when all are offline. The chevron opens
the other characters, and a search that finds an alt opens its account by itself.

![The Roster grouped by account: Brynn's main with two alts shown under it](../specs/mockups/previews/roster-grouped.webp)

*Design preview, not a screenshot, with invented characters.*

## The Addon dot

Whether a member's Accord is up to date, and running now.

| Mark | What it means |
|---|---|
| Green | up to date, running now |
| Red power symbol | up to date, not running now |
| Yellow | not up to date, running now |
| Red dot | not up to date, not running now |
| White (dark on the light theme) | no data from Accord for this character |

- **Running now** means that your Accord heard from theirs in the last 25 minutes. Being online in the game is not
  enough: inside an instance an addon is silent.
- **Up to date** is measured against the newest release your Accord knows. Hover the dot for the version.
- For somebody who runs Accord now, a **gamepad** or a **mouse** may take the place of the dot: how they play. You send
  yours too.
- In the colour-blind modes a check, a triangle or a cross follows the dot.

## The member card

Click a row, a name in any table, or **Accord card** in the game's right-click menu of a guildmate. The card opens
beside the window.

![The member card beside the table: details, professions with their source, the characters of the same account, contacts, likes and the social index](../specs/mockups/previews/member-card.webp)

![The member card with numbered notes](../specs/mockups/img/02-member-card.webp)

*Design previews, not screenshots, with invented characters.*

| Box | What it holds |
|---|---|
| Top | the name, *online*, *main* or *alt*, the version of the addon, and the buttons |
| Details | zone, last online, rank, public note (the officer note only if the game lets you read it) |
| Professions | each with its rank and source. **Request craft** opens a [new order](Professions-and-Recipes#craft-orders) for that member |
| Characters | the other characters of the same player, also outside the guild. On yours: **Make this my main** |
| Equipment | the average item level. **Ask for equipment** asks the member, who decides ([Personal](Personal#item-level-and-equipment)) |
| Contacts | [BattleTag and Discord name](#contacts) |
| Likes | the like total and, for who may see it, the [social index](Likes-and-Social-Index) |
| Market | the player's open orders, wishes and board posts |
| For officers | [timeline](#timeline-on-the-card), [notes](#officer-notes-officers-only), [trial](#trials-officers-only), absence, warnings |

| Button | What it does |
|---|---|
| **Whisper** | starts a whisper in the chat box; you write and send it |
| **Invite** | invites to your group. When it cannot (offline, in combat, you are not the leader) a chat line says why |
| **Like**, then **Confirm** | gives your [like](Likes-and-Social-Index). It cannot be taken back |
| **Add friend** | sends the game's BattleTag friend request; hidden when you are friends already |

### Where a value comes from

Next to a value that does not come from the game there is a small grey label.

| Label | What it means |
|---|---|
| `3 d ago` | shared by another player's addon; the value last changed 3 days ago |
| `guildmate` | shared by another player's addon, without a date |
| `your data` | read from your own character |
| `public note` | declared in the public note: Accord cannot check it |

A value that has not changed for a long time is **dimmed**: 7 days for a bank tab, 30 for the addon version, 60 for
professions and recipes, 180 for contacts. The age says how long the value has not changed, not when somebody last
checked it.

## Characters of the same account

For every member who uses Accord the card lists all the characters of the same Battle.net account on the realm, also
those outside the guild. The main is the one the player chose, else the highest level.

- **The grouping cannot be faked**: two characters count as one player only if **both** list each other. Your new alt
  joins your main for the others once your main has logged in again.
- **Without the addon**, a public note `main: <name>` or `alt: <name>` is a hint, labelled *declared in the note*. It
  never moves a member who has Accord.
- *linked by BattleTag only* marks a character joined by the BattleTag alone, which Accord cannot check.
- **An alt in another guild** shows *Other guild: … · seen 3 d ago*, as of that alt's last login. The other guild sees
  nothing of your guild's data.

In the game, the tooltip of a guildmate also names their main, up to three alts in the guild and their professions. In
guild chat the message of an alt ends with *(main: Name)*. Accord only adds that text; the player's words are never
changed.

## Contacts

The BattleTag and the Discord name of members who use Accord. **Click one** to select it in a small window, then press
**Ctrl+C**. Your own Discord name goes in [[Settings|Settings#contacts-shared-with-your-guild]].

## What reaches the guild by itself

You never have to open Accord for your data to be shared. A few seconds after you log in, your **characters** and the
**levels of your professions** reach the guild; a skill-up follows within 5 minutes. Only your **recipes** need the
game's profession window, once for each profession.

**When a player leaves the guild**, their characters, contacts and recipes are removed from your computer 30 days later.
If they come back before, nothing is lost.

## Declared absences

A **return date** tells the officers that a player is away on purpose: until that day, included, the player does not
count as inactive. There is no reason and no text.

- **You** declare yours in [[Settings|Settings#absence]] or with `/accord away 2026-12-31`, at most 180 days ahead.
  `/accord away off` clears it.
- **Officers** can set or clear the absence of any player, from the member card or the Inactive page. The last one saved
  counts, for all the characters of the player.
- Only officers receive it. If none is online with Accord, it goes out at your next login.

## The Officers pages

Officers and the Guild Master have one more place on the rail, **Officers**. Its pages about members are described here;
[[Attendance and Warnings|Events#attendance-and-warnings-officers]], [[Security|Guild-Security]],
[[Applications|Guild-Applications]] and the [[public profile|Guild-Discovery#if-you-are-an-officer]] have their own.

What officers write here (timeline, notes, trials) is **kept for ever** and travels only between officers. It is never
in the personal backup. An officer who stops being one, with all their characters, loses it from their computer.

> Accord never promotes, demotes, removes or messages anyone. It shows, and prepares lists; you act in the game.

### Inactive accounts

The **players**, not the characters, who have not been seen for a while: somebody who only plays an alt is not inactive.

- **Tiers**: 14, 30, 60 and 90 days. **Tiers…** changes them, for all officers.
- **Last seen** is the most recent date among all the player's characters. Hover a row for its source.
- **Show away** adds the players with a declared absence, **Show unknown** those without any date.
- **Click** a row for the card; **right-click** it to set or clear an absence.

### Cleanup review and queue

**Review…** on the Inactive page helps to decide what to do with players who stayed away.

1. **Which accounts.** Choose the lowest tier. Players with a declared absence or with an officer character are never
   proposed.
2. **One choice for each**: **Keep** (the default), **Remove**, **Demote**, **Promote** or **Edit note**, for the whole
   account or character by character. What your rank may not do is left out.
3. **Summary.** **Add N actions to the queue** fills the queue and does nothing else. The accounts you keep are not
   proposed again for 30 days.

The **Queue** page lists what is left to do. Click an entry for the name to copy and the game's command to type
(`/gremove`, `/gpromote`, `/gdemote`), or the text to paste in the note.

- The entry is **done** by itself when the roster shows the change, also when another officer made it.
- An open entry **expires** after 14 days. **Cancel entry** closes one by hand.
- The queue is yours: it stays on your computer.

### Trials (officers only)

Follow a new member **on trial**. The member sees nothing of it in Accord.

- **Start a trial** from the Trials page or from the member card: the member, the length (14 days by default, 1 to 60)
  and the first day.
- **Close it** with **Passed**, **Not passed** or **Cancel trial**, or **Extend** it. A closed trial is never reopened.
  *Passed* can add a promotion to your queue.
- **Notes**: every officer writes one note for each trial and reads the others'.
- **On the end day** a notice comes once, and the [[Action Center|Action-Center]] shows the trial until an officer
  decides.
- **Suggested mentors**: the [[Mentors|Likes-and-Social-Index#mentors]] page shows officers up to three mentors for each
  new member, and why.

### Timeline

The changes that officers' addons saw in the roster: who joined, left, changed rank or level, or had the public note
changed. Filter by kind and by period.

- An addon sees a change only when it reads the roster, so a line can say *between <date> and <date>*. Hover it to see
  who observed it.
- *left the guild* does not say whether the member left or was removed: the game does not tell.
- The first time an officer runs Accord, the people already in the guild do not count as joined.
- Times on this page are UTC.

### Timeline on the card

The card of a member shows officers the ten latest changes of all the player's characters, and *Member since <date>*
when Accord saw the join. **Show all** opens the page on that player.

## Officer notes (officers only)

A longer note about a character, for the officers only. It is not the game's officer note, which Accord shows apart and
never changes.

- **Write a note…** opens a box of up to 500 characters and 20 lines. The later save wins when two officers edit the
  same note.
- The box shows who wrote it and when, and the notes of the player's other characters.
- The note of a player who left stays, in case they come back. **Delete the note** removes it for every officer.

## Export (officers only)

**Export** on the Roster, Inactive and Timeline pages copies what the page shows, with its filters: a box opens with the
text selected, press **Ctrl+C**.

- **CSV** for a spreadsheet: column names in English, dates in UTC.
- **Discord**: a code block with aligned columns, cut into parts of at most 1,900 characters.
- A very long export keeps the first rows and says how many were left out.

| Export | CSV columns |
|---|---|
| Roster | `name`, `realm`, `main`, `class`, `level`, `rank`, `last_seen_date`, `days_inactive`, `account_days_inactive`, `tier`, `away_until`, `public_note`, `has_addon` |
| Inactive | `main`, `realm`, `characters`, `highest_rank`, `days_inactive`, `tier`, `last_seen_date`, `last_seen_character`, `last_seen_source`, `grouped_by_note`, `away_until` |
| Timeline | `date_utc`, `since_utc`, `event`, `name`, `realm`, `from`, `to`, `observers` |

`realm` is empty for your own realm and where the game has no realms, `tier` goes from 0 (active) to 4, and `last_seen_source` is `game`, `shared` or
`you`.

**Never exported**: the game's officer notes, Accord's officer notes and any account code. The text leaves the game:
share it only with your officers.
