# 음성 사용 현황 및 대체 대상 조사

작성일: 2026-08-23 · 대상 커밋: `f44da09`

이 문서는 **사전 제작 음성 파일로의 대체 가능성을 판단하기 위한 조사 자료**다.
현재 앱이 언제·무엇을·어떤 톤으로 발화하는지 전수 조사하고, 각 발화가 정적(녹음 가능)인지
동적(런타임 조합 필요)인지 분류한다.

---

## 1. 요약

| 항목 | 현황 |
|---|---|
| 오디오 엔진 | `flutter_tts` ^4.2.0 **단독**. 런타임 음성 합성 100% |
| 사전 제작 음성 파일 | **0개**. `assets/sounds/`는 빈 폴더 (`pubspec.yaml:99`에 경로만 선언) |
| 효과음(비프/차임) | **없음**. 카운트다운도 TTS가 숫자를 읽음 |
| `audioplayers` ^6.1.0 | `pubspec.yaml:40`에 선언되어 있으나 `lib/` 어디서도 import 안 됨 — 죽은 의존성 |
| 구현 위치 | `lib/services/sound_service.dart` (781줄) 단일 파일 |
| 유일한 호출자 | `lib/providers/timer_provider.dart` |
| 지원 언어 | `ko-KR` / `en-US` 2종 |

**핵심 수치: 클래식 타바타 1회(8세트) 기준 총 219회 발화 중 177회(81%)가 단순 숫자다.**
숫자 24개만 녹음하면 전체 TTS 호출의 81%를 파일 재생으로 대체할 수 있다.

---

## 2. 아키텍처

```
TimerProvider (Timer.periodic 1초)
   ├─ _playTickSound()        : lib/providers/timer_provider.dart:236-300
   └─ _moveToNextInterval()   : lib/providers/timer_provider.dart:369-430
                    ↓
            SoundService (싱글톤)
                    ├─ TTSStrings   : 문구 뱅크 (sound_service.dart:21-219)
                    ├─ FlutterTts   : 발화 (sound_service.dart:228)
                    └─ Vibration    : 햅틱 (sound_service.dart:724-766)
```

### 전역 TTS 초기화 (`sound_service.dart:282-307`)

```dart
setLanguage('ko-KR' | 'en-US')   // :286
setSpeechRate(0.5)               // :287
setVolume(1.0)                   // :288
setPitch(1.0)                    // :289
```

미설정 항목: `awaitSpeakCompletion`, `setQueueMode`, `setIosAudioCategory`,
`setSharedInstance`, `setVoice`, `isLanguageAvailable`.

### 우선순위 큐 (자체 구현, `sound_service.dart:7-12, 335-349`)

| 우선순위 | 용도 |
|---|---|
| `low` | 숫자 틱 (19, 18, 17…) |
| `normal` | 격려/안내 멘트 |
| `high` | 구간 전환 (운동 시작, 휴식, 정리운동) |
| `critical` | 5-4-3-2-1 카운트다운, 운동 완료 |

높은 우선순위가 낮은 것을 `_tts.stop()`으로 자름. 완료 콜백이 유실될 때를 대비한
8초 방어 타이머(`:316-323`)가 3개 메서드에만 적용되어 있음.

---

## 3. 발화 전수 목록

### 3-1. 숫자 (동적 — 값은 유한 집합)

| 메서드 | 발화 내용 | 트리거 | 우선순위 | rate / pitch / vol |
|---|---|---|---|---|
| `playTick(n)` `:353` | `"19"` … `"6"` | 준비·운동 구간, 남은시간 > 5초 | low | 0.6 / 0.95 / 0.6 |
| `playCountdown(n)` `:377` | `"5" "4" "3" "2" "1"` | 모든 구간, 남은시간 ≤ 5초 | critical | 0.45 / 1.1 / 1.0 |

**필요한 숫자 범위: 1 ~ 24** (근거: 시간 설정이 코드에 고정되어 있음 — 준비 10초,
운동 20초(BEGINNER/INTERMEDIATE) 또는 25초(ADVANCED), 휴식 10초, 정리 30초.
사용자가 시간을 조절하는 UI는 존재하지 않음. `workout_detail_screen.dart:746-772`,
`home_screen.dart:749-757`가 유일한 진입점.)

