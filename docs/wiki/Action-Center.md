# Action Center

> **New in `v0.9.0`**. Nothing on this page has been checked in the real game.

The **Action Center** is one list of the things that **wait for you**: you do not have to look through every view to find them. Open it with the **Home** icon, the first one of the rail of the Accord panel (it is the first page of Home), or with `/accord inbox`.

It keeps nothing of its own and decides nothing for you. Every line is read from the view it belongs to: **click it** to open that view and act there, or use its [quick action](#quick-actions). When the thing is done, the line is gone.

## What is listed

| Line | Who sees it | A click opens | It goes away when |
|---|---|---|---|
| *Bank request: …* and *Deliver: …* | officers and the Guild Master | the **Inbox** of the [Guild Bank](Guild-Bank), on that request | the request is decided, delivered, cancelled or expires |
| *Waiting for an officer: …* and *Approved: …* | you, for your own requests | the **Inbox** of the Bank, on your own requests | the request is closed |
| *You asked … to craft …* (up to `v0.12.0`) | you, after **Request craft** | that member's recipe list | you press **Done**, or after 7 days |
| *… ordered 2 × …* *(from `v0.13.0`)* | the crafter of a [craft order](Professions-and-Recipes) | the order in **Orders** | the crafter accepts or declines, or the order closes |
| *… has your … ready* and *Confirm the delivery of …* *(from `v0.13.0`)* | the buyer when it is ready; whoever still has to confirm | the order in **Orders** | the delivery is confirmed or the order closes |
| *Your order was declined: …* and *Your order expired: …* *(from `v0.13.0`)* | the buyer, once | the order in **Orders** | you press **Done** |
| *Open your … window once* *(from `v0.15.0`)* | you, for each of your main professions whose recipes Accord has never read | the game's profession window, when the game allows it | you open that profession window once, or press **Done** |
| *3 promotions to do in the game* (also demotions, removals and notes) | officers and the Guild Master | the **Queue** page of **Officers** (*Open work*, [Guild Roster](Guild-Roster)) | nothing of that kind is left in the queue |
| *… is back (away until …)* | officers and the Guild Master, from the return day to three days after | the **Inactive** page | three days after the return |
| *Your absence ends on …* | you, within three days of the end | the **Absence** card of [Settings](Settings) | after the return |
| *… wants to join as …* | you, as the leader of a [group](Groups) | your group's requests, on the right half of the Groups page | you accept or decline, or the group closes |
| *Answer: …* *(from `v1.0.0`)* | everybody, for an official [event](Events) of the next 7 days that you have not answered | the card of the event | you answer, or the event is over |
| *Confirm the attendance: …* *(from `v1.0.0`)* | officers and the Guild Master, after an official event | the **Attendance** page of **Officers** ([Events](Events#attendance-and-warnings-officers)) | an officer confirms it |
| *The repeat … ends soon* *(from `v1.0.0`)* | whoever makes official events, two weeks before the last day of a repeat | **Templates and repeats**, with **Go on** | the repeat goes on or ends |
| *PvP rally: …* and *World rally: …* *(from `v0.10.0`)* | everybody, while the [rally](Events) is open | the **Rallies** page of Events | the rally ends or is closed |
| *Vote: …* *(from `v0.14.0`)* | everybody who has not voted an open [poll](Polls) | the poll in **Polls** | you vote, or the poll closes |
| *Trial of … ended on …: decide* and *… left the guild during the trial* *(from `v0.12.0`)* | officers and the Guild Master, from the end day | the **Trials** page of **Officers** (*Recruitment*, [Guild Roster](Guild-Roster)), on that trial | an officer closes or extends the trial |
| *Welcome checklist: 2 of 4 done* *(from `v0.12.0`)* | you, as a new member | the [welcome checklist](#welcome-checklist), on top of the same page | every item is done, you press **Dismiss**, or 30 days after you joined |
| *Guild applications waiting for an answer: 2* *(next version)* | officers and the Guild Master, while applications wait | the **Applications** page of the Officers destination ([Guild applications](Guild-Applications)) | no application waits any more |
| *3 members still use the old version of Accord* *(from `v0.25.0`)* | officers and the Guild Master, while guildmates are heard on the old sync protocol in this session; the names are in the line, and one notice comes when the first of them are heard (again only when more are) | the Action Center itself: tell them to update | they update (their next message uses the new protocol) |
| *Set up Accord for your guild* | officers and the Guild Master, while the guild is not set up | the next of the three setup pages you have not opened: **Officers → Public profile**, **Season** (where the season roster comes from), **Settings → Community** | you have opened them, another officer has published the profile and chosen the roster source, or you press **Done** |

An officer who asks the bank for something sees the request twice: to decide it, and as their own reminder.

A craft request is only a whisper that you send yourself (see [[Professions and Recipes|Professions-and-Recipes]]): the crafter is not told by the addon. The line is **your own reminder**, kept on your computer and never sent to anybody, at most 20 of them. It is also kept if you decide not to send the whisper: press **Done** to remove it. From `v0.13.0` **Request craft** places an [[order|Professions-and-Recipes]] that the crafter sees, and no new reminder of this kind is kept.

## Quick actions

> **New in the next version**. Nothing of it has been checked in the real game.

Some lines have a button that does one thing from the list, without opening the page. It is **the same action as on its page**, with the same rules about who may do it; clicking anywhere else on the line still opens the page.

| Line | Button | Asks to confirm | No button when |
|---|---|---|---|
| *… wants to join as …* | **Accept**: invites the player, **without a message** (open the line to write one) | yes | they asked several roles that are free (you choose on the page) or none is free, or they are on your [private blacklist](Personal) |
| *Bank request: …* | **Approve** (officers) | no, as on the page | it is a request of your own account (the four-eyes rule; the Guild Master is not held to it) |
| *Deliver: …* | **Fulfilled** (officers) | yes | the same |
| *Vote: …* | **Open poll** | no | you vote on the poll's page |
| An order that is new, to hand over or to confirm | **Accept**, **Handed over** or **Received** | yes | the order is closed (it has **Done**) |
| An auction of yours that ended with a bid; an auction you won | **Sold to …**, **Deal done** | yes | nobody bid, or you are waiting for the winner |

- A button that asks to confirm turns into **Confirm**: press it again. The mouse on it says what you are confirming. Opening a line, changing the filter or leaving the page takes the question back.
- After the action the line changes or goes away. A second click right away does nothing, so a double click cannot act on the next line.
- If the action is refused (for example, somebody else was faster), a chat line says why.
- In a narrow column a long button shows its icon only; the mouse on it says its name.

## Welcome checklist

> **New in `v0.12.0`**. Nothing of it has been checked in the real game.

If you have just joined the guild, a **Welcome** card appears on top of the Action Center and a chat line tells you about it. It lists up to four things to do; each one **ticks itself** when done, and stays ticked. Click an item to go where you can do it.

| Item | Done when | Not listed when | A click opens |
|---|---|---|---|
| *Read the guild info and rules* | you have read both pages of the [handbook](Guild-Handbook) (or the one that exists) | the guild has written neither | the first page you have not read |
| *Choose your main* | you picked your main, or your account has one character | | the **Main character** card of [Settings](Settings) |
| *Add your Discord name* | your Discord name is saved (or the game gives it) | | the **Contacts** card of Settings |
| *Declare for the season* | your account is in the [season roster](Season-Roster), also as *Not sure yet* (with FDCP: one of your characters is in its pool) | no season is open, or FDCP is the source and is not loaded | the Season view, or FDCP |

- **Who gets it**: a character that joined **after** Accord already saw the guild. The addon knows this when it saw your character change guild, or when the game's guild log shows you joined in the last 14 days (not yet checked that the game offers that log to addons). Whoever was already in the guild when it started using Accord does not get it, and neither does an alt of an account already in the guild. The card can take a few minutes to appear, until your computer has received the guild's data.
- **Dismiss** closes it for good on that character. It also goes away by itself 30 days after you joined, and from the next login once everything is done.
- `/accord welcome` opens the list at any time, for anyone.
- It stays **on your computer**: nothing is sent, and officers do not see what you have ticked.

## Order and colours

Each line has the icon of the module it comes from, and before it a mark for its urgency:

- **Now** (a red circle with `!`): somebody is waiting for you right now, or it expires within a day, such as a request to join your [[group|Groups]];
- **To do** (a triangle in the accent colour): it is your turn;
- **Reminder** (no mark): you are waiting for others, or it is just worth remembering.

The most urgent come first; among equals, what has been waiting longest. The number on the page (and on a closed category that hides it) counts the lines that are **Now** or **To do**, and the tooltip of the addon in the AddOn Compartment says *Action Center: N to do*.

The chips on top show **All** lines or those of one kind. A kind has a chip only while something of it waits, with its **number** (*Bank 3*), the most first; the chip you have chosen stays even when it empties, so the list does not change under you. A long name is cut and shown whole when you hover over the chip. When the chips do not fit in the window, the last ones go behind a chip **More** that opens a menu with them; the chosen chip always stays in view. When one kind has more than 50 lines, a last line says *and N more*; the list holds at most 200. With nothing to show it says *Nothing waits for you.*

## Notices

> **New in `v0.9.0`**. Nothing of the notices has been checked in the real game; in particular, which sounds the game offers.

The second page of the Action Center, **Notices**, is the history of what the addon told you, the newest first. The name of the page shows how many you have **not read**: *Notices (3)*.

- A notice is read when you **click** it (it also opens the view it is about) or with **Mark all read**. Nothing is marked read by itself.
- The chips show **All** notices or only the **Unread** ones. **Clear** empties the history: click it, then click again within 8 seconds.
- The history keeps at most 200 notices and 30 days, on your computer, one history per guild. It shows the notices of this character and those for your whole account.
- *muted* marks a notice you switched off: it was not shown in chat or on screen, but it is kept here.

| Notice | Who gets it | Shown by default |
|---|---|---|
| *New bank request from …* | officers and the Guild Master | a chat line and an on-screen box |
| *Your bank request (…) was approved / rejected / fulfilled* | you, for your own requests | a chat line and an on-screen box |
| *… is back (away until …)* | officers and the Guild Master | here only |
| *You received … likes* (the number, never who) | you | here only |
| *… wants to join as …*, with the message *(from `v0.18.0`)* | the leader of a [group](Groups) | a chat line and an on-screen box with **Open** |
| *… accepted you* / *… declined*, with the leader's message | the player who asked | a chat line and an on-screen box |
| *New group for you: …* | you, for a new group that fits your level and roles | a chat line and an on-screen box |
| *… proposes to list your group* and *You no longer lead the group* *(from `v0.18.0`)* | the party leader; the old leader | a chat line and an on-screen box |
| *… calls a PvP rally at …* (or a world rally) *(from `v0.10.0`)* | everybody but the caller | a chat line |
| *Trial of … ended on …: decide* *(from `v0.12.0`)* | officers and the Guild Master, once per trial on its end day | a chat line |
| A new [craft order](Professions-and-Recipes) for you; a step on your order; an order delivered *(from `v0.13.0`)* | the crafter; the buyer; both | a chat line and an on-screen box |
| A [guild goal](Guild-Bank) reached *(from `v0.13.0`)* | everybody, once per goal | a chat line |
| A new [announcement](Announcements); a new [poll](Polls) and the results of one you voted; a [note that came with a like](Kudos) *(from `v0.14.0`)* | everybody; everybody and who voted; the person liked | a chat line |
| Somebody wants your [board post](Professions-and-Recipes); the other side confirmed the deal; your post expired *(from `v0.15.0`)* | the author; the other side; the author | a chat line and an on-screen box |
| A new bid on your [auction](Professions-and-Recipes); somebody bid more than you; you won; your auction ended *(from `v0.15.0`)* | the seller; who was outbid; the winner; the seller | a chat line and an on-screen box |
| *Azeroth Accord vX.Y.Z is available: update it from CurseForge* *(from `v0.15.0`)* | everybody, once per version | a chat line and an on-screen box |
| *Before the pull: lowest durability 24%; …* *(from `v1.0.0`)*, see [Personal](Personal) | you alone, at a ready check in a guild raid, only when there is something to look at | a chat line |

### Chat, screen or sound

In [[Settings|Settings]], card **Notifications**, each kind of notice has its own choice of:

- **Chat line**: one line starting with `Accord:`. Notices that arrive together are printed together, three lines at most and *and N more*.
- **On-screen notice**: a box at the bottom left of the screen, above the chat, for 6 seconds by default (see [below](#on-screen-notices)). From `v0.15.0` it is on by default for the bank, the craft orders, the board, the auctions, the groups and new versions; the update switches it on once also if you already played (a notice you had silenced completely, or a groups box you had switched off, stays as you left it).
- **Sound**: a sound of the game, at most one every 10 seconds. It is off by default.

The two switches for new requests and for decisions are the same as before, with the same default (on). With all three outputs off, the notices only go to the history.

### On-screen notices

> **New look and place** after `v0.16.0`. Nothing of it has been checked in the real game.

A dark box with a bright **orange border** and a glow that pulses when it arrives. On the left the **icon** of what it is about (a group, the bank, a craft order, an auction, the board, an announcement, a poll, a kudos…), then the name of the section and the text.

- **View**, or a click on the box, opens its page. The **✕** or a right click closes it. A rare sighting also has its **Share** button.
- It stays 6 seconds, and **as long as the mouse is on it**. *(next version)* [[Settings]] lets you choose 4, 6 or 10 seconds, or until you close it.
- Up to **three** are on screen, one above the other; three more wait, and the ones beyond are summed up in one box, *N more notices*.
- **Move them**: drag a box where you want. The place is saved for all your characters; in the upper half of the screen the boxes pile downwards.
- In [[Settings|Settings]], card **Notifications**: **Show an example notice** brings one out for 20 seconds, to try the place, and **Reset position** puts them back at the bottom left.
- With *Animations* off the box does not pulse; with *Neon effects* off it has no glow.
- After this update **restart the game** once, or the new icons do not show.

### No floods

- The first time the addon runs in a guild, what is already there is not announced.
- In the first minutes after you log in, notices of one kind are grouped (*5 new bank requests*) and shown once, when that time ends (at most 5 minutes after the login).
- More than 20 notices of one kind in a minute become one.
- After 30 notices in one session the others only go to the history, and one line says *More notices in /accord inbox*.

## New versions

> **New in `v0.15.0`**. Nothing of it has been checked in the real game.

An addon cannot reach the internet, so Accord learns from the guild that a newer version exists: when **two accounts of the guild** run a higher one than yours (or a guild message comes from a newer protocol), one notice tells you to **update it from CurseForge**, once per version (the toast and chat line). If you have not updated, the notice you already read goes back to **unread** at every login, without a new toast, until you update.

**A coordinated update** *(from `v0.25.0`)*: when a release changes the sync protocol, as `v0.25.0` does, the old and the new version exchange no data, so **the whole guild must update together**. The new version sends a short signal on the old channel (no data, at most every 30 minutes), and an older Accord answers it with its usual notice that a newer version is used in your guild. Officers on the new version see who is still on the old one (the line above). There are no links. Development copies do not count. Switch it off with *Notify me of new versions* in [[Settings|Settings]].

## What is new after an update

After you update Accord, a **window** opens once with what is new (before `v1.0.0` it was a notice in chat and a toast). It shows the news of the release you installed, up to five pieces on a page, and one page for each release you skipped (the last three at most), with the arrows and the dots at the bottom. Esc or the cross closes it. A piece that talks about a page of Accord has an icon that opens that page. It waits for a quiet moment like the notices do: not in combat, in an instance, a battleground or an arena, nor in your quiet hours, and not over the Accord window, another Accord dialog, or a game window such as the map, the mail, a trade, a merchant, the bank or a conversation. If something is in the way it tries again every few seconds and, after ten tries, leaves it for the next login. It needs a guild, and a new installation does not get it. Switch it off with *Tell me what is new after an update* in [[Settings|Settings]]: then nothing opens by itself, and you can still read the news on the **Info** page of Settings, where the icon of the megaphone opens the window again.

![The news window after an update: the logo faded behind the text, the news of a release with the way to the release before (design preview)](../specs/mockups/previews/news-window.webp)

Nothing of the news window has been checked in the real game yet.

## Quiet hours

> **New in `v0.9.0`**. Nothing of the quiet hours has been checked in the real game.

A notice **waits** instead of showing in chat, on screen or with a sound:

- while you are **in combat**, always;
- while you are in a **dungeon, raid, battleground, arena or scenario**: the switch *Also in dungeons, raids and battlegrounds*, on by default, which works also with the quiet hours off;
- during your **quiet hours**: the switch *Quiet hours*, **off by default**, with *From* and *To* (23:00 and 8:00 if you do not change them), in the time of your computer. *From* 23:00 *To* 8:00 means from 23:00 to 7:59.

Set them in [[Settings|Settings]], card **Notifications**. The history of the **Notices** page has every notice at once, also while it waits.

When nothing holds them any more, the waiting notices come out **once, in the order they arrived**: 3 seconds after combat, 5 seconds after leaving the instance, within a minute of the end of the quiet hours. They come together: three chat lines at most and *and N more*, one on-screen box and one sound at most. A notice you have read meanwhile, one that is no longer true, or one that waited more than 12 hours stays in the history only. So do the waiting notices if you reload the interface or log out.

## Summary at login

> **New in `v0.9.0`**. Nothing of the summary at login has been checked in the real game.

A few seconds after you **log in** (not after a `/reload`), the addon says what changed **since your last session** in this guild:

| Line | What it counts | A click opens |
|---|---|---|
| *2 new members: …* | who joined, with up to three names | the Roster |
| *1 member left: …* | who is no longer in the guild | the Roster |
| *3 things wait for you* | the **Now** and **To do** lines of the Inbox | the Inbox |
| *You received 2 likes* | **the number only, never who gave them** | Reputation |
| *Bank: +120g, 14 movements* | the change of the guild's gold and the new entries of the bank logs you may see | the Bank |
| *5 unread notices* | the notices you have not read | the **Notices** page |
| *3 things wait in Personal* | the cooldowns ready, the mail about to expire and the reminders due of your characters (**the number only**); it appears **only beside another line**, never alone | the **To-do** page |

A line is there only when it is not zero. **When nothing changed there is nothing**: no chat line, no card, no sound. Things that were already waiting at your last session do not bring up the summary by themselves; they are counted when something is new.

- The lines are on the card **Since your last session** at the top of the Inbox page. Click one to open its view. **Close** takes the card away; otherwise it stays until your next login.
- One chat line sums them up with numbers only: *Accord: since your last session: 2 new members, 2 likes. /accord inbox*. It waits during combat, in instances and in your quiet hours. To switch it off: [[Settings|Settings]], card **Notifications**, *Summary at login*.
- What guild members did while you were away reaches your computer over the first minutes: the card is completed for about two and a half minutes after the login. If there was nothing to say at first, the chat line comes at the end of that time. What arrives later is not in the summary.
- With more than 50 members joined and left together, or after more than 90 days away, the roster lines give numbers without names.
- The first time in a guild there is no summary: the addon only remembers how things are.
