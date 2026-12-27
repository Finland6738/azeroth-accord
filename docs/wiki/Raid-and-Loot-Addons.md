# Raid and loot addons

Accord **has no loot engine**. Your guild's loot addon keeps the loot data, and Accord works beside it: it detects the
known ones, reads one of them, and never writes into any.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

> **The pages *Raid* and *Season* are hidden for now.** The loot addon is still chosen on the handbook's *Loot
> management* page; the source of the season roster cannot be changed until a page comes back.

## Two rules

- **One source for each thing.** Officers choose once, for the whole guild, which addon keeps the season roster and
  which one the loot. Until they choose, the season roster is Accord's and there is no loot addon.
- **Read only.** Accord never writes another addon's data, never reads its saved files, and never loads, enables or
  disables it.

## The addons Accord knows

| Addon | What Accord does |
|---|---|
| **Finland Dragon Credit Points** (FDCP): loot and raid roster | detects it, and reads what it publishes for other addons |
| Gargul, RaidCore, TLC - Loot Council, WLC, Forever Loot Manager, NostalgiaForeverLC, RollForMe | detects that it is loaded, and its version |
| Any other loot addon on CurseForge | detects it by the folder name an officer writes |

The folder names of the addons other than FDCP come from their public pages and are confirmed in the game before Accord
trusts them. If FDCP's interface has a version that Accord does not know, Accord only detects it: update Accord.

## The loot page

The [[handbook|Guild-Handbook]] page **Loot management** shows, above its text, how the guild handles loot.

| Line | What it says |
|---|---|
| **Loot system** | rolls, soft reserve, loot council, DKP, credits, or another with your own name |
| **Loot addon** | one of the known addons, or another from CurseForge with its name, folder and address |
| **On this client** | whether you have it loaded, and its version |
| **Download** | the address to copy, when you do not have it. Install addons only from sources you trust |
| **Who has it** | how many members have it loaded. Officers also see who has it and who lacks it |

Officers change it with **Change** and **Save**. With no addon chosen, nothing is checked.

**With FDCP** the page also shows your credits, your place in the loot queue and a summary of FDCP's loot rules, read
from FDCP every time. The member card gets a **Loot (FDCP)** section with that member's credits and place.

## What FDCP gives to whom

| | Officer's client | Member's client |
|---|---|---|
| Season and pool | every main, with MS1, MS2 and OS | the playing mains, with MS1 only |
| Lineup and bench | the open night | not available |
| Credits and place | yes | yes, from the table an officer sent |
| Loot rules | the guild's rules | the defaults of FDCP's *Patto* preset |

**FDCP's attendance is never shown**: FDCP keeps it for its officers. The attendance of Accord's [[events|Events]] is
separate. Accord saves and sends nothing of what it reads from FDCP.