> 운동 25초일 때 최댓값이 24. 틱은 `> 5`일 때만 나가고 6~24 사이 일부는 다른 멘트에
> 자리를 뺏김(아래 3-5 참조). 안전하게 **1~24 전체 녹음** 권장.

### 3-2. 고정 문구 (정적 — 그대로 녹음 가능)

`TTSStrings.strings` (`sound_service.dart:22-51`). 플레이스홀더 없음.

| 키 | 한국어 | 영어 | 호출 메서드 | 상태 |
|---|---|---|---|---|
| `prepare` | 준비하세요 | Get ready | `playPrepare()` `:656` | 폴백 경로만 |
| `workStart` | 운동 시작! | Start! | `playWorkStart()` `:462` | 폴백 경로만 |
| `rest` | 휴식 | Rest | `playRestStartWithNext()` `:543` | 폴백 경로만 |
| `cooldownStart` | 정리운동. 천천히 마무리하세요 | Cool down. Finish slowly | `playCooldownStart()` `:636` | **활성** |
| `finish` | 운동 완료! 정말 수고하셨습니다 | Workout complete! Great job! | `playFinish()` `:612` | **활성** |
| `tenSecondsWarning` | 10초 남았습니다 | 10 seconds left | `playTenSecondsWarning()` `:397` | ⚠️ **사문** (호출처 없음) |

> "폴백 경로만": 운동명이 `null`일 때만 발화. 실제 진입점 2곳 모두 운동 목록을
> 넘기므로 평시에는 나오지 않지만, 폴백으로 남겨야 함.

### 3-3. 플레이스홀더 문구 (동적 — 조합 필요)

| 키 | 한국어 | 호출 메서드 | 상태 |
|---|---|---|---|
| `prepareWithExercise` | 준비하세요. 첫 운동은 **{exercise}**입니다 | `playPrepareWithExercise()` `:673` | **활성** |
| `workStartWithExercise` | **{exercise}** 시작! | `playWorkStartWithExercise()` `:484` | **활성** |
| `restWithNext` | 휴식. 다음은 **{exercise}** | `playRestStartWithNext()` `:526` | **활성** |
| `nextExercise` | 다음 운동, **{exercise}** | `speakNextExercise()` `:690` | ⚠️ **사문** |
| `setAnnounce` | **{set}** 세트 | `speakSet()` `:703` | ⚠️ **사문** |

**`{exercise}` 후보는 21개로 닫혀 있다.** 사용자가 운동명을 입력하는 UI가 없고
(`TextField` 없음), 프로그램 9종의 `instructions` + 홈 화면 퀵워크아웃 목록이 전부다.

```
글루트 브릿지 · 다이아몬드 푸시업 · 러시안 트위스트 · 런지 · 레그레이즈
마운틴 클라이머 · 무릎 올리기 · 버피 · 벽 푸시업 · 스쿼트 · 점프 런지
점프 스쿼트 · 점핑잭 · 제자리 걷기 · 카프레이즈 · 크런치 · 터크 점프
푸시업 · 플랭크 · 플랭크 잭 · 하이니
```
출처: `lib/models/workout.dart:62-138`, `lib/screens/home_screen.dart:737-746`

> ⚠️ **영어 모드 결함**: 운동명의 영문 매핑이 존재하지 않는다. 언어를 `en`으로
> 바꿔도 `en-US` 음성이 한글 문자열 "스쿼트"를 읽으려 시도한다. 사전 녹음 시
> 영문 운동명 21개를 새로 정의해야 함.

### 3-4. 격려/안내 멘트 (정적 리스트 — 순환 재생)

인덱스를 1씩 증가시키며 순환(`_workVoiceIndex` 등, `:274-280`). 랜덤 아님 → 재현 가능.

