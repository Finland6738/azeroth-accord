# CurseForge page: the description

The text of the project page on CurseForge, written for `v1.0.3`. Nothing publishes it: the owner pastes it by hand ([RELEASING](RELEASING.md#setting-up-curseforge-once)). The images of the gallery, with their titles and captions, are in [`docs/curseforge/`](curseforge/README.md).

- Copy everything inside the box into CurseForge's editor (Markdown). The header and the animated tour are linked from `main` of this repository; if CurseForge does not show them, upload the two files and replace the links.
- **Update it with each release that changes what a player sees**: the version, *New in Version 1.0*, the features and the privacy list, which follows *What I share* ([Settings](wiki/Settings.md#what-i-share)).
- **Not verified in the game yet**: the box at the top says so, and changes only after the [release check](checklists/release.md). The Auction house page (switched off) and the *Raid* tab (hidden) are left out until players can see them.

## Description

````markdown
# Bring Your Guild Together, Inside the Guild Window

[![Support me on Ko-fi](https://storage.ko-fi.com/cdn/kofi3.png)](https://ko-fi.com/finland6738)

![Azeroth Accord: guild life on WoW Forever, in one window](https://raw.githubusercontent.com/Finland6738/azeroth-accord/main/docs/curseforge/00-header.jpg)

**Azeroth Accord** is an all-in-one guild addon for **World of Warcraft: Forever**. It adds an **Accord** tab to the game's guild window: who plays which character, who can craft what, what the guild bank holds, who is coming to the raid, who wants to run a dungeon tonight, and what is waiting for you.

No website, no server, no telemetry. Guildmates who use the addon share data with each other, in the game.

> **Version 1.0.3: every feature below is in, but the in-game checks are still open.** Accord has been tested on a simulated client only. Expect problems, and please report them.

> **Updating from 0.30.0 or older? The whole guild must update together.** Version 1.0 has a new sync that exchanges nothing with older versions, and the guild's shared data start from zero. Agree on a day with your officers, then restart the game (a `/reload` is not enough). [What comes back by itself, and what an officer brings over](https://github.com/Finland6738/azeroth-accord/wiki/Bringing-Over).

![A tour of the interface](https://raw.githubusercontent.com/Finland6738/azeroth-accord/main/docs/curseforge/09-tour.gif)

## Highlights

*   **Know your guild:** a roster with roles, professions and contacts, and every player's alts on one card.
*   **Play together:** guild events with sign-ups and line-ups, and a guild-only group finder.
*   **Find help:** who can craft an item, who has the same quest, who offers to mentor.
*   **Never miss anything:** one inbox for what waits on you, with notices, quiet hours and a login summary.
*   **Run the guild:** bank requests, handbook, applications, attendance and officer tools.

## New in Version 1.0

*   **Guild events inside Accord**, with sign-ups, line-ups, a month view, templates and repeats.
*   **Guild blacklist:** short notes about players outside the guild, shared one by one by their author.
*   **Collections:** the mounts, pets and toys of your account.
*   **A menu at the side** with the names of the pages, or a row of icons at the top: you choose.
*   **Search all:** one search over pages, members and alts, recipes, bank items, orders and wishlists.
*   **25 languages**, up from 9.
*   **A new sync engine** that signs what each player writes and pauses in combat and inside instances.

## Features

### Roster and Members

Sortable, filterable roster with role, level, professions, item level, likes and contacts. A click opens the member card: professions, the other characters of the same account, BattleTag and Discord. Likes are shown only as totals. The social index shows whether the guild plays together or splits into groups, and suggests someone new to play with; the time together counts when a second player confirms it.

### Events and Groups

Officers publish official events, members publish their own runs. Sign up with any of your characters and a role, see your place or your spot on the reserve, and find your group in the line-up. Officers can paste a Raid-Helper export. A group finder for your guild only, with join requests and messages, quick rallies for PvP and world content, and a map of when the guild usually plays.

### Season Roster

Raiders declare their main and off specs once per season. Everybody sees the role counts and the gaps. If your officers choose it, the season roster is read from Finland Dragon Credit Points instead.

### Professions and Quests

Browse every recipe of a profession, see **who can craft it** and who is online, place craft orders, follow a levelling route to 300, and keep a shopping list that counts your bags, bank, mail and alts. See which guildmates have the same quests as you.

### Bank and Economy

Read the guild bank from the last visit of any member with the addon, with a longer log and donations that count when two players, or an officer, saw them. Item, gold and deposit requests, answered by officers. A buy and sell board, guild auctions and guild goals. Accord never moves gold or items.

### Builds

Talent builds, gear sets, stat priorities and guides published by your officers for each class and spec, for raids, PvP and levelling. Wowhead talent links can be imported. Accord never changes your talents or your gear.

### Personal

All the characters of your account in one place: gold, bags, bank, mail, professions, cooldowns, lockouts, collections, a diary, a to-do list and a private blacklist.

### Community

Announcements, polls, kudos, mentors, a guild handbook, guild legacy, weekly bingo and bounties, quizzes and Secret Santa.

### Officer Tools

Inactive accounts, roster timeline, officer notes, clean-up queue, trials, recruitment text, attendance and warnings for events, export, and a security hint that points out possible alts and spies. It is a hint, never proof. The addon never promotes, demotes or removes anyone.

### Looking for a Guild?

Without a guild, right-click a player whose guild uses Accord to read the guild's public profile, and send an application to its officers. Guilds that choose to be listed can also reach you when you meet one of their members.

### Make It Yours

Themes **Nebula**, **Aurora** and **Accord**, two colour-vision modes, interface size from 80% to 130%, a window of its own, a personal backup, and a demo mode (`/accord demo`) with an invented guild, so you can look around before your guild joins.

## Languages

English, Italiano, Français, Deutsch, Español, Português (Brasil), Русский, 한국어, 简体中文, 繁體中文, Українська, Ελληνικά, Tiếng Việt, Bahasa Indonesia, 日本語, Polski, Čeština, Română, Magyar, Türkçe, Nederlands, Svenska, Dansk, Norsk bokmål, Suomi.

All but English and Italian are first translations that no native speaker has reviewed yet. Corrections are welcome.

## Privacy

*   No server, no internet connection, no telemetry.
*   Guild data stays in the guild. The exception is what guild discovery needs: a guild's public profile and applications travel by whisper between a guild member and a player outside it. The profile holds only what the officers wrote and switched on, and Accord adds no member's name to it.
*   **Always shared with your guild, with no switch:** your characters on the realm (including those in other guilds, with that guild's name), main, BattleTag, Discord name, average item level, recipes, quest log, addon list, the hours you usually play, the time you spend grouped with guildmates, whether you play with a controller, and the bank contents you saw.
*   **Shared because you did it:** sign-ups, orders, posts, bids and the like. A note on the guild blacklist is read by the whole guild, with your name on it.
*   **Security hint:** while an officer with Accord is online, their addon observes the sessions, kind of zone, level and group time of the guild's characters, and the **number** (never the text) of their guild chat messages. Only officers receive the result.
*   Your Personal pages stay on your computer, apart from the item level above and, only if you turn it on, your profession cooldowns.
*   **What I share**, in the addon's Settings, shows what you publish and who receives it. [Read more](https://github.com/Finland6738/azeroth-accord/wiki/Settings#what-i-share).

## Getting Started

1.  Install with the CurseForge app, or extract `AzerothAccord` into `World of Warcraft/_forever_/Interface/AddOns/`.
2.  Log in, open the guild window and click **Accord**, or type `/accord` (or `/acc`).
3.  Open each of your profession windows once, so the guild can see your recipes.
4.  Invite your guildmates: the more members use it, the more complete it gets.

## Compatibility

**World of Warcraft: Forever** only (Interface 16001).

## Feedback

[Manual](https://github.com/Finland6738/azeroth-accord/wiki) · [Roadmap](https://github.com/Finland6738/azeroth-accord/blob/main/ROADMAP.md) · [Issues](https://github.com/Finland6738/azeroth-accord/issues) · [Source](https://github.com/Finland6738/azeroth-accord)

`/accord debug` creates a report without player or guild names. The images on this page are design previews with invented characters, not in-game screenshots.

## Credits

Created and designed by **Finland**. Made with the Italian guild **NEBULA**; its logo is used with the guild's permission and is not covered by the code licence. Code licensed under GPL-3.0. Fan-made: not affiliated with or endorsed by Blizzard Entertainment.

_A guild is more than a list of names. Make yours an accord._
````
