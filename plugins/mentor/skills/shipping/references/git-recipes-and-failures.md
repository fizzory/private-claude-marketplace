# Shipping git recipes and failure modes

Read this reference for the exact shell commands in Steps 2, 3, and 5B, push rejection
recovery, and the failure-modes table.

## Step 2 — Clean-check and untracked-baseline script

```bash
# Re-derive: every Step is a separate Bash call, so Step 1's variables are gone.
# `git -C ""` silently falls back to cwd, so an unset $repo_root looks fine and isn't.
repo_root="$(git rev-parse --show-toplevel)"
branch="$(git -C "$repo_root" rev-parse --abbrev-ref HEAD)"
base="$(git -C "$repo_root" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||')"
[ -n "$base" ] || base="$branch"

# --untracked-files=no on purpose: untracked files cannot be pushed, so blocking on them
# bricks repos with local artifacts (.temp/, .venv, caches). Staged adds and unmerged
# paths are still blocked.
dirty="$(git -C "$repo_root" status --porcelain --untracked-files=no)"
[ -n "$dirty" ] && {
  printf '%s\n' "$dirty" >&2
  echo "Working tree has uncommitted changes. Commit or stash them, then re-invoke /mentor:ship." >&2

  # Marketplace redirect: when branch == base and every dirty path under plugins/ names
  # one plugin, mention the marketplace publish workflow while still aborting here.
  if [ -f "$repo_root/.claude-plugin/marketplace.json" ] && [ "$branch" = "$base" ]; then
    plugin="$(printf '%s\n' "$dirty" | sed -n 's#^.. plugins/\([^/]*\)/.*#\1#p' | sort -u)"
    [ "$(printf '%s\n' "$plugin" | grep -c .)" = 1 ] &&
      echo "This is a change to plugins/$plugin/ — scripts/marketplace publish $plugin --bump <patch|minor|major> prepares the versioned release and host projections in one pass; that may be the better fit than a manual commit here." >&2
  fi
  exit 1
}

# Persist untracked baseline in /tmp (never .mentor/, which may not exist in repos that
# never used mentor planning). Truncate unconditionally so stale baselines cannot leak.
baseline="${TMPDIR:-/tmp}/mentor-ship-untracked-$(printf '%s' "$repo_root" | cksum | cut -d' ' -f1)"
git -C "$repo_root" ls-files --others --exclude-standard | tee "$baseline"
```

## Step 3 — Post-simplify scope diff script

Subtract Step 2's baseline from the untracked side only (tracked diffs cannot contain
pre-existing files). Use `ls-files --others --exclude-standard` in both places —
`git status --porcelain` collapses directories to `?? dir/`, which breaks `comm`:

```bash
repo_root="$(git rev-parse --show-toplevel)"
base="$(git -C "$repo_root" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')"
[ -n "$base" ] || base="$(git -C "$repo_root" rev-parse --abbrev-ref HEAD)"
feature_files="$(git -C "$repo_root" diff --name-only "origin/${base}...HEAD" | sort -u)"
# Braces + the pipe INSIDE the substitution. `v=$(a; b) | sort -u` pipes the
# assignment's stdout to sort and runs the whole thing in a subshell, so v is
# never set in this shell at all — the comparison below then silently sees nothing.
tracked_diff="$(git -C "$repo_root" diff --name-only HEAD | sort -u)"

# Subtract Step 2's baseline from the untracked side only — tracked_diff can't contain
# a pre-existing file (it was never dirty against HEAD to begin with). Same deterministic
# path as Step 2's write; a missing baseline (Step 2 didn't run this turn) fails OPEN with
# a warning rather than silently trusting a stale one from an earlier ship — reusing a
# stale baseline would hide genuinely new untracked files, the opposite and worse failure.
baseline="${TMPDIR:-/tmp}/mentor-ship-untracked-$(printf '%s' "$repo_root" | cksum | cut -d' ' -f1)"
if [ -f "$baseline" ]; then
  new_untracked="$(comm -13 <(sort -u "$baseline") <(git -C "$repo_root" ls-files --others --exclude-standard | sort -u))"
else
  echo "WARNING: no Step 2 baseline found — treating every untracked file as new." >&2
  new_untracked="$(git -C "$repo_root" ls-files --others --exclude-standard | sort -u)"
fi
simplify_files="$(printf '%s\n%s\n' "$tracked_diff" "$new_untracked" | sort -u)"
```

