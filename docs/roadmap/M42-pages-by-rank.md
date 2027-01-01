# M42: Pages by rank

> **Proposed (2027-01-01). No code before the owner's yes.** The choices [SPEC-10](../specs/SPEC-10-risks-open-questions.md) Q465 to Q472 are decided (owner, 2027-01-01, each as recommended).

**Goal:** the Guild Master chooses, for each guild rank, which pages of Accord a character of that rank sees ([SPEC-34](../specs/SPEC-34-pages-by-rank.md), [ADR 0066](../adr/0066-pages-by-rank-hide-only-written-by-the-guild-master.md)). It hides pages; it keeps no secret.

**Exit criterion:** in the game, the Guild Master hides a page from a rank, a member of that rank no longer sees it, nor any way into it, and sees it again when it is shown; the Guild Master sees every page all along.

## The steps

- [ ] **M42.1 — The choice.** The set `pageranks` (one line in `Engine/Sets.lua`, its row in [annex A](../specs/SPEC-29-data-sets.md)), a module in `Data/` with the record's rules (written by the Guild Master; otherwise it waits), and the question *is this page hidden from this character* (SPEC-34 §5, §7). Tests in `Tests/test_page_ranks.lua`, the older client and the traffic included.
- [ ] **M42.2 — The shell.** The one place that decides, the two lists of pages with the test that a new page is in one of them, every way in (menu, tabs, side bar, counts, links, notices, Action Center, `/accord <page>`) and the message of the command (PGR-01 to PGR-11).
- [ ] **M42.3 — The page in Settings** (SPEC-34 §8), its texts in every interface language (§11), its icon in [ui-icons](../specs/ui-icons.md), the manual page in `docs/wiki/` and a design preview.
- [ ] **M42.4 — The checklist and the checks in the game** (the owner): the Guild Master and a member of a lower rank, each with one client.

M42.1 comes first; M42.2 and M42.3 build on it, in this order.

## What is not in it

- A lock on data: none is possible per rank.
- The guild bank tabs: the game's rank permissions.
- Choosing the views inside a page one by one, or actions (who may post, invite, edit).
- A preview *see Accord as this rank*.
- The modules of issue [#1021](https://github.com/Finland6738/azeroth-accord/issues/1021), which are a separate choice.
