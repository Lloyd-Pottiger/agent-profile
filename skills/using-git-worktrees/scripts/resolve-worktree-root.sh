#!/bin/sh
# Resolve the canonical project-adjacent worktree root for a Git repository.
# Usage: resolve-worktree-root.sh [repo-path]
set -eu

target=${1:-.}
repo_root=$(git -C "$target" rev-parse --show-toplevel)

default_worktree_root_for_repo() {
    root=$1
    git_dir=$(git -C "$root" rev-parse --path-format=absolute --git-dir)
    git_common_dir=$(git -C "$root" rev-parse --path-format=absolute --git-common-dir)

    if [ "$git_dir" != "$git_common_dir" ]; then
        current_parent=$(dirname "$root")
        case $(basename "$current_parent") in
            *.worktrees)
                printf '%s\n' "$current_parent"
                return
                ;;
        esac

        primary_worktree=$(
            git -C "$root" worktree list --porcelain |
                awk '/^worktree / { sub(/^worktree /, ""); print; exit }'
        )
        if [ -n "$primary_worktree" ] && [ -d "$primary_worktree" ]; then
            root=$primary_worktree
        fi
    fi

    printf '%s/%s.worktrees\n' "$(dirname "$root")" "$(basename "$root")"
}

super_root=$(git -C "$repo_root" rev-parse --show-superproject-working-tree)
if [ -n "$super_root" ]; then
    super_worktree_root=$(default_worktree_root_for_repo "$super_root")
    submodule_rel=${repo_root#"$super_root"/}
    printf '%s/submodules/%s\n' "$super_worktree_root" "$submodule_rel"
else
    default_worktree_root_for_repo "$repo_root"
fi