- Every dirty file in `feature_files`: auto-commit without prompting —
  `chore(simplify): refactor before ship` — and surface `git diff HEAD~1 --stat`.
- Any file outside `feature_files`: show the list and ask via `AskUserQuestion`: include
  in-scope only (Recommended) / include all / abort (plan run: #plan-run).

## Step 5B — Push rejection recovery

```bash
repo_root="$(git rev-parse --show-toplevel)"
branch="$(git -C "$repo_root" rev-parse --abbrev-ref HEAD)"
git -C "$repo_root" push -u origin "$branch"
```

Read which rejection git printed — the two have opposite fixes:

- **`! [rejected] … (non-fast-forward / fetch first)`**: remote moved. Surface it and ask
  whether to `git pull --rebase origin "$branch"` and retry, or stop.
- **`! [remote rejected]`**: server refused (rebase cannot help). When the reason names a
  hook or protected branch (`pre-receive hook declined`, `protected branch hook declined`,
  `GH006`), cut a feature branch from HEAD (`git switch -c <type>/<slug>`) and redo via
  **5A**; if you were on `$base`, run `git branch -f "$base" "origin/$base"` so `$base`
  does not double-count those commits on the next ship. Any other remote rejection
  (`cannot lock ref`, quota): surface and stop.
- **Never force-push.**

## Failure modes

| Situation | What to do |
|---|---|
| Detached HEAD | Abort — check out a branch first. |
| On the default/integration branch (`branch` = `base`) | Step 1 asks first: cut a feature branch and re-invoke (recommended), or push straight to `origin/<branch>` with no PR. Never offer 5A — the PR/MR cannot open and the push lands first. |
| Dirty tree at Step 2 | Abort — the *user* commits or stashes, then re-invokes; ship never branches, stages or commits to clear it. Untracked-only is NOT dirty; report it and continue. |
| Tempted to watch CI after the push | Stop and hand to `/mentor:merge`. Never a `seq`/`sleep` poll loop — one bounded call or none. |
| Simplify edited out-of-scope files | Ask before committing. |
| Tests fail | Default: stop; branch intact for iteration. |
| A test command with its own `cd` ran unconfined | cwd persists across Bash calls, so later `git add <path>` fails with `pathspec did not match any files`. Wrap it — `(cd "$repo_root" && <cmd>)` — and re-derive `repo_root` in any block that moved. |
| Tempted to dispatch an Agent to run `/simplify` | Keep Step 3 in-thread. The delegate commits its own result and returns "done", so the clean check, out-of-scope question, and Step 4/5 gates all silently never run. |
| Push rejected | `! [rejected]` (non-fast-forward) → offer `pull --rebase` + retry, or stop. `! [remote rejected]` (server hook / protected branch) → cut a feature branch and redo via 5A, then realign `$base` to `origin/$base`. Never force-push. |
| `gh pr create` fails: PR already exists for this branch | Do NOT open a duplicate — print the existing PR's URL (`gh pr list --head "$branch"`) and confirm with the user it now contains what they meant to ship (Step 1's ownership answer applies). |
| MR/PR creation fails (other) | The branch is already pushed and safe — print the compare URL. |
| Shipped a marketplace repo; user asks "was it published?" | Ship pushes the branch; it never releases the plugin. Step 7's marketplace block names any plugin with commits after its last manifest bump — answer from that line. |
