#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="${1:?Usage: $0 path/to/.config}"
if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "::error::Kernel .config not found at $CONFIG_FILE"
  exit 1
fi

REQUIRED=(
  CONFIG_SYSVIPC
  CONFIG_POSIX_MQUEUE
  CONFIG_IPC_NS
  CONFIG_PID_NS
  CONFIG_DEVTMPFS
  CONFIG_NETFILTER_XT_MATCH_ADDRTYPE
  CONFIG_USER_NS
  CONFIG_IP6_NF_NAT
  CONFIG_IP6_NF_TARGET_MASQUERADE
  CONFIG_MACVLAN
  CONFIG_IP_NF_TARGET_REJECT
  CONFIG_IP6_NF_TARGET_REJECT
  CONFIG_NETFILTER_XT_TARGET_LOG
  CONFIG_NETFILTER_XT_MATCH_RECENT
  CONFIG_IP_SET
  CONFIG_IP_SET_HASH_IP
  CONFIG_IP_SET_HASH_NET
  CONFIG_NETFILTER_XT_SET
  CONFIG_TMPFS_POSIX_ACL
  CONFIG_TMPFS_XATTR
)

FORBIDDEN_KABI=(
  CONFIG_CFS_BANDWIDTH
  CONFIG_CGROUP_PIDS
)

missing=0
echo "=== Checking Droidspaces GKI 5.15 options in $CONFIG_FILE ==="
for opt in "${REQUIRED[@]}"; do
  if grep -qx "${opt}=y" "$CONFIG_FILE"; then
    echo "  [OK] ${opt}=y"
  else
    actual="$(grep -E "^(# )?${opt}[= ]" "$CONFIG_FILE" || echo "<absent>")"
    echo "  [FAIL] ${opt} expected =y, got: ${actual}"
    missing=1
  fi
done

echo "=== Checking kABI-breaking options stay disabled ==="
for opt in "${FORBIDDEN_KABI[@]}"; do
  if grep -qx "${opt}=y" "$CONFIG_FILE"; then
    echo "  [FAIL] ${opt}=y is enabled (breaks GKI 5.15 kABI!)"
    missing=1
  else
    echo "  [OK] ${opt} is disabled"
  fi
done

if [[ "$missing" -ne 0 ]]; then
  echo "::error::Droidspaces kernel config verification failed!"
  exit 1
fi

echo "All Droidspaces GKI 5.15 checks passed."
