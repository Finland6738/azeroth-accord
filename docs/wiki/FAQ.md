# FAQ

**Do all guildmates need the addon?** No. Some data comes from the game for everyone (when the game provides it). Alts, contacts, shared recipes and bank snapshots exist only for members who use the addon.

**Can I hide my alts?** No: the list of your characters is always shared with the guild (owner's decision). It only shows characters of your own Battle.net account on the realm where you played with the addon.

**Why is my alt not under my main?** The alt must have logged in once with the addon, and both characters must list each other. A guild note `main: <name>` works as a hint for alts without the addon.

**Can I remove a like?** No. Likes are permanent by design.

**Who can see that I liked someone?** Nobody in the guild list: everyone sees only totals. The one officer whose addon records your like sees that it came from you at that moment.

**My like says "pending".** No officer with the addon is online yet. It is delivered by itself when one is, also after you log out and back in.

**Does the social index say who is a good player?** No. It only measures how widely someone groups with different guildmates.

**Who can see my social index?** You, and the officers and the Guild Master. Other members see only their own.

**Does "Someone new" invite people by itself?** No. It only lists guildmates; *Whisper* opens the chat box for you and *Invite* sends the invitation when you click it.

**Where is the row of tabs?** *(new, from the next release)* The pages of each place are now in a menu at the left of the page, grouped under headings where there are many. If you prefer the row at the top, choose *Settings → Appearance → Pages of a section → At the top*: it shows the icons with the name under your mouse. See the [[Interface tour|Interface-Tour]].

**The menu takes room. Can I make it smaller?** *(new)* Yes: the arrow before the place's name closes the menu to icons and opens it again. The menu is icons only by itself when the window is narrow, and the arrow then opens it over the page.

**Is the bank always up to date?** It is as recent as the last visit of a guildmate with the addon; each tab shows its age.

**Do I have to open Accord for my alts and professions to be shared?** No *(from `v0.15.0`)*. Your characters and the levels of your professions reach the guild by themselves a few seconds after you log in. Only your recipes need the game's profession window, once per profession; the Action Center reminds you which ones. See [[Guild roster|Guild-Roster]].

**Why is a guildmate's recipe list empty?** The game does not always give recipe lists to addons, so the list usually comes from the member's own Azeroth Accord, shared when they open their profession window. If they do not use the addon, or have not opened the profession since installing it, the panel tells you what to ask them. See [[Professions and Recipes|Professions-and-Recipes]].

**Where is the old Events page of the game calendar?** Gone from `v1.0.0`: the guild events live in Accord's own **Schedule** (the **Events** icon of the rail), and Accord writes nothing into the game's calendar and reads nothing from it. Nothing was brought over; see [Events](Events).

**Does Request craft send a message by itself?** No. It opens the chat box with the whisper already written; you read it and send it. From `v0.13.0` it opens the **New order** window ([[Professions and Recipes|Professions-and-Recipes]]); the whisper is an option there, still sent only by you.

**Can the addon take items or gold out of the bank for me?** No. A bank request is only a note that the whole guild sees and officers answer; the item is handed over in the game, by mail, trade or at the vault.

**Is the addon available in Italian?** Yes. In an Italian game client (`itIT`) the whole interface is in Italian: the panel, the views, the Settings page and the chat lines. Every other client gets English. Names that come from the game (items, recipes, zones, guild ranks) and what players type are never translated, and the `/accord debug` report stays in English on purpose so it can be pasted in a bug report. A mistake in a translation is a normal bug: see [[Reporting Bugs and Feedback|Reporting-Bugs-and-Feedback]].

**After `v0.31.0` the guild's likes, polls, events and notes are gone. Is something broken?** No: `v0.31.0` moves the guild to the new sync and the guild **starts from zero**, on purpose. The old data could not be proven to be what their authors wrote, so only the handbook, the guild page and the blocked players are brought over, by one officer; characters, contacts, addons, quest logs, statistics and recipes come back by themselves while people play. The old data are still on your computer, where the previous version reads them. Guildmates still on `v0.30.0` or older exchange nothing with you until they update, and what they change meanwhile does not come over. See [[Bringing the old data over|Bringing-Over]]. *(M31.4)*

**Since `v0.25.0` my guildmates on an older Accord see nothing of mine, and I nothing of theirs. Why?** `v0.25.0` changes how the guild's addons talk to each other (protocol 2): the old and the new version do not exchange anything, on purpose, so that nobody accepts data written by rules it does not know. The whole guild must update together. An older Accord is told that a newer protocol is in use (its usual "a newer version is used in your guild" notice) and keeps its own data; once it updates, it catches up like everybody else. Nothing you saved is rewritten: at the first start with protocol 2 Accord keeps a copy of your own data first (the same as the Backup card of the Settings). (Up to `v0.30.x`, `/accord sync reset` put the state of that sync right; it went with it in the version after the change-over.) Officers see who is still on the old version: a line of the [[Action Center|Action-Center]] *N members still use the old version of Accord*, with their names, and one notice when the first of them are heard. *(M25.5, M25.8)*

**Can a guildmate who is not an officer pass me another player's data?** Yes, from protocol 2: any guildmate may carry the guild's records, so the Guild Master's addon is no longer the one that sends everything. Carrying gives no authority: your addon writes a carried record only when its **fingerprint** matches what the author, one of the author's characters or an officer told your addon themselves. Until then it waits aside, never in your data, for up to 10 minutes, and is then dropped. *(M25.5)*

**A page says "loading this page from the guild" and shows little. Why?** From protocol 2 Accord no longer downloads the guild's whole archive after login. In the background it syncs only what must reach you anyway: who is online with Accord, the characters of each account, bank requests, applications, raid events, gatherings, announcements, the guild's switches, and craft orders, auctions, the board and the goals, so their notices (a new order for you, outbid, an answer, a goal reached) also come for what happened while you were offline (within 15–30 minutes of login, usually much sooner). Everything else (recipes, the bank, quests, the handbook, builds, polls and the rest) is asked for the first time you open the page that shows it, and then kept up to date for the rest of the session. While its data comes, the page shows what it already has, the sync line says "loading this page from the guild" and the refresh button shows an hourglass (a click asks again at once). It usually takes a few seconds; it takes longer when nobody online holds that data. *(M25.7)*

**Does Accord cost frames in a dungeon or a raid?** Players reported frame drops and the cause is not confirmed. Accord now puts its heavier work (reading the guild roster, syncing with the others) off until you leave combat, so a page open during a fight shows what it had before it. An officer who relays the guild's data to a member with little or none of it now sends it a few messages a second instead of preparing all of it at once. A defect that could bring the game to a few frames a second shortly after login (timers that Accord could not cancel on WoW Forever) was fixed on 2026-12-05. If Accord ever uses too much of the game's time, it now **pauses itself** and says so in the chat: the game stays playable, `/accord debug` still works and tells what was running, and `/reload` starts Accord again. If you still see drops: send `/accord debug` taken during or right after the fight (its Performance, Roster, Sync and Transport sections say what Accord did and how long it took), and say whether the drops also happen with Accord disabled in the AddOns list.

**How much space does the addon use?** In a busy guild (1000 members, 400 of them with the addon, three months of play) the saved data is about 3.5 MB and the addon uses a few tens of MB of memory while the panel has been opened. Most of it is the record of who played with whom (kept 90 days). *Settings → Saved data* shows the sizes.

**A view says "This view could not be drawn".** Something failed while opening that one view; the other views are not affected. Click its name in the list to try again, and if it stays, send the `/accord debug` report ([[Reporting Bugs and Feedback|Reporting-Bugs-and-Feedback]]).

**Likes, kudos, poll votes or the Secret Santa do nothing.** They all rest on a hash (SHA-256) that Accord computes itself with the game's `bit` library. Before the fix of 2026-11-30 it needed a function (`bit.ror`) that WoW Forever does not have, so on Forever these features could not work. Type `/accord debug` and look at the **Hash** section: `hash: works` means your client computes it correctly; `hash: FAILS` means it does not, and the lines below it say which `bit` functions your client has. Send that report if it fails.

**I see yellow "No player named ... is currently playing" lines.** Accord talks to guildmates who have the addon with hidden whispers, and the game prints that line when it cannot deliver one, for example right after you leave an instance or when someone has just logged off. Accord now hides that line only for the names it whispered itself in the last few seconds, tries the other spelling of the name (on WoW Forever a name with a surname has more than one), and waits a while before whispering that character again. The lines about whispers you typed yourself always stay. If you still see many of them, send the `/accord debug` report: its Transport section counts them by the kind of name (with a surname, with a realm), never by the names ([[Reporting Bugs and Feedback|Reporting-Bugs-and-Feedback]]).

**I have no guild. Why do guilds appear in Find a guild that I never asked about?** From `v0.24.0`, guilds whose officers list them in the realm catalogue send you their public profile when you target, mouse over or group with one of their members with Accord. That member's client learns that you use Accord and have no guild, and neither shows nor saves it. **Remove** takes a guild out for good. See [[Guild discovery|Guild-Discovery]].
