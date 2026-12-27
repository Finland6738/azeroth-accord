# Action Center

One list of the things that **wait for you**, so you do not have to look through every page. It is the first page of
**Home**; `/accord inbox` opens it too.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

It decides nothing for you. Every line is read from the page it belongs to: **click it** to go there, or use its
[button](#quick-actions). When the thing is done, the line is gone.

## At a glance

| Mark | What it means |
|---|---|
| **Now**: a red circle with `!` | somebody is waiting for you, or it expires within a day |
| **To do**: a triangle in the accent colour | it is your turn |
| **Reminder**: no mark | you are waiting for others, or it is worth remembering |

- The most urgent come first; among equals, what has waited longest.
- The number on the page counts *Now* and *To do*.
- The chips on top show one kind at a time (*Bank 3*, *Groups 1*); a kind has a chip only while something of it waits.
- With nothing to show it says *Nothing waits for you.*

## What is listed

### For everybody

| Line | It goes away when |
|---|---|
| *Waiting for an officer: …*, *Approved: …*: your [bank requests](Guild-Bank) | the request is closed |
| *… ordered 2 × …*: a [craft order](Professions-and-Recipes#craft-orders) for you | you accept or decline, or the order closes |
| *… has your … ready*, *Confirm the delivery of …* | the delivery is confirmed |
| *Your order was declined: …*, *Your order expired: …* | you press **Done** |
| *Open your … window once*: a profession whose recipes Accord has never read | you open it, or press **Done** |
| *… wants to join as …*: a request to your [group](Groups) | you answer, or the group closes |
| *Answer: …*: an official [event](Events) of the next 7 days | you answer, or the event is over |
| *PvP rally: …*, *World rally: …* | the [rally](Events#pvp-and-world-rallies) ends |
| *Vote: …*: an open [poll](Polls) | you vote, or the poll closes |
| *Your absence ends on …*, within three days of the end | after the return |
| *Welcome checklist: 2 of 4 done*, for a new member | see [below](#welcome-checklist) |

### For officers and the Guild Master

| Line | It goes away when |
|---|---|
| *Bank request: …*, *Deliver: …* | the request is decided, delivered, cancelled or expires |
| *3 promotions to do in the game* (also demotions, removals, notes) | nothing of that kind is left in the [queue](Guild-Roster#cleanup-review-and-queue) |
| *… is back (away until …)* | three days after the return |
| *Confirm the attendance: …* | an officer [confirms it](Events#attendance-and-warnings-officers) |
| *The repeat … ends soon*, two weeks before (for who makes official events) | the repeat goes on or ends |
| *Trial of … ended on …: decide*, *… left the guild during the trial* | an officer closes or extends the [trial](Guild-Roster#trials-officers-only) |
| *Guild applications waiting for an answer: 2* | no [application](Guild-Applications) waits |
| *3 members still use the old version of Accord*, with their names | they update. They exchange nothing with the current version |
| *Set up Accord for your guild* | you opened the three setup pages, another officer set them up, or you press **Done** |

An officer who asks the bank for something sees the request twice: to decide it, and as their own reminder.

## Quick actions

Some lines have a button that does one thing from the list. It is **the same action as on its page**, with the same
rules about who may do it.

| Line | Button | Asks to confirm |
|---|---|---|
| *… wants to join as …* | **Accept**: invites the player, without a message | yes |
| *Bank request: …* | **Approve** | no |
| *Deliver: …* | **Fulfilled** | yes |
| *Vote: …* | **Open poll**: you vote on its page | no |
| An order that is new, to hand over or to confirm | **Accept**, **Handed over** or **Received** | yes |
| An auction that ended with a bid, or that you won | **Sold to …**, **Deal done** | yes |

- A button that asks to confirm turns into **Confirm**: press it again. A second click right away does nothing, so a
  double click cannot act on the next line.
- There is no button when you have to choose something first (a player who offers several roles), when the player is on
  your [[private blacklist|Personal#blacklist]], or when the bank request is your own (the Guild Master may decide
  theirs).
- If somebody else was faster, a chat line says why the action was refused.

## Welcome checklist

If you have just joined the guild, a **Welcome** card lists up to four things to do. Each one ticks itself when it is
done.

| Item | Done when |
|---|---|
| *Read the guild info and rules* | you have read both pages of the [handbook](Guild-Handbook), if the guild wrote them |
| *Choose your main* | you picked your main, or your account has one character |
| *Add your Discord name* | it is saved, or the game gives it |
| *Declare for the season* | you are in the [season roster](Season-Roster), also as *Not sure yet*. Only while a season is open |

- **Who gets it**: a character that joined after Accord already saw the guild. An alt of an account already in the guild
  does not. The card can take a few minutes to appear.
- **Dismiss** closes it for good on that character. It also goes away 30 days after you joined.
- `/accord welcome` opens the list at any time, for anyone.
- It stays on your computer: officers do not see what you have ticked.

## Notices

The page **Notices** is the history of what Accord told you, the newest first, with the number you have **not read**:
*Notices (3)*.

- A notice is read when you **click** it, which also opens the page it is about, or with **Mark all read**.
- The history keeps 200 notices and 30 days, on your computer. **Clear** empties it: click, then click again.
- *muted* marks a kind you switched off: it was not shown, but it is kept here.

| You are told about | Who |
|---|---|
| a new bank request, a returned absence, an application, a trial that ended | officers |
| a decision on your bank request; the likes you received (the number, never who) | you |
| a request to join your group, the answer to yours, a new group that fits you | leaders and players |
| a new event, a change to one you signed up for, your place in it, its start in 30 minutes | everybody |
| a rally, an announcement, a poll and its results, a guild goal reached | everybody |
| your craft orders, board posts and auctions | the people involved |
| [before the pull](Personal#before-the-pull): low durability or missing consumables at a ready check in a guild raid | you alone |
| a newer version of Accord | everybody, once for each version |

### Chat, screen or sound

In [[Settings|Settings#notifications]] each kind of notice has its own choice:

- **Chat line**: one line starting with `Accord:`. Notices that arrive together are printed together, three lines at
  most and *and N more*.
- **On-screen notice**: the box described below. On by default for the bank, orders, board, auctions, groups and new
  versions.
- **Sound**: a sound of the game, at most one every 10 seconds. Off by default.

### On-screen notices

A dark box with an orange border at the bottom left of the screen, with the icon of what it is about.

- **View**, or a click on the box, opens its page. The cross or a right click closes it.
- It stays 6 seconds (or as long as you chose in the Settings), and as long as the mouse is on it.
- Up to **three** are on screen and three more wait; the others are summed up as *N more notices*.
- **Drag** a box to move them all. *Settings → Notifications* has **Show an example notice** and **Reset position**.

### No floods

- The first time Accord runs in a guild, what is already there is not announced.
- In the first minutes after you log in, notices of one kind are grouped: *5 new bank requests*.
- More than 20 notices of one kind in a minute become one. After 30 notices in one session, the others go to the history
  only.

## Quiet hours

A notice **waits** instead of showing or sounding:

| When | Switch |
|---|---|
| you are in combat | always |
| you are in a dungeon, raid, battleground, arena or scenario | *Also in dungeons, raids and battlegrounds*: on by default |
| during your quiet hours | *Quiet hours*: off by default, 23:00 to 8:00 in your computer's time if you do not change them |

When nothing holds them any more, the waiting notices come out once, together. One you have read meanwhile, one that is
no longer true, or one that waited more than 12 hours stays in the history only.

## Summary at login

A few seconds after you **log in** (not after a `/reload`), the card **Since your last session** says what changed:
members who joined or left, things that wait for you, likes received, the bank's gold and movements, unread notices.
Click a line to open its page; **Close** takes the card away.

- **When nothing changed there is nothing**: no card, no line, no sound.
- One chat line sums it up: *Accord: since your last session: 2 new members, 2 likes.* Switch it off with *Summary at
  login* in the Settings.
- What the others did while you were away reaches your computer over the first minutes: the card is completed for about
  two and a half minutes.

## New versions

An addon cannot reach the internet. Accord learns from the guild that a newer version exists: when **two accounts** run
a higher one than yours, one notice tells you to update. It is shown once for each version. *Notify me of new versions*
in the Settings switches it off.

## What is new after an update

After an update a **window** opens once with the news of the release you installed, and one page for each release you
skipped, the last three at most. An icon beside a piece of news opens the page it talks about. **Esc** or the cross
closes it.

It waits for a quiet moment: never in combat, in an instance or over another window. A new installation does not get it.
*Tell me what is new after an update* in the Settings switches it off; the news stay on the
[[Info page|Settings#what-is-new]].

![The news window after an update: the logo faded behind the text, the news of a release with the way to the release before](../specs/mockups/previews/news-window.webp)

*Design preview, not a screenshot.*
