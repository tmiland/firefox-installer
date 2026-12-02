#!/usr/bin/env bash
# shellcheck shell=bash

## Author: Tommy Miland (@tmiland) - Copyright (c) 2026


######################################################################
####                    firefox_installer.sh                      ####
####                     Firefox Installer                        ####
####        Install any version of firefox from Mozilla.org       ####
####                   Maintained by @tmiland                     ####
######################################################################

VERSION='1.1.0'

#------------------------------------------------------------------------------#
#
# MIT License
#
# Copyright (c) 2026 Tommy Miland
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
#
#------------------------------------------------------------------------------#

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)
SCRIPT_FILENAME=$(basename -- "${BASH_SOURCE[0]}")

# Icons used for printing
ERROR='✗'

# Color constants (populated by setup_colors)
RED=''
GREEN=''
YELLOW=''
NORMAL=''

# Upstream endpoints. All version discovery comes from product-details JSON.
MOZ_PRODUCT=${MOZ_PRODUCT:-https://download.mozilla.org}
MOZ_CDN=${MOZ_CDN:-https://download-installer.cdn.mozilla.net/pub}
PRODUCT_DETAILS=${PRODUCT_DETAILS:-https://product-details.mozilla.org/1.0}
MOZ_KEY_URL=${MOZ_KEY_URL:-https://packages.mozilla.org/apt/repo-signing-key.gpg}
MOZ_KEY_FPR=${MOZ_KEY_FPR:-35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3}
MOZ_REPO_URL=${MOZ_REPO_URL:-https://packages.mozilla.org/apt}

# Install locations (overridable for tests)
FIREFOX_INSTALL_DIR=${FIREFOX_INSTALL_DIR:-/opt}
BIN_DIR=${BIN_DIR:-/usr/local/bin}
APPLICATIONS_DIR=${APPLICATIONS_DIR:-/usr/local/share/applications}
KEYRINGS_DIR=${KEYRINGS_DIR:-/etc/apt/keyrings}
APT_SOURCES_DIR=${APT_SOURCES_DIR:-/etc/apt/sources.list.d}
APT_PREFS_DIR=${APT_PREFS_DIR:-/etc/apt/preferences.d}
FIREFOX_SYNC_REPO_DIR=${FIREFOX_SYNC_REPO_DIR:-$HOME/.docker/repos}
BACKUP_DEST=${BACKUP_DEST:-$HOME/.firefox-backup}

# Language for Mozilla tarballs. Set FIREFOX_LANG=ask to get the menu.
FIREFOX_LANG=${FIREFOX_LANG:-en-US}

# Parsed invocation state
ACTION=''
MODE=''
CHANNEL='firefox'
REQUESTED_VERSION=''
CUSTOM=''
SYNC_CMD=''
DRY_RUN=false

# Runtime state
SUDO=()
VERSIONS_JSON=''
ARCH_DIR=''
OS_PARAM=''
CLEANUP_PATHS=()
PROFILE_PATH=''
PROFILE_ID=''

lang_array=(
  "English (US)               lang=en-US"
  "Acholi                     lang=ach"
  "Afrikaans                  lang=af"
  "Albanian                   lang=sq"
  "Arabic                     lang=ar"
  "Aragonese                  lang=an"
  "Armenian                   lang=hy-AM"
  "Assamese                   lang=as"
  "Asturian                   lang=ast"
  "Azerbaijani                lang=az"
  "Basque                     lang=eu"
  "Belarusian                 lang=be"
  "Bengali (Bangladesh)       lang=bn-BD"
  "Bengali (India)            lang=bn-IN"
  "Bosnian                    lang=bs"
  "Breton                     lang=br"
  "Bulgarian                  lang=bg"
  "Catalan                    lang=ca"
  "Chinese (Simplified)       lang=zh-CN"
  "Chinese (Traditional)      lang=zh-TW"
  "Croatian                   lang=hr"
  "Czech                      lang=cs"
  "Danish                     lang=da"
  "Dutch                      lang=nl"
  "English (British)          lang=en-GB"
  "English (South African)    lang=en-ZA"
  "Esperanto                  lang=eo"
  "Estonian                   lang=et"
  "Finnish                    lang=fi"
  "French                     lang=fr"
  "Frisian                    lang=fy-NL"
  "Fulah                      lang=ff"
  "Gaelic (Scotland)          lang=gd"
  "Galician                   lang=gl"
  "German                     lang=de"
  "Greek                      lang=el"
  "Gujarati (India)           lang=gu-IN"
  "Hebrew                     lang=he"
  "Hindi (India)              lang=hi-IN"
  "Hungarian                  lang=hu"
  "Icelandic                  lang=is"
  "Indonesian                 lang=id"
  "Irish                      lang=ga-IE"
  "Italian                    lang=it"
  "Kannada                    lang=kn"
  "Kazakh                     lang=kk"
  "Khmer                      lang=km"
  "Korean                     lang=ko"
  "Latvian                    lang=lv"
  "Ligurian                   lang=lij"
  "Lithuanian                 lang=lt"
  "Lower Sorbian              lang=dsb"
  "Macedonian                 lang=mk"
  "Malay                      lang=ms"
  "Maithili                   lang=mai"
  "Malayalam                  lang=ml"
  "Marathi                    lang=mr"
  "Norwegian (Bokmål)         lang=nb-NO"
  "Norwegian (Nynorsk)        lang=nn-NO"
  "Oriya                      lang=or"
  "Persian                    lang=fa"
  "Polish                     lang=pl"
  "Portuguese (Brazilian)     lang=pt-BR"
  "Portuguese (Portugal)      lang=pt-PT"
  "Punjabi (India)            lang=pa-IN"
  "Romanian                   lang=ro"
  "Romansh                    lang=rm"
  "Russian                    lang=ru"
  "Serbian                    lang=sr"
  "Sinhala                    lang=si"
  "Slovak                     lang=sk"
  "Slovenian                  lang=sl"
  "Songhai                    lang=son"
  "Spanish (Argentina)        lang=es-AR"
  "Spanish (Chile)            lang=es-CL"
  "Spanish (Mexico)           lang=es-MX"
  "Spanish (Spain)            lang=es-ES"
  "Swedish                    lang=sv-SE"
  "Tamil                      lang=ta"
  "Telugu                     lang=te"
  "Thai                       lang=th"
  "Turkish                    lang=tr"
  "Ukrainian                  lang=uk"
  "Upper Sorbian              lang=hsb"
  "Uzbek                      lang=uz"
  "Vietnamese                 lang=vi"
  "Welsh                      lang=cy"
  "Xhosa                      lang=xh"
)

# ---------------------------------------------------------------------------
# Output and process helpers
# ---------------------------------------------------------------------------

setup_colors() {
  command -v tput >/dev/null 2>&1 || return 0
  [[ -t 1 ]] || return 0
  local ncolors
  ncolors=$(tput colors 2>/dev/null || printf '0')
  ((ncolors >= 8)) || return 0
  RED=$(tput setaf 1)
  GREEN=$(tput setaf 2)
  YELLOW=$(tput setaf 3)
  NORMAL=$(tput sgr0)
}

info() { printf '%s%s%s\n' "$GREEN" "$*" "$NORMAL"; }
warn() { printf '%s%s%s\n' "$YELLOW" "$*" "$NORMAL" >&2; }
die() {
  printf '%s%s %s%s\n' "$RED" "$ERROR" "$*" "$NORMAL" >&2
  exit 1
}

run() {
  if $DRY_RUN; then
    printf '  + %s\n' "$*"
    return 0
  fi
  "$@"
}

cleanup() {
  local path
  for path in "${CLEANUP_PATHS[@]}"; do
    if [[ -n $path ]]; then
      rm -rf -- "$path"
    fi
  done
  return 0
}

register_temp() { CLEANUP_PATHS+=("$1"); }

# ---------------------------------------------------------------------------
# Network
# ---------------------------------------------------------------------------

need_curl() { command -v curl >/dev/null 2>&1; }

http_get() {
  curl -fsSL --connect-timeout 10 --max-time 60 --retry 2 "$1"
}

http_head() {
  local code=''
  code=$(curl -sIL --connect-timeout 10 --max-time 20 -o /dev/null -w '%{http_code}' "$1" 2>/dev/null) || true
  printf '%s' "${code:-000}"
}

verify_url() {
  local url=$1 code
  if $DRY_RUN; then
    printf '  + verify %s\n' "$url"
    return 0
  fi
  code=$(http_head "$url")
  if [[ $code != 200 ]]; then
    printf 'HTTP %s for %s\n' "$code" "$url" >&2
    return 1
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Version metadata (product-details.mozilla.org only)
# ---------------------------------------------------------------------------

fetch_versions() {
  if [[ -n ${FIREFOX_VERSIONS_FILE:-} ]]; then
    [[ -r ${FIREFOX_VERSIONS_FILE} ]] || return 1
    VERSIONS_JSON=$(<"${FIREFOX_VERSIONS_FILE}") || return 1
  else
    need_curl || return 1
    VERSIONS_JSON=$(http_get "$PRODUCT_DETAILS/firefox_versions.json") || return 1
  fi
  [[ -n $VERSIONS_JSON ]]
}

json_string() { # key
  local line
  line=$(grep -o "\"$1\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" <<<"$VERSIONS_JSON" | head -n 1) || true
  [[ -n $line ]] || return 0
  printf '%s' "$line" | sed -E 's/^[^:]*:[[:space:]]*"(.*)"$/\1/'
}

channel_version() {
  local value=''
  case $1 in
    firefox) value=$(json_string LATEST_FIREFOX_VERSION) ;;
    esr) value=$(json_string FIREFOX_ESR) ;;
    beta)
      value=$(json_string LATEST_FIREFOX_DEVEL_VERSION)
      if [[ -z $value ]]; then value=$(json_string FIREFOX_DEVEDITION); fi
      ;;
    nightly) value=$(json_string FIREFOX_NIGHTLY) ;;
    devedition) value=$(json_string FIREFOX_DEVEDITION) ;;
    *) return 1 ;;
  esac
  printf '%s' "$value"
}

