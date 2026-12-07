# AccordBench: the one-day Ed25519 test of SPEC-28 section 10

A developer tool. It is **not** part of Azeroth Accord: it is never packaged (`.pkgmeta` ignores `tools/`),
`tools/install_addon.py` copies only `AzerothAccord/`, and the addon's TOC does not know it. It answers one question:

> How long does **one Ed25519 signature verification** take in pure Lua 5.1 inside the real WoW Forever client?

Decision rule of [SPEC-28 section 10](../../../docs/specs/SPEC-28-sync-v2.md): **under 5 ms** per verification (one signed
manifest of 200 bytes per author, not one record at a time) and the signatures can be added on top of the same transport
later. **Over 5 ms** and the question is closed, the first version of the sync v2 goes ahead with the guaranteed
fingerprints only.

It also times SHA-256 of 2 KB (the fingerprint of SYN-10) and says how long the longest uninterrupted piece of script
was, because this client stops scripts that run too long.

## Install

1. Copy this whole folder, `AccordBench`, into `<WoW folder>\_forever_\Interface\AddOns\` (next to `AzerothAccord`).
   The folder must end up as `...\AddOns\AccordBench\AccordBench.toc`.
2. Start the game and log in with any character. "Load out of date AddOns" is not needed (same interface number as the
   rest). The chat shows `AccordBench loaded (...)`.

## Run

Do this on the character you normally play on, standing in a city, **with nothing else heavy running on the computer**
(no running test suites, no video encoding: they change the numbers).

| Command | What it does |
| --- | --- |
| `/accordbench` | The measurement: 50 verifications, then the result. About 3 to 10 seconds, one slice of work per frame. |
| `/accordbench 200` | The same with 200 verifications (steadier numbers). |
| `/accordbench single` | One verification in one piece, no slicing. If the client stops the script, that is the answer. |
| `/accordbench budget 10` | Milliseconds of work per frame (default 20). Lower it if the game stutters during the run. |
| `/accordbench stop` / `last` | Stop a run / print the last saved result again. |

Run `/accordbench` **three times**, then `/accordbench 200` once, then `/accordbench single` once. Do not log out
while a run is going (it prints a line that starts with `RESULT`).

## What the result says

```
50 verifications of a signed manifest of 200 bytes, one key, slices of up to 20 ms:
  Ed25519 verify: median ... ms, mean ..., min ..., max ...
  where the time goes (mean ms): decode, hash, tableA, ladder, encode
  first verification, which also builds the table of the base point: ... ms
  SHA-256 of 2048 bytes: median ... ms; SHA-512 of 264 bytes: median ... ms
  longest uninterrupted slice: ... ms
  clock: ..., arithmetic loop: ... iterations per ms; hash bit operations: bit; generated field code: true
RESULT: UNDER / OVER the limit of 5 ms (median ... ms).
```

* The verdict is taken on the **median** of the verifications; the mean and the maximum show the spikes (garbage
  collection, other addons).
* Before any timing the tool verifies seven signed messages (RFC 8032 test vectors and generated ones), checks that
  changed messages and signatures are rejected, and checks SHA-256 and SHA-512 against known digests. If the client's
  `bit` library behaves differently from the expected one the result says `WRONG ANSWERS` and no timing is worth
  reading: report that line instead.
* `hash bit operations: bit` means the client's own `bit` library did the xor and and of the hashes; `tables` means
  there was none and a (slower) table-driven version was used.
* `arithmetic loop` is a plain Lua loop used to compare machines: it measured about 20 000 iterations per ms off-game
  on the development PC when idle (Lua 5.1 through lupa). A client that is much slower or faster on this line is
  slower or faster for the same reason on the verification.

The result is also saved in `<WoW folder>\_forever_\WTF\Account\<account>\SavedVariables\AccordBench.lua` (written when
you log out or `/reload`), where the numbers and the printed lines of the last ten runs are kept.

## What to send back

The printed lines of the three runs, the 200-verification run and the `single` line (copy them from the chat, or send
`AccordBench.lua` from the SavedVariables folder).

## Remove it

Delete the `AccordBench` folder from `AddOns\` and `AccordBench.lua` (and `.bak`) from `SavedVariables\`.

## What is in the folder

| File | What it is |
| --- | --- |
| `Sha.lua` | SHA-256 and SHA-512 in pure Lua 5.1 (64-bit words as two 32-bit halves, xor and and through the client's `bit`). |
| `Ed25519.lua` | Ed25519 verification (RFC 8032 section 5.1.7): 15 limbs of 17 bits in doubles, generated unrolled multiplication, 4-bit interleaved windows, extended coordinates. Original code. |
| `Vectors.lua` | Signed test messages (RFC 8032 TEST 1 to 3 and generated ones). |
| `Bench.lua` | The runner (a coroutine that works in slices) and the report. |
| `Ui.lua` | The slash command, the frame that resumes the runner every frame, the saved variable. |

Tests (outside the game, `python -X utf8 Tests/run_tests.py test_bench_ed25519`): the digests of Python's `hashlib`, the
RFC vectors, the strict rejections (S not below L, a non-canonical y, a point off the curve), the reduction modulo L,
and the runner itself. Nothing in the real client has been run when this file was written.
