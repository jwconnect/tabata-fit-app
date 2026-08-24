fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

### env_status

```sh
[bundle exec] fastlane env_status
```

현재 환경변수 상태 진단 (어떤 값이 설정됐는지 확인)

### build_runner

```sh
[bundle exec] fastlane build_runner
```

코드 생성 실행 (build_runner)

### bump_version

```sh
[bundle exec] fastlane bump_version
```

버전 증가 + 커밋 + 태그 (type=patch|minor|major)

----


## iOS

### ios beta

```sh
[bundle exec] fastlane ios beta
```

TestFlight 베타 배포

### ios release

```sh
[bundle exec] fastlane ios release
```

App Store Connect 업로드 (altool 우회 — Xcode 26 deliver 호환성 우회)

### ios deliver_metadata

```sh
[bundle exec] fastlane ios deliver_metadata
```

메타데이터/스크린샷만 업로드 (deliver 직접 — 빌드는 별도)

### ios sync_certs

```sh
[bundle exec] fastlane ios sync_certs
```

iOS 인증서/프로필 동기화

----


## Android

### android beta

```sh
[bundle exec] fastlane android beta
```

Google Play 내부 테스트 트랙 배포

### android release

```sh
[bundle exec] fastlane android release
```

Google Play 프로덕션 배포

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
