# Likes and social index

> Available from the reputation version (milestone M4): likes, the social index, the group map and *Play with someone new*. **Recording of group play started earlier, in milestone M2** (see below), so that the index has weeks of history when it appears.

## Likes

- You can give **one like to each other player**: the like goes from your account to theirs, and the total shows on all their characters.
- Characters with the **same BattleTag** are one player, even on two game accounts or when one of them still runs an old Accord: one row, one total, one like. Players on an old Accord may still see two rows until they update, but the second like does not count. The BattleTag is what each player's own addon says, so it is not proof: on the member card such a character is marked *linked by BattleTag only*, and it never lends its Discord name or its bank deliveries to the other characters.
- You cannot like yourself or your own alts, and a like **cannot be taken back**.
- Likes are **anonymous**: everyone sees only the totals.
- Your like is delivered to an online officer's addon, which records it for the guild. If no officer is online it waits and shows as *pending*.


![Reputation, Likes: one row per player with the same total on every character, and Like, Confirm?, pending, liked and you](../specs/mockups/previews/reputation-likes.webp)

### Giving a like

- On a guildmate's **member card** (click their row in the Roster): the *Likes* section shows the total of the player, and the row of buttons at the top has **Like**. Click it, then **Confirm** within a few seconds: a like cannot be taken back. Once you have liked the player (from any of your characters, on any of theirs), or while your like waits for an officer, the button is gone and the section says which. Your likes are remembered on your computer: on another computer the button can show again, and a second like is answered as already given and counts only once.
- In the **Reputation** view (`/accord reputation`), mode **Likes** (the modes are in the menu at the left of the page, each with its icon: **Likes**, **Social**, **Bonds** for officers and **Someone new**; inside the guild window and in a narrow window the menu shows icons only): every player of the guild, one row per player with all their characters together, sorted by likes. At the left of a row is a **heart**: empty means you have not liked this player (click it twice), full means you have, a clock means your like is waiting for an officer. Then the **badge**, the name in the class colour (*+1* for another character, *(you)* on your own row), the **BattleTag** and the **Discord** name the player shares (empty when not; see [[Roster|Guild-Roster]], *Contacts*), when the player was last online (not shown in a narrow window) and the likes. It is a table: click a column title to sort; the search box finds a player by any of their characters; clicking a row opens their card.
- After that the heart becomes a clock (no officer with the addon online yet) and later a full heart. Hover it to read which. Your own row has no heart.
- **Badges** show a player's likes against the number of players of the guild with a character in one of its **top five ranks** (the Guild Master and the four below). A broken heart: no likes yet; a star: up to 10%; a medal: up to 25%; a rosette: up to 50%; a trophy: up to 75%; a crown: above 75%. The shape tells the level; the colour is the player's class colour (darker on the light theme). Hover a badge to read the share.
- *(from `v0.14.0`)* The heart opens a confirmation window instead of the second click, where you can add a short note, signed or not, that only that player reads: see [[Kudos|Kudos]].
- In the Roster, the tooltip of a row says whether you liked the player or your like is waiting (the totals are here and on the member card; the Roster has no Likes column).
- If an officer's addon refuses a like (it is one of your own characters, or the player left the guild), the chat says why.

### When a player leaves the guild

*(From `v1.0.1`.)* When **all** the characters of a player are out of the guild, their reputation is deleted: the likes they received, the time others played with them (social index, group map, your *Partners*) and their mentor offer. There is no waiting period, and it cannot be undone: a player who comes back starts from zero. The likes they **gave** stay. If one of their characters is still in the guild, nothing is deleted. History such as the diary, the timeline, the bank log and officer notes keeps them. The addon decides this only from a guild roster that has been read completely.

### How likes stay anonymous

- Your addon whispers the like to **one** online officer with the addon (never to the guild channel). That officer's addon checks it and records it under an **anonymous code** computed with a secret that only officers' addons hold; the guild receives only that code and the character you liked. Members cannot turn the code back into a name.
- The officer who records your like can see that it came from you at the moment it arrives. As in the game itself, officers are trusted.
- The addon remembers on **your computer** which players you already liked (so the button disappears on all their characters) and the likes still waiting. Nobody else receives that list.
- A second like to the same player is refused, also from one of your alts, to one of their alts, or after you reinstalled the addon on another computer.
- An officer who is demoted stops using the secret at once. It leaves their computer a few minutes later, when the addon is sure that none of their characters is an officer: nobody could rebuild a secret deleted by mistake.
- If an officer leaves and nobody else holds the secret, a new one is made: the likes already given stay, but the check for a second like to the same player works only for likes given after that.
- Likes cannot be invented by members: the guild's addons accept the list of likes only from officers, and an entry can never be changed or removed.

## Social index

The social index shows **how many different guildmates someone really plays with**, from 0 to 100. It counts the minutes spent in a party or raid with guildmates over the last 30 days and turns them into **effective partners**: playing always with the same four people counts as about 4, spreading your time over thirty people counts as about 30. The index divides that by the number of active players.

