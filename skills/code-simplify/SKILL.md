---
name: code-simplify
description: Simplify and converge an implementation—whether a feature, module, responsibility, or recent change—toward the simplest, most efficient design that satisfies the requirement from first principles. Use when code has accumulated patches, special cases, unnecessary layers, redundant representations or state transitions, displaced old implementations, duplication, hot-path waste, or obsolete tests.
---

# Code Simplify

## Overview

Derive the simplest, most efficient end-state design that satisfies the requirement and real constraints, then converge the affected implementation to it instead of polishing or stacking patches.

**Core principle:** start from first principles (requirement, final contract, and real constraints), not from patch history. Remove both unnecessary structure and displaced old implementations or workarounds whose reason for existing has disappeared.

**Success criterion:** materially reduce the concepts, synchronized states, branches/special cases, representation conversions, cross-module agreements, or whole-path runtime costs needed to satisfy the contract, without merely shifting complexity or cost elsewhere. Fewer lines or modules alone is not success; retain a design when no justified simplification improves it.

**Local implementation preference:** prefer deletion and reuse over adding abstractions (`delete > reuse > merge > abstract`), after choosing responsibility and interface boundaries. A deeper module that removes coordination from several callers can be simpler overall.

## Required Background

Use [codebase-design](../codebase-design/SKILL.md) for module interfaces, responsibility boundaries, and the deletion test. If the affected design needs deeper architectural exploration, consult [improve-codebase-architecture](../improve-codebase-architecture/SKILL.md) within the same scope; this does not authorize a repository-wide refactor.

When editing source code, load the matching language-specific coder skill:
- mostly `.go` changes -> `go-coder`
- mostly `.rs` changes -> `rust-coder`
- mixed-language changes -> apply the matching coder skill rules per file type

If no language-specific coder skill exists, still follow this workflow and stay consistent with the repo's local rules.

## Guardrails

- **Scope guard:** operate on the target requirement/responsibility and its affected design seam, including related unchanged code and consumers. Avoid unrelated refactors outside that seam. If the simplest coherent design requires a large expansion beyond the authorized scope, obtain user buy-in or report it as a separate refactor.
- **Behavior guard:** do not drop externally visible contracts just because the code looks simpler without them. Keep required error context, logging fields, metrics, protocol behavior, concurrency or lifecycle constraints, and real compatibility guarantees unless intentionally changing that behavior.

## Workflow

1. Identify the target requirement and affected responsibilities:
   - Treat an explicitly named feature, requirement, module, or responsibility as a first-class target—no `git diff` is required.
   - If the user targets a recent patch, branch, PR, or working-tree change (or did not name a module), use `git diff`, `git diff HEAD`, or the requested range *only* as a clue to locate the affected responsibilities—never as a prerequisite or the boundary of reasoning. Ask only if no clear target can be determined.
   - Trace affected entrypoints, callers, data flow, and lifecycle end to end through the complete implementation, including unchanged code.
2. Establish the requirement, final contract, and real constraints:
   - Identify the actual user/system requirement, real consumers, observable behavior, invariants, and their natural owners. Existing code, patch history, references, and tests are evidence, not requirements by themselves.
   - Distinguish required external, persisted-data, rolling-deployment, and released-version compatibility from internal contracts whose consumers move together. Preserve actual operational and performance constraints.
3. Launch three review subagents in parallel by default:
   - **Overall design (first-principles, diff-free by default):** reviews responsibilities, interfaces, representations, state transitions, invariant ownership, and patch accumulation using step 4. Give this reviewer the requirement/final-contract assessment, repository instructions, and the **complete current implementations**, callers, tests, configuration, documentation, and lifecycle/data-flow context—**omit `git diff` and patch history by default** so it evaluates the end state fresh without patch-anchoring bias.
   - **Old implementation retirement:** traces displaced or superseded paths, workarounds, redundant fallbacks/flags, and unmigrated consumers using step 5. Give it the complete implementation context, plus change/diff context when entering from a recent change.
   - **Local quality:** reviews reuse, clarity, whole-path efficiency, and test alignment on the surviving implementation using steps 7–8. Treat findings as provisional where design or retirement decisions remove or reshape the code.
   - Provide source paths and allow further tracing; a diff-only packet or coordinator summary is insufficient. Reviewers return evidence-backed findings and proposed changes without editing shared files. If subagents are unavailable or the user requests a local pass, perform the same three reviews locally.
