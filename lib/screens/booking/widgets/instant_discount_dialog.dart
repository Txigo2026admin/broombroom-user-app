import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Celebration popup shown when a user selects a car and opens the booking review page.
/// Displays a multi-burst crackers/confetti animation and a live 0 -> [savedAmount] counter.
class InstantDiscountDialog extends StatefulWidget {
  final int savedAmount;
  final int updatedFare;

  const InstantDiscountDialog({
    super.key,
    required this.savedAmount,
    required this.updatedFare,
  });

  static Future<void> show(
    BuildContext context, {
    required int savedAmount,
    required int updatedFare,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Instant Discount Applied',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        return InstantDiscountDialog(
          savedAmount: savedAmount,
          updatedFare: updatedFare,
        );
      },
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.82, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<InstantDiscountDialog> createState() => _InstantDiscountDialogState();
}

class _InstantDiscountDialogState extends State<InstantDiscountDialog>
    with TickerProviderStateMixin {
  late final AnimationController _confettiController;
  late final List<_ConfettiParticle> _particles;

  @override
  void initState() {
    super.initState();
    _particles = _generateParticles(170);
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..forward();
  }

  List<_ConfettiParticle> _generateParticles(int count) {
    final rng = math.Random(42);
    const colors = [
      Color(0xFFFF4D6D),
      Color(0xFFFFBE0B),
      Color(0xFF00BBF9),
      Color(0xFF06D6A0),
      Color(0xFF8338EC),
      Color(0xFFFF6B35),
      Color(0xFF2EC4B6),
      Color(0xFFF72585),
    ];

    return List.generate(count, (i) {
      // 4 staggered bursts so the cracker feels explosive and full.
      final int burstGroup = i % 4;
      final double startDelay =
          burstGroup == 0
              ? 0.0
              : (burstGroup == 1 ? 0.07 : (burstGroup == 2 ? 0.15 : 0.24));
      final double angle =
          -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 1.85;
      final double speed = 180 + rng.nextDouble() * 300;
      final double originXOffset =
          burstGroup == 0
              ? 0.0
              : (burstGroup == 1 ? -0.28 : (burstGroup == 2 ? 0.28 : 0.0));

      return _ConfettiParticle(
        color: colors[i % colors.length],
        shape: _ParticleShape.values[i % _ParticleShape.values.length],
        size: 5.5 + rng.nextDouble() * 7.0,
        angle: angle,
        speed: speed,
        gravity: 260 + rng.nextDouble() * 160,
        spinSpeed: (rng.nextDouble() - 0.5) * 16,
        wobbleFreq: 3 + rng.nextDouble() * 5,
        wobbleAmp: 12 + rng.nextDouble() * 20,
        startDelay: startDelay,
        originXOffset: originXOffset,
      );
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat('#,##,##0', 'en_IN');
    final formattedFare = formatter.format(widget.updatedFare);

    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                // Main voucher card
                Container(
                  margin: const EdgeInsets.only(top: 30),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF7EE),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 40),
                      // Pill badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFC8E6C9)),
                        ),
                        child: Text(
                          'INSTANT DISCOUNT APPLIED',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: const Color(0xFF0E7C3A),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Live 0 -> savedAmount animated counter
                      TweenAnimationBuilder<int>(
                        tween: IntTween(begin: 0, end: widget.savedAmount),
                        duration: const Duration(milliseconds: 1100),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) {
                          return Text(
                            '₹${formatter.format(value)}',
                            style: GoogleFonts.outfit(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF0F1B2D),
                              height: 1.05,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'saved on this booking',
                        style: GoogleFonts.outfit(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0E7C3A),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Coupon dashed divider with side notches
                      SizedBox(
                        height: 14,
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: const BorderRadius.only(
                                  topRight: Radius.circular(8),
                                  bottomRight: Radius.circular(8),
                                ),
                              ),
                            ),
                            Expanded(
                              child: CustomPaint(
                                painter: _DashedLinePainter(
                                  color: const Color(0xFFA5D6A7),
                                ),
                              ),
                            ),
                            Container(
                              width: 8,
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(8),
                                  bottomLeft: Radius.circular(8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Updated fare row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Updated fare  ',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          Text(
                            '₹$formattedFare',
                            style: GoogleFonts.outfit(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F1B2D),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Okay button
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        child: SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0B7D3E),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Okay',
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Overlapping party popper icon circle (with pop pulse)
                Positioned(
                  top: 0,
                  child: AnimatedBuilder(
                    animation: _confettiController,
                    builder: (context, child) {
                      final v = _confettiController.value;
                      double scale = 1.0;
                      if (v < 0.16) {
                        final p = v / 0.16;
                        scale = 1.0 + 0.22 * math.sin(p * math.pi);
                      }
                      return Transform.scale(scale: scale, child: child);
                    },
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF7EE),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(5),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Text('🎉', style: TextStyle(fontSize: 30)),
                        ),
                      ),
                    ),
                  ),
                ),

                // Multi-burst confetti / crackers overlay
                Positioned.fill(
                  top: -90,
                  bottom: -60,
                  left: -40,
                  right: -40,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _confettiController,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: _ConfettiPainter(
                            progress: _confettiController.value,
                            particles: _particles,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _ParticleShape { rect, ribbon, circle, star }

class _ConfettiParticle {
  final Color color;
  final _ParticleShape shape;
  final double size;
  final double angle;
  final double speed;
  final double gravity;
  final double spinSpeed;
  final double wobbleFreq;
  final double wobbleAmp;
  final double startDelay;
  final double originXOffset;

  const _ConfettiParticle({
    required this.color,
    required this.shape,
    required this.size,
    required this.angle,
    required this.speed,
    required this.gravity,
    required this.spinSpeed,
    required this.wobbleFreq,
    required this.wobbleAmp,
    required this.startDelay,
    required this.originXOffset,
  });
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final List<_ConfettiParticle> particles;

  _ConfettiPainter({required this.progress, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final double originY = 122; // Center of the party popper badge
    final double originX = size.width * 0.5;

    // Quick blast ring expanding from the popper for extra "pop"
    final double ringProgress = (progress / 0.35).clamp(0.0, 1.0);
    if (ringProgress > 0 && ringProgress < 1.0) {
      final double radius = 20 + ringProgress * 140;
      final double opacity = (1.0 - ringProgress) * 0.5;
      canvas.drawCircle(
        Offset(originX, originY),
        radius,
        Paint()
          ..color = Colors.white.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1.0 - ringProgress) + 1,
      );
    }

    for (final p in particles) {
      if (progress < p.startDelay) continue;
      final double localProgress =
          ((progress - p.startDelay) / (1.0 - p.startDelay)).clamp(0.0, 1.0);
      final double t = localProgress * 2.2;

      final double px = size.width * (0.5 + p.originXOffset);
      final double vx = math.cos(p.angle) * p.speed;
      final double vy = math.sin(p.angle) * p.speed;

      final double x =
          px +
          vx * t +
          math.sin(t * p.wobbleFreq) * p.wobbleAmp * localProgress;
      final double y = originY + vy * t + 0.5 * p.gravity * t * t;

      final double opacity =
          localProgress < 0.75
              ? 1.0
              : (1.0 - ((localProgress - 0.75) / 0.25)).clamp(0.0, 1.0);
      if (opacity <= 0) continue;

      final paint =
          Paint()
            ..color = p.color.withValues(alpha: opacity)
            ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * p.spinSpeed);

      switch (p.shape) {
        case _ParticleShape.rect:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size,
                height: p.size * 0.55,
              ),
              const Radius.circular(1.5),
            ),
            paint,
          );
          break;
        case _ParticleShape.ribbon:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * 1.4,
                height: p.size * 0.38,
              ),
              const Radius.circular(2),
            ),
            paint,
          );
          break;
        case _ParticleShape.circle:
          canvas.drawCircle(Offset.zero, p.size * 0.42, paint);
          break;
        case _ParticleShape.star:
          final path = Path();
          final rOuter = p.size * 0.65;
          final rInner = p.size * 0.28;
          for (var i = 0; i < 8; i++) {
            final r = i.isEven ? rOuter : rInner;
            final a = (i * math.pi) / 4;
            final px = math.cos(a) * r;
            final py = math.sin(a) * r;
            if (i == 0) {
              path.moveTo(px, py);
            } else {
              path.lineTo(px, py);
            }
          }
          path.close();
          canvas.drawPath(path, paint);
          break;
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _DashedLinePainter extends CustomPainter {
  final Color color;
  _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1.3;
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    double startX = 4;
    final y = size.height / 2;
    while (startX < size.width - 4) {
      canvas.drawLine(
        Offset(startX, y),
        Offset((startX + dashWidth).clamp(0, size.width - 4), y),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
