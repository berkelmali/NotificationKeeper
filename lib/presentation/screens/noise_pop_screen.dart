import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../../data/repositories/notification_repository.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../theme/app_colors.dart';
import '../widgets/animated_counter.dart';
import '../widgets/app_icon_widget.dart';

/// Pop the noise: the noisiest apps float around as bubbles sized by how many
/// notifications they sent, and tapping one bursts it. At the end it says who
/// was loudest and offers the one thing that really turns an app down -
/// Android's own notification settings for it.
///
/// With reduced motion the bubbles sit still in a grid and simply disappear.
class NoisePopScreen extends StatefulWidget {
  /// Package name to notification count, noisiest first (see [pick]).
  final List<MapEntry<String, int>> apps;

  /// Fixes where the bubbles start and how they drift (for tests).
  final int? seed;

  final NotificationRepository? repository;

  const NoisePopScreen({super.key, required this.apps, this.seed, this.repository});

  static const int maxBubbles = 8;

  static Future<void> open(BuildContext context, Map<String, int> appCounts) {
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoisePopScreen(apps: pick(appCounts))));
  }

  /// The bubbles to play with: apps that sent anything, loudest first, at most
  /// [max] of them.
  static List<MapEntry<String, int>> pick(Map<String, int> counts, {int max = maxBubbles}) {
    final sorted = counts.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(max).toList();
  }

  /// Bubble radius: the loudest app gets [max], and the area grows with the
  /// count, so twice the notifications is not twice as wide.
  static double radiusFor(int count, int maxCount, {double min = 34, double max = 68}) {
    if (maxCount <= 0) return min;
    return min + (max - min) * math.sqrt(count.clamp(0, maxCount) / maxCount);
  }

  @override
  State<NoisePopScreen> createState() => _NoisePopScreenState();
}

class _Bubble {
  final String packageName;
  final int count;
  final double radius;
  final Color color;
  Offset position = Offset.zero;
  Offset velocity = Offset.zero;
  double phase;

  /// Below zero while alive; 0 to 1 while bursting.
  double burst = -1;

  _Bubble(this.packageName, this.count, this.radius, this.color, this.phase);

  bool get alive => burst < 0;
}

class _Particle {
  Offset position;
  Offset velocity;
  final Color color;
  final double size;
  double life = 0;

  _Particle(this.position, this.velocity, this.color, this.size);
}

class _Floater {
  final Offset origin;
  final String text;
  final Color color;
  double life = 0;

  _Floater(this.origin, this.text, this.color);
}

class _NoisePopScreenState extends State<NoisePopScreen> with SingleTickerProviderStateMixin {
  late final math.Random _random = math.Random(widget.seed);
  late final NotificationRepository _repository = widget.repository ?? NotificationRepository();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  final List<_Bubble> _bubbles = [];
  final List<_Particle> _particles = [];
  final List<_Floater> _floaters = [];
  Size? _arena;
  int _popped = 0;

  bool get _motion => !MediaQuery.of(context).disableAnimations;
  bool get _allPopped => _bubbles.isNotEmpty && _bubbles.every((b) => !b.alive);
  MapEntry<String, int>? get _loudest => widget.apps.isEmpty ? null : widget.apps.first;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _reset();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _reset() {
    final maxCount = widget.apps.isEmpty ? 0 : widget.apps.first.value;
    _bubbles
      ..clear()
      ..addAll([
        for (final app in widget.apps)
          _Bubble(
            app.key,
            app.value,
            NoisePopScreen.radiusFor(app.value, maxCount),
            AppColors.colorForPackage(app.key),
            _random.nextDouble() * math.pi * 2,
          ),
      ]);
    _particles.clear();
    _floaters.clear();
    _popped = 0;
    _arena = null; // placed again on the next layout
  }

