import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../shared/widgets/neo_badge.dart';
import '../../../shared/widgets/neo_button.dart';
import '../providers/onboarding_provider.dart';

/// Overlay tutorial interaktif (Spotlight + Dialog Box + Anak Panah penunjuk target)
class TutorialCoachOverlay extends ConsumerStatefulWidget {
  const TutorialCoachOverlay({super.key});

  @override
  ConsumerState<TutorialCoachOverlay> createState() => _TutorialCoachOverlayState();
}

class _TutorialCoachOverlayState extends ConsumerState<TutorialCoachOverlay> {
  Rect? _targetRect;
  int _lastMeasuredStep = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleMeasure();
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureCurrentTarget();
    });
  }

  void _measureCurrentTarget() {
    final onboarding = ref.read(onboardingProvider);
    if (onboarding.stage != OnboardingStage.tutorial) return;

    final steps = OnboardingNotifier.tutorialSteps;
    if (onboarding.stepIndex < 0 || onboarding.stepIndex >= steps.length) return;

    final keys = ref.read(tutorialKeysProvider);
    final key = steps[onboarding.stepIndex].targetKeyBuilder(keys);
    final targetCtx = key.currentContext;
    if (targetCtx == null) {
      if (_targetRect != null && mounted) {
        setState(() => _targetRect = null);
      }
      return;
    }

    final renderObj = targetCtx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return;

    final topLeft = renderObj.localToGlobal(Offset.zero);
    final rawRect = topLeft & renderObj.size;
    final padded = rawRect.inflate(4);

    if (mounted &&
        (_targetRect != padded || _lastMeasuredStep != onboarding.stepIndex)) {
      _lastMeasuredStep = onboarding.stepIndex;
      setState(() => _targetRect = padded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onboarding = ref.watch(onboardingProvider);
    if (onboarding.stage != OnboardingStage.tutorial) {
      return const SizedBox.shrink();
    }

    final steps = OnboardingNotifier.tutorialSteps;
    final step = steps[onboarding.stepIndex.clamp(0, steps.length - 1)];

    if (_lastMeasuredStep != onboarding.stepIndex) {
      _scheduleMeasure();
    }

    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final screenHeight = media.size.height;
    final topSafe = media.padding.top + 8;
    final bottomSafe = media.padding.bottom + 12;

    final targetRect = _targetRect;
    final hasRect = targetRect != null &&
        targetRect.width > 0 &&
        targetRect.height > 0;

    final double spaceAbove = hasRect
        ? (targetRect.top - topSafe).clamp(0.0, screenHeight)
        : 0.0;
    final double spaceBelow = hasRect
        ? (screenHeight - bottomSafe - targetRect.bottom).clamp(0.0, screenHeight)
        : 0.0;
    const double minComfortHeight = 255.0;

    // Pilih sisi yang punya ruang paling lega; jika kedua sisi sempit (target tinggi),
    // jangkarkan dialog aman ke bawah/atas layar tanpa memotong tombol.
    final bool placeBelow = hasRect ? spaceBelow >= spaceAbove : true;
    final bool fitsCleanlyOnChosenSide = hasRect &&
        (placeBelow ? spaceBelow >= minComfortHeight : spaceAbove >= minComfortHeight);

    final double dialogWidth = (screenWidth - 32).clamp(240.0, 420.0);
    final double dialogLeft = (screenWidth - dialogWidth) / 2;
    final double pointerX = hasRect
        ? (targetRect.center.dx - dialogLeft).clamp(24.0, dialogWidth - 24.0)
        : dialogWidth / 2;

    final borderCol = NeoColors.border(context);
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);

    final dialogCard = Material(
      color: Colors.transparent,
      child: SizedBox(
        width: dialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasRect && placeBelow && fitsCleanlyOnChosenSide)
              SizedBox(
                height: 14,
                child: CustomPaint(
                  painter: _ArrowPainter(
                    pointUp: true,
                    pointerX: pointerX,
                    fillColor: NeoColors.yellowAccent,
                    borderColor: NeoColors.black,
                  ),
                ),
              ),
            Container(
              decoration: BoxDecoration(
                color: NeoColors.surface(context),
                border: Border.all(color: borderCol, width: 4),
                boxShadow: NeoColors.hardShadow(offset: 8),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: NeoBadge(
                          text:
                              'LANGKAH ${onboarding.stepIndex + 1} / ${steps.length}',
                          backgroundColor: NeoColors.yellowAccent,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          AudioService().playClickSound();
                          ref.read(onboardingProvider.notifier).skipOnboarding();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Text(
                            'LEWATI',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                              color: mutedCol,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    step.title.toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      letterSpacing: 0.3,
                      color: textCol,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    step.description,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      height: 1.4,
                      color: mutedCol,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (onboarding.stepIndex > 0) ...[
                        Expanded(
                          child: NeoButton(
                            text: 'KEMBALI',
                            variant: NeoButtonVariant.outline,
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 8,
                            ),
                            onPressed: () => ref
                                .read(onboardingProvider.notifier)
                                .previousStep(),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: NeoButton(
                          text: onboarding.stepIndex + 1 >= steps.length
                              ? 'SELESAI'
                              : 'LANJUT',
                          variant: NeoButtonVariant.primary,
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 8,
                          ),
                          onPressed: () =>
                              ref.read(onboardingProvider.notifier).nextStep(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (hasRect && !placeBelow && fitsCleanlyOnChosenSide)
              SizedBox(
                height: 14,
                child: CustomPaint(
                  painter: _ArrowPainter(
                    pointUp: false,
                    pointerX: pointerX,
                    fillColor: NeoColors.surface(context),
                    borderColor: borderCol,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return Positioned.fill(
      child: Stack(
        children: [
          // Lapisan gelap dengan spotlight cutout di area target
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: CustomPaint(
                painter: _SpotlightPainter(targetRect: hasRect ? targetRect : null),
              ),
            ),
          ),
          if (!hasRect)
            Center(
              child: Padding(
                padding: EdgeInsets.only(top: topSafe, bottom: bottomSafe),
                child: SingleChildScrollView(child: dialogCard),
              ),
            )
          else if (!fitsCleanlyOnChosenSide)
            Positioned(
              left: dialogLeft,
              top: topSafe,
              bottom: bottomSafe,
              child: Align(
                alignment: placeBelow ? Alignment.bottomCenter : Alignment.topCenter,
                child: SingleChildScrollView(child: dialogCard),
              ),
            )
          else if (placeBelow)
            Positioned(
              left: dialogLeft,
              top: targetRect.bottom + 6,
              bottom: bottomSafe,
              child: Align(
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(child: dialogCard),
              ),
            )
          else
            Positioned(
              left: dialogLeft,
              top: topSafe,
              bottom: screenHeight - targetRect.top + 6,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SingleChildScrollView(child: dialogCard),
              ),
            ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? targetRect;

  const _SpotlightPainter({this.targetRect});

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final overlayPaint = Paint()..color = const Color(0xBA000000);

    if (targetRect == null) {
      canvas.drawRect(fullRect, overlayPaint);
      return;
    }

    final cutoutPath = Path.combine(
      PathOperation.difference,
      Path()..addRect(fullRect),
      Path()..addRect(targetRect!),
    );
    canvas.drawPath(cutoutPath, overlayPaint);

    // Bingkai sorotan Neobrutalism kuning di sekeliling target
    final highlightPaint = Paint()
      ..color = NeoColors.yellowAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawRect(targetRect!, highlightPaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect;
  }
}

class _ArrowPainter extends CustomPainter {
  final bool pointUp;
  final double pointerX;
  final Color fillColor;
  final Color borderColor;

  const _ArrowPainter({
    required this.pointUp,
    required this.pointerX,
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const halfWidth = 11.0;
    final path = Path();
    if (pointUp) {
      path.moveTo(pointerX - halfWidth, size.height);
      path.lineTo(pointerX, 0);
      path.lineTo(pointerX + halfWidth, size.height);
      path.close();
    } else {
      path.moveTo(pointerX - halfWidth, 0);
      path.lineTo(pointerX, size.height);
      path.lineTo(pointerX + halfWidth, 0);
      path.close();
    }

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter oldDelegate) {
    return oldDelegate.pointUp != pointUp ||
        oldDelegate.pointerX != pointerX ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}
