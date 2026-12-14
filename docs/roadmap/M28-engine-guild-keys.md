# M28 — New sync engine: guild, keys and rights

**Goal:** the engine knows which guild it is in, who wrote a version and who has the right, and treats *I do not know yet* as a third answer. The plan and its common rules are in [M26](M26-engine-foundations.md).

**Exit criterion:** no missing reading deletes data, judges a member or changes guild; a forged author is never accepted; two clients with the same data and roster give the same answer.

## M28.1 — The guild session
- Branch: `step/m28-1-guild-session`
- Depends on: M27.7
- Scope: `Engine/Guild.lua`: the states *unknown, confirmed, uncertain, none*; what each one allows, in one place; the wait of M26.6 before an exit; changes written during a doubt are saved at once and sent at the return (owner, 2026-12-12).
- Done when:
  - [x] Losses of 5 to 600 s of each source, loading screens and a real exit, change and return: right state, nothing deleted (`Tests/test_engine_guild.lua`).
- Tests: new `Tests/test_engine_guild.lua`.
- Real client: an evening with `/accord debug`: no false change. Possible only after M30.5: until then nothing calls this file, and the report does not show it.
- Suggested: Opus, high.

## M28.2 — One picture of the roster
- Branch: `step/m28-2-roster-snapshot`
- Depends on: M28.1
- Scope: a numbered picture of the members, complete or not, built in slices and never by whoever reads it. For each member: *officer, member, unknown, gone*. The engine reads only this one.
- Done when:
  - [x] An empty or partial roster, or ranks without their permissions, never becomes a "no"; "gone" needs two complete pictures at least 60 s apart (`Engine/Roster.lua`, `Tests/test_engine_roster.lua`).
- Tests: new `Tests/test_engine_roster.lua`.
- Suggested: Sonnet, high.

## M28.3 — Birth and announcement of a key
- Branch: `step/m28-3-keys`
- Depends on: M26.5, M28.2
- Scope: one key for each computer and account. **Members:** made in the game from collected noise, if M26.6 allowed it. **Officers:** made outside the game by a small program in `tools/` and pasted once (owner, 2026-12-11); their changes count only with it. The announcement is signed, so nobody can claim another's key. A lost key is replaced by a new one: the rights belong to the character. The private key never enters the backup.
- Done when:
  - [x] Two characters of one account, two computers, a lost file and a copied file end with the right owner (`Engine/Keys.lua`, the histories of `Tests/test_engine_authority.lua`). The page for officers is `tools/officer-key.html`: one file, no network.
  - [ ] The player understands what to paste and where, in the nine languages: **moved to M30.4**, with the other texts, because the engine is off until then.
- Tests: new `Tests/test_engine_keys.lua`.
- Docs: a wiki page on keys, moved to M30.4 with the texts.
- Suggested: Opus, high.

## M28.4 — Confirmed and revoked keys
- Branch: `step/m28-4-key-trust`
- Depends on: M28.3
- Scope: who never heard an author trusts a confirmation: one officer for a member's key, the Guild Master or two officers for an officer's key (owner, 2026-12-13); `Engine/Authority.lua`. An unknown key on one's own character is shown to the player. Revocation comes from the character itself or from who may confirm the key, never from another key alone, or a stolen key could revoke the good one; it names the last good list, and gives back what a thief took out within 14 days.
- Done when:
  - [x] A stolen key that signs an empty list, revoked after 1 and 13 days: everything is back (`Tests/test_engine_keys.lua`).
- Tests: `test_engine_keys`.
- Suggested: Opus, high.

## M28.5 — Rights and former officers
- Branch: `step/m28-5-authority`
- Depends on: M28.4
- Scope: a right is judged on the roster of now. The good changes of a former officer count with an **endorsement** that present officers' clients keep; what arrives only after the demotion goes to "to review". No answer depends on what this client accepted before.
- Done when:
  - [x] Changes before, after and dated back around a demotion, also while offline: the same view on every client.
  - [x] A confirmation from a file of a year ago brings nothing back.
- Tests: new `Tests/test_engine_authority.lua`; M27.3's histories with ranks that change.
- Suggested: Opus, high.

## M28.6 — The only way in, and approval
- Branch: `step/m28-6-gate`
- Depends on: M28.5
- Scope: `Engine/Gate.lua`: shape, signature, key, right, policy, in this order; the answer is *taken*, *wait* with a reason, or *refused* with a reason. Only a false signature counts against its sender. Report for the owner.
- Done when:
  - [x] No other code writes in the Vault (checked by a test); every reason is counted, for `/accord debug` (`Engine/Gate.lua`, `Tests/test_engine_gate.lua`).
  - [x] M29 goes on (owner, 2026-12-13: without stopping).
- Tests: new `Tests/test_engine_gate.lua`.
- Suggested: Opus, high.
