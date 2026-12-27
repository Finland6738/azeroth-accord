# Settings

The look, the notices, what you share, the saved data and the backup. Open them with `/accord settings`, with the
**Settings** icon at the bottom of the rail, or in the game's own settings under *Options → AddOns → Azeroth Accord*.
Every change is saved as you make it, and shows in both places.

> **Not verified in the game yet.** See [[What is tested, and what is not|FAQ#what-is-tested-and-what-is-not]].

| Page | What it holds |
|---|---|
| **General** | everything on this page down to [Saved data](#saved-data), and the [backup](#backup-and-restore) |
| **What I share** | [what this character sends to the guild](#what-i-share) |
| **Key** | [the key that signs what you write](Your-Key) |
| **Officers' keys** | the Guild Master only: [which keys belong to the officers](Your-Key#for-the-guild-master-officers-keys) |
| **Bring over** | officers only: [the data of `v0.30.0` or older](Bringing-Over) |
| **Community** | in a guild: [the community features](#community) |
| **Info** | [what is new](#what-is-new), the credits, the links and the licence |

![The Settings page: the Appearance card, then contacts and the main character](../specs/mockups/previews/settings.webp)

![The lower part of the page: notifications, Roster columns, the saved data sizes](../specs/mockups/previews/settings-saved-data.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## Appearance

How Accord looks, for every character of your account. A change shows at once, without a reload, except the language.

| Option | Choices | Default |
|---|---|---|
| Language | *Automatic (the game's language)*, or one of the 25 languages: see [Language](#language) | Automatic |
| Theme | **Nebula** (dark, violet and orange), **Aurora** (light, blue and teal), **Accord** (dark, green and gold) | Nebula |
| Colour vision | Normal, Red-green, Blue-yellow: see [Colour vision](#colour-vision) | Normal |
| Neon effects | the glows of the dark themes; off gives flat colours, a little lighter for the computer | on |
| Animations | fades, slides and the press of the buttons | on |
| Interface size | 80% to 130%: see [Interface size](#interface-size) | 100% |
| Names in the side bar | the name beside each icon of the rail, which gets wider; the button at the top of the rail does the same. The guild window keeps the icons alone | off |
| Pages of a section | *At the side*: a menu with the names. *At the top*: a row of icons, with the name under your mouse | At the side |
| Open Accord inside the guild window | on: the Accord tab opens inside the game's guild window, which is smaller. Off: it opens the Accord window in its place | off |
| Show custom guild logos | off: every guild shows its standard emblem, and Accord does not ask other guilds for their [logo](Guild-Discovery#a-custom-logo) | on |
| Minimap button | the Accord button by the minimap | on |
| Font | Accord's fonts, or the game font | Accord's fonts |

Class colours and item colours are the game's own and do not change with the theme.

### Language

- *Automatic* follows your game. Choose another language for Accord only, here or with the **globe button** in the title
  bar; the game keeps its own.
- The change takes effect after a reload: press **Reload now** (not in combat) or type `/reload`.
- Classes, zones, items, recipes and quests stay in the game's language: the game writes them.
- A language is on the list when its translation is complete and your client can draw its letters.

The list, the fonts and how to correct a translation: [[Languages|Languages]].

### Interface size

The size applies to everything Accord draws: the window, its dialogs, menus and tooltips, the notices and the floating
icons.

- No text is drawn smaller than 9 points.
- A dialog that would not fit on your screen is drawn a little smaller than you chose.
- The panel inside the guild window and the game's own item tooltips keep the game's size.

### Colour vision

Changes **only the colours that carry a meaning**, in every theme: the states, the level of a quest, the difficulty of a
recipe and the communities of the group map. *Normal* leaves the theme as it is.

| Mode | Success | Warning | Error | Neutral |
|---|---|---|---|---|
| Red-green (deuteranopia, protanopia) | blue | amber-yellow | vermilion | grey |
| Blue-yellow (tritanopia) | teal | pink | red | grey |

In these two modes a colour is never alone: small pips stand next to it, one to five for the level of a quest, none to
three for the difficulty of a recipe.

## Contacts shared with your guild

- Your **BattleTag** is read from the game.
- Type your **Discord name** (user name only, 2 to 32 characters, no spaces, no links) and press **Save**. It is used
  when the game does not already show it to your guildmates.

Both are always shared with your guild, so that guildmates can reach you. There is no switch.

## Main character

Your main leads your characters in the grouped [[Roster|Guild-Roster]] and on your member card. Until you pick one, your
highest-level character leads. If your account has two or more characters and you never picked a main, opening Accord
asks you to: **Choose your main**, then **Confirm**. You can change it here at any time.

## Absence

Tell your officers when you will be back: type the **return date** (`YYYY-MM-DD`, at most 180 days ahead) and press
**Save**. **Clear** removes it. Until that day they do not count you as inactive; only they see it, and no reason is
asked. In the chat: `/accord away 2026-12-31`, `/accord away off`. See
[[Declared absences|Guild-Roster#declared-absences]].

## Notifications

What the notices are, where they come out and when they wait is explained in the
[[Action Center|Action-Center#notices]]. This card holds the choices.

| Option | What it does | Default |
|---|---|---|
| A switch for each kind of notice | bank, orders, board, auctions, groups, events, rallies, polls, announcements, personal reminders… Each kind can come as a **chat line**, an **on-screen notice** or a **sound** | most on, no sound |
| How long they stay | 4, 6 or 10 seconds, or until closed | 6 seconds |
| Show an example notice, Reset position | tries the on-screen notice, or puts it back at the bottom left | |
| Quiet hours | nothing pops up and nothing sounds between two hours of your computer | off |
| Also in dungeons, raids and battlegrounds | notices wait until you leave | on |
| Summary at login | the chat line that says what changed since your last session | on |
| Notification icon on screen | the round icon described below | on |
| Only when something is pending | officers: the icon shows only while an application waits | on |
| Notify me of new versions | one notice when guildmates run a newer Accord | on |
| Tell me what is new after an update | opens the news window once after an update | on |

A notice you switched off is not lost: it is still on the **Notices** page of the Action Center.

**The notification icon** is small and round. Move it with **Shift** and drag; it hides in combat.

| You are | The icon shows |
|---|---|
| an officer | the guild emblem and the [applications](Guild-Applications) waiting, with a quick list on right click |
| without a guild | the Guild Finder and the answers to your applications ([Guild discovery](Guild-Discovery)) |
| anyone else in a guild | a bell, only while a notice is not seen yet. Click it to open the Notices page |

## Words in guild chat

Get a notice when somebody says a word you care about in guild chat: add a word (*enchanter*, *summon*, the name of your
raid night) with **Add**, or turn on **My character's name**. It is off until you do.

- Up to **10 words** of 2 to 24 characters. Whole words only, in any case: *healer* is found in *Healer?*, not in
  *healers*. A Chinese or Korean word is found inside a sentence.
- The same word does not notify you again for **2 minutes**, and your own messages never do.
- The notice names the word and who said it. The message is not saved, and nothing is sent to anyone.

## Roster columns

Click the chips of the columns the Roster table shows; the name is always there. Saved for each character.

## Restore defaults

The cards that hold options (**Appearance**, **Notifications**, **Roster columns** and your own switches in
**Community**) have a **Restore defaults** button: press it, then **Confirm**. It puts back that card only and never
touches your data. In *Notifications* it also restores the quiet hours, the time and the place of the notices.

## Community

The **Community** page says what each community feature sends, and holds the few things you choose:

| Switch | Default | See |
|---|---|---|
| Share and receive rare sightings | off | [Rare sightings](Rare-Sightings) |
| Share rares without asking | off | [Rare sightings](Rare-Sightings) |
| Share my bingo with the guild | off | [Bingo and bounties](Bingo-and-Bounties) |

The [[legacy|Guild-Legacy]], the bingo, the [[quizzes and the Secret Santa|Quiz-and-Secret-Santa]] and the
[[builds|Guild-Builds]] are on for everybody. **Officers** can switch a feature off for the whole guild on the same
page, in the card *For the whole guild*.

## What is new

The **Info** page has a **What is new** card with the news of the latest release. Click a title, or the megaphone at its
top right, to open the **news window** with the last three releases. The window also opens by itself, once, after an
update ([[What is new after an update|Action-Center#what-is-new-after-an-update]]).

![The Info page: the titles of the news of the release and the icon that opens the news window](../specs/mockups/previews/news-about.webp)

*Design preview, not a screenshot.*

## Saved data

How big Accord's saved data is on your computer: the account, this character and the current guild, by kind of data. The
sizes are estimates of the saved file. If you hid somebody's [[board posts|Professions-and-Recipes#buy-and-sell-board]],
this card offers to show them again.

### When the guild sync waits

The sync pauses by itself so that raids and fights are not disturbed. There is no switch.

| Where you are | What happens |
|---|---|
| In a dungeon, raid, battleground, arena or scenario; on a flight path; in a vehicle | Accord stops exchanging guild data. Your changes are saved and go out when you leave, in a few seconds to a minute; what the others changed reaches you then |
| In combat | nothing is sent; the sync goes on a few seconds after the fight |
| On a boat or a zeppelin | the sync does not pause: the game does not tell an addon that you are on one |

Things you do with a click keep working: sign-ups, groups and rallies, likes, votes, a guildmate's recipes. While the
sync pauses, the title bar says *sync paused for now* and this card says *Paused now*.

## What I share

This page shows everything **this character** publishes to your guild, as it was last sent. Every card says who receives
it, when it goes out, what it contains now and how old it is. The page only shows: there is nothing to switch here.

### Always shared, no switch

| Card | What goes out | To |
|---|---|---|
| Contacts | your BattleTag and Discord name | the guild |
| Recipes | each profession, its rank and its recipes | the guild |
| Time played together | who grouped with whom and for how long, day by day. The pairs name your guildmates, not only you | the guild |
| Loaded addons | the names of your addons. Accord shows who uses one to officers only, but the list itself reaches the whole guild | the guild |
| Quest log | your active quests with level and zone. Never your objectives or your place | the guild |
| When you usually play | the hours of the week, over some weeks | the guild |
| Activity numbers | totals of dungeon runs, battlegrounds, quests and groups for the [public profile](Guild-Discovery): numbers only | the guild |
| Guild bank snapshots | the tabs you read, the money and the logs | the guild; tabs only officers see go to officers |
| Sync summary | the version of the addon, a fingerprint of the records you hold, whether you play with a controller | the guild |

### Shared when you use the feature

| Card | What goes out | To |
|---|---|---|
| Bank requests; craft orders; wishlist; board posts; auctions and bids | what you write there | the guild |
| Events, sign-ups and line-ups; rallies; season declarations | your sign-ups and answers, and the events you make | the guild |
| Absence | the return date | officers only |
| Likes, poll votes | the like or the vote | one officer, in a whisper, who publishes only totals |
| Notes with likes | your note | the person you like, through one officer |
| Quiz answers | your answer | the officer who runs the quiz |
| Secret Santa | that you joined, and your wish. A key goes to the organizer alone | the guild |
| Guild legacy | guild firsts you were part of, with your name | the guild |

The [[Guild blacklist|Guild-Blacklist]] has its own list, **What I share**, with the notes you chose to share.

### Only if you choose

| Card | Where you choose |
|---|---|
| Rare sightings, bingo results | *Settings → Community* |
| Mentor offer | the [Mentors](Likes-and-Social-Index#mentors) page |
| Profession cooldowns | the [Timers](Personal#timers) page |

### Officers

What an officer writes for the guild (announcements, polls, goals, builds, bounties, the public profile) goes to the
whole guild. Officer notes, trials, the timeline, inactivity tiers and attendance go to officers only; the reason of a
warning goes to officers and to the player warned.

### Never sent

Your alts' bags, bank and mail; your shopping list; auction prices; your levelling route; the notes you received with
likes; the warnings you received; the welcome checklist; everything else in [[Personal|Personal]].

## Backup and restore

The **Backup** card (or `/accord backup`) moves **your own** data to another computer. Most of what Accord shows comes
back from your guildmates; the backup carries what only your computer knows.

| In the backup | Never in it |
|---|---|
| your characters and your main | other players' alts, contacts, recipes and likes |
| your settings and your Discord name | the time played together |
| your own records in each guild: alts, contacts, recipes | the bank: snapshots, logs, requests |
| your account token, so your likes keep the same pseudonym | the guild's settings |
| the kudos you received | the position of the window |
| your to-do list and your private blacklist | |

> **Keep the text private: it holds your account token.** Somebody who publishes your token blocks your likes until they
> stop. Do not paste it in a chat, a forum or a bug report. If your blacklist has somebody on it, the text also holds
> data about other people.

**Export** opens a box with the text already selected: press **Ctrl+C** and paste it into a file you keep.

**Import**, on the other computer:

1. Log in with any character of the account, open the card and press **Import**.
2. Paste the text with **Ctrl+V** and press **Check**. Nothing changes yet: you see what would.
3. Press **Import** to apply it, or **Cancel**.

- A record is never replaced by an older one.
- The to-do list and the blacklist are **merged**: what is on this computer stays, and what it lacks is added. Something
  you removed after the export comes back. Lists hold at most 200 tasks and 500 players.
- There is no backup in demo mode.

A text that is refused changes nothing:

| Message | Why |
|---|---|
| *This is not an Azeroth Accord backup.* | the text is empty, too long, or does not start like a backup |
| *This backup was made by a newer version of Azeroth Accord. Update the addon and try again.* | it comes from a newer Accord |
| *The backup is damaged or incomplete: copy the whole text again.* | a piece is missing, or a character changed in the copy |
| *This backup contains data Accord cannot use (…). Nothing was changed.* | a part of it is not valid |
| *This backup belongs to another account. Nothing was changed.* | the token is not this computer's, and this computer knows characters the backup does not list |
