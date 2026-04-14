#!/usr/bin/env bash

# check_vm_health.sh
# Confirms the health of a virtual machine by checking CPU load, disk usage, memory, and swap.

EXPLAIN=false

if [[ "$1" == "explain" ]]; then
  EXPLAIN=true
fi

# Get uptime load averages (1 min) for CPU health summary
CPU_LOAD=$(uptime 2>/dev/null | awk -F'load average:' '{print $2}' | awk -F',' '{print $1}' | xargs)

# Get total and used memory in MiB
MEM_INFO=$(free -m | awk 'NR==2 {printf "%s %s %s", $2, $3, $4}')
MEM_TOTAL=$(echo "$MEM_INFO" | awk '{print $1}')
MEM_USED=$(echo "$MEM_INFO" | awk '{print $2}')
MEM_FREE=$(echo "$MEM_INFO" | awk '{print $3}')
MEM_PERCENT=$(( MEM_USED * 100 / MEM_TOTAL ))

# Get swap usage in MiB
SWAP_INFO=$(free -m | awk 'NR==3 {printf "%s %s %s", $2, $3, $4}')
SWAP_TOTAL=$(echo "$SWAP_INFO" | awk '{print $1}')
SWAP_USED=$(echo "$SWAP_INFO" | awk '{print $2}')
SWAP_PERCENT=0
if [[ "$SWAP_TOTAL" -gt 0 ]]; then
  SWAP_PERCENT=$(( SWAP_USED * 100 / SWAP_TOTAL ))
fi

# Get root filesystem usage
DISK_INFO=$(df -h / | awk 'NR==2 {printf "%s %s %s %s", $2, $3, $4, $5}')
DISK_SIZE=$(echo "$DISK_INFO" | awk '{print $1}')
DISK_USED=$(echo "$DISK_INFO" | awk '{print $2}')
DISK_AVAIL=$(echo "$DISK_INFO" | awk '{print $3}')
DISK_PERCENT=$(echo "$DISK_INFO" | awk '{print $4}' | tr -d '%')

# Thresholds
CPU_THRESHOLD=1.5
MEM_THRESHOLD=85
DISK_THRESHOLD=90
SWAP_THRESHOLD=50

STATUS_OK=true
REASONS=()

# Evaluate CPU health by comparing 1-min load average to number of CPUs
CPU_COUNT=$(nproc 2>/dev/null || echo 1)
CPU_SCORE=$(awk "BEGIN {print $CPU_LOAD / $CPU_COUNT}")
CPU_FLAG=false
if (( $(echo "$CPU_SCORE > $CPU_THRESHOLD" | bc -l) )); then
  STATUS_OK=false
  CPU_FLAG=true
  REASONS+=("High CPU load: ${CPU_LOAD} (per-core ${CPU_SCORE})")
fi

if [[ "$MEM_PERCENT" -ge $MEM_THRESHOLD ]]; then
  STATUS_OK=false
  REASONS+=("High memory usage: ${MEM_PERCENT}% used")
fi

if [[ "$DISK_PERCENT" -ge $DISK_THRESHOLD ]]; then
  STATUS_OK=false
  REASONS+=("Low disk space: ${DISK_PERCENT}% used on / ")
fi

if [[ "$SWAP_TOTAL" -gt 0 && "$SWAP_PERCENT" -ge $SWAP_THRESHOLD ]]; then
  STATUS_OK=false
  REASONS+=("High swap usage: ${SWAP_PERCENT}% used")
fi

if $STATUS_OK; then
  echo "VM health: OK"
else
  echo "VM health: WARNING"
fi

if $EXPLAIN; then
  echo ""
  echo "Detailed health summary:" 
  echo "  CPU load average (1m): ${CPU_LOAD}"
  echo "  CPU cores: ${CPU_COUNT}"
  echo "  CPU load per core score: ${CPU_SCORE}"
  echo "  Memory total: ${MEM_TOTAL} MiB"
  echo "  Memory used: ${MEM_USED} MiB (${MEM_PERCENT}%)"
  echo "  Memory free: ${MEM_FREE} MiB"
  echo "  Swap total: ${SWAP_TOTAL} MiB"
  echo "  Swap used: ${SWAP_USED} MiB (${SWAP_PERCENT}%)"
  echo "  Root disk size: ${DISK_SIZE}"
  echo "  Root disk used: ${DISK_USED}"
  echo "  Root disk available: ${DISK_AVAIL}"
  echo "  Root disk use: ${DISK_PERCENT}%"
  echo ""
  if [[ ${#REASONS[@]} -eq 0 ]]; then
    echo "  No issues detected. The VM appears healthy across CPU, memory, swap, and disk usage."
  else
    echo "  Issues detected:" 
    for reason in "${REASONS[@]}"; do
      echo "    - ${reason}"
    done
  fi
fi