| 리스트 | 개수 | 메서드 | rate / pitch / vol | 트리거 |
|---|---|---|---|---|
| `workVoiceMessages` `:54` | 8 | `playWorkVoiceEncouragement()` `:412` | 0.55 / 1.1 / 0.9 | 운동 2/3 지점, 후반 세트 전환 후 1.5초 |
| `finalPushMessages` `:138` | 4 | `playFinalPushEncouragement()` `:443` | 0.5 / 1.15 / 1.0 | 운동 중 10초 남음 |
| `restVoiceMessages` `:102` | 4 | `playRestVoiceGuide()` `:550` | 0.45 / 0.95 / 0.85 | 휴식 절반 지점 |
| `cooldownVoiceMessages` `:176` | 8 | `playCooldownVoiceGuide()` `:589` | 0.42 / 0.9 / 0.85 | 정리운동 중 7초마다 |

**음성 멘트 합계: 언어당 24개**

> ⚠️ **`restVoiceMessages` 4개는 실사용에서 도달 불가.**
> 조건이 `_currentTime == _restTime ~/ 2 && _restTime >= 8`인데
> (`timer_provider.dart:271-275`), 모든 프로그램의 휴식이 10초라 절반은 5초.
> `_currentTime <= 5` 카운트다운 분기가 먼저 잡는다. 휴식 12초 이상이어야 발화됨.
> 녹음 목록에 넣기 전에 이 로직을 고칠지 먼저 결정할 것.

### 3-5. 🚫 화면 표시 전용 — **녹음 대상 아님**

아래 3개 리스트(언어당 21개 문구)는 `_currentDisplayMessage`에 담겨 화면에만 뜬다.
`_tts.speak()`를 호출하지 않는다. **녹음 발주 시 반드시 제외할 것.**

| 리스트 | 개수 | 메서드 |
|---|---|---|
| `workDisplayMessages` `:78` | 8 | `showWorkDisplayTip()` `:435` |
| `restDisplayMessages` `:118` | 6 | `showRestDisplayTip()` `:573` |
| `cooldownDisplayMessages` `:154` | 7 | `showCooldownDisplayTip()` `:581` |

---

## 4. 타임라인 — 언제 무엇이 나오는가

`timer_provider.dart:236-300`의 `if/else if` 체인. **위에서 먼저 걸리는 하나만 실행된다.**

| # | 조건 | 동작 |
|---|---|---|
| 1 | `t <= 5 && t > 0` | `playCountdown(t)` + 강한 진동 |
| 2 | `t == 10 && 운동중` | `playFinalPushEncouragement()` + 화면 팁 |
| 3 | `운동중 && t == workTime*2÷3 && workTime >= 15` | `playWorkVoiceEncouragement()` |
| 4 | `운동중 && t == workTime-3 && workTime >= 10` | 화면 팁만 (**무음**) |
| 5 | `휴식중 && t == restTime-2 && restTime >= 8` | 화면 팁만 (**무음**) |
| 6 | `휴식중 && t == restTime÷2 && restTime >= 8` | `playRestVoiceGuide()` — 3-4 참조, 도달 불가 |
| 7 | `정리중 && t > 5` | 5초마다 화면 팁 / 7초마다 `playCooldownVoiceGuide()` |
| 8 | `t > 5 && (준비중 \|\| 운동중)` | `playTick(t)` — 이미 발화 중이면 햅틱만 |

구간 전환 (`_moveToNextInterval()`, `:369-430`):

| 전환 | 발화 | 진동 |
|---|---|---|
| 타이머 시작 | `playPrepareWithExercise(첫운동)` `:215` | light ×1 |
| 준비 → 운동 | `playWorkStartWithExercise(운동명)` `:378` | heavy ×2 |
| 운동 → 휴식 | `playRestStartWithNext(다음운동)` `:388` | medium ×1 |
| 휴식 → 운동 | `playWorkStartWithExercise()` `:411` (+후반 세트면 1.5초 뒤 격려 `:418`) | heavy ×2 |
| 운동/휴식 → 정리 | `playCooldownStart()` `:392, :404` | medium ×1 |
| 정리 → 완료 | `playFinish()` `:427` | heavy ×3 |
| 정리 건너뛰기 버튼 | `playFinish()` `:352` | heavy ×3 |
| 일시정지 / 리셋 | `stop()` `:305, :358` | — |

### 클래식 타바타 1회 발화량 (준비10 / 운동20 / 휴식10 / 8세트 / 정리30)

