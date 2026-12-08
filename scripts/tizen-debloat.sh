#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TOOLS_DIR="$PROJECT_DIR/tools"
LOGS_DIR="$PROJECT_DIR/logs"
TIZEN_BINARY_BASE="https://download.tizen.org/sdk/tizenstudio/official/binary"

find_sdb() {
  if [[ -x "$TOOLS_DIR/data/tools/sdb" ]]; then
    echo "$TOOLS_DIR/data/tools/sdb"
  elif command -v sdb >/dev/null 2>&1; then
    command -v sdb
  elif [[ -x "$HOME/tizen-studio/tools/sdb" ]]; then
    echo "$HOME/tizen-studio/tools/sdb"
  else
    echo ""
  fi
}

SDB_BIN="$(find_sdb)"

require_sdb() {
  SDB_BIN="$(find_sdb)"
  if [[ -z "$SDB_BIN" ]]; then
    echo "Error: 'sdb' (Smart Development Bridge) not found."
    echo ""
    echo "Run the built-in lightweight installer (no Java or full Tizen Studio required):"
    echo "  ./scripts/tizen-debloat.sh install-sdb"
    exit 1
  fi
}

usage() {
  cat <<EOF
Samsung Smart TV (Tizen) Debloat CLI

Usage: $(basename "$0") <command> [arguments]

Commands:
  install-sdb                 Download official standalone SDB binary (macOS / Linux)
  local-ip                    Show this computer's local LAN IP (for TV Host PC IP)
  check                       Verify SDB installation and show connected devices
  info <TV_IP>                Query TV model, Developer Mode status, and port 26101
  connect <TV_IP>             Connect to Samsung TV over port 26101
  disconnect [TV_IP]          Disconnect from TV and optionally stop SDB server
  list                        List all installed apps on the TV (saves backup in logs/)
  remove <PKG_ID> [-y|--yes]  Uninstall a single package by ID
  remove-file <FILE> [options]
                              Uninstall packages listed in FILE (one per line)
                              Options:
                                --dry-run            Preview targeted packages only
                                -y, --yes            Skip interactive confirmation
                                --exclude <PKG,...>  Skip one or more package IDs (repeatable)

Examples:
  ./scripts/tizen-debloat.sh install-sdb
  ./scripts/tizen-debloat.sh local-ip
  ./scripts/tizen-debloat.sh info 192.168.1.50
  ./scripts/tizen-debloat.sh connect 192.168.1.50
  ./scripts/tizen-debloat.sh list
  ./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt --dry-run
  ./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt --exclude com.samsung.tv.tvplus,com.samsung.tv.tvPlusDeeplinker
  ./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt -y
EOF
}

cmd_install_sdb() {
  local os arch suffix index_html latest_zip tmp_zip
  os="$(uname -s)"
  arch="$(uname -m)"

  case "$os" in
    Darwin) suffix="macos-64.zip" ;;
    Linux)  suffix="ubuntu-64.zip" ;;
    *)
      echo "Error: unsupported OS '$os'. Download SDB manually from:"
      echo "  $TIZEN_BINARY_BASE/"
      exit 1
      ;;
  esac

  if [[ "$os" == "Darwin" && "$arch" == "arm64" ]]; then
    if ! arch -x86_64 /usr/bin/true >/dev/null 2>&1; then
      echo "Apple Silicon detected and Rosetta 2 is not installed."
      echo "The official Tizen SDB binary is x86_64 and requires Rosetta 2."
      read -r -p "Install Rosetta 2 now? [y/N] " ans
      if [[ "$ans" =~ ^[yYsS]$ ]]; then
        softwareupdate --install-rosetta --agree-to-license
      else
        echo "Aborted. Install Rosetta 2 with: softwareupdate --install-rosetta --agree-to-license"
        exit 1
      fi
    fi
  fi

  echo "Fetching latest official SDB package list from Tizen repository..."
  index_html="$(mktemp)"
  tmp_zip="$(mktemp "${TMPDIR:-/tmp}/sdb-XXXXXX.zip")"
  trap 'rm -f "$index_html" "$tmp_zip"' EXIT

  curl -fsSL "$TIZEN_BINARY_BASE/" -o "$index_html"
  latest_zip="$(grep -oE "sdb_[0-9.]+_${suffix}" "$index_html" | sort -Vu | tail -n 1 || true)"

  if [[ -z "$latest_zip" ]]; then
    echo "Error: could not locate an SDB package matching '*_${suffix}'."
    exit 1
  fi

  echo "Downloading $latest_zip ..."
  curl -fsSL "$TIZEN_BINARY_BASE/$latest_zip" -o "$tmp_zip"

  rm -rf "$TOOLS_DIR"
  mkdir -p "$TOOLS_DIR"
  unzip -oq "$tmp_zip" -d "$TOOLS_DIR"
  chmod +x "$TOOLS_DIR/data/tools/sdb"

  echo ""
  echo "Installed successfully:"
  "$TOOLS_DIR/data/tools/sdb" version
}