version_pattern() {
  case $1 in
    firefox) printf '%s' '^[0-9]+\.[0-9]+(\.[0-9]+)?$' ;;
    esr) printf '%s' '^[0-9]+\.[0-9]+(\.[0-9]+)?esr$' ;;
    beta | devedition) printf '%s' '^[0-9]+\.[0-9]+b[0-9]+$' ;;
    nightly) printf '%s' '^[0-9]+\.[0-9]+a1$' ;;
    *) return 1 ;;
  esac
}

valid_version() { # channel version
  local regex
  regex=$(version_pattern "$1") || return 1
  [[ $2 =~ $regex ]]
}

releases_json() { # channel
  local channel=$1 file='' url='' json
  case $channel in
    devedition)
      file=${FIREFOX_DEVEDITION_JSON_FILE:-}
      url="$PRODUCT_DETAILS/devedition.json"
      ;;
    firefox | esr | beta)
      file=${FIREFOX_RELEASES_JSON_FILE:-}
      url="$PRODUCT_DETAILS/firefox.json"
      ;;
    *) return 1 ;;
  esac
  if [[ -n $file ]]; then
    [[ -r $file ]] || return 1
    json=$(<"$file") || return 1
  else
    need_curl || return 1
    json=$(http_get "$url") || return 1
  fi
  [[ -n $json ]] || return 1
  printf '%s' "$json"
}

