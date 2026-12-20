# Issue #522: the crafter's cooldowns next to the crafter, in the game

A switch on the **Timers** page, off until chosen, and a line *Cooldown: ready in 14 h* where an order is written and in the *who can craft* lists ([SPEC-17 §3.9](../specs/SPEC-17-guild-economy.md#39-the-crafters-cooldowns-issue-522-review-i-27-adr-0052), [ADR 0052](../adr/0052-profession-cooldowns-shared-only-when-the-crafter-chooses.md), [Personal](../wiki/Personal.md#timers)). **None of it has been tried in the game yet.**

**You need:** part 1 needs your own account, alone, in a guild. Parts 2 and 3 need **a guildmate with the addon** (marked **M**), one of you a crafter with a profession that has a cooldown (alchemy: a transmutation) and a profession window opened once so that Accord has read it. It is in `v0.31.0`, not in a published version: install the copy of the repository first. It is a new set, `cdown`: a client of `v0.30.0` in the guild must not be troubled by it (**M** may run `v0.30.0` for row 2.6).

## 1. The switch (alone)

| | Do | Look at |
|---|---|---|
| 1 | In a guild, `/accord`, **Personal**, page **Timers** | at the right of the reset times a switch with *Show my cooldowns when guildmates order*, **off** |
| 2 | Point at the switch | a tooltip that says it is off until you turn it on, what is sent, and that turning it off takes it back |
| 3 | `/accord share` (or Settings, *What I share*), row **Profession cooldowns** | *Not shared: you have not chosen it* |
| 4 | Turn the switch on, wait a minute, look at the row again | *Which recipes are on cooldown…* and *Written by this account: N character(s)* |
| 5 | Turn it off | the row says *Not shared* again; `/accord debug`, section CooldownShare, says *not shared* and a count of *withdrawn* |
| 6 | Leave the guild or `/reload` with no guild | the switch is not on the page |

## 2. With a guildmate (M is the crafter)

| | Do | Look at |
|---|---|---|
| 1 | **M** turns the switch **off** (never turned on) and starts a transmutation. You open **Professions**, search the recipe, click it | the crafters of the recipe: no *Cooldown* in the detail of **M** |
| 2 | **M** turns the switch **on** and waits a minute | you open the same list again (or wait): the detail of **M** ends with *Cooldown: ready in N h M min* for the transmutation, and *ready* for a recipe that is not on cooldown **but was**; nothing for a recipe that never had one |
| 3 | Press **Request craft** on **M**'s row | the **New order** window: under *Crafter* a line *Cooldown: ready in …* (joined with *offline* if **M** is not online), and the menu of the crafters says it after the name |
| 4 | **M** uses the transmutation again | after about a minute the time is longer; place an order anyway: **it is never refused** because of the cooldown |
| 5 | **M** turns the switch off | within a minute your lists show no cooldown for **M** |
| 6 | A guildmate with `v0.30.0` is in the guild | no error in chat, no *refused* in `/accord debug` on either side |

## 3. Things to verify with the game's own data

| | Do | Look at |
|---|---|---|
| 1 | In **Timers**, compare the cooldown of a transmutation with the one in the order window | the same time, to five minutes; if the order window says nothing, note the recipe's name: the recipe of the order and the recipe of the cooldown may have different ids |
| 2 | **M** has two transmutations in the recipe list | both show the same end (one cooldown shared by the family) |
| 3 | **M**'s alt in the guild also has a cooldown | its own record, in the lists under its own name |
| 4 | An alt of **M** outside the guild | nothing of it is sent |
