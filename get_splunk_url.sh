#!/usr/bin/env bash
set -euo pipefail

PRODUCT_CHOICE="${1:-}"
VERSION_CHOICE="${2:-}"
PKG_TYPE="${3:-}"

BACK_CODE=10

# Helper: numbered menu with 0) Back to previous menu (or Exit on menu 1) at the end
prompt_menu() {
    local title="$1"
    local zero_label="$2"
    shift 2
    local options=("$@")
    local i choice

    while true; do
        echo ""
        echo "$title"
        for i in "${!options[@]}"; do
            printf "  %d) %s\n" "$((i + 1))" "${options[$i]}"
        done
        echo "  0) $zero_label"
        read -rp "Enter choice [0-${#options[@]}]: " choice
        choice="$(echo "$choice" | xargs)"

        if [[ "$choice" == "0" ]]; then
            return "$BACK_CODE"
        fi

        if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#options[@]} )); then
            REPLY_VALUE="${options[$((choice - 1))]}"
            return 0
        fi

        echo "Invalid selection. Please choose 0-${#options[@]}." >&2
    done
}

# Interactive navigation loop when any menu-driven choice isn't supplied via CLI
if [[ -z "$PRODUCT_CHOICE" || -z "$VERSION_CHOICE" || -z "$PKG_TYPE" ]]; then
    step=1
    while (( step >= 1 && step <= 3 )); do
        case "$step" in
            1)
                if [[ -n "$PRODUCT_CHOICE" ]]; then
                    step=2
                    continue
                fi
                if prompt_menu "Select Splunk product:" "Exit" "Splunk Enterprise" "Splunk Universal Forwarder"; then
                    PRODUCT_CHOICE="$REPLY_VALUE"
                    step=2
                else
                    echo "Exiting."
                    exit 0
                fi
                ;;
            2)
                if prompt_menu "Select Splunk version:" "Back to previous menu" "8" "9" "10" "latest"; then
                    VERSION_CHOICE="$REPLY_VALUE"
                    step=3
                else
                    PRODUCT_CHOICE=""
                    step=1
                fi
                ;;
            3)
                if prompt_menu "Select package type:" "Back to previous menu" "tgz" "rpm" "deb"; then
                    PKG_TYPE="$REPLY_VALUE"
                    step=4
                else
                    VERSION_CHOICE=""
                    step=2
                fi
                ;;
        esac
    done
fi

PRODUCT_CHOICE="$(echo "$PRODUCT_CHOICE" | tr '[:upper:]' '[:lower:]' | xargs)"
VERSION_CHOICE="$(echo "$VERSION_CHOICE" | tr '[:upper:]' '[:lower:]' | xargs)"
PKG_TYPE="$(echo "$PKG_TYPE" | tr '[:upper:]' '[:lower:]' | xargs)"

case "$PRODUCT_CHOICE" in
    "splunk enterprise"|enterprise|splunk)
        PRODUCT_CHOICE="enterprise"
        ;;
    "splunk universal forwarder"|universalforwarder|uf|forwarder)
        PRODUCT_CHOICE="universalforwarder"
        ;;
    *)
        echo "Error: Invalid product '$PRODUCT_CHOICE'. Choose 'Splunk Enterprise' or 'Splunk Universal Forwarder'." >&2
        exit 1
        ;;
esac

case "$VERSION_CHOICE" in
    8|9|10|latest) ;;
    *)
        echo "Error: Invalid version '$VERSION_CHOICE'. Choose 8, 9, 10, or latest." >&2
        exit 1
        ;;
esac

case "$PKG_TYPE" in
    tgz|rpm|deb) ;;
    *)
        echo "Error: Invalid package type '$PKG_TYPE'. Choose tgz, rpm, or deb." >&2
        exit 1
        ;;
esac

# Fetch and normalize version.list + historical.list
COMBINED_LIST=$(
    {
        curl -fsSL "https://raw.githubusercontent.com/ryanadler/downloadSplunk/refs/heads/main/version.list"
        curl -fsSL "https://raw.githubusercontent.com/ryanadler/downloadSplunk/refs/heads/main/historical.list" | tail -n +2
    } | tr -d '\r' | sed 's/[[:space:]]*$//'
)

