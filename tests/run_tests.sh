#!/usr/bin/env bash
# shellcheck disable=SC2034
# Offline unit + dry-run tests for firefox_installer.sh;
# the globals below are consumed by the sourced installer.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../firefox_installer.sh
source "$ROOT/firefox_installer.sh"

PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'ok   %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$1" >&2; }

assert_eq() { # expected actual label
  if [[ $1 == "$2" ]]; then pass "$3"; else fail "$3 (expected [$1], got [$2])"; fi
}

assert_contains() { # haystack needle label
  if [[ $1 == *"$2"* ]]; then pass "$3"; else fail "$3 (missing [$2])"; fi
}

assert_not_contains() {
  if [[ $1 != *"$2"* ]]; then pass "$3"; else fail "$3 (unexpected [$2])"; fi
}

assert_fails() { # label -- command...
  local label=$1
  shift
  if ( "$@" ) >/dev/null 2>&1; then fail "$label (expected failure)"; else pass "$label"; fi
}

FIXTURE_VERSIONS=$(cat <<'JSON'
{
    "FIREFOX_AURORA": "",
    "FIREFOX_DEVEDITION": "162.0b4",
    "FIREFOX_ESR": "153.8.0esr",
    "FIREFOX_ESR115": "115.46.0esr",
    "FIREFOX_ESR_NEXT": "",
    "FIREFOX_NIGHTLY": "163.0a1",
    "LATEST_FIREFOX_DEVEL_VERSION": "162.0b4",
    "LATEST_FIREFOX_RELEASED_DEVEL_VERSION": "162.0b4",
    "LATEST_FIREFOX_VERSION": "161.0",
    "LAST_RELEASE_DATE": "2026-11-24"
}
JSON
)

# ---------------------------------------------------------------- metadata

VERSIONS_JSON=$FIXTURE_VERSIONS
assert_eq "161.0" "$(channel_version firefox)" "channel_version firefox"
assert_eq "153.8.0esr" "$(channel_version esr)" "channel_version esr (not ESR115)"
assert_eq "162.0b4" "$(channel_version beta)" "channel_version beta"
assert_eq "163.0a1" "$(channel_version nightly)" "channel_version nightly"
assert_eq "162.0b4" "$(channel_version devedition)" "channel_version devedition"
assert_eq "" "$(json_string FIREFOX_AURORA)" "json_string empty value"
assert_eq "" "$(json_string NO_SUCH_KEY)" "json_string missing key"

# ---------------------------------------------------------------- validation

for v in 161.0 161.0.2 128.0; do
  if valid_version firefox "$v"; then pass "valid release $v"; else fail "valid release $v"; fi
done
for v in 153.8.0esr 140.4.0esr; do
  if valid_version esr "$v"; then pass "valid esr $v"; else fail "valid esr $v"; fi
done
for v in 162.0b4 149.0b10; do
  if valid_version beta "$v"; then pass "valid beta $v"; else fail "valid beta $v"; fi
done
assert_eq "0" "$(valid_version nightly 163.0a1; echo $?)" "valid nightly"
assert_fails "reject release beta version" valid_version firefox 161.0b1
assert_fails "reject esr missing suffix" valid_version esr 140.4.0
assert_fails "reject nightly release version" valid_version nightly 163.0
assert_fails "reject spaces" valid_version firefox "161.0 1.0"
assert_fails "reject shell metacharacters" valid_version firefox "161.0;rm"
assert_fails "reject empty" valid_version firefox ""

# ---------------------------------------------------------------- arch + URLs

ARCH_DIR=x86_64
OS_PARAM=linux64
MOZ_CDN=https://cdn.example/pub
MOZ_PRODUCT=https://download.example

assert_eq "https://download.example/?product=firefox-latest-ssl&os=linux64&lang=en-US" \
  "$(latest_url firefox en-US)" "latest_url firefox x86_64"
assert_eq "https://download.example/?product=firefox-esr-latest-ssl&os=linux64&lang=de" \
  "$(latest_url esr de)" "latest_url esr"
assert_eq "https://download.example/?product=firefox-nightly-latest-ssl&os=linux64&lang=en-US" \
  "$(latest_url nightly en-US)" "latest_url nightly"

ARCH_DIR=aarch64
OS_PARAM=linux64-aarch64
assert_eq "https://download.example/?product=firefox-beta-latest-ssl&os=linux64-aarch64&lang=en-US" \
  "$(latest_url beta en-US)" "latest_url aarch64"

ARCH_DIR=x86_64
OS_PARAM=linux64
assert_eq "https://cdn.example/pub/firefox/releases/161.0/linux-x86_64/en-US/firefox-161.0.tar.xz" \
  "$(archive_url firefox 161.0 en-US)" "archive_url release"
