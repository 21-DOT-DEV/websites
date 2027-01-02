# One Shots — frozen exploratory evidence

This directory holds **spike-of-record** evidence: exploratory proofs whose
findings committed documentation relies on. Each subdirectory is one
frozen experiment — captured at a point in time, never updated, never
treated as production tooling or as a verification surface.

Status of everything here:

- **Frozen evidence, author-local in origin.** The documents, result logs,
  and ordered step patches are the historical record a decision or spec
  rests on; they are committed so those citations resolve in a fresh clone.
- **Not production tooling.** Scripts here are exploratory scratch work.
  Nothing in `Sources/`, `Tests/`, or the build pipeline may depend on them;
  committed specs treat them as evidence references only.
- **Not a verification surface.** Re-running these scripts is not part of
  any acceptance check; the specs that cite them carry their own committed
  verification commands.

Current entries:

- `P256K/` — the design-library-additions proof behind specs 010-016 and
  the `Research/p256k-design-library-decomposition.md` traceability matrix,
  plus the site-wide search review handoff notes.