if [[ -z "$COMBINED_LIST" ]]; then
    echo "Error: Failed to fetch or combine version lists." >&2
    exit 1
fi

# Extract all version numbers and sort uniquely in version order
ALL_VERSIONS=$(printf "%s\n" "$COMBINED_LIST" \
    | grep -oE '[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?' \
    | sort -uV || true)

if [[ -z "$ALL_VERSIONS" ]]; then
    echo "Error: No valid Splunk version numbers found in lists." >&2
    exit 1
fi

case "$VERSION_CHOICE" in
    latest)
        SELECTED_VERSIONS=$(printf "%s\n" "$ALL_VERSIONS" | tail -n 1 || true)
        ;;
    8|9|10)
        SELECTED_VERSIONS=$(printf "%s\n" "$ALL_VERSIONS" | grep -E "^${VERSION_CHOICE}\." || true)
        ;;
esac

if [[ -z "$SELECTED_VERSIONS" ]]; then
    echo "Error: No versions found matching '$VERSION_CHOICE'." >&2
    exit 1
fi

# Helper: extract build hash specifically associated with target_ver
lookup_build_hash() {
    local target_ver="$1"
    local escaped_ver="${target_ver//./\\.}"
    local line after_ver before_ver cleaned hash

    while IFS= read -r line; do
        [[ -z "$line" ]] && continue

        if printf "%s\n" "$line" | grep -qE "(^|[^0-9.])${escaped_ver}([^0-9.]|$)"; then
            # Check text after the version token first, then before it
            after_ver=$(printf "%s\n" "$line" \
                | sed -nE "s/.*(^|[^0-9.])${escaped_ver}([^0-9.].*|$)/\2/p" \
                | head -n 1 || true)
            before_ver=$(printf "%s\n" "$line" \
                | sed -nE "s/(^|.*[^0-9.])${escaped_ver}([^0-9.].*|$)/\1/p" \
                | head -n 1 || true)

            for candidate in "$after_ver" "$before_ver"; do
                [[ -z "$candidate" ]] && continue
                cleaned=$(printf "%s\n" "$candidate" \
                    | sed -E 's/[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?//g')

                # Prefer hex hash containing at least one letter a-fA-F; fall back to 6-40 hex token
                hash=$(printf "%s\n" "$cleaned" \
                    | grep -oE '[0-9a-fA-F]{6,40}' \
                    | grep -E '[a-fA-F]' \
                    | head -n 1 || true)

                if [[ -z "$hash" ]]; then
                    hash=$(printf "%s\n" "$cleaned" \
                        | grep -oE '[0-9a-fA-F]{6,40}' \
                        | head -n 1 || true)
                fi

                if [[ -n "$hash" ]]; then
                    printf "%s\n" "$hash"
                    return 0
                fi
            done
        fi
    done <<< "$COMBINED_LIST"

    printf "<BUILD_HASH>\n"
}

while IFS= read -r ver; do
    [[ -z "$ver" ]] && continue
    hash_val="$(lookup_build_hash "$ver")"

    if [[ "$PRODUCT_CHOICE" == "enterprise" ]]; then
        base_url="https://download.splunk.com/products/splunk/releases/${ver}/linux"
        prefix="splunk"
    else
        base_url="https://download.splunk.com/products/universalforwarder/releases/${ver}/linux"
        prefix="splunkforwarder"
    fi

    case "$PKG_TYPE" in
        tgz)
            url="${base_url}/${prefix}-${ver}-${hash_val}-Linux-x86_64.tgz"
            ;;
        rpm)
            url="${base_url}/${prefix}-${ver}-${hash_val}.x86_64.rpm"
            ;;
        deb)
            url="${base_url}/${prefix}-${ver}-${hash_val}-amd64.deb"
            ;;
    esac

    printf "%-14s -> %s\n" "$ver" "$url"
done <<< "$SELECTED_VERSIONS"
