# TailRemote Fix (v2.4.0)

공식 앱과 분리된 번들 ID `com.segunlee.tailremote.ko`를 사용합니다. 배포 시 macos/install-fix.command의 ARCHIVE_SHA256을 ZIP의 SHA-256으로 치환하고 ZIP과 같은 폴더에서 bash로 실행합니다. 최초 설치 시 기존 설정과 키를 이 Mac의 별도 TailRemote-KO2 폴더로 복사합니다. 권한은 새로 허용합니다.

공식 v2.4.0에서 분기한 개인용 macOS 빌드입니다. 자동화 검사는 입력 처리 일부를 다룹니다. 실제 키보드와 두 Mac 사이의 동작은 아래 절차로 별도 확인해야 합니다.

## 빌드와 검사

Apple Silicon, Xcode와 CMake, Node.js, esbuild가 있는 환경에서 저장소 루트에서 실행합니다.

```sh
bash tailrtc/scripts/build_mbedtls_min.sh
node --test tests/*.test.mjs
cd macos
swift test --filter 'KoreanSwitchTests|BinaryInputTests|PlatformTextInputTests'
SIGN_IDENTITY=- bash build.sh
codesign --verify --deep --strict .build/TailRemote-Fix.app
```

결과는 macos/.build/TailRemote-Fix.app입니다. 빌드 시 SwiftPM이 Package.resolved를 바꿀 수 있으므로 의존성 변경은 커밋 전에 검토합니다. 위 명령은 로컬 임시 서명을 사용하며 Apple 공증을 받지 않습니다. 신뢰할 수 있는 소스에서 직접 빌드하거나 전달받은 파일의 SHA-256을 확인합니다.

## 설치 및 복구

- 두 Mac에서 터미널의 `uname -m`이 arm64인지 확인합니다. Intel Mac에는 위 arm64 파일을 설치하지 않습니다.
- 공식 앱을 그대로 두고 각 Mac에서 아래와 같이 설정을 백업합니다. 백업에는 개인 키가 있어 외부에 공유하지 않습니다.

```sh
backup=$(mktemp -d "$HOME/TailRemote-backup.XXXXXX")
echo "$backup"
ditto /Applications/TailRemote.app "$backup/TailRemote.app"
ditto "$HOME/Library/Application Support/TailRemote" "$backup/settings"
defaults export com.reddawn.tailremote "$backup/defaults.plist"
```

- 집 Mac에서는 현장 접근 또는 별도로 검증된 원격 접속 수단을 확보한 뒤 전환합니다. TailRemote를 종료하면 현재 연결이 끊깁니다.
- 양쪽에서 새 앱을 ~/Applications/TailRemote-Fix.app으로 복사합니다. 네트워크 포트 충돌을 피하도록 공식 앱을 종료하고 새 앱을 경로로 직접 실행합니다. 로그인 항목과 공식 업데이트로 실행 버전이 바뀔 수 있습니다.
- 시스템 설정 → 개인정보 보호 및 보안에서 집 Mac은 화면 및 시스템 오디오 녹음과 손쉬운 사용, 현재 Mac은 손쉬운 사용을 허용합니다. 필요하면 기존 항목을 제거하고 새 앱을 다시 등록한 뒤 재시작합니다. 집 Mac의 키보드 입력 소스에 ABC와 두벌식을 모두 등록합니다.
- 현재 Mac의 메뉴 막대에서 ‘원격 단축키 및 한영 전환’을 체크한 뒤 기존 뷰어를 닫고 앱에서 집 Mac을 새로 엽니다. Chromium 앱 모드가 필요합니다. 현재 Mac의 입력 소스는 우선 ABC로 둡니다.
- 복구할 때는 커스텀 앱을 종료하고 /Applications/TailRemote.app을 다시 엽니다. 설정 복원이 필요하면 두 앱 모두 종료하고 현재 설정 폴더를 별도 보관한 뒤 백업의 settings를 원래 위치로 복사하고 `defaults import com.reddawn.tailremote "$backup/defaults.plist"`를 실행합니다. 권한은 별도 재승인이 필요할 수 있습니다.

## 동작과 수동 검사

뷰어 URL 조각에 실행별 UUID를 넣습니다. 최초 영상 수신 후 호스트가 기존 입력 채널로 ko-ready-v1을 보내면 포커스된 원격 화면의 창 제목에 해당 표시가 붙습니다. 로컬 이벤트 탭은 Chromium의 현재 창 표시를 확인하고 ⌘ Space와 Caps Lock을 Ctrl+Option+Shift+F18로 변환합니다. 이 조합은 활성 뷰어에서 예약됩니다. 웹 코드가 ko-switch-v1을 전송하고 집 Mac이 TIS로 전환합니다. 다른 언어가 선택된 경우 두벌식부터 선택합니다. 실패 시 ko-error-v1 토스트를 표시합니다. 150ms 이내 중복 전환은 무시합니다.

- TextEdit에서 두 키를 각각 눌러 집 Mac 입력 소스와 실제 한글 조합, 영문 입력을 확인합니다. 현재 Mac의 입력 소스와 Caps Lock 표시등도 확인합니다.
- 키를 길게 누르고 반복해서 눌러 봅니다. 복사와 붙여넣기, 일반 타이핑도 확인합니다.
- 다른 탭, 다른 앱, 연결 종료, 구버전 호스트에서는 로컬 전환이 되는지 확인합니다. 재연결과 앱 재실행 후 새 뷰어로 다시 검사합니다.
- Caps Lock은 키보드 및 macOS 설정에 따라 이벤트 발생 시점이 달라질 수 있습니다. 문제가 생기면 메뉴에서 기능을 끕니다.

## 공식 버전 병합

```sh
git remote add upstream https://github.com/LewisOrton/tailremote.git # 최초 1회, 없을 때만
git fetch upstream --tags
git switch feature/korean-input-switch
git merge <새로운-공식-태그>
```

병합 후 앱 버전, 뷰어 실행, 입력 채널, 웹 번들 코드를 검토하고 위 검사를 반복합니다. 공식 자동 업데이트를 적용하면 개인 변경이 사라질 수 있습니다.


## 원격 단축키

로컬 Mac에서 표시가 있는 원격 화면에 한해 Control, Option, Command 조합과 F1~F20을 Chrome 프로세스로 직접 보냅니다. 원격 화면은 물리 보조키 상태를 유지합니다. Shift 단독 조합은 기존 문자 입력 경로를 사용합니다. 전체화면에서는 Chrome의 키보드 잠금도 요청합니다. 시스템에서 선점하는 키나 보안 입력 중에는 동작이 제한될 수 있습니다.

- 로컬과 원격에 Rectangle을 켜고 ⌃⌥ 방향키 네 가지로 원격 창만 이동하는지 확인합니다.
- ⌘W, ⌘⇧P, ⌘C/V, 키 반복 및 보조키 먼저 놓기를 확인합니다. 다른 앱이나 설정 창으로 전환한 뒤에는 로컬에서 동작해야 합니다.
