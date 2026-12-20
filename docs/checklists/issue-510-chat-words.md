# Issue #510: a notice for a chosen word in guild chat, in the game

The card *Words in guild chat* of Settings and its notices ([SPEC-13 §11](../specs/SPEC-13-action-center-notices.md), [Settings](../wiki/Settings.md)). **Nothing here has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** a guildmate who can write in guild chat (an alt of yours cannot test it: your own account is never notified).

| | Do | Look at |
|---|---|---|
| 1 | Open `/accord`, **Settings**, scroll to **Words in guild chat** | the text, the switch *My character's name* (off), the field and **Add**, no word listed |
| 2 | Before adding anything, ask the guildmate to write your character's name and *enchanter* in guild chat | **no notice** (it is off until you choose) |
| 3 | Add *enchanter*, ask them to write "Need an Enchanter?" | a chat line and a box on screen naming *enchanter* and the guildmate; no part of the message |
| 4 | They write "enchanters" and "enchanter" again within two minutes | no notice for "enchanters" (not a whole word); none for the second *enchanter* until two minutes have passed |
| 5 | Turn on **My character's name**, they write it with other capitals, then with an accent changed | a notice for the capitals; none for a different spelling |
| 6 | Write your name yourself in guild chat | no notice (your own message), also from an alt |
| 7 | Add a word with an accent or in Cyrillic (*più*, *хил*), they write it in capitals | a notice |
| 8 | In combat or in a dungeon, they write a chosen word | nothing during the fight/instance; after it, one notice (if your quiet rule holds it) |
| 9 | `[verify on Forever]` | in a dungeon or raid the chat text can reach the addon as a secret value: the notice is then simply missing, with **no error** (`/console scriptErrors 1`) |
| 10 | Remove the word with the bin icon, add 10 words, try an 11th | the removal works; the 11th says *At most 10 words* |
| 11 | `/reload`, then open *Actions → Notices* | the notice is gone (never kept); `/accord debug` → *Chat words* shows counts only, no word or message |