versions_from_json() { # json prefix regex
  local json=$1 prefix=$2 regex=$3
  local -a versions=()
  mapfile -t versions < <(
    grep -o "\"$prefix-[^\"]*\"" <<<"$json" |
      sed -e "s|^\"$prefix-||" -e 's|"$||' |
      grep -E "$regex" |
      sort -Vru
  )
  ((${#versions[@]})) || return 0
  printf '%s\n' "${versions[@]}"
}

list_versions() { # channel
  local channel=$1 json prefix regex
  case $channel in
    firefox | esr | beta) prefix=firefox ;;
    devedition) prefix=devedition ;;
    nightly)
      channel_version nightly
      return 0
      ;;
    *) return 1 ;;
  esac
  regex=$(version_pattern "$channel") || return 1
  json=$(releases_json "$channel") || return 1
  versions_from_json "$json" "$prefix" "$regex"
}

choose_version() { # channel
  local channel=$1
  local -a versions=()
  mapfile -t versions < <(list_versions "$channel")
  if ((${#versions[@]} == 0)); then
    die "no versions available for $channel"
  fi
  local total=${#versions[@]}
  local shown=$total
  if ((shown > 50)); then shown=50; fi
  if ((total > shown)); then
    printf 'Showing the %d newest of %d %s versions; pass -rl <version> for an older one.\n' "$shown" "$total" "$channel" >&2
  fi
  local i=1
  while ((i <= shown)); do
    printf '%3d: %s\n' "$i" "${versions[$((i - 1))]}" >&2
    i=$((i + 1))
  done
  local selection
  read -rp "Select a version (1-${shown}): " selection || die "no version selected"
  [[ $selection =~ ^[0-9]+$ ]] || die "invalid selection: $selection"
  if ((selection < 1 || selection > shown)); then
    die "selection out of range: $selection"
  fi
  printf '%s' "${versions[$((selection - 1))]}"
}

choose_language() {
  local i=1 entry selection
  for entry in "${lang_array[@]}"; do
    printf '%3d: %s\n' "$i" "$entry" >&2
    i=$((i + 1))
  done
  read -rp "Select a language: " selection || die "no language selected"
  [[ $selection =~ ^[0-9]+$ ]] || die "invalid selection: $selection"
  if ((selection < 1 || selection > ${#lang_array[@]})); then
    die "selection out of range: $selection"
  fi
  entry=${lang_array[$((selection - 1))]}
  printf '%s' "${entry##*lang=}"
}

# ---------------------------------------------------------------------------
# Platform
# ---------------------------------------------------------------------------

arch_detect() {
  local arch
  arch=$(uname -m)
  case $arch in
    x86_64 | amd64)
      ARCH_DIR=x86_64
      OS_PARAM=linux64
      ;;
    aarch64 | arm64)
      ARCH_DIR=aarch64
      OS_PARAM=linux64-aarch64
      ;;
    i686 | i386)
      ARCH_DIR=i686
      OS_PARAM=linux
      ;;
    *) die "unsupported architecture: $arch" ;;
  esac
}

detect_distro() {
  local distro=''
  if [[ -r /etc/os-release ]]; then
    distro=$(
      # shellcheck disable=SC1091
      . /etc/os-release
      printf '%s' "${ID:-}"
    )
  fi
  if [[ -z $distro ]] && command -v lsb_release >/dev/null 2>&1; then
    distro=$(lsb_release -si)
  fi
  case ${distro,,} in
    debian | ubuntu | linuxmint | pop | devuan | pureos) ;;
    *) die "unsupported OS: ${distro:-unknown}" ;;
  esac
}

apt_package() {
  case $1 in
    firefox) printf '%s' firefox ;;
    esr) printf '%s' firefox-esr ;;
    beta) printf '%s' firefox-beta ;;
    nightly) printf '%s' firefox-nightly ;;
    devedition) printf '%s' firefox-devedition ;;
    *) return 1 ;;
  esac
}

channel_product() {
  case $1 in
    firefox) printf '%s' firefox ;;
    esr | beta | nightly | devedition) printf 'firefox-%s' "$1" ;;
    *) return 1 ;;
  esac
}

apt_install() {
  export DEBIAN_FRONTEND=noninteractive
  run "${SUDO[@]}" apt-get -o Dpkg::Progress-Fancy=1 install -qq -- "$@"
}

apt_update() {
  export DEBIAN_FRONTEND=noninteractive
  run "${SUDO[@]}" apt-get -o Dpkg::Progress-Fancy=1 update -qq
}

