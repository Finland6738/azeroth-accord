# Troubleshooting

Common problems and what to do about them. If yours is not here, type `/accord debug` in the game and
[[report it|Reporting-Bugs-and-Feedback]].

> **Not verified in the game yet.** Accord has only been tested on a simulated client, so real problems may be missing
> from this page. See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## The window

| Problem | What to do |
|---|---|
| The window does not show | type `/accord`. If the addon does not answer, open *AddOns* at the character screen and check that *Azeroth Accord* is enabled ([Installation](Installation)) |
| The window is off screen, too big or too small | `/accord resetwindow` |
| There is no Accord tab in the guild window | the tab shows only for your guild, not for another community, and not in the minimized window. `/accord` always works |
| The menu takes room | the arrow before the place's name closes it to icons ([The menu of pages](Interface-Tour#the-menu-of-pages)) |
| I prefer a row of tabs | *Settings → Appearance → Pages of a section → At the top* |
| *This view could not be drawn* | click the page again; the other pages are not affected. If it stays, send `/accord debug` |

## After an update

| Problem | What to do |
|---|---|
| Something is missing, or there are errors | close the game and start it again: a `/reload` does not read new files |
| Boxes in place of letters | the same: new fonts need a restart too. If they stay, send the line `Alphabets:` of `/accord debug` |
| The guild's likes, polls, events and notes are gone after `v1.0.0` | that is on purpose: the new sync starts from zero, and one officer brings over three things ([Bringing the old data over](Bringing-Over)) |
| Some guildmates see nothing of mine, and I nothing of theirs | they run `v0.30.0` or older, which exchanges nothing with `v1.0.0` and later. They have to update; officers see their names in the [Action Center](Action-Center) |

## Missing data

| Problem | What to do |
|---|---|
| A page says *loading this page from the guild* | wait a few seconds: a page asks for its data the first time you open it. What nobody online holds arrives when somebody who has it logs in; the officers' computers keep all of it |
| A guildmate's recipes are missing | the member has to open that profession window once with Accord ([When something is missing](Professions-and-Recipes#when-something-is-missing)) |
| The bank is old, or empty | it is as recent as the last visit of a member with Accord to the vault; each tab shows its age |
| My alt is not under my main | log in once with the alt, with Accord on. Both characters must list each other |
| My like says *pending* | no officer with Accord is online. It is delivered by itself when one is, also after you log out |
| My changes do not go out | the sync pauses in combat, in instances, on a flight path and in a vehicle, but for the security of the guild; what you change is saved and goes out afterwards ([When the sync waits](Settings#when-the-guild-sync-waits)) |
| Likes, kudos, votes or the Secret Santa do nothing | look at the **Hash** section of `/accord debug`: if it says `hash: FAILS`, send the report |

## Performance and chat

| Problem | What to do |
|---|---|
| Frame drops in a dungeon or a raid | the cause of the drops that players reported is not confirmed. Send `/accord debug` taken during or right after the fight, and say whether they also happen with Accord disabled |
| Stutters or memory that grow over a long session | type `/accord debug save` when it happens ([A problem that builds up over time](Reporting-Bugs-and-Feedback#a-problem-that-builds-up-over-time)) |
| Accord says in the chat that it paused itself | it used too much of the game's time. The game stays playable, `/accord debug` still works and says what was running; `/reload` starts Accord again. On an officer's computer the [observation for the guild security](Guild-Security) goes on alone, unless it was part of the problem |
| Yellow lines *No player named … is currently playing* | the game prints them when a hidden addon whisper cannot be delivered. Accord hides those of its own whispers; if you still see many, send `/accord debug` |

## Problems explained on their own page

| Problem | Where |
|---|---|
| *An unknown key writes in your name*, *This copy of Accord belongs to another player* | [Your key](Your-Key) |
| *Two versions*, *Waiting for an officer*, *Only on this computer* | [Two versions of the same thing](Two-Versions) |
| An application stays *On its way*, or **Apply** is off | [Guild applications](Guild-Applications) |
| A backup text is refused | [Backup and restore](Settings#backup-and-restore) |
| A text reads wrong in my language | [Languages](Languages#report-a-wrong-translation) |
