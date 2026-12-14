# Mentor issue draft

Use this shape for the one issue a retro may propose to mentor's maintainers: every
promoted lesson the retro cannot apply in mentor's own source checkout, and every
`leftover: mentor-gap`. The synthesizer's **Mentor proposals** block supplies
the title and every entry field; copy them, never invent one. The header's installed
version comes from your host adapter's **Mentor issue repo** lookup.

The reader is mentor's maintainer. They have no diff and no session, and must decide
where the change belongs and whether it is right. So each entry states the problem
before the proposal, quotes what mentor says today, and ends with a check they can run.
An entry can be handed to `/mentor:plan` as is: "What happened" becomes the plan's
Context and "Done when" its Goal check.

## Template

Title (kept in `evidence/delivery.json` → `mentor_issue.title`, not in the body):
`retro: <kind> — <what mentor should do, lowercase imperative>`, plus ` (+N more)` when
the issue has more entries. At most 80 characters, no trailing period.

Body (saved as `evidence/mentor-issue.md`):

```markdown
Mentor <installed version> on <Claude Code | Codex> · <kind of goal, plain words> · mentor parts used: <skills and playbooks> · session coverage: <full | partial>
Drafted by a mentor retro, filed with the user's approval.

## 1. <what mentor should do, imperative>

- **Kind:** principle | playbook: <name> | new playbook: <name> | skill: <name> | capability gap
- **What the user wanted:** <the goal, in generic words>
- **What happened:** <what the agent did and what it cost>
- **What mentor says today:** `<path inside the plugin>` → <heading>: "<quote>" — missing | did not fire | followed and wrong
- **Why it is not a one-off:** <the lesson restated without project nouns>; backing: <n> of 3 reviewers | a mentor rule failed
- **Why this home:** <why not a lower home, why not a higher one>
- **Proposed wording:**
  > <the text to add, in the target file's own shape>
- **Done when:** <situation or prompt> → <observable behaviour>
```

A **capability gap** entry has no wording to propose, because a retro never writes
machinery. It replaces **Why this home** and **Proposed wording** with three fields, in
this order, and keeps **Done when**:

- **Why prose cannot do it:** <what a written rule cannot see or enforce>
- **Smallest mechanism (suggestion):** <the hook, script, state or subcommand, in one line>
- **Until then:** <the prose workaround the retro could still apply, or "no workaround">

## Rules

1. **One issue per retro.** Number the entries from 1, most decision-changing first.
2. **Fields in this order, each label exactly as written**, at most 60 words a field;
   the Proposed wording at most 250.
3. **What mentor says today** names the file inside the plugin (for example
   `skills/planning/references/playbooks/deployment.md`) and its heading, quotes the
   closest rule, and ends with one verdict: `missing` (no rule covers it), `did not fire`
   (a rule covers it and was skipped), or `followed and wrong` (the rule ran and caused
   the problem). The verdict tells the maintainer whether to add, move or change text.
4. **Backing** is `<n> of 3 reviewers` or `a mentor rule failed`, the two ways a lesson
   clears the altitude bar in [synthesizer.md](synthesizer.md).
5. **Proposed wording follows the target's shape**, as a blockquote (fences are not
   allowed):
   - principle: the `principles.md` entry shape — a heading, `Apply when:`, the rule,
     `Why:`, `Home:`;
   - playbook: the numbered section it changes, named, then the text;
   - new playbook: its index sentence (`Loads when …`), then one line per numbered
     section (1. Research directives … 6. Run rules);
   - skill: the section heading, the imperative rule and one sentence of why (the
     narrative belongs in that skill's `references/rationale.md`).
6. **Never quote the session.** Paraphrase it in generic words: no task, repo, org,
   customer, person, hostname or ticket names. **Do quote mentor's own text**, with its path
   and heading; it is public, and it shows whether the rule was missing, silent or wrong.
7. **Leave the retro out.** No checks, decision log, coverage table, event ids, run words
   (epoch, Accepted, Rejected, Leftover) or `.mentor/` paths: they describe the retro,
   not mentor. Quoted mentor text (the **What mentor says today** line and the Proposed
   wording) may contain those words, because it is mentor's own text.
8. **Redact as for a PR body** ([pr-body.md](pr-body.md) → **Redaction and quotes**), and
   write no `#<digits>` reference. Rule 6, not the PR body's quote allowance, governs
   quoting.

## Check

Run the checker on the title and body before the question, and fix the draft (never the
check) until it passes:

```bash
bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/retro-pr-body-check.sh" --issue \
  --title "<title>" --forbid "<destination repo basename>" \
  --forbid "<remote owner>" --forbid "<git config user.name>" <body-file>
```

Pass one `--forbid` per destination repository, owner and author name the session
touched; a failure names the word to paraphrase away. Without the helper, perform and
record the same checks, and apply rule 6.