apt_remove() {
  export DEBIAN_FRONTEND=noninteractive
  run "${SUDO[@]}" apt-get -o Dpkg::Progress-Fancy=1 remove -qq -- "$@"
}

ensure_curl() {
  if need_curl; then return 0; fi
  warn "curl is not installed, installing it"
  apt_install curl || die "could not install curl"
}

# ---------------------------------------------------------------------------
# URLs
# ---------------------------------------------------------------------------

latest_url() { # channel language
  local product
  product=$(channel_product "$1") || return 1
  printf '%s/?product=%s-latest-ssl&os=%s&lang=%s' "$MOZ_PRODUCT" "$product" "$OS_PARAM" "$2"
}

archive_url() { # channel version language
  local channel=$1 version=$2 lang=$3
  case $channel in
    firefox | esr | beta)
      printf '%s/firefox/releases/%s/linux-%s/%s/firefox-%s.tar.xz' \
        "$MOZ_CDN" "$version" "$ARCH_DIR" "$lang" "$version"
      ;;
    devedition)
      printf '%s/devedition/releases/%s/linux-%s/%s/firefox-%s.tar.xz' \
        "$MOZ_CDN" "$version" "$ARCH_DIR" "$lang" "$version"
      ;;
    nightly)
      printf '%s/firefox/nightly/latest-mozilla-central/firefox-%s.%s.linux-%s.tar.xz' \
        "$MOZ_CDN" "$version" "$lang" "$ARCH_DIR"
      ;;
    *) return 1 ;;
  esac
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------

parse_args() {
  ACTION=''
  MODE=''
  CHANNEL='firefox'
  REQUESTED_VERSION=''
  CUSTOM=''
  SYNC_CMD=''
  DRY_RUN=false

  while (($#)); do
    case $1 in
      -h | --help)
        ACTION=help
        shift
        ;;
      -f | --firefox | -e | --esr | -b | --beta | -n | --nightly | -d | --devedition)
        ACTION=install
        case $1 in
          -f | --firefox) CHANNEL=firefox ;;
          -e | --esr) CHANNEL=esr ;;
          -b | --beta) CHANNEL=beta ;;
          -n | --nightly) CHANNEL=nightly ;;
          -d | --devedition) CHANNEL=devedition ;;
        esac
        if (($# > 1)) && [[ $2 != -* ]]; then
          REQUESTED_VERSION=$2
          shift
        fi
        shift
        ;;
      -rl | --release)
        ACTION=install
        CUSTOM=1
        if (($# > 1)) && [[ $2 != -* ]]; then
          REQUESTED_VERSION=$2
          shift
        fi
        shift
        ;;
      -a | --apt)
        MODE=apt
        shift
        ;;
      -m | --mozilla-builds)
        MODE=mozilla
        shift
        ;;
      -r | --repo)
        ACTION=repo
        shift
        ;;
      -l | --language)
        ACTION=language
        if [[ -z $MODE ]]; then MODE=apt; fi
        shift
        ;;
      -bp | --backup-profile)
        ACTION=backup
        shift
        ;;
      -fs | --firefox-sync)
        ACTION=sync
        if (($# > 1)) && [[ $2 != -* ]]; then
          SYNC_CMD=$2
          shift
        fi
        shift
        ;;
      -u | --uninstall)
        ACTION=uninstall
        shift
        ;;
      --dry-run)
        DRY_RUN=true
        shift
        ;;
      --check)
        ACTION=check
        shift
        ;;
      --version)
        ACTION=version
        shift
        ;;
      --)
        shift
        break
        ;;
      --* | -*)
        die "unrecognized option: $1"
        ;;
      *)
        die "unexpected argument: $1"
        ;;
    esac
  done
  return 0
}

validate_invocation() {
  case $ACTION in
    install | uninstall)
      if [[ -z $MODE ]]; then
        die "choose an install mode: -a (apt) or -m (mozilla builds)"
      fi
      if [[ $MODE == apt && -n $REQUESTED_VERSION ]]; then
        die "apt mode installs the repository version; use -m for a specific version"
      fi
      ;;
    sync)
      case ${SYNC_CMD:-} in
        install | update | logs | start | stop | uninstall) ;;
        '') die "sync requires a command: install, update, logs, start, stop, uninstall" ;;
        *) die "unknown sync command: $SYNC_CMD" ;;
      esac
      ;;
  esac
  return 0
}

# ---------------------------------------------------------------------------
# APT repository
# ---------------------------------------------------------------------------

