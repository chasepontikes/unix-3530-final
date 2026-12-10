#!/bin/bash

# Purpose : Check the network, update the system's network tools, and

# SECTION 1: Settings
# ---------------------------------------------------------------------------

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
# Stop apt from asking questions
export DEBIAN_FRONTEND=noninteractive

LOG_FILE="/var/log/update_network.log"    # every run is recorded here
PING_TARGET="1.1.1.1"                     # tests raw internet
DNS_TARGET="archive.ubuntu.com"           # tests DNS name lookup

# Network tools to check/update 
NETWORK_TOOLS=(
    network-manager     # manages Wi-Fi / Ethernet on Ubuntu Desktop
    netplan.io          # network configuration layer
    iproute2            # the 'ip' command
    iputils-ping        # the 'ping' command
    bind9-dnsutils      # 'dig' and 'nslookup'
    net-tools           # 'ifconfig' and 'netstat'
    traceroute          # path tracing
    curl                # web/download testing
    wget                # downloads
    openssh-client      # ssh
)


# SECTION 2: Helper function - print a message and save it to the log
# ---------------------------------------------------------------------------
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}


# SECTION 3: Helper function - test internet and DNS
# ---------------------------------------------------------------------------
# Returns 0 only if BOTH the ping and the DNS lookup work
check_connectivity() {
    local ok=0
    if ping -c 2 -W 3 "$PING_TARGET" >/dev/null 2>&1; then
        log "  Internet (ping $PING_TARGET): OK"
    else
        log "  Internet (ping $PING_TARGET): FAILED"; ok=1
    fi
    if getent hosts "$DNS_TARGET" >/dev/null 2>&1; then
        log "  DNS lookup ($DNS_TARGET):   OK"
    else
        log "  DNS lookup ($DNS_TARGET):   FAILED"; ok=1
    fi
    return $ok
}


# SECTION 4: Make sure the script is running as root
# ---------------------------------------------------------------------------
# apt and network tools need root. If a normal user runs this, restart with sudo.
if [[ $EUID -ne 0 ]]; then
    echo "Root access is needed. Re-running with sudo..."
    exec sudo "$0" "$@"
fi

log "===== Network update started ====="


# SECTION 5: Show the current network state (before any changes)
# ---------------------------------------------------------------------------
log "--- Current network state ---"
log "Interfaces and IP addresses:"
ip -brief address 2>&1 | tee -a "$LOG_FILE"
log "Default gateway:"
ip route show default 2>&1 | tee -a "$LOG_FILE"
log "DNS servers:"
resolvectl dns 2>&1 | tee -a "$LOG_FILE"
if command -v nmcli >/dev/null 2>&1; then
    log "NetworkManager device status:"
    nmcli device status 2>&1 | tee -a "$LOG_FILE"
fi


# SECTION 6: Connectivity check 
# ---------------------------------------------------------------------------
log "--- Connectivity check (before) ---"
if ! check_connectivity; then
    # Without internet apt cannot download updates, so stop here
    log "ERROR: No working connection. Network tool updates were skipped."
    log "===== Network update finished (with errors) ====="
    exit 1
fi


# SECTION 7: Update the network tools
# ---------------------------------------------------------------------------
# Wait up to 60s if another apt process holds the lock
APT_OPTS=(-y -o DPkg::Lock::Timeout=60)
UPDATED=0; INSTALLED=0; CURRENT=0; FAILED=0

log "--- Updating network tools ---"
log "Refreshing package lists (apt-get update)..."
if ! apt-get update "${APT_OPTS[@]}" >>"$LOG_FILE" 2>&1; then
    log "ERROR: apt-get update failed."
    exit 1
fi

for pkg in "${NETWORK_TOOLS[@]}"; do
    # Is the tool already installed?
    if dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "install ok installed"; then
        old_ver=$(dpkg-query -W -f='${Version}' "$pkg")
        # --only-upgrade updates the package but never adds new ones
        if apt-get install --only-upgrade "${APT_OPTS[@]}" "$pkg" >>"$LOG_FILE" 2>&1; then
            new_ver=$(dpkg-query -W -f='${Version}' "$pkg")
            if [[ "$old_ver" != "$new_ver" ]]; then
                log "UPDATED:    $pkg  $old_ver -> $new_ver"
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
        # Tool is missing, so install it
        log "NOT INSTALLED: $pkg - installing it now..."
        if apt-get install "${APT_OPTS[@]}" "$pkg" >>"$LOG_FILE" 2>&1; then
            log "INSTALLED:  $pkg"
            INSTALLED=$((INSTALLED + 1))
        else
            log "ERROR: failed to install $pkg"
            FAILED=$((FAILED + 1))
        fi
    fi
done


# SECTION 8: Refresh the network configuration 
# ---------------------------------------------------------------------------
log "--- Refreshing network configuration ---"

# Clear cached DNS answers so stale records are not used
if resolvectl flush-caches >>"$LOG_FILE" 2>&1; then
    log "DNS cache flushed."
else
    log "WARNING: could not flush the DNS cache."
fi

# Make NetworkManager re-read its connection files from disk
if command -v nmcli >/dev/null 2>&1; then
    if nmcli connection reload >>"$LOG_FILE" 2>&1; then
        log "NetworkManager connection files reloaded."
    else
        log "WARNING: could not reload NetworkManager connections."
    fi
fi

# Check the Netplan configuration files are valid (generate only, does not apply)
if command -v netplan >/dev/null 2>&1; then
    if netplan generate >>"$LOG_FILE" 2>&1; then
        log "Netplan configuration is valid."
    else
        log "WARNING: Netplan reported a problem (see $LOG_FILE)."
    fi
fi


# SECTION 9: Connectivity check 
# ---------------------------------------------------------------------------
log "--- Connectivity check (after) ---"
check_connectivity || FAILED=$((FAILED + 1))


# SECTION 10: Summary and exit code
# ---------------------------------------------------------------------------
log "----- Summary -----"
log "Updated: $UPDATED | Newly installed: $INSTALLED | Already current: $CURRENT | Problems: $FAILED"
log "===== Network update finished ====="

# Exit 0 = success, 1 = at least one problem (cron/other scripts can check this)
[[ $FAILED -eq 0 ]] && exit 0 || exit 1
