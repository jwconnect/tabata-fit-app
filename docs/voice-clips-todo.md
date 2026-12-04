# 도움말 음성 클립 제작 목록

작성일: 2026-08-23

운동 중 나오는 도움말/격려 멘트를 사전 녹음 음성으로 교체하기 위한 제작 목록이다.
음성 파일이 준비되면 이 문서를 그대로 참조해서 코드에 연결할 수 있다.

---

## 1. 현황

이미 제작되어 `assets/sounds/`에 들어간 클립 (한국어 전용):

| 파일 | 대사 | 사용 |
|---|---|---|
| `prepare.wav` | 준비! | ✅ |
| `work_start.wav` | 시작! | ✅ |
| `rest.wav` | 휴식! | ✅ |
| `cooldown_start.wav` | 정리운동! 천천히 마무리한다 | ✅ |
| `finish.wav` | 운동 끝! 수고했다! | ✅ |
| `ten_seconds.wav` | 10초 남았다! | ✅ (운동 구간 12초 시점) |
| `count_5~1.wav` | 5초 / 4초 / 3초 / 2초 / 1초 | ⏸ 보관 (카운트다운은 TTS로 되돌림) |

**우선순위 A (도움말 21개)는 2026-08-23 제작 완료되어 적용됨** — 아래 3장 참조.
아직 TTS로 발화되는 것은 우선순위 B(격려 멘트 20개)뿐이다.

### 제작 방법 (재현용)

로컬 Qwen3-TTS 서버 `http://192.168.50.67:5088` 의 저장된 보이스 **"조교"**(`voice_id: ac016e48`)를
클론해서 생성했다.

2026-08-24에 "애니풍"(`34d3aa57`)에서 **"조교"로 전면 교체**했다. 군 훈련교관 톤 — 낮고
무거운 남성, 소리지르지 않고 통제된 명령조. `voice_design` 으로 만든 뒤
`/api/voices/save_from_output` 으로 고정했다. 문구도 전부 명령조로 바꿨다(존댓말이면
목소리와 따로 논다). 애니풍 클립 27개는 커밋 `c833e02` 에 남아 있어
`git checkout c833e02 -- assets/sounds/` 로 되돌릴 수 있다.

```
POST /api/voices/clone
{"task":"voice_clone","text":"<대사>","voice_id":"ac016e48",
 "language":"Korean","x_vector_only_mode":true}
→ {ok, id, file:"/api/file/tts_xxx.wav", sample_rate:24000, duration, seed}
```

생성된 파일은 `GET http://192.168.50.67:5088<file>` 로 받는다. 출력이 24000 Hz 모노 Int16 이라
기존 클립과 규격이 그대로 맞는다.

주의: GPU VRAM 이 7.66 GB 뿐이라 모델 두 개가 동시에 올라가면 CUDA OOM 이 난다.
배치를 돌리기 전에 `POST /api/model/unload {"task":"custom_voice"}` 로 안 쓰는 모델을 내릴 것.
한번 OOM 이 나면 서버가 메모리를 회수하지 못해 프로세스 재시작이 필요하다.

---

## 2. 제작 사양

기존 클립과 동일하게 맞출 것:

- 포맷: **WAV, 24000 Hz, 모노(1ch), Int16**
- 언어: **한국어 전용** (영어 모드는 계속 TTS를 사용)
- 길이: 제한 없으나 3초 이내 권장. `SoundService._playClip`의 완료 대기 타임아웃이 4초다.
- 볼륨: 기존 클립과 체감 음량을 맞출 것. 코드에서 도움말은 볼륨 0.85로 재생 중이다.

---

## 3. 우선순위 A — 도움말 (21개) ✅ 완료

화면에 카드로 표시되면서 동시에 발화되는 멘트다.
**전부 `assets/sounds/` 에 탑재되어 재생 중이다.** 길이는 1.76~3.60초.

