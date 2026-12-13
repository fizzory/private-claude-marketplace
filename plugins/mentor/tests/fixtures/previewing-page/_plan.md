# Previewing fixture: three layers

Goal: a review page shows what changes on the UI, the sequence and the data layer.

## Decision log

| # | use case | decision | why | evidence | result | review? |
|---|---|---|---|---|---|---|
| 1 | general | Playbook: software-change | the goal is a code change | `playbooks/software-change.md` | decided | optional |
| 2 | U1 | One `data-d` outline per mark | an outline never moves the box | overlay measurement | decided | needed |
| 3 | U2 | One merged delta diagram per flow | a pair makes the reader diff by eye | prototypes | decided | optional |
| 4 | U1 | Add-only hops draw one cell | Before is the After minus its outlines | change-by-design | decided | needed |
| 5 | U4 | The comment box is one line until used | 205 px per card today | reviewer-time | kept | optional |
