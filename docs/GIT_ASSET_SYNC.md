# Git Asset-Sync Runbook (written 2026-07-18)

**Job:** bring git current with ~2 weeks of asset changes it never recorded.
One session, low tokens, mostly disk time. Feature work is NOT this doc —
the backlog lives in CLAUDE.md.

## Situation
- Last full snapshot: `0c9b17e6` (2026-07-02). Commit `b7074117` (7/18) added
  only code/docs/audio — assets were deliberately left out.
- `git status` therefore shows hundreds of ` D` (deleted) and untracked lines.
  **These are MOVES, not losses.** Between 7/3 and 7/16 files were reorganized:
  root `Enemies/*.png` moved into per-boss folders (SESSION_HISTORY 7/03
  portrait-bug entry), char art moved under `Good Guys/<Name>/`, John did his
  own 2AM tidying, `_pre_cut_backup/` folders were created, etc.
- Repo pack is already ~14.9 GiB — big adds are normal here, disk is cheap,
  and this art was lost once before (see feedback-never-delete memory). We
  TRACK the assets; that's the point.

## HARD RULES (read twice)
1. **NEVER run `git clean`** in any form. It deletes untracked files — that is
   John's newest art. This is the catastrophic button. Do not press it.
2. **NEVER run `git restore .` / `git checkout -- .`** — it resurrects the old
   pre-reorg copies all over the tree. Not data loss, but a mess John then has
   to re-tidy, and it violates the spirit of "his folders are his".
3. Copy-only / do-not-delete rules from CLAUDE.md apply. This job never
   requires deleting or moving anything on disk. If a step seems to, stop.

## Procedure
1. Sanity-spot 3-4 ` D` entries: confirm the same basename (or its obvious
   renamed successor) exists elsewhere in the tree
   (`git status --porcelain | grep '^ D' | head`, then Glob the basename).
   Expected: it moved. If one is genuinely GONE and SESSION_HISTORY doesn't
   explain it, ASK JOHN before staging that deletion.
2. Check `.gitignore` still covers: `.godot/`, `builds/`, `*.apk`, `_cap/`,
   `*.tmp`. Add capture-frame dirs if any appeared. Do NOT ignore John's
   asset/originals folders — tracking them is deliberate.
3. Stage everything: `git add -A` (minutes at this scale — run it in the
   background, be patient, don't ctrl-C halfway).
4. Review the shape, not every line: `git status --porcelain | wc -l`, then
   confirm no staged path is inside `.godot/` or `builds/`.
5. Commit:
   `git commit -m "Asset sync: reconcile 7/2 -> 7/18 reorgs (moves + new art)"`
   (end the message with the standard Co-Authored-By line).
6. Verify `git status` is clean apart from ignored noise. Done. Future
   session-end commits (now a protocol rule) stay small from here.

## Notes
- `NOtes/Characters.docx` shows modified — that's John's own edit; include it.
- If the single commit is unbearably slow, chunk it: `git add assets/sprites`
  → commit, `git add -A` → commit. Two commits is fine.
- Git LFS migration would shrink clones but rewrites history — OPTIONAL,
  separate decision, ask John first. Not needed for a local safety net.
- After this, `git log --follow <file>` works for tracing any asset's moves.
