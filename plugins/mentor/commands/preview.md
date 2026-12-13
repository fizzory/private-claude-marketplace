---
description: Review a plan or any subject as one scenario-based HTML page — mockups of every surface with each change marked, edge cases, sequence and data diagrams (merged deltas for a plan), and open questions asked in chat
argument-hint: [subject or plan slug]
allowed-tools: [Bash, Read, Grep, Glob, Skill, Task, AskUserQuestion, Write, Edit, Artifact]
---

# mentor — preview

Build (or refresh) **one review page** for a plan or any other subject: one scrolling page with a contents sidebar that shows what changes on three layers. A change strip opens it. The UI layer mocks up every surface each scenario reaches, with each edge case as its own card and a mark on each changed element. The Sequence layer holds one merged delta diagram per changed flow, plus an architecture delta when topology moves. The Data layer holds the changed data and contracts. To review lists the open questions and the decisions marked for review. Only the layers the subject changes appear. Every card has a comment box with Copy, and open questions come back to chat one at a time.

Immediately call `Skill({"skill": "mentor:previewing"})` and follow it end to end. It resolves the
subject (argument → newest mentor plan → current conversation) and a stable subject slug, plans
the sections, inventories every surface, settles diagram-design once, writes the page's parts (one writer for a small page, workers for a large one), assembles and checks `.mentor/reviews/<subject-slug>/review.html`, opens it, offers once
per build to publish it, and then asks the open questions; a run that finds the page current rebuilds
nothing and does neither. No planning session is required, and an armed plan
gate is no obstacle (the `.mentor/` tree is gate-exempt).

The argument below is **optional** — a subject (free text, a path, or a plan-slug substring):

$ARGUMENTS
