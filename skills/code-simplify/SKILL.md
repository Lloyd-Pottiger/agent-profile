---
name: code-simplify
description: Use when simplifying, cleaning up, or de-bloating a patch, branch, PR, or changed diff before review or merge, especially when a change leaves unnecessary layers, representations, state transitions, or related old implementations whose purpose has disappeared, as well as duplicated code, hot-path waste, or redundant tests.
---

# Code Simplify

## Overview

Simplify the resulting design across the affected responsibilities. Use the diff as an entrypoint, not the boundary of reasoning.

**Core principle:** derive the simplest coherent design from the final contract, then remove both unnecessary new structure and related old implementations whose reason for existing has disappeared because of the change.

**Success criterion:** reduce the concepts, synchronized states, representation changes, or cross-module agreements needed to preserve the contract, without merely shifting complexity or cost elsewhere. Fewer lines or modules alone is not success; retain a design when no justified simplification improves it.

**Local implementation preference:** prefer deletion and reuse over adding abstractions, after choosing responsibility and interface boundaries. A module that removes coordination from several callers can be simpler overall.

## Required Background

Use [codebase-design](../codebase-design/SKILL.md) for module interfaces, responsibility boundaries, and the deletion test. If the affected design needs deeper architectural exploration, consult [improve-codebase-architecture](../improve-codebase-architecture/SKILL.md) within the same scope; this does not authorize a repository-wide refactor.

When editing source code, load the matching language-specific coder skill:
- mostly `.go` changes -> `go-coder`
- mostly `.rs` changes -> `rust-coder`
- mixed-language changes -> apply the matching coder skill rules per file type

If no language-specific coder skill exists, still follow this cleanup workflow and stay consistent with the repo's local rules.

## Guardrails

- **Scope guard:** follow the target responsibilities and assumptions altered by the change, including related unchanged code and its consumers. Simplify within that affected design seam; avoid unrelated refactors. If a coherent fix requires an unusually large expansion beyond it, obtain user buy-in or report it as a separate refactor.
- **Behavior guard:** do not remove externally visible contracts just because the code looks simpler without them. Keep required error context, logging fields, metrics, protocol behavior, concurrency or lifecycle constraints, and compatibility guarantees unless you are intentionally changing that behavior.

## Workflow

1. Locate the target and the affected responsibilities:
   - Use the requested patch, branch, or PR range. For working-tree changes, inspect `git diff`; include staged edits with `git diff HEAD` when present.
   - An explicitly named module or responsibility is also a valid target without a diff. Otherwise use the area identified earlier in the conversation; ask only if no clear target exists.
   - Trace affected entrypoints, callers, data flow, and lifecycle through related unchanged code. Identify which responsibilities and assumptions the change alters.
2. Establish the final contract:
   - Identify real consumers, observable behavior, invariants, and their authoritative owners. Existing code, references, and tests are evidence, not requirements by themselves.
   - Distinguish required external, persisted-data, and released-version compatibility from internal contracts whose consumers can move together. Preserve actual operational and performance constraints.
3. Launch three review subagents in parallel by default:
   - **Overall design:** review responsibilities, interfaces, representations, state transitions, and invariant ownership using step 4.
   - **Old implementation retirement:** trace responsibilities displaced by the change and identify consumer migrations and removable supporting artifacts using step 5.
   - **Local quality:** review reuse, clarity, whole-path costs, and test quality using steps 7–8. Treat findings as provisional where design or retirement decisions may remove the code.
   - Give every reviewer the user goal, final-contract assessment, repository instructions, change scope and full diff, plus the relevant complete implementations, callers, tests, configuration, documentation, and lifecycle/data-flow context, including unchanged code. Provide source paths and allow further tracing; a diff-only packet or coordinator summary is insufficient.
   - Reviewers return evidence-backed findings and proposed changes without editing shared files. If subagents are unavailable or the user requests a local review, perform the same three reviews locally.
4. Review the overall design before local code quality:
   - Ask: given only the final contract and real constraints, how would these responsibilities be organized? Briefly compare that simplest viable design with the current implementation; a formal design document is unnecessary for a small change.
   - Examine why each layer and interface exists. Does it encapsulate a responsibility, or make callers coordinate execution order and understand internals? Can an invariant have one natural owner, so callers need fewer agreements, without creating an unrelated catch-all module?
   - Follow representations and state transitions end to end. Can one authoritative representation replace conversions, duplicate fields, caches, or synchronization? Can clearer ownership or lifecycle remove intermediate states and invalid combinations?
   - Keep distinct representations, states, and seams when real protocol, persistence, concurrency, or performance constraints justify them. Do not merely hide the same complexity behind a new interface.
5. Trace and retire displaced implementations:
   - Ask what the change replaces, absorbs, or makes unnecessary: old paths, adapters, caller checks, fallback or compensation logic, cached state, events, configuration, and supporting tests or documentation.
   - For each candidate, identify its original purpose and whether the final design still needs that purpose fulfilled separately. An implementation can be obsolete while still called and tested; determine whether consumers need its contract or simply have not migrated.
   - Migrate affected internal consumers to the surviving design, then remove the displaced implementation and its supporting artifacts within the authorized scope. Preserve genuinely lagging consumers and required compatibility; record concrete blockers to retirement.
   - Before removing a check, state, or recovery path as redundant, verify that the surviving owner provides the same required guarantee for all supported callers and relevant failure paths.
6. Collect all three reviews and reconcile their findings. Resolve design and retirement decisions before applying local polish, discarding findings about code that will disappear. Apply justified fixes within the authorized scope, or report recommendations for a review-only request. Do not invent a redesign or obsolete implementation to satisfy the workflow.
7. Clean up the surviving implementation where it adds value:
   - Reuse existing capabilities and consolidate duplicate logic. Tighten interfaces when doing so reduces caller knowledge; replacing parameters with a config object is not inherently simpler.
   - Check whole-path costs: allocations and copies, repeated parsing or IO, scan bounds, lock contention, concurrency, and resource growth or cleanup. Preserve meaningful no-change signals and avoid existence prechecks that only add a TOCTOU window.
   - Remove comments that restate code or patch history; retain explanations of purpose, invariants, compatibility, and non-obvious reasoning.
8. Reconcile tests and documentation with the final design:
   - Preserve coverage of distinct current guarantees, including regression, concurrency, lifecycle, and failure behavior. Before deleting or merging that coverage, identify a surviving or replacement test.
   - Tests solely for a retired contract need no replacement once consumer dependencies are resolved. If they also protect a current invariant, retain that coverage through a supported entrypoint.
   - Remove intermediate scaffolding and obsolete implementation-shape assertions; merge duplicate cases only when it improves clarity. A test's age or origin in TDD is not a reason to delete it.
9. Verify the resulting design with applicable repository checks, scaled to the change. Check preserved contracts through surviving entrypoints and confirm that retired paths have no remaining consumers or stale configuration references. Report material simplifications and concrete retirement blockers; if no changes are justified, say so.

## Example

A change introduces a module that owns validation and execution. Reviewing its diff alone might improve helper reuse while leaving callers' prechecks, intermediate status flags, and compensation callbacks intact.

Trace the complete operation first. Establish which guarantees the new module actually owns, including failures and concurrency. If callers no longer need to coordinate those guarantees, migrate them to the smaller interface and remove the displaced checks, states, callbacks, and obsolete tests. Preserve any distinct recovery guarantee the module does not cover. Then simplify the surviving implementation and verify behavior through its supported entrypoints.
