import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 시스템 '애니메이션 제거' 설정을 켠 사용자에게는 반복 모션을 멈춘다.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// 누르는 동안 살짝 눌려 들어가는 버튼. 레이아웃은 그대로 두고 scale 만 바꾼다.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double pressedScale;

  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.96,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1,
        duration: Duration(milliseconds: _down ? 90 : 220),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// 원형 버튼 뒤로 파동이 퍼져 나가는 '눌러보세요' 신호.
class PulseRings extends StatefulWidget {
  final Widget child;
  final Color color;
  final double size;

  const PulseRings({
    super.key,
    required this.child,
    required this.size,
    this.color = Colors.white,
  });

  @override
  State<PulseRings> createState() => _PulseRingsState();
}

class _PulseRingsState extends State<PulseRings>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduceMotion(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          for (final offset in const [0.0, 0.5])
            AnimatedBuilder(
              animation: _c,
              builder: (_, _) {
                final t = (_c.value + offset) % 1.0;
                return Transform.scale(
                  scale: 1 + t * 0.7,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.color.withValues(alpha: (1 - t) * 0.6),
                        width: 2,
                      ),
                    ),
                  ),
                );
              },
            ),
          widget.child,
        ],
      ),
    );
  }
}

/// 불꽃처럼 일렁이는 아이콘(스트릭 배지용).
class FlickerIcon extends StatefulWidget {
  final IconData icon;
  final Color color;
  final double size;

  const FlickerIcon(
    this.icon, {
    super.key,
    required this.color,
    this.size = 20,
  });

  @override
  State<FlickerIcon> createState() => _FlickerIconState();
}

class _FlickerIconState extends State<FlickerIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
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
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..scaleByDouble(1 - t * 0.06, 1 + t * 0.12, 1, 1)
            ..rotateZ((t - 0.5) * 0.12),
          child: child,
        );
      },
      child: Icon(
        widget.icon,
        color: widget.color,
        size: widget.size,
        shadows: [Shadow(color: widget.color, blurRadius: 10)],
      ),
    );
  }
}

/// 처음 보일 때 0 에서 목표값까지 숫자가 올라간다.
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;

  const CountUp(this.value, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: reduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('${v.round()}', style: style),
    );
  }
}

/// 화면에 들어올 때 아이콘이 톡 튀어나온다.
class PopIn extends StatelessWidget {
  final Widget child;
  final Duration delay;

  const PopIn({super.key, required this.child, this.delay = Duration.zero});

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    final total = delay + const Duration(milliseconds: 600);
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (_, t, child) {
        final local = ((t - start) / (1 - start)).clamp(0.0, 1.0);
        return Transform.scale(
          scale: Curves.elasticOut.transform(local),
          child: child,
        );
      },
      child: child,
    );
  }
}
