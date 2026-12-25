#!/usr/bin/env bash
# Static and executable checks for the Mentor Claude Code/Codex portability contract.
set -euo pipefail

plugin_root="$(cd "$(dirname "$0")/.." && pwd -P)"

python3 - "$plugin_root" <<'PY'
import ast
import hashlib
import json
import re
import sys
import textwrap
from pathlib import Path

root = Path(sys.argv[1])
manifest = json.loads((root / "plugin.json").read_text())
assert manifest["extensions"]["com.openai"]["hooks"] == []
assert manifest["extensions"]["com.google.antigravity"]["hooks"] == ["./hooks.json"]
assert manifest["extensions"]["com.google.antigravity"]["logo"] == "assets/logo.png"
assert (root / "assets" / "logo.png").is_file()
assert (root / "hooks.json").is_file()
assert (root / "adapters" / "antigravity" / "hook-adapter.sh").is_file()

capabilities = json.loads((root / "capabilities.json").read_text())
assert capabilities["tier"] == "multi-enhanced"
assert capabilities["hosts"]["claude"]["status"] == "supported"
assert capabilities["hosts"]["codex"]["status"] == "supported"
assert capabilities["hosts"]["codex"]["hooks"] is False
assert capabilities["hosts"]["antigravity"]["status"] == "supported"
assert capabilities["hosts"]["antigravity"]["hooks"] is True
workflows = {workflow["name"]: workflow for workflow in capabilities["workflows"]}
tracking = workflows["planning"]["fallback"]
for declaration in (
    "Claude-only hooks:",
    "per-prompt plan pointer (prompt-advisories.sh)",
    "SessionStart re-attachment (plan-reattach.sh)",
    "automatic hook-recorded plan_sha256 hashes on Write/Edit (plan-open.sh)",
    "plan-state.sh record-write <slug>",
    "drift <slug> (known/changed/unknown)",
    "portable record-write, drift and tick commands",
):
    assert declaration in tracking, declaration
for host in ("claude", "codex", "antigravity"):
    assert workflows["planning"][host]["status"] == "supported"

hooks = json.loads((root / "hooks" / "hooks.json").read_text())["hooks"]
assert len(hooks["SessionStart"]) == 1
reattach = hooks["SessionStart"][0]
assert "matcher" not in reattach  # Includes clear/fork as well as startup/resume/compact.
assert reattach["hooks"][0]["command"] == 'bash "${CLAUDE_PLUGIN_ROOT}/hooks/plan-reattach.sh"'
assert (root / "hooks" / "plan-reattach.sh").is_file()
assert len(hooks["UserPromptSubmit"]) == 1
prompt_hook = hooks["UserPromptSubmit"][0]["hooks"][0]["command"]
assert prompt_hook == 'bash "${CLAUDE_PLUGIN_ROOT}/hooks/prompt-advisories.sh"', prompt_hook
assert (root / "hooks" / "prompt-advisories.sh").is_file()

skills = sorted((root / "skills").glob("*/SKILL.md"))
assert len(skills) == 8, len(skills)
skill_names = {skill.parent.name for skill in skills}
for workflow in workflows.values():
    assert set(workflow["skills"]) <= skill_names, workflow["name"]
assert workflows["planning"]["skills"] == ["planning", "grilling"]
assert workflows["delivery"]["skills"] == ["shipping", "merging"]
assert "Retrospective:" not in tracking
retro_flow = workflows["retrospective"]
assert retro_flow["skills"] == ["retrospective"]
for host in ("claude", "codex", "antigravity"):
    assert retro_flow[host]["status"] == "supported"
assert "skills/planning/references/playbooks.md" in tracking
assert "software-change reference" in workflows["delivery"]["fallback"]
mapped_skills = [name for workflow in workflows.values() for name in workflow["skills"]]
assert len(mapped_skills) == len(set(mapped_skills))

references = root / "skills" / "planning" / "references"
playbooks = references / "playbooks"
new_playbook_names = ("investigation", "hillclimb", "prototype", "deployment")
playbook_names = ("software-change", *new_playbook_names)
overlays = [playbooks / f"{name}.md" for name in playbook_names]
slots = (
    "Research directives",
    "Definition of done",
    "Extra always-pause items",
    "Deliver mode",
    "Evidence kinds",
    "Run rules",
)
assert {path.stem for path in playbooks.glob("*.md")} == set(playbook_names)
assert not list(playbooks.rglob("SKILL.md"))
for skill in [*skills, *overlays]:
    text = skill.read_text()
    assert "Use a structured question UI when the host offers one" in text, skill
    assert "PLUGIN_ROOT" in text, skill
    assert "~/.claude/mentor/_no-repo" not in text, skill