  /// Puts the bubbles somewhere in [size]: drifting and not overlapping, or -
  /// with reduced motion - still, in a grid.
  void _place(Size size) {
    _arena = size;
    if (!_motion) {
      final columns = size.width > 520 ? 4 : 2;
      final rows = (_bubbles.length / columns).ceil().clamp(1, 99);
      final cellW = size.width / columns;
      final cellH = math.min(cellW, size.height / rows);
      // Centred as a block, so a few bubbles do not hang at the top of an
      // empty screen; a last, shorter row is centred too.
      final top = (size.height - rows * cellH) / 2;
      for (var i = 0; i < _bubbles.length; i++) {
        final row = i ~/ columns;
        final inRow = math.min(columns, _bubbles.length - row * columns);
        final left = (size.width - inRow * cellW) / 2;
        _bubbles[i].position = Offset(left + cellW * (i % columns + 0.5), top + cellH * (row + 0.5));
        _bubbles[i].velocity = Offset.zero;
      }
      return;
    }
    final placed = <_Bubble>[];
    for (final bubble in _bubbles) {
      final r = bubble.radius;
      var spot = Offset(size.width / 2, size.height / 2);
      for (var attempt = 0; attempt < 80; attempt++) {
        final candidate = Offset(
          r + _random.nextDouble() * math.max(1, size.width - 2 * r),
          r + _random.nextDouble() * math.max(1, size.height - 2 * r),
        );
        spot = candidate;
        if (placed.every((o) => (o.position - candidate).distance > o.radius + r + 6)) break;
      }
      bubble.position = spot;
      final angle = _random.nextDouble() * math.pi * 2;
      final speed = 28 + _random.nextDouble() * 34;
      bubble.velocity = Offset(math.cos(angle), math.sin(angle)) * speed;
      placed.add(bubble);
    }
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  /// The arena changed size mid-game (the summary slid in, or the phone
  /// turned): keep every bubble where it is, just inside the new edges.
  void _fit(Size size) {
    _arena = size;
    for (final b in _bubbles) {
      b.position = Offset(
        b.position.dx.clamp(b.radius, math.max(b.radius, size.width - b.radius)),
        b.position.dy.clamp(b.radius, math.max(b.radius, size.height - b.radius)),
      );
    }
  }

  void _tick(Duration elapsed) {
    final arena = _arena;
    if (arena == null) return;
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;

    final alive = _bubbles.where((b) => b.alive).toList();
    for (final b in alive) {
      b.phase += dt;
      var p = b.position + b.velocity * dt;
      var v = b.velocity;
      if (p.dx < b.radius) {
        p = Offset(b.radius, p.dy);
        v = Offset(v.dx.abs(), v.dy);
      } else if (p.dx > arena.width - b.radius) {
        p = Offset(arena.width - b.radius, p.dy);
        v = Offset(-v.dx.abs(), v.dy);
      }
      if (p.dy < b.radius) {
        p = Offset(p.dx, b.radius);
        v = Offset(v.dx, v.dy.abs());
      } else if (p.dy > arena.height - b.radius) {
        p = Offset(p.dx, arena.height - b.radius);
        v = Offset(v.dx, -v.dy.abs());
      }
      b.position = p;
      b.velocity = v;
    }
    // Bubbles bounce off each other: push apart, swap the speed along the hit.
    for (var i = 0; i < alive.length; i++) {
      for (var j = i + 1; j < alive.length; j++) {
        final a = alive[i];
        final b = alive[j];
        final d = b.position - a.position;
        final dist = d.distance;
        final minDist = a.radius + b.radius;
        if (dist <= 0 || dist >= minDist) continue;
        final n = d / dist;
        final push = n * ((minDist - dist) / 2);
        a.position -= push;
        b.position += push;
        final closing = (b.velocity.dx - a.velocity.dx) * n.dx + (b.velocity.dy - a.velocity.dy) * n.dy;
        if (closing < 0) {
          a.velocity += n * closing;
          b.velocity -= n * closing;
        }
      }
    }
    for (final b in _bubbles) {
      if (!b.alive && b.burst < 1) b.burst = math.min(1, b.burst + dt / 0.18);
    }
    for (final particle in _particles) {
      particle.position += particle.velocity * dt;
      particle.velocity = Offset(particle.velocity.dx * 0.985, particle.velocity.dy + 620 * dt);
      particle.life += dt / 0.75;
    }
    _particles.removeWhere((p) => p.life >= 1);
    for (final f in _floaters) {
      f.life += dt / 0.9;
    }
    _floaters.removeWhere((f) => f.life >= 1);

    // Nothing left moving: stop asking for frames.
    if (alive.isEmpty && _particles.isEmpty && _floaters.isEmpty && _bubbles.every((b) => b.burst >= 1)) {
      _ticker.stop();
    }
    setState(() {});
  }

  void _pop(_Bubble bubble) {
    if (!bubble.alive) return;
    final last = _bubbles.where((b) => b.alive).length == 1;
    last ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
    setState(() {
      _popped += bubble.count;
      if (!_motion) {
        bubble.burst = 1;
        return;
      }
      bubble.burst = 0;
      final pieces = 14 + (bubble.radius / 6).round();
      for (var i = 0; i < pieces; i++) {
        final angle = (i / pieces) * math.pi * 2 + _random.nextDouble() * 0.4;
        final speed = 160 + _random.nextDouble() * 260;
        _particles.add(
          _Particle(
            bubble.position + Offset(math.cos(angle), math.sin(angle)) * bubble.radius * 0.6,
            Offset(math.cos(angle), math.sin(angle)) * speed,
            i.isEven ? bubble.color : Color.lerp(bubble.color, Colors.white, 0.5)!,
            3 + _random.nextDouble() * 4,
          ),
        );
      }
      _floaters.add(_Floater(bubble.position, '+${bubble.count}', bubble.color));
    });
    if (_motion && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _playAgain() {
    HapticFeedback.selectionClick();
    setState(_reset);
  }

  Future<void> _turnDown(String packageName) async {
    HapticFeedback.selectionClick();
    await _repository.openAppNotificationSettings(packageName);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(l10n.noisePopTitle)),
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark ? AppColors.darkGradient : null,
          color: isDark ? null : AppColors.backgroundLight,
        ),
        child: SafeArea(
          child: widget.apps.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      l10n.noisePopEmpty,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary, height: 1.5),
                    ),
                  ),
                )
              : Column(
                  children: [
                    const SizedBox(height: 8),
                    _Score(popped: _popped, hint: _popped == 0 ? l10n.noisePopHint : null),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final size = constraints.biggest;
                          if (_arena == null) {
                            _place(size);
                          } else if (_arena != size) {
                            _fit(size);
                          }
                          // Always the full arena: a Stack sized by its children would
                          // collapse as bubbles go, and take the hit area with it.
                          return Stack(
                            fit: StackFit.expand,
                            clipBehavior: Clip.none,
                            children: [
                              for (final bubble in _bubbles)
                                if (bubble.burst < 1) _buildBubble(context, bubble, l10n),
                              Positioned.fill(
                                child: IgnorePointer(child: CustomPaint(painter: _ParticlePainter(_particles))),
                              ),
                              for (final f in _floaters)
                                Positioned(
                                  left: f.origin.dx - 60,
                                  top: f.origin.dy - 20 - 70 * Curves.easeOut.transform(f.life),
                                  width: 120,
                                  child: IgnorePointer(
                                    child: Opacity(
                                      opacity: (1 - f.life).clamp(0.0, 1.0),
                                      child: Text(
                                        f.text,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          color: Color.lerp(f.color, Colors.white, 0.35),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: _motion ? const Duration(milliseconds: 350) : Duration.zero,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0, 0.25),
                            end: Offset.zero,
                          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
                          child: child,
                        ),
                      ),
                      child: _allPopped && _loudest != null
                          ? _Summary(
                              key: const ValueKey('summary'),
                              total: _popped,
                              loudest: _loudest!,
                              onTurnDown: () => _turnDown(_loudest!.key),
                              onPlayAgain: _playAgain,
                              onDone: () => Navigator.of(context).maybePop(),
                            )
                          : const SizedBox(key: ValueKey('playing'), height: 16),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildBubble(BuildContext context, _Bubble bubble, AppLocalizations l10n) {
    final r = bubble.radius;
    final wobble = _motion && bubble.alive ? 1 + 0.035 * math.sin(bubble.phase * 3.1) : 1.0;
    final t = bubble.alive ? 0.0 : bubble.burst;
    final label = context.appLabel(bubble.packageName);

    return Positioned(
      key: ValueKey('bubble-${bubble.packageName}'),
      left: bubble.position.dx - r,
      top: bubble.position.dy - r,
      width: r * 2,
      height: r * 2,
      child: Opacity(
        opacity: 1 - t,
        child: Transform.scale(
          scale: wobble * (1 + 0.35 * t),
          child: Semantics(
            button: true,
            label: l10n.noisePopBubbleLabel(label, bubble.count),
            excludeSemantics: true,
            onTap: () => _pop(bubble),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _pop(bubble),
              child: _BubbleFace(bubble: bubble, label: label),
            ),
          ),
        ),
      ),
    );
  }
}

class _BubbleFace extends StatelessWidget {
  final _Bubble bubble;
  final String label;

  const _BubbleFace({required this.bubble, required this.label});

  @override
  Widget build(BuildContext context) {
    final r = bubble.radius;
    final color = bubble.color;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.95,
          colors: [Color.lerp(color, Colors.white, 0.45)!, color, Color.lerp(color, Colors.black, 0.3)!],
          stops: const [0, 0.55, 1],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Stack(
        children: [
          // The shine that makes it read as a bubble.
          Positioned(
            left: r * 0.42,
            top: r * 0.28,
            child: Container(
              width: r * 0.42,
              height: r * 0.24,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.32),
                borderRadius: BorderRadius.all(Radius.elliptical(r * 0.42, r * 0.24)),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIconWidget(packageName: bubble.packageName, appName: label, size: r * 0.72),
                SizedBox(height: r * 0.06),
                Text(
                  '${bubble.count}',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: (r * 0.3).clamp(11.0, 18.0),
                    fontFeatures: const [FontFeature.tabularFigures()],
                    shadows: const [Shadow(color: Colors.black38, blurRadius: 4)],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;

  _ParticlePainter(this.particles);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in particles) {
      paint.color = p.color.withValues(alpha: (1 - p.life).clamp(0.0, 1.0));
      canvas.drawCircle(p.position, p.size * (1 - p.life * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) => true;
}

class _Score extends StatelessWidget {
  final int popped;
  final String? hint;

  const _Score({required this.popped, this.hint});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      children: [
        AnimatedCounter(
          value: popped,
          duration: const Duration(milliseconds: 450),
          style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: AppColors.primaryStart),
        ),
        Text(
          hint ?? l10n.noisePopPopped(popped),
          style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  final int total;
  final MapEntry<String, int> loudest;
  final VoidCallback onTurnDown;
  final VoidCallback onPlayAgain;
  final VoidCallback onDone;

  const _Summary({
    super.key,
    required this.total,
    required this.loudest,
    required this.onTurnDown,
    required this.onPlayAgain,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final name = context.appLabel(loudest.key);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? AppColors.cardBorder : AppColors.cardBorderLight),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.noisePopDoneTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(l10n.noisePopDoneBody(total), textAlign: TextAlign.center),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIconWidget(packageName: loudest.key, appName: name, size: 28),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n.noisePopLoudest(name, loudest.value),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onTurnDown,
              icon: const Icon(Icons.notifications_paused_rounded),
              label: Text(l10n.noisePopTurnDown(name)),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryStart,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.noisePopTurnDownNote(name),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary, height: 1.4),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(onPressed: onPlayAgain, child: Text(l10n.noisePopAgain)),
              TextButton(onPressed: onDone, child: Text(l10n.noisePopDone)),
            ],
          ),
        ],
      ),
    );
  }
}
