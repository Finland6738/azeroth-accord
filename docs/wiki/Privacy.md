# Privacy

What Accord shares, with whom, what stays on your computer and how long it is kept.

> **Not verified in the game yet.** This page describes what the code does and what the offline tests check. See
> [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## In short

- **Your guild only.** No server, no internet, no telemetry. What leaves the guild is listed
  [below](#outside-the-guild).
- **Some things are always shared** with the guild and have no switch: your characters, professions, recipes, contacts,
  addon list, quest log and usual hours.
- **You can read what you send.** *Settings → What I share* shows it, piece by piece, as it was last sent.
- **Nothing in the chat in your name** without your click.

## Who sees what

| Data | Who receives it |
|---|---|
| Your characters, professions, recipes, contacts, addon list, quest log, usual hours, average item level, role icons | your guild, always: there is no switch |
| What the guild bank holds | members whose rank may see the tab; an officer's reading of a tab that no member opened in the last 30 days goes to officers only |
| A like, a poll vote, a kudos | one officer, in a whisper. The guild sees totals, never names |
| Declared absence, trials, officer notes, timeline, attendance, applications | officers only |
| The reason of a warning | officers, and the player warned |
| Rare sightings, bingo results, profession cooldowns, blacklist notes | only if you choose to share them |
| The other data of [Personal](Personal), your shopping list, your auction prices | nobody: they stay on your computer |
| The guild's public page | players outside the guild, only if the officers publish it |

## What goes out

The names are those of the cards in *Settings → What I share*.

### Always shared, no switch

| Card | What goes out | To |
|---|---|---|
| *(no card)* Your characters | the characters of your account on this realm, your main, professions, average item level, the role icons your talents give (not the talents), and an account code that groups them | the guild |
| Contacts | your BattleTag and Discord name | the guild |
| Recipes | each profession, its rank and its recipes | the guild |
| Time played together | who grouped with whom and for how long, day by day. The pairs name your guildmates, not only you | the guild |
| Loaded addons | the names of your addons. Accord shows who uses one to officers only, but the list itself reaches the whole guild | the guild |
| Quest log | your active quests with level and zone. Never your objectives or your place | the guild |
| When you usually play | the hours of the week, over some weeks | the guild |
| Activity numbers | totals of dungeon runs, battlegrounds, quests and groups for the [public profile](Guild-Discovery): numbers only | the guild |
| Guild bank snapshots | the tabs you read, the money and the logs, and which tabs your rank can view | the guild members whose rank may see the tab; tabs only officers see go to officers |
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

## Outside the guild

| What | To whom | When |
|---|---|---|
| The guild's public page | a player who asks with *Discover guild*, or a player without a guild who meets a member | only if the officers publish it, and list it in the realm catalogue for the second ([What leaves the guild](Guild-Discovery#what-leaves-the-guild)) |
| Your application to a guild | that guild's officers, through one of its members | only when you press **Send application** ([Who sees what](Guild-Applications#who-sees-what)) |
| That you use Accord and have no guild | a member of a listed guild whom you target, mouse over or group with | by itself, at most once a day for each guild. Their addon neither shows nor saves it |

## On the computers of the guild

- The guild's data are kept by its members: any of them may hold your records and pass them on, so that nobody has to be
  online with you. What is for officers only goes to officers only.
- The records are **signed, not encrypted**. Who sees what is in part a rule of the interface: a guildmate with a
  modified addon could read everything that reaches the whole guild, such as who uses which addon.
- The officer whose addon records your like, vote or kudos can see at that moment that it comes from you.
- A player who leaves the guild may keep the copy that was already on their computer.

## On your computer

Accord saves its data in the game's saved variables, under `<WoW folder>/_forever_/WTF/Account/<account>/`. They are
plain text: every addon you install can read them.

| Table | What it holds |
|---|---|
| `AzerothAccordDB` | settings, your characters and your account token |
| `AzerothAccordVaultDB` | the guild's data and your [key](Your-Key) |
| `AzerothAccordSyncDB` | the guild's data of `v0.30.0` and older, if you used it. Accord only reads it |
| `AzerothAccordPersonalDB` | [Personal](Personal): all your characters, the to-do list, your blacklist |
| `AzerothAccordDiagDB` | numbers for `/accord debug save`, without names |
| `AzerothAccordCharDB` | the settings of one character, and messages that wait to go out |

**Do not send these files whole to anybody**: only `AzerothAccordDiagDB` is meant for a report. To report a problem, use
`/accord debug`: its text holds no player, guild, BattleTag or Discord name, no token and no key
([The report](Reporting-Bugs-and-Feedback#the-report)). A [[backup|Settings#backup-and-restore]] holds your token: keep
it to yourself.

## How long it is kept

| Data | Kept |
|---|---|
| Time played together | 90 days |
| Usual hours | 30 days after the last update |
| Addon list | 60 days after the last update |
| Shared profession cooldowns | 14 days |
| Events, sign-ups and line-ups | 10 days after the event |
| Craft orders, polls | 30 days after they close |
| Board posts, announcements | 7 days after their end |
| Goals | 90 days after their end |
| Past messages of the day | 180 days |
| Notes of the guild blacklist | 180 days after the last change |
| Attendance | 180 days |
| Bank log | 365 days |
| Rare sightings | 2 hours, never saved |
| Likes | for good, as anonymous totals |
| Officer notes and timeline | no end date |

A record that ended can stay in the saved file for up to 14 more days before it is deleted.

## If you want to stop

- **Leave the guild**: your quest log, shared cooldowns and blacklist notes go at once, your characters, contacts and
  recipes 30 days later. The rest goes at its own end.
- **Remove the addon**: nothing new goes out. Delete the saved variables too to remove the data from your computer
  ([Remove](Installation#remove)). What your guildmates already received stays with them until its end.
- **One thing at a time**: take back a blacklist note, leave the mentors' list, switch off the sightings, the bingo or
  the cooldowns where you switched them on. A like cannot be taken back.