assert_eq "https://cdn.example/pub/firefox/releases/140.4.0esr/linux-x86_64/en-US/firefox-140.4.0esr.tar.xz" \
  "$(archive_url esr 140.4.0esr en-US)" "archive_url esr has one esr"
assert_eq "https://cdn.example/pub/firefox/releases/162.0b4/linux-x86_64/en-US/firefox-162.0b4.tar.xz" \
  "$(archive_url beta 162.0b4 en-US)" "archive_url beta"
assert_eq "https://cdn.example/pub/devedition/releases/162.0b4/linux-x86_64/en-US/firefox-162.0b4.tar.xz" \
  "$(archive_url devedition 162.0b4 en-US)" "archive_url devedition path"
assert_eq "https://cdn.example/pub/firefox/nightly/latest-mozilla-central/firefox-163.0a1.en-US.linux-x86_64.tar.xz" \
  "$(archive_url nightly 163.0a1 en-US)" "archive_url nightly has one firefox-"
assert_not_contains "$(archive_url esr 140.4.0esr en-US)" "esresr" "esr never doubles"
assert_not_contains "$(archive_url nightly 163.0a1 en-US)" "firefox-firefox" "nightly never doubles"

# ---------------------------------------------------------------- version lists

REL_FIXTURE='{"releases":{
"firefox-161.0":{"version":"161.0","category":"major"},
"firefox-153.8.0esr":{"version":"153.8.0","category":"esr"},
"firefox-162.0b4":{"version":"162.0b4","category":"dev"},
"firefox-4.0rc1":{"version":"4.0rc1","category":"dev"},
"firefox-1.0":{"version":"1.0","category":"major"}}}'
DEV_FIXTURE='{"releases":{
"devedition-162.0b4":{"version":"162.0b4","category":"dev"},
"devedition-100.0b1":{"version":"100.0b1","category":"dev"}}}'

assert_eq "161.0" "$(versions_from_json "$REL_FIXTURE" firefox '^[0-9]+\.[0-9]+(\.[0-9]+)?$' | head -n1)" \
  "versions_from_json release newest"
assert_eq "153.8.0esr" "$(versions_from_json "$REL_FIXTURE" firefox '^[0-9]+\.[0-9]+(\.[0-9]+)?esr$' | head -n1)" \
  "versions_from_json esr keeps suffix"
assert_eq "162.0b4" "$(versions_from_json "$REL_FIXTURE" firefox '^[0-9]+\.[0-9]+b[0-9]+$' | head -n1)" \
  "versions_from_json beta excludes rc"
assert_eq "162.0b4" "$(versions_from_json "$DEV_FIXTURE" devedition '^[0-9]+\.[0-9]+b[0-9]+$' | head -n1)" \
  "versions_from_json devedition prefix"
assert_not_contains "$(versions_from_json "$REL_FIXTURE" firefox '^[0-9]+\.[0-9]+b[0-9]+$')" \
  "4.0rc1" "versions_from_json excludes rc from beta"

# ---------------------------------------------------------------- argument parsing

reset_args() { ACTION='' MODE='' CHANNEL=firefox REQUESTED_VERSION='' CUSTOM='' SYNC_CMD='' DRY_RUN=false; }

reset_args; parse_args -f -m
assert_eq "install" "$ACTION" "parse -f action"
assert_eq "mozilla" "$MODE" "parse -f -m mode"
assert_eq "firefox" "$CHANNEL" "parse -f channel"
assert_eq "" "$REQUESTED_VERSION" "parse -f no version"

reset_args; parse_args -f 128.0 -m
assert_eq "128.0" "$REQUESTED_VERSION" "parse -f <version> captures version"

reset_args; parse_args -rl 140.4.0esr -e -m
assert_eq "140.4.0esr" "$REQUESTED_VERSION" "parse -rl <version> is honoured"
assert_eq "esr" "$CHANNEL" "parse -e after -rl"
assert_eq "1" "$CUSTOM" "parse -rl sets custom"
assert_eq "mozilla" "$MODE" "parse -m after -rl"

reset_args; parse_args -u -a
assert_eq "uninstall" "$ACTION" "parse -u -a action"
assert_eq "apt" "$MODE" "parse -u -a keeps mode"

reset_args; parse_args -a -u
assert_eq "uninstall" "$ACTION" "parse -a -u action"
assert_eq "apt" "$MODE" "parse -a -u keeps mode"

reset_args; parse_args -fs install
assert_eq "sync" "$ACTION" "parse -fs action"
assert_eq "install" "$SYNC_CMD" "parse -fs subcommand"

reset_args; parse_args --dry-run -n
assert_eq "true" "$DRY_RUN" "parse --dry-run"
assert_eq "nightly" "$CHANNEL" "parse -n still nightly"