cmd_local_ip() {
  local ips=""
  if command -v ifconfig >/dev/null 2>&1; then
    ips="$(ifconfig | awk '/inet / && $2 != "127.0.0.1" { print $2 }')"
  elif command -v hostname >/dev/null 2>&1; then
    ips="$(hostname -I 2>/dev/null | tr ' ' '\n' | grep -v '^$' || true)"
  fi

  if [[ -z "$ips" ]]; then
    echo "Could not detect a local LAN IP address."
    exit 1
  fi

  echo "Local IPv4 address(es) (use your LAN IP, e.g. 192.168.x.x / 10.x.x.x, as Host PC IP on the TV):"
  while IFS= read -r ip; do
    [[ -n "$ip" ]] && echo "  - $ip"
  done <<< "$ips"
}

cmd_check() {
  require_sdb
  echo "SDB binary: $SDB_BIN"
  "$SDB_BIN" version
  echo ""
  echo "Connected devices:"
  "$SDB_BIN" devices
}

cmd_info() {
  local ip="${1:-}"
  if [[ -z "$ip" ]]; then
    echo "Usage: $(basename "$0") info <TV_IP>"
    exit 1
  fi

  echo "Querying http://${ip}:8001/api/v2/ ..."
  local json
  if ! json="$(curl -fsS --connect-timeout 3 "http://${ip}:8001/api/v2/")"; then
    echo "Error: could not reach TV on port 8001."
    echo "Check that the TV is powered ON (not standby/Art Mode) and on the same network."
    exit 1
  fi

  if command -v python3 >/dev/null 2>&1; then
    python3 -c '
import json, sys
data = json.loads(sys.stdin.read())
dev = data.get("device", {})
print("  Name:           " + str(dev.get("name", "unknown")))
print("  Model:          " + str(dev.get("modelName", "unknown")) + " (" + str(dev.get("model", "")) + ")")
print("  OS:             " + str(dev.get("OS", "unknown")))
print("  PowerState:     " + str(dev.get("PowerState", "unknown")))
print("  DeveloperMode:  " + str(dev.get("developerMode", "0")))
print("  DeveloperIP:    " + str(dev.get("developerIP", "not set")))
' <<< "$json"
  else
    echo "$json"
  fi

  echo ""
  echo "Testing SDB port ${ip}:26101 ..."
  if command -v nc >/dev/null 2>&1 && nc -z -w 3 "$ip" 26101 >/dev/null 2>&1; then
    echo "  Port 26101 is OPEN. Ready to run: ./scripts/tizen-debloat.sh connect $ip"
  else
    echo "  Port 26101 is CLOSED or filtered."
    echo "  Tip: After enabling Developer Mode (12345 in Apps), unplug the TV for 15 seconds"
    echo "       (Cold Reboot) and verify DeveloperIP matches this computer's local IP."
  fi
}

cmd_connect() {
  require_sdb
  local ip="${1:-}"
  if [[ -z "$ip" ]]; then
    echo "Usage: $(basename "$0") connect <TV_IP>"
    exit 1
  fi
  "$SDB_BIN" connect "$ip"
  echo ""
  "$SDB_BIN" devices
}

cmd_disconnect() {
  require_sdb
  local ip="${1:-}"
  if [[ -n "$ip" ]]; then
    "$SDB_BIN" disconnect "$ip"
  else
    "$SDB_BIN" disconnect || true
    "$SDB_BIN" kill-server || true
    echo "Disconnected and stopped local SDB server."
  fi
}

cmd_list() {
  require_sdb
  mkdir -p "$LOGS_DIR"
  local ts out_file
  ts="$(date +%Y%m%d-%H%M%S)"
  out_file="$LOGS_DIR/applist-${ts}.txt"

  echo "Fetching installed apps from TV..."
  if "$SDB_BIN" shell 0 applist | tee "$out_file"; then
    echo ""
    echo "Saved backup to: $out_file"
  else
    echo ""
    echo "Error: failed to list apps. Verify connection with './scripts/tizen-debloat.sh check'."
    exit 1
  fi
}

uninstall_pkg() {
  local pkg_id="$1"
  local output status
  output="$("$SDB_BIN" uninstall "$pkg_id" 2>&1 || true)"

  if grep -q "key\[end\] val\[ok\]" <<< "$output"; then
    status="REMOVED"
  elif grep -q "can not uninstall app" <<< "$output"; then
    status="BLOCKED (store/preinstalled app — remove via TV Apps menu)"
  elif grep -q "Dependency" <<< "$output"; then
    status="BLOCKED (dependency required by another package)"
  elif grep -q "package is not installed" <<< "$output"; then
    status="SKIPPED (not installed or not a removable TPK)"
  else
    status="UNKNOWN"
  fi

  printf "  %-42s -> %s\n" "$pkg_id" "$status"
  if [[ "$status" == "UNKNOWN" ]]; then
    echo "$output" | sed 's/^/      /'
  fi
}

trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

cmd_remove() {
  require_sdb
  local pkg_id=""
  local assume_yes="false"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -y|--yes) assume_yes="true" ;;
      -*)
        echo "Error: unknown option '$1' for remove."
        exit 1
        ;;
      *)
        if [[ -z "$pkg_id" ]]; then
          pkg_id="$1"
        else
          echo "Error: unexpected argument '$1'."
          exit 1
        fi
        ;;
    esac
    shift
  done

  if [[ -z "$pkg_id" ]]; then
    echo "Usage: $(basename "$0") remove <PKG_ID> [-y|--yes]"
    exit 1
  fi

  if [[ "$assume_yes" != "true" ]]; then
    read -r -p "Uninstall '$pkg_id' from TV? [y/N] " ans
    if [[ ! "$ans" =~ ^[yYsS]$ ]]; then
      echo "Cancelled."
      return 0
    fi
  fi

  uninstall_pkg "$pkg_id"
}

cmd_remove_file() {
  require_sdb
  local file=""
  local dry_run="false"
  local assume_yes="false"
  local excludes=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dry-run) dry_run="true" ;;
      -y|--yes)  assume_yes="true" ;;
      --exclude)
        if [[ $# -lt 2 ]]; then
          echo "Error: --exclude requires a package ID (or comma-separated list)."
          exit 1
        fi
        shift
        local IFS=','
        local item
        for item in $1; do
          item="$(trim "$item")"
          [[ -n "$item" ]] && excludes+=("$item")
        done
        ;;
      --exclude=*)
        local raw="${1#*=}"
        local IFS=','
        local item
        for item in $raw; do
          item="$(trim "$item")"
          [[ -n "$item" ]] && excludes+=("$item")
        done
        ;;
      -*)
        echo "Error: unknown option '$1' for remove-file."
        exit 1
        ;;
      *)
        if [[ -z "$file" ]]; then
          file="$1"
        else
          echo "Error: unexpected argument '$1'."
          exit 1
        fi
        ;;
    esac
    shift
  done

  if [[ -z "$file" || ! -f "$file" ]]; then
    echo "Error: provide a valid file with one package ID per line."
    exit 1
  fi

  local ids=()
  local skipped=()
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"
    line="$(trim "$line")"
    [[ -z "$line" ]] && continue

    local is_excluded="false"
    if [[ ${#excludes[@]} -gt 0 ]]; then
      local ex
      for ex in "${excludes[@]}"; do
        if [[ "$line" == "$ex" ]]; then
          is_excluded="true"
          break
        fi
      done
    fi

    if [[ "$is_excluded" == "true" ]]; then
      skipped+=("$line")
    else
      ids+=("$line")
    fi
  done < "$file"

  if [[ ${#skipped[@]} -gt 0 ]]; then
    echo "Excluded (${#skipped[@]}):"
    printf '  - %s\n' "${skipped[@]}"
    echo ""
  fi

  if [[ ${#ids[@]} -eq 0 ]]; then
    echo "No package IDs left to uninstall in $file."
    exit 0
  fi

  echo "Packages targeted (${#ids[@]}):"
  printf '  - %s\n' "${ids[@]}"
  echo ""

  if [[ "$dry_run" == "true" ]]; then
    echo "Dry run complete. No packages were removed."
    exit 0
  fi

  if [[ "$assume_yes" != "true" ]]; then
    read -r -p "Proceed with uninstalling these ${#ids[@]} packages? [y/N] " ans
    if [[ ! "$ans" =~ ^[yYsS]$ ]]; then
      echo "Cancelled."
      exit 0
    fi
  fi

  echo ""
  for id in "${ids[@]}"; do
    uninstall_pkg "$id"
  done
  echo ""
  echo "Done. Perform a Cold Reboot (unplug TV for 10s) to free memory from removed services."
}

case "${1:-}" in
  install-sdb) cmd_install_sdb ;;
  local-ip)    cmd_local_ip ;;
  check)       cmd_check ;;
  info)        cmd_info "${2:-}" ;;
  connect)     cmd_connect "${2:-}" ;;
  disconnect)  cmd_disconnect "${2:-}" ;;
  list)        cmd_list ;;
  remove)      shift; cmd_remove "$@" ;;
  remove-file) shift; cmd_remove_file "$@" ;;
  -h|--help|"") usage ;;
  *)
    echo "Unknown command: $1"
    echo ""
    usage
    exit 1
    ;;
esac
