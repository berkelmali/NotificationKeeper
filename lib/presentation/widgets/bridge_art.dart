import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';

/// How far two phones have come in finding each other.
enum BridgeLight {
  /// This phone shows its code: light goes out to the other one, again and again.
  calling(left: 1, flow: 1),

  /// Both are there, and look for each other.
  finding(left: 1, right: 1, flow: 1),

  /// The owner compares the numbers. The bridge stays dark: lit, it would say
  /// that all is well before anybody has looked.
  comparing(left: 1, right: 1),

  /// This phone said yes, and waits half way for the other.
  confirmed(left: 1, reach: .5),

  joined(left: 1, right: 1, reach: 1);

  const BridgeLight({this.left = 0, this.right = 0, this.reach = 0, this.flow = 0});

  /// The phones, dark (0) to lit (1).
  final double left;
  final double right;

  /// The part of the bridge that is lit for good, from the left.
  final double reach;

  /// How bright the light is that runs across.
  final double flow;
}

/// Two phones with a bridge between them, lit as far as the pairing has come.
///
/// The picture is there twice, dark and lit, and the lit one shows where the
/// light is. Decoration only: what it says, the text below it says too.
class BridgeArt extends StatefulWidget {
  static const asset = 'assets/art/bridge.webp';
  static const litAsset = 'assets/art/bridge_lit.webp';

  /// Width to height, as tools/art/pack.py cuts it.
  static const aspect = 5 / 3;

  final BridgeLight light;
  final double width;

  const BridgeArt({super.key, required this.light, required this.width});

  /// Read ahead of time, so that the picture is there together with the code.
  static void prepare(BuildContext context) {
    for (final asset in [BridgeArt.asset, litAsset]) {
      precacheImage(AssetImage(asset), context);
    }
  }

  /// Where the bridge begins and ends in the picture, and how softly.
  static const _near = .31;
  static const _far = 1 - _near;
  static const _edge = .025;

  /// How bright the picture is at [x] (0 to 1, from the left). [run] is how far
  /// the running light is in its round; the last part of that is a rest.
  static double litAt(
    double x, {
    required double left,
    required double right,
    required double reach,
    required double flow,
    required double run,
  }) {
    final onLeft = ((_near - x) / _edge).clamp(0.0, 1.0);
    final onRight = ((x - _far) / _edge).clamp(0.0, 1.0);
    final along = ((x - _near) / (_far - _near)).clamp(0.0, 1.0);
    final front = lerpDouble(-.35, 1.7, Curves.easeInOut.transform((run / .75).clamp(0.0, 1.0)))!;
    double passing(double at, double width) => flow * (1 - (front - at).abs() / width).clamp(0.0, 1.0);

    final steady = ((reach * 1.1 - along) / .1).clamp(0.0, 1.0);
    return left * onLeft +
        math.max(steady, passing(along, .35)) * (1 - onLeft - onRight) +
        // The other phone answers for a moment when the light gets there.
        math.max(right, passing(1.3, .35)) * onRight;
  }

  @override
  State<BridgeArt> createState() => _BridgeArtState();
}

class _BridgeArtState extends State<BridgeArt> with TickerProviderStateMixin {
  static const _samples = 48;
  static final _stops = [for (var i = 0; i <= _samples; i++) i / _samples];

  /// From one light to the next.
  late final _change = AnimationController(vsync: this, duration: const Duration(milliseconds: 700), value: 1);

  /// The light that runs across.
  late final _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  late (double, double, double, double) _from = _values(widget.light);

  static (double, double, double, double) _values(BridgeLight light) =>
      (light.left, light.right, light.reach, light.flow);

  (double, double, double, double) get _now {
    final t = Curves.easeOutCubic.transform(_change.value);
    final to = _values(widget.light);
    return (
      lerpDouble(_from.$1, to.$1, t)!,
      lerpDouble(_from.$2, to.$2, t)!,
      lerpDouble(_from.$3, to.$3, t)!,
      lerpDouble(_from.$4, to.$4, t)!,
    );
  }

  @override
  void initState() {
    super.initState();
    _change.addStatusListener((status) {
      if (status.isCompleted && widget.light.flow == 0) _run.reset();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(BridgeArt old) {
    super.didUpdateWidget(old);
    if (old.light == widget.light) return;
    final t = Curves.easeOutCubic.transform(_change.value);
    final was = _values(old.light);
    _from = (
      lerpDouble(_from.$1, was.$1, t)!,
      lerpDouble(_from.$2, was.$2, t)!,
      lerpDouble(_from.$3, was.$3, t)!,
      lerpDouble(_from.$4, was.$4, t)!,
    );
    _change.value = 0;
    _follow();
  }

  void _follow() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _change.value = 1;
      _run.reset();
      return;
    }
    if (!_change.isCompleted) _change.forward();
    if (widget.light.flow > 0 && !_run.isAnimating) _run.repeat();
  }

  @override
  void dispose() {
    _change.dispose();
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.width / BridgeArt.aspect;
    Widget picture(String asset) => Image.asset(
          asset,
          width: widget.width,
          height: height,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        );

    return RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        height: height,
        child: Stack(
          children: [
            picture(BridgeArt.asset),
            AnimatedBuilder(
              animation: Listenable.merge([_change, _run]),
              builder: (_, child) {
                final (left, right, reach, flow) = _now;
                return ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: LinearGradient(
                    stops: _stops,
                    colors: [
                      for (final x in _stops)
                        Colors.white.withValues(
                          alpha: BridgeArt.litAt(x, left: left, right: right, reach: reach, flow: flow, run: _run.value),
                        ),
                    ],
                  ).createShader,
                  child: child,
                );
              },
              child: picture(BridgeArt.litAsset),
            ),
          ],
        ),
      ),
    );
  }
}
