# Private Agent Marketplace

Marketplace repo hosting plugins under `plugins/<name>/` for Claude Code,
Codex, and Antigravity. `AGENTS.md` defines the host-neutral maintenance
contract; use `scripts/marketplace` rather than treating a Claude-only catalog
as the source of truth.

## Rules

### Skill quality gate (MANDATORY)

**Always invoke `/skill-creator:skill-creator` before creating or modifying ANY skill** (`SKILL.md` or its supporting files, in any plugin under `plugins/*/skills/`).

- Applies to: creating a new skill, editing an existing skill's `SKILL.md`, changing its frontmatter/description, or restructuring its references/evals.
- The skill-creator skill controls the workflow — follow its guidance for structure, description/triggering quality, and evals rather than editing skill files ad hoc.
- This applies even when another workflow (e.g. a retrospective or automated skill update) is driving the change: load `/skill-creator:skill-creator` first, then proceed.
- Exceptions: pure version-number bumps and typo-only fixes that don't touch behavior or the description may skip it.

### Plugin core concept gate (MANDATORY)

**Before any change or maintenance under `plugins/<name>/`, read that plugin's pinned core
concept in `AGENTS.md` (`## <Plugin> core concept`) and keep the change inside it.** A change
that contradicts it amends the pinned section first, in the same commit, named in the commit
body; headless automation never amends one and reports the conflict instead. A plugin
regrows away from its purpose one defensible change at a time, and nothing else in the repo
checks for that. See `AGENTS.md` → "Plugin core concepts".

### Skill prose convention (mentor and any skill that grows by accretion)

When adding or amending a rule in a plugin `SKILL.md`, put the **imperative rule plus one
sentence of why** in `SKILL.md`, and the **incident narrative / mechanism essay** in that
skill's `references/rationale.md`, pointed at by heading name.

- Rationale files load only when someone edits the skill or is about to override a rule;
  `SKILL.md` loads on every invocation, so narrative there is paid for on every run.
- This binds automated contributors too — an automated pass harvesting a new rule
  appends the story to `references/rationale.md`, never to `SKILL.md`.
- See `plugins/mentor/README.md` → "Where a new rule goes" for the full convention.

### Instruction hygiene gate (MANDATORY)

**Always run `/prune-instructions [plugin]` before `git commit`/`git push`/publish on any change under `plugins/<name>/`, `.claude/`, `CLAUDE.md`, or `AGENTS.md`.** A change leaves its debt in the files it did *not* touch — stale pointers, a rule now stated in three places, a root rule that contradicts the new default, narrative every future run pays for — and nothing else in this repo reads the instruction corpus as a whole.

- It dispatches read-only `instruction-hygiene-auditor` agents by lens, auto-applies the mechanical fixes (dead references, missed renames, narrative relocated to `references/rationale.md`), and asks before deleting or merging any rule. It never stages or commits.
- **Order:** `/prune-instructions` (edits) → `/verify-plugin-edits <plugin>` (validates the result)
  → commit/publish. Reversed, this pass's own edits ship unchecked. `/verify-plugin-edits <plugin>`
  covers `plugins/<name>/` only — for a root-only change to `.claude/**` or `CLAUDE.md` (including
  this gate's own files) run `scripts/verify-plugin-edits --root` (or
  `/verify-plugin-edits --root`), which runs `.claude/hooks/tests/*.sh`. No mechanical check
  reads `AGENTS.md`; an `AGENTS.md`-only change goes from this pass straight to commit. Mixed
  changes run `<plugin>` for each touched plugin plus `--root`.
- Applies even when a skill or release flow is driving the release (`/mentor:ship`, `scripts/marketplace publish`) — the `instruction-hygiene-gate.sh` hook reminds you at the commit if it hasn't run this session.
- Unattended callers never prompt: headless automation applies the safe fixes and defers every decision into the commit body, unapplied.
- Distinct from the two neighbouring checks — don't substitute one for another: this pass is the only one that judges whether the corpus is still coherent and lean, and the only one that edits.
- Exceptions: pure version-number bumps and typo-only fixes that don't touch behavior (same exception as the gates above).
- See `.claude/skills/instruction-hygiene/references/rationale.md` for why the order, the auto-apply line, and the never-auto-delete-a-rule rule are where they are.

### Plugin-edit verification gate (MANDATORY)

**Always run `scripts/verify-plugin-edits <plugin>` (or the thin
`/verify-plugin-edits <plugin>` facade) before `git commit`/`git push` on any
change under `plugins/<name>/`.**

- Applies to: any commit touching `plugins/<name>/` — skill edits, script edits, hook edits,
  manifest edits, version bumps, README updates.
- Fix every reported FAIL before committing. The canonical checker validates
  marketplace metadata, plugin tests, and available skill/host validation; it is
  the only release check shared by Claude Code, Codex, and Antigravity. Don't
  re-derive a subset by hand (`python3 -m json.tool`, ad hoc `grep`, eyeballing
  a diff).
- Applies even when a skill (retrospective, skill-creator, shipping, etc.) is driving the change: run this command as the last step before the commit, not instead of it.
- Runs **after** `/prune-instructions` (gate above) for edits under `plugins/<name>/`, so the hygiene pass's own edits there are covered rather than shipping unvalidated. The plugin verifier's `<plugin>` mode does not cover `.claude/**` or root `CLAUDE.md` changes; those run `scripts/verify-plugin-edits --root`.
- Exceptions: typo-only fixes that don't touch behavior may skip it. Pure version-number bumps are
  not exempt; run this gate on the final versioned plugin and generated host projections before
  commit/push.

### Git staging safety (MANDATORY)

Whole-directory staging in this repo has previously swallowed unrelated uncommitted edits mid-session. Before running `git add`/`git commit` on any change in this repo:

1. Never `git add -A` or `git add .` — stage only the exact files you intend to commit (e.g. `git add plugins/mentor/plugin.json .claude-plugin/marketplace.json`).
2. Immediately before committing, run `git status --porcelain` / `git diff --cached --stat` and confirm every staged path is one you actually authored this session — if anything unexpected shows up, unstage and re-stage narrowly (`git add -p`) rather than committing blind.
