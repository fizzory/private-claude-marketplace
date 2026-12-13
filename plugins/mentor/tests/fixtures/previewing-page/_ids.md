# Preview ids — previewing-fixture
title: Previewing fixture: three layers
base: HEAD (the change is not in the tree yet)
built-from: plan.md · renderer: diagram-design profile=default
## Use cases
- U1 · "See what changes on a screen" · S1, S1a, S1b, S1c
- U2 · "See what changes in a flow" · S2
## Surfaces
### imports-web
family: web · primitive: P1 · group: screen · owner: product
### imports-cli
family: terminal · primitive: P2 · group: text · owner: product
### imports-email
family: email · primitive: P5 · group: payload · owner: product
## Flows
- seq-1 · "Build pipeline, today vs Rev 4" · also=S1a
## Questions
- Q1 · Which control fills the empty slot left of Export? · Recommended: none, close the gap
## Scenarios
### S1 — A hop changes a control
use_case: U1 · plan: Approach 2
trigger: approver opens a pending import → Approve replaces Skip
hops:
- h1 · imports-web · view=before+after
### S1a — A hop only adds
parent: S1 · use_case: U1 · takes: role=admin
trigger: an admin opens the imports list → an Export button appears
hops:
- h1 · imports-web · view=before after
### S1b — A text surface changes
use_case: U1
trigger: operator runs imports approve → the status line changes, an approver line is added
hops:
- h1 · imports-cli · view=before+after
### S1c — The frame is an iframe srcdoc
use_case: U1
trigger: approver opens the digest email → the status changes, an Approve link is added
hops:
- h1 · imports-email · view=before+after
### S2 — A flow gains, loses or changes steps
use_case: U2
trigger: builder runs a small subject → one merged delta sequence