### 3-1. 운동 중 자세 팁 — `tip_work_01` ~ `08`

> 2026-08-24: 보이스를 "조교"로 교체하면서 27개 전부 재생성하고 문구를 명령조로 바꿨다.

재생 시점: 운동 구간 `남은시간 == 운동시간-3` (운동시간 10초 이상일 때), 그리고
`남은시간 == 12` 시점에 `ten_seconds.wav`("10초 남았습니다") 재생이 끝난 직후.
순환 재생이라 세트마다 다음 것이 나온다.

12초에 시작하는 이유: 안내 1.36초 + 팁 최장 3.60초 = 4.96초라, 끝나도
5초 카운트다운까지 약 2초가 남는다. 10초에 시작하면 팁 뒷부분이 잘린다.

| 파일명 | 대사 |
|---|---|
| `tip_work_01.wav` | 속도보다 자세다 |
| `tip_work_02.wav` | 코어에 힘 준다 |
| `tip_work_03.wav` | 호흡 멈추지 마 |
| `tip_work_04.wav` | 힘들 때가 효과 나는 구간이다 |
| `tip_work_05.wav` | 20초 안에 전부 쓴다 |
| `tip_work_06.wav` | 무릎이 발끝을 넘지 않게 한다 |
| `tip_work_07.wav` | 허리 곧게 편다 |
| `tip_work_08.wav` | 시선은 정면이다 |

### 3-2. 휴식 중 안내 — `tip_rest_01` ~ `06`

재생 시점: 휴식 구간 `남은시간 == 휴식시간-2` (휴식 8초 이상일 때).

| 파일명 | 대사 |
|---|---|
| `tip_rest_01.wav` | 코로 들이쉬고 입으로 내쉰다 |
| `tip_rest_02.wav` | 심박수 안정시킨다 |
| `tip_rest_03.wav` | 다음 동작 머릿속으로 준비한다 |
| `tip_rest_04.wav` | 어깨와 목 힘 뺀다 |
| `tip_rest_05.wav` | 물 한 모금 마셔도 된다 |
| `tip_rest_06.wav` | 깊게 호흡한다 |

### 3-3. 정리운동 스트레칭 안내 — `tip_cooldown_01` ~ `07`

재생 시점: 정리운동 구간에서 매 5초마다.

| 파일명 | 대사 |
|---|---|
| `tip_cooldown_01.wav` | 심호흡으로 심박수 낮춘다 |
| `tip_cooldown_02.wav` | 어깨 천천히 돌린다 |
| `tip_cooldown_03.wav` | 목 좌우로 늘린다 |
| `tip_cooldown_04.wav` | 팔 위로 뻗는다 |
| `tip_cooldown_05.wav` | 허벅지 앞쪽 늘린다 |
| `tip_cooldown_06.wav` | 종아리 늘린다 |
| `tip_cooldown_07.wav` | 수고했다! 물 마신다 |

---

## 4. 우선순위 B — 격려 멘트 (20개)

화면 표시 없이 음성으로만 나가는 것들. 도움말과 함께 만들어도 되고 나중에 해도 된다.

### 4-1. 운동 중 격려 — `cheer_work_01` ~ `08`

재생 시점: 운동 구간 2/3 지점 (운동시간 15초 이상일 때), 그리고 후반 세트의 휴식→운동 전환 1.5초 후.

| 파일명 | 대사 |
|---|---|
| `cheer_work_01.wav` | 좋아요! |
| `cheer_work_02.wav` | 잘하고 있어요! |
| `cheer_work_03.wav` | 그 자세 유지! |
| `cheer_work_04.wav` | 끝까지! |
| `cheer_work_05.wav` | 포기하지 마세요! |
| `cheer_work_06.wav` | 할 수 있어요! |
| `cheer_work_07.wav` | 파이팅! |
| `cheer_work_08.wav` | 조금만 더! |

### 4-2. 마지막 10초 격려 — `cheer_final_01` ~ `04`

