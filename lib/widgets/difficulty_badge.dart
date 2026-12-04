import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import 'motion.dart';

/// 난이도 → (한글 라벨, 색, 강도 1~3). 알 수 없는 값은 강도 0.
({String label, Color color, int level}) difficultyInfo(String difficulty) {
  switch (difficulty) {
    case 'BEGINNER':
      return (label: '초보자', color: AppColors.beginnerGreen, level: 1);
    case 'INTERMEDIATE':
      return (label: '중급자', color: AppColors.intermediateOrange, level: 2);
    case 'ADVANCED':
      return (label: '고급자', color: AppColors.advancedRed, level: 3);
    default:
      return (label: difficulty, color: Colors.white, level: 0);
  }
}

/// 신호 세기처럼 높아지는 막대 3개. 켜진 칸 수가 난이도다.
/// 처음 그려질 때 막대가 차례로 솟아오른다.
class IntensityBars extends StatelessWidget {
  final int level;
  final Color color;
  final double height;
  final Color? offColor;

  const IntensityBars({
    super.key,
    required this.level,
    required this.color,
    this.height = 14,
    this.offColor,
  });

  @override
  Widget build(BuildContext context) {
    final barWidth = height * 0.28;
    final still = reduceMotion(context);
    return SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) SizedBox(width: barWidth * 0.6),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : 0, end: 1),
              duration: Duration(milliseconds: 450 + i * 120),
              curve: Curves.easeOutBack,
              builder: (_, t, _) => Container(
                width: barWidth,
                height: height * (0.45 + 0.275 * i) * t.clamp(0.0, 1.2),
                decoration: BoxDecoration(
                  color: i < level
                      ? color
                      : (offColor ?? color.withValues(alpha: 0.25)),
                  borderRadius: BorderRadius.circular(barWidth),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 사진 위에 올리는 난이도 배지: 강도 막대 + 라벨, 테두리가 은은하게 숨 쉰다.
class DifficultyBadge extends StatefulWidget {
  final String difficulty;
  final bool large;

  const DifficultyBadge(this.difficulty, {super.key, this.large = false});

  @override
  State<DifficultyBadge> createState() => _DifficultyBadgeState();
}

class _DifficultyBadgeState extends State<DifficultyBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduceMotion(context) ? _c.stop() : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = difficultyInfo(widget.difficulty);
    final large = widget.large;
    return Semantics(
      label: '난이도 ${info.label}',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = Curves.easeInOut.transform(_c.value);
          return Container(
            padding: EdgeInsets.symmetric(
              horizontal: large ? 16 : 12,
              vertical: large ? 10 : 7,
            ),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: info.color.withValues(alpha: 0.45 + 0.4 * t),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: info.color.withValues(alpha: 0.15 + 0.3 * t),
                  blurRadius: 10 + 8 * t,
                ),
              ],
            ),
            child: child,
          );
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (info.level > 0) ...[
              IntensityBars(
                level: info.level,
                color: info.color,
                height: large ? 18 : 14,
              ),
              SizedBox(width: large ? 10 : 8),
            ],
            Text(
              info.label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: large ? 15 : 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
