# M32: guild events, what to try in the game

Behind the switch `schedule`, which is off in every version until M32.7. Nothing here can be tried before the guild is on the new sync engine (M31.4). Each step of [M32](../roadmap/M32-guild-events.md) adds its part.

## 1. The page *Schedule* and the card (M32.4)

One character is enough for this part. There is no button to create an event yet, so one is made by hand. **It is a real one**: who has a version with the switch off does not see it, and it is cancelled at the end.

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
