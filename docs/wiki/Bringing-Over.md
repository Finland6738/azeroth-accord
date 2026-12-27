# Bringing the old data over

For guilds that used `v0.30.0` or older. `v1.0.0` brought a new way of keeping the guild in sync, and the guild's shared
data **start from zero**. The whole guild updates on the same day, and one officer brings over three things. If your
guild starts with `v1.0.0` or later, you do not need this page.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## What happens

| | |
|---|---|
| **Comes back by itself** while people play | characters, contacts, addons, quest logs, statistics, recipes (when a profession window is opened), the bank (at the next visit) |
| **Brought over once, by one officer** | the [handbook](Guild-Handbook), the [public profile](Guild-Discovery) with its logo, the [blocked players](Guild-Applications#blocked-players) |
| **Starts from zero** | likes, the timeline, officer notes, trials, polls, requests, orders, posts, auctions, events, goals, announcements, builds and the rest |

- Nothing is uninstalled and no file is deleted: the old data stay on every computer, where the previous version can
  still read them.
- A guildmate who still runs `v0.30.0` or older exchanges nothing with the others, and reads *A newer version of Azeroth
  Accord is used in your guild*. What they change before updating **does not come over**.

## Before the day (officers)

- **Close or finish** bank requests, craft orders, board posts, auctions with bids, polls and applications.
- **Note down** the coming raids and who answered, running trials and absences, the officer notes worth keeping, the
  season's roster, the builds.
- **Note down the choices** that officers set again afterwards: who writes the handbook and the news, the raid and loot
  sources, the pinned addons, the *Community* page, the realm catalogue.
- **Block** the declined players who must never apply again: blocked players are brought over, the declines are not.

## The day

1. **The officers first**: each one updates, logs in and waits some minutes for [[the key|Your-Key]]. The Guild Master
   checks *Settings → Officers' keys*.
2. **One officer** opens *Settings → Bring over*, reads the list and presses **Bring over**.
3. **Then everybody** updates. The pages, the profile and the blocked players arrive by themselves.
4. The officers set again what they noted down.

## The page Bring over

Only officers see it. The list is **exactly** what will be written, and says of each thing whether it is here already.

![Settings, Bring over: what would be written, then one click](../specs/mockups/previews/sync-bring-over.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented data.*

- What is brought over becomes **new versions signed by you**. Who wrote a page before is not copied, because it was
  never proven.
- **What is here already is never written over.** Doing it twice changes nothing.
- If two officers press the button at the same moment, a page that differs shows as [[two versions|Two-Versions]].
- If the game closes meanwhile, Accord goes on by itself at your next login.

## What each computer forgets

Once, because it speaks of data that are gone: the likes you gave (you can like everybody again), the votes and kudos
waiting to be sent, what you had read, and what you saw of requests, auctions and goals.

**What stays**: your settings, the kudos you received, a handbook page you were writing, the past versions of the pages,
[[Personal|Personal]] with its to-do list and blacklist, and the backup.

## Going back

If the new sync does not work for the guild, everybody installs `v0.30.x` again. It finds its own files **as they were
on the day**, and **everything written with the new sync is lost** to it. The whole guild goes back together, or the two
groups exchange nothing.
