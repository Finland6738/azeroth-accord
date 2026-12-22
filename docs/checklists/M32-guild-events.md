# M32: guild events, what to try in the game

The switch `schedule` is **on** in the build of M32.7b, which is on `main` and goes out with `v1.0.0`. Nothing here can be tried before the guild is on the new sync engine (M31.4, on `main`). Each step of [M32](../roadmap/M32-guild-events.md) added its part. **The game check comes after `v1.0.0`** (owner, 2026-12-22): nothing below has been tried in the game. Parts 1 to 9 were written with the switch off; with a build of M32.7b you do not need the `/run` line of part 1 that turns it on, only the lines that make or cancel a test event. Parts 10 and 11 are the release: [SPEC-30 §14](../specs/SPEC-30-guild-events.md#14-acceptance).

**The order.** First **two accounts** (A an officer, B a member, each with an alt): part 10, with parts 1 to 9 as the detail of each step. Then **the guild**: part 11 over a week. A part that needs more people than two says so at its top (5, 6, 7 and 9). The owner has one account: those parts need a guildmate.

**Where each point of [SPEC-30 §14](../specs/SPEC-30-guild-events.md#14-acceptance) is tried:**

| §14 | Point | Two accounts | The guild |
|---|---|---|---|
| 1 | An officer publishes; a member sees it within 30 seconds, a later login within a minute | part 10 row 1, parts 1, 2, 4 | part 11 row 1 |
| 2 | One line for a member, whatever they change | part 10 row 2, part 1 rows 5 to 8 | part 11 row 2 |
| 3 | Two members take the last place: *Reserve 1* on both screens | part 10 row 3, part 3 | part 11 row 2 |
| 4 | A member finds no way to create official events, change another's run, open Attendance and Warnings | part 10 rows 4 and 7, part 2 row 1 | |
| 5 | Two officers change one event: both texts in *To review* | part 10 row 5 | |
| 6 | An event cancelled while a player was away | part 10 row 6, part 4 row 5 | |
| 7 | Attendance confirmed after a raid, corrected the day after | part 10 row 17, part 5 | part 11 row 4 |
| 8 | A warning gives 1 on every character, taken back 0, no reason for a member | part 10 row 18, part 6 | part 11 row 5 |
| 9 | An evening with 40 sign-ups: no slow frame, the traffic of §6.4 | part 10 row 9, part 5 row 14 | part 11 row 7 |
| 10 | A client of the version before M32 still gets everything else | part 10 row 10 | |

The other parts: the month, invitations and raid groups (9), the Raid-Helper paste (8), templates and repeats (7), the notices (4), the line-up (3).

## 1. The page *Schedule* and the card (M32.4)

One character is enough for this part. Part 2 has the button to create an event; here one is made by hand. **It is a real one**: who has a version with the switch off does not see it, and it is cancelled at the end.

**Switch it on, for this session only** (a `/reload` puts it off again):

```
/run AzerothAccord.Features.schedule=true AzerothAccord.Shell:Refresh()
```

**Make an event, tomorrow, five places:**

```
/run local A=AzerothAccord A.GuildEvents:Create("m",{n="Test run",c="dungeon",i=289,l=120,m=5,s=(math.floor(A.Calendar.RealmNow()/3600)+26)*3600})
```

| | Do | Look at |
|---|---|---|
| 1 | `/accord schedule` | *Schedule* is the first page of *Events*, with the calendar icon; one row *Test run*, *Member run*, *0/5*, *No answer yet*, *Open*; the time is the realm's |
| 2 | Click each title of the table, then *Official*, *Past*, *Only mine*, and write *test* in the search | the row goes and comes back; an empty page says why |
| 3 | Rest the mouse on the row | the tooltip says kind, place, time, organiser, places, your answer, state |
| 4 | Click the row | the card: at the left the event, at the right *Nobody has signed up yet*, below your character and role already chosen |
| 5 | *Coming*, *Save* | *You have a place*, one name under its role, *1/5*; Save goes grey |
| 6 | *Late*, a note, *Save* | the clock beside your name, and the note under *Late* |
| 7 | *Not coming*, *Save*, then *Coming*, *Save* | *Withdrawn*, then a place again; never two lines of yours |
| 8 | If you have another character in the guild on this account, choose it in *You come with* | *You answered with X. Change to Y?* and the button *Change* |
| 9 | *All events* | *Your next event* on top, with its button *Open* |
| 10 | Make the window small, then open Accord in the guild window | fewer columns; in the card *Event* and *Sign-ups* take turns, and nothing of the form is cut |
| 11 | Your language, and the themes Aurora and Accord | no text cut, every colour readable |

**Cancel it at the end** (the card then says so):

```
/run local G=AzerothAccord.GuildEvents for _,x in ipairs(G:Events()) do if x.event.n=="Test run" then G:Cancel(x.key,"Test") end end
```

## 2. Creating, changing, cancelling (M32.5)

Same switch as in part 1. **They are real events**: cancel or delete them at the end. With an officer's character everything below is there; with a member's only *Create event* (a run), and on a run of the member's own the icons.

| | Do | Look at |
|---|---|---|
| 1 | Open *Schedule* | at the end of the row of the filters: *Create event* (and, for an officer, an icon before it: *Who creates events*) |
| 2 | *Create event* | the form: *What*, *When*, *Who*, and at the foot *Cancel* and *Publish*; the day is tomorrow, the start 20:30 |
| 3 | Write a title and press *Publish* | the card of the new event opens and says *Event published.* |
| 4 | *Create event*, press *Publish* with no title | the reason is under the title; nothing is made |
| 5 | Choose *Raid*, an instance, then *Dungeon* | places and level come with the instance; what you wrote by hand stays |
| 6 | A start in ten minutes | *too soon*, and the button *Make the group* |
| 7 | Tab through the boxes, Enter in a box of one line | the order is the page's; Enter publishes |
| 8 | Make the window small, then open Accord in the guild window | the three cards stand one under the other, nothing is cut |
| 9 | On the card: *Edit event*, change the title, *Save* | the card shows the change |
| 10 | *Edit event*, start one hour later, *Save* | the players who signed up are asked if it is still good |
| 11 | *Edit event*, a day 4 days after the first one | the reason says to duplicate it |
| 12 | *Duplicate* | a new form a week later; *Publish* makes a second event, with nobody signed up |
| 13 | *Close sign-ups*, then *Open sign-ups again* | the state *Closed*, then *Open* again; no question |
| 14 | On a run of yours, *Make the group* | the form of the group finder, with the instance and the level; nothing is published |
| 15 | *Cancel event*, write a reason, confirm | the card says *Cancelled* with the reason; with a second account the other player reads it |
| 16 | *Delete event* on an event nobody signed up for | a question first; then the list says *Event deleted.* |
| 17 | The same icon on an event with a sign-up | off, with the reason under the mouse: cancel it instead |
| 18 | *Who creates events* (officers): choose *Raid lead*, *Save*; a *Raid lead* player on a second account | that player has *Create event* with the type *Official* |
| 19 | The themes Aurora and Accord, your language | no text cut, every colour readable |

**At the end**: cancel what is left (*Cancel event*), as in part 1.

## 3. The line-up (M32.6)

Same switch as in part 1. It needs an official event with some sign-ups; alone, add members by hand. **Saving sends the line-up to the guild**: cancel the event at the end.

| | Do | Look at |
|---|---|---|
| 1 | On the card of an official event, *Line-up* (at the right of *All events*) | who is not placed at the left, the groups in the middle, the roles at the right, the buttons at the foot |
| 2 | **Drag a name** from the left onto a free place, then from one group to another, then back to the left | the name follows the mouse and lands where you let it go; outside of the groups nothing happens |
| 3 | Drag a name onto somebody in another group | they change places |
| 4 | Click a name, then a place | the same without dragging; the foot says that a place is awaited |
| 5 | Right click on a name | the menu: groups with their count, *Reserve*, *Out of the line-up*, the roles of the class |
| 6 | In the field *Name and group* write the beginning of a name and a number, press Enter; then Tab with two names that begin the same | what Enter will do is written beside it; the field is ready for the next name |
| 7 | The same with a member who did not sign up | the mark *added by hand* |
| 8 | *Fill by role* | who said that they come has a place; nobody who had one moved |
| 9 | *Undo*, *Empty the line-up*, *Back to the saved line-up* (the two icons) | each one can be undone |
| 10 | `/reload` before saving, switch on again, open the event | the card says how many changes are not saved; they are still there |
| 11 | *Save line-up* | *Line-up saved.*; the card shows *Your place: group ...* |
| 12 | With a member's character, or a second account | *Line-up* is there only after the save, and nothing can be moved |
| 13 | A second officer saves another line-up while you move names | the foot says so; the first *Save line-up* does not save, the second one does |
| 14 | A guild with FDCP as the source: an official raid | no line-up of Accord; FDCP's night of that day on an officer's computer; the card says what FDCP does not see and who was excused |
| 15 | Accord in the guild window | *Players*, *Groups*, *Roles* take turns, nothing is cut |
| 16 | The themes Aurora and Accord, your language | no text cut, every colour readable |

**At the end**: cancel the event, as in part 1.

## 4. The notices, the rows of the Action Center and the old page (M32.7a)

Same switch as in part 1, on a guild that is on the new engine, with two accounts (one officer), the second one playing. **They are real events**: cancel them at the end. Nothing is sent for a notice: the second account sees the event, never the notice of the first.

| | Do | Look at |
|---|---|---|
| 1 | The officer publishes an official event; the second account is online | one line in chat and a toast: *New event: ...*; a click opens its card |
| 2 | The same on a login after days away, with three events made meanwhile | one line, *3 new guild events*; its click opens the list |
| 3 | `/reload`, and log in with another character of the same account | nothing is said again |
| 4 | The second account signs up; the officer moves the start one hour later | *The time changed: ..., now ...* once; after *Save* on the card ("still good") nothing |
| 5 | The officer cancels it with a reason | *Event cancelled: ... . <reason>*; not to a player who did not sign up |
| 6 | Event for two places, three sign-ups; one with a place withdraws | the first on the reserve gets *You have a place: ...* |
| 7 | The officer saves a line-up | *Your place in ...: group 2*; moved to the reserve: *You are on the reserve of ...* |
| 8 | An official raid with FDCP as the source | the notice says the place by the order of the sign-ups and that FDCP chooses; never a group |
| 9 | Quiet hours on (Settings), then an event | no line until the hours end; then one |
| 10 | In a fight or at a boss, an event is published | nothing until the fight is over; no slow frame |
| 11 | An event that starts in 25 minutes, with a place | once *X starts in N min* |
| 12 | Each kind switched off in *Settings, Notices* | the entry is in *Notices* and says nothing |
| 13 | *Action Center* with an official event of the next days and no answer | a row *Answer: ...*; the click opens the card; the answer makes it go |
| 14 | Write in *Create event* and click a notice | a question *Open ...?*; *Keep writing* changes nothing; *Open* leaves the form |
| 15 | Move names in a line-up, do not save, click a notice of another event | the card opens; *Line-up* shows the unsaved changes again |
| 16 | `/accord events`, the old link of a rally's notice, *What I share* | *Schedule*; no dead link; the new row, not *Event roles and answers* |
| 17 | A guild still on the old engine (the switch is on, but the new engine is not) | no guild events at all, neither the new ones nor the old page; the page *Events* of the game calendar is gone in every case (part 10, row 12) |

**At the end**: cancel what is left, as in part 1.

## 5. The attendance (M32.8)

Same switch as in part 1, on a guild that is on the new engine, with an officer, a second officer if there is one, and a member. **The attendance that you confirm is a real one**, kept for 180 days among the officers: use an event of a real evening.

**First, the measure B-O of [SPEC-29](../specs/SPEC-29-sync-engine.md): does `OFFICER` reach officers only?** Do it before anything is confirmed. It needs three characters online on three clients: an officer who sends, another officer, and a **member** whose rank may not read the officers' chat.

| | Do | Look at |
|---|---|---|
| 1 | On the member and on the second officer: `/run local f=CreateFrame("Frame") C_ChatInfo.RegisterAddonMessagePrefix("ACCBO") f:RegisterEvent("CHAT_MSG_ADDON") f:SetScript("OnEvent",function(_,_,p,t,d) if p=="ACCBO" then print("B-O",d,t) end end)` | nothing yet |
| 2 | On the first officer: `/run C_ChatInfo.SendAddonMessage("ACCBO","test","OFFICER")` | the second officer sees *B-O OFFICER test*; **the member sees nothing** |
| 3 | The same from the member | nobody sees it, or the game says that it cannot be sent |

If the member sees it, **stop here**: the attendance must not be used, and SPEC-29 ENG-R3 says what changes. Two minutes; the lines go with a `/reload`.

| | Do | Look at |
|---|---|---|
| 1 | *Officers*, category *Members* | *Attendance*, with its icon, after *Timeline*; not there for a member, nor for a rank that was only chosen for the events |
| 2 | During a real raid of an official event, **outside of a fight**: *Read my raid* | the question says how many of the players with a place it found; compare it with the raid. *Leave the list* changes nothing |
| 3 | The same **inside the instance**, and once right after a boss | the same numbers. If it says *Names that the game does not show now*, write how many and where |
| 4 | *Use it* | present, late, *stood in* for who had no place, *did not come* with the warning sign for who is missing. A player who came with another character is one row |
| 5 | Rest the mouse on the five icons and on a name | the name and the meaning of each; answer, place, why |
| 6 | Click other icons, the same icon twice; then *Drop your changes* | the count beside changes; twice: the player is out; then all as before |
| 7 | In *Name and number*: the beginning of a name and 5, Enter | what Enter will do is written beside it, the row is marked, the field is ready for the next name |
| 8 | *Confirm the attendance* | *Confirmed*; the second officer sees it within a minute, with *Confirmed by ...* |
| 9 | The member: *Schedule*, the card, the *Action Center*, `/accord debug` | no word of the attendance; *Over* for the event; `eventlog 0` or no such line |
| 10 | The day after, from the second officer: change one player and confirm | the change on both, with the name of the second one |
| 11 | *Players*, a click on the headers, *Export* | the numbers of the evenings; the box with names and numbers |
| 12 | An official raid with FDCP as the source | the place is the one of FDCP's night; FDCP's own attendance and credits are as before |
| 13 | The guild window (narrow), the themes, your language | nothing cut, the icons not over the names |
| 14 | An evening with 40 names | no slow frame at a click |

## 6. The warnings and their number (M32.9)

Same switch as in part 1, on a guild that is on the new engine. **Two accounts**: one an officer, the other a member (SPEC-30 §14, points 7 and 8). The owner has one account: this part needs a guildmate. **A warning is about a real person**: give it to the second account's own character, with a text that says it is a test, and take it back at the end. Do part 5 first (the measure B-O and an attendance confirmed after a raid, then corrected the day after: point 7).

| | Do | Look at |
|---|---|---|
| 1 | The officer: *Officers*, category *Members* | *Warnings*, with the triangle, after *Attendance*; the member does not have it, nor a rank that was only chosen for the events |
| 2 | The member: *Roster*, the button of the columns | a column *Warnings* to switch on, off at first; switched on, empty for everybody |
| 3 | The officer: the member's card, *Give a warning* | the form inside the page, the member chosen, *No warning in the register for this player.* |
| 4 | Choose *Other*, no event, write *Test of the warnings, please ignore*; *Give the warning* once | the button says *Confirm*; nothing is written yet |
| 5 | *Confirm* | *Warning given.*; the register has it under *Counting (1)* with *Counts until* in 90 days |
| 6 | The member, within a minute (both online) | a notice *An officer gave you a warning...*; a click opens the own card: *Warnings: 1*, *Other*, the date, the text, *Counts until*; **no officer's name anywhere** |
| 7 | The member: an alt of the same account, its card | *Warnings: 1* also there (the alt must be linked as in *Characters of the same account*) |
| 8 | Another member's client, if there is one: the member's card | *Warnings: 1* and nothing else: no text, no event, no officer |
| 9 | The member: `/accord debug`, *Settings*, *What I share* | counts only; *Warnings you received, kept only on this computer: 1*; nothing of the attendance |
| 10 | The officer: the row, *Take it back* without a reason | *Write why: up to 100 letters.* |
| 11 | A reason, *Take it back*, *Confirm* | *Taken back. It no longer counts.*; the row under *Taken back (1)* with who and why |
| 12 | The member | a notice *A warning you had was taken back.*; the card says *Warnings: 0* and *Taken back*; **the reason is not there** |
| 13 | The officer logs out and in, then waits ten minutes on the page | no *The number and the register do not agree* |
| 14 | The guild window (narrow), the themes, your language | nothing cut; no card beside in the narrow window |

## 7. Templates and repeats (M32.10)

Same switch as in part 1, on a guild that is on the new engine. **One account is enough** for points 1 to 9; points 10 and 11 need a second computer of the guild (a guildmate's), and the summer time needs a realm whose clock changes during the repeat (or a repeat that runs over the change). It takes **two weeks** of a real repeat: write the day of each look.

| | Do | Look at |
|---|---|---|
| 1 | An officer: *Events* | *Templates and repeats* last in the menu, with the repeat icon; a member does not have it |
| 2 | *New repeat* | the form on this page: *First day*, *How often*, *Shown*, *Last day* (8 weeks later); the line under the times says *Every <weekday>, <time>* |
| 3 | Title *Raid night test*, first day tomorrow, 20:30, every week, shown 14 days ahead; *Save* | *Saved.*; the row with *Every <weekday>, 20:30* and the last day |
| 4 | *Schedule* | two evenings (tomorrow and a week later), official, with the tooltip *Repeat: Every ...*; `/accord debug`: *1 repeat(s) with 2 evening(s) worked out* |
| 5 | The card of the second evening: *Edit event*, start 21:00, *Save* | only that evening moved; the first still 20:30 |
| 6 | Back on *Templates and repeats*: the row, *Edit*, a new title | the first evening has it, the changed one keeps its own; the first day and *How often* cannot be changed (*they stay*) |
| 7 | The card of the first evening | no *Delete*; *Cancel event* says *this evening only*; *Save as template* opens the form of a template, *Save* goes back to the card |
| 8 | A new event: *From a template* | the template's content, the day still to choose |
| 9 | Every day for two weeks: *Schedule* | a new evening appears 14 days before its day, the past ones stay ten days, never two of one day; the realm's 20:30 also after a change of summer time |
| 10 | The guildmate's computer, the same days | the same evenings with the same times; also after the officer did not log in for a few days |
| 11 | The guildmate signs up for an evening; the officer: *End the repeat*, *Confirm* | *The repeat ends today.*; the guildmate reads that evening as cancelled; the evenings nobody answered are gone |
| 12 | A repeat whose last day is within two weeks | a row in the Action Center *The repeat ... ends soon*; *Go on* on its row: a new repeat from the next evening, and the row goes |
| 13 | The guild window (narrow), the themes, your language | nothing cut; the icons of each row have their tooltip |

## 8. The paste of Raid-Helper (M32.11)

Same switch as in part 1, on a guild that is on the new engine, as an officer. **Nobody has tried a real export yet** ([SPEC-10 R16](../specs/SPEC-10-risks-open-questions.md)): Raid-Helper's own field names are not in its public text. A guildmate's computer is needed for points 6 and 7.

| | Do | Look at |
|---|---|---|
| 1 | Open an event of the guild's Raid-Helper in a browser (`raid-helper.xyz/api/v4/events/<id>`), copy all; *Schedule* | the icon *Import from Raid-Helper* at the end of the filters' row, for officers only |
| 2 | The icon, paste with Ctrl+V, *Check* | the title, the date and time (the realm's clock), *Members matched: n*, the names not matched; *Make the event* enabled |
| 3 | A text that is not an export (any other text); an export cut in the middle | the red line says that it is not a Raid-Helper export; nothing else changes |
| 4 | A name not matched: choose it, write a character, the link icon | *<name> matched and remembered.*, the count goes up; after a `/reload` and a new paste it is matched at once |
| 5 | *Make the event* | the form of a new official event with the export's title and time and the line *n sign-ups from Discord go with the event*; say where, *Publish* | 
| 6 | The card of the new event, on the guildmate's computer | *From Discord (n)* with every answer (coming, late, tentative, reserve, not coming); the guildmate's own line says *From Discord: ... Answer here to confirm.* |
| 7 | The guildmate answers *Coming* | they leave *From Discord* and are among the sign-ups; the others stay |
| 8 | The officer: *Line-up* | the Discord people are *Not placed* with their roles; *Fill by role* places who said coming or late; a placed one says *From Discord* |
| 9 | The game's calendar (`C` key) | nothing was written there; no invitation was sent |
| 10 | The role of someone in the export: a tank class with no role, a name with `#0000`, two sign-ups of one account | the role of the class, the name matched, the account counted once |
| 11 | An export with more than 60 matched members | the preview says how many were left out; the first (who come) are kept |

## 9. The month, inviting the line-up, the raid groups (M32.12a)

Same switch as in part 1, as an officer with a group of friends who are guild members (five are enough, ten better: they must be **online** and not in a fight). **Nothing here is written to the guild**; the game's group is real, so use friends who agreed. The questions are the ones that the dump cannot answer: whether the game lets an addon call `C_PartyInfo.InviteUnit`, `C_PartyInfo.ConvertToRaid`, `SetRaidSubgroup` and `SwapRaidSubgroup` from a click, and whether the raid keeps the order of its list while the moves go.

| | Do | Look at |
|---|---|---|
| 1 | *Schedule*, the choice *Month* next to *List* | the month with this day's number in the accent colour, weeks from Monday; each event one line (mark, time, title) in its day; the realm's times |
| 2 | The arrows, *Today*; *Official*, *Member runs*, *Only mine*, the search | the month changes; the filters count; *Upcoming* and *Past* are gone; last week's evening is there; the foot says how many events the month has |
| 3 | A day with more events than lines | *+n more*; its menu lists every one; a click opens the card, and *All events* comes back to the month |
| 4 | The guild window (narrow), your language, the themes | only the number of events in each day; nothing cut; a click on a day opens its event |
| 5 | The card of an official event with sign-ups: *Line-up*, *Fill by role* (do not save) | the two new icons at the foot, before *Empty the line-up*, with their tooltips; a member's computer does not show them |
| 6 | Alone, with six or more online players in the groups: *Invite the line-up* | **does the game invite from the button?** *4 invited.* and *Press again for the other n…*; the four get the invitation; or *The game did not let Accord do it.* (then these buttons go out of the page, [SPEC-30 §5](../specs/SPEC-30-guild-events.md)) |
| 7 | They accept; *Invite the line-up* again | **does the group become a raid?** *The group is now a raid.*, the others are invited, the ones in the group are counted (*n already in your group*); nobody is invited twice |
| 8 | One player offline in the groups; then in combat; then a member of the group as leader | *Offline: <name>.*, nothing for them; *Not in combat.*; *Only the leader of the group can invite.* |
| 9 | In the raid, the players spread on purpose in other groups: *Set the raid groups* | **does the game move them from the button?** *n moved, m already right.*; the raid frame shows the line-up's groups; a second click says *Everybody is in the right group.* |
| 10 | A full group in the way (five who are not in the line-up in its group 1): the button | the players of the line-up come in by a swap with the ones in the way; **the order of the list does not change the result** (look at the raid list after) |
| 11 | A player of the line-up who is not in the raid; you as an assistant; you as a plain member | *Not in the raid: <name>.*; an assistant moves; a member: *Only the leader or an assistant can move players.* |
| 12 | `/accord debug`, the APIs of the group | `group.ConvertToRaid`, `group.SetRaidSubgroup`, `group.SwapRaidSubgroup` and `group.UnitIsGroupAssistant`: *available* or *missing*; a blocked call is counted in the last refusal |

## 10. The release, an evening with two accounts (M32.7b)

A build of M32.7b (the switch is on by itself), on a guild that is on the new engine, two accounts: **A** an officer, **B** a member, each with an alt. Two computers, or one after the other where it says *later*. `/accord debug` open on both for rows 9 and 10. **They are real events**: cancel them at the end. The numbers are the points of [SPEC-30 §14](../specs/SPEC-30-guild-events.md#14-acceptance).

| | Do | Look at |
|---|---|---|
| 1 | §14.1. A publishes an official event; B is online. Then B logs out, A publishes a second one, B logs in | B sees the first within 30 seconds, the second within a minute of the login; the notices of part 4 |
| 2 | §14.2. B signs up with the alt that is not logged in, changes *Coming* into *Late*, withdraws, signs up again | one line on the card, at the end of the order; the same on A's screen |
| 3 | §14.3. An event with one place left: A (as a player) and B take it at the same time | one has the place, the other is *Reserve 1*, the same on both screens |
| 4 | §14.4. B looks for a way to create an official event, to change A's run, to open *Attendance* and *Warnings* | none: no button, no page, no command |
| 5 | §14.5. A and a second officer (or A on two computers, one after the other offline) change the same event | both texts in *To review* |
| 6 | §14.6. A cancels an event while B is logged out; B logs in | still cancelled, with the reason; a notice |
| 7 | B, *Templates and repeats* and the officers' pages | not there for a member |
| 8 | A, *Import from Raid-Helper* with a real export (part 8) | the form of a new official event; *From Discord* on the card |
| 9 | §14.9. An event with as many sign-ups as the two accounts can make, the line-up page open, *Fill by role* | no slow frame (`/accord debug Performance`); the traffic of [SPEC-30 §6.4](../specs/SPEC-30-guild-events.md) in `/accord debug` |
| 10 | §14.10. B with the version before M32 (or before M32.7b), A with this one | B gets the roster, the bank and the rest; nothing of the events; no Lua error on either |
| 11 | `/accord events`, `/accord schedule`, `/accord help` | both open *Schedule*; the help has `/accord schedule` and no line for `/accord events` |
| 12 | The *Raid* destination (if its tab is shown), the side menu, the search box: *Events* | no page *Events* there; the search finds *Schedule*; an old link (the last page remembered) opens *Schedule* |
| 13 | *What I share* on B | a row for the guild events with the own sign-ups; no row *Event roles and answers* |
| 14 | The Action Center on B with an official event of the next days not answered | a row *Answer: ...*; no row *Answer in the game calendar* |
| 15 | The notice of a new rally (Groups, Rallies) | its click opens the page *Rallies* |
| 16 | The game's own calendar | Accord wrote nothing there and asks nothing of it |
| 17 | §14.7. After a real raid, A: *Read my raid*, *Use it*, *Confirm the attendance*; the day after A changes one player and confirms again (part 5, the measure B-O first) | B sees none of it; a second officer sees both versions with the name of who confirmed |
| 18 | §14.8. A gives B's main a warning and takes it back (part 6) | 1 on the member card of B's main and of B's alt, then 0; B finds no reason or officer name anywhere in the addon |
| 19 | The month, *Invite the line-up* and *Set the raid groups* with the two accounts and any friends (part 9) | the questions of part 9 about what the game lets an addon do |
| 20 | The wiki pages [Events](../wiki/Events.md) and [Raid-Helper](../wiki/Raid-Helper.md), read once from the top | nothing on them that the game does differently; every difference is an issue |

**At the end**: cancel what is left, as in part 1.

## 11. The release, a week with the guild (M32.7b)

After part 10, with the guild on a build of M32.7b. Officers note what they see; members tell them.

| | Do | Look at |
|---|---|---|
| 1 | The week's raids are made in *Schedule* (or as a repeat, part 7), not in the game calendar | every member who logs in sees them; nobody asks where the old page went (or the wiki page [Events](../wiki/Events.md) answers it) |
| 2 | Members sign up from the notice and the card, with alts and roles | the places are the same on every screen; the reserve moves up when somebody withdraws |
| 3 | The organiser saves a line-up, invites it and sets the groups (part 9) | everybody sees their place; the notices *Your place* |
| 4 | §14.7. After each raid an officer confirms the attendance, and corrects it the day after | the numbers in the table for each player; nothing of it on a member's computer |
| 5 | §14.8. One warning given and taken back | 1 on the member card of every character of that player, then 0; no member finds a reason |
| 6 | With FDCP as the source of the raid | FDCP's line-up and credits as before; the card tells the officers that FDCP does not see the sign-ups |
| 7 | At the end of the week, `/accord debug` of an officer and of a member | no error; the traffic of the events inside SPEC-30 §6.4; no slow frame reported |
| 8 | Anything that was easier on the old page | written down for the owner: an issue each |
