# M32: guild events, what to try in the game

Behind the switch `schedule`, which is off in every version until M32.7. Nothing here can be tried before the guild is on the new sync engine (M31.4). Each step of [M32](../roadmap/M32-guild-events.md) adds its part. Switch the page on for the session as in part 1.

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
| 17 | Without the switch (the owner's guild until the release) | the page *Events* of Raid, its row in the Action Center and `/accord events` work as before |

**At the end**: cancel what is left, as in part 1.