| 종류 | 횟수 | 비율 |
|---|---:|---:|
| 숫자 틱 `playTick` | 92 | 42.0% |
| 카운트다운 `playCountdown` | 85 | 38.8% |
| 구간 전환 (시작/휴식/정리/완료) | 17 | 7.8% |
| 격려·안내 멘트 | 25 | 11.4% |
| **합계** | **219** | 100% |

**숫자 = 177회 / 80.8%**

---

## 5. 사용자 설정

`shared_preferences`에 저장 (`lib/providers/settings_provider.dart`).

| 키 | 기본값 | 영향 | UI |
|---|---|---|---|
| `soundEnabled` | `true` | `SoundService.setMuted(!v)` `:72` | `settings_screen.dart:64-82` |
| `vibrationEnabled` | `true` | `setVibrationEnabled(v)` `:81` | 동일 |
| `language` | `'ko'` | `setLanguageCode(v)` `:97` → `ko-KR`/`en-US` | `settings_screen.dart:525-600, 640-670` |

**존재하지 않는 설정**: 음성 볼륨, 발화 속도, 목소리 선택, 숫자 카운트 on/off.
볼륨·속도·피치는 전부 메서드 내부에 하드코딩.

**음소거 시맨틱이 두 갈래**:
- `playCountdown` `:378`, `playWorkStart*` `:463`, `playRestStart*` `:508/528`,
  `playFinish` `:613`, `playPrepare*` `:658/675` → 진동을 **먼저** 실행한 뒤 `if (_isMuted) return`.
  즉 음소거해도 햅틱은 남는다.
- `playTick`, `playWorkVoiceEncouragement`, `playRestVoiceGuide`, `playCooldownVoiceGuide`
  → `_canSpeak()`에서 먼저 빠져나가 진동도 안 함.

**타이머 화면 음소거 버튼이 저장되지 않음**: `timer_screen.dart:1093-1112` →
`TimerProvider.toggleMute()` (`timer_provider.dart:77-80`)가 `SettingsProvider`를
우회하므로 `soundEnabled` prefs와 어긋난다.

---

## 6. 오디오 세션 설정 — 전무

| 항목 | 상태 |
|---|---|
| iOS `UIBackgroundModes: audio` | `ios/Runner/Info.plist`에 **없음** |
| iOS `AVAudioSession` 카테고리 | `AppDelegate.swift`에 설정 **없음** (기본 `FlutterAppDelegate`) |
| `flutter_tts.setIosAudioCategory` | 호출 **없음** |
| Android 오디오 포커스 / `AudioAttributes` | **없음** |
| 네이티브 포그라운드 서비스의 사운드 | `TabataTimerService.kt`에 오디오 코드 **0줄** |

**결과**: 앱이 백그라운드로 가거나 화면이 꺼지면 음성이 완전히 멈춘다.
iOS에서는 음악과 믹싱/더킹도 되지 않는다. → **사전 제작 음성으로 옮기려는 가장 큰 이유.**

추가로 `reconcileAfterBackground()` (`timer_provider.dart:333-344`)는 복귀 시
놓친 구간을 **무음으로** 건너뛴다 (주석 `:332`: "사운드 스팸 방지").

---

## 7. 사문(死文) 코드 — 대체 작업 전 정리 대상

| 대상 | 위치 | 비고 |
|---|---|---|
| `playTenSecondsWarning()` | `sound_service.dart:397-409` | 호출처 없음 → `tenSecondsWarning` 문구도 도달 불가 |
| `playRestStart()` | `:506-523` | `playRestStartWithNext()`로 대체됨 |
| `speakNextExercise()` | `:690-700` | `nextExercise` 문구 도달 불가 |
| `speakSet()` | `:703-713` | `setAnnounce` 문구 도달 불가 |
| `SoundService.dispose()` | `:776-780` | 호출처 없음 |
| `playRestVoiceGuide()` | `:550-570` | 코드상 살아있으나 휴식 10초 설정에서 조건 도달 불가 |
| `audioplayers` 의존성 | `pubspec.yaml:40` | import 0건. 네이티브 코드만 번들에 포함 |