How it is counted, precisely: for the last 30 days, the minutes with each guildmate's **player** (all their characters together, and yours too); when several addons saw the same group, the largest count is used. Time is counted per guildmate, so an hour in a group with four guildmates counts as four hours with guildmates. Below **5 hours** with guildmates the index says *not enough data*. Active players are those with at least one hour with guildmates in the 30 days. Your addon computes it on your computer, at most every ten minutes, a little at a time so the game never stutters.

**Where to see it.** Your own card (click your row in the Roster) and the **Social** mode of the Reputation view show your index, your effective partners out of the active players, how many different guildmates you played with, your time with guildmates and the five you played with most, with their share. Hover the index for a short explanation. Under 5 hours it says *not enough data*.

**Who sees it.** Every member sees **their own** index. Officers and the Guild Master see **everyone's**: on the cards and in a list in the Reputation view. Whether all members should see everyone's index is still an open question for the guild leader; until then this is the rule.

![Reputation, Social: your own index with its breakdown and what it measures, and for officers every player's index](../specs/mockups/previews/reputation-social-index.webp)

## Group map

Officers and the Guild Master have a **Bonds** mode in the Reputation view. It shows:

- how mixed the guild is: *well mixed* (almost everyone plays with everyone), *some groups* or *cliques* (groups that rarely play together), with the number behind it (the *modularity*: near 0 means mixed, 0.5 and more means cliques);
- a graph, like Obsidian's graph view: one dot per player in the colour of its group, bigger for players with more partners, and a thin line for every pair that played an hour or more together. Scroll the **wheel** to zoom towards the pointer and **drag** to move around (or use **−**, **+** and **Fit** in the corner); the names appear when you come close. Put the pointer on a dot: it and its lines turn violet, its partners stay lit and the rest fades, and a tooltip shows its group and the players it played with most, with the hours. Click a dot to open the member's card. The picture is the same every time you open it; in a large guild it may take a few seconds to appear the first time;
- the list of groups with their players and the hours spent inside the group and with the rest of the guild.

The groups are found automatically from the minutes played together in the last 30 days, the same way on every officer's computer.

![Reputation, Bonds (officers): the players of the guild as a graph (the pointer on one), and the time inside and outside each group](../specs/mockups/previews/reputation-group-map.webp)

## Play with someone new

The **Someone new** mode of the Reputation view suggests guildmates who are **online now**, within **5 levels** of you, with whom you played **less than 30 minutes** in the last 30 days (all your characters and all theirs count), one row per player, those you never played with first. **Whisper** opens the chat box with `/w Name` for you to write; **Invite** sends them a party invitation; when it cannot (offline, combat, already in your group, not the leader, or the game refused it to the addon), a line in chat says why. The addon never sends anything by itself. The suggestions are a table (name, level, zone, time together), sortable by its titles; the **Social** list of officers and the list of groups of the **Bonds** mode are tables too, and so is the **Mentors** page.

![Reputation, Someone new: guildmates online now of a similar level that you have played with the least, with Whisper and Invite](../specs/mockups/previews/reputation-someone-new.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items, because the addon has not been run in the game yet ([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## Mentors

> **New in `v0.12.0`**. Nothing of it has been checked in the real game.

The **Mentors** page of **Guild** (a mode of the Reputation view before `v0.13.0`) lists the members who offer to help new members; **everybody** sees it.

- **Nobody is listed without asking.** The offer is off: **Offer to mentor new members** opens a short form: choose **at least one topic** (and a note if you like), then **Save** puts you on the list. One offer per account, on the character you want to be reached on.
- **Edit** chooses your topics (raids, dungeons, PvP, professions, levelling, addons) and a short note (80 bytes).
- **Leave the mentor list** takes you off at any time, with one click; the leaving reaches the others like the offer did.
- **Officers and the Guild Master** see **Remove** on the other mentors' rows. It asks for a message to the player (up to 120 bytes) and takes the offer off the list for everybody; the player gets a notice (a chat line and a box on screen, switchable in [[Settings]]) with the officer's name and the message. The player can offer again later.
- The list shows the character, the main, the topics, the note and who is online; filter by topic or search by name. **Whisper** only opens your chat box.

**Suggested mentors** are for officers and the Guild Master only: for each new member (on trial, or joined in the last 30 days) up to three of the members who offered, from the time played together, shared teammates, the group map and usual online hours ([[Guild Roster|Guild-Roster]], *Trials*). Nothing about a pair is saved or sent, and neither the mentor nor the new member is told. The time played together reaches every member's addon: showing the pairs to officers only is a rule of the interface.

## What is recorded (from the roster version on)

Every minute you are in a party or raid with at least one guildmate, the addon adds one minute to each pair of guildmates in the group, also inside instances. The minutes are kept per day, shared with your guild once an hour (and when you log out) and discarded after 90 days. When several players with the addon were in the same group, the largest count is used, never the sum. The social index, the group map and the suggestions are computed from these minutes; `/accord debug` prints only counts (never names). Members the game hides from addons inside an instance are left out rather than guessed.
