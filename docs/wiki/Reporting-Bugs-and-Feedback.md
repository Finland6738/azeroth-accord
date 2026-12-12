# Reporting bugs and feedback

Open an issue in the repository with the *Bug report* form, or share ideas and questions in the Feedback discussions. Test results from the real game have their own form, *In-game test report*.

In game, the **bug icon** (*Send feedback*, [[Interface tour|Interface-Tour]]) shows the two addresses to copy: [GitHub Issues](https://github.com/Finland6738/azeroth-accord/issues), the main and faster way, or the [comments on CurseForge](https://www.curseforge.com/wow/addons/azeroth-accord/comments).

## The report

![The /accord debug report in its box, already selected](../specs/mockups/previews/diagnostics-box.webp)

For a problem that builds up over a long session (stutters, memory), type `/accord debug save` when it happens, then `/reload` or log out: the whole report and a sample of the counters every 5 minutes are then in the file `AzerothAccord.lua` under `<WoW folder>/WTF/Account/<account>/SavedVariables/` (the table `AzerothAccordDiagDB`), which you can attach. It holds numbers and no names.

Type `/accord debug` in game. A box opens with the report already selected: press **Ctrl+C**, close the box, and paste the text into the form. It shows how many lines and characters it has; it is cut at 60,000 characters (the end is what is cut; the important sections come first).

**It contains no player, guild, BattleTag or Discord names, no account token, no character ids, and no folders of your PC.** If an error message of the addon happens to name a guildmate, your guild or you, the name is replaced by `<player>` or `<guild>` before it goes in the report. Replace any other name you paste yourself with a placeholder such as `<player>`.

The report starts with the facts the *Bug report* form asks for, under the same names, so you can copy them across:

| Report line | Form field |
|---|---|
| `addon:` | Addon version |
| `client:` and `locale:` (plus `interface:` and `project id:`) | Game client |
| `role:` (member, officer or guild master) | Your role when it happened |
| `guild size:` | Guild size (optional; it matters for slowness and memory) |

After that it lists:

- whether the addon can send right now (or waits because of a chat lockdown or a restriction, for example during a boss);
- the last errors the addon caught itself, with the folders of your computer removed (not every error: for one that is missing, copy the game's own error message too);
- **Features**: which parts of the game the addon could use on your client (`available`), could not (`missing`), or has not been able to check yet (`unknown`, for example the guild bank before you open it);
- **APIs**: every game function the addon uses and whether it worked;
- **Saved data**: the size of the saved data (account, character and the current guild, per kind of data) and **Memory**: the memory the game says the addon uses;
- one section per part of the addon (sync, store, roster, likes, bank...) with counts and states only.

Paste the report whole: a report with the first lines cut off cannot be matched to a version. If the game also shows a Lua error box, paste its text too.

## Where to send what

- Something does not work: *Bug report* issue (faster), or a comment on CurseForge if you have no GitHub account.
- It works but could be better, or you have a question: Feedback discussion.
- You ran a check of the in-game checklist: *In-game test report* issue, with the check id (for example `M3 step 4`) and, best, the report.
