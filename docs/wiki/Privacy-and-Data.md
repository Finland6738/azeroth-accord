# Privacy and data

The addon has no server, sends nothing outside the game and collects no telemetry. Everything travels only to **your guild**, over the guild's hidden addon channels.

| Who sees it | What |
|---|---|
| Your guild | The names in the bank log with what they deposited or withdrew (as the game shows it), and the donations list built from it; the list of your characters on the realm and your main, your BattleTag, your Discord name, your recipes, the minutes you spent in groups with guildmates, the bank contents you saw, your bank requests |
| Your guild, only if you offer | From `v0.12.0`: your **mentor offer** (the character, the topics and a short note), off until you click it; leaving is sent too. The mentors suggested to officers for new members are computed on their computers, never saved or sent (see *Likes and social index*) |
| Your guild, as totals only | The likes you receive |
| You, officers and the Guild Master | Your social index and the guildmates you played with most (computed by each addon from the shared minutes) |
| The officer who records your like | That the like came from you, at the moment it is delivered; it is then stored under a code that members cannot read |
| Officers only | Bank tabs read by an officer (shared on the officer channel only, never held by members' addons), and the guild's secret code that turns a voter into the anonymous code of the likes (kept only by officers' addons, removed when an officer is demoted) |
| Officers only | The roster history officers observed (joins, leaves, rank and level changes, public notes), kept forever: on the officer channel only, and only on the observing officer's computer until that channel is proven (see *Guild roster*) |
| Officers only | Declared absences: a return date, with no reason. A member's addon whispers its own to officers who are online; officers set others and share them among themselves. The inactivity tiers the officers chose travel the same way. The inactivity of each player is computed by each officer's addon and never saved |
| Officers only | Officer notes: a longer note about a character written by officers, kept forever (also after the player leaves the guild). On the officer channel only, and only on the writing officer's computer until that channel is proven; never exported, never in your backup; removed when the officer is demoted |
| Officers only | Exports: a text an officer copies out of the game (names, ranks, levels, last online, tiers, absences, public notes and the timeline; never officer notes, account codes or internal identifiers). Once copied, Accord cannot take it back; the addon neither saves nor sends it |
| Officers only | The cleanup queue and the accounts marked as reviewed: kept on that officer's computer only, never sent, removed when the officer is demoted |

The character list, BattleTag and Discord name are **always shared** with your guild: that is how alts are grouped (characters with the same BattleTag count as one player) and contacts are shown without asking. There is no switch to turn this off. Contacts received from other players are checked (a BattleTag must look like one, a Discord name must be a plain user name) and shown as plain text, never as links.

The character list holds, for each of your characters on the realm (inside the guild or not): name, class, level, whether it is in the guild, and which one is your main. For a character outside the guild it also holds the **name of its guild** (or that it has none) and the **day** of its last login with the addon, so that your guild can see where your alts are; the hour is not shared. A character you delete or rename is cleaned up by itself after 30 days, once the game confirms it no longer knows it. **Settings → Clear guild data** forgets what the addon holds about a guild on your computer at any time ([[Settings|Settings]]).

The minutes you spend in groups with guildmates are recorded from the roster version on (see *Likes and social index*), per day and per pair of characters, and kept for 90 days.

## Nobody can write your data

Every piece of shared data names the character that wrote it, and the game itself tells each addon who sent a message. A guildmate's addon accepts your characters, contacts and recipes only from you (or from one of your own characters), and passes on another member's data only when it comes from an officer. Likes and bank decisions are accepted only from officers. A modified addon can therefore lie only about itself.

A broken or modified addon cannot jam yours either: a message that is too large, damaged or of the wrong shape is dropped, and a guildmate's addon that sends far too much, or keeps sending data it may not send, is ignored for 10 minutes. Your own messages keep going out meanwhile, and the guild's data repairs itself afterwards. `/accord debug` says how many addons are ignored right now, never who.

## Groups

> From `v0.9.0`.

A [[group|Groups]] you list (type, activity, levels, size, roles still needed, your role, the playstyle and your note, never a position) is sent to your guild only, and every member's computer drops it 10 minutes after it ends. A **request to join** (your role, level and optional message) goes by whisper to that group's leader only, and so does the answer with the leader's optional message: nobody else knows. Both are kept on the two computers until the group closes, and neither enters backups or exports. Your saved filters stay on your computer.

## Quest log

> New in `v0.16.0`. Nothing of it has been checked in the real game.

Accord shares with your guild the **quests in this character's quest log**: their number, level, suggested group, whether they are elite, daily, ready to turn in or failed, the zone heading and the title your game gives them. Never the objectives, never where you are. Everybody sees every name. A log is kept while the character is in the guild. It is always shared, there is no switch ([[Quests|Quests]]).

## Craft orders

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

A craft **order** you place (the recipe, how many, the crafter, who brings the materials, your price as text, your note, the needed-by day) and the steps you take as the crafter (with your note) are sent to your guild, and everybody in the guild sees them. Closed orders are deleted after 30 days. Your old craft requests are never published unless you press *Make it an order*. See [[Professions and Recipes|Professions-and-Recipes]].

## Wishlist

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

Your **wishlist** (the items, how many, until which day, whether an entry came from the shopping list, and your note) is sent to your guild, and everybody in the guild sees it. Entries expire by themselves, and an empty list is deleted 30 days after your last change. The material demand and the recipe materials stay on your computer and are never sent.

## Buy and sell board

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

Your **posts** (selling or buying, the item, how many, your price as text, your note, until when) and your **answers** to other people's posts (interested, confirmed or taken back, with your note) are sent to your guild, and everybody in the guild sees them. They are deleted 7 days after the post ends or the deal closes. Which authors you hid, and that you read the warning, stay on your computer. Accord never trades or moves gold or items.

## Guild auctions

> **New in `v0.15.0`**. Nothing of it has been checked in the real game.

Your **auctions** (the item, how many, the start, the minimum raise, the end, your note, and at the end *sold* to whom and for how much, or *not sold*) and your **bids** (the amount, the realm time of the click, and *deal done*) are sent to your guild, and everybody in the guild sees them. They are deleted 7 days after the auction ends or the deal closes. When each bid arrived on your computer, the winner your addon fixed at the end and which notices you were given stay on your computer. Your bags are read only to list what you can put up; their contents are never sent. Accord never moves gold or items.

## Shopping list and your counts

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

Your **shopping list** and the **counts** of your bags, bank and mail (and those of your alts, read when each of them plays on this computer) stay **on this computer only**: they are never sent, never in a backup or an export, and *Clear guild data* leaves them. Only **Ask the guild** (the missing materials, into your wishlist) and **Ask the bank** (one bank request with a missing material) let anything out, and only what is missing. The **auction prices** are Accord's own: read from the game's auction house when you press **Scan auction house** (and from the results you browse there), kept **on this computer only**, for each realm and faction, each with the time it was seen. They are never sent, never in a backup or an export, and the guild never sees them. Accord needs no other addon for them, and never buys, bids or posts at the auction house.

## Levelling a profession

> New in `v0.17.0`. Nothing of it has been checked in the real game.

The route of the **Levelling** page, what Accord has seen of your recipes' colours, the gathering nodes and locked boxes it has seen (node names, levels and what they gave), what you did just before Camping or Merchant's Favor rose (spell, window kind, zone, time), the choices of the page and the place of the tracker stay **on this computer only**: nothing of them is sent. Only the shopping list's two buttons, *Ask the guild* and *Ask the bank*, let missing materials out, as above.

## Your characters (Personal)

> New in `v0.19.0`. Nothing of it has been checked in the real game.

The [[Personal|Personal]] pages (gold, bags, banks, mail, professions, rested state, cooldowns, lockouts, reputations, currencies, quest logs, the daily history of the gold and of the time played, your to-do list, the sum of the time played with guildmates of all the characters of your WoW account, on both factions and in any guild, and your private **blacklist** with its reasons) stay **on this computer only**, in a saved-variables file of their own, `AzerothAccordPersonalDB`. Nothing of it is sent, it is not in your personal backup or in an export, and *Clear guild data* leaves it. Hiding or deleting a character there is only on this computer; deleting also takes it off the list of your characters that the guild sees.

The one exception is your **average item level**: it goes to your guild with the list of your characters, always (there is no switch), and *What I share* shows it. Your **full equipment** (slot, item, enchanted or not) goes only to a guildmate who asks, and only when you click **Share** on that request; they keep it only while their member card is open.

## Guild legacy

From `v0.15.0`, on unless the officers switch it off for the guild: when a raid or world boss falls to a guild group, when your first character of the account reaches the level cap, when you are the first at the top of a profession or earn a game achievement the guild does not have yet, an entry with what happened, the day and **the names of the guild characters who were there** goes to the whole guild. Never where you were. Officers add and hide entries ([[Guild legacy|Guild-Legacy]]).

## Bingo and bounties

From `v0.15.0`, on unless the officers switch it off for the guild: your card's progress stays on this computer. Only if you chose to share it, a **bingo or a full card** goes to the whole guild, with which squares are done and the time. A claim of a bounty goes to the whole guild with your note. Bounties and winners are written by officers. No record holds gold, items or prizes ([[Bingo and bounties|Bingo-and-Bounties]]).

## Quizzes and Secret Santa

From `v0.15.0`, on unless the officers switch it off for the guild. Your **answer** to a quiz question goes only to the officer who runs the quiz, in a whisper; the result of a quiz (the ten best names with their points) goes to the whole guild for 90 days. The officers' decks of questions stay on their computer and in their backup. For a **Secret Santa**, that you joined and your **wish** go to the whole guild; a **key** made on your computer goes only to the organizer, in a whisper. The draw is published with each pair sealed with its giver's key, so only you learn whom you give to. Your key stays on your computer (and in your backup) until 14 days after the day of the presents ([[Quiz and Secret Santa|Quiz-and-Secret-Santa]]).

## Guild builds

From `v0.15.0`. Only **officers** write builds: the class, the spec, the context, a title, a note and the build code go to the whole guild. A member sends nothing. The talent trees are read from your client and never sent ([[Guild builds|Guild-Builds]]).

## Rare sightings

From `v0.15.0`, only if you switch it on: the rare you see (name, number, classification), **the zone name**, alive or dead and the time go in whispers to at most 25 guildmates who also switched it on. Never coordinates or any place inside the zone. What arrives stays two hours in memory and is never saved ([[Rare sightings|Rare-Sightings]]).

## Kudos

> **New in `v0.14.0`**. Nothing of it has been checked in the real game.

A **note** you add to a like (one line, optional) goes in a whisper to one officer with Accord, never to the whole guild and never in a shared record; that officer's addon checks the like is yours, passes the note to the person you liked and keeps nothing. The officer sees the note and who sent it at that moment; the person you liked sees the officer as the sender, and your name only if you **sign** it. The notes **you receive** stay only on your computer (and in your personal backup); you can delete them. See [[Kudos|Kudos]].

## Polls

> **New in `v0.14.0`**. Nothing of it has been checked in the real game.

A **poll** an officer opens (question, choices, closing) is sent to your guild. **Your vote** goes in a whisper to one officer with Accord, never to the whole guild; that officer's addon publishes a **ballot** with your choice under a code made only for that poll, never your name or your character, and not the time you voted (ballots go out in groups a few minutes later). The officer sees who you are when the vote arrives. **What you voted** is kept only on your computer. Polls and their ballots are deleted 30 days after the closing. See [[Polls|Polls]].

## The history of the guild message

> **New in `v0.14.0`**. Nothing of it has been checked in the real game.

When your addon sees a new guild message (the game shows it to every member), it can record it: the **text**, **when** it was seen and **your character** as the one who recorded it, sent to your guild, where everybody with Accord reads it. Only one entry is written per change. Entries are deleted after 180 days; officers can hide one for everyone. Accord never changes the guild message and does not know who wrote it. Which message your computer saw last, and when, stays on your computer. See [[MOTD History|MOTD-History]].

## Announcements

> **New in `v0.14.0`**. Nothing of it has been checked in the real game.

An **announcement** (title, text, whether it is pinned and until when), written by an officer or a rank the officers chose, is sent to your guild and everybody with Accord reads it; its record is deleted a week after its end date, also when it was withdrawn or removed. The chosen ranks are shared with the guild. When an officer **removes** an announcement, the removal and its reason are shared with the guild's addons and kept 70 days; the reason is shown only to the author and to officers. What you have **read** stays on your computer. See [[Announcements|Announcements]].

## Guild goals

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

A **guild goal** (what is collected, the target, the dates, the title and the note), written by an officer, is sent to your guild, and everybody sees it; it is deleted 90 days after its end or its cancellation. The progress and the contributors are computed by each addon from the guild bank logs it already has: nothing new about you is sent. Which goals your addon saw reached stays on your computer.

## Your addon list

> From `v0.9.0`.

Accord shares with your guild the **list of the addons this character has loaded** (folder name, version and title; never Blizzard's own addons, their settings or any file), so that the [[Guild addons|Guild-Addons]] tab can count them. Everybody sees the counts and the versions; **who** uses an addon Accord shows only to officers and the Guild Master, and to you your own entry. That is a rule of the interface: the lists reach the whole guild. A list is kept for 60 days. It is always shared, there is no switch.

The **pinned addons** (their folder and title) are a list the officers write; the whole guild receives it, with the character that changed it last. When an officer presses **Notify**, only the folder name travels, in a whisper to that player; when it was sent and received stays on the two computers. Accord never sends a whisper of the game: **Whisper** only writes it in your chat box. See [[Guild addons|Guild-Addons]].

## Season roster

> From `v0.10.0`.

When you declare for a raid season (MS1, MS2, OS, a note, or *Not sure yet*), the declaration reaches the whole guild, and it is listed in *What I share*. Only your own account can write it. The current season and the 3 before it are kept; older ones are removed. See [[Season roster|Season-Roster]].

## Events

> From `v0.10.0`.

When you sign up to a guild event from Accord, your answer goes into the **game calendar**, as if you had answered in the game. The **role** you choose for the event, which the game calendar cannot hold, reaches the whole guild and is listed in *What I share*; so are your answers to events kept only in Accord (when a client has no game calendar). Only your own account can write them, and they are removed 2 days after the event. Accord records no attendance. See [[Events|Events]].

When an officer imports a **Raid-Helper** event from Discord, the guild receives its title, its date and the **matched members only** (character, state, role, class and spec), until 2 days after the event. The names that matched nobody and the officer's hand matches stay on that officer's computer and are never sent; the unmatched names are removed 2 days after the event. Accord never contacts Discord or Raid-Helper. See [[Raid-Helper events|Raid-Helper]].

A raid **line-up** written by an officer (who is in the raid, who is on the bench, who plays their MS2) reaches the guild until 2 days after the event. It is a plan, not a record of who came. See [[Events|Events]].

## When you usually play

> From `v0.10.0`.

Accord counts, on your computer, the minutes your account is online per hour of the week over the last 8 weeks, and nothing else: no place, no activity, no raid and no attendance. The guild receives, per hour, one of four levels and the number of weeks measured, kept for 30 days. Everybody sees how many members are online in each hour; **who** they are Accord shows only to officers and the Guild Master, and to you your own entry (a rule of the interface: the maps reach the whole guild). It is always shared, there is no switch. See [[Availability|Availability]].

## PvP and world rallies

> From `v0.10.0`.

A [[rally|Events]] holds its kind, the meeting point **as the text you write**, the times and, from whoever answers, *coming* or *not coming*. The whole guild with Accord sees it, and it is removed 10 minutes after it ends. Accord **never reads your position** and sends no coordinates or map.

## Guild handbook and loot choice

> From `v0.11.0`.

The pages of the [[guild handbook|Guild-Handbook]], written by officers and the ranks they choose, reach the whole guild with Accord, with the character who wrote them and when; so do the chosen writer ranks, the loot system and the loot addon. Earlier revisions of a page, your read marks and an unsaved draft stay on your computer and are never sent.

## Other addons

Apart from that list (new in `v0.9.0`), from `v0.10.0` Accord looks for the raid and loot addons it knows **only on your own computer**, reads Finland Dragon Credit Points through its public interface when the officers chose it as the source of the season roster or (from `v0.11.0`) as the loot addon, and shares with the guild only those choices: see *[[Raid and loot addons|Raid-and-Loot-Addons]]*. It never writes another addon's data or reads its saved files.

## Guild discovery

> New in `v0.20.0`. Nothing of it has been checked in the real game.

This is the one thing that **leaves the guild**, and only in a narrow way ([[Guild discovery|Guild-Discovery]]). The officers write a **public profile** of the guild (subtitle, languages, what the guild is looking for, requirements, and, if they switch them on, a Discord invite and a few numbers about the last 7 days). It is synced inside the guild like any record. A player **outside** the guild gets it only if they **ask** one member, with a private addon whisper, and the member's Accord answers with the parts the officers switched on and nothing else: **no member's name, rank, note, zone, level or login time**, no other data of the guild, no answer to a channel. A player cannot ask you to forward anything, and Accord never asks a stranger for anything but this.

What the player outside keeps stays **on their own computer** (the *Discovered guilds* list), is never sent and is not in a backup or an export. Nobody can read who asked: the request is not saved or passed to the guild.

## What officers observe

> New in `v0.21.0`. Nothing of it has been checked in the real game.

When an officer with Accord is online, **that officer's addon notes**, for the characters of the guild: when they come online and go offline, the kind of zone they are in (capital, starting zone, instance, open world), their level, and **how many messages they write in guild chat, never the text**. It also uses your group time with guildmates and your declared alts. From these, officers get a hint about unusual activity (a light and a score), which stays with them and is **never shown to members**. Accord never kicks anyone or changes ranks: officers decide by hand ([[Guild security|Guild-Security]]).

Your own addon stores, receives and sends **nothing** of it, so there is no switch to turn off. The officers keep only weekly totals, on the officer channel (and only on the officer's computer until that channel is proven), never in an export or a backup. *Settings → What I share* lists it for everybody as **What officers observe**, and officers see their own row *Guild security* too. The notice is there, and in this page; it is not repeated at every login.

## What stays on your computer

The addon keeps its data in the game's own saved-variables files (`AzerothAccord.lua` in your WTF folder): an **account code** (random, created once, used so that guildmates can tell your characters belong together and so that an officer can record your likes anonymously), the list of players **you** liked and the likes still waiting (only on your computer, never shared), your characters, from `v0.9.0` the reminders of the craft requests you wrote in the [[Action Center|Action-Center]] (the member, the recipe and the time; never sent, never in your backup), the state of the [[welcome checklist|Action-Center]] of a new member *(from `v0.12.0`; never sent, officers do not see it)*, and one separate section for **each guild** you have been in, so the data of two guilds is never mixed. If you leave a guild, its section stays untouched until you come back. `/accord debug` shows how much space the data takes, never the data itself.
