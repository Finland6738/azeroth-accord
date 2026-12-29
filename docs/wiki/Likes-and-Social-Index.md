# Likes and social index

The **Reputation** page of *Guild* (`/accord reputation`): one anonymous like for each player, how widely you play with
the guild, whom you could play with next, and for officers a map of who plays together. The **Mentors** page is
described here too.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## At a glance

| Page | What it shows | Who sees it |
|---|---|---|
| **Likes** | every player with their total, and a heart to give your like | everybody |
| **Social** | your social index and the guildmates you play with most | you; officers also everyone's |
| **Bonds** | the map of who plays together | officers and the Guild Master |
| **Someone new** | guildmates online now with whom you have hardly played | everybody |
| **Mentors** | who offers to help new members | everybody |

## Likes

You can give **one like to each other player**. It goes from your account to theirs, and the total shows on all their
characters. A like is **anonymous** and **cannot be taken back**.

![Reputation, Likes: one row per player with the same total on every character, and Like, Confirm?, pending, liked and you](../specs/mockups/previews/reputation-likes.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented characters
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

### Giving a like

Click the **heart** on the Likes page, or **Like** on a [[member card|Guild-Roster#the-member-card]]. A window asks you
to confirm, and lets you add a short note that only that player reads ([[Kudos|Kudos]]).

| Heart | What it means |
|---|---|
| Empty | you have not liked this player |
| Clock | your like waits for an officer with Accord to be online; it is delivered by itself |
| Full | you have liked this player |

The **badge** beside a name compares a player's likes with the number of players in the guild's top five ranks:

| Badge | Likes |
|---|---|
| Broken heart | none yet |
| Star | up to 10% |
| Medal | up to 25% |
| Rosette | up to 50% |
| Trophy | up to 75% |
| Crown | above 75% |

### How likes stay anonymous

- Your addon whispers the like to **one** online officer. That officer's addon checks it and records it for the guild
  under an **anonymous code**, made with a secret that only officers' addons hold. Members cannot turn the code back
  into a name.
- The officer who records your like can see, at that moment, that it came from you. As in the game itself, officers are
  trusted.
- A second like to the same player is refused, also from one of your alts, to one of their alts, or after you
  reinstalled the addon.
- You cannot like your own characters. Characters with the same BattleTag count as one player.
- Which players you liked is remembered on your computer only.

### When a player leaves the guild

When **all** the characters of a player are out of the guild, their reputation is deleted at once: the likes they
received, the time played with them and their mentor offer. It cannot be undone: a player who comes back starts from
zero. The likes they **gave** stay, and so do the diary, the timeline, the bank log and the officer notes.

## Social index

**How many different guildmates you really play with**, from 0 to 100. It says nothing about how good a player is.

Accord counts the minutes in a party or raid with guildmates over the last 30 days and turns them into **effective
partners**: always playing with the same four people counts as about 4, spreading your time over thirty people as about 30.
The index divides that by the number of active players.

- All the characters of a player count together.
- An hour with four guildmates counts as four hours with guildmates. Under **5 hours** it says *not enough data*.
- You see your own index. Officers and the Guild Master see everyone's.
- Accord works it out in the background and never during a fight: if you open it then, it fills when the fight ends.

![Reputation, Social: your own index with its breakdown and what it measures, and for officers every player's index](../specs/mockups/previews/reputation-social-index.webp)

*Design preview, not a screenshot, with invented characters.*

## Group map

For officers: the **Bonds** page draws one dot for each player, in the colour of their group, and a line for every pair
that played an hour or more together in the last 30 days.

- Above it, how mixed the guild is: *well mixed*, *some groups* or *cliques*.
- **Wheel** to zoom, **drag** to move, **Fit** to see everything. Point at a dot to light up its partners; click it for
  the member's card.
- Below it, the list of groups, with the hours inside each and with the rest of the guild.

![Reputation, Bonds (officers): the players of the guild as a graph, and the time inside and outside each group](../specs/mockups/previews/reputation-group-map.webp)

*Design preview, not a screenshot, with invented characters.*

## Play with someone new

The **Someone new** page suggests guildmates who are **online now**, within **5 levels** of you, with whom you played
**less than 30 minutes** in the last 30 days; those you never played with come first. **Whisper** starts the message for
you to write, **Invite** sends a party invitation.

![Reputation, Someone new: guildmates online now of a similar level that you have played with the least, with Whisper and Invite](../specs/mockups/previews/reputation-someone-new.webp)

*Design preview, not a screenshot, with invented characters.*

## Mentors

The **Mentors** page lists the members who offer to help the new ones. Nobody is listed without asking.

- **Offer to mentor new members**: choose at least one topic (raids, dungeons, PvP, professions, levelling, addons), add
  a short note if you like, and press **Save**. One offer for each account.
- **Edit** changes it, **Leave the mentor list** takes you off at any time.
- **Whisper** only opens your chat box.
- Officers can **Remove** an offer, with a message that the player receives. The player can offer again later.

**Suggested mentors** are for officers only: for each new member (on trial, or joined in the last 30 days) up to three
mentors, from the time played together, shared teammates and usual hours. Neither the mentor nor the new member is told.

## What is recorded

Every minute you are in a party or raid with a guildmate, also inside instances, Accord adds one minute to each pair of
guildmates in the group. The minutes are kept day by day, shared with the guild once an hour and discarded after 90
days.

### What counts

Each addon in the group keeps its own count, and counts are never added together. **What counts is what a second
player's addon confirms**: of two counts, the lower one.

- Time that only one addon saw counts too when the other player of the pair does not use Accord.
- When the other player uses Accord and their addon has nothing for that time, it does not count. It counts as soon as
  their record arrives, for example when they were offline.
- A guildmate who had Accord switched off that evening, or whose game closed before the hourly save, confirms nothing.

Two addons start their minutes at different seconds, so the totals of a group are a little lower than the longest count.
The same rule gives the minutes of the index, the map, *Someone new*, the suggested mentors and
[[Played with|Personal#played-with]]. A player uses Accord from the first day their addon recorded time with the guild;
one whose addon never recorded any, when it is in the list of [[Guild addons|Guild-Addons]].

The member card and the social index say how much of the time with guildmates was **seen by one player** (*of which
seen by one player: 2.5 h*), only when there is some. With nothing that counts, they say *No confirmed group play with
guildmates in the last 30 days*.

These minutes reach every member's addon. That only officers see the others' index, the map and the suggested pairs is a
rule of the interface.
