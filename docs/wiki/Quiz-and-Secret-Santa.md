# Quiz and Secret Santa

> **New in `v0.15.0`**. Nothing of it has been checked in the real game.

Two games for the guild, both run by an officer. **Points and presents are recognition only**: nothing is staked, and Accord never moves gold, items or mail.

## Quizzes

An officer asks the questions live. Each question shows on the **Quiz** page (and a notice tells you a quiz started), with the time left.

- Write your answer and press **Answer**. It goes **only to the officer who runs the quiz**, in a whisper, never to the guild chat or to anybody else.
- The officer's addon answers **Answer received**, without saying whether it is right. When the time is up, everybody sees the right answer, how many got it and who was first.
- **One answer per question for your account**: a second one, also from another character of yours, is not counted. Answers that arrive after the time are too late.
- An answer is right when it matches one the officer accepted, without caring about capitals (also accented, Greek and Cyrillic letters: *Москва* and *москва* are the same answer), spaces and the marks `. , ; : ! ? ' "`.
- One point per right answer. On equal points, whoever answered sooner in all wins.

When the officer ends the quiz, the result (the title, how many questions and players, and the ten best names with their points) stays on the page for 90 days. No record holds a question or anybody's answer, and a quiz nobody answered leaves no result.

Members without Accord cannot play: reading their whispers in the chat would mean reading private messages.

### For officers

- **Decks**: up to ten decks of up to thirty questions, **only on your computer** (and in your personal backup). The window shows a deck as text: the first line `QUIZ1|name`, then one line per question, `question|seconds|answer|another answer` (20 to 120 seconds, one to five answers). Copy the text to give the deck to another officer; paste one to import it.
- **Start quiz** asks the first question; **Next question** the following one (at most one every 20 seconds). While a question runs you see how many answered, how many are right and the other answers given: type one in the field and press **Accept this answer** to count it as right. **End question** closes it early; **End quiz** writes the result.
- The answers stay in memory only and are forgotten when the quiz ends.

## Secret Santa

An officer opens an event with a title, a note (a suggested budget, the rules), the **last day to join** and the **day of the presents**. Members who want to take part press **Join**, with an optional wish ("What do you like?"). One character per account can join; you can **Leave** until the last day to join.

After that day the organizer presses **Draw**, once. Each participant then reads on the page **"You give a present to Bob"**, with Bob's wish. You give it by hand, by mail or in person: Accord sends nothing. **Mark as sent** is a tick for yourself, on your computer only.

### Who knows what

- **Only you learn whom you give to.** Not the person you give to, not the other members, not the organizer's page.
- When you join, your computer makes a **key** that goes to the organizer alone, in a whisper. The draw is published to the guild with each pair **sealed with its giver's key**: only your key opens your pair, and nobody can tell which pair is whose.
- **The draw is done once and cannot be repeated**, by anybody, the organizer included. The event fixes the draw in advance with a secret of the organizer's computer, so pressing Draw again would give the very same pairs; the draw and its pairs are written once and every addon refuses another one; and right after the draw the organizer's addon deletes the secret and the keys.
- The limit: from the first join until the draw, the secret and everybody's keys are stored readable in the addon's saved data on the organizer's computer. An organizer who opens that file with a text editor (or keeps a copy of it), or uses a modified addon, can learn the pairs. Accord itself shows the organizer only the number of pairs.

### For officers

- **New event** (one at a time for the guild): the last day to join is 1 to 30 days away, the day of the presents 1 to 30 days after it. The dates cannot change; **Edit** changes the title and the note.
- The organizer sees who joined and whether each key arrived (*key received*, *waiting*: the key is sent again every 15 minutes until the organizer is online). The draw takes 3 to 60 members with their key; the confirmation says who is left out.
- **Draw** asks for **Confirm**: "The draw is done once and cannot be repeated". It works only on the computer that opened the event. There is no *Draw again*.
- **Cancel event** (with **Confirm**) cancels it for everyone. After cancelling a drawn event, you can open a new one only after **30 days**: cancelling and opening again would be a second draw.
- Everything goes 14 days after the day of the presents, keys included.

## The pages

Open them with the **Community** icon and the **Quiz** or **Secret Santa** page, or with `/accord quiz` and `/accord santa`. The results of the quizzes are a table that sorts by every column; pick one to see its ranking. The Secret Santa page shows while an event is open, and always for officers. Notices tell you a quiz started, a Secret Santa opened and the draw is done (the name is only on the page); their switches are in [[Settings]] and quiet hours apply.

## Switching it off

Quizzes and the Secret Santa are always on for you (you take part in a Secret Santa only by pressing **Join**). Only officers can switch each off, for the whole guild, in **Settings**, page **Community**.
