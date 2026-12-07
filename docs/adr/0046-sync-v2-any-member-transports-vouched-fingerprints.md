# 0046. Sync v2: any member transports, only the author, an alt or an officer vouches for a fingerprint (replaces NET-11 relay-only delivery)

- Status: Accepted (design; built in M25)
- Date: 2026-12-07 (the owner approved [SPEC-28](../specs/SPEC-28-sync-v2.md) and chose every recommended option of its §12)
- Amends: [SPEC-02](../specs/SPEC-02-network-protocol.md) §4–§6 (NET-11)
- Related: [ADR 0020](0020-one-version-per-milestone.md) (`v0.25.0`, `v1.0.0` after M25)

## Context

A record of an author who is offline can be delivered only by an officer (NET-11), and among the officers online only by the designated one. With one or two officers online that is nearly always the Guild Master. Reports of the owner's session (guild of about 70, 10–14 clients online, up to 5 h 39 min) show 3635 messages sent, 2024 of them whispers, a send queue that overflowed 547 times, and 787 calls over 16 ms. The work also all runs in the frame in which a message arrives.

## Decision

1. **Transport and trust are separate.** Any guild member may carry a record. A set of an author is accepted when, together with what the receiver already holds, it gives a 128-bit fingerprint equal to a manifest row that was **vouched for**: received from the author, from an alt of the author (same account, NET-10) or from an officer of the receiver's roster. Otherwise it is dropped and the sender counted (SPEC-28 SYN-10…SYN-15).
2. **No signatures in v2.** The limit that an offline author's data needs an online voucher is accepted. A one-day Ed25519 measurement runs in parallel (M25.S); signatures may come later on the same transport only if a verification costs under 5 ms in the real client.
3. **Three sync levels:** *always* (client presence, `accounts`, what raises a notice that must arrive), *on request* (everything else, when the page that shows it opens), *paused* (instance and combat always; flight and transports only if the client reports them reliably).
4. **Frame-capped executor:** one executor for received messages, fingerprint checks and Store writes, roster rebuild, summary and Action Center, with a per-frame time cap (SPEC-28 §8).
5. **Protocol v2 with no v1 compatibility.** A v2 client never falls back to v1. It ships as `v0.25.0`; the whole guild must update together, and the release notes say so. `v1.0.0` follows M25, because the protocol break must come before v1.

## Alternatives considered

- **Per-account signatures (Ed25519).** Would remove the voucher limit, but need key export, rotation, revocation and recovery, and a pure-Lua verification is not measured (SPEC-28 §10). Kept as a measured side step.
- **Keep NET-11 and only throttle.** Already done in #623–#630; it reduces symptoms but leaves one client doing the work for all.
- **Compatibility with v1.** Doubles the code paths and keeps the whisper pushes; the owner allowed a break before v1 (2026-12-04).

## Consequences

- Positive: no client is a mandatory pass-through; whispers and `REC` traffic should fall by 70% or more (SPEC-28 §11); no unit of work exceeds the frame cap.
- Negative: v1 and v2 clients do not exchange data until everyone updates; data of an absent author is accepted only while an officer or an alt vouches for it; `v1.0.0` moves later.
- Not verified in the real client: everything. M25.8 repeats the owner's measured session.
