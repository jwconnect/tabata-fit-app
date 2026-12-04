import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/workout_session.dart';
import '../providers/timer_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/statistics_provider.dart';
import '../providers/workout_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/motion.dart';
import 'timer_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
          CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
        );

    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepBlack,
      body: Consumer<StatisticsProvider>(
        builder: (context, statsProvider, child) {
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // 프리미엄 헤더
              SliverToBoxAdapter(child: _buildPremiumHeader(statsProvider)),

              // 메인 콘텐츠
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // 빠른 시작 카드
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: _buildQuickStartCard(context),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // 오늘의 기록 섹션
                    _buildSectionTitle('오늘의 기록', Icons.today_rounded),
                    const SizedBox(height: 16),
                    _buildTodayStats(statsProvider),
                    const SizedBox(height: 28),

                    // 주간 목표
                    _buildSectionTitle('이번 주 활동', Icons.bar_chart_rounded),
                    const SizedBox(height: 16),
                    _buildWeeklyProgress(statsProvider),
                    const SizedBox(height: 24),

                    // 광고 배너 (작은 사이즈)
                    const Center(child: SmallBannerAdWidget()),
                    const SizedBox(height: 24),

                    // 최근 운동
                    _buildSectionTitle('최근 운동', Icons.history_rounded),
                    const SizedBox(height: 16),
                    if (statsProvider.sessions.isEmpty)
                      _buildEmptyState()
                    else
                      ...statsProvider.sessions.reversed
                          .take(3)
                          .toList()
                          .asMap()
                          .entries
                          .map(
                            (entry) => _buildSessionCard(
                              entry.value,
                              statsProvider,
                              entry.key,
                            ),
                          ),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPremiumHeader(StatisticsProvider statsProvider) {
    final streak = statsProvider.currentStreak;
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 20,
        left: 20,
        right: 20,
        bottom: 28,
      ),
      decoration: BoxDecoration(
        // 우상단에서 번지는 붉은 글로우 — 평평한 세로 그라데이션보다 깊이감이 있다.
        gradient: RadialGradient(
          center: const Alignment(1.1, -1.2),
          radius: 1.4,
          colors: [
            AppColors.primaryRed.withValues(alpha: 0.35),
            AppColors.deepBlack,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: AppGradients.primaryGradient,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: AppShadows.glow,
                ),
                child: const Icon(Icons.bolt, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Text(
                'TABATA FIT',
                style: GoogleFonts.doHyeon(
                  fontSize: 22,
                  color: AppColors.textPrimary,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            _getGreeting(),
            style: AppTextStyles.body1.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: '오늘도 '),
                TextSpan(
                  text: '힘차게',
                  style: TextStyle(
                    foreground: Paint()
                      ..shader = AppGradients.premiumRed.createShader(
                        const Rect.fromLTWH(0, 0, 110, 40),
                      ),
                  ),
                ),
                const TextSpan(text: '\n시작해볼까요?'),
              ],
            ),
            style: GoogleFonts.doHyeon(
              fontSize: 36,
              height: 1.15,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.accentOrange.withValues(alpha: 0.2),
                  AppColors.primaryRed.withValues(alpha: 0.2),
                ],
              ),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: AppColors.accentOrange.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FlickerIcon(
                  Icons.local_fire_department_rounded,
                  color: AppColors.accentOrange,
                ),
                const SizedBox(width: 6),
                Text(
                  streak > 0 ? '$streak일 연속 운동' : '오늘 첫 기록을 남겨보세요',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentOrange,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primaryRed, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickStartCard(BuildContext context) {
    return Semantics(
      button: true,
      label: '클래식 타바타 바로 시작',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryRed.withValues(alpha: 0.35),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              // 사진을 카드 전체에 깔고, 왼쪽에서 붉게 덮어 글자 대비를 확보한다.
              Positioned.fill(
                child: Image.asset(
                  'assets/images/programs/img_program_classic.png',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0.6, -0.7),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.45, 0.85],
                      colors: [
                        const Color(0xFFE8263A),
                        const Color(0xFFFF4757).withValues(alpha: 0.6),
                        const Color(0xFFFF4757).withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: Pressable(
                  onTap: () => _startQuickWorkout(context),
                  pressedScale: 0.98,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.bolt, color: Colors.white, size: 16),
                              SizedBox(width: 4),
                              Text(
                                '오늘의 추천',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          '클래식\n타바타',
                          style: GoogleFonts.doHyeon(
                            fontSize: 40,
                            height: 1.05,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            _buildQuickStartInfo(Icons.timer_rounded, '4분'),
                            _buildQuickStartInfo(
                              Icons.local_fire_department_rounded,
                              '~60kcal',
                            ),
                            _buildQuickStartInfo(Icons.repeat_rounded, '8세트'),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '20초 운동 · 10초 휴식',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ),
                            PulseRings(
                              size: 56,
                              child: Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.3,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: AppColors.primaryRed,
                                  size: 34,
                                ),
                              ),
                            ),
                          ],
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
    );
  }

  Widget _buildQuickStartInfo(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white, size: 17),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildTodayStats(StatisticsProvider statsProvider) {
    final todayWorkouts = statsProvider.todaySessions.length;
    final todayMinutes =
        statsProvider.todaySessions.fold<int>(
          0,
          (sum, s) => sum + s.duration,
        ) ~/
        60;
    final todayCalories = statsProvider.todaySessions
        .fold<double>(0.0, (sum, s) => sum + s.calories)
        .round();

    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            icon: Icons.task_alt_rounded,
            value: todayWorkouts,
            index: 0,
            label: '횟수',
            color: AppColors.primaryRed,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            icon: Icons.timer_rounded,
            value: todayMinutes,
            index: 1,
            label: '시간(분)',
            color: AppColors.accentCyan,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            icon: Icons.local_fire_department_rounded,
            value: todayCalories,
            index: 2,
            label: '칼로리',
            color: AppColors.accentOrange,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required int value,
    required String label,
    required Color color,
    required int index,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.22), AppColors.cardDark],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PopIn(
            delay: Duration(milliseconds: 150 * index),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 18),
            ),
          ),
          const SizedBox(height: 14),
          CountUp(
            value,
            style: GoogleFonts.doHyeon(
              fontSize: 32,
              height: 1.0,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyProgress(StatisticsProvider statsProvider) {
    final weeklyStats = statsProvider.weeklyStats;
    final days = ['월', '화', '수', '목', '금', '토', '일'];
    final today = DateTime.now().weekday - 1;
    final weekCount = statsProvider.thisWeekSessions.length;
    final weekMinutes = weeklyStats.values.fold<int>(0, (a, b) => a + b) ~/ 60;

    // 이번 주 최대 운동 시간 (분 단위)
    final maxMinutes = weeklyStats.values.isEmpty
        ? 1
        : weeklyStats.values.reduce((a, b) => a > b ? a : b) ~/ 60;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$weekMinutes',
                style: GoogleFonts.doHyeon(
                  fontSize: 32,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                '분',
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
              const Spacer(),
              Text(
                '$weekCount회 운동',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (index) {
              // weeklyStats는 1-7 (월-일) 형식의 int key 사용
              final dayKey = index + 1;
              final minutes = (weeklyStats[dayKey] ?? 0) ~/ 60;
              final isToday = index == today;
              final hasActivity = minutes > 0;
              final heightRatio = maxMinutes > 0 ? minutes / maxMinutes : 0.0;

              return Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 80,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0,
                            end: hasActivity ? (heightRatio * 60 + 20) : 8,
                          ),
                          duration: Duration(milliseconds: 500 + index * 70),
                          curve: Curves.easeOutBack,
                          builder: (_, h, child) =>
                              SizedBox(height: h.clamp(0, 80), child: child),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: hasActivity
                                  ? (isToday
                                        ? AppGradients.primaryGradient
                                        : AppGradients.cyanGradient)
                                  : null,
                              color: hasActivity ? null : AppColors.surfaceDark,
                              borderRadius: BorderRadius.circular(6),
                              boxShadow: hasActivity && isToday
                                  ? AppShadows.glowColor(AppColors.primaryRed)
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      days[index],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                        color: isToday
                            ? AppColors.primaryRed
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceDark,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.directions_run,
              size: 40,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '아직 운동 기록이 없어요',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '첫 운동을 시작해보세요!',
            style: TextStyle(fontSize: 14, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionCard(
    WorkoutSession session,
    StatisticsProvider statsProvider,
    int index,
  ) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 400 + (index * 100)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardDark,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: AppGradients.primaryGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.bolt_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.workoutName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${session.date.month}/${session.date.day} · ${statsProvider.formatDuration(session.duration)}',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primaryRed.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${session.sets}세트',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryRed,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return '좋은 아침이에요';
    if (hour < 18) return '좋은 오후예요';
    return '좋은 저녁이에요';
  }

  void _startQuickWorkout(BuildContext context) {
    // 예전에는 여기에 운동 8개를 따로 하드코딩해 두어, 같은 '클래식 타바타'인데
    // 운동 탭 상세 화면과 내용이 달랐다. 프로그램 정의를 그대로 참조한다.
    final workout = Provider.of<WorkoutProvider>(
      context,
      listen: false,
    ).getWorkoutById('tabata_classic');
    if (workout == null) return;

    final exercises = workout.instructions;
    final preset = workout.preset;
    Provider.of<TimerProvider>(context, listen: false).setTimerSettings(
      shuffleExercises: Provider.of<SettingsProvider>(
        context,
        listen: false,
      ).shuffleExercises,
      workTime: preset.workTime,
      restTime: preset.restTime,
      sets: preset.sets,
      prepareTime: preset.prepareTime,
      cooldownTime: preset.cooldownTime,
      firstExerciseName: exercises.first,
      workoutName: workout.name,
      exercises: exercises,
    );
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const TimerScreen()),
    );
  }
}
