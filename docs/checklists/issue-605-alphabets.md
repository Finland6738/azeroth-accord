# Issue #605: names in other alphabets, in the game

Names and texts that players typed in Cyrillic, Hangul or Han are meant to be readable in Accord with any interface language and any game client ([ADR 0050](../adr/0050-one-font-family-for-every-alphabet.md), [SPEC-27 LANG-49](../specs/SPEC-27-languages.md#52-which-font)). **None of it has been tried in the game.** The offline tests only check what Accord asks the client for.

**You need:** your own account, alone, an English (or other Latin) client with Accord in English. It is in `v0.31.0`, not in a published version: install the copy of the repository first. **Close the game completely and start it again** (a `/reload` does not read new font files). Nothing here needs a guildmate.

## 1. What the client says

| | Do | Look at |
|---|---|---|
| 1 | Log in, then type `/accord debug` and find the line that starts with `Alphabets:` | `family yes (enum form|string form, 16 made, 16 of 16 faces use it)`. **If it says `family no`**, copy the whole line and the reason after it: the client did not accept the family (no function, or an error) and nothing below can work |
| 2 | Read the three samples on that line | `cyrillic member`, `hangul member`, `han member`, each with three widths (family, file, Latin face). **`member`** is the good answer: the family draws that alphabet with its own file. `latin-face` means the client ignored the members; `unclear` means the widths could not tell (write them down) |
| 3 | Read the end of the line | `mixed line per letter`: the family drew a Latin word and a Cyrillic word each with its own file. `not per letter` means the client takes one file for a whole text |
| 4 | Look at the line `Look:` just above it | the number of font objects is 16, and the game's font is used only if you chose it in Settings |

## 2. Texts to look at

Use these texts. They are made up for the test and are nobody's name. Copy each into a place Accord shows (the places are in the table); a text typed into a box can be copied from this page.

| Alphabet | Text | Place to type it |
|---|---|---|
| Cyrillic | `Вечерний Дозор` | a board post (Community → Board), the search box of the Roster, an officer note on the member card (officers only) |
| Hangul | `새벽의 수호자` | the same places, and the handbook editor (Guild → Handbook, officers) |
| Han | `黎明守护者` | the same places |
| Mixed | `Raid at 8: Вечерний Дозор, 새벽의 수호자 and 黎明守护者 please` | a board post, then read it in the Board list and in its tooltip |

| | Do | Look at |
|---|---|---|
| 1 | Type each text into an Accord edit box (a board post, the search box of the roster) | while you type, every letter is drawn, none is an empty box or a square |
| 2 | Save a note or a post with each text, close the window, open it again | the text is drawn in full in the list, in the row's tooltip and on the member card |
| 3 | Type the mixed text | the Latin words, the Cyrillic, the Hangul and the Han all in one line, with no gap and no box between them |
| 4 | Add to a post a rare hanzi or Japanese kana (`ひらがな`) | these **may** still be boxes: that is known (not in GB 2312, not in the files). Say what you see |
| 5 | Look at the Latin text of the window (titles, tabs, numbers) before and after step 1 | the same fonts, sizes and look as in the last version: titles in Orbitron, text in Outfit, numbers in JetBrains Mono |
| 6 | Settings → Appearance: switch *Font* to the game's fonts, look at the text from step 2, switch back | Latin letters change to the game's font and back; the Cyrillic, Hangul and Han stay readable |

## 3. Other interface languages and the memory

| | Do | Look at |
|---|---|---|
| 1 | Settings → General → Language: choose Русский, `/reload`, close the game and start it again if the files are new, then look at the texts of part 2 | Cyrillic is drawn as before; Hangul and Han are drawn too |
| 2 | The same with 한국어 and 简体中文 | the language names are readable, the window looks as after #608, and the other alphabets are drawn too |
| 3 | Back to English. Open the Windows Task Manager, find the game, note its memory just after logging in with Accord, then again after opening the Accord window and the roster | this is only for comparison: if the game uses clearly more memory than with the last version (the two CJK files are 4.8 MB together), tell the owner: the ADR has the way to make them wait for the first Hangul or Han text |
| 4 | Open `/accord debug` and read the `Performance` section | no bus or event of Accord near the top that was not there before; nothing over 16 ms because of the fonts |

## What to report

Copy the `Alphabets:` line whole, say which rows of part 2 and 3 are not as written, and the language of your client. If row 1 of part 1 says `family no`, or the samples say `latin-face` or `not per letter`, the family does not work on this client: ADR 0050 names the next way.
