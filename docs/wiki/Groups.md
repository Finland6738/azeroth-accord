# Groups

*Italiano: [[Gruppi|Groups-it]]*

> **New in `v0.18.0`**: the group finder is now as simple as the game's own *Looking For Group*. Nothing on this page has been checked in the real game; in particular the invitation sent by the addon, also inside an instance.

The **Groups** tab is a group finder **for your guild only**: a leader lists a group, guild members ask to join with a role, the leader accepts and invites them. Open it with the **Groups** icon of the rail (the finder's eye) or with `/accord groups`. Nobody outside the guild sees a group, and only members who use the addon take part.

The **Groups** icon of the rail has the pages **Group finder** and, from `v0.13.0`, [**Rallies**](Events#pvp-and-world-rallies).

## One page in two halves

- **On the left, the groups of your guild**, with the filters on top.
- **On the right, *Create group*.** Once your group is listed, this half shrinks to a short summary of your group, and the **join requests** take the space below it.

In a narrow window (inside the guild window, for example) the two halves are two tabs, **Find** and **My group**; the second shows how many requests are waiting.

## Finding a group

On top, three **role buttons**: **Tank**, **Healer** and **Damage** (a shield, a medical bag, crossed swords, filled when on). They do two things at once: they show only the groups with a free place for one of your roles, and they set the role you ask to join as. Until you choose, they follow the roles you saved in the game's Group Finder, else those of your class. All three are there whatever your class, but you can only ask to join with a role your class can take.

The filters:

- the chips *All*, *Dungeon*, *Raid*, *Quest* and *PvP*. Groups of the other kinds (*Elite, Farming, Professions, Help, Other*) show with *All*;
- **Fits my level** (a person with a check), on by default: switch it off to see the groups of every level band;
- the search box at the top: activity, leader and note.

The chips, *Fits my level* and the roles are saved on your computer.

Each group is one dense row:

- the **activity** and its **level band** (*17–26*);
- the **leader**, in their class colour and with the name written;
- the **places**: one icon per place, **filled** when taken and **empty** when free, grouped by role. A raid of 20 or 40 shows a number per role (*Healer 3/8*); a **Flex** group shows a count (*4/10*) and *Any role*;
- the **playstyle**, if the leader chose one (*Relaxed*, *Learning*, *Competitive*);
- how long ago it was listed;
- **Request to join**, or where your request stands.

Hover a row for the leader's note and, when you are in that party, its members with class and level. A group that closes stays in the list, grey, for 10 minutes. The newest groups come first.

When the list is empty the page says why: no groups at all (with a **Create group** button), none for your filters (with **Show all**), or none for your level.

## Asking to join

**Request to join** opens a small box under the row:

- the **role**, already chosen from the buttons on top; you can pick another free role your class can take (in a Flex group, any of them);
- an optional **message** (60 characters);
- **Send** (or Enter); Esc closes the box.

The request goes **by whisper to the leader only**: nobody else knows you asked. The row then says *Requested as tank, waiting* (with **Withdraw**), then *Accepted* or *Declined*, with the leader's message if they wrote one. The invitation is the game's own: you accept it yourself.

The button is switched off, with the reason in its tooltip, when:

- your level is outside the group's band;
- there is no free place for a role your class can take;
- the group is one of your own account;
- the leader is offline;
- the leader declined you less than 10 minutes ago;
- you already have 3 requests waiting.

The leader's addon checks every request again (level, role, free place, the wait), and answers by itself with the reason if something is wrong.

## Creating a group

On the right half, on one screen:

1. **Activity**: a category (*Dungeon, Raid, Quest, PvP, Other*), then the instance with its level band (those for your level first), or for the others a few words (a quest, a zone, a battleground...).
2. **Your role**: one of those your class can take.
3. **I lead**: you receive the requests and send the invitations. It is on when you are alone or lead your party.
4. **Size**: chosen by itself. A dungeon gets **5**, a raid its own size (**10**, **20** or **40**), anything else 5; you may pick 5, 10, 20, 40 or **Flex**. The roles it looks for follow by themselves, from these templates, less your own role and the party already with you:

   | Size | Tanks | Healers | Damage |
   |---|---|---|---|
   | 5 | 1 | 1 | 3 |
   | 10 | 2 | 2 | 6 |
   | 20 | 2 | 4 | 14 |
   | 40 | 4 | 8 | 28 |

   For example, a healer who creates a 5-player dungeon group looks for *1 tank, 3 damage* without choosing anything. **Flex** goes from 2 players up to the instance's size and has **no role rules**: any role may ask.
5. **Levels**: the activity's band, which you can narrow.
6. **Playstyle**, optional.
7. **Note**, optional. A counter shows the room left (a listing has to stay small so that every member's addon can read it).
8. **Also list privately in the game's Group Finder** (below).

Press **Create**. You have one listed group per character. In a low window the form moves block by block (the mouse wheel, or *More below* / *Back to top*); the **Create** button stays at the bottom and says why when it is switched off.

### When you do not lead

In a party you do not lead, *I lead* is off. If your leader uses Accord, the button becomes **Ask the leader to list it**: the leader gets a notice and sees your proposal with **Review** and **Dismiss**, and lists the group with their own click. If the leader does not use Accord, only they can list the group.

## Your group and its requests

Once your group is listed, the right half shows on top a **summary** of it: the activity, the players, the places by role as filled or empty icons (the members' class and level in the tooltip), **Edit** and **Delist**.

Below it, the **join requests**, newest first: the name in its class colour, the role, the level, the class, the message and how long ago. The number of requests also shows on the page and in the [[Action Center|Action-Center]].

- **Accept** opens a box for an optional message; **Send** marks the request accepted and **invites the player** to your party. The invitation goes out only on that click (Enter does not invite). A click with **Shift** invites at once, without the box.
- **Decline** opens the same box; **Send** declines, with your message if you wrote one. Shift-click declines at once.
- A player still on an older Accord gets the answer without the message (the box says so).

The addon never accepts anybody by itself and never invites without your click. Only the leader of the party or raid can invite, and the addon never converts a party into a raid for you (*Convert your party to a raid first*).

**Edit** opens the form again, filled in: you can change the levels, the note, the size and move a free place from one role to another. Choosing another activity replaces the listing, after a warning that says how many requests will close. **Delist** takes the group off the list.

A group also closes by itself when it is full, after 4 hours, when you log out (a `/reload` does not close it) and when you give the lead of the party to someone else (you get a notice). A full group stays in view, with **Create another**, until it leaves the list.

## Also in the game's Group Finder

If the game lets a group be listed **privately**, *Create group* has the choice **Also list privately in the game's Group Finder**, and your group's summary has the button to add or remove it. One click of yours puts the same dungeon or raid in the game's own Group Finder as a **private group**: your guild sees it there, and so do **your friends outside the guild** (the tooltip says so). The addon:

- never lists a group **publicly**, never writes a title, a comment or a playstyle there, and never lists anything without your click;
- offers it only to the leader (or a player alone), outside combat, for a dungeon or raid the game's finder knows;
- removes it in the same click that delists your guild group or replaces it. When the guild group closes by itself, a notice asks you to remove it;
- if the game ever shows the group as public, asks you to remove it and does not offer it again on that version of the game.

Players who ask to join from the game's Group Finder are handled in the game's own window. If the game does not allow private listings, the choice is not there. Whether WoW Forever allows them has not been checked in the game yet.

## Notices

These come as an on-screen box at the bottom left and a chat line, and stay in the history of [[Notices|Action-Center]]. Each one works with no Accord window open:

| Notice | To whom | Example |
|---|---|---|
| A request | the leader | *Bob wants to join as healer: "can stay two hours"*, with **Open**, which shows the requests |
| The answer | the player who asked | *Ann accepted you: "meet at the gate"*, or *Ann declined: "we need more damage"*, or the reason the leader's addon gave (level, role, wait, no free place) |
| **New group for you** | everyone, **on by default** | *New group for you: The Deadmines (Ann)*: only for a **new** group that fits your level and has a free place for one of your roles, never when a group changes, at most once every 5 minutes |
| A proposal | the party leader | *Ann proposes to list your group: The Deadmines* |
| The lead lost | the old leader | *You no longer lead the group: your listing is closed.* |
| The game's finder | the leader | a reminder to remove the private listing of a group that closed |

**To stop a kind of notice**, click the button with the struck bell (*Stop these notices*) on the box itself, or on its row of the *Notices* page: the ones of that kind still waiting go too. [[Settings|Settings]], card **Notifications**, has a switch for each kind to turn it on again.

Like every notice, these wait during combat, in instances and in your quiet hours. In the first minutes after you log in they come out together at the end of the login window.

## Members on an older Accord

A member who has not updated yet still sees your group as a simple listing, with the places by role (a Flex group splits its free places between the roles for them), and can still ask to join; your answer reaches them without your message. Their own groups show on your page too.

## What is shared

A group you list is sent to the guild and disappears 10 minutes after it ends; it is not kept in backups or exports. A request and its answer go only between the leader and the player who asked, and are kept on the two computers until the group closes. See [[Privacy and Data|Privacy-and-Data]].
