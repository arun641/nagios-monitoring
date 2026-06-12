#!/usr/bin/env bash
#
# send_nrdp.sh — collect local host/service state and submit to a remote
# Nagios server via NRDP (passive checks). Run from cron on each on-prem node.
#
#   Configure NRDP_URL and NRDP_TOKEN below (or via environment).
#
set -uo pipefail

NRDP_URL="${NRDP_URL:-https://nagios.example.com/nrdp/}"
NRDP_TOKEN="${NRDP_TOKEN:-changeme}"
HOSTNAME_MON="${HOSTNAME_MON:-$(hostname)}"

# Nagios return codes
OK=0; WARN=1; CRIT=2

# --- gather a couple of service results ---------------------------------

# Disk on /
disk=$(df --output=pcent / | tail -1 | tr -dc '0-9')
if   (( disk >= 90 )); then d_rc=$CRIT; d_txt="CRITICAL"
elif (( disk >= 80 )); then d_rc=$WARN; d_txt="WARNING"
else                        d_rc=$OK;   d_txt="OK"; fi
disk_out="DISK ${d_txt} - / at ${disk}% | used=${disk}%;80;90;0;100"

# Load (1-min) per-ish threshold
load1=$(awk '{print $1}' /proc/loadavg)
load_int=${load1%.*}
if   (( load_int >= 8 )); then l_rc=$CRIT; l_txt="CRITICAL"
elif (( load_int >= 4 )); then l_rc=$WARN; l_txt="WARNING"
else                          l_rc=$OK;   l_txt="OK"; fi
load_out="LOAD ${l_txt} - 1min load ${load1} | load1=${load1};4;8;0"

# --- build NRDP XML checkresults ----------------------------------------
xml() {
    local svc="$1" rc="$2" out="$3"
    cat <<EOF
  <checkresult type="service">
    <hostname>${HOSTNAME_MON}</hostname>
    <servicename>${svc}</servicename>
    <state>${rc}</state>
    <output>${out}</output>
  </checkresult>
EOF
}

payload="<?xml version='1.0'?>
<checkresults>
$(xml "Disk Usage" "$d_rc" "$disk_out")
$(xml "System Load" "$l_rc" "$load_out")
</checkresults>"

# --- submit --------------------------------------------------------------
resp=$(curl -sS --max-time 15 "$NRDP_URL" \
    --data-urlencode "token=${NRDP_TOKEN}" \
    --data-urlencode "cmd=submitcheck" \
    --data-urlencode "XMLDATA=${payload}") || {
        echo "NRDP submit failed for ${HOSTNAME_MON}" >&2; exit 1; }

echo "$resp" | grep -q '<status>0</status>' \
    && echo "submitted OK for ${HOSTNAME_MON}" \
    || { echo "NRDP server rejected submission: $resp" >&2; exit 1; }