⚠️ **현재 호출처 없음.** 12초 시점이 "10초 남았습니다" + 자세 팁으로 바뀌면서
`playFinalPushEncouragement()` 를 부르는 곳이 사라졌다. 메서드와 대사는 남아 있으니
되살리려면 호출 시점을 새로 정해야 한다(예: 운동 구간 1/3 지점).

| 파일명 | 대사 |
|---|---|
| `cheer_final_01.wav` | 마지막이에요! |
| `cheer_final_02.wav` | 거의 다 왔어요! |
| `cheer_final_03.wav` | 끝까지 힘내세요! |
| `cheer_final_04.wav` | 조금만 버텨요! |

> **휴식 중 음성 안내는 폐기했다.** `playRestVoiceGuide()` 는 `restTime ~/ 2` 시점에
> 발화하도록 되어 있었는데, 기본 휴식이 10초라 그 시점이 `t = 5` 가 되어 카운트다운
> 조건에 먼저 걸려 실행되지 않는 죽은 코드였다. 휴식 10초 안에 "휴식" + "다음 운동, X"
> + 휴식 팁 + 카운트다운이 이미 들어가 자리도 없다. 메서드·대사·인덱스 모두 제거했다.

### 4-4. 정리운동 음성 — `cheer_cooldown_01` ~ `08`

재생 시점: 정리운동 구간에서 매 7초마다.

| 파일명 | 대사 |
|---|---|
| `cheer_cooldown_01.wav` | 깊게 호흡하세요 |
| `cheer_cooldown_02.wav` | 천천히 스트레칭하세요 |
| `cheer_cooldown_03.wav` | 심박수가 내려가고 있어요 |
| `cheer_cooldown_04.wav` | 잘하셨어요 |
| `cheer_cooldown_05.wav` | 몸의 긴장을 풀어주세요 |
| `cheer_cooldown_06.wav` | 숨을 깊게 들이쉬고 내쉬세요 |
| `cheer_cooldown_07.wav` | 거의 끝났어요 |
| `cheer_cooldown_08.wav` | 오늘도 수고하셨습니다 |

---

## 5. TTS 생성용 대사 목록 (복사용)

우선순위 A만. 순서가 위 표의 `01`~`08` 순서와 정확히 일치한다.

```
속도보다 자세다
코어에 힘 준다
호흡 멈추지 마
힘들 때가 효과 나는 구간이다
20초 안에 전부 쓴다
무릎이 발끝을 넘지 않게 한다
허리 곧게 편다
시선은 정면이다
코로 들이쉬고 입으로 내쉰다
심박수 안정시킨다
다음 동작 머릿속으로 준비한다
어깨와 목 힘 뺀다
물 한 모금 마셔도 된다
깊게 호흡한다
심호흡으로 심박수 낮춘다
어깨 천천히 돌린다
목 좌우로 늘린다
팔 위로 뻗는다
허벅지 앞쪽 늘린다
종아리 늘린다
수고했다! 물 마신다
```

---

## 6. 다시 요청할 때

음성 파일을 만든 뒤 파일들을 첨부하고 이렇게 말하면 된다:

> docs/voice-clips-todo.md 의 우선순위 A 음성 만들었다. 적용해줘.

파일명이 위 표와 다르면 어떤 파일이 어떤 대사인지만 알려주면 매핑해서 넣는다.
일부만 만들어도 된다 — 파일이 없는 항목은 자동으로 TTS로 남긴다.

---

## 7. 구현 시 참고 (개발자용)

대사는 전부 `lib/services/sound_service.dart`의 `TTSStrings` 안에 있다.

