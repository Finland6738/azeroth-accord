# Azeroth Accord 0.25.1

*Covers 0.25.1 and 0.25.0 together. Version 0.25.0 was never uploaded to CurseForge, so this is everything new since 0.24.*

## Important: the whole guild must update together

**Version 0.25 does not exchange any data with version 0.24 or older.** This is on purpose: the way the addons talk to each other changed.

- **Update every member on the same day.** Until then, a member on the old version keeps their own data but sees nothing new from the guild, and is told that a newer version is in use.
- **Restart the game** after installing. A `/reload` is not enough, because new files were added.
- Nothing you saved is lost. The first time you start 0.25, Accord keeps a copy of your own data (the one from Settings → Backup) before changing anything.

## Highlights

- **Much less addon traffic.** Accord no longer sends the guild's data to everybody. It only sends what someone asks for.
- **No more stutters from background work.** Accord's work is cut into small pieces under a time limit for every frame, and nothing heavy runs during combat.
- **Syncing stays out of your way.** It pauses in dungeons and raids, in combat, on flight paths and in vehicles.
- **Any guildmate can pass data on**, not only officers. Every record is still checked before it is accepted.
- **Pages load when you open them.** A new member no longer downloads the whole guild archive after login.

## New

- **Officers see who is still on the old version.** The Action Center shows a line *N members still use the old version of Accord*, with their names (officers and the Guild Master).
- **A page that is waiting for data says so.** It shows what it already has, the sync line says it is loading from the guild, and the refresh button shows an hourglass.
- **`/accord sync reset`** forgets and recomputes only the sync state. Your data, settings and personal data are never touched.
- **Automatic backup at the first start of 0.25**, kept in your saved variables and never sent to anyone. If it cannot be made, you are told to make one by hand.
- **Diagnostics that stay on disk:** `/accord debug save` keeps the full report, `/accord debug gc` shows how much memory is garbage, and a sample is saved every 5 minutes. They contain numbers only, no player or guild names.
- **What's new text** (Info page and the notice after the update) now says first that the whole guild must update together. In all nine languages.

## Improved

- **Nothing is sent without being asked.** A guildmate who is behind asks one other guildmate, picked so that different people ask different members.
- **Fewer repeated messages.** The same records are no longer sent again and again to a guildmate who will not take them.
- **A guildmate that does not answer is skipped after 15 seconds**, and Accord tries the next one. After three failures it waits a little longer each time before trying again.
- **Fair load.** A guildmate serves at most 2 requests at a time. Whoever needs the most data does not make a small request wait.
- **Syncing after a fight** resumes a few seconds later, at a random moment, so a whole raid does not send in the same second. Nothing is thrown away.
- **Only essentials sync in the background:** who is online with Accord, accounts, bank requests, raid events, announcements and the guild's switches. Everything else is loaded when you open its page, then kept up to date for the session.
- **The Bank page opens and redraws much faster.** The guild bank logs are merged in one pass instead of over and over, and the page draws in small steps.
- **The roster, the Action Center and the login summary read the game less often**, which removes stutters that grew over a long session.
- **The "Pause guild sync inside instances" switch is gone**: the pause is always on.
- **The documentation is in English only.** The addon itself still comes in nine languages.

## Fixed

- **A newcomer in a large guild (more than 200 authors) got no data about members who were offline.** In that case an officer now answers too (0.25.1).
- **A raid's firsts were lost after the fifth boss.**
- **The refresh button asks again at once.** It had stopped doing so for a group that was already requested.
- **A guildmate that stayed silent was skipped for good.** It is now skipped only for the current round (10 minutes).
- **The Bank page could freeze the game for a moment** when reading the bank logs.
- **The realm guild catalogue never sent its requests** on WoW Forever. It does now.
- **`/accord debug` counted some slow calls twice.**

## Notes for officers

- Your Action Center warns you about members still on the old version. Ask them to update: until they do, they and the rest of the guild cannot see each other's data.
- Officers' tools (notes, absences and the like) travel between officers as before. We measured them: they cost almost nothing, so nothing was changed.
- Officers may send somewhat more than members, since they can vouch for records. In our tests the busiest officer stayed under 2 KB per minute.
- Check `/accord debug` (Sync section) if a guildmate seems stuck: it shows who asked whom and what was left unanswered.

## Known issues and not yet verified in game

- **Not yet tested in a real guild evening.** The traffic and stutter figures come from the simulator and offline tests, not from a real session. We will measure them in the game and report.
- **Flight paths and vehicles:** detecting them is untested in the real client. Boats and zeppelins are not detected at all, because the game does not tell addons about them.
- **The "2 requests at a time" limit** is a starting value that has to be tuned in the game.
- The very long test with 1000 simultaneous logins is still red in our tests.
- Found a problem? Please report it on the project's GitHub page.
