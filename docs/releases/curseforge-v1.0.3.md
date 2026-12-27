# Azeroth Accord 1.0.3

A small release for 1.0. The numbers about your guild are now based on what more than one player saw: a guild bank deposit needs a second look, and time played together needs a second player's record.

## Important

- **Versions 1.0.0 to 1.0.3 work together.** Nothing starts again, and your guild does not have to update on the same day.
- **Until everybody has 1.0.3, two players can see different numbers** for donations, goals and time played together.
- **Some numbers can go down.** Nothing is deleted, and the pages show what is still waiting.
- Coming from 1.0.1 or older? Restart the game after the update: a `/reload` is not enough.
- Coming from 0.30.0 or older? Read the notes of 1.0.0 first: the whole guild has to update together.

## Changed

- **Guild bank deposits.** In *Donations* and in the guild goals, a deposit counts when two players, or an officer, saw it in the bank log. A deposit that only one player saw waits, and counts by itself when a second player opens the bank while the game still lists it. Deposits from before 27 December 2026 count as before, and a goal that was reached stays reached.
- **Time played together.** Time counts when the addon of two players recorded it. One is enough only when the other player does not use Accord. This changes the social index, the group map, *Played with*, and the suggestions of someone new to play with.
- **The pages tell you what is waiting.** *Donations*, the goals and the bank log show the deposits that wait for a second player. The member card and the social index show how much of the time was seen by one player only.

## Added

- `/accord debug` counts how many players saw the time played together and the deposits of the last 30 days. Numbers only, no names.

## Not yet verified in game

- This version was tested with our offline tests, **not yet in a real game session**.
- If something worked in 1.0.2 and does not work here, please tell us on the project's GitHub page. `/accord debug` shows what Accord is doing.
