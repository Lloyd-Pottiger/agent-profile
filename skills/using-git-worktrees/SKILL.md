---
name: using-git-worktrees
description: Create an isolated git worktree in the canonical project-adjacent root unless the user or repository specifies another path. Use when feature work, parallel writers, or risky experiments need workspace isolation.
---

# Using Git Worktrees

Create an isolated Git worktree cleanly without polluting the repository or nesting worktree roots.

## 1. Select the Worktree Root

Follow this priority order:

1. **Explicit user path:** use it if the user specified one.
2. **Repository-documented path:** check repository instructions before defaulting:
   ```sh
   rg -i "worktree.*(dir|director|path)|worktrees/" AGENTS.md CLAUDE.md docs .agents 2>/dev/null
   ```
   Use the documented path without asking if one is specified.
3. **Canonical project-adjacent default:** run [`scripts/resolve-worktree-root.sh`](scripts/resolve-worktree-root.sh) from the repository:
   ```sh
   WORKTREE_ROOT=$(sh <skill-dir>/scripts/resolve-worktree-root.sh)
   ```
   This resolves to `<parent-of-primary-repo>/<repo-name>.worktrees`, reuses the parent `<repo>.worktrees` root when already inside a linked worktree, and places submodule worktrees under `<superproject>.worktrees/submodules/<submodule-rel>`.

Do not default to repository-internal directories (`.worktrees/`, `worktrees/`) or global config directories even if they exist.

## 2. Verify Ignore Safety (Repo-Internal Paths Only)

Skip this step for project-adjacent or external roots.

If the user or repository explicitly chose a path inside the repository, verify it is ignored before creating the worktree:

```sh
repo_root=$(git rev-parse --show-toplevel)
git -C "$repo_root" check-ignore -q "${WORKTREE_ROOT#"$repo_root"/}" 2>/dev/null
```

If not ignored, add the directory to `.git/info/exclude` by default (use `.gitignore` only when the user or repo convention wants it committed).

## 3. Create the Worktree

```sh
path="$WORKTREE_ROOT/$BRANCH_NAME"
mkdir -p "$(dirname "$path")"
git worktree add "$path" -b "$BRANCH_NAME"
```

When branching from an explicit base commit or ref (e.g., parallel writers sharing one base SHA), append that `<base-ref>` to `git worktree add`.

## 4. Prepare and Verify the Baseline

- **Setup:** install dependencies only if missing for checks required by the planned change, using the repository's documented setup commands and package manager. Skip setup when dependencies are already present or no build/test step needs them.
- **Baseline checks:** run the checks relevant to the planned change plus any repository-required baseline gates.
  - If checks fail, record the baseline failures and which planned checks they block. Never treat failed or blocked baseline checks as passing; continue independent authorized work for unrelated failures, and ask only when a missing prerequisite or material decision requires user input.
  - If checks pass, do not broaden or repeat them without a new change, failure, or unresolved concern.

## 5. Report Readiness

Report:
- full worktree path and branch name;
- baseline checks run, their results, and any pre-existing failures or limits.

Clean up with `git worktree remove <path>` once the branch is merged, abandoned, or no longer needed.