for overlay in overlays:
    assert overlay.is_file(), overlay
    text = overlay.read_text()
    assert text.startswith("Overlay a mentor plan run loads when"), overlay
    assert not text.startswith("---\n"), overlay
    assert "## Host portability" in text, overlay
    required_slots = slots if overlay.stem in new_playbook_names else slots[:5]
    for number, slot in enumerate(required_slots, 1):
        assert re.search(rf"^#{{2,3}} {number}\. {re.escape(slot)}(?: |$)", text, re.M), (overlay, slot)
    assert overlay.stem in tracking, overlay.stem

software = overlays[0].read_text()
goal_check = software.split("- **Goal check**:", 1)[1].split("- **`Done when:`**", 1)[0]
assert "git rev-parse HEAD" in goal_check
assert "git status --porcelain --untracked-files=all" in goal_check
assert software.index('Skill(skill="mentor:shipping")') < software.index('Skill(skill="mentor:merging")')
assert "per-check evidence bundle in every verdict" in software
# Two blocks ship in ponytail's words: change one only together with its pin here and the
# source table in planning/references/rationale.md.
blocks = [textwrap.dedent(body) for _, body in re.findall(r"^( *)```text\n(.*?)^\1```$", software, re.M | re.S)]
assert [hashlib.sha256(block.encode()).hexdigest() for block in blocks] == [
    "f93a8309344fabd37325640a8378e49c216de078b10cab8b0905785f6f428d98",  # §4 review checklist
    "3a98caf21409ba999ac134660d68ff0e84648ec7c6b42d11d31227135ee918f9",  # §6 build rules
], "a ponytail block in software-change.md changed"
contract = " ".join((references / "verifier-contract.md").read_text().split())
merging = " ".join((root / "skills" / "merging" / "SKILL.md").read_text().split())
for text, declarations in (
    (" ".join(software.split()), (
        "Whoever builds a step that changes code, the main thread or a delegated builder, follows this block",
        "A delegated builder's brief carries the block and the two lines under it word for word",
        "never whether an approved step is built",
        "End the hand-back with what you skipped or did not check, any risk, and every `shortcut:` comment the change adds.",
        "the run logs what that ending names as one decision-log row and lists it in the Done review's leftovers.",
    )),
    (contract, (
        "when the PR matches a mentor plan and its diff changes code, also the **Review checklist**",
        "and the **Review-checklist findings** rule below, both verbatim",
        "only when all three hold: it has a concrete case; it is a bug, a security hole, data loss or a break at the expected load; and this PR introduced it, exposed it, or fixed it in one caller while the shared code stays broken.",
        "Stamp every other one `[NON-GOAL]`",
        "One `[GOAL]` finding fails the grade, even when the Goal check passes.",
    )),
    (" ".join((root / "skills" / "planning" / "SKILL.md").read_text().split()), ("or a `[GOAL]` gap in the delivery grade needs it",)),
    (" ".join((references / "run-and-recovery.md").read_text().split()), ("or the delivery grade (a `[GOAL]` gap) cannot pass without it",)),
    (merging, (
        "When a plan matches and the diff changes code, add the **Review checklist**",
        "With no plan matched, grade the diff against the PR description, without the checklist.",
        "inside a plan run, always the run's own plan",
        "Inside a plan run, the run never drops a `[GOAL]` finding itself",
        "One dispute per PR, and none on a host without subagents.",
    )),
):
    for declaration in declarations:
        assert declaration in text, declaration
rationale = (references / "rationale.md").read_text()
for declaration in ("commit `c018488`", "Copyright (c) 2026 DietrichGebert", "The above copyright notice and this permission notice shall be included in all"):
    assert declaration in rationale, declaration
