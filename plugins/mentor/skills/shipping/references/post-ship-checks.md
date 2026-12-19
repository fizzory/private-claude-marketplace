# Post-ship checks and offers (Step 7)

Read this reference when executing **Step 7** of `shipping` after the push succeeded.

## 1. Offer to save a hand-supplied test command (FIRST)

Run this **before** the marketplace and deploy-artifact checks so it is never skipped at
close-out. If Step 4 asked the user for a command (the auto-detect table missed, or a
prose candidate was confirmed) **and that command passed**, offer to record it as
`test_command` in `.mentor/config.json`. Never save a command that failed.

Save only here, after the push: `.mentor/config.json` is committed, so writing earlier
would dirty the tree before push. Say plainly in the offer that this file is committed and
ship will not commit it for them (see [rationale.md](rationale.md) → **Step 7 — why the test
command is saved after the push** and **Step 7 — how the config.json merge works**).

```bash
repo_root="$(git rev-parse --show-toplevel)"   # re-derive: separate Bash call
state_dir="$repo_root/.mentor"; config="$state_dir/config.json"
mkdir -p -m 700 "$state_dir"
if [ -f "$config" ]; then
  tmp="$(mktemp "${state_dir}/.config.XXXXXX")"
  jq --arg c "<the command that passed>" '.test_command = $c' "$config" > "$tmp" && mv "$tmp" "$config"
else
  jq -n --arg c "<the command that passed>" '{test_command: $c}' > "$config"
fi
```

Keep the merge through a temp file so other keys survive and a `jq` error leaves the
original intact. On the create branch, run `mentor_ensure_gitignore` (or create the config
only in a repo that already planned) so `plans/` and `reviews/` stay ignored.

## 2. Marketplace repos: report unreleased plugins

When `$repo_root` holds `.claude-plugin/marketplace.json`, shipping the branch and
publishing a plugin are two separate acts. Report any plugin with commits after its last
manifest bump — anchoring on the last manifest commit rather than a `$base...HEAD` range
(empty on an on-base 5B ship) or `origin/${base}...HEAD` (`origin/${base}...HEAD` is no
better — this runs *after* the push, which already fast-forwarded the remote-tracking
ref):

```bash
repo_root="$(git rev-parse --show-toplevel)"   # re-derive: separate Bash call
if [ -f "$repo_root/.claude-plugin/marketplace.json" ]; then
  for pj in "$repo_root"/plugins/*/.claude-plugin/plugin.json; do
    [ -f "$pj" ] || continue
    name="$(basename "$(dirname "$(dirname "$pj")")")"
    # The publish flow's bump commit is the last thing to touch this manifest, so it IS the
    # release marker: anything committed under the plugin after it is shipped-but-unreleased.
    bump="$(git -C "$repo_root" log -1 --format=%H -- "plugins/$name/.claude-plugin/plugin.json")"
    [ -n "$bump" ] || continue
    if [ -n "$(git -C "$repo_root" log --format=%H "$bump..HEAD" -- "plugins/$name/")" ]; then
      echo "$name is still at $(jq -r .version "$pj") — not released; run scripts/marketplace publish $name --bump <patch|minor|major>"
    fi
  done
fi
```

Every branch exits `0` (`if`, never trailing `[ … ] && echo`).

## 3. Report touched deploy artifacts

On feature branches (`$base != $branch`), surface any committed deploy artifact in one
line — never deploy or run a verification surface here. The pattern list is intentionally
hardcoded, not a `.mentor/config.json` key (an opt-in key nobody has populated yet fires
for nobody):

```bash
repo_root="$(git rev-parse --show-toplevel)"   # re-derive: separate Bash call
# Use origin/HEAD, NOT @{upstream} — push -u just pointed @{upstream} at origin/$branch.
base="$(git -C "$repo_root" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')"
branch="$(git -C "$repo_root" rev-parse --abbrev-ref HEAD)"
if [ -n "$base" ] && [ "$base" != "$branch" ]; then
  deployish="$(git -C "$repo_root" diff --name-only "$base"...HEAD -- \
    '**/supabase/functions/**' '**/fly.toml' '**/vercel.json' '**/serverless.yml' \
    '**/.github/workflows/deploy*.yml' '**/k8s/**' '**/kubernetes/**' '**/helm/**' \
    '**/terraform/**' 2>/dev/null)"
  if [ -n "$deployish" ]; then
    n="$(printf '%s\n' "$deployish" | wc -l | tr -d ' ')"
    verify_surface="$( { ls "$repo_root/.claude/skills" 2>/dev/null | grep -iE 'deploy|verify'
                          ls "$repo_root/.claude/commands" 2>/dev/null | sed 's/\.md$//' | grep -iE 'deploy|verify'
                        } | sort -u | paste -sd', ' - )"
    echo "$n committed file(s) touch a deploy artifact — deploying is separate from shipping: $(printf '%s' "$deployish" | tr '\n' ' ')${verify_surface:+ (once it's live, this repo's own $verify_surface covers verification)}"
  fi
fi
```

## 4. Never watch CI here

Do **not** watch checks, poll `gh run`, or `sleep` after the push. When the plan's own
`Done when:` requires a green CI run, report that `Done when:` as **outstanding on the
merge tail**, naming the run; `/mentor:merge` owns the one bounded watch.