4. Evaluate the overall design from first principles before local code quality:
   - Ask: given only the requirement, final contract, and real constraints, what is the simplest, most efficient design from scratch? Compare that design directly with the current end-to-end implementation; a formal design document is unnecessary for a small scope.
   - Look explicitly for **patch stacking**: accumulated special cases, flags, adapters, fallback branches, or defensive workarounds added to cope with an earlier design shape. Replace the patch stack with the simpler coherent design rather than polishing individual patches.
   - Examine why each layer and interface exists. Does it encapsulate a responsibility, or make callers coordinate execution order and understand internals? Can an invariant have one natural owner, so callers need fewer agreements, without creating an unrelated catch-all module?
   - Follow representations and state transitions end to end. Can one authoritative representation replace conversions, duplicate fields, caches, or synchronization? Can clearer ownership or lifecycle remove intermediate states and invalid combinations?
   - Keep distinct representations, states, and seams only when real protocol, persistence, concurrency, or performance constraints justify them. Do not merely hide the same complexity behind a new interface.
5. Trace and retire obsolete or displaced implementations:
   - Identify paths, adapters, caller prechecks, fallback or compensation logic, cached state, feature flags, events, configuration, and supporting tests or documentation whose purpose is now fulfilled elsewhere or no longer needed by the final design.
   - For each candidate, identify its original purpose and whether the final design still needs that purpose fulfilled separately. An implementation can be obsolete while still called and tested; determine whether consumers need its contract or simply have not migrated.
   - Migrate affected internal consumers to the surviving design, then remove the displaced implementation and its supporting artifacts within the authorized scope. Preserve genuinely lagging consumers and required compatibility; record concrete blockers to retirement.
   - Before removing a check, state, or recovery path as redundant, verify that the surviving owner provides the same required guarantee for all supported callers and relevant failure paths.
6. Collect all three reviews and reconcile their findings. Resolve design and retirement decisions before applying local polish, discarding findings about code that will disappear. Apply justified changes within the authorized scope, or report recommendations for a review-only request. Do not invent redesigns or churn just to satisfy the workflow.
7. Clean up and optimize the surviving implementation where it adds value:
   - Reuse existing capabilities and consolidate duplicate logic. Tighten interfaces when doing so reduces caller knowledge; replacing parameters with a config object is not inherently simpler.
   - Check whole-path costs: allocations and copies, repeated parsing or IO, scan bounds, lock contention, concurrency, and resource growth or cleanup. Preserve meaningful no-change signals and avoid existence prechecks that only add a TOCTOU window.
   - Remove comments that restate code or narrate patch history; retain explanations of purpose, invariants, compatibility, and non-obvious reasoning.
8. Reconcile tests and documentation with the final contract:
   - Preserve coverage of distinct current guarantees, including regression, concurrency, lifecycle, and failure behavior. Before deleting or merging that coverage, identify a surviving or replacement test.
   - Tests solely for a retired contract or patch workaround need no replacement once consumer dependencies are resolved. If they also protect a current invariant, retain that coverage through a supported entrypoint.
   - Remove intermediate scaffolding and obsolete implementation-shape assertions; merge duplicate cases only when it improves clarity. A test's age or origin in TDD is not a reason to delete it.
9. Verify the resulting design with applicable repository checks, scaled to the scope. Check preserved contracts through surviving entrypoints and confirm that retired paths have no remaining consumers or stale configuration references. Report material simplifications and concrete retirement or scope blockers; if no changes are justified, say so.

## Example

A feature has evolved through several patches: callers pre-validate state, set intermediate flags, invoke an executor, and run compensation callbacks on partial failure, even though a single owner now has all the state needed to enforce the invariant atomically.

Reviewing only the latest diff might clean up a helper while leaving the layered flags, caller prechecks, and compensation hooks intact. Starting from the requirement and current end-to-end code instead reveals the patch stack: consolidate the invariant in its natural owner, migrate internal callers to the smaller interface, delete the displaced flags, checks, callbacks, and obsolete tests, preserve any distinct recovery guarantee still needed, and verify behavior through supported entrypoints.
