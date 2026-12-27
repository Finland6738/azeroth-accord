# Reporting bugs and feedback

Accord has only run on a simulated client, so every report from the real game helps.

## Where to send what

| What you have | Where |
|---|---|
| Something does not work | a [*Bug report* issue](https://github.com/Finland6738/azeroth-accord/issues), the faster way, or a [comment on CurseForge](https://www.curseforge.com/wow/addons/azeroth-accord/comments) if you have no GitHub account |
| It works but could be better, or you have a question | the [Feedback discussions](https://github.com/Finland6738/azeroth-accord/discussions/categories/feedback) |
| You ran a check of the in-game checklist | an *In-game test report* issue, with the id of the check (for example `M3 step 4`) and, best, the report |
| A text reads wrong in your language | a [*Translation report*](https://github.com/Finland6738/azeroth-accord/issues/new?template=translation.yml) ([Languages](Languages#report-a-wrong-translation)) |

In the game, the **bug icon** in the title bar ([[Send feedback|Interface-Tour#send-feedback]]) shows the addresses to
copy.

## The report

1. Type `/accord debug` in the game. A box opens with the report already selected.
2. Press **Ctrl+C** and close the box.
3. Paste the whole text into the form. A report with the first lines cut off cannot be matched to a version.

![The /accord debug report in its box, already selected](../specs/mockups/previews/diagnostics-box.webp)

*Design preview, not a screenshot.*

**It contains no player, guild, BattleTag or Discord names, no account token, no character ids and no folders of your
PC.** A name inside an error message becomes `<player>` or `<guild>` before it goes in the report. Replace any other
name you paste yourself in the same way. If the game also shows a Lua error box, paste its text too.

The report starts with the facts the form asks for, under the same names:

| Report line | Form field |
|---|---|
| `addon:` | Addon version |
| `client:` and `locale:` (plus `interface:` and `project id:`) | Game client |
| `role:` (member, officer or guild master) | Your role when it happened |
| `guild size:` | Guild size (optional; it matters for slowness and memory) |

After that it lists whether the addon can send right now, the last errors it caught itself, which parts of the game it
could use on your client (**Features**, **APIs**), the size of the saved data and the memory, and one section for each
part of the addon, with counts and states only. It is cut at 60,000 characters; the important sections come first.

## A problem that builds up over time

For stutters or memory over a long session, type `/accord debug save` when it happens, then `/reload` or log out. The
whole report and a sample of the counters every 5 minutes are then in the file `AzerothAccord.lua` under
`<WoW folder>/_forever_/WTF/Account/<account>/SavedVariables/`.

**Do not attach that file whole**: it also holds your guild's data, your account token and your key
([[Your key|Your-Key]]). Copy only the table `AzerothAccordDiagDB`, which holds numbers and no names.
