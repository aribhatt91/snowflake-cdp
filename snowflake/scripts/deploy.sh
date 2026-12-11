#!/usr/bin/env bash
# =============================================================================
# Deploy Snowflake DDL for the CDP project.
#
# What it does
#   Finds every .sql file under the layer folders (0_account, 1_infrastructure,
#   2_ingestion), sorts them by path, and runs them one by one with the
#   Snowflake CLI (`snow sql`). Files are rendered as Jinja templates first, so
#   placeholders like {{ database }} are replaced with per-environment values.
#
# Why ordering by name works
#   Folders and files are prefixed with zero-padded numbers (00_, 01_, ...).
#   Sorting the full path therefore gives dependency order:
#     account -> infrastructure -> ingestion, and within ingestion
#     tables -> stages -> pipes.
#   To add a file, give it the right number prefix. Nothing else to update.
#
# Where variables come from
#   snowflake/config/<env>.env        committed, non-secret (database name, ...)
#   snowflake/config/<env>.local.env  git-ignored, secrets (role ARN, bucket)
#   Each line TPL_<name>=value becomes the template variable {{ <name> }}.
#
# Requirements
#   bash 4+ (uses associative arrays; macOS default bash 3.2 is too old)
#   Snowflake CLI (`snow`) with a connection named in <env>.env
#
# Usage:
#   ./snowflake/scripts/deploy.sh --env dev
#   ./snowflake/scripts/deploy.sh --env prod --layer ingestion
#   ./snowflake/scripts/deploy.sh --env dev --dry-run
# =============================================================================

# Strict mode:
#   -e           exit as soon as any command fails (a failed SQL file stops the deploy)
#   -u           treat use of an unset variable as an error (catches typos)
#   -o pipefail  a pipeline fails if any command in it fails, not just the last
set -euo pipefail

# Resolve the snowflake/ folder from this script's own location, so the script
# works no matter which directory you run it from.
SNOWFLAKE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_DIR="$SNOWFLAKE_DIR/config"

# Map each --layer name to its folder. The folder number prefixes set the
# order in which layers run when --layer is "all".
declare -A LAYER_DIRS=(
    [account]="0_account"
    [infrastructure]="1_infrastructure"
    [ingestion]="2_ingestion"
)

# Files matching these patterns are never run, even though they end in .sql.
# *.example.sql : templates meant to be copied, not executed
# *.local.sql   : personal/scratch files (also git-ignored)
EXCLUDE_PATTERNS=("*.example.sql" "*.local.sql")

# Defaults for command-line options.
ENV=""
LAYER="all"
DRY_RUN=false

# Print the "Usage:" block from the header comment above, so help text and
# documentation can never drift apart.
usage() {
    sed -n '/^# Usage:/,/^# ====/p' "${BASH_SOURCE[0]}" | sed '$d; s/^# \{0,1\}//'
    exit "${1:-0}"
}

# Print an error to stderr and stop.
die() { echo "ERROR: $*" >&2; exit 1; }

# -----------------------------------------------------------------------------
# 1. Parse command-line options
# -----------------------------------------------------------------------------
while [[ $# -gt 0 ]]; do
    case "$1" in
        --env)     ENV="${2:-}"; shift 2 ;;
        --layer)   LAYER="${2:-}"; shift 2 ;;
        --dry-run) DRY_RUN=true; shift ;;
        -h|--help) usage 0 ;;
        *)         echo "Unknown option: $1" >&2; usage 1 ;;
    esac
done

# Reject anything unexpected up front, before touching config or Snowflake.
[[ "$ENV" =~ ^(dev|stage|prod)$ ]] || die "--env must be one of: dev, stage, prod"
[[ "$LAYER" == "all" || -n "${LAYER_DIRS[$LAYER]+set}" ]] \
    || die "--layer must be one of: all, ${!LAYER_DIRS[*]}"

# -----------------------------------------------------------------------------
# 2. Load configuration
# -----------------------------------------------------------------------------
# Config files are parsed line by line rather than `source`d. Sourcing would
# execute any shell code in them; parsing means they can only set values.
SNOWFLAKE_CONNECTION=""
declare -A TPL_VARS=()   # template variable name -> value

