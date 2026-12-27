# FAQ and troubleshooting

Short answers to common questions, problems and what to do about them, and what is not verified yet. If yours is not
here, type `/accord debug` in the game and [[report it|Reporting-Bugs-and-Feedback]].

## What is tested, and what is not

> **Nothing in this manual has been verified in the game yet, up to `v1.0.1`.**

| Item | Offline | In the real game |
|---|---|---|
| Every feature of this manual | tested on a simulated client | **not verified**: no [in-game checklist](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/release.md) has been completed |
| What members exchange, in groups of simulated clients | tested | **not verified** |
| The game functions Accord uses | checked against a list of the client's API (`1.60.1`) | **not verified** |
| Invitations sent by the addon, private listing in the game's Group Finder | tested | **not verified**: the game may refuse them, and Accord then says so |
| 16 of the 25 languages | complete | read by **no native speaker** yet ([Languages](Languages)) |

*Offline* means automated tests with a simulated client. They show that the code does what we intend, not that the game
behaves as we assumed. The pictures of this manual are design previews, drawn from the addon's own layout and texts,
with invented characters.

## Who sees what

| Data | Who receives it |
|---|---|
| Your characters, professions, recipes, contacts, addon list, quest log, usual hours, average item level | your guild, always: there is no switch |
| What the guild bank holds | members whose rank may see the tab; a tab read by an officer goes to officers only |
| A like, a poll vote, a kudos | one officer, in a whisper. The guild sees totals, never names |
| Declared absence, trials, officer notes, timeline, attendance, applications | officers only |
| The reason of a warning | officers, and the player warned |
| Rare sightings, bingo results, profession cooldowns, blacklist notes | only if you choose to share them |
| The other data of [Personal](Personal), your shopping list, your auction prices | nobody: they stay on your computer |
| The guild's public page | players outside the guild, only if the officers publish it |

*Settings → What I share* lists it piece by piece, with what was last sent ([[What I share|Settings#what-i-share]]).

## The guild and the addon

**Do all guildmates need the addon?** No. Some data comes from the game for everyone. Alts, contacts, shared recipes and
bank contents exist only for members who use Accord.

**Do I have to open Accord for my data to be shared?** No. Your characters and profession levels reach the guild a few
seconds after you log in. Only your recipes need the game's profession window, once for each profession; the
[[Action Center|Action-Center]] reminds you which ones.

**Can I hide my alts?** No: the list of your characters is always shared with the guild. It only holds characters of
your own account on the realm where you played with the addon.

**Why is my alt not under my main?** The alt must have logged in once with the addon, and both characters must list each
other. A guild note `main: <name>` works as a hint for alts without the addon.

**Can I remove a like? Who sees it?** A like is for good. Everyone sees only totals; the one officer whose addon records
your like sees that it came from you at that moment.

**Does the social index say who is a good player?** No. It measures how widely someone groups with different guildmates.
You see yours; officers and the Guild Master see everyone's.

**Does Accord do things for me?** No. It never moves gold or items, never changes talents, and never sends an invitation
or a message in your name without your click. **Request craft** places an order the crafter sees; a bank request is a
note that officers answer; what changes hands does so in the game, by mail, trade or at the vault.

**I have no guild. Why do guilds appear in Find a guild that I never asked about?** Guilds whose officers list them in
the realm catalogue send you their public page when you target, mouse over or group with one of their members with
Accord. **Remove** takes a guild out for good. See [[Guild discovery|Guild-Discovery#find-a-guild]].

## Updating and the new sync

**After `v1.0.0` the guild's likes, polls, events and notes are gone. Is something broken?** No. `v1.0.0` moved the
guild to a new sync and the guild **starts from zero**, on purpose: the old data could not be proven to be what their
authors wrote. One officer brings over the handbook, the guild page and the blocked players; characters, contacts and
recipes come back by themselves. The old data are still on your computer, where the previous version reads them. See
[[Bringing the old data over|Bringing-Over]].

**Some guildmates see nothing of mine, and I nothing of theirs.** They run `v0.30.0` or older, which exchanges nothing
with `v1.0.0` and later. They have to update. Officers see their names in the [[Action Center|Action-Center]].

**Can a guildmate who is not an officer pass me another player's data?** Yes: any member may carry the guild's records,
so nobody has to be online at the same time as you. Carrying gives no authority: every record is signed by who wrote it,
and your addon checks it ([[Your key|Your-Key]]).

**Where are the events of the game calendar?** The guild events live in Accord's own [[Schedule|Events]]. Accord writes
nothing into the game's calendar and reads nothing from it.

## Troubleshooting

### The window

| Problem | What to do |
|---|---|
| The window does not show | type `/accord`. If the addon does not answer, open *AddOns* at the character screen and check that *Azeroth Accord* is enabled ([Installation](Installation)) |
| The window is off screen, too big or too small | `/accord resetwindow` |
| There is no Accord tab in the guild window | the tab shows only for your guild, not for another community, and not in the minimized window. `/accord` always works |
| The menu takes room | the arrow before the place's name closes it to icons ([The menu of pages](Interface-Tour#the-menu-of-pages)) |
| I prefer a row of tabs | *Settings → Appearance → Pages of a section → At the top* |
| Boxes in place of letters | close the game and start it again after an update: a `/reload` does not read new fonts. If they stay, send the line `Alphabets:` of `/accord debug` |
| *This view could not be drawn* | click the page again; the other pages are not affected. If it stays, send `/accord debug` |

### Missing data

| Problem | What to do |
|---|---|
| A page says *loading this page from the guild* | wait a few seconds: a page asks for its data the first time you open it. It takes longer when nobody online holds them |
| A guildmate's recipes are missing | the member has to open that profession window once with Accord ([When something is missing](Professions-and-Recipes#when-something-is-missing)) |
| The bank is old, or empty | it is as recent as the last visit of a member with Accord to the vault; each tab shows its age |
| My like says *pending* | no officer with Accord is online. It is delivered by itself when one is, also after you log out |
| My changes do not go out | the sync pauses in combat, in instances, on a flight path and in a vehicle; what you change is saved and goes out afterwards ([When the sync waits](Settings#when-the-guild-sync-waits)) |

### Performance and chat

| Problem | What to do |
|---|---|
| Frame drops in a dungeon or a raid | the cause of the drops that players reported is not confirmed. Send `/accord debug` taken during or right after the fight, and say whether they also happen with Accord disabled |
| Accord says in the chat that it paused itself | it used too much of the game's time. The game stays playable, `/accord debug` still works and says what was running; `/reload` starts Accord again |
| Yellow lines *No player named … is currently playing* | the game prints them when a hidden addon whisper cannot be delivered. Accord hides those of its own whispers; if you still see many, send `/accord debug` |
| Likes, kudos, votes or the Secret Santa do nothing | look at the **Hash** section of `/accord debug`: if it says `hash: FAILS`, send the report |

**How much space does the addon use?** In a simulated busy guild (1,000 members, 400 with the addon, three months of
play) the saved data was about 3.5 MB. *Settings → Saved data* shows yours.

**Is a mistake in a translation a bug?** Yes. See [[Languages|Languages#report-a-wrong-translation]].
