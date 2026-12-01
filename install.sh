#!/bin/sh
set -eu

REPO_URL=${AGENT_PROFILE_REPO:-${CODEX_PROFILE_REPO:-https://github.com/Lloyd-Pottiger/agent-profile.git}}
REPO_REF=${AGENT_PROFILE_REF:-${CODEX_PROFILE_REF:-main}}
SOURCE_DIR=${AGENT_PROFILE_SOURCE:-${CODEX_PROFILE_SOURCE:-}}
TMP_DIR=
MANIFEST_NAME='.agent-profile-manifest'
NEW_MANIFEST_TMP=

usage() {
    cat <<'EOF'
Usage: install.sh

Install or update this agent profile in ${AGENTS_HOME:-$HOME/.agents}.
Skills install into $AGENTS_HOME/skills, and AGENTS.md installs into
$AGENTS_HOME/AGENTS.md. When a Codex home is configured or exists
(${CODEX_HOME:-$HOME/.codex}), AGENTS.md is also installed there.

Environment:
  AGENTS_HOME           Destination for the shared profile. Defaults to $HOME/.agents.
  CODEX_HOME            Codex home override. When unset, ~/.codex is used if it exists.
  AGENT_PROFILE_SOURCE  Local source checkout to install from (fallback: CODEX_PROFILE_SOURCE).
  AGENT_PROFILE_REPO    Git repository used when no local source is found (fallback: CODEX_PROFILE_REPO).
  AGENT_PROFILE_REF     Git branch or tag used when cloning. Defaults to main (fallback: CODEX_PROFILE_REF).

The installer adds missing files, updates existing profile files in place, and
prunes stale files previously installed by this profile (tracked in
$AGENTS_HOME/.agent-profile-manifest). User-owned files are kept untouched.
EOF
}

log() {
    printf '%s\n' "$*"
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

cleanup() {
    if [ -n "$TMP_DIR" ]; then
        rm -rf "$TMP_DIR"
    fi
    if [ -n "$NEW_MANIFEST_TMP" ]; then
        rm -f "$NEW_MANIFEST_TMP"
    fi
}

path_exists() {
    [ -e "$1" ] || [ -L "$1" ]
}

should_ignore_name() {
    case $1 in
        .DS_Store|Thumbs.db)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

resolve_agents_home() {
    if [ -n "${AGENTS_HOME:-}" ]; then
        printf '%s\n' "$AGENTS_HOME"
        return
    fi

    [ -n "${HOME:-}" ] || die 'HOME is not set; set AGENTS_HOME explicitly'
    printf '%s\n' "$HOME/.agents"
}

find_local_source() {
    if [ -n "$SOURCE_DIR" ]; then
        return
    fi

    case $0 in
        */*)
            script_dir=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
            ;;
        *)
            script_dir=
            ;;
    esac

    if [ -n "$script_dir" ] &&
        [ -f "$script_dir/AGENTS.md" ] &&
        [ -d "$script_dir/skills" ]; then
        SOURCE_DIR=$script_dir
    fi
}

clone_source() {
    command -v git >/dev/null 2>&1 ||
        die 'git is required when install.sh is run outside a local checkout'

    tmp_parent=${TMPDIR:-/tmp}
    TMP_DIR=$(mktemp -d "${tmp_parent%/}/agent-profile.XXXXXX")

    printf 'Cloning %s (%s)...\n' "$REPO_URL" "$REPO_REF" >&2
    git clone --depth 1 --branch "$REPO_REF" "$REPO_URL" "$TMP_DIR/repo" >/dev/null 2>&1 ||
        die "failed to clone $REPO_URL at $REPO_REF"
    SOURCE_DIR=$TMP_DIR/repo
}

validate_source() {
    [ -f "$1/AGENTS.md" ] || die "missing AGENTS.md in source: $1"
    [ -d "$1/skills" ] || die "missing skills/ in source: $1"
}

installed_count=0
updated_count=0
unchanged_count=0
skipped_count=0
pruned_count=0

record_managed() {
    if [ -n "$NEW_MANIFEST_TMP" ] && [ -n "${1:-}" ]; then
        printf '%s\n' "$1" >> "$NEW_MANIFEST_TMP"
    fi
}

install_file() {
    if path_exists "$2"; then
        if [ -L "$2" ]; then
            log "skip existing symlink $3: $2"
            skipped_count=$((skipped_count + 1))
            return
        fi

        if [ -d "$2" ]; then
            log "skip conflicting directory $3: $2"
            skipped_count=$((skipped_count + 1))
            return
        fi

        if [ ! -f "$2" ]; then
            log "skip conflicting non-file $3: $2"
            skipped_count=$((skipped_count + 1))
            return
        fi

        record_managed "${4:-}"

        if cmp -s "$1" "$2"; then
            log "unchanged $3: $2"
            unchanged_count=$((unchanged_count + 1))
            return
        fi

        cp -p "$1" "$2"
        log "updated $3: $2"
        updated_count=$((updated_count + 1))
        return
    fi

    record_managed "${4:-}"
    cp -p "$1" "$2"
    log "installed $3: $2"
    installed_count=$((installed_count + 1))
}

install_dir() {
    if path_exists "$2"; then
        if [ -L "$2" ] || [ ! -d "$2" ]; then
            log "skip conflicting non-directory $3: $2"
            skipped_count=$((skipped_count + 1))
            return
        fi
    else
        mkdir -p "$2"
    fi

    install_tree "$1" "$2" "$3" "$4"
}

install_entry() {
    if [ -d "$1" ] && [ ! -L "$1" ]; then
        install_dir "$1" "$2" "$3" "$4"
    else
        install_file "$1" "$2" "$3" "$4"
    fi
}

install_tree() {
    for src in "$1"/* "$1"/.[!.]* "$1"/..?*; do
        path_exists "$src" || continue
        name=${src##*/}
        should_ignore_name "$name" && continue
        install_entry "$src" "$2/$name" "$3/$name" "$4/$name"
    done
}

manifest_contains() {
    target=$1
    file=$2
    grep -Fx -- "$target" "$file" >/dev/null 2>&1
}

prune_empty_parents() {
    dir=$1
    stop_dir=$2

    while [ "$dir" != "$stop_dir" ] && [ "$dir" != "/" ] && [ "$dir" != "." ]; do
        rmdir "$dir" 2>/dev/null || break
        dir=$(dirname "$dir")
    done
}

prune_stale_files() {
    agents_home=$1
    old_manifest="$agents_home/$MANIFEST_NAME"

    if [ ! -f "$old_manifest" ]; then
        return
    fi

    while IFS= read -r rel || [ -n "$rel" ]; do
        [ -n "$rel" ] || continue
        case $rel in
            /*|*../*|*/..|..)
                continue
                ;;
        esac
        if manifest_contains "$rel" "$NEW_MANIFEST_TMP"; then
            continue
        fi

        target="$agents_home/$rel"
        if [ -f "$target" ] && [ ! -L "$target" ]; then
            rm -f "$target"
            log "pruned stale $rel: $target"
            pruned_count=$((pruned_count + 1))
            prune_empty_parents "$(dirname "$target")" "$agents_home/skills"
        fi
    done < "$old_manifest"
}

main() {
    case ${1:-} in
        -h|--help)
            usage
            exit 0
            ;;
        '')
            ;;
        *)
            usage >&2
            exit 2
            ;;
    esac

    trap cleanup EXIT HUP INT TERM

    agents_home=$(resolve_agents_home)

    codex_home=
    if [ -n "${CODEX_HOME:-}" ]; then
        codex_home=$CODEX_HOME
    elif [ -n "${HOME:-}" ] && [ -d "$HOME/.codex" ]; then
        codex_home=$HOME/.codex
    fi

    find_local_source
    if [ -z "$SOURCE_DIR" ]; then
        clone_source
    fi

    validate_source "$SOURCE_DIR"

    mkdir -p "$agents_home" "$agents_home/skills"

    tmp_parent=${TMPDIR:-/tmp}
    NEW_MANIFEST_TMP=$(mktemp "${tmp_parent%/}/agent-profile-manifest.XXXXXX")

    install_file "$SOURCE_DIR/AGENTS.md" "$agents_home/AGENTS.md" AGENTS.md AGENTS.md
    install_tree "$SOURCE_DIR/skills" "$agents_home/skills" skills skills

    sort -u "$NEW_MANIFEST_TMP" -o "$NEW_MANIFEST_TMP"
    prune_stale_files "$agents_home"
    cp "$NEW_MANIFEST_TMP" "$agents_home/$MANIFEST_NAME"

    if [ -n "$codex_home" ]; then
        mkdir -p "$codex_home"
        install_file "$SOURCE_DIR/AGENTS.md" "$codex_home/AGENTS.md" "AGENTS.md (codex)"
    fi

    log "Done. Installed: $installed_count. Updated: $updated_count. Unchanged: $unchanged_count. Pruned: $pruned_count. Skipped: $skipped_count."
}

main "$@"
