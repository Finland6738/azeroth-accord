# Issue #524: battlegrounds in the group finder and the notice of a queue, in the game

A menu of the battlegrounds of the game in the *PvP* form and a notice when a queue is ready ([SPEC-22 §7.6, §8 and §12](../specs/SPEC-22-group-finder.md#76-create-group), [Groups](../wiki/Groups.md)). **None of it has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** your own account in a guild, in the Group finder; for part 3 a battleground you can queue for (your level, the game's PvP window). Part 2 needs **a guildmate with the addon** (marked **M**).

## 1. The form (alone)

| | Do | Look at |
|---|---|---|
| 1 | `/accord`, **Events**, **Group finder**, in the form choose the category **PvP** | beside the text a menu *Pick a battleground*; the text is still there |
| 2 | Open the menu | the battlegrounds your game lists, in its order and your language; **note which ones, and whether arenas or training grounds are among them** (if the list is empty, say what `/run print(GetNumBattlegroundTypes())` prints) |
| 3 | Pick a ten-man battleground | the text takes its name; the size is **10** with its roles |
| 4 | Pick the fifteen-man one (Arathi Basin) | the size is **Flex**, 15; the buttons let you change it |
| 5 | Pick the forty-man one | the size is **40** |
| 6 | Type a text of your own | the menu says nothing is picked; the size is 5 as before |
| 7 | Press **Create** with a pick | the listing is in your *My group* with the battleground's name |
| 8 | Look at the places of that listing (ten-man: 2 healers and 8 damage; forty: 8 and 32) | **no tank place**, the leader counted in their own role; in *Edit* you can still move a slot to tanks |

## 2. With a guildmate (M)

| | Do | Look at |
|---|---|---|
| 1 | **M** has `v0.30.0` (an older version) and looks at the list | the listing shows with the name as text and the size; **M** can ask to join |
| 2 | **M** has this version | the same, **no tank place** |

## 3. The queue

| | Do | Look at |
|---|---|---|
| 1 | Queue for a battleground with the game's window and wait for the match | **the game's popup and its sound** (say whether the game plays one) |
| 2 | At the same moment | an Accord notice *Your queue for … is ready: accept it or leave it in the game.* (chat line and toast, no button), **without any sound of Accord** |
| 3 | Do not accept; wait for the popup to go, then queue again | a new notice at the next match, not before |
| 4 | Settings, **Notices**, row **Groups**: turn the sound on, queue again | a sound with the notice; turn it off again |
| 5 | Queue while you fight or inside a dungeon, and let the popup go | no notice afterwards for a match that is gone |
| 6 | Look at the game's popup during all of it | Accord never pressed **Enter Battle** or **Leave Queue**: you do it |
