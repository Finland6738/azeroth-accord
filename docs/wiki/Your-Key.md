# Your key

> **Not active yet.** This page describes a part of Accord's new way of keeping the guild in sync. It is switched off in every version you can download. It will be switched on for the whole guild together, in `v0.31.0`. Until then there is no key and no such page in the game, and nothing here has been checked in the real game.

## What it is

Guild data go from player to player: there is no server. So how do you know that a text with your name really comes from you? Accord puts a **seal** on what you write, like the wax seal on an old letter. The seal is your key.

- Accord makes it by itself while you play, in a few minutes. **You do not have to do anything.**
- There is one key for each computer. If you play on two computers you have two.
- The key is **not** a password. You never type it, and nobody ever needs it.

You find it in **Settings**, page **Key**.

![Settings, Key: the key of this computer and an unknown one](../specs/mockups/previews/sync-key.webp)

*Design preview, not a screenshot.*

## What you should know

The key is saved on your computer as plain text, with the addon's data. The game gives addons no better place. **Every addon that you install can read it**, so install only addons you trust. It is never sent to anybody, and it is not in the text of your [[backup|Settings]] nor in `/accord debug`.

If you lose your files nothing bad happens: Accord makes a new key, and your character keeps all its rights.

## "An unknown key writes in your name"

Accord tells you when a key that this computer does not know writes for your character. Nearly always it is yours:

- you play on a second computer, or
- you lost Accord's files some time ago: it is your old key.

Then press **It is mine**. If you are sure that it is not, press **It is not mine**.

## Taking a key back

Do this if somebody may have a copy of your files.

1. First get a new key: press **Make a new key** (officers: paste a new officer key). The old one goes on working until the new one is ready.
2. Under *Old key of this computer* press **Take it back**.
3. Choose **until when the key was only yours**. Choose a moment **before** anybody else could have it. If you are not sure, choose an earlier one.
4. Accord says how many of your records stay. Press **Take it back**, then **Confirm**.

![The moment has to be before anybody else could have the key](../specs/mockups/previews/sync-take-back.webp)

What was written with that key **after** the moment you chose is gone for the whole guild, also what you wrote yourself: you can write it again. What was written before stays, even if the thief deleted it, as long as you do this **within 14 days**. It cannot be undone.

Accord tells the guild at once, and tells it again to who comes online later.

## For officers: the officer key

What officers write counts for the whole guild, so their key must be impossible to guess. The game cannot make such a key, so you make it outside, **once for each computer**.

![Settings, Key, for an officer](../specs/mockups/previews/sync-officer-key.webp)

1. In **Settings**, page **Key**, press **Copy the address**, then Ctrl+C. Open the address in your browser.
2. Download the file `officer-key.html` and open it. It is one small page that works without the internet and keeps nothing.
3. Press **Make a key**, then **Copy**.
4. Back in the game, click in the box, press Ctrl+V, then **Use this key**.

Until you do it, Accord does not save what you write *as an officer* (the handbook, events, notes…), and the [[Action Center|Action-Center]] reminds you. What you write as a member is saved as always.

### Never

- **Never** paste the key in the chat, in Discord or in an email.
- **Never** give it to anybody: not to another officer, not to the Guild Master, not to somebody who says they are from Accord. Nobody needs it.

Who has it can write in your name. If you made a mistake, make a new key and take the old one back, as above.

## Questions

**I lost my files many times. Am I locked out?** No. Old keys do not take up room. If you make more than four in one month, the next one starts to count when an officer with Accord has been online.

**Who decides that a key is mine?** You do, by playing: the game's server says which character sends a message. Officers' computers then write down whose key it is, so that who was away knows it too.

See also: [[Two versions of the same thing|Two-Versions]].
