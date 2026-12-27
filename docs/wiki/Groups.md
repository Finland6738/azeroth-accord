# Group finder

A group finder **for your guild only**: a leader lists a group, guildmates ask to join with a role, the leader accepts
and invites them. *Events → Group finder*, or `/accord groups`. Nobody outside the guild sees a group, and only members
who use Accord take part.

> **Not verified in the game yet**, in particular the invitation sent by the addon. See
> [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## At a glance

| I want to… | Do this |
|---|---|
| find a group | choose your roles on top, then **Request to join** |
| start one | fill **Create group** at the right, then **Create** |
| answer who asks | **Accept** or **Decline**, below your group |
| stop a kind of notice | the struck bell on the notice itself |

At the left are the guild's groups; at the right *Create group*, or your own group with its requests. In a narrow window
the two halves are two tabs, **Find** and **My group**.

## Find a group

- The round buttons **Tank**, **Healer** and **Damage** show only the groups with a free place for one of your roles,
  and set the role you ask to join as.
- **Dungeon**, **Raid**, **Quest** and **PvP** show only those kinds; with none on, every group shows.
- **Fits my level** is on by default: switch it off to see every level.

Each row has the activity with its levels, the leader, the places by role (white when free, in the role's colour when
taken), the playstyle and how long ago it was listed. Hover it for the leader's note. A closed group stays grey for 10
minutes.

**Request to join** opens a small box: your roles (you can offer more than one), a short message, **Send**. The request
goes **to the leader only**. The row then says where it stands: waiting, accepted as a role, or declined, with the
leader's message. The invitation is the game's own: you accept it yourself.

The button is off, with the reason in its tooltip, when your level does not fit, no place for your roles is free, the
leader is offline or declined you less than 10 minutes ago, or you have 3 requests waiting.

## Create a group

| Field | What to choose |
|---|---|
| **Activity** | dungeon, raid, quest, PvP or other, then the instance: type a few letters to shorten the list. For PvP there is also a menu of the battlegrounds |
| **Your role** | one or more that your class can take |
| **Size** | chosen by itself: 5, 10, 20, 40, or **Flex** without role rules |
| **Levels** | the activity's, which you can narrow; for a dungeon you can raise the highest up to 60 |
| **Playstyle**, **Note** | optional |
| **Also list privately in the game's Group Finder** | see [below](#the-games-group-finder) |

The roles the group looks for follow by themselves, less your own and those of your party:

| Size | Tanks | Healers | Damage |
|---|---|---|---|
| 5 | 1 | 1 | 3 |
| 10 | 2 | 2 | 6 |
| 20 | 2 | 4 | 14 |
| 40 | 4 | 8 | 28 |

A battleground group wants no tank: 2 healers and 8 damage for 10 players, 4 and 16 for 20, 8 and 32 for 40.

- You have one listed group for each character. In a party, only its leader can list it.
- **No experience**: a character far above a dungeon gets none there. Accord warns about it and never stops you.

## Your group and its requests

Below the summary of your group are the requests: name, role, level, class, item level, message.

- **Accept** asks which role you take them as and for an optional message; **Send** accepts and **invites the player**.
  **Shift** and click invites at once.
- **Decline** works the same way.
- If the game refuses the invitation, nothing was sent and the player is not told they were accepted. Try again out of
  combat, or invite from the game's own menu.
- **Edit** changes levels, note, size and places. Another activity replaces the listing, after a warning.
- **Delist** takes the group off the list; whoever was waiting is told.

A group closes by itself when it is full, after 4 hours, when you log out and when you give away the lead. Accord never
accepts anybody by itself, and never turns a party into a raid.

## The game's Group Finder

With **Also list privately in the game's Group Finder**, one click puts the same dungeon or raid in the game's own
finder as a **private** group. Your guild sees it there, and so do **your friends outside the guild**.

- Accord never lists a group publicly, and never lists anything without your click.
- It takes the listing away when you delist or replace your group. When the group closes by itself, a notice asks you
  to.
- Who asks to join from there is handled in the game's own window.
- If your game does not allow private listings, the choice is not there.

## Notices

| Notice | Who gets it |
|---|---|
| *Bob wants to join as healer: …*, with **Open** | the leader |
| *Ann accepted you: …*, *Ann declined: …* | the player who asked |
| *New group for you: …*: a new group that fits your level and roles, at most once every 5 minutes | everybody |
| *You no longer lead the group: your listing is closed.* | the old leader |
| *Your queue for Warsong Gulch is ready…*: Accord only tells you, and never accepts or leaves a queue | you |

They wait in combat, in instances and in your [[quiet hours|Action-Center#quiet-hours]]. **Stop these notices** (the
struck bell) switches off that kind; [[Settings|Settings#notifications]] turns it on again.

## What is shared

A listed group goes to the guild and disappears 10 minutes after it ends. A request and its answer go only between the
leader and the player who asked.
