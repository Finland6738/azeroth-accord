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
