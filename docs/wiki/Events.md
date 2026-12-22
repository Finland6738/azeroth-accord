# Events

> **New in `v1.0.0`**, which needs the new sync engine ([[Two versions|Two-Versions]]): no earlier version has it. Nothing on this page has been checked in the real game yet. What follows describes how it should work. In the versions up to `v0.30.0` the guild's events were on the game calendar.

The guild's events live **inside Accord**: an officer or a member publishes an event, everybody with Accord sees it, signs up with a character and a role, and sees their place. Nothing is written into the game calendar, and nothing has to be read from it: the events, the sign-ups and the line-ups travel with the guild's other data.

Open them with the **Events** icon of the rail (the calendar): **Schedule** is its first page. `/accord schedule` opens it, and so does `/accord events`. On the old engine, before the whole guild has changed over, there are no guild events at all.

## Two kinds of event

| | Official event | Member run |
|---|---|---|
| Who makes it | officers, the Guild Master and the ranks the officers chose | every member (officers may set a rank from which) |
| Who changes or cancels it | the same people | its maker; an officer may correct or cancel it |
| Line-up | the same people | its maker |
| How many | at most 60 not over yet | 3 for each player, not over yet |
| In the list | a shield and *Official* | a group and *Member run* |

## Schedule

A table of the events, sortable by every column: type, event, where, when, organiser, signed up, your answer, state. The filters: *All, Official, Member runs*; *Upcoming, Past* (the past ten days); *Only mine* (what you answered or made); the search box finds a title, a place or an organiser. On top, **Your next event**: the first one you come to, or wait for on the reserve.

- **List | Month**: *Month* shows the same events in a calendar of the month, weeks from Monday, one line for each event in its day, *+n more* when a day is full. The arrows move a month, *Today* comes back.
- **Create event** is at the end of the filters' row. Officers also have the choice of the ranks that may make official events.
- **Import from Raid-Helper** (officers): see [[Raid-Helper events|Raid-Helper]].
- Every time is the **realm's time**, the same for the whole guild ([[Interface tour|Interface-Tour]]).
- While the guild's data are still arriving after a login, the page says *Loading the guild's events*, not *Nothing planned*.

## The card of an event

A click on a row opens its card. On the left what it is: title, activity, where, when, how long, when the sign-ups close, the places and the places for each role, from which level and rank, the description, and up to three pages of the [[guild handbook|Guild-Handbook]] (the raid and loot rules, written once there). On the right the sign-ups by role, with class colour and specialisation, then *Late*, *Tentative*, *Reserve* in its order, *Not coming* and *Does not count*, each line with the note or the reason in words.

### Your answer

At the bottom, always in the same place: **You come with** (any character of your WoW account, logged in or not), **As** (the role), a **note**, the five answers and **Save**.

| Answer | Means | Counts for a place |
|---|---|---|
| **Coming** | | yes |
| **Late** | coming, the time in the note | yes |
| **Tentative** | you do not know yet | no |
| **Reserve** | only if needed: the organiser chooses | after all the others |
| **Not coming** | | no |

- Character and role are **chosen for you**: your season declaration's MS1, the MS2 when the places of the first role are taken and those of the second are not, else your class's first specialisation. You can change both.
- **The order of the sign-ups gives the places**: who signs up first has a place, then the reserve, in order. When somebody withdraws, the first on the reserve moves up.
- A line under the answers says what *Save* will do when it is not plain: no place is free, so the reserve; the sign-ups are closed, so the end of the reserve; your level or rank is not reached, so the sign-up is saved and does not count.
- **You can always say that you will not come**, also after the closing. Who had signed up and says *Not coming* shows as *Withdrawn*, with the time.
- If the organiser moves the event, the card asks *The time changed: is it still good?*: your sign-up counts until you change it.
- The note is read by the whole guild; the field says so.

### For who may change the event

