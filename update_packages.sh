#!/bin/bash

# Purpose : Update a predefined group of packages (curl, vim, git) on Ubuntu.

# SECTION 1: Settings
# ---------------------------------------------------------------------------
# cron uses a very small PATH, so set a full one here
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
# Stop apt from ever asking questions (needed for unattended cron runs)
export DEBIAN_FRONTEND=noninteractive

LOG_FILE="/var/log/update_packages.log"   # every run is recorded here
DEFAULT_PACKAGES=(curl vim git)           # the predefined package group

# Use packages given on the command line, otherwise use the default group
if [[ $# -gt 0 ]]; then
    PACKAGES=("$@")
else
    PACKAGES=("${DEFAULT_PACKAGES[@]}")
fi


# SECTION 2: Helper function - print a message and save it to the log
# ---------------------------------------------------------------------------
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}


# SECTION 3: Make sure the script is running as root
# ---------------------------------------------------------------------------
# apt needs root. If a normal user runs this, restart it with sudo.
if [[ $EUID -ne 0 ]]; then
    echo "Root access is needed. Re-running with sudo..."
    exec sudo "$0" "$@"
fi

log "===== Package update started ====="
log "Packages to check: ${PACKAGES[*]}"


# SECTION 4: Refresh the package lists
# ---------------------------------------------------------------------------
# Wait up to 60s if another apt process (e.g. Software Updater) holds the lock
APT_OPTS=(-y -o DPkg::Lock::Timeout=60)

log "Refreshing package lists (apt-get update)..."
if ! apt-get update "${APT_OPTS[@]}" >>"$LOG_FILE" 2>&1; then
    log "ERROR: apt-get update failed. Check the network connection."
    exit 1
fi


# SECTION 5: Update each package in the group
# ---------------------------------------------------------------------------
UPDATED=0; INSTALLED=0; CURRENT=0; FAILED=0

for pkg in "${PACKAGES[@]}"; do

    # Only allow normal package-name characters (blocks typos and odd input)
    if [[ ! $pkg =~ ^[a-z0-9][a-z0-9+.-]+$ ]]; then
        log "SKIPPED: '$pkg' is not a valid package name."
        FAILED=$((FAILED + 1)); continue
    fi

    # Skip packages that do not exist in the Ubuntu repositories
    if ! apt-cache show "$pkg" >/dev/null 2>&1; then
        log "SKIPPED: '$pkg' was not found in the repositories."
        FAILED=$((FAILED + 1)); continue
    fi

    # Is the package already installed on this system?
    if dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "install ok installed"; then
        old_ver=$(dpkg-query -W -f='${Version}' "$pkg")

        # --only-upgrade updates the package but never installs new ones
        if apt-get install --only-upgrade "${APT_OPTS[@]}" "$pkg" >>"$LOG_FILE" 2>&1; then
            new_ver=$(dpkg-query -W -f='${Version}' "$pkg")
            if [[ "$old_ver" != "$new_ver" ]]; then
                log "UPDATED:   $pkg  $old_ver -> $new_ver"
                UPDATED=$((UPDATED + 1))
            else
                log "UP TO DATE: $pkg ($old_ver)"
                CURRENT=$((CURRENT + 1))
            fi
        else
            log "ERROR: failed to update $pkg"
            FAILED=$((FAILED + 1))
        fi

    else
        # Package is missing, so install it
        log "NOT INSTALLED: $pkg - installing it now..."
        if apt-get install "${APT_OPTS[@]}" "$pkg" >>"$LOG_FILE" 2>&1; then
            log "INSTALLED: $pkg $(dpkg-query -W -f='${Version}' "$pkg")"
            INSTALLED=$((INSTALLED + 1))
        else
            log "ERROR: failed to install $pkg"
            FAILED=$((FAILED + 1))
        fi
    fi
done


# SECTION 6: Summary and exit code
# ---------------------------------------------------------------------------
log "----- Summary -----"
log "Updated: $UPDATED | Newly installed: $INSTALLED | Already current: $CURRENT | Problems: $FAILED"
log "===== Package update finished ====="

# Exit 0 = success, 1 = at least one problem (cron/other scripts can check this)
[[ $FAILED -eq 0 ]] && exit 0 || exit 1
