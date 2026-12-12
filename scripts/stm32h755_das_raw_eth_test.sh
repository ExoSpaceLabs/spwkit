#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DAS_ROOT="${DAS_ROOT:-$ROOT_DIR/thirdparty/device-abstraction-stack}"
STM32_CUBE_H7_DIR="${STM32_CUBE_H7_DIR:-$ROOT_DIR/thirdparty/STM32CubeH7}"
INTERFACE=""
BUILD_ROOT="${SPWKIT_DAS_RAW_BUILD_ROOT:-$ROOT_DIR/build/das-raw-eth}"
OPENOCD_SCRIPTS="${OPENOCD_SCRIPTS:-/usr/share/openocd/scripts}"
ITERATIONS=128
WARMUP=16
CLOCK_HZ=400000000
PAYLOADS="0,16,64,128,256,512,1024,1200,1400,4096"
BULK_BYTES=0
BULK_PAYLOAD=4096
TX_FRAGMENT_GAP_US=0
GDB_BIN=""
OPENOCD_PID=""
REMOTE_PEER_SSH=""
REMOTE_PEER_BIN=""
SSH_CONTROL="${SPWKIT_HIL_SSH_CONTROL:-}"

# DAS is a test-fixture dependency of this STM32 adapter only. SpWKit's
# ordinary CMake build, public headers and packages never reference DAS.
source "$ROOT_DIR/integrations/das_stm32h755_raw_eth/das_release.env"
PINNED_DAS_TAG="${STM32_HIL_DAS_TAG:?missing STM32 test DAS release tag}"
PINNED_DAS_SHA="${STM32_HIL_DAS_COMMIT:?missing STM32 test DAS release commit}"
PINNED_CUBE_SHA="f5c0b7a2b1f6eb26fde150f72edb2d7deb647066"
source "$ROOT_DIR/scripts/lib/thirdparty.sh"

usage() {
  cat <<'USAGE'
Usage:
  bash scripts/stm32h755_das_raw_eth_test.sh \
    --interface enpXsY [options]

Builds a compact no-heap SpWKit raw-Ethernet backend, DAS for the
NUCLEO-H755ZI-Q CM7, the board responder firmware, and a Linux AF_PACKET peer.
It then flashes the board, runs physical Ethernet echo/RTT traffic, and checks
the debugger-visible board evidence.

Options:
  --das-root DIR          Optional DAS checkout root.
                          Default: <repo>/thirdparty/device-abstraction-stack (auto-managed).
  --stm32h7-root DIR      Optional STM32CubeH7 checkout root.
                          Default: <repo>/thirdparty/STM32CubeH7 (auto-managed).
  --interface IFACE       Linux Ethernet interface connected to CN14.
  --peer-ssh USER@HOST    Remote Linux peer (Raspberry Pi) controlled over SSH.
  --peer-bin PATH         Absolute path of the prepared binary on remote peer.
  --build-root DIR        Clean build root.
  --iterations N          Measured RTT exchanges per payload size (default 128).
  --warmup N              Warm-up exchanges per payload size (default 16).
  --clock-hz HZ           DAS CM7 profile: 64000000, 200000000, 300000000, or 400000000.
  --payloads CSV          RTT payload sweep, each value 0..4096 bytes.
  --bulk-bytes N          Verified echoed bytes after RTT sweep; 0 disables bulk.
  --bulk-payload N        Bulk logical packet size 1..4096 (default 4096).
  --tx-fragment-gap-us N  Host-only gap before subsequent DATA fragments (0..2000 us).
  --openocd-scripts DIR   OpenOCD scripts root.
  -h, --help              Show this help.

Hardware:
  NUCLEO-H755ZI-Q CM7
  Ethernet cable on CN14
  JP6/JP7 fitted for the board Ethernet route
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --das-root) DAS_ROOT="$2"; shift 2 ;;
    --stm32h7-root) STM32_CUBE_H7_DIR="$2"; shift 2 ;;
    --interface) INTERFACE="$2"; shift 2 ;;
    --peer-ssh) REMOTE_PEER_SSH="$2"; shift 2 ;;
    --peer-bin) REMOTE_PEER_BIN="$2"; shift 2 ;;
    --build-root) BUILD_ROOT="$2"; shift 2 ;;
    --iterations) ITERATIONS="$2"; shift 2 ;;
    --warmup) WARMUP="$2"; shift 2 ;;
    --clock-hz) CLOCK_HZ="$2"; shift 2 ;;
    --payloads) PAYLOADS="$2"; shift 2 ;;
    --bulk-bytes) BULK_BYTES="$2"; shift 2 ;;
    --bulk-payload) BULK_PAYLOAD="$2"; shift 2 ;;
    --tx-fragment-gap-us) TX_FRAGMENT_GAP_US="$2"; shift 2 ;;
    --openocd-scripts) OPENOCD_SCRIPTS="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

need() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Missing command: $1" >&2
    exit 2
  }
}

# Make every derived CMake installation prefix absolute. A relative --build-root
# otherwise makes firmware find_package(SpWKit) fail after a successful install.
if [[ "$BUILD_ROOT" != /* ]]; then
  BUILD_ROOT="$PWD/$BUILD_ROOT"
fi
[[ "$TX_FRAGMENT_GAP_US" =~ ^(0|[1-9][0-9]{0,3})$ ]] &&
  (( TX_FRAGMENT_GAP_US <= 2000 )) || {
  echo "--tx-fragment-gap-us must be an integer in 0..2000" >&2
  exit 2
}
source "$ROOT_DIR/scripts/lib/hil_prerequisites.sh"
spwkit_hil_prepare_tools

for command in cmake git openocd arm-none-eabi-gcc arm-none-eabi-nm \
               arm-none-eabi-size arm-none-eabi-addr2line ip sudo timeout tee grep python3; do
  need "$command"
done
if command -v gdb-multiarch >/dev/null 2>&1; then
  GDB_BIN=gdb-multiarch
elif command -v arm-none-eabi-gdb >/dev/null 2>&1; then
  GDB_BIN=arm-none-eabi-gdb
else
  echo "Install gdb-multiarch or arm-none-eabi-gdb" >&2
  exit 2
fi

[[ "$ITERATIONS" =~ ^[0-9]+$ ]] && (( ITERATIONS >= 1 && ITERATIONS <= 4096 )) || {
  echo "--iterations must be 1..4096" >&2
  exit 2
}
[[ "$WARMUP" =~ ^[0-9]+$ ]] && (( WARMUP <= 4096 )) || {
  echo "--warmup must be 0..4096" >&2
  exit 2
}
case "$CLOCK_HZ" in
  64000000|200000000|300000000|400000000) ;;
  *) echo "--clock-hz must be one of 64000000, 200000000, 300000000, 400000000" >&2; exit 2 ;;
esac
[[ "$BULK_BYTES" =~ ^[0-9]+$ ]] || {
  echo "--bulk-bytes must be a non-negative integer" >&2
  exit 2
}
[[ "$BULK_PAYLOAD" =~ ^[0-9]+$ ]] &&
  (( BULK_PAYLOAD >= 1 && BULK_PAYLOAD <= 4096 )) || {
  echo "--bulk-payload must be 1..4096" >&2
  exit 2
}
[[ "$PAYLOADS" =~ ^[0-9]+(,[0-9]+)*$ ]] || {
  echo "--payloads must be a comma-separated integer list" >&2
  exit 2
}
IFS=',' read -r -a _payload_values <<< "$PAYLOADS"
for _payload in "${_payload_values[@]}"; do
  (( _payload >= 0 && _payload <= 4096 )) || {
    echo "--payloads values must be 0..4096 for the STM32 compact profile" >&2
    exit 2
  }
done
INTERFACE="$(spwkit_hil_detect_interface "$INTERFACE")"
if [[ -n "$REMOTE_PEER_SSH" ]]; then
  [[ "$REMOTE_PEER_SSH" =~ ^[A-Za-z0-9_.@-]+$ ]] || {
    echo "Unsafe remote SSH hostname" >&2; exit 2;
  }
  [[ "$INTERFACE" =~ ^[A-Za-z0-9_.:-]{1,15}$ ]] || {
    echo "Unsafe remote interface name" >&2; exit 2;
  }
  [[ "$REMOTE_PEER_BIN" =~ ^/[A-Za-z0-9_.+/-]+$ ]] || {
    echo "--peer-bin needs a prepared absolute path on the Pi" >&2; exit 2;
  }
fi

remote_ssh() {
  local -a ssh_args=(-o ControlMaster=auto -o BatchMode=yes -o ConnectTimeout=15)
  if [[ -n "$SSH_CONTROL" ]]; then
    ssh_args+=(-S "$SSH_CONTROL")
  fi
  ssh "${ssh_args[@]}" "$REMOTE_PEER_SSH" "$@"
}

spwkit_prepare_das "$DAS_ROOT" "$PINNED_DAS_SHA" "" "$PINNED_DAS_TAG"
spwkit_prepare_stm32cubeh7 "$STM32_CUBE_H7_DIR" "$PINNED_CUBE_SHA"
DAS_SHA="$(git -C "$DAS_ROOT" rev-parse HEAD)"
CUBE_SHA="$(git -C "$STM32_CUBE_H7_DIR" rev-parse HEAD)"

if [[ -n "$REMOTE_PEER_SSH" ]]; then
  HOST_MAC="$(remote_ssh "cat /sys/class/net/$INTERFACE/address")"
  [[ -n "$HOST_MAC" ]] || {
    echo "Cannot read Pi interface MAC via SSH" >&2; exit 2;
  }
else
  [[ -d "/sys/class/net/$INTERFACE" ]] || {
    echo "Network interface not found: $INTERFACE" >&2; exit 2;
  }
  HOST_MAC="$(cat "/sys/class/net/$INTERFACE/address")"
fi
[[ "$HOST_MAC" =~ ^[0-9a-fA-F]{2}(:[0-9a-fA-F]{2}){5}$ ]] || {
  echo "Invalid host MAC for $INTERFACE: $HOST_MAC" >&2
  exit 2
}
if (( 0x${HOST_MAC%%:*} & 1 )); then
  echo "Host MAC must be unicast: $HOST_MAC" >&2
  exit 2
fi

TOOLCHAIN="$DAS_ROOT/cmake/toolchains/arm-none-eabi.cmake"
BOARD_SPWKIT_BUILD="$BUILD_ROOT/board-spwkit"
BOARD_SPWKIT_INSTALL="$BUILD_ROOT/board-spwkit-install"
DAS_BUILD="$BUILD_ROOT/das"
DAS_INSTALL="$BUILD_ROOT/das-install"
FIRMWARE_BUILD="$BUILD_ROOT/firmware"
HOST_SPWKIT_BUILD="$BUILD_ROOT/host-spwkit"
HOST_SPWKIT_INSTALL="$BUILD_ROOT/host-spwkit-install"
HOST_PEER_BUILD="$BUILD_ROOT/host-peer"
ELF="$FIRMWARE_BUILD/spwkit_das_stm32h755_raw_eth.elf"
HOST_PEER="$HOST_PEER_BUILD/spwkit_das_host_peer"
LOG_DIR="$BUILD_ROOT/evidence"
OPENOCD_LOG="$LOG_DIR/openocd.log"
HOST_LOG="$LOG_DIR/host-rtt.jsonl"
GDB_LOG="$LOG_DIR/board-evidence.log"
SUMMARY_MD="$LOG_DIR/performance-summary.md"
RUN_LOG_DIR="$BUILD_ROOT/logs"
BUILD_BOARD_LOG="$RUN_LOG_DIR/01-board-spwkit.log"
BUILD_DAS_LOG="$RUN_LOG_DIR/02-das.log"
BUILD_FIRMWARE_LOG="$RUN_LOG_DIR/03-firmware.log"
BUILD_HOST_LOG="$RUN_LOG_DIR/04-host.log"
FLASH_LOG="$RUN_LOG_DIR/06-flash.log"

status() {
  printf '[HIL] %s\n' "$*"
}

pass() {
  printf '[HIL] PASS: %s\n' "$*"
}

fail_with_log() {
  local message="$1"
  local log="$2"
  printf '[HIL] FAIL: %s\n' "$message" >&2
  if [[ -f "$log" ]]; then
    printf '[HIL] ---- last 60 log lines: %s ----\n' "$log" >&2
    tail -n 60 "$log" >&2
  fi
  exit 1
}

net_stat() {
  if [[ -n "$REMOTE_PEER_SSH" ]]; then
    remote_ssh "cat /sys/class/net/$INTERFACE/statistics/$1"
  else
    cat "/sys/class/net/$INTERFACE/statistics/$1"
  fi
}

link_carrier() {
  if [[ -n "$REMOTE_PEER_SSH" ]]; then
    remote_ssh "cat /sys/class/net/$INTERFACE/carrier" 2>/dev/null || echo 0
  else
    cat "/sys/class/net/$INTERFACE/carrier" 2>/dev/null || echo 0
  fi
}

link_brief() {
  if [[ -n "$REMOTE_PEER_SSH" ]]; then
    remote_ssh "ip -br link show dev $INTERFACE"
  else
    ip -br link show dev "$INTERFACE"
  fi
}

board_phase_name() {
  case "$1" in
    0x00000000) echo "reset / not started" ;;
    0x00000001) echo "board clocks/time initialization" ;;
    0x00000002) echo "Ethernet initialized; SpWKit port setup" ;;
    0x00000003) echo "physical link up; waiting for VSPW RUN" ;;
    0x00000004) echo "VSPW RUN; payload echo loop" ;;
    0x0000700d) echo "test complete" ;;
    0xdead0101) echo "board LED/clock/time initialization failed" ;;
    0xdead0102) echo "DAS Ethernet initialization failed" ;;
    0xdead0201) echo "SpWKit workspace requirements failed" ;;
    0xdead0202) echo "SpWKit port open/capabilities failed" ;;
    0xdead0203) echo "SpWKit port start failed" ;;
    0xdead0301) echo "VSPW failed to reach RUN" ;;
    0xdead0302) echo "physical Ethernet link unavailable" ;;
    0xdead0401) echo "SpWKit receive failed" ;;
    0xdead0402) echo "SpWKit statistics read failed" ;;
    0xdead0403) echo "SpWKit echo send failed" ;;
    *) echo "unknown phase" ;;
  esac
}

cleanup() {
  if [[ -n "${OPENOCD_PID:-}" ]] && kill -0 "$OPENOCD_PID" 2>/dev/null; then
    kill "$OPENOCD_PID" 2>/dev/null || true
    wait "$OPENOCD_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

rm -rf -- "$BUILD_ROOT"
mkdir -p "$LOG_DIR" "$RUN_LOG_DIR"

# Immutable release identity is recorded alongside measured board/host data.
cat > "$LOG_DIR/dependencies.txt" <<EOF
das_release_tag=$PINNED_DAS_TAG
das_commit=$DAS_SHA
stm32cubeh7_commit=$CUBE_SHA
spwkit_commit=$(git -C "$ROOT_DIR" rev-parse HEAD)
stm32_clock_hz=$CLOCK_HZ
tx_fragment_gap_us=$TX_FRAGMENT_GAP_US
EOF

status "SpWKit STM32H755 raw-Ethernet HIL"
status "interface=$INTERFACE host_mac=$HOST_MAC"
status "DAS release=$PINNED_DAS_TAG revision=$DAS_SHA"
status "clock_hz=$CLOCK_HZ payloads=$PAYLOADS bulk_bytes=$BULK_BYTES bulk_payload=$BULK_PAYLOAD tx_fragment_gap_us=$TX_FRAGMENT_GAP_US"
status "STM32CubeH7 revision=$CUBE_SHA"
status "full build/debug logs: $RUN_LOG_DIR"

status "[1/8] Build compact Cortex-M7 SpWKit"
if ! ( set -e
cmake -S "$ROOT_DIR" -B "$BOARD_SPWKIT_BUILD" \
  -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
  -DDAS_CORE=cm7 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$BOARD_SPWKIT_INSTALL" \
  -DBUILD_SHARED_LIBS=OFF \
  -DSPWKIT_ENABLE_HEAP=OFF \
  -DSPWKIT_BUILD_TESTS=OFF \
  -DSPWKIT_BUILD_CPP_TESTS=OFF \
  -DSPWKIT_BUILD_EXAMPLES=OFF \
  -DSPWKIT_BUILD_CPP_EXAMPLES=OFF \
  -DSPWKIT_BUILD_SIMULATOR=OFF \
  -DSPWKIT_BUILD_UDP=OFF \
  -DSPWKIT_BUILD_DEVICE=OFF \
  -DSPWKIT_BUILD_VSPWD=OFF \
  -DSPWKIT_BUILD_TOOLS=OFF \
  -DSPWKIT_BUILD_CUSE=OFF \
  -DSPWKIT_ENABLE_CPP=OFF \
  -DSPWKIT_VSPW_PACKET_CAPACITY=4096 \
  -DSPWKIT_VSPW_CARRIER_CAPACITY=1500
cmake --build "$BOARD_SPWKIT_BUILD" --parallel
cmake --install "$BOARD_SPWKIT_BUILD"

) >"$BUILD_BOARD_LOG" 2>&1; then
  fail_with_log "Cortex-M7 SpWKit build failed" "$BUILD_BOARD_LOG"
fi
pass "[1/8] Cortex-M7 SpWKit built"

status "[2/8] Build pinned DAS"
if ! ( set -e
cmake -S "$DAS_ROOT" -B "$DAS_BUILD" \
  -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
  -DDAS_CORE=cm7 \
  -DDAS_DEVICE=nucleo_h755zi_q \
  -DSTM32_CUBE_H7_DIR="$STM32_CUBE_H7_DIR" \
  -DDAS_BUILD_HARDWARE_TESTS=OFF \
  -DDAS_BUILD_LINK_TESTS=OFF \
  -DCMAKE_BUILD_TYPE=Release
cmake --build "$DAS_BUILD" --parallel
cmake --install "$DAS_BUILD" --prefix "$DAS_INSTALL"

) >"$BUILD_DAS_LOG" 2>&1; then
  fail_with_log "pinned DAS build failed" "$BUILD_DAS_LOG"
fi
pass "[2/8] DAS built"

status "[3/8] Build STM32H755 SpWKit/DAS raw-Ethernet firmware"
if ! ( set -e
cmake -S "$ROOT_DIR/integrations/das_stm32h755_raw_eth" -B "$FIRMWARE_BUILD" \
  -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
  -DDAS_CORE=cm7 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH="$BOARD_SPWKIT_INSTALL;$DAS_INSTALL" \
  -DSPWKIT_DAS_HOST_MAC="$HOST_MAC" \
  -DSPWKIT_DAS_CORE_HZ="$CLOCK_HZ"
cmake --build "$FIRMWARE_BUILD" --parallel
[[ -s "$ELF" ]] || { echo "Firmware not found: $ELF" >&2; exit 1; }
arm-none-eabi-nm -g "$ELF" | grep -q 'g_spwkit_das_raw_evidence'

) >"$BUILD_FIRMWARE_LOG" 2>&1; then
  fail_with_log "STM32H755 HIL firmware build failed" "$BUILD_FIRMWARE_LOG"
fi
pass "[3/8] firmware built: $(arm-none-eabi-size "$ELF" | tail -n 1)"

if [[ -n "$REMOTE_PEER_SSH" ]]; then
  status "[4/8] Verify remote Pi native AF_PACKET peer"
  remote_ssh "test -x '$REMOTE_PEER_BIN'" || {
    echo "[HIL] Pi peer not built; run stm32h755_pi_peer_prepare.sh over SSH" >&2
    exit 2
  }
  pass "[4/8] Pi peer verified at $REMOTE_PEER_BIN"
else
status "[4/8] Build native compact SpWKit and AF_PACKET peer"
if ! ( set -e
cmake -S "$ROOT_DIR" -B "$HOST_SPWKIT_BUILD" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$HOST_SPWKIT_INSTALL" \
  -DBUILD_SHARED_LIBS=OFF \
  -DSPWKIT_BUILD_TESTS=OFF \
  -DSPWKIT_BUILD_CPP_TESTS=OFF \
  -DSPWKIT_BUILD_EXAMPLES=OFF \
  -DSPWKIT_BUILD_CPP_EXAMPLES=OFF \
  -DSPWKIT_BUILD_SIMULATOR=OFF \
  -DSPWKIT_BUILD_UDP=OFF \
  -DSPWKIT_BUILD_DEVICE=OFF \
  -DSPWKIT_BUILD_VSPWD=OFF \
  -DSPWKIT_BUILD_TOOLS=OFF \
  -DSPWKIT_BUILD_CUSE=OFF \
  -DSPWKIT_ENABLE_HEAP=ON \
  -DSPWKIT_ENABLE_CPP=OFF \
  -DSPWKIT_VSPW_PACKET_CAPACITY=4096 \
  -DSPWKIT_VSPW_CARRIER_CAPACITY=1500
cmake --build "$HOST_SPWKIT_BUILD" --parallel
cmake --install "$HOST_SPWKIT_BUILD"
cmake -S "$ROOT_DIR/integrations/das_stm32h755_raw_eth/host" \
  -B "$HOST_PEER_BUILD" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH="$HOST_SPWKIT_INSTALL"
cmake --build "$HOST_PEER_BUILD" --parallel
[[ -x "$HOST_PEER" ]] || { echo "Host peer not found: $HOST_PEER" >&2; exit 1; }

) >"$BUILD_HOST_LOG" 2>&1; then
  fail_with_log "Linux AF_PACKET peer build failed" "$BUILD_HOST_LOG"
fi
pass "[4/8] host AF_PACKET peer built"

fi
status "[5/8] Bring up Linux Ethernet interface $INTERFACE ($HOST_MAC)"
if [[ -n "$REMOTE_PEER_SSH" ]]; then
  remote_ssh "ip link show dev '$INTERFACE'" >/dev/null
else
  sudo ip link set dev "$INTERFACE" up
fi
status "host link: $(link_brief)"
status "carrier(before board start)=$(link_carrier)"
pass "[5/8] host interface prepared"

status "[6/8] Start OpenOCD and flash/run CM7 firmware"
openocd -s "$OPENOCD_SCRIPTS" \
  -f "$ROOT_DIR/scripts/openocd_h755.cfg" \
  -c "init; reset halt" >"$OPENOCD_LOG" 2>&1 &
OPENOCD_PID=$!
for _ in $(seq 1 100); do
  grep -q "Listening on port 3333 for gdb connections" "$OPENOCD_LOG" 2>/dev/null && break
  kill -0 "$OPENOCD_PID" 2>/dev/null || {
    cat "$OPENOCD_LOG" >&2
    exit 1
  }
  sleep 0.1
done
grep -q "Listening on port 3333 for gdb connections" "$OPENOCD_LOG" || {
  cat "$OPENOCD_LOG" >&2
  echo "OpenOCD GDB server did not become ready" >&2
  exit 1
}
if ! "$GDB_BIN" -q "$ELF" -batch \
  -x "$ROOT_DIR/scripts/gdb/stm32h755_das_raw_eth_start.gdb" >"$FLASH_LOG" 2>&1; then
  fail_with_log "flash/start GDB sequence failed" "$FLASH_LOG"
fi

for _ in $(seq 1 100); do
  [[ "$(link_carrier)" == "1" ]] && break
  sleep 0.1
done
[[ "$(link_carrier)" == "1" ]] || {
  fail_with_log "no Ethernet carrier on $INTERFACE after board start" "$OPENOCD_LOG"
}
status "carrier(after board start)=1"
pass "[6/8] firmware flashed and physical Ethernet carrier detected"

HOST_TX_PACKETS_BEFORE="$(net_stat tx_packets)"
HOST_RX_PACKETS_BEFORE="$(net_stat rx_packets)"
HOST_TX_BYTES_BEFORE="$(net_stat tx_bytes)"
HOST_RX_BYTES_BEFORE="$(net_stat rx_bytes)"

status "[7/8] Run physical AF_PACKET/VSPW echo and RTT campaign"
set +e
if [[ -n "$REMOTE_PEER_SSH" ]]; then
  # The binary on the Pi has cap_net_raw; do not require remote root or
  # redirect standard input away from its SSH control session.
  remote_ssh "'$REMOTE_PEER_BIN' --interface '$INTERFACE' --iterations '$ITERATIONS' --warmup '$WARMUP' --payloads '$PAYLOADS' --bulk-bytes '$BULK_BYTES' --bulk-payload '$BULK_PAYLOAD' --tx-fragment-gap-us '$TX_FRAGMENT_GAP_US'" 2>&1 | tee "$HOST_LOG"
  HOST_RC=${PIPESTATUS[0]}
else
  sudo "$HOST_PEER" \
    --interface "$INTERFACE" \
    --iterations "$ITERATIONS" \
    --warmup "$WARMUP" \
    --payloads "$PAYLOADS" \
    --bulk-bytes "$BULK_BYTES" \
    --bulk-payload "$BULK_PAYLOAD" \
    --tx-fragment-gap-us "$TX_FRAGMENT_GAP_US" 2>&1 | tee "$HOST_LOG"
  HOST_RC=${PIPESTATUS[0]}
fi
set -e
HOST_TX_PACKETS_AFTER="$(net_stat tx_packets)"
HOST_RX_PACKETS_AFTER="$(net_stat rx_packets)"
HOST_TX_BYTES_AFTER="$(net_stat tx_bytes)"
HOST_RX_BYTES_AFTER="$(net_stat rx_bytes)"
status "host NIC delta: tx_packets=$((HOST_TX_PACKETS_AFTER-HOST_TX_PACKETS_BEFORE)) rx_packets=$((HOST_RX_PACKETS_AFTER-HOST_RX_PACKETS_BEFORE)) tx_bytes=$((HOST_TX_BYTES_AFTER-HOST_TX_BYTES_BEFORE)) rx_bytes=$((HOST_RX_BYTES_AFTER-HOST_RX_BYTES_BEFORE))"
if (( HOST_RC == 0 )); then
  pass "[7/8] VSPW raw-Ethernet campaign completed"
else
  status "[7/8] VSPW campaign failed; collecting board evidence before exit"
fi

status "[8/8] Read board/fault evidence"
set +e
"$GDB_BIN" -q "$ELF" -batch \
  -x "$ROOT_DIR/scripts/gdb/stm32h755_das_raw_eth_evidence.gdb" >"$GDB_LOG" 2>&1
GDB_RC=$?
set -e

if [[ -f "$GDB_LOG" ]]; then
  grep -E '^(halt_pc|halt_lr|halt_msp|is_exception|fault_sp|stacked_r0|stacked_r1|stacked_r2|stacked_r3|stacked_r12|stacked_lr|stacked_pc|stacked_xpsr|scb_cfsr|scb_hfsr|scb_mmfar|scb_bfar|magic|phase|result|workspace_bytes|max_packet_size|link_speed_mbps|link_duplex|core_hz|das_tx_count|das_rx_poll_count|das_rx_success_count|das_tx_successes|das_tx_failures|das_rx_errors|das_rx_empty_polls|das_last_tx_size|das_last_rx_size|das_last_tx_header|das_last_rx_header)=' "$GDB_LOG" || true
  grep -E '^RESULT:' "$GDB_LOG" || true

  BOARD_PHASE="$(sed -n 's/^phase=//p' "$GDB_LOG" | tail -n 1)"
  HALT_PC="$(sed -n 's/^halt_pc=//p' "$GDB_LOG" | tail -n 1)"
  IS_EXCEPTION="$(sed -n 's/^is_exception=//p' "$GDB_LOG" | tail -n 1)"
  STACKED_PC="$(sed -n 's/^stacked_pc=//p' "$GDB_LOG" | tail -n 1)"
  if [[ -n "$BOARD_PHASE" ]]; then
    status "board phase: $BOARD_PHASE ($(board_phase_name "$BOARD_PHASE"))"
  fi
  if [[ -n "$HALT_PC" ]]; then
    HALT_LOCATION="$(arm-none-eabi-addr2line -f -C -e "$ELF" "$HALT_PC" | paste -sd ' ' -)"
    status "MCU handler location: $HALT_LOCATION"
  fi
  if [[ "$IS_EXCEPTION" == "1" && -n "$STACKED_PC" ]]; then
    STACKED_LOCATION="$(arm-none-eabi-addr2line -f -C -e "$ELF" "$STACKED_PC" | paste -sd ' ' -)"
    status "MCU faulting instruction: $STACKED_LOCATION"
  elif [[ "$IS_EXCEPTION" == "0" ]]; then
    status "MCU halted in normal thread execution; no exception frame"
  fi
fi

if (( HOST_RC != 0 )); then
  echo "[HIL] FAIL: host VSPW campaign exited $HOST_RC" >&2
  echo "[HIL] inspect: $HOST_LOG" >&2
  echo "[HIL] inspect: $GDB_LOG" >&2
  echo "[HIL] inspect: $OPENOCD_LOG" >&2
  exit "$HOST_RC"
fi
OBSERVED_CORE_HZ="$(sed -n 's/^core_hz=//p' "$GDB_LOG" | tail -n 1)"
if [[ "$OBSERVED_CORE_HZ" != "$CLOCK_HZ" ]]; then
  echo "[HIL] FAIL: requested core clock $CLOCK_HZ Hz but board reported ${OBSERVED_CORE_HZ:-missing}" >&2
  exit 1
fi
if (( GDB_RC != 0 )) || ! grep -q '^RESULT: PASS$' "$GDB_LOG"; then
  echo "[HIL] FAIL: board evidence did not satisfy the HIL contract" >&2
  echo "[HIL] inspect: $HOST_LOG" >&2
  echo "[HIL] inspect: $GDB_LOG" >&2
  echo "[HIL] inspect: $OPENOCD_LOG" >&2
  exit 1
fi

# A PASS is not acceptable if the instrumented protocol evidence was lost.
if ! python3 "$ROOT_DIR/scripts/validate_vspw_hil_evidence.py" \
    --host "$HOST_LOG" --board "$GDB_LOG" --bulk-bytes "$BULK_BYTES"; then
  echo "[HIL] FAIL: protocol diagnostics missing or inconsistent" >&2
  echo "[HIL] inspect: $HOST_LOG" >&2
  echo "[HIL] inspect: $GDB_LOG" >&2
  exit 1
fi

host_label=pc
if [[ -n "$REMOTE_PEER_SSH" ]]; then host_label=pi; fi
python3 "$ROOT_DIR/scripts/summarize_stm32h755_das_raw_eth.py" \
  --host "$HOST_LOG" \
  --board "$GDB_LOG" \
  --linux-host "$host_label" \
  --output "$SUMMARY_MD"

pass "[8/8] board evidence validated"
echo
echo "========== HIL RESULT =========="
echo "STM32H755 DAS raw-Ethernet HIL: PASS ($CLOCK_HZ Hz)"
echo "Performance summary: $SUMMARY_MD"
echo "Host RTT evidence:   $HOST_LOG"
echo "Board evidence:      $GDB_LOG"
echo "OpenOCD log:         $OPENOCD_LOG"
echo "Build/debug logs:    $RUN_LOG_DIR"
echo "================================"
