#!/bin/bash
# sync-mirror.sh
# Clones a private GitHub repo, filters it to a public partial mirror,
# and force-pushes the result.
#
# Usage:
#   bash sync-mirror.sh <project-name> [--dry-run]
#
# All configuration is read from the project directory:
#   projects/<project-name>/config.env
#   projects/<project-name>/exclude-paths.txt
#   projects/<project-name>/rename-paths.txt
#
# config.env must define:
#   TOKEN_SOURCE   -- fine-grained PAT with Contents read on the source repo
#   TOKEN_MIRROR   -- fine-grained PAT with Contents write on the mirror repo
#   SOURCE_REPO    -- source repo name, e.g. myuser/private-repo
#   MIRROR_REPO    -- mirror repo name, e.g. myuser/public-mirror

set -euo pipefail

# ----------------------------------------------------------------------
# Config
# ----------------------------------------------------------------------

WORK_DIR="/tmp/mirror-sync-workdir"

# ----------------------------------------------------------------------
# Parse arguments
# ----------------------------------------------------------------------

if [ $# -lt 1 ]; then
    echo "ERROR: No project name provided." >&2
    echo "Usage: bash sync-mirror.sh <project-name> [--dry-run]" >&2
    exit 1
fi

PROJECT_NAME="$1"
shift

DRY_RUN=false
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=true ;;
        *) echo "ERROR: Unknown argument: $arg" >&2; exit 1 ;;
    esac
done

if [ "$DRY_RUN" = true ]; then
    echo "=== DRY RUN MODE: no changes will be pushed ==="
fi

# ----------------------------------------------------------------------
# Derive project paths
# ----------------------------------------------------------------------

PROJECT_DIR="/workspace/projects/${PROJECT_NAME}"
CONFIG_ENV="${PROJECT_DIR}/config.env"
EXCLUDE_PATHS_FILE="${PROJECT_DIR}/exclude-paths.txt"
RENAME_PATHS_FILE="${PROJECT_DIR}/rename-paths.txt"

# ----------------------------------------------------------------------
# Validate project directory and config files
# ----------------------------------------------------------------------

if [ ! -d "$PROJECT_DIR" ]; then
    echo "ERROR: Project directory $PROJECT_DIR not found." >&2
    exit 1
fi

for file in "$CONFIG_ENV" "$EXCLUDE_PATHS_FILE" "$RENAME_PATHS_FILE"; do
    if [ ! -f "$file" ]; then
        echo "ERROR: Config file $file not found." >&2
        exit 1
    fi
done

# ----------------------------------------------------------------------
# Load project credentials and repo names
# ----------------------------------------------------------------------

# shellcheck source=/dev/null
source "$CONFIG_ENV"

for var in TOKEN_SOURCE TOKEN_MIRROR SOURCE_REPO MIRROR_REPO; do
    if [ -z "${!var:-}" ]; then
        echo "ERROR: Required variable $var is not set in $CONFIG_ENV." >&2
        exit 1
    fi
done

# ----------------------------------------------------------------------
# Cleanup trap
# ----------------------------------------------------------------------

cleanup() {
    if [ -d "$WORK_DIR" ]; then
        echo "Cleaning up working directory..."
        rm -rf "$WORK_DIR"
    fi
}
trap cleanup EXIT

# ----------------------------------------------------------------------
# Step 2 -- Fresh clone
# ----------------------------------------------------------------------

echo "Cloning source repository..."
git clone "https://${TOKEN_SOURCE}@github.com/${SOURCE_REPO}.git" "$WORK_DIR"
cd "$WORK_DIR"

# ----------------------------------------------------------------------
# Step 3 -- README guard (generalised to all rename sources)
# ----------------------------------------------------------------------

echo "Trying to read RENAME_PATHS_FILE..."
while IFS=':' read -r source destination || [[ -n "$source" ]]; do
    # Skip empty lines and comments
    [[ -z "$source" || "$source" == \#* ]] && continue
    if [ ! -f "$source" ]; then
        echo "WARNING: $source not found. It will not be renamed to $destination." >&2
    else
        echo "$source found. It will be renamed to $destination."
    fi
done < "$RENAME_PATHS_FILE"

# ----------------------------------------------------------------------
# Step 4 -- Path filtering
# ----------------------------------------------------------------------

# Build --path arguments from exclude-paths.txt.
# Skip empty lines and comments.
PATH_ARGS=()
while IFS= read -r line || [[ -n "$line" ]]; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    PATH_ARGS+=(--path "$line")
done < "$EXCLUDE_PATHS_FILE"

if [ ${#PATH_ARGS[@]} -eq 0 ]; then
    echo "WARNING: $EXCLUDE_PATHS_FILE is empty. No paths will be excluded." >&2
fi

echo "Filtering paths..."

if [ "$DRY_RUN" = true ]; then
    echo "--- git-filter-repo dry-run output ---"
    git filter-repo "${PATH_ARGS[@]}" --invert-paths --dry-run 2>&1 | tee /tmp/filter_repo_dry_run.txt

    echo ""
    echo "--- Paths that would be removed ---"
    EXCLUDE_LIST=()
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "$line" || "$line" == \#* ]] && continue
        EXCLUDE_LIST+=("$line")
    done < "$EXCLUDE_PATHS_FILE"

    if [ ${#EXCLUDE_LIST[@]} -gt 0 ]; then
        git ls-files "${EXCLUDE_LIST[@]}" | sed 's/^/  EXCLUDE: /'
    fi
else
    git filter-repo "${PATH_ARGS[@]}" --invert-paths
fi

# ----------------------------------------------------------------------
# Step 5 -- Path renaming
# ----------------------------------------------------------------------

echo "Applying path renames..."

while IFS=':' read -r source destination || [[ -n "$source" ]]; do
    [[ -z "$source" || "$source" == \#* ]] && continue
    if [ "$DRY_RUN" = true ]; then
        echo "--- Rename dry-run ---"
        echo "  RENAME: $source -> $destination"
        git filter-repo --force --path-rename "${source}:${destination}" --dry-run 2>&1
    else
        git filter-repo --force --path-rename "${source}:${destination}"
    fi
done < "$RENAME_PATHS_FILE"

# ----------------------------------------------------------------------
# Step 6 -- Attach mirror remote and push
# ----------------------------------------------------------------------

echo "Attaching mirror remote..."
git remote add mirror "https://${TOKEN_MIRROR}@github.com/${MIRROR_REPO}.git"

if [ "$DRY_RUN" = true ]; then
    echo "--- Push dry-run ---"
    git push mirror --force --all --dry-run
    echo "=== DRY RUN COMPLETE: nothing was pushed ==="
else
    echo "Pushing to mirror..."
    git push mirror --force --all
    echo "Done."
fi