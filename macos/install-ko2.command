#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="$HOME/Applications/TailRemote-KO2.app"
zip=TailRemote-v2.4.0-ko.2-arm64.zip
support="$HOME/Library/Application Support"
[[ "$(uname -m)" == arm64 ]] || { echo "Apple Silicon 전용입니다."; exit 1; }
if [[ ! -e "$app" ]]; then
    echo "ARCHIVE_SHA256  $zip" | shasum -a 256 -c -
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    ditto -x -k "$zip" "$tmp"
    src="$tmp/TailRemote-KO2.app"
    codesign --verify --deep --strict "$src"
    [[ "$(plutil -extract CFBundleIdentifier raw "$src/Contents/Info.plist")" == com.segunlee.tailremote.ko ]]
    mkdir -p "$HOME/Applications"
    ditto "$src" "$app"
fi
codesign --verify --deep --strict -R='identifier "com.segunlee.tailremote.ko"' "$app"
if pgrep -x -u "$(id -u)" TailRemote >/dev/null; then
    echo "다른 원격 프로그램으로 연결한 상태에서 기존 TailRemote를 메뉴 막대에서 종료하세요."
    read -r -p "종료한 뒤 Enter를 누르세요. " _
    if pgrep -x -u "$(id -u)" TailRemote >/dev/null; then
        echo "기존 앱이 실행 중입니다. 종료 후 다시 실행하세요."
        exit 1
    fi
fi
if [[ -d "$support/TailRemote" && ! -e "$support/TailRemote-KO2" ]]; then
    ditto "$support/TailRemote" "$support/TailRemote-KO2"
fi
open "$app"
echo "TailRemote-KO2에 화면 기록 및 손쉬운 사용 권한을 허용하고 앱을 다시 실행하세요."
