import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../providers/timer_provider.dart';
import '../providers/statistics_provider.dart';
import '../models/exercise.dart';
import '../models/workout_session.dart';
import '../utils/app_theme.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/timer_ring_painter.dart';
import '../models/tabata_preset.dart';
import '../utils/streak_message.dart';

// ── 인터벌 타이머 로직 기준선 분석 (측정: grep 기준) ─────────────────────────
// 이 화면(timer_screen.dart)은 카운트다운 상태 머신을 소유하지 않고, 오직
// Consumer<TimerProvider>로 관찰만 한다. 실제 로직은 timer_provider.dart에 있다.
//
//  · Timer.periodic 사용 위치         : 이 파일 0개  (timer_provider.dart 2개: start/resume)
//  · _moveToNextInterval/_moveToNext  : 이 파일 0개  (timer_provider.dart 3개: 정의1+호출2)
//  · DateTime.now 사용 위치           : 이 파일 3개  (_saveWorkoutSession: id/date/workoutId,
//                                        아래 202~204행 부근. 세션 저장 전용, 타이머 전환과 무관)
//
// 백그라운드 동기화: 벽시계(DateTime.now) 기반 경과시간 재계산 없음. TimerProvider는
// 매 1초 _currentTime--/_totalTime-- 순수 감산만 하므로, 백그라운드/화면꺼짐에서
// Timer.periodic이 OS에 정지되면 그만큼 시간이 밀린다(드리프트 미보정). → cap3 공백 지점.
// 기준선 측정 코드(테스트): test/timer_logic_test.dart 참조.
// ─────────────────────────────────────────────────────────────────────────────
class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _pulseController;
  late AnimationController _glowController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _glowAnimation;

  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  String? _currentVideoPath;

  // 앱이 백그라운드로 간 시각(ms). 복귀 시 경과분을 타이머에 반영하기 위해 사용.
  int? _backgroundedAtMs;

  // dispose() 에서는 context 로 provider 를 못 읽으므로 미리 붙잡아 둔다.
  TimerProvider? _timerRef;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timerRef = context.read<TimerProvider>();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);

    _glowController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _glowAnimation = Tween<double>(begin: 0.3, end: 0.6).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );
  }

  void _initializeVideo(String? exerciseName) {
    if (exerciseName == null) {
      return;
    }

    final videoPath = ExerciseAssets.getVideoPathByName(exerciseName);
    if (videoPath.isEmpty) {
      return;
    }

    // 같은 비디오면 재초기화하지 않음. 초기화가 아직 진행 중인 경우도 포함 —
    // build 는 매초 호출되므로 여기서 걸러내지 않으면 컨트롤러를 계속 새로
    // 만들어 영상이 첫 프레임에서 반복 리셋된다.
    if (videoPath == _currentVideoPath) {
      return;
    }

    _currentVideoPath = videoPath;
    _videoController?.removeListener(_onVideoUpdate);
    _videoController?.dispose();
    _isVideoInitialized = false;

    // 단일 비디오 컨트롤러 사용 (블러 배경과 메인 비디오 공유)
    // mixWithOthers: 영상은 어차피 무음인데, 이 옵션이 없으면 TTS/안내 음성이
    // 나올 때 오디오 포커스를 빼앗겨 재생이 멈춘다.
    final controller = VideoPlayerController.asset(
      videoPath,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _videoController = controller;
    controller.addListener(_onVideoUpdate);
    controller.initialize().then((_) {
      // 초기화 도중 다른 운동으로 넘어갔으면 이 결과는 버린다
      if (!mounted || _videoController != controller) return;
      controller.setLooping(true);
      controller.setVolume(0);
      controller.play();
      setState(() {
        _isVideoInitialized = true;
      });
    });
  }

  void _onVideoUpdate() {
    // 재생 상태 변경시에만 UI 갱신 (초기화 완료, 재생 시작/정지 등)
    if (mounted && _videoController != null) {
      final isInitialized = _videoController!.value.isInitialized;
      // 상태 변경이 있을 때만 setState 호출
      if (isInitialized && !_isVideoInitialized) {
        setState(() {
          _isVideoInitialized = true;
        });
      }
    }
  }

  void _disposeVideo() {
    _videoController?.removeListener(_onVideoUpdate);
    _videoController?.dispose();
    _videoController = null;
    _isVideoInitialized = false;
    _currentVideoPath = null;
  }

  @override
  void dispose() {
    // 어떤 경로로 화면이 사라지든 타이머가 남지 않게 하는 마지막 방어선.
    // TimerProvider 는 앱 전역이라 화면이 pop 돼도 Timer.periodic 이 계속 돈다.
    _timerRef?.stopAndReset();
    WidgetsBinding.instance.removeObserver(this);
    _pulseController.dispose();
    _glowController.dispose();
    _videoController?.removeListener(_onVideoUpdate);
    _videoController?.dispose();
    super.dispose();
  }

  /// 백그라운드→복귀 시, 그동안 흘러간 실제 시간만큼 타이머를 보정한다.
  /// (UI isolate의 Timer.periodic은 백그라운드에서 OS에 의해 정지되므로,
  ///  복귀 시점에 절대시간 기준으로 남은 시간/구간을 맞춘다.)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused) {
      _backgroundedAtMs = DateTime.now().millisecondsSinceEpoch;
    } else if (state == AppLifecycleState.resumed) {
      final at = _backgroundedAtMs;
      _backgroundedAtMs = null;
      if (at != null) {
        final elapsed = (DateTime.now().millisecondsSinceEpoch - at) ~/ 1000;
        if (elapsed > 0) {
          context.read<TimerProvider>().reconcileAfterBackground(elapsed);
        }
      }
      // 백그라운드에서 정지된 영상은 스스로 재개되지 않는다
      final controller = _videoController;
      if (controller != null &&
          controller.value.isInitialized &&
          !controller.value.isPlaying) {
        controller.play();
      }
    }
  }

  String _formatTime(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final remainingSeconds = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remainingSeconds';
  }

  String _getIntervalText(IntervalType type) {
    switch (type) {
      case IntervalType.prepare:
        return '준비';
      case IntervalType.work:
        return '운동';
      case IntervalType.rest:
        return '휴식';
      case IntervalType.cooldown:
        return '정리';
    }
  }

  String _getIntervalSubtext(IntervalType type) {
    switch (type) {
      case IntervalType.prepare:
        return 'GET READY';
      case IntervalType.work:
        return 'WORK OUT';
      case IntervalType.rest:
        return 'TAKE A REST';
      case IntervalType.cooldown:
        return 'COOL DOWN';
    }
  }

  Color _getIntervalColor(IntervalType type) {
    switch (type) {
      case IntervalType.prepare:
        return AppColors.prepareYellow;
      case IntervalType.work:
        return AppColors.workRed;
      case IntervalType.rest:
        return AppColors.restBlue;
      case IntervalType.cooldown:
        return AppColors.cooldownGreen;
    }
  }

  IconData _getIntervalIcon(IntervalType type) {
    switch (type) {
      case IntervalType.prepare:
        return Icons.hourglass_bottom_rounded;
      case IntervalType.work:
        return Icons.fitness_center_rounded;
      case IntervalType.rest:
        return Icons.self_improvement_rounded;
      case IntervalType.cooldown:
        return Icons.air_rounded;
    }
  }

  /// 운동 기록 저장
  void _saveWorkoutSession(BuildContext context, TimerProvider timerProvider) {
    final statsProvider = context.read<StatisticsProvider>();

    // 이번 세션의 실제 설정으로 계산한다. 예전에는 기본 상수(20/10)를 써서
    // 초급/고급 프로그램의 기록이 실제와 어긋났다.
    final preset = timerProvider.currentPreset;
    final workoutDuration = preset.activeSeconds;
    final calories = TabataPreset.estimateCalories(preset);

    final session = WorkoutSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      date: DateTime.now(),
      workoutId: 'tabata_${DateTime.now().millisecondsSinceEpoch}',
      workoutName: timerProvider.workoutName ?? '타바타 운동',
      duration: workoutDuration,
      sets: timerProvider.sets,
      calories: calories,
    );

    statsProvider.addSession(session);
  }

  /// 운동이 진행 중인지. 준비 구간도 running 이므로 포함된다.
  bool _isActive(TimerProvider p) => p.state == TimerState.running;

  /// 이탈 요청 처리. 진행 중이면 확인을 받고, 아니면 바로 나간다.
  /// X 버튼과 시스템 뒤로가기가 이 경로를 공유한다.
  Future<void> _handleExit() async {
    final timer = context.read<TimerProvider>();
    if (_isActive(timer) && !await _confirmExit()) return;
    if (!mounted) return;
    timer.stopAndReset();
    Navigator.of(context).pop();
  }

  Future<bool> _confirmExit() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: isDark ? AppColors.cardDark : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          '운동을 중단할까요?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        content: Text(
          '지금 나가면 진행한 기록이 저장되지 않습니다.',
          style: TextStyle(
            fontSize: 14,
            color: isDark ? AppColors.textSecondary : Colors.black54,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('계속하기'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('중단'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TimerProvider>(
      builder: (context, timerProvider, child) {
        final state = timerProvider.state;
        final intervalType = timerProvider.intervalType;
        final currentTime = timerProvider.currentTime;
        final currentSet = timerProvider.currentSet;
        final totalSets = timerProvider.sets;
        final progress = timerProvider.progress;
        final intervalColor = _getIntervalColor(intervalType);

        // 운동 중일 때 펄스 애니메이션 활성화
        if (state == TimerState.running && intervalType == IntervalType.work) {
          if (!_pulseController.isAnimating) {
            _pulseController.repeat(reverse: true);
          }
        } else {
          if (_pulseController.isAnimating) {
            _pulseController.stop();
            _pulseController.value = 0;
          }
        }

        // 운동/준비 시간에 비디오 초기화
        final isWorkOrPrepare =
            intervalType == IntervalType.prepare ||
            intervalType == IntervalType.work;
        if (isWorkOrPrepare && state == TimerState.running) {
          final exerciseName = intervalType == IntervalType.prepare
              ? timerProvider.firstExerciseName
              : timerProvider.currentExerciseName;
          _initializeVideo(exerciseName);
        } else if (intervalType == IntervalType.rest) {
          // 휴식 시간에는 다음 운동 비디오 미리 로드
          _initializeVideo(
            timerProvider.nextExerciseName ?? timerProvider.currentExerciseName,
          );
        } else if (intervalType == IntervalType.cooldown ||
            state == TimerState.finished) {
          if (_videoController != null) {
            _disposeVideo();
          }
        }

        // 운동 완료 시 기록 저장 (한 번만)
        if (state == TimerState.finished && !timerProvider.hasRecordedSession) {
          // 플래그는 지금 세워야 다음 프레임 전에 중복 예약을 막는다.
          timerProvider.markSessionRecorded();
          // 저장은 build 밖에서 — addSession 이 notifyListeners 를 부르는데
          // 완료 화면이 통계를 구독하므로 같은 프레임에 rebuild 가 걸린다.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _saveWorkoutSession(context, timerProvider);
          });
        }

        // 운동/준비 시간에는 전체화면 비디오 UI
        final showFullScreenVideo =
            (intervalType == IntervalType.prepare ||
                intervalType == IntervalType.work ||
                intervalType == IntervalType.rest) &&
            state != TimerState.finished;

        return PopScope(
          // 운동 중이면 시스템 뒤로가기를 가로채 확인을 받는다.
          canPop: !_isActive(timerProvider),
          // X 버튼과 같은 경로를 쓴다. 두 이탈 경로가 갈라지지 않게.
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            _handleExit();
          },
          child: Scaffold(
            backgroundColor: AppColors.deepBlack,
            body: Stack(
              children: [
                // 전체 화면 비디오 배경
                if (showFullScreenVideo &&
                    _isVideoInitialized &&
                    _videoController != null &&
                    _videoController!.value.isInitialized) ...[
                  // 1. 그라데이션 배경
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 1.2,
                          colors: [
                            intervalColor.withValues(alpha: 0.4),
                            AppColors.deepBlack,
                          ],
                        ),
                      ),
                    ),
                  ),
                  // 2. 메인 비디오 (원본 비율)
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: intervalColor.withValues(alpha: 0.4),
                              blurRadius: 30,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: AspectRatio(
                            aspectRatio: _videoController!.value.aspectRatio,
                            child: VideoPlayer(_videoController!),
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else if (showFullScreenVideo)
                  // 비디오 로딩 중 배경
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _glowAnimation,
                      builder: (context, child) {
                        return Container(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: Alignment.center,
                              radius: 1.5,
                              colors: [
                                intervalColor.withValues(alpha: 0.3),
                                AppColors.deepBlack,
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  )
                else
                  // 기본 배경 (완료/정리 시간)
                  AnimatedBuilder(
                    animation: _glowAnimation,
                    builder: (context, child) {
                      return Container(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment.center,
                            radius: 1.2,
                            colors: [
                              intervalColor.withValues(
                                alpha: _glowAnimation.value * 0.3,
                              ),
                              AppColors.deepBlack,
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                // 비디오 위 오버레이 (어둡게)
                if (showFullScreenVideo)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.4),
                            Colors.black.withValues(alpha: 0.1),
                            Colors.black.withValues(alpha: 0.1),
                            Colors.black.withValues(alpha: 0.6),
                          ],
                          stops: const [0.0, 0.2, 0.7, 1.0],
                        ),
                      ),
                    ),
                  ),

                // 메인 UI
                Builder(
                  builder: (context) {
                    // 반응형 레이아웃 값 계산
                    final screenSize = MediaQuery.of(context).size;
                    final shortestSide = screenSize.shortestSide;
                    final baseUnit = shortestSide / 100;

                    final bottomPadding = (baseUnit * 5).clamp(16.0, 40.0);
                    final spacingSmall = (baseUnit * 3).clamp(8.0, 16.0);
                    final spacingLarge = (baseUnit * 8).clamp(30.0, 60.0);
                    final spacingMedium = (baseUnit * 6).clamp(24.0, 50.0);

                    return SafeArea(
                      child: Column(
                        children: [
                          // 상단 바
                          _buildTopBar(timerProvider),

                          // 중앙 콘텐츠 영역.
                          // 완료 상태에서는 00:00 타이머를 보여줄 이유가 없고,
                          // 이 공간을 완료 카드에 넘겨야 오버플로가 나지 않는다.
                          if (state != TimerState.finished)
                            Expanded(
                            child: Center(
                              child: SingleChildScrollView(
                                child: showFullScreenVideo
                                    ? _buildFullScreenVideoOverlay(
                                        timerProvider,
                                        intervalType,
                                        intervalColor,
                                        currentTime,
                                        progress,
                                        currentSet,
                                        totalSets,
                                        state,
                                      )
                                    : Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // 기존 UI (정리운동/완료)
                                          _buildIntervalBadge(
                                            intervalType,
                                            intervalColor,
                                          ),
                                          SizedBox(height: spacingLarge),
                                          _buildMainTimer(
                                            currentTime,
                                            progress,
                                            intervalColor,
                                            state,
                                          ),
                                          SizedBox(height: spacingMedium),
                                          if (currentSet > 0)
                                            _buildSetIndicator(
                                              currentSet,
                                              totalSets,
                                              intervalColor,
                                            ),
                                          // 정리운동 안내 메시지
                                          if (intervalType ==
                                                  IntervalType.cooldown &&
                                              state == TimerState.running &&
                                              timerProvider
                                                      .currentDisplayMessage !=
                                                  null)
                                            Padding(
                                              padding: EdgeInsets.only(
                                                top: spacingMedium,
                                              ),
                                              child: Container(
                                                margin: EdgeInsets.symmetric(
                                                  horizontal: spacingMedium,
                                                ),
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: spacingMedium,
                                                  vertical: spacingSmall,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.black.withValues(
                                                    alpha: 0.6,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                  border: Border.all(
                                                    color: intervalColor
                                                        .withValues(alpha: 0.5),
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: Text(
                                                  timerProvider
                                                      .currentDisplayMessage!,
                                                  style: GoogleFonts.doHyeon(
                                                    fontSize: (baseUnit * 4.5)
                                                        .clamp(16.0, 24.0),
                                                    color: Colors.white,
                                                    height: 1.3,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                              ),
                                            ),
                                          // 정리운동 건너뛰기 버튼
                                          if (intervalType ==
                                                  IntervalType.cooldown &&
                                              state == TimerState.running)
                                            Padding(
                                              padding: EdgeInsets.only(
                                                top: spacingLarge,
                                              ),
                                              child: GestureDetector(
                                                onTap: () =>
                                                    timerProvider.finishWorkout(),
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal: spacingLarge,
                                                    vertical: spacingSmall,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                      colors: [
                                                        AppColors.primaryRed,
                                                        AppColors.primaryRedDark,
                                                      ],
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(25),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: AppColors
                                                            .primaryRed
                                                            .withValues(alpha: 0.4),
                                                        blurRadius: 15,
                                                        offset: const Offset(
                                                          0,
                                                          5,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons
                                                            .check_circle_rounded,
                                                        color: Colors.white,
                                                        size: (baseUnit * 5)
                                                            .clamp(20.0, 28.0),
                                                      ),
                                                      SizedBox(
                                                        width: spacingSmall,
                                                      ),
                                                      Text(
                                                        '운동 완료',
                                                        style: TextStyle(
                                                          fontSize: (baseUnit * 4)
                                                              .clamp(14.0, 20.0),
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                              ),
                            ),
                          ),

                          // 완료 메시지 — Expanded 바깥이라 그대로 두면 남은 공간을
                          // 넘겨 오버플로가 난다. 자체 스크롤을 주고 화면 절반까지만
                          // 차지하게 해서 컨트롤 버튼 자리를 남긴다.
                          if (state == TimerState.finished)
                            Expanded(
                              child: SingleChildScrollView(
                                child: _buildCompletionCard(
                                  context,
                                  timerProvider,
                                ),
                              ),
                            ),

                          // 컨트롤 버튼
                          _buildControlButtons(timerProvider, state),

                          SizedBox(height: bottomPadding),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 전체화면 비디오 오버레이 UI - 해상도 반응형
  Widget _buildFullScreenVideoOverlay(
    TimerProvider timerProvider,
    IntervalType intervalType,
    Color intervalColor,
    int currentTime,
    double progress,
    int currentSet,
    int totalSets,
    TimerState state,
  ) {
    final exerciseName = intervalType == IntervalType.prepare
        ? timerProvider.firstExerciseName
        : (intervalType == IntervalType.rest
              ? timerProvider.nextExerciseName
              : timerProvider.currentExerciseName);

    // 현재 표시할 동기부여 멘트
    final displayMessage = timerProvider.currentDisplayMessage;

    // 화면 크기 기반 반응형 계산
    final screenSize = MediaQuery.of(context).size;
    final screenHeight = screenSize.height;
    final screenWidth = screenSize.width;
    final isLandscape = screenWidth > screenHeight;
    final shortestSide = screenSize.shortestSide;

    // 기준 크기 계산 (화면의 가로/세로 중 작은 값 기준)
    final baseUnit = shortestSide / 100;

    // 반응형 크기 계산
    final timerSize = isLandscape
        ? (screenHeight * 0.28).clamp(100.0, 180.0)
        : (screenHeight * 0.18).clamp(100.0, 200.0);
    final progressSize = timerSize * 0.88;
    final timerFontSize = timerSize * 0.38;
    final strokeWidth = (timerSize * 0.03).clamp(2.0, 6.0);

    // 뱃지 및 텍스트 크기
    final badgePaddingH = (baseUnit * 4).clamp(12.0, 24.0);
    final badgePaddingV = (baseUnit * 2).clamp(6.0, 12.0);
    final badgeIconSize = (baseUnit * 4).clamp(14.0, 24.0);
    final badgeFontSize = (baseUnit * 3.2).clamp(12.0, 18.0);
    final subtextFontSize = (baseUnit * 2.2).clamp(9.0, 13.0);

    // 간격
    final spacingSmall = (baseUnit * 1).clamp(4.0, 8.0);
    final spacingMedium = (baseUnit * 2.5).clamp(8.0, 20.0);

    // 운동 이름 영역
    final exerciseIconSize = (baseUnit * 3.5).clamp(14.0, 22.0);
    final exerciseFontSize = (baseUnit * 3).clamp(12.0, 18.0);
    final exercisePaddingH = (baseUnit * 3).clamp(10.0, 20.0);
    final exercisePaddingV = (baseUnit * 1.5).clamp(5.0, 12.0);

    // 세트 표시
    final setIndicatorWidth = (baseUnit * 4).clamp(12.0, 28.0);
    final setIndicatorHeight = (baseUnit * 1).clamp(4.0, 8.0);
    final setFontSize = (baseUnit * 2.8).clamp(10.0, 16.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 상단: 인터벌 타입 뱃지
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: badgePaddingH,
            vertical: badgePaddingV,
          ),
          decoration: BoxDecoration(
            color: intervalColor.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: intervalColor.withValues(alpha: 0.5),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _getIntervalIcon(intervalType),
                color: Colors.white,
                size: badgeIconSize,
              ),
              SizedBox(width: spacingSmall),
              Text(
                _getIntervalText(intervalType),
                style: TextStyle(
                  fontSize: badgeFontSize,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: spacingSmall),

        // 서브텍스트
        Text(
          _getIntervalSubtext(intervalType),
          style: TextStyle(
            fontSize: subtextFontSize,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.7),
            letterSpacing: 3,
          ),
        ),
        SizedBox(height: spacingMedium),

        // 동기부여 멘트 표시
        if (displayMessage != null)
          AnimatedOpacity(
            opacity: 1.0,
            duration: const Duration(milliseconds: 300),
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: spacingMedium),
              padding: EdgeInsets.symmetric(
                horizontal: badgePaddingH * 1.5,
                vertical: badgePaddingV * 1.2,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.8),
                    Colors.black.withValues(alpha: 0.6),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: intervalColor.withValues(alpha: 0.6),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: intervalColor.withValues(alpha: 0.3),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Text(
                displayMessage,
                style: GoogleFonts.doHyeon(
                  fontSize: (baseUnit * 5).clamp(18.0, 28.0),
                  fontWeight: FontWeight.w400,
                  color: Colors.white,
                  height: 1.4,
                  letterSpacing: 1.5,
                  shadows: [
                    Shadow(
                      color: intervalColor.withValues(alpha: 0.8),
                      blurRadius: 10,
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        SizedBox(height: spacingMedium),

        // 중앙: 카운트다운
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            final scale =
                state == TimerState.running && intervalType == IntervalType.work
                ? _pulseAnimation.value
                : 1.0;
            return Transform.scale(
              scale: scale,
              child: Container(
                width: timerSize,
                height: timerSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.5),
                  border: Border.all(color: intervalColor, width: strokeWidth),
                  boxShadow: [
                    BoxShadow(
                      color: intervalColor.withValues(alpha: 0.4),
                      blurRadius: 25,
                      spreadRadius: 3,
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // 원형 프로그레스
                    SizedBox(
                      width: progressSize,
                      height: progressSize,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: strokeWidth,
                        backgroundColor: Colors.white.withValues(alpha: 0.1),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          intervalColor,
                        ),
                      ),
                    ),
                    // 시간 표시
                    Text(
                      '$currentTime',
                      style: TextStyle(
                        fontSize: timerFontSize,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: intervalColor.withValues(alpha: 0.8),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        SizedBox(height: spacingMedium),

        // 운동 이름 + 순서 표시
        if (exerciseName != null)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: exercisePaddingH,
              vertical: exercisePaddingV,
            ),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 운동 순서 번호 뱃지
                if (timerProvider.exerciseCount > 0)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacingSmall,
                      vertical: spacingSmall * 0.5,
                    ),
                    margin: EdgeInsets.only(right: spacingSmall),
                    decoration: BoxDecoration(
                      color: intervalColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      intervalType == IntervalType.rest
                          ? '${((currentSet) % timerProvider.exerciseCount) + 1}'
                          : '${((currentSet - 1) % timerProvider.exerciseCount) + 1}',
                      style: TextStyle(
                        fontSize: exerciseFontSize * 0.9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                Icon(
                  Icons.fitness_center,
                  color: intervalColor,
                  size: exerciseIconSize,
                ),
                SizedBox(width: spacingSmall),
                Flexible(
                  child: Text(
                    intervalType == IntervalType.rest
                        ? '다음: $exerciseName'
                        : exerciseName,
                    style: TextStyle(
                      fontSize: exerciseFontSize,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        SizedBox(height: spacingMedium),

        // 세트 표시
        if (currentSet > 0)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ...List.generate(totalSets, (index) {
                final isCompleted = index < currentSet;
                final isCurrent = index == currentSet - 1;
                return Container(
                  width: isCurrent
                      ? setIndicatorWidth * 1.3
                      : setIndicatorWidth,
                  height: setIndicatorHeight,
                  margin: EdgeInsets.symmetric(horizontal: spacingSmall * 0.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(setIndicatorHeight / 2),
                    color: isCompleted
                        ? intervalColor
                        : Colors.white.withValues(alpha: 0.2),
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: intervalColor.withValues(alpha: 0.6),
                              blurRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                );
              }),
            ],
          ),
        SizedBox(height: spacingSmall),
        Text(
          'SET $currentSet / $totalSets',
          style: TextStyle(
            fontSize: setFontSize,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.7),
            letterSpacing: 2,
          ),
        ),
        SizedBox(height: spacingMedium),
        // 운동별 팁 표시
        _buildExerciseTip(
          exerciseName,
          intervalColor,
          baseUnit,
          spacingSmall,
        ),
      ],
    );
  }

  /// 운동별 팁 위젯
  Widget _buildExerciseTip(
    String? exerciseName,
    Color intervalColor,
    double baseUnit,
    double spacingSmall,
  ) {
    if (exerciseName == null) return const SizedBox.shrink();

    final tip = ExerciseAssets.getTipByName(exerciseName);
    if (tip == null) return const SizedBox.shrink();

    final tipFontSize = (baseUnit * 2.8).clamp(11.0, 16.0);
    final tipPaddingH = (baseUnit * 3).clamp(12.0, 20.0);
    final tipPaddingV = (baseUnit * 2).clamp(8.0, 14.0);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: tipPaddingH),
      padding: EdgeInsets.symmetric(
        horizontal: tipPaddingH,
        vertical: tipPaddingV,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: intervalColor.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            color: intervalColor.withValues(alpha: 0.8),
            size: tipFontSize * 1.3,
          ),
          SizedBox(width: spacingSmall),
          Flexible(
            child: Text(
              tip,
              style: TextStyle(
                fontSize: tipFontSize,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.9),
                height: 1.3,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(TimerProvider timerProvider) {
    // 반응형 크기 계산
    final screenSize = MediaQuery.of(context).size;
    final shortestSide = screenSize.shortestSide;
    final baseUnit = shortestSide / 100;

    final horizontalPadding = (baseUnit * 3).clamp(12.0, 24.0);
    final verticalPadding = (baseUnit * 2.5).clamp(8.0, 16.0);
    final closeButtonPadding = (baseUnit * 2.5).clamp(8.0, 14.0);
    final closeIconSize = (baseUnit * 4.5).clamp(18.0, 26.0);
    final timeIconSize = (baseUnit * 3.5).clamp(14.0, 22.0);
    final timeFontSize = (baseUnit * 2.8).clamp(11.0, 16.0);
    final timePaddingH = (baseUnit * 3).clamp(10.0, 20.0);
    final timePaddingV = (baseUnit * 2).clamp(6.0, 12.0);
    // final spacerWidth = closeButtonPadding * 2 + closeIconSize;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: _handleExit,
            child: Container(
              padding: EdgeInsets.all(closeButtonPadding),
              decoration: BoxDecoration(
                color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(closeButtonPadding),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Icon(
                Icons.close,
                color: AppColors.textSecondary,
                size: closeIconSize,
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: timePaddingH,
              vertical: timePaddingV,
            ),
            decoration: BoxDecoration(
              color: AppColors.cardDark,
              borderRadius: BorderRadius.circular(timePaddingV * 2),
              border: Border.all(color: AppColors.glassBorder),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.schedule,
                  color: AppColors.textMuted,
                  size: timeIconSize,
                ),
                SizedBox(width: baseUnit * 1.5),
                Text(
                  _formatTime(timerProvider.totalTime),
                  style: TextStyle(
                    fontSize: timeFontSize,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          // 사운드/진동 토글 버튼
          GestureDetector(
            onTap: () => timerProvider.toggleMute(),
            child: Container(
              padding: EdgeInsets.all(closeButtonPadding),
              decoration: BoxDecoration(
                color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(closeButtonPadding),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Icon(
                timerProvider.isMuted
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                color: timerProvider.isMuted
                    ? AppColors.textMuted
                    : AppColors.accentGreen,
                size: closeIconSize,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIntervalBadge(IntervalType type, Color color) {
    // 반응형 크기 계산
    final screenSize = MediaQuery.of(context).size;
    final shortestSide = screenSize.shortestSide;
    final baseUnit = shortestSide / 100;

    final paddingH = (baseUnit * 5).clamp(16.0, 30.0);
    final paddingV = (baseUnit * 2.8).clamp(10.0, 18.0);
    final iconSize = (baseUnit * 5).clamp(20.0, 32.0);
    final fontSize = (baseUnit * 4.5).clamp(16.0, 26.0);
    final subtextFontSize = (baseUnit * 2.5).clamp(10.0, 14.0);
    final spacing = (baseUnit * 2.5).clamp(8.0, 16.0);

    return Column(
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: paddingH,
            vertical: paddingV,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0.1)],
            ),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: color.withValues(alpha: 0.5)),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.3),
                blurRadius: 20,
                spreadRadius: 0,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_getIntervalIcon(type), color: color, size: iconSize),
              SizedBox(width: spacing),
              Text(
                _getIntervalText(type),
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: color,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: spacing * 0.5),
        Text(
          _getIntervalSubtext(type),
          style: TextStyle(
            fontSize: subtextFontSize,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
            letterSpacing: 3,
          ),
        ),
      ],
    );
  }

  Widget _buildMainTimer(
    int currentTime,
    double progress,
    Color color,
    TimerState state,
  ) {
    // 반응형 크기 계산
    final screenSize = MediaQuery.of(context).size;
    final shortestSide = screenSize.shortestSide;
    final isLandscape = screenSize.width > screenSize.height;

    // 타이머 크기 계산 (화면 크기에 비례)
    final timerSize = isLandscape
        ? (screenSize.height * 0.45).clamp(200.0, 350.0)
        : (shortestSide * 0.7).clamp(200.0, 350.0);
    final ringSize = timerSize * 0.93;
    final innerSize = timerSize * 0.77;
    final strokeWidth = (timerSize * 0.047).clamp(8.0, 16.0);
    final fontSize = (timerSize * 0.21).clamp(40.0, 72.0);

    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        final scale = state == TimerState.running ? _pulseAnimation.value : 1.0;
        return Transform.scale(
          scale: scale,
          child: SizedBox(
            width: timerSize,
            height: timerSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 외부 글로우 링
                AnimatedBuilder(
                  animation: _glowAnimation,
                  builder: (context, child) {
                    return Container(
                      width: timerSize,
                      height: timerSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: color.withOpacity(_glowAnimation.value),
                            blurRadius: 40,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                    );
                  },
                ),

                // 배경 링
                CustomPaint(
                  size: Size(ringSize, ringSize),
                  painter: TimerRingPainter(
                    progress: 1,
                    color: AppColors.surfaceDark,
                    strokeWidth: strokeWidth,
                  ),
                ),

                // 진행 링
                CustomPaint(
                  size: Size(ringSize, ringSize),
                  painter: TimerRingPainter(
                    progress: progress,
                    color: color,
                    strokeWidth: strokeWidth,
                    hasShadow: true,
                  ),
                ),

                // 내부 원
                Container(
                  width: innerSize,
                  height: innerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [AppColors.cardDark, AppColors.deepBlack],
                    ),
                    border: Border.all(color: AppColors.glassBorder, width: 1),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // 시간 표시
                      Text(
                        _formatTime(currentTime),
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w700,
                          color: color,
                          letterSpacing: -2,
                          height: 1,
                          shadows: [
                            Shadow(
                              color: color.withValues(alpha: 0.5),
                              blurRadius: 20,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSetIndicator(int currentSet, int totalSets, Color color) {
    // 반응형 크기 계산
    final screenSize = MediaQuery.of(context).size;
    final shortestSide = screenSize.shortestSide;
    final baseUnit = shortestSide / 100;

    final labelFontSize = (baseUnit * 2.5).clamp(10.0, 14.0);
    final indicatorWidth = (baseUnit * 5).clamp(18.0, 36.0);
    final indicatorHeight = (baseUnit * 1.6).clamp(6.0, 10.0);
    final indicatorMargin = (baseUnit * 0.6).clamp(2.0, 4.0);
    final countFontSize = (baseUnit * 3.5).clamp(14.0, 22.0);
    final spacing = (baseUnit * 2).clamp(6.0, 14.0);

    return Column(
      children: [
        Text(
          'SET',
          style: TextStyle(
            fontSize: labelFontSize,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
            letterSpacing: 3,
          ),
        ),
        SizedBox(height: spacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(totalSets, (index) {
            final isCompleted = index < currentSet;
            final isCurrent = index == currentSet - 1;
            return Container(
              width: isCurrent ? indicatorWidth * 1.3 : indicatorWidth,
              height: indicatorHeight,
              margin: EdgeInsets.symmetric(horizontal: indicatorMargin),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(indicatorHeight / 2),
                color: isCompleted ? color : AppColors.surfaceDark,
                boxShadow: isCurrent
                    ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)]
                    : null,
              ),
            );
          }),
        ),
        SizedBox(height: spacing * 1.5),
        Text(
          '$currentSet / $totalSets',
          style: TextStyle(
            fontSize: countFontSize,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildCompletionCard(
    BuildContext context,
    TimerProvider timerProvider,
  ) {
    // 반응형 크기 계산
    final screenSize = MediaQuery.of(context).size;
    final shortestSide = screenSize.shortestSide;
    final baseUnit = shortestSide / 100;

    final marginH = (baseUnit * 6).clamp(20.0, 40.0);
    final marginV = (baseUnit * 4).clamp(12.0, 24.0);
    final padding = (baseUnit * 5).clamp(16.0, 28.0);
    final iconContainerPadding = (baseUnit * 3).clamp(12.0, 20.0);
    final iconSize = (baseUnit * 8).clamp(28.0, 48.0);
    final titleFontSize = (baseUnit * 5).clamp(20.0, 30.0);
    final subtitleFontSize = (baseUnit * 3).clamp(12.0, 18.0);
    final spacing = (baseUnit * 3).clamp(10.0, 20.0);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: marginH, vertical: marginV),
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.accentGreen.withValues(alpha: 0.2),
            AppColors.accentGreen.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(padding),
        border: Border.all(color: AppColors.accentGreen.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.accentGreen.withValues(alpha: 0.2),
            blurRadius: 30,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(iconContainerPadding),
            decoration: BoxDecoration(
              color: AppColors.accentGreen.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.emoji_events_rounded,
              color: AppColors.accentGreen,
              size: iconSize,
            ),
          ),
          SizedBox(height: spacing),
          Text(
            '운동 완료!',
            style: TextStyle(
              fontSize: titleFontSize,
              fontWeight: FontWeight.w800,
              color: AppColors.accentGreen,
            ),
          ),
          SizedBox(height: spacing * 0.5),
          // 통계 의존 블록 — 저장이 다음 프레임에 일어나므로 Consumer 로 받는다
          Consumer<StatisticsProvider>(
            builder: (context, stats, _) {
              final message =
                  streakMessage(stats.currentStreak, stats.todaySessions.length);
              return Column(
                children: [
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: subtitleFontSize,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentGreen,
                    ),
                  ),
                  SizedBox(height: spacing),
                  _buildCompletionStats(timerProvider, baseUnit),
                  SizedBox(height: spacing),
                  _buildWeekDots(stats.weeklyStats, baseUnit),
                ],
              );
            },
          ),
          SizedBox(height: spacing * 1.5),
          // 완료 화면 광고
          const LargeBannerAdWidget(showLabel: false),
        ],
      ),
    );
  }

  /// 이번 세션 요약 3분할 (운동 시간 / 세트 / kcal).
  /// timerProvider.currentPreset 에서 직접 계산하므로 저장되는 값과 항상 일치한다.
  Widget _buildCompletionStats(TimerProvider timerProvider, double baseUnit) {
    final preset = timerProvider.currentPreset;
    final valueSize = (baseUnit * 4).clamp(16.0, 24.0);
    final labelSize = (baseUnit * 2.4).clamp(10.0, 14.0);
    final iconSize = (baseUnit * 3.5).clamp(14.0, 20.0);

    Widget cell(IconData icon, String value, String label) => Expanded(
          child: Column(
            children: [
              Icon(icon, color: AppColors.accentGreen, size: iconSize),
              SizedBox(height: baseUnit * 0.6),
              Text(
                value,
                style: TextStyle(
                  fontSize: valueSize,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: labelSize,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );

    return Row(
      children: [
        cell(Icons.schedule_rounded, _formatTime(preset.activeSeconds), '운동 시간'),
        cell(Icons.repeat_rounded, '${preset.sets}', '세트'),
        cell(
          Icons.local_fire_department_rounded,
          '${TabataPreset.estimateCalories(preset).round()}',
          'kcal',
        ),
      ],
    );
  }

  /// 이번 주 월~일 점 7개. 운동한 날은 채우고 오늘은 테두리로 강조한다.
  /// "하나만 더 채우면" 이라는 시각적 압력이 문구보다 강하다.
  Widget _buildWeekDots(Map<int, int> weeklyStats, double baseUnit) {
    const labels = ['월', '화', '수', '목', '금', '토', '일'];
    final dot = (baseUnit * 3.2).clamp(14.0, 22.0);
    final labelSize = (baseUnit * 2.2).clamp(9.0, 12.0);
    final todayWeekday = DateTime.now().weekday; // 1=월 … 7=일

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(7, (i) {
        final weekday = i + 1;
        final done = (weeklyStats[weekday] ?? 0) > 0;
        final isToday = weekday == todayWeekday;
        return Column(
          children: [
            Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done
                    ? AppColors.accentGreen
                    : Colors.white.withValues(alpha: 0.12),
                border: isToday
                    ? Border.all(color: AppColors.accentGreen, width: 2)
                    : null,
              ),
              child: done
                  ? Icon(Icons.check, size: dot * 0.6, color: Colors.black)
                  : null,
            ),
            SizedBox(height: baseUnit * 0.5),
            Text(
              labels[i],
              style: TextStyle(
                fontSize: labelSize,
                color: isToday
                    ? AppColors.accentGreen
                    : AppColors.textSecondary,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildControlButtons(TimerProvider timerProvider, TimerState state) {
    // 반응형 크기 계산
    final screenSize = MediaQuery.of(context).size;
    final shortestSide = screenSize.shortestSide;
    final baseUnit = shortestSide / 100;

    final horizontalPadding = (baseUnit * 6).clamp(16.0, 40.0);
    final buttonHeight = (baseUnit * 12).clamp(48.0, 72.0);
    final stopButtonSize = (baseUnit * 12).clamp(48.0, 72.0);
    final iconSize = (buttonHeight * 0.45).clamp(20.0, 34.0);
    final fontSize = (baseUnit * 3.5).clamp(14.0, 20.0);
    final spacing = (baseUnit * 3).clamp(10.0, 20.0);

    if (state == TimerState.initial ||
        state == TimerState.ready ||
        state == TimerState.finished) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 대기/완료 화면에서 큰 배너 광고 표시
          if (state != TimerState.finished)
            Padding(
              padding: EdgeInsets.only(bottom: spacing * 2),
              child: const LargeBannerAdWidget(),
            ),
          // 완료 화면: 다시 시작 + 종료 버튼
          if (state == TimerState.finished)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Row(
                children: [
                  // 종료 버튼
                  Expanded(
                    child: _buildGradientButton(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        timerProvider.resetTimer();
                        Navigator.of(context).pop();
                      },
                      icon: Icons.home_rounded,
                      label: '종료',
                      gradient: LinearGradient(
                        colors: [
                          Colors.grey.shade700,
                          Colors.grey.shade800,
                        ],
                      ),
                      glowColor: Colors.grey,
                      height: buttonHeight,
                      iconSize: iconSize,
                      fontSize: fontSize,
                    ),
                  ),
                  SizedBox(width: spacing),
                  // 다시 시작 버튼
                  Expanded(
                    child: _buildGradientButton(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        timerProvider.restartWorkout();
                      },
                      icon: Icons.replay_rounded,
                      label: '다시 시작',
                      gradient: AppGradients.greenGradient,
                      glowColor: AppColors.accentGreen,
                      height: buttonHeight,
                      iconSize: iconSize,
                      fontSize: fontSize,
                    ),
                  ),
                ],
              ),
            ),
          // 대기/준비 화면: 시작하기 버튼
          if (state != TimerState.finished)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: _buildGradientButton(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  timerProvider.startTimer();
                },
                icon: Icons.play_arrow_rounded,
                label: '시작하기',
                gradient: AppGradients.greenGradient,
                glowColor: AppColors.accentGreen,
                height: buttonHeight,
                iconSize: iconSize,
                fontSize: fontSize,
              ),
            ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Row(
        children: [
          // 메인 버튼 (일시정지/재개)
          Expanded(
            child: state == TimerState.running
                ? _buildGradientButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      timerProvider.pauseTimer();
                    },
                    icon: Icons.pause_rounded,
                    label: '일시정지',
                    gradient: LinearGradient(
                      colors: [
                        AppColors.accentOrange,
                        AppColors.accentOrange.withValues(alpha: 0.8),
                      ],
                    ),
                    glowColor: AppColors.accentOrange,
                    height: buttonHeight,
                    iconSize: iconSize,
                    fontSize: fontSize,
                  )
                : _buildGradientButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      timerProvider.resumeTimer();
                    },
                    icon: Icons.play_arrow_rounded,
                    label: '계속하기',
                    gradient: AppGradients.greenGradient,
                    glowColor: AppColors.accentGreen,
                    height: buttonHeight,
                    iconSize: iconSize,
                    fontSize: fontSize,
                  ),
          ),
          SizedBox(width: spacing),
          // 정지 버튼
          GestureDetector(
            onTap: () {
              HapticFeedback.heavyImpact();
              timerProvider.resetTimer();
            },
            child: Container(
              width: stopButtonSize,
              height: stopButtonSize,
              decoration: BoxDecoration(
                color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(stopButtonSize * 0.3),
                border: Border.all(
                  color: AppColors.advancedRed.withValues(alpha: 0.3),
                ),
              ),
              child: Icon(
                Icons.stop_rounded,
                color: AppColors.advancedRed,
                size: iconSize,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGradientButton({
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    required LinearGradient gradient,
    required Color glowColor,
    required double height,
    required double iconSize,
    required double fontSize,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(height * 0.3),
          boxShadow: [
            BoxShadow(
              color: glowColor.withValues(alpha: 0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: iconSize),
            SizedBox(width: iconSize * 0.35),
            Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 커스텀 타이머 링 페인터