Icons over the card: **Edit**, **Duplicate** (the same event a week later, without the sign-ups), **Close sign-ups** and **Open sign-ups again**, **Make the group** (a member run: opens the [[group finder|Groups]] with the activity filled in), **Cancel** (with a reason the people who signed up read) and **Delete** (only without sign-ups). Each icon says what it does, or why it is off; what cannot be taken back asks first. An event can move earlier, or at most 3 days later: for another week, duplicate it.

## Creating an event

**Create event** opens the form in place of the list, with three cards:

- **What**: title (up to 48 characters), type (official or member run, for who may make both), activity (raid, dungeon, PvP, quests, other), where (an instance of the game, or a text), handbook pages, description (up to 700 characters).
- **When**: the day and the start in realm time (from 30 minutes to 60 days ahead), how long (30 minutes to 8 hours), when the sign-ups close (at the start, or 1 to 72 hours before).
- **Who**: places (2 to 40, or no limit), places for each role (an official raid begins with the guild's target composition), from which level and rank, and what happens when it is full (*Reserve list* or *Close*).

What you typed stays when the guild's data change or a save is refused; a refusal is written next to its field. Nothing is sent before **Publish**. A start in less than 30 minutes is refused: the form offers the group finder instead.

## Line-up

**Line-up**, on the card, opens the line-up page for who makes it, and for everybody once one is saved. Your own place is at the top of the card (*Your place: group 2*, *Reserve*).

- Up to **8 groups of 5** and the reserve (for a member run also *Not taken*). On the left who is not placed, in the order of the sign-ups; for officers also *No answer* (the season members who did not answer an official event) and *Away that day*. On the right the roles that are short, and who could fill one with their MS2.
- **Four ways to place somebody**: click the name, then the place; right-click for a menu; drag; or type the beginning of a name and a group number in the field and press Enter.
- **Fill by role** places, in the order of the sign-ups, who said *Coming* or *Late*: each role up to its number first, tanks and healers spread over the groups, and moves nobody who is placed.
- The page works **on your computer until Save line-up**: one save is one message to the guild. What is not saved stays after a `/reload`; *Undo* takes one step back.
- At the foot, for who makes it: **Invite the line-up** (who is online, from a click, never in combat) and **Set the raid groups** (for the raid's leader or an assistant). Whether the game lets an addon do these has not been checked on WoW Forever: a refusal is said in words.
- **With FDCP as the guild's source for the raid**, the line-up of an official raid is FDCP's, as before: Accord writes none, and shows FDCP's night where FDCP gives it. FDCP does not see the sign-ups of Accord: the card of an official raid says so to the officers and lists who was excused.

## Notices and the Action Center

All of them are worked out on your computer from the guild's data: nothing is sent for a notice. They follow the quiet hours and the silence during a boss, and each one has its own switch in *Settings → Notices*.

- **New guild event**: an official event for everybody, a member run only when one of your characters fits its level and rank. Several at once are one line.
- **Event changed**: the time moved, or it was cancelled (with the reason), if you had signed up.
- **Your place**: you have a place now, your group in the line-up changed, or you are on the reserve.
- **Starts soon**: 30 minutes before the start, if you have a place.
- **Warned**: see below.

In the [[Action Center|Action-Center]]: an official event of the next 7 days that you have not answered; for officers, an attendance to confirm; for who makes official events, a repeat that ends soon. A click opens the card, and never loses what you are writing: a form with something written asks first.

## Templates and repeats

The page **Templates and repeats** (for who makes official events) keeps forms to use again:

- A **template** is an event without its day; a new event can start **From a template**, and the card of an official event has **Save as template**. At most 20 in the guild.
- A **repeat** is an event every week or every two, from a first day to a last day (at most 26 weeks), shown 7 to 21 days ahead. Every computer works out the same evenings by itself, also over a change of summer time, so the next raid shows even if no officer logged in for a week. One evening can be changed or cancelled alone. Two weeks before the last day the Action Center asks whether to **go on**.

## Attendance and warnings (officers)

Officers have two pages under **Officers → Members**. Members never see them, and nothing of them reaches a member's computer.

- **Attendance**: after an official event, *Read my raid* proposes who was present, late, stood in, excused or did not come; an officer confirms it, and may correct it later. A table for each player and two exports.
- **Warnings**: an officer gives a warning with a reason, or takes it back. The number of warnings of a player, over all their characters, is on their member card and in a Roster column; the warned player reads it on their own card and gets a notice, never the reason.

## Raid-Helper events from Discord

Officers paste the export of a Raid-Helper event: it makes an **official event** of Accord, and the sign-ups of Discord show as *From Discord* until each player answers in Accord. See [[Raid-Helper events|Raid-Helper]].

## PvP and world rallies

A **rally** is a quick call to the guild: "PvP at the crossroads in 15 minutes". Open the **Rallies** page of **Groups**: a sentence at the top says what it is for, the card **Call a rally** has the form and the card **Rallies now** the rallies held (side by side in a wide window, one under the other in a narrow one).

- **The form**: every field has its label and a tooltip. **Type** is **PvP** (a fight against the other faction, in a battleground or out in the world) or **World** (a world boss, an invasion or another event); a line under it says what the chosen one means. **Starts**: *Now*, *In 15 min*, *In 30 min*, *In 1 h*, *In 2 h*; **Duration**: *15 min*, *30 min*, *1 h*, *2 h*. A **preview** line shows what you will call; **Call a rally** stays off until the meeting point is written (its tooltip says why), and Enter in the meeting point calls it.
- **No rally?** The card says so, with what to do: be the first and call one.

- **Calling one**: choose **PvP** or **World**, write the **meeting point in words** (at most 60 characters), choose when it starts (now to 2 hours) and how long it lasts (15 minutes to 2 hours), and press **Call a rally**. Any member with the addon may call one. You have **one open rally** at a time (a new one closes the older) and can call **at most 4 in an hour**.
- **Changing it**: only the caller can, with **Change** (the start stays within 2 hours of the first call) and **Close**. Officers cannot change or remove somebody else's rally.
- **Answering**: choose the rally and press **Coming** or **Not coming**. Everybody who has Accord sees who answered what. You can change your mind.
- **It ends by itself**: at its end time it shows as ended on every client, and 10 minutes later it is removed with its answers. Nobody has to do anything.
- **Notice**: a new rally gives a chat line (the [[Action Center|Action-Center]] lets you change that, and keeps one line per open rally). Notices follow the quiet hours.
- Logging in later, you receive the open rallies of the callers who are online; who answered arrives when you open the Rallies page. A rally whose caller is offline cannot be sent to you.

**No position is ever shared.** Accord does not read where your character is and sends no coordinates and no map: the meeting point is only the text the caller writes. During a boss fight a rally or an answer waits until the fight is over.

## What is shared

- An **event**, your **sign-ups** and a saved **line-up** reach the whole guild with the other guild data, and are listed in *What I share*. An event and its records go 10 days after its day. A sign-up is sent only because you pressed *Save*.
- **Attendance** and **warnings** with their reasons stay on the officers' computers. A warning gives every member's computer a mark that names the character, never the reason or the event; the saved file of a member keeps which officer signed it and when.
- A **rally** and your answers to rallies reach the whole guild, are listed in *What I share* and are removed 10 minutes after the rally ends. They hold no position.
- Nothing of the events goes into your personal backup. `/accord debug` holds counts only.
- During a boss fight Accord sends nothing but its short urgent messages, as FDCP does.

## Before this version

Up to `v0.30.0` this page described the **game calendar**: Accord read the guild's events from it and wrote your answer into it, kept the role and the line-up in a set of its own, and wrote Raid-Helper imports into the calendar. That page is gone, with its data: nothing is brought over, and what it held ended by itself two days after each event.