do_repo() {
  detect_distro
  ensure_curl
  command -v gpg >/dev/null 2>&1 || die "gpg is required to verify Mozilla's signing key"

  local work keyfile line source_file
  work=$(mktemp -d "${TMPDIR:-/tmp}/firefox-installer-repo.XXXXXX") || die "could not create temp directory"
  register_temp "$work"
  keyfile="$KEYRINGS_DIR/packages.mozilla.org.asc"
  source_file="$APT_SOURCES_DIR/mozilla.list"

  if ! run curl -fsSL --retry 2 -o "$work/key.asc" "$MOZ_KEY_URL"; then
    die "could not download Mozilla's signing key"
  fi
  if ! $DRY_RUN; then
    if ! gpg --show-keys --with-colons "$work/key.asc" 2>/dev/null | grep -q "$MOZ_KEY_FPR"; then
      die "Mozilla signing key fingerprint mismatch (expected $MOZ_KEY_FPR)"
    fi
  fi

  run "${SUDO[@]}" install -d -m 0755 -- "$KEYRINGS_DIR" "$APT_SOURCES_DIR" "$APT_PREFS_DIR"
  run "${SUDO[@]}" install -m 0644 -- "$work/key.asc" "$keyfile"

  line="deb [signed-by=$keyfile] $MOZ_REPO_URL mozilla main"
  if [[ -f $source_file ]] && grep -qxF -- "$line" "$source_file"; then
    info "Mozilla APT source already configured"
  else
    {
      if [[ -f $source_file ]]; then cat -- "$source_file"; fi
      printf '%s\n' "$line"
    } > "$work/mozilla.list"
    run "${SUDO[@]}" install -m 0644 -- "$work/mozilla.list" "$source_file"
  fi

  printf '%s\n' 'Package: *' 'Pin: origin packages.mozilla.org' 'Pin-Priority: 1000' > "$work/preferences"
  run "${SUDO[@]}" install -m 0644 -- "$work/preferences" "$APT_PREFS_DIR/mozilla"
  info "Mozilla APT repository configured"
}

# ---------------------------------------------------------------------------
# Install
# ---------------------------------------------------------------------------

resolve_language() {
  if [[ ${FIREFOX_LANG:-} == ask ]]; then
    FIREFOX_LANG=$(choose_language)
  fi
  if [[ ! ${FIREFOX_LANG:-} =~ ^[A-Za-z]{2,3}(-[A-Za-z0-9]+)*$ ]]; then
    die "invalid language code: ${FIREFOX_LANG:-<empty>}"
  fi
  return 0
}

desktop_file() { # channel workdir
  local channel=$1 work=$2 path
  path="$SCRIPT_DIR/res/$channel.desktop"
  if [[ -f $path ]]; then
    printf '%s' "$path"
    return 0
  fi
  path="$work/$channel.desktop"
  if $DRY_RUN; then
    printf '%s' "$path"
    return 0
  fi
  need_curl || return 1
  curl -fsSL --retry 2 -o "$path" \
    "https://raw.githubusercontent.com/tmiland/firefox-installer/main/res/$channel.desktop" || return 1
  grep -q '^\[Desktop Entry\]' "$path" || return 1
  printf '%s' "$path"
}