| 목록 | 상수 | 발화 메서드 |
|---|---|---|
| 3-1 | `workDisplayMessages` | `showWorkDisplayTip()` → `_speakTip()` |
| 3-2 | `restDisplayMessages` | `showRestDisplayTip()` → `_speakTip()` |
| 3-3 | `cooldownDisplayMessages` | `showCooldownDisplayTip()` → `_speakTip()` |
| 4-1 | `workVoiceMessages` | `playWorkVoiceEncouragement()` |
| 4-2 | `finalPushMessages` | `playFinalPushEncouragement()` — 호출처 없음 |
| 4-4 | `cooldownVoiceMessages` | `playCooldownVoiceGuide()` |

연결 방식은 기존 `_playClip()` 재사용. 각 메서드가 이미 순환 인덱스
(`_workDisplayIndex` 등)로 몇 번째 메시지인지 알고 있으므로, 그 인덱스를
그대로 파일 번호로 쓰면 된다:

```dart
// 한국어이고 해당 번호의 클립이 있으면 클립, 없으면 기존 TTS
if (_useClips && index < tipWorkClipCount) {
  await _playClip('tip_work_${(index + 1).toString().padLeft(2, '0')}');
}
```

**주의: 배열 순서와 파일 번호가 1:1이다.** `TTSStrings`의 리스트 순서를
바꾸거나 중간에 항목을 끼워 넣으면 엉뚱한 음성이 나온다. 항목을 추가할 때는
반드시 리스트 끝에 붙이고 새 번호를 부여할 것.

영어(`AppLanguage.en`) 리스트는 항목 수가 한국어와 같아야 인덱스가 어긋나지
않는다. 현재는 모든 목록이 한/영 동수다.

---

## 7. 우선순위 C — 신규 운동명 클립 (미착수)

프로그램이 쓰는 운동 20개는 `ex_01`~`ex_20` 으로 전부 녹음돼 있다. 아래는
동작 풀 자체를 넓히려고 추가하려는 것들이다. `exercise_clip_coverage_test`
가 클립 없는 운동의 프로그램 편입을 막으므로, **클립이 먼저 나와야 한다.**

대사는 운동명 하나만 읽는다 (기존 `ex_*` 와 동일 형식, `voice_id: ac016e48`).

| 파일 | 대사 | 영상 | 이미지 | 비고 |
|---|---|---|---|---|
| `ex_21` | 카프레이즈 | ✅ `caff_raise.mp4` | ✅ | **음성만 만들면 즉시 투입 가능** |
| `ex_22` | 월싯 | ❌ | ❌ | 등척성 하체, 완전 무소음 |
| `ex_23` | 슈퍼맨 | ❌ | ❌ | 후면사슬 — 현재 풀에 전무 |
| `ex_24` | 버드독 | ❌ | ❌ | 코어 안정성, 대각선 패턴 |
| `ex_25` | 사이드 플랭크 | ❌ | ❌ | 측면 코어 |
| `ex_26` | 사이드 런지 | ❌ | ❌ | 측면 하체 — 현재 전부 시상면 동작 |

클립 하나를 추가할 때 같이 손봐야 하는 곳 (하나라도 빠지면 테스트가 잡는다):

1. `sound_service.dart` `TTSStrings.exerciseClips` — 운동명 → `ex_NN`
2. `exercise.dart` — `_exerciseImages`, `_exerciseNameToImage`,
   `_exerciseVideos`, `_exerciseNameToVideo`, `_exerciseTips`
3. `workout.dart` — 프로그램 `instructions` 에 편입

`ex_22`~`ex_26` 이 모두 들어오면 상황별 프로그램 2개를 추가할 수 있다:
- `tabata_posture` 자세 교정 — 슈퍼맨, 버드독, 사이드 플랭크, 글루트 브릿지, 플랭크
- `tabata_silent_hold` 무소음 홀드 — 월싯, 플랭크, 사이드 플랭크, 글루트 브릿지

**주의:** 이 문서는 아직 `.wav` 기준으로 쓰여 있으나 실제 자산과 코드는
커밋 `ffd0fea` 에서 `.mp3` 로 전환했다. 생성 후 변환할 것.