load_env_file() {
    local file="$1" line key value
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"                          # tolerate Windows (CRLF) line endings
        [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue   # skip comments and blank lines
        [[ "$line" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]] || die "Bad line in $file: $line"
        key="${BASH_REMATCH[1]}"
        value="${BASH_REMATCH[2]}"
        # Strip one pair of surrounding quotes, so KEY="value" and KEY=value match.
        if [[ "$value" =~ ^\"(.*)\"$ || "$value" =~ ^\'(.*)\'$ ]]; then
            value="${BASH_REMATCH[1]}"
        fi
        if [[ "$key" == TPL_* ]]; then
            TPL_VARS["${key#TPL_}"]="$value"
        elif [[ "$key" == "SNOWFLAKE_CONNECTION" ]]; then
            SNOWFLAKE_CONNECTION="$value"
        else
            # Unknown keys are an error so typos fail loudly instead of being ignored.
            die "Unknown key '$key' in $file (template variables must start with TPL_)"
        fi
    done < "$file"
}

# The committed file is required. The local (secrets) file is optional here:
# if a SQL file actually needs a secret, the variable check in step 4 catches it.
# The local file loads second, so its values override the committed ones.
[[ -f "$CONFIG_DIR/$ENV.env" ]] || die "Config not found: $CONFIG_DIR/$ENV.env"
load_env_file "$CONFIG_DIR/$ENV.env"
if [[ -f "$CONFIG_DIR/$ENV.local.env" ]]; then
    load_env_file "$CONFIG_DIR/$ENV.local.env"
else
    echo "WARNING: $CONFIG_DIR/$ENV.local.env not found; secret variables are unset." >&2
fi
[[ -n "$SNOWFLAKE_CONNECTION" ]] || die "SNOWFLAKE_CONNECTION is not set in $ENV.env"

# -----------------------------------------------------------------------------
# 3. Discover SQL files
# -----------------------------------------------------------------------------
# Decide which layer folders to scan. For "all", sort the folder names so the
# number prefix (0_, 1_, 2_) sets the layer order.
if [[ "$LAYER" == "all" ]]; then
    mapfile -t SCAN_DIRS < <(printf '%s\n' "${LAYER_DIRS[@]}" | LC_ALL=C sort)
else
    SCAN_DIRS=("${LAYER_DIRS[$LAYER]}")
fi

# Build find's exclusion arguments: ! -name 'a' ! -name 'b' ...
FIND_EXCLUDES=()
for pattern in "${EXCLUDE_PATTERNS[@]}"; do
    FIND_EXCLUDES+=(! -name "$pattern")
done

FILES=()
for dir in "${SCAN_DIRS[@]}"; do
    [[ -d "$SNOWFLAKE_DIR/$dir" ]] || die "Layer folder not found: $dir"
    # Notes on this pipeline:
    #   - We cd into snowflake/ so paths are relative (shorter log output).
    #   - -print0 / sort -z / read -d '' use NUL separators, so file names with
    #     spaces (e.g. "01. roles.sql") are handled safely.
    #   - LC_ALL=C forces plain byte-order sorting. Without it, sort order can
    #     differ between machines depending on their language settings.
    while IFS= read -r -d '' path; do
        FILES+=("${path#./}")
    done < <(cd "$SNOWFLAKE_DIR" && /usr/bin/env find "./$dir" -type f -name '*.sql' \
                 "${FIND_EXCLUDES[@]}" -print0 | LC_ALL=C sort -z)
done

[[ ${#FILES[@]} -gt 0 ]] || die "No SQL files found for layer '$LAYER'"

# -----------------------------------------------------------------------------
# 4. Check that every template variable has a value
# -----------------------------------------------------------------------------
# Done for ALL files before running ANY, so a missing secret in file 7 doesn't
# leave files 1-6 applied and the deploy half-finished.
# A variable is treated as required unless it uses a | default(...) filter.
# Limitation: only single-line {{ ... }} expressions are checked.
missing=()
for path in "${FILES[@]}"; do
    while IFS= read -r name; do
        [[ -n "${TPL_VARS[$name]+set}" ]] || missing+=("$name (in $path)")
    done < <(grep -oE '\{\{[[:space:]]*[A-Za-z_][A-Za-z0-9_]*[^}]*\}\}' "$SNOWFLAKE_DIR/$path" \
                | grep -v '|[[:space:]]*default' \
                | sed -E 's/^\{\{[[:space:]]*([A-Za-z_][A-Za-z0-9_]*).*/\1/' \
                | sort -u || true)
done
if [[ ${#missing[@]} -gt 0 ]]; then
    printf 'ERROR: missing template variables:\n' >&2
    printf '  - %s\n' "${missing[@]}" >&2
    exit 1
fi

# -----------------------------------------------------------------------------
# 5. Run the files
# -----------------------------------------------------------------------------
# Arguments shared by every `snow sql` call:
#   --connection          which Snowflake connection (account/user/auth) to use
#   --enable-templating   render {{ ... }} with Jinja before sending SQL
#   -D name=value         one per template variable
# Note: -D values appear in the process list on this machine. Fine for an ARN
# or bucket name; never pass real credentials this way.
SNOW_ARGS=(--connection "$SNOWFLAKE_CONNECTION" --enable-templating JINJA)
for name in "${!TPL_VARS[@]}"; do
    SNOW_ARGS+=(-D "$name=${TPL_VARS[$name]}")
done

# Print variable NAMES only, never values, so secrets don't end up in logs.
echo "Environment : $ENV (connection: $SNOWFLAKE_CONNECTION)"
echo "Layer       : $LAYER"
echo "Variables   : $(printf '%s ' "${!TPL_VARS[@]}")"
$DRY_RUN && echo "Mode        : DRY RUN (nothing will be executed)"
echo

for path in "${FILES[@]}"; do
    full="$SNOWFLAKE_DIR/$path"
    # Skip files with no real SQL (only blank lines or -- comments), such as
    # placeholders that haven't been written yet.
    if ! grep -qvE '^[[:space:]]*(--.*)?$' "$full"; then
        echo "SKIP  $path (empty)"
        continue
    fi
    if $DRY_RUN; then
        echo "WOULD RUN  $path"
        continue
    fi
    echo "RUN   $path"
    # If this fails, `set -e` stops the script here, so later files that may
    # depend on this one are not run.
    snow sql -f "$full" "${SNOW_ARGS[@]}"
done

echo
echo "Done: $ENV / $LAYER"