reset_args; parse_args --version
assert_eq "version" "$ACTION" "parse --version"

reset_args; parse_args -bp
assert_eq "backup" "$ACTION" "parse -bp"

assert_fails "unknown flag rejects" parse_args --nope

reset_args; ACTION=uninstall; MODE=''
assert_fails "uninstall without mode rejects" validate_invocation
reset_args; ACTION=install; MODE=''
assert_fails "install without mode rejects" validate_invocation
reset_args; ACTION=sync; SYNC_CMD=''
assert_fails "sync without subcommand rejects" validate_invocation
reset_args; ACTION=sync; SYNC_CMD='bogus'
assert_fails "sync with bad subcommand rejects" validate_invocation

# ---------------------------------------------------------------- backup name

name=$(backup_name "" "/home/user/.mozilla/firefox/abc.default")
assert_not_contains "${name:0:1}" "-" "backup name does not start with dash"
assert_contains "$name" "abc.default-" "backup name falls back to profile dir"
name=$(backup_name "abc.default" "/x")
assert_contains "$name" "abc.default-" "backup name uses profile id"
assert_not_contains "$name" "/" "backup name has no path separators"

# ---------------------------------------------------------------- dry-run install

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
versions_file=$tmp/versions.json
printf '%s\n' "$FIXTURE_VERSIONS" > "$versions_file"

run_dry() { # channel label is decorative
  shift
  FIREFOX_VERSIONS_FILE=$versions_file \
  FIREFOX_INSTALL_DIR=$tmp/opt \
  BIN_DIR=$tmp/bin \
  APPLICATIONS_DIR=$tmp/apps \
  "$ROOT/firefox_installer.sh" "$@" --dry-run 2>&1
}

out=$(run_dry firefox -f -m)
assert_contains "$out" "firefox-161.0.tar.xz" "dry-run builds release URL"
assert_contains "$out" "$tmp/opt/firefox" "dry-run targets overridden install dir"
assert_contains "$out" "$tmp/bin/firefox" "dry-run links overridden bin dir"
assert_contains "$out" "$tmp/apps/firefox.desktop" "dry-run installs desktop file"
assert_not_contains "$out" "ERROR" "dry-run reports no error"
if [[ ! -e $tmp/opt ]]; then pass "dry-run writes nothing"; else fail "dry-run writes nothing"; fi

out=$(run_dry esr -e 140.4.0esr -m)
assert_contains "$out" "firefox-140.4.0esr.tar.xz" "dry-run esr explicit version"
assert_not_contains "$out" "esresr" "dry-run esr not doubled"

out=$(run_dry nightly -n -m)
assert_contains "$out" "firefox-163.0a1.en-US.linux-x86_64.tar.xz" "dry-run nightly URL"
assert_not_contains "$out" "firefox-firefox" "dry-run nightly not doubled"

out=$(run_dry devedition -d -m)
assert_contains "$out" "/devedition/releases/162.0b4/" "dry-run devedition path"

# Menu output must not pollute the captured version.
releases_file=$tmp/firefox.json
printf '%s\n' "$REL_FIXTURE" > "$releases_file"
menu_cmd() {
  printf '1\n' | FIREFOX_VERSIONS_FILE=$versions_file \
    FIREFOX_RELEASES_JSON_FILE=$releases_file \
    FIREFOX_INSTALL_DIR=$tmp/opt BIN_DIR=$tmp/bin APPLICATIONS_DIR=$tmp/apps \
    "$ROOT/firefox_installer.sh" -e -m -rl --dry-run 2>/dev/null
}
out=$(menu_cmd)
assert_contains "$out" "firefox-153.8.0esr.tar.xz" "menu selection installs chosen esr version"
menu_err=$(printf '1\n' | FIREFOX_VERSIONS_FILE=$versions_file \
  FIREFOX_RELEASES_JSON_FILE=$releases_file \
  FIREFOX_INSTALL_DIR=$tmp/opt BIN_DIR=$tmp/bin APPLICATIONS_DIR=$tmp/apps \
  "$ROOT/firefox_installer.sh" -e -m -rl --dry-run 2>&1 >/dev/null)
assert_contains "$menu_err" "1: 153.8.0esr" "menu list goes to stderr"

# Offline help must render and exit 0 even when version metadata is unavailable.
out=$(FIREFOX_VERSIONS_FILE=/nonexistent "$ROOT/firefox_installer.sh" -h 2>&1)
assert_contains "$out" "Usage:" "offline help still prints usage"
assert_contains "$out" "(unknown)" "offline help marks versions unknown"
FIREFOX_VERSIONS_FILE=/nonexistent "$ROOT/firefox_installer.sh" -h >/dev/null 2>&1
assert_eq "0" "$?" "offline help exits 0"

# ---------------------------------------------------------------- summary

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
