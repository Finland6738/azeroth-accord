# Season roster

What each raider plays **for the whole season**, because loot follows the declared spec. It is not a sign-up: for that
there are the [[events|Events]].

> **The page *Season* is hidden for now** (since `v1.0.4`): the side menu has no *Raid* entry and
> `/accord season` answers *coming soon*. Nothing is deleted, and declarations still sync. What follows describes the
> page as it was, and comes back with it.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## Declare

| Field | What it means |
|---|---|
| **MS1**, required | your main spec, with its role: tank, healer, melee or ranged damage |
| **MS2**, optional | a second spec you accept to play all season, if the raid needs it |
| **OS**, optional | a spec you would like to play, which the raid will not ask for |
| **Note**, optional | for example when you can play |

Choose, then press **Declare**, or **Not sure yet**. A second click confirms. Declaring is optional.

- **Locked for the season.** For **30 minutes** you can correct a mistake; then MS1, MS2 and OS stay until the next
  season. The note can always change. *Not sure yet* can become a real declaration once.
- **One character for each account.**
- **Only you write your entry**: nobody changes somebody else's, officers included.

## Read the roster

Everybody sees the declarations in a table, and above it, for the current season:

- **Roles by MS1**: how many tanks, healers, melee and ranged, and how many **MS2 would add**.
- **Gaps**: when there is a target composition, how many of each role are missing.
- **Without a declaration**: the members who have not declared, one name for each account.

A new season starts empty. The current one and the 3 before it stay readable.

## For officers

- **Open season**: write a name. The season starts today and closes the one before. **Close season** closes the current
  one.
- **Target composition**: the raid size (10, 20, 25 or 40) and how many of each role; then **Set target**.
- **Export**: the declarations as CSV or as text for Discord, to copy with **Ctrl+C**.
- **Source**: whether the season roster is Accord's or [[FDCP|Raid-and-Loot-Addons]]'s, for the whole guild.

### Recruitment text

**Recruitment text** (or `/accord recruit`) builds an advert from what the guild already has: name, faction and realm;
the first paragraph of the handbook's *Guild info* page; **Looking for**, the roles that are missing; an extra line and
a contact, which you write. Without one, the contact is *Whisper* and your character's name with the surname.

Choose **Chat line** (at most 255 bytes) or **Discord**, press **Ctrl+C** and post it yourself. **Accord never posts
it.** The window says why a part is missing.

## With FDCP as the source

You declare in FDCP, not in Accord. The page shows FDCP's season and pool, and the counts, the gaps and the export come
from there. FDCP shows MS2 and OS to officers only, so a member sees the counts by MS1. Declarations already made in
Accord are hidden, not deleted.
