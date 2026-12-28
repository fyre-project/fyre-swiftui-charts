#!/usr/bin/env bash
# Runs the tests in simulators. `swift test` runs them on a Mac.
#
#   ./scripts/test-simulators.sh                 Build the tests, and run them on an iPhone, an Apple TV and an Apple Vision Pro
#   ./scripts/test-simulators.sh build iphone    Only build them for one of these: iphone, tv or vision
#   ./scripts/test-simulators.sh run iphone      Only run what is built. SUITES="ChartTests" runs only these. RangeUITests is one, too
#
# Every device is a simulator of its own, "Fyre tests …", without a window. The script makes it if it is not there. SIMULATOR names another one, such as an iPad.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

DERIVED_DATA="${DERIVED_DATA:-.build/simulators}"

# Prints the simulator with this name, and makes it first if there is none.
simulator() {
  local name="$1" type="$2" system="$3" udid runtime
  udid="$(xcrun simctl list devices available | sed -n "s/^ *$name (\([0-9A-F-]*\)).*/\1/p" | head -1)"
  if [[ -z "$udid" ]]; then
    runtime="$(xcrun simctl list runtimes available | sed -n "s/^$system .* - \(com.apple.*\)$/\1/p" | tail -1)"
    udid="$(xcrun simctl create "$name" "$type" "$runtime")"
  fi
  echo "$udid"
}

system() {
  case "$1" in
    iphone) echo iOS ;;
    tv) echo tvOS ;;
    vision) echo visionOS ;;
    *) echo "There is no device '$1'." >&2; exit 1 ;;
  esac
}

# A finger only moves in a UI test, and that one is for an iPhone or iPad.
schemes() {
  echo FyreChartsTests
  [[ "$1" != iphone ]] || echo RangeUITests
}

build() {
  local scheme
  for scheme in $(schemes "$1"); do
    xcodebuild -quiet -project Example/Example.xcodeproj -scheme "$scheme" -configuration Debug -destination "generic/platform=$(system "$1") Simulator" \
      -derivedDataPath "$DERIVED_DATA/$1" ARCHS="$(uname -m)" build-for-testing
  done
}

run() {
  local udid="${SIMULATOR:-}" scheme suite suites failed=0
  if [[ -z "$udid" ]]; then
    case "$1" in
      iphone) udid="$(simulator "Fyre tests iPhone" "iPhone 18 Pro" iOS)" ;;
      tv) udid="$(simulator "Fyre tests TV" "Apple TV 4K (4th generation)" tvOS)" ;;
      vision) udid="$(simulator "Fyre tests Vision" "Apple Vision Pro" visionOS)" ;;
    esac
  fi
  xcrun simctl bootstatus "$udid" -b > /dev/null
  trap 'xcrun simctl shutdown "'"$udid"'" 2> /dev/null || true' EXIT
  for scheme in $(schemes "$1"); do
    suites=()
    for suite in ${SUITES:-}; do
      if [[ "$suite" == RangeUITests && "$scheme" == RangeUITests || "$suite" != RangeUITests && "$scheme" != RangeUITests ]]; then
        suites+=("-only-testing:$scheme/$suite")
      fi
    done
    [[ -z "${SUITES:-}" || ${#suites[@]} -gt 0 ]] || continue
    # The second one also runs if the first one fails.
    xcodebuild -project Example/Example.xcodeproj -scheme "$scheme" -destination "platform=$(system "$1") Simulator,id=$udid" \
      -derivedDataPath "$DERIVED_DATA/$1" -parallel-testing-enabled NO ${suites[@]+"${suites[@]}"} test-without-building || failed=1
  done
  return "$failed"
}

case "${1:-all}" in
  build) build "$2" ;;
  run) run "$2" ;;
  all)
    for device in iphone tv vision; do
      "$0" build "$device"
      "$0" run "$device"
    done ;;
  *) sed -n '2,8p' "$0"; exit 1 ;;
esac