retro_skill = root / "skills" / "retrospective"
retro = (retro_skill / "SKILL.md").read_text()
assert "the user's go-ahead to commit" in retro
assert "open, confirmed PR/MR whose body" in retro
assert "plan-state.sh begin-run <slug>" in retro
assert "Never merge, enable auto-merge" in retro
assert "PR review replaces plan approval" in retro
assert "kept local" in retro
assert "retro-pr-body-check.sh" in retro
assert "skip plan approval" in retro_flow["fallback"]
assert "Claude-only continuation" in retro_flow["fallback"]
assert "Codex follows the run in-thread" in retro_flow["fallback"]
assert "one independent grader" in retro
assert "Editing-only rationale" in retro
assert "never co-loaded" in retro
# Mentor lessons go upstream: never forked, drafted as one issue, filed only on a yes.
assert "**Mentor is the exception: never fork it.**" in retro
assert "only on the user's explicit yes after\nthe report" in retro
assert "never covers the mentor issue" in retro
assert "A headless run never asks and never files." in retro
for variant in ("Mentor issue proposed", "Mentor issue filed", "Mentor issue not filed (body below)", "Zero changes, mentor issue only"):
    assert f"| {variant} |" in retro, variant
synthesizer = (retro_skill / "references" / "synthesizer.md").read_text()
for declaration in ("- **Altitude (every finding routed to mentor):**", "**New playbook from one session.**", "**mentor was used**", "### Mentor proposals", "`leftover: mentor-gap`", "| altitude`"):
    assert declaration in synthesizer, declaration
for lens in ("lens-judgment", "lens-tooling", "lens-divergent"):
    lens_text = (retro_skill / "references" / f"{lens}.md").read_text()
    assert "Four finding shapes are valid:" in lens_text and "`new mentor playbook: <name>`" in lens_text, lens
mentor_issue = (retro_skill / "references" / "mentor-issue.md").read_text()
for declaration in ("**Never quote the session.**", "**Do quote mentor's own text**", "--issue", "--forbid"):
    assert declaration in mentor_issue, declaration
assert "only on the user's explicit yes" in retro_flow["fallback"]
assert "## Adding a playbook" in (references / "playbooks.md").read_text()

investigation = (playbooks / "investigation.md").read_text()
for declaration in ("read-only", "Cite every claim", "**measured**", "**inferred**", "**guess**", "Ship nothing."):
    assert declaration in investigation, declaration
hillclimb = (playbooks / "hillclimb.md").read_text()
for declaration in ("baseline and noise floor", "Before approval", "maximum attempt", "target met AND at least N attempts logged", "dead end, never", "software-change is the sole delivery owner", "a plateau is not a stop"):
    assert declaration in hillclimb, declaration
prototype = (playbooks / "prototype.md").read_text()
for declaration in ("goal is the prototype itself", "mid-plan fork", "previewing", "Name the decision", "observed comparison evidence", "Never ship prototype code"):
    assert declaration in prototype, declaration

index_text = (references / "playbooks.md").read_text()
deployment = (playbooks / "deployment.md").read_text()
for declaration in ("**Zero downtime**", "**Backward compatible**", "**Zero user interruption**", "**deploy grant**", "`safe: no`", "sole delivery owner", "A gate breach rolls back and stops", "never covers secrets"):
    assert declaration in deployment, declaration
for exclusion in ("fix to a deploy script",):
    assert exclusion in index_text, exclusion

resources = ("evidence-graph", "lens-judgment", "lens-tooling", "lens-divergent", "synthesizer", "rationale", "pr-body", "mentor-issue")
for name in resources:
    resource = retro_skill / "references" / f"{name}.md"
    assert resource.is_file(), resource
    if name not in ("evidence-graph", "rationale", "pr-body", "mentor-issue"):
        assert "Open this brief with the plan-level Goal: line verbatim" in resource.read_text(), resource
    if name != "rationale":
        assert f"references/{name}.md" in retro, name
# Every relative Markdown link in the moved bodies/resources must resolve.
for resource in [*overlays, retro_skill / "SKILL.md", *(retro_skill / "references").glob("*.md")]:
    for link in re.findall(r"\]\(([^)]+)\)", resource.read_text()):
        if not re.match(r"[a-z]+:|#", link):
            assert (resource.parent / link.split("#", 1)[0]).is_file(), (resource, link)

index = (references / "playbooks.md").read_text()
indexed = dict(re.findall(r"^\| ([a-z-]+) \| Loads when.*\]\(([^)]+)\) \|$", index, re.M))
assert set(indexed) == set(playbook_names)
for name, relative_path in indexed.items():
    assert relative_path == f"playbooks/{name}.md", relative_path
    assert (references / relative_path).is_file(), relative_path
    alias = f"playbook-{name}"
    assert not (root / "skills" / alias).exists(), alias