**녹음 발주 전 결정 필요**: 위 문구들을 되살릴 것인가, 삭제할 것인가.
되살린다면 녹음 목록에 포함, 삭제한다면 제외.

---

## 8. 대체 시나리오별 필요 파일 수

### A안 — 숫자만 대체 (최소)

| 항목 | 개수 |
|---|---:|
| 숫자 1~24 | 24 |
| **언어당 합계** | **24** |
| 2개 언어 | **48** |

전체 발화의 **81%**를 파일 재생으로 전환. 나머지 19%는 TTS 유지.
가장 적은 노력으로 가장 큰 효과. 카운트다운이 백그라운드에서도 울리게 됨.

### B안 — 숫자 + 고정 문구 + 멘트 (권장)

| 항목 | 개수 |
|---|---:|
| 숫자 1~24 | 24 |
| 고정 문구 (`prepare`, `workStart`, `rest`, `cooldownStart`, `finish`) | 5 |
| 격려/안내 멘트 (work 8 + finalPush 4 + rest 4 + cooldown 8) | 24 |
| 문장 조각 ("준비하세요. 첫 운동은", "…입니다", "시작!", "휴식. 다음은") | 4 |
| 운동명 | 21 |
| **언어당 합계** | **78** |
| 2개 언어 | **156** |

운동명은 문장 전체를 운동별로 녹음(21×3=63개)하는 대신 **조각 이어붙이기**로 처리.
`{exercise}` 자리에 운동명 클립을 끼워 연속 재생하면 파일 수가 63 → 25로 줄어든다.
대신 조각 사이 이음새가 어색하지 않도록 녹음 시 호흡을 맞춰야 함.

### C안 — 전 문장 녹음 (이음새 없음)

| 항목 | 개수 |
|---|---:|
| 숫자 1~24 | 24 |
| 고정 문구 | 5 |
| 멘트 | 24 |
| `prepareWithExercise` × 21운동 | 21 |
| `workStartWithExercise` × 21운동 | 21 |
| `restWithNext` × 21운동 | 21 |
| **언어당 합계** | **116** |
| 2개 언어 | **232** |

품질 최상, 파일 수 최대. 운동 종류를 추가할 때마다 문장 3개를 새로 녹음해야 해서
확장성이 나쁘다.

---

## 9. 조사 결과 정리

1. **운동명 집합이 21개로 닫혀 있다** — 사용자 자유 입력이 없으므로 전면 사전 녹음이
   기술적으로 가능하다. 이것이 이번 조사의 가장 중요한 발견.
2. **발화의 81%가 숫자 24종** — 투입 대비 효과가 압도적으로 큰 구간.
3. **화면 전용 문구 21개(언어당)를 녹음 목록에서 반드시 제외**해야 한다.
4. **영어 모드는 현재 깨져 있다** — 운동명 영문 매핑을 새로 만들어야 사전 녹음이 성립한다.
5. **사문 코드 6건 정리 후 발주**해야 불필요한 녹음을 막을 수 있다.
6. **`audioplayers`가 이미 의존성에 있다** — 재생 라이브러리를 새로 추가할 필요 없음.
7. **오디오 세션 설정이 전무** — 파일로 바꿔도 `AVAudioSession` / 오디오 포커스 설정을
   같이 하지 않으면 백그라운드 문제는 그대로 남는다.

## 참조 파일

| 경로 | 역할 |
|---|---|
| `lib/services/sound_service.dart` | 음성 전체 구현 + 문구 뱅크 |
| `lib/providers/timer_provider.dart` | 유일한 호출자, 타이밍 로직 |
| `lib/providers/settings_provider.dart` | 음소거·진동·언어 설정 저장 |
| `lib/screens/settings_screen.dart` | 설정 UI |
| `lib/screens/timer_screen.dart` | 화면 내 음소거 토글 (`:1093-1112`) |
| `lib/models/workout.dart` | 프로그램 9종의 운동 목록 |
| `lib/screens/home_screen.dart` | 퀵워크아웃 운동 목록 (`:737-746`) |
| `test/timer_logic_test.dart` | `MethodChannel('flutter_tts')` 목킹 (`:12-18`) |
