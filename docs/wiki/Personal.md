# Personal

All the characters of your WoW account in one place, on every realm, in the guild or not: what each one owns, knows and
still has to do. The **Personal** icon is the second of the rail.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

> **It stays on your computer.** Two things leave it: your [average item level](#item-level-and-equipment) and, only if
> you turn it on, your [profession cooldowns](#timers). A blacklist note leaves only if you share it.

## At a glance

| Page | What it answers |
|---|---|
| [My characters](#my-characters) | who has what: gold, bags, bank, mail, professions, rested |
| [Search](#search-and-item-tooltips) | which character holds this item? |
| [Timers](#timers) | what is ready, saved, or about to expire? |
| [Progress](#progress) | reputations, currencies, quests and raids, side by side |
| [To-do](#to-do) | your own tasks, and what your characters need |
| [Collections](#collections) | mounts, pets and toys |
| [Over time](#over-time) | how gold and time played change over the weeks |
| [Diary](#diary) | when each character reached something |
| [Played with](#played-with) | which guildmates you play with most |
| [Blacklist](#blacklist) | the players you want to be warned about |

## First steps

The game lets an addon see only the character you are playing. So, with Accord on:

1. **Log in once with each character.** Accord reads it in the background.
2. Open the **bank**, the **mailbox** and the **profession windows** of each once: the game gives those only while they
   are open.

Every value shows its **age**. One older than 7 days has the warning colour, and *Never read* says in its tooltip what
to do.

## My characters

One row for each character: item level, level, faction, realm (only where the game has realms), guild, gold, free slots in the bags and the bank, last
mail, professions, rested experience and when it was last seen. On top, the total gold and the gold waiting in the mail.

- `~` before the rested experience means an estimate, *(inn)* that the character was resting.
- **Hide** takes a character off the pages; **Show hidden** brings it back.
- **Delete** removes it and everything Accord kept of it. It is for a character you deleted in the game: it also leaves
  the list that the guild sees.

## Search and item tooltips

**Search** finds an item in the bags, banks and mail of all your characters, and in the guild bank as last seen.

**The game's item tooltips** say the same: *Aria 27 (Bags 20, Bank 7)*, with the total. They can also add up to three
lines about the guild: **Guild crafters**, **Guild wants it** (from the wishlists) and **Guild needs** (from the
material demand).

## Timers

On top, the time to the daily and weekly resets. Then one row for each:

- **profession cooldown**, with the time left or *Ready*. Open the profession window once, so that Accord learns it. You
  get one notice when it is ready;
- **saved instance**, with the bosses killed and the reset;
- **mail about to return or be deleted** within 7 days.

**Show my cooldowns when guildmates order** is **off until you turn it on**. On, guildmates who write a
[[craft order|Professions-and-Recipes#craft-orders]] for you see *Cooldown: ready in 14 h*. They receive which recipes
are on cooldown and when they are ready, nothing else. Off, it is taken back at once.

## Progress

Your characters side by side, ten to a page.

| Page | What it shows |
|---|---|
| **Reputations** | each character's standing with each faction |
| **Currencies** | how many each has, and the total |
| **Quests** | every quest in each log, with its state |
| **Raids** | one row for each raid: **Saved 6/10**, **Free** or **Not read** |

*Free* shows only when that character was read **after the last weekly reset**. Accord never opens a header you closed
in the game's windows: what is under it keeps its last value.

## To-do

**Tasks** is your own list, one for the whole account: **Add** a task, for the account or for one character, with a date
if you want. A task gives one notice on the day of its date. A ticked one stays 30 days.

**Reminders** come from what Accord last read of each character:

| Reminder | When |
|---|---|
| Full bags | 4 free slots or fewer |
| Not logged in | for 30 days |
| Mail | with items or gold, returns or is deleted within 3 days |
| Raid lockout | a saved raid with a boss still alive resets within 24 hours |

Each is said once, and has its own switch in [[Settings|Settings#notifications]].

## Collections

The **mounts**, **pets** and **toys** of your account, from the game's own journals. It only reads: it never summons,
marks or filters anything. If the **toy box has a filter on**, the page says so, because some toys may be missing.

It is not certain that WoW Forever fills these journals. If your client has none of the three, the page is not in the
menu.

## Over time

**Gold** draws a line for the total of your account and one for each character, by week or by month. *In mail* is part
of the total. **Time played** shows the hours for each week, and the account total.

- The history begins when Accord first reads a character, and is kept for **a year**. Nothing is estimated for the days
  without a login.
- Accord asks the game for the time played once at each login, and prints nothing in the chat.

## Diary

A line when a character **reaches a level**, kills a **raid boss for the first time**, gets an **epic item** it never
had, takes a **profession to 300** or reaches **Exalted**. It starts at each character's first login with Accord and
does not make up the past. At most 300 entries for each character.

## Played with

The guildmates your characters were in a group with, from the same data as the
[[social index|Likes-and-Social-Index#social-index]]. Strangers are never recorded.

- **Partners**: hours and days together, the last time, and with which of your characters.
- **Graph**: you at the centre, up to 40 guildmates around you; the more time together, the nearer the dot.
- **Statistics**: your time with guildmates, likes given and received (numbers only), your usual hours, your social
  index.

Accord reads these data in the background and never during a fight: if you open the page then, it fills when the fight
ends.

The time is counted as for the social index: [[what a second player's addon confirms|Likes-and-Social-Index#what-counts]],
or what one addon saw when the other player does not use Accord. How much of your time was seen by one player is on your
member card and your social index.
The guild keeps these data for 90 days; Accord adds them to a sum of your own, so your list keeps the older hours. A
day goes into that sum when it is 30 days old, with what counted by then; what was already in the sum stays as it was.

## Blacklist

Your list of players you want to be warned about, each with **your reason**. One list for the whole account, up to 500
players.

**Add a player** on the page (**Use target** fills in the name), with a right-click on a player, from a member card, or
with `/accord blacklist Name`. The reason is required, up to 120 bytes; **Ready reasons** has short facts to choose
from.

- **Only for me** keeps it private; **Share with the guild** puts it on the [[Guild blacklist|Guild-Blacklist]], with
  your name.
- **You get a notice** when a listed player joins your group, whispers you, asks to join your group or is in your guild:
  at most one every 30 minutes for each.
- Accord **never acts** for you: it does not ignore, hide whispers or decline requests.
- *maybe: same first name* means that the game gave only the first name.

The list goes into your [[personal backup|Settings#backup-and-restore]], which then holds data about other people. Keep
it private.

## Item level and equipment

Your **average item level** goes to the guild with the list of your characters. There is no switch. It shows on the
member card and in group requests.

**Ask for equipment**, on the card of a guildmate who is online with Accord, asks to see what they wear. They get a
notice with **Share** every time; closing it, or no answer within 2 minutes, declines. What they share is kept only
while the card is open.

## Before the pull

At a **ready check in a guild raid**, Accord gives you, **for yourself alone**, one line with what people forget:
durability below 25%, a broken item, a flask or food about to end. When all is well it says nothing.

- A guild raid is a raid group with at least 10 guild members, or half of the group.
- Accord does not know every flask and food, so it never says that you have none.
- *flask and food: not readable now* means that the game hides your buffs there, not that they are missing.
- It also comes out inside a raid, unlike the other notices. The switch is in *Settings → Notifications*.

## The icon's tooltip

Point at the minimap button: up to four lines say what your characters have waiting. The gold of all of them and how it
changed in a week, cooldowns that are ready, mail about to expire, reminders due.

## Privacy

Personal keeps its data in a table of its own, `AzerothAccordPersonalDB`, in your account's saved variables. It is in no
export. The backup carries only the to-do list and the blacklist. Accord never sends mail and never reads other addons.
