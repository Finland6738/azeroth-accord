# Limits

What Accord cannot do, what depends on your guildmates or on the game, and what is still to be checked.

## What is tested, and what is not

> **Nothing in this manual has been verified in the game yet, up to `v1.0.2`.**

| Item | Offline | In the real game |
|---|---|---|
| Every feature of this manual | tested on a simulated client | **not verified**: no [in-game checklist](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/release.md) has been completed |
| What members exchange | tested with up to 50 simulated clients | **not verified** |
| The game functions Accord uses | checked against a list of the client's API (`1.60.1`) | **not verified** |
| Invitations sent by the addon, private listing in the game's Group Finder | tested | **not verified**: the game may refuse them, and Accord then says so |
| 16 of the 25 languages | complete | read by **no native speaker** yet ([Languages](Languages)) |

*Offline* means automated tests with a simulated client. They show that the code does what we intend, not that the game
behaves as we assumed. The pictures of this manual are design previews, drawn from the addon's own layout and texts,
with invented characters.

## Which game

- **World of Warcraft: Forever** only, interface `16001`. On a client it does not recognise, Accord says so in the chat,
  and some features may not work.
- Every guildmate needs `v1.0.0` or later: older versions exchange nothing with it.
- The [[Auction house|Auction-House]] page is in the addon but switched off. It is planned for `v1.1.0`.

## What Accord never does

- It never moves gold or items, never buys, bids or sends mail.
- It never writes in the chat, whispers or invites in your name without your click.
- It never changes your talents or your equipment, and never removes or promotes a member.
- It never connects to the internet: the game gives an addon no way to.

## What depends on your guildmates

There is no server. The guild's data live on its members' computers and travel only between members who are online.

| What | Needs |
|---|---|
| Alts, contacts, recipes, quests, usual hours | the member uses Accord |
| The guild bank | a member with Accord opens the vault, and has a rank that sees the tab |
| Something written while you were away | somebody who holds it is online when you are |
| Likes, votes, kudos | an officer with Accord online to record them. Until then they wait |
| Goals | bank logs read in time: what leaves the game's short log before a visit is never counted |
| Attendance, security, timeline | officers with Accord online: nothing is seen while none is |

In combat, in instances, on a flight path and in a vehicle the sync waits:
[[When the guild sync waits|Settings#when-the-guild-sync-waits]].

## What depends on the game

These answers of the real client are not known yet. The last column says what Accord does if the answer is bad.

| Question | If the answer is bad |
|---|---|
| Does the Accord tab stay in the guild window after a client update? | the window still opens with `/accord` and the minimap button |
| Does the officer channel carry addon messages? | the timeline, the notes and the absences stay on each officer's own computer |
| Does the game say when a member without Accord was last online? | the player shows as unknown, never as inactive |
| May an addon make a private listing in the game's Group Finder? | the listing in the game is switched off; Accord's own list works |
| Does the game give the materials of a recipe? | the shopping list cannot count them |
| Does the quest log show quests under a closed heading? | they stay unknown, or as they were last seen |
| Can an addon add *Discover guild* to the right-click menu? | `/accord guild` does the same |

## The numbers

An accented letter counts 2 bytes, a Chinese or Korean one 3.

| Feature | Limit |
|---|---|
| [Handbook](Guild-Handbook) | 20 pages, 4,000 bytes a page, 32,000 in all |
| [Announcements](Announcements) | 600 bytes; 10 open for each author |
| [Polls](Polls) | 5 open, 2 to 6 choices, 14 days at most |
| [Events](Events) | 60 official ones and 3 member runs for each player not yet over; 40 places in the line-up |
| [Groups](Groups) | 3 requests waiting for each player; a group closes after 4 hours |
| [Craft orders](Professions-and-Recipes#craft-orders) | 10 open for each player |
| [Wishlist](Professions-and-Recipes#wishlist) | 30 items for each character |
| [Board posts](Professions-and-Recipes#buy-and-sell-board) | 10 open for each player, 7 days at most |
| [Bank requests](Guild-Bank#requests) | 5 open for each character |
| [Goals](Guild-Bank#guild-goals) | 5 open |
| [Guild blacklist](Guild-Blacklist) | 10 notes for each author, 300 in the guild |
| [Private blacklist](Personal#blacklist) | 500 players |
| [Applications](Guild-Applications) | 300 characters |
| [Legacy](Guild-Legacy) | 500 entries |

## Performance

These figures come from offline tests. None was measured in the game.

| What | Measured offline |
|---|---|
| Background work in a frame | held to 2 ms out of combat, none in combat |
| Sent by each player, on average | 235 to 460 bytes a minute while people come and go; almost nothing at rest |
| A change reaches everybody | 99% of the guild in 95 seconds |
| Saved data of a guild of 1,000 members, 400 with Accord | about 3.6 MB; your own size is in *Settings → Saved data* |

Three goals are missed: the sync uses 1.5 times the memory of the one it replaced, the first exchange of the officers'
gear sets sends more than planned, and a newcomer waits almost five minutes for the first pages instead of two. The
[README](https://github.com/Finland6738/azeroth-accord#performance-budgets) has the sources.

## What a modified addon could do

What members write is signed, so nobody can write in somebody else's name without their [[key|Your-Key]]. A signature
proves **who** wrote something, not that it is **true**: a modified addon can claim a bingo, invent a sighting or report
false bank contents in its own name. Officers' addons record likes, votes and kudos, and are trusted as officers are in
the game. What a member's computer holds can be read there: see [[Privacy|Privacy#on-the-computers-of-the-guild]].
