# Personal

> **New in `v0.19.0`**. Nothing on it has been checked in the real game.

**Personal** shows all the characters of your WoW account in one place: on every realm, Alliance and Horde, in the guild or not. It tells you what each one owns, knows and still has to do, without logging in on each of them again. Open it with the **Personal** icon of the rail (a person, under Home). It has ten pages: **My characters**, **Search**, **Timers**, **Progress**, **Over time**, **Diary**, **Played with**, **To-do**, **Collections** and **Blacklist** (five new in `v0.19.1`, **Collections** new in `v1.0.0`).

Everything on these pages **stays on your computer** and is never sent, with two exceptions: your **average item level** (see [below](#item-level-and-equipment)) and, only if you turn it on, your **profession cooldowns** (see [Timers](#timers)).

## How Accord learns about your characters

The game only lets an addon see the character you are playing. So:

- **log in once with each character** while Accord is on: Accord reads it in the background, at login, while you play and at logout. You never need to open Accord's window for that. If the game answers nothing while you log out, Accord keeps the last good values;
- open the **bank**, the **mailbox** and the **profession windows** of each character once: the game gives those only while its own window is open.

Every value shows its **age**. A part read more than **7 days** ago has the warning colour; a part never read says *Never read* and the tooltip says what to do (*Open the bank with this character*). The characters Accord already knew from earlier versions appear at once; until they log in again their faction and race show as *?*.

The Accord panel opens only from a character in a guild. Characters outside the guild are listed too: you see them from a character of the guild.

## My characters

One row per character:

| Column | What it says |
|---|---|
| **Character** | the name in the class colour; *(you)* for the one you play, *(hidden)* for a hidden one |
| **iLvl** | the average item level of what the character wears, as that character last read it (with its age); *Never read* until it has logged in with this version. It stays on your computer and works without a guild |
| **Level**, **Faction**, **Realm**, **Guild** | as the game gave them at the last login; *No guild* when it has none |
| **Gold** | the gold of the last read |
| **Bags** | free slots / all slots of the bags |
| **Bank** | free slots / all slots of the character's own bank, as of the last time you opened the bank with it; *Never read* until then (never "0 free") |
| **Mail** | how long ago you last opened the mailbox with this character; *Never read* until then |
| **Professions** | each profession with its level, and in brackets the number of recipes read from its window |
| **Rested** | the rested experience in % of a level; *~* when Accord estimates it from the time since the last login, *(inn)* when it was resting |
| **Last seen** | when it last played; *Logged in* for yourself |

Above the table: the **total gold** of the account and, next to it, the **gold in mail** (*+3g in mail*): what was waiting in each character's mailbox the last time you opened it, cash on delivery messages left out. Hover a row to see that character's. Every column sorts. Hover a row for the age of each part.

**Hide and delete.** Click a row to select it: **Hide** takes it off the pages and the tooltips (the chip **Show hidden** brings it back), **Delete** removes it and everything Accord kept of it (click **Confirm**). Delete is for a character you deleted in the game: it also leaves the list of your account that the guild sees. The character you are playing can never be deleted.

## Search and item tooltips

**Search** finds an item by a part of its name, its number or its link in the **bags, banks and mail of all your characters** and in the **guild bank** as last seen. One row per item with the total, where each character holds it (*Bags*, *Bank*, *Mail*) and what the guild bank shows. Type in the search box at the top.

**Every item tooltip** of the game also lists the characters that hold it, with their places (*Aria 27 (Bags 20, Bank 7)*) and the age of an old read, the account bank, the total and the guild bank. For a material your [[shopping list|Professions-and-Recipes]] still misses it adds *Shopping list: N more needed*. Hidden characters are left out.

**Guild lines in the tooltip.** Under those, a tooltip can add up to three short lines about your **guild**, from what every member already sees: **Guild crafters** (members who know a recipe that makes the item, at most three names then *+N*, online first), **Guild wants it** (members who have the item on their [[wishlist|Professions-and-Recipes]]) and **Guild needs** (the amount the Demand page sums). Your own characters and wishes are never listed, and an item nobody makes, wants or needs gets no line. There is no switch for them. In combat and inside an instance Accord adds only what it had already worked out, so a tooltip never slows the fight. A recipe is linked to the item it makes only once the game has given its materials, so a rare item may show no crafter until someone opens that profession.

## Timers

At the top, the time to the **daily** and **weekly** resets. Then one row for each:

- **profession cooldown** (a transmutation, Mooncloth…), with the time left or *Ready*: Accord learns a cooldown when the profession window is opened once, then follows it from the spell. *(new)* At the right of the reset times, with a guild, a switch **Show my cooldowns when guildmates order**: **off until you turn it on**. Turned on, the addons of your guildmates receive which recipes of your characters in this guild are on cooldown and when they will be ready (the time to five minutes; nothing else, no zone, no lockout) and show it where somebody writes an order for you or chooses a crafter: *Cooldown: ready in 14 h*. Turned off, it is taken back at once. *What I share* says whether it is sent;
- **saved instance** (lockout), with the bosses killed and the reset; the tooltip lists the bosses;
- **mail about to return or be deleted** within 7 days, with its items and gold (also a message that carries only gold).

When a cooldown is ready you get **one notice** (module **Personal** in *Settings → Notifications*), never twice for the same cooldown. On a character without a guild it is a chat line that only you see.

## Progress

Four modes in the menu at the left, your characters side by side (10 columns a page, the one you play first). With more than 10 characters, **Previous** and **Next** under the table turn the page (*11-20 of 34*); Accord remembers the page for your account. The currency **Total** and a search by character name cover the characters of the page on screen.

- **Reputations**: one row per faction, each character's standing in a colour; the tooltip gives the reputation within the standing and the age.
- **Currencies**: one row per currency, each character's quantity and the total (a currency shared by the whole account is counted once).
- **Quests**: every quest in each character's log, with level, zone and state (*Daily*, *Ready to turn in*, *Failed*).
- **Raids**: the weekly raid grid. One row per raid that any of your characters has been saved in (Accord remembers it after the lockout ends), one column per character: **Saved 6/10** (a lockout that still runs; the tooltip says when it resets), **Free** or **Not read**. *Free* appears only when that character was read **after the last weekly reset**; otherwise the cell says *Not read* and the tooltip says when it was last read, because Accord can only see a character while you play it. A raid appears once one of your characters has been seen saved in it.

Accord never opens a header you closed in the game's windows: what is under it keeps its last value.

## Over time

> New in `v0.19.1`. Not checked in the real game yet.

**Over time** shows how your account changes over the weeks. It has two modes in the menu at the left, **Gold** and **Time played**.

### Gold

- The chart has a thick line for the **Total** of your account and one line for each character, named in the legend. With more than ten characters, the ten richest have their own line and the rest share **Others**; the total always counts them all.
- **In mail** is a line of its own for the gold waiting in your mailboxes; it is **part of the Total**, so gold on its way between your characters does not look lost. It shows once the receiving character has opened its mailbox. The table below counts only what the characters carry.
- **By week** (Monday to Sunday) or **By month**: each point is the value at the end of that week or month, and the last one is today's. A line starts at the first day Accord read that character.
- Hover the chart for a week or a month: the total and every character, with the change from the one before.
- Under the chart, a table: **Character**, **Gold today**, and the change in **7 days** and **30 days** (*-* when Accord knew nothing that far back). Every column sorts.
- **Show hidden** counts the characters you hid on *My characters* too.

Accord keeps **one value per character and day** (the last of the day) for **a year**. A day when a character does not log in **keeps its last value**: nothing is estimated. The history begins with this version; each character starts from the last time Accord read its gold. Deleting a character on *My characters* deletes its history. It stays on your computer and is never sent.

### Time played

- Above the chart, the **Account total**: the time played of all your characters together.
- The chart shows **hours per week** (Monday to Sunday): a line for the **Total**, one for each character (ten at most; the rest share **Others**). A week without a login counts as 0. Hover a week for the hours of each character.
- The table: **Character**, **Total played**, **This week** and the **4-week average** (this week and the three before, counting only the weeks since Accord first read the character). **Show hidden** counts the hidden characters too.

Accord asks the game for the time played **once at each login**, about 20 seconds after it and never in combat, and **nothing is printed in the chat**. Your own `/played` prints as usual (except in the few seconds Accord is waiting for its answer). A `~` before a total means it is an **estimate** made when you logged the character out; the next login corrects it. The history begins with the first read: the hours played before it count in the total, not in any week. One total per character and day, kept **a year**, on your computer only; deleting a character deletes it.

## Diary

> New in `v0.19.1`. Not checked in the real game yet.

**Diary** is a time line of each of your characters. It writes an entry when a character:

- **reaches a level**;
- kills a **raid boss for the first time** (the raid's name in brackets; a boss Accord missed in the moment is caught from the character's raid lockouts);
- gets an **epic item** (or better) it never had before: moving it between bags and bank, or taking it off, is not a new entry;
- has a **profession at its maximum** (300);
- reaches **Exalted** with a faction.

The diary asks the game for **nothing new**: it is written from what Accord already reads while you play (the level, the bags, the bank, what you wear, the profession levels, the reputations and the lockouts). It **does not make up the past**: it starts at each character's first login with this version, and what the character already had then is not an entry. The line above the table says when the diary starts.

- The menu at the left, under **Diary**: **All characters**, then each of your characters. A hidden character is not shown.
- The chips above the table filter by kind: **All**, **Levels**, **Raid bosses**, **Epic items**, **Professions**, **Exalted**. The search box filters by text.
- Each row has the icon of its kind, the entry, the **Character** and **When** (*3 d ago*); hover it for the date and time. Every column sorts.

At most **300 entries per character**: the oldest go. Deleting a character on *My characters* deletes its diary. It stays on your computer and is never sent.

## Played with

> New in `v0.19.1`. Not checked in the real game yet.

**Played with** shows the guildmates your characters played with. It reads the time together that the guild already records when guildmates are in a party or raid (the same data as the [[social index|Likes-and-Social-Index]]): nothing new is collected and nothing is sent. Only guildmates count: Accord never records strangers met in groups. All your characters add up, and a guildmate's alts are one row (when their characters list each other).

Three modes in the menu at the left:

- **Partners**: one row per guildmate, named by their main: **Hours** together, **Days** with at least a minute together, **Last time**, and **With**, which of your characters played with them. Every column sorts, and the search box filters by their name or by one of your characters. Hover a row for the hours of each of their characters and each of yours; click it to open their member card.
- **Graph**: you at the centre and up to 40 guildmates around you (the ones with most hours; the others stay in the list). The more time together, the thicker the line and the nearer the dot. It works like the [[group map|Likes-and-Social-Index]]: wheel to zoom, drag to move, **Fit** to see all, the pointer on a dot for its hours, a click for the member card.
- **Statistics**: your time with guildmates in the last 30 and 90 days (counted per guildmate: an hour with four guildmates is four hours), how many guildmates you played with, the likes you gave and received (only the numbers: who gave a like is never shown), the kudos you received, the hours of the week you usually play, and your social index.

The guild keeps the time together for 90 days. Before it goes, Accord adds each day once to a short sum on your computer, so the list keeps your older hours. If you played in more than one guild, a **Guild** menu above the page shows the sums of the others.

## To-do

*(M19.14, new in `v0.19.1`.)* Two modes in the menu at the left.

### Tasks

Your own list. **Add** a task (up to 120 bytes), choose **Account** or one of your characters, and give it a date if you want (`YYYY-MM-DD`, today or later). **Tick the box** when it is done: the list is one for the whole account, so it shows ticked on every character. A ticked task stays **30 days**; the chip **Show done** lists it. Click a row to **Edit** or **Remove** it (a second click confirms). The list holds at most 200 tasks.

On the day of its date a task gives **one notice**. If you do not log in that day there is no notice later: the date says *(past)*. A task of a hidden character stays in the list and gives no notice; deleting a character deletes its tasks.

### Reminders

What your characters need, from what Accord last read of each:

| Reminder | When |
|---|---|
| **Full bags** | 4 free slots or fewer |
| **Not logged in** | not for 30 days |
| **Mail** | mail with items or gold returns or is deleted within 3 days |
| **Raid lockout** | a saved raid with a boss still alive resets within 24 hours |

Each is also a notice of its own kind, said **once**: full bags again only after more than 4 slots were free (at most once a day), the others once for the same absence, mail or reset. Switch the notices off one by one in *Settings, Notices*; the page lists the reminders all the same. Hidden characters give none.

Without a guild the notices are chat lines that only you see. Nothing here is ever sent. Your tasks go into your [[personal backup|Settings]], so a new computer gets them back.

## Collections

> New in `v1.0.0`. Not checked in the real game yet.

**Collections** shows the **mounts**, **pets** and **toys** your account has collected, read from the game's own journals. It only reads: it never sets a filter, summons, marks a favourite or changes anything in the game.

- Three chips, **Mounts**, **Pets** and **Toys**, each with its count. Under them one line: *312 of 480 mounts collected*; for the pets there is no total (*148 pets collected*, each species counted once), because the journal's total depends on its filters.
- A table of what you have collected of the chosen kind: the game's own icon and the name, sorted by name. The **search box** filters by name.
- The line at the foot says **when it was read and by which character**. For the toys it also says when the **toy box has a filter on**, because then some toys may be missing from the list: Accord never changes your filters.

It is read once after each login (the journals fill slowly), a few seconds after you learn a new mount, pet or toy, and when you open the page if the last reading is older than a minute; never in combat. What was read last stays on the page until a character reads again.

**It may not be there.** It is not certain that WoW Forever fills these journals. If your client has none of the three and Accord never read any, the page is **not in the menu**. A kind the client cannot read says so (*This client has no mount journal.*) instead of showing an empty list. For the mounts and the pets, if the journal is missing the old companion calls of the game are tried instead, and then there is no total.

The lists stay on your computer, in the file of the section, and are **never sent**: not to the guild, not in the backup, not in an export.

## Blacklist

> New in `v0.19.1`. Not checked in the real game yet.

**Blacklist** is your list of players you want to be warned about, each with **your reason**. It is one list for your whole WoW account: every character sees the same list. **An entry is private unless you share it**: the form has two buttons, **Only for me** and **Share with the guild** (from `v1.0.0`, see [[Guild blacklist|Guild-Blacklist]]); what you wrote before is private and stays so until you click. A private entry is never sent, it is not in an export, and nobody else ever sees a mark of it. It does go into your [[personal backup|Settings]], with your reasons, so a new computer gets it back: that text then holds data about other people, and Accord warns you. Keep it private.

**Add a player** in three ways:

- on the page: **Add**, then the name (or **Use target** for the player you have targeted) and the reason, then **Save**;
- **right-click** a player (in the world, in the party or raid frames, or a name in the chat) and choose **Add to blacklist**: the page opens with the name filled in;
- the **member card** of a guildmate: **Add to blacklist** in the row of buttons.

`/accord blacklist Name` also opens the form with that name. The **reason is required** (up to 120 bytes): without one Accord refuses to save. No time to write? The menu **Ready reasons** has short facts to choose from, scroll it for more (*Left the group before the end*, *Did not pay what was agreed*...): pick one, change it or add to it if you want, then save. The list holds up to 500 players.

The table shows the **Player**, the **Reason** (whole in the tooltip), the date it was **Added**, the **Last notice** and an icon in **Shared** (*shared until a date* or *only you see this*). Every column sorts; the search box filters by name or reason. Click a row for **Edit** (a new reason, never empty) and **Remove** (click **Confirm**).

**Notices.** Accord tells you when a player on your list:

- joins your group;
- whispers you;
- asks to join one of your groups in the [[group finder|Groups]];
- is in your guild's roster (once a day).

At most one notice per player and kind every 30 minutes. They are notices of the **Personal** module, kind *Blacklist*: you can switch them off in *Settings → Notices*. They stay in the notice list only until you log out. Without a guild they are a line in the chat. A request of the group finder and the member card of a listed player show the page's mark, with your reason in the tooltip; the roster never shows anything.

Accord **never acts** for you: it does not put anyone on the game's ignore list, it does not hide whispers and it does not decline invitations or requests.

**Who is who.** Accord knows a player by their character (GUID) once it has seen them; before that by name. When the game gives only the first name (Forever's names have a surname) and it matches, the notice says *maybe: same first name*.

## Item level and equipment

Your **average item level** (of what you wear) is the one thing of this section the guild sees. It goes with the record of your characters that Accord already shares, read 10 seconds after login and after you change equipment, at most once every 10 minutes. There is no switch for it.

- The **member card** has an **Equipment** section with the item level; the [[roster|Guild-Roster]] has an **iLvl** column (after Level); an [[event|Events]]'s line-up shows each person's item level and the raid's average; the [[group finder|Groups]]'s requests show the applicant's.
- **Ask for equipment** on the card of a guildmate online with Accord asks to see what they wear. They get a notice with **Share**, every time: closing it, or no answer within 2 minutes, declines. Only after *Share* do their items (slot, item, enchanted or not) come, kept only while the card is open. One request per guildmate every 10 minutes.

## Before the pull

*(From `v1.0.0`. Not tried in the game yet.)* When someone starts a **ready check** in a **guild raid**, Accord gives you, **for yourself alone**, a line with the things people forget, and only if there is something to look at. In a guild raid means a raid group with at least 10 guild members in it, or at least half of the group; in any other group, or alone, it says nothing.

- **Your lowest durability**, when a worn item is below **25 %** (*Before the pull: lowest durability 24%*) or one is broken.
- **A flask or food that is about to end** (less than 10 minutes left), for the ones Accord knows. Accord has **no way to know every flask and food of the game in every language**, so it never says that you have none: only what it recognises, and only when it is about to end.
- When it cannot read your buffs (the game hides them in some fights and places) it adds *flask and food: not readable now*. That is not the same as *missing*.
- When all is well it says **nothing**.

Nothing is sent: not to the raid, not to the guild, and nothing about anyone else is read or shown. The line is a *notice* like the others ([[Action Center|Action-Center]]), a chat line by default; a box on screen and a sound are in **Settings**, card **Notifications**, module *Before the pull*. Unlike the other notices it **also comes out inside a dungeon or raid**, because that is where the ready check is; it still waits during a fight and in your quiet hours, and it is dropped if the ready check ended meanwhile. It is not kept after you log out.

## The icon's tooltip

Point at the **minimap icon**, the broker display or the AddOn Compartment entry and the tooltip also tells, in up to four lines, what your characters have waiting (the ones you did not hide): **the gold of all of them and how it changed in a week**, **the cooldowns that are ready**, **the mail about to expire** and **the reminders due** (full bags, a lockout about to reset, a character you have not played for a month, tasks whose date is today or past). A line with nothing to say is not there. Accord builds it from what it already knows, keeps it for a minute (or until something changes) and sends nothing. The login [summary](Action-Center.md) has a matching line, *things wait in Personal*, but only beside another line.

## Privacy

The section keeps its data in a file of its own, `AzerothAccordPersonalDB`, next to `AzerothAccordDB` in your account's saved variables. It is not in any export. Your [[personal backup|Settings]] carries only the **to-do list** and the **blacklist** of it; everything else of the section stays on this computer.

Accord never moves gold or items, never sends mail and never reads other addons.
