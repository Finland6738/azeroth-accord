# Issue #511: the page key bindings, in the game

Four keys in the game's keybindings list ([SPEC-04 §3](../specs/SPEC-04-ui-guild-tab-shell.md), [Commands](../wiki/Commands.md)). **Nothing on it has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

| | Do | Look at |
|---|---|---|
| 1 | *Game menu, Options, Keybindings, AddOns* | under *Azeroth Accord*: *Open or close Azeroth Accord* and four more (*Open the Action Center*, *Open the Group finder*, *Open My characters*, *Open Search*); **the four are unbound** |
| 2 | Bind a key to each, press them with the window closed | the window opens on the Inbox, the Group finder, My characters, Search; pressing another page's key switches page |
| 3 | Press one in combat | the window opens (no "action blocked" in the chat, no error `[verify on Forever]`) |
| 4 | Out of a guild, press *Open My characters* | the page opens; for the Action Center the usual message |
| 5 | Change the language of Accord, `/reload` | the names in the keybindings list are in the new language |
| 6 | Look at the keybindings list header | still *Azeroth Accord* with the toggle first |
