---
name: code-review
description: Review a feature, module, requirement implementation, branch, commit, PR, or working-tree change with an independent reviewer subagent in a fresh context, evaluating first-principles design simplicity and efficiency alongside spec compliance, correctness, performance, and repository standards. Use when explicitly invoked, when asked for a deep or second-pass review, or as the final review phase after substantial implementation.
---

# Code Review

Dispatch a dedicated reviewer subagent and wait for its result. The fresh reviewer owns evidence discovery and review; the main agent verifies and triages its result only after the reviewer returns. The delegation exists for the fresh context: the reviewer sees only the review brief, not the conversation that produced the code.

## Fresh Context Rule

- Dispatch exactly one reviewer per review scope and let it finish before triage.
- Do not run a separate manual review while the reviewer is still running.
- Do not inspect the code or diff in parallel as a substitute for waiting.
- Do not produce findings, a final answer, or a review summary until the reviewer returns.
- While waiting, send brief progress updates only when the user asks for status.

## Fit

Use this skill when:

- The user explicitly invokes this skill or asks for a deep, independent review.
- A feature, module, or change is non-trivial, high-risk, production-critical, performance-sensitive, or suspected of patch-stacking / over-complication.
- A substantial implementation is complete and needs a final independent review pass.

Avoid this skill when:

- The request is a small or simple lookup that can be handled by direct inspection.
- Code is still changing rapidly and the review result would immediately go stale.
- The user needs an interactive design discussion rather than an independent code review.

## Workflow

1. Pin the review target.

Derive the exact scope from the user request and repository state. Both direct implementation targets (no `git diff` required) and change-located targets are first-class:

```text
Review <feature/module/path> against <requirement/spec/goal>
Review <feature/module/path> for first-principles design simplicity, correctness, and <specific risk or behavior>
Review current code changes (staged, unstaged, and untracked files) and the resulting end-to-end design of affected responsibilities
Review code changes against base branch <branch> and the resulting end-to-end design of affected responsibilities
Review code changes introduced by commit <sha> (<title>) and the resulting end-to-end design of affected responsibilities
Review code changes for commit range <sha1>..<sha2> and the resulting end-to-end design of affected responsibilities
```

Before dispatching:
- For a direct feature, module, or path target: confirm the target paths/symbols exist; do **not** require a non-empty `git diff`.
- For an explicitly requested branch, tag, commit, range, or working-tree diff: resolve every named ref (using merge-base with `HEAD` for a branch/tag, preserving explicit range endpoints, and including staged/unstaged/untracked files for working-tree changes), and stop if the ref is invalid or the requested diff is empty.
- Stop if the target remains ambiguous after inspecting the repository.

2. Pass known evidence sources.

Include any user-supplied requirement, issue, PRD, spec, acceptance criteria, or standards paths in the review request. Do not invent a spec when none is known; the reviewer will discover repository-backed sources and report when no spec is available.

3. Dispatch the reviewer subagent.

Read `references/review-brief.md` in this skill's directory. Dispatch the review to a subagent — the host's reviewer-type agent when one is available, otherwise a general-purpose subagent. The task prompt is the full brief followed by a `## Review request` section holding the pinned review prompt and any known evidence sources. Give the reviewer nothing beyond that prompt: the fresh context is the point.

4. Wait for the reviewer to return.

A foreground dispatch blocks until the reviewer finishes. Do only non-conflicting work while waiting, and do not treat a long review as stuck; a production-critical review of a large target can take many minutes.

5. Triage the result before answering the user.

- Verify each reported finding and implementation concern against the target implementation and surrounding code.
- Drop clear false positives and subjective aesthetic rewrites without concrete payoff; **retain** evidence-backed first-principles design findings that identify patch stacking or a materially simpler, more efficient end-to-end solution.
- Preserve the reviewer's priority labels for findings when they are defensible; keep non-blocking implementation concerns separate unless the evidence clearly supports upgrading one into a finding.
- Preserve explicit Design, Spec, and Standards coverage, without letting any one axis mask correctness, security, performance, compatibility, or operational findings.
- If the review reports no actionable findings, say that directly and include any material implementation concerns or residual validation gaps it identified.

## Review Standard

The delegated reviewer is instructed to perform a production-critical, first-principles review:

- Verify the pinned target and read the complete affected implementation, callers, tests, and docs—not just diff hunks in isolation. When a diff is provided, use it to locate affected responsibilities and regression surfaces, not as the boundary of reasoning.
- Discover the originating requirement/spec from the user request, commit or PR references, repository specs or PRDs, tests, and related docs. If no authoritative spec exists, say so rather than inferring requirements.
- Discover repository standards from applicable `AGENTS.md`, contribution guides, coding standards, and engineering docs.
- Review **First-Principles Design & Simplicity**: given the requirement and real constraints, is the resulting implementation the simplest, most efficient coherent design, or is it stacking patches, special cases, flags, adapters, or indirection onto a flawed shape? Prefer `delete > reuse > merge > abstract`.
- Review the **Spec** axis for missing or partial requirements, unrequested scope, and implementations that contradict the cited requirement.
- Review the **Standards** axis for documented-rule violations. Treat generic code smells only as judgment calls; repository standards override them, and tooling-enforced style is not a review finding.
- Account for non-obvious control flow, data flow, state changes, concurrency, and failure modes.
- Evaluate negative impacts across correctness, security, robustness, compatibility, CPU, memory, IO/RPC behavior, logging cost, and maintainability.
- Report only discrete, actionable findings or material implementation concerns backed by concrete scenarios or concrete complexity/cost reductions.
- Prefer no findings over speculative findings or subjective rewrites.

## Design Findings vs. Implementation Concerns

- Elevate a design/simplicity issue to a **priority-labeled Finding** (typically `[P1]` or `[P2]`) when patch stacking or structural over-complication causes concrete, material harm—such as fragile multi-place invariants, bug-prone state combinations, avoidable hot-path/IO/memory cost, or severe maintenance drag—and a clearly simpler, more efficient end-to-end design satisfies the same requirement and real constraints.
- Keep smaller, non-blocking simplification opportunities under **Implementation Concerns** (`[Impl]`): unnecessary abstraction, duplication, redundant state, parameter/API sprawl, comment noise, or avoidable common-case overhead with a clear simpler alternative.
- Reject purely subjective "could be cleaner" rewrites that do not concretely reduce concepts, states, branches, layers, coupling, or runtime cost. When a cleaner end-to-end design crosses the immediate change boundary, state that explicitly rather than suppressing the issue or silently expanding scope.

## Priority Labels

- `[P0]`: Drop everything to fix. Blocking release, operations, or major usage.
- `[P1]`: Urgent. Should be addressed in the next cycle.
- `[P2]`: Normal. Should be fixed eventually.
- `[P3]`: Low. Nice to have.

## Constraints

- Run this at most once for a given review scope unless the code changed substantially after the run.
- Do not use this as a lint replacement.
- Do not ask the delegated reviewer to edit files.
- If the dispatch fails or the reviewer returns without completing the review, report the failure and the visible output; do not fabricate review results.