assert re.search(r"`playbook-software-change` to \*\*software-change\*\*", index)
assert "`playbook-retrospective` belongs to the" in index and "../../retrospective/SKILL.md" in index
for exclusion in ("how/why question outside a plan loads nothing", "plain fix with no metric", "mid-plan fork", "previewing"):
    assert exclusion in index, exclusion
assert "after `## Playbook:` or on the next non-empty line after `## Playbook`" in index
assert "Both aliases work in either format" in index
assert "leave old plans unchanged" in index

harness = (root / "evals" / "harness.py").read_text()
assert 'args[0] in ("claude", "codex", "antigravity")' in harness
assert '".agents"' in harness
assert '"codex", "exec"' in harness
assert '"agy", "-p"' in harness
registry = next(node for node in ast.parse(harness).body
                if isinstance(node, ast.Assign) and any(isinstance(target, ast.Name) and target.id == "SKILLS" for target in node.targets))
assert set(ast.literal_eval(registry.value)) == skill_names

evals = json.loads((root / "evals" / "evals.json").read_text())
assert set(evals["skills_in_play"]) == skill_names
assert all(case["expected"] in skill_names | {"none"} for case in evals["evals"])
direct_plan = next(case for case in evals["evals"] if case["id"] == 20)
assert direct_plan["expected"] == "planning"
assert all(case["expected"] == "retrospective" for case in evals["evals"] if case["id"] in (77, 78, 79, 80))
planning = (root / "skills" / "planning" / "SKILL.md").read_text()
description = planning.split("---", 2)[1]
for trigger in ("lessons learned", "reflect on this session", "turn this session into a skill"):
    assert trigger not in description, trigger
assert "(the\n  retrospective skill)" in description or "(the retrospective skill)" in " ".join(description.split())
assert "batch harvesting across sessions (loom)" in " ".join(description.split())
retro_description = " ".join(retro.split("---", 2)[1].split())
for trigger in ("retro", "retrospective", "reflect on this session", "lessons learned", "turn this session into a skill"):
    assert trigger in retro_description, trigger
assert "batch harvesting across many sessions" in retro_description
command = (root / "commands" / "retro.md").read_text()
assert "the user's go-ahead to commit" in command
assert 'Skill({"skill": "mentor:retrospective"})' in command
assert 'mentor:planning' not in command
assert "The go-ahead does not cover the mentor issue" in command

for host in ("claude", "codex", "antigravity"):
    adapter = (root / "adapters" / host / "README.md").read_text()
    assert "../../skills/planning/references/playbooks.md" in adapter, host
    for name in playbook_names:
        assert f"../../skills/planning/references/playbooks/{name}.md" in adapter, (host, name)
    for reference in ("principles.md", "verifier-contract.md"):
        assert f"../../skills/planning/references/{reference}" in adapter, (host, reference)
    assert "#decision-maker" in adapter and "#implement" in adapter, host
    assert "save `verdicts/step-N.md` → PASS row → `record-write` → tick" in adapter, host

# Codex retains the explicit serial fallback, including verdict-gated self-graded ticks.
codex = (root / "adapters" / "codex" / "README.md").read_text()
assert "`Grading: self-graded` PASS can tick when subagents are unavailable" in codex
assert "a saved Grading: self-graded PASS can tick when subagents are unavailable" in tracking

readme = (root / "README.md").read_text()
skill_table = readme.split("| Skill | What it does |", 1)[1].split("\n\n", 1)[0]
assert set(re.findall(r"^\| `([a-z-]+)` \|", skill_table, re.M)) == skill_names
reference_table = readme.split("| Reference | What it supplies |", 1)[1].split("\n\n", 1)[0]
assert set(re.findall(r"^\| \[([a-z-]+)\]", reference_table, re.M)) == set(playbook_names)
for resource in (root / "README.md", *(root / "adapters" / host / "README.md" for host in ("claude", "codex", "antigravity"))):
    for link in re.findall(r"\]\(([^)]+)\)", resource.read_text()):
        if not re.match(r"[a-z]+:|#", link):
            assert (resource.parent / link.split("#", 1)[0]).is_file(), (resource, link)
PY

python3 -m unittest discover -s "$plugin_root/evals" -p test_harness.py

printf 'PASS mentor dual-host contract\n'