do_install_mozilla() {
  local version url target backup work desktop icon icon_path latest

  if [[ -z $FIREFOX_INSTALL_DIR || $FIREFOX_INSTALL_DIR != /* ]]; then
    die "FIREFOX_INSTALL_DIR must be an absolute path"
  fi
  arch_detect
  ensure_curl

  if [[ -n $REQUESTED_VERSION ]]; then
    version=$REQUESTED_VERSION
  else
    fetch_versions || die "could not fetch Firefox version metadata"
    version=$(channel_version "$CHANNEL")
    if [[ -z $version ]] || ! valid_version "$CHANNEL" "$version"; then
      die "upstream returned an invalid $CHANNEL version: '${version}'"
    fi
    if [[ -n $CUSTOM ]]; then
      version=$(choose_version "$CHANNEL")
    fi
  fi
  if ! valid_version "$CHANNEL" "$version"; then
    die "invalid $CHANNEL version: $version"
  fi

  if [[ $CHANNEL == nightly ]]; then
    fetch_versions || die "could not fetch Firefox version metadata"
    latest=$(channel_version nightly)
    if [[ $version != "$latest" ]]; then
      die "nightly only supports the current build ($latest)"
    fi
  fi

  resolve_language
  url=$(archive_url "$CHANNEL" "$version" "$FIREFOX_LANG") || die "cannot build download URL"
  verify_url "$url" || die "download is not available (upstream layout changed?): $url"

  target="$FIREFOX_INSTALL_DIR/$CHANNEL"
  backup="$target.previous"

  if $DRY_RUN; then
    work="$FIREFOX_INSTALL_DIR/.firefox-installer-staging"
  else
    work=$(mktemp -d "${TMPDIR:-/tmp}/firefox-installer.XXXXXX") || die "could not create staging directory"
    register_temp "$work"
  fi

  info "Installing $CHANNEL $version to $target"
  if ! run curl -fsSL --retry 2 -o "$work/firefox.tar.xz" "$url"; then
    die "download failed: $url"
  fi

  if ! $DRY_RUN; then
    tar -xf "$work/firefox.tar.xz" -C "$work" || die "could not extract the Firefox archive"
    [[ -x "$work/firefox/firefox" ]] || die "the archive did not contain firefox/firefox"
  fi

  if [[ -d $target ]]; then
    run "${SUDO[@]}" rm -rf -- "$backup"
    run "${SUDO[@]}" mv -- "$target" "$backup"
  fi
  if ! run "${SUDO[@]}" mv -- "$work/firefox" "$target"; then
    if [[ -d $backup ]]; then
      run "${SUDO[@]}" mv -- "$backup" "$target"
    fi
    die "could not move Firefox into $target"
  fi
  run "${SUDO[@]}" ln -sfn -- "$target/firefox" "$BIN_DIR/$CHANNEL"

  desktop=$(desktop_file "$CHANNEL" "$work") || die "could not obtain $CHANNEL.desktop"
  icon="$target/browser/chrome/icons/default/default128.png"
  if [[ -f $icon ]]; then
    icon_path=$icon
  else
    icon_path=$CHANNEL
  fi
  run "${SUDO[@]}" install -d -m 0755 -- "$APPLICATIONS_DIR"
  run "${SUDO[@]}" install -m 0644 -- "$desktop" "$APPLICATIONS_DIR/$CHANNEL.desktop"
  run "${SUDO[@]}" sed -i "s|^Icon=.*|Icon=$icon_path|" "$APPLICATIONS_DIR/$CHANNEL.desktop"
  if command -v update-menus >/dev/null 2>&1; then
    run "${SUDO[@]}" update-menus
  fi

  if ! $DRY_RUN; then
    [[ -x "$BIN_DIR/$CHANNEL" ]] || die "launcher $BIN_DIR/$CHANNEL is missing after install"
    run "${SUDO[@]}" rm -rf -- "$backup"
  fi
  info "Firefox $CHANNEL $version installed"
}

do_install_apt() {
  local pkg
  pkg=$(apt_package "$CHANNEL") || die "unknown channel: $CHANNEL"
  arch_detect
  ensure_curl
  if [[ ! -f "$APT_SOURCES_DIR/mozilla.list" ]]; then
    do_repo
  fi
  apt_update || die "apt update failed"
  apt_install "$pkg" || die "apt install $pkg failed"
  info "Firefox $CHANNEL installed from apt"
}

do_install() {
  detect_distro
  if [[ $MODE == apt ]]; then
    do_install_apt
  else
    do_install_mozilla
  fi
}

# ---------------------------------------------------------------------------
# Uninstall
# ---------------------------------------------------------------------------

do_uninstall() {
  detect_distro
  local pkg target
  if [[ $MODE == apt ]]; then
    pkg=$(apt_package "$CHANNEL") || die "unknown channel: $CHANNEL"
    apt_remove "$pkg" || warn "apt remove failed for $pkg"
    run "${SUDO[@]}" rm -f -- \
      "$APT_SOURCES_DIR/mozilla.list" \
      "$KEYRINGS_DIR/packages.mozilla.org.asc" \
      "$APT_PREFS_DIR/mozilla"
    apt_update || warn "apt update failed after removing the Mozilla repository"
  else
    if [[ -z $FIREFOX_INSTALL_DIR || $FIREFOX_INSTALL_DIR != /* ]]; then
      die "FIREFOX_INSTALL_DIR must be an absolute path"
    fi
    target="$FIREFOX_INSTALL_DIR/$CHANNEL"
    case $target in
      "$FIREFOX_INSTALL_DIR"/*) ;;
      *) die "refusing to remove unexpected path: $target" ;;
    esac
    run "${SUDO[@]}" rm -f -- "$APPLICATIONS_DIR/$CHANNEL.desktop" "$BIN_DIR/$CHANNEL"
    run "${SUDO[@]}" rm -rf -- "$target" "$target.previous"
  fi
  info "Firefox $CHANNEL uninstalled"
}

# ---------------------------------------------------------------------------
# Language packs
# ---------------------------------------------------------------------------

do_language() {
  detect_distro
  local -a packages=()
  mapfile -t packages < <(
    apt-cache search --names-only '^firefox-l10n-' |
      awk '{print $1}' |
      grep -v '^firefox-l10n-all$' |
      sort
  )
  if ((${#packages[@]} == 0)); then
    die "no firefox-l10n packages found; try -r to configure the Mozilla repository"
  fi
  local i=1 package selection
  for package in "${packages[@]}"; do
    printf '%3d: %s\n' "$i" "$package"
    i=$((i + 1))
  done
  read -rp "Select a language pack: " selection || die "no language pack selected"
  [[ $selection =~ ^[0-9]+$ ]] || die "invalid selection: $selection"
  if ((selection < 1 || selection > ${#packages[@]})); then
    die "selection out of range: $selection"
  fi
  package=${packages[$((selection - 1))]}
  apt_install "$package" || die "could not install $package"
  info "Installed $package"
}

# ---------------------------------------------------------------------------
# Profile backup
# ---------------------------------------------------------------------------

backup_name() { # profile-id profile-path
  local id=${1:-} path=${2:-} base
  if [[ -z $id ]]; then
    base=$(basename -- "$path")
    id=$base
  fi
  id=${id//\//_}
  printf '%s-%s.tar.gz' "$id" "$(date +%Y-%m-%d_%H%M)"
}

read_ini_file() { # absolute path to profiles.ini
  local inifile=$1 tfile count profpath pathisrel reply
  tfile=$(mktemp) || return 1

  count=$(grep -c '^\[Profile' "$inifile" || true)
  if [[ $count == 1 ]]; then
    grep '^\[Profile' -A 4 "$inifile" | grep -v '^\[Profile' > "$tfile" || true
  else
    grep -Ev '^\[General\]|^StartWithLastProfile=|^IsRelative=' "$inifile" || true
    printf '\n'
    read -rp 'Select the profile number (0 for Profile0, 1 for Profile1, etc): ' reply || {
      rm -f -- "$tfile"
      return 1
    }
    if [[ $reply =~ ^(0|[1-9][0-9]*)$ ]]; then
      grep "^\[Profile${reply}" -A 4 "$inifile" | grep -v "^\[Profile${reply}" > "$tfile" || true
    else
      rm -f -- "$tfile"
      return 1
    fi
  fi

  if [[ ! -s $tfile ]]; then
    rm -f -- "$tfile"
    return 1
  fi
  profpath=$(grep '^Path=' "$tfile" || true)
  pathisrel=$(grep '^IsRelative=' "$tfile" || true)
  rm -f -- "$tfile"

  if [[ ${pathisrel#*=} == 1 ]]; then
    PROFILE_PATH="$(dirname -- "$inifile")/${profpath#*=}"
    PROFILE_ID="${profpath#*=}"
  else
    PROFILE_PATH="${profpath#*=}"
    PROFILE_ID=''
  fi
  [[ -n $PROFILE_PATH ]]
}

do_backup() {
  local ini='' f1 f2 name
  if $DRY_RUN; then
    printf '  + back up the Firefox profile to %s\n' "$BACKUP_DEST"
    return 0
  fi
  mkdir -p -- "$BACKUP_DEST" || die "could not create $BACKUP_DEST"
  f1="$HOME/Library/Application Support/Firefox/profiles.ini"
  f2="$HOME/.mozilla/firefox/profiles.ini"
  if [[ -f $f1 ]]; then
    ini=$f1
  elif [[ -f $f2 ]]; then
    ini=$f2
  else
    die "no Firefox profiles.ini found; is Firefox installed?"
  fi

  read_ini_file "$ini" || die "could not read a profile from $ini"
  info "Backing up Firefox profile $PROFILE_PATH"
  if [[ -f "$HOME/.mozilla/firefox/installs.ini" ]]; then
    cp -a -- "$HOME/.mozilla/firefox/installs.ini" "$PROFILE_PATH/installs.ini.bak" ||
      warn "could not copy installs.ini"
  fi
  cp -a -- "$ini" "$PROFILE_PATH/profiles.ini.bak" || die "could not copy profiles.ini"

  name=$(backup_name "${PROFILE_ID:-}" "$PROFILE_PATH")
  tar -zcf "$BACKUP_DEST/$name" -C "$(dirname -- "$PROFILE_PATH")" "$(basename -- "$PROFILE_PATH")" ||
    die "could not create $BACKUP_DEST/$name"
  info "Profile backed up to $BACKUP_DEST/$name"
}

# ---------------------------------------------------------------------------
# Firefox Sync (docker)
# ---------------------------------------------------------------------------

do_sync() {
  local cmd=$1 repo="$FIREFOX_SYNC_REPO_DIR/firefox-sync" port heartbeat i
  if $DRY_RUN; then
    case $cmd in
      install) printf '  + git clone --branch dev https://github.com/tmiland/firefox-sync.git %s\n  + %s/prepare_environment.sh\n  + docker compose up -d\n' "$repo" "$repo" ;;
      update) printf '  + docker compose pull && docker compose up -d && docker image prune\n' ;;
      logs) printf '  + docker compose logs -f\n' ;;
      start | stop) printf '  + docker compose %s\n' "$([ "$cmd" = start ] && printf up || printf down)" ;;
      uninstall) printf '  + docker compose down -v && rm -rf -- %s\n' "$repo" ;;
    esac
    return 0
  fi
  case $cmd in
    install)
      command -v git >/dev/null 2>&1 || die "git is required (apt install git)"
      command -v docker >/dev/null 2>&1 || die "docker is required"
      need_curl || die "curl is required"
      mkdir -p -- "$FIREFOX_SYNC_REPO_DIR"
      rm -rf -- "$repo"
      info "Cloning firefox-sync (dev branch)"
      git clone --branch dev https://github.com/tmiland/firefox-sync.git "$repo" ||
        die "could not clone firefox-sync"
      [[ -x "$repo/prepare_environment.sh" ]] || die "prepare_environment.sh is missing"
      (cd -- "$repo" && ./prepare_environment.sh) || die "environment setup failed"
      (cd -- "$repo" && docker compose up -d) || die "docker compose failed"

      port=$(sed -n 's/^CONTAINER_EXPORT_PORT=//p' "$repo/.env" | head -n 1)
      [[ $port =~ ^[0-9]+$ ]] || die "CONTAINER_EXPORT_PORT is missing from $repo/.env"
      heartbeat=''
      for ((i = 0; i < 15; i++)); do
        heartbeat=$(curl -fsS "http://localhost:$port/__heartbeat__" 2>/dev/null || true)
        if [[ $heartbeat == *Ok* ]]; then break; fi
        sleep 2
      done
      if [[ $heartbeat != *Ok* ]]; then
        die "firefox-sync did not become healthy on port $port; check: $SCRIPT_FILENAME -fs logs"
      fi
      info "Firefox Sync installed on port $port"
      printf 'Set up your browser: https://github.com/porelli/firefox-sync#firefox-setup\n'
      ;;
    update)
      (cd -- "$repo" && docker compose pull && docker compose up -d && docker image prune) ||
        die "update failed"
      ;;
    logs)
      (cd -- "$repo" && docker compose logs -f) || die "could not read logs"
      ;;
    start)
      (cd -- "$repo" && docker compose up -d) || die "could not start firefox-sync"
      ;;
    stop)
      (cd -- "$repo" && docker compose down) || die "could not stop firefox-sync"
      ;;
    uninstall)
      if [[ -d $repo ]]; then
        (cd -- "$repo" && docker compose down -v) ||
          warn "docker compose down failed; removing the clone anyway"
        rm -rf -- "$repo"
      fi
      info "Firefox Sync removed (including its database volume)"
      ;;
  esac
}

# ---------------------------------------------------------------------------
# Upstream canary
# ---------------------------------------------------------------------------

do_check() {
  local fail=0 channel version url code firefox_json devedition_json
  local -a versions=()
  arch_detect
  need_curl || die "curl is required for --check"

  if ! fetch_versions; then
    printf 'FAIL metadata      firefox_versions.json unavailable\n'
    return 1
  fi

  for channel in firefox esr beta nightly devedition; do
    version=$(channel_version "$channel")
    if [[ -z $version ]] || ! valid_version "$channel" "$version"; then
      printf 'FAIL %-13s version: %s\n' "$channel" "${version:-<empty>}"
      fail=1
      continue
    fi
    url=$(latest_url "$channel" "$FIREFOX_LANG")
    code=$(http_head "$url")
    if [[ $code == 200 ]]; then
      printf 'ok   %-13s %-12s latest\n' "$channel" "$version"
    else
      printf 'FAIL %-13s %-12s latest HTTP %s\n  %s\n' "$channel" "$version" "$code" "$url"
      fail=1
    fi
  done

  for channel in firefox esr beta devedition nightly; do
    version=$(channel_version "$channel")
    url=$(archive_url "$channel" "$version" "$FIREFOX_LANG")
    code=$(http_head "$url")
    if [[ $code == 200 ]]; then
      printf 'ok   %-13s %-12s archive\n' "$channel" "$version"
    else
      printf 'FAIL %-13s %-12s archive HTTP %s\n  %s\n' "$channel" "$version" "$code" "$url"
      fail=1
    fi
  done

  if ! firefox_json=$(releases_json firefox); then
    printf 'FAIL metadata      firefox.json unavailable\n'
    fail=1
  else
    for channel in firefox esr beta; do
      mapfile -t versions < <(versions_from_json "$firefox_json" firefox "$(version_pattern "$channel")")
      if ((${#versions[@]})); then
        printf 'ok   %-13s %d versions in firefox.json\n' "$channel" "${#versions[@]}"
      else
        printf 'FAIL %-13s no %s versions in firefox.json\n' "$channel" "$channel"
        fail=1
      fi
    done
  fi

  if ! devedition_json=$(releases_json devedition); then
    printf 'FAIL metadata      devedition.json unavailable\n'
    fail=1
  else
    mapfile -t versions < <(versions_from_json "$devedition_json" devedition "$(version_pattern devedition)")
    if ((${#versions[@]})); then
      printf 'ok   %-13s %d versions in devedition.json\n' devedition "${#versions[@]}"
    else
      printf 'FAIL %-13s no versions in devedition.json\n' devedition
      fail=1
    fi
  fi

  return "$fail"
}

# ---------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------

usage() {
  local ff='unknown' esr='unknown' beta='unknown' nightly='unknown' devedition='unknown'
  if fetch_versions 2>/dev/null; then
    ff=$(channel_version firefox)
    esr=$(channel_version esr)
    beta=$(channel_version beta)
    nightly=$(channel_version nightly)
    devedition=$(channel_version devedition)
  fi

  printf 'Usage: %s [options]\n\n' "$SCRIPT_FILENAME"
  cat <<EOF
  --help                 |-h   display this help and exit
  --firefox              |-f   latest (${ff}) [version]
  --esr                  |-e   esr (${esr}) [version]
  --beta                 |-b   beta (${beta}) [version]
  --nightly              |-n   nightly (${nightly}) [version]
  --devedition           |-d   devedition (${devedition}) [version]
  --release              |-rl  select a release to install (mozilla builds)*
  --repo                 |-r   install Mozilla APT repo (apt)
  --firefox-sync         |-fs  firefox-sync: install|update|logs|start|stop|uninstall
  --language             |-l   install language pack (apt)
  --apt                  |-a   select apt install mode
  --mozilla-builds       |-m   select mozilla builds install mode
  --backup-profile       |-bp  backup firefox profile
  --uninstall            |-u   uninstall firefox
  --check                      verify Mozilla metadata and download URLs
  --dry-run                    print actions without changing the system
  --version                    print script version and exit

  install from apt:            [-f|-e|-b|-n|-d] -a
  install from mozilla builds: [-f|-e|-b|-n|-d] -m
  uninstall:                   [-f|-e|-b|-n|-d], [-a|-m] -u
  * custom release for mozilla builds only: -rl [version]
  * FIREFOX_LANG=ask prompts for a language; default is en-US
EOF
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
  set -euo pipefail
  setup_colors
  if ((EUID == 0)); then SUDO=(); else SUDO=(sudo); fi
  trap cleanup EXIT

  parse_args "$@"
  validate_invocation

  case $ACTION in
    help) usage ;;
    version) printf '%s %s\n' "$SCRIPT_FILENAME" "$VERSION" ;;
    check) do_check ;;
    install) do_install ;;
    uninstall) do_uninstall ;;
    repo) do_repo ;;
    language) do_language ;;
    backup) do_backup ;;
    sync) do_sync "$SYNC_CMD" ;;
    '')
      usage >&2
      exit 1
      ;;
    *) die "unknown action: $ACTION" ;;
  esac
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  main "$@"
fi
