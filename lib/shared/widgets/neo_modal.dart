import 'dart:ui';

import 'package:flutter/material.dart';
import '../../core/services/audio_service.dart';
import '../../core/theme/neo_colors.dart';

class NeoModal {
  NeoModal._();

  static Widget _buildDialogCard({
    required BuildContext dialogContext,
    required String title,
    required Widget child,
    required EdgeInsetsGeometry contentPadding,
  }) {
    final borderCol = NeoColors.border(dialogContext);
    final textCol = NeoColors.text(dialogContext);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        decoration: BoxDecoration(
          color: NeoColors.surface(dialogContext),
          border: Border.all(color: borderCol, width: 4.0),
          boxShadow: NeoColors.hardShadow(offset: 8.0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Neobrutalism
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              decoration: BoxDecoration(
                color: NeoColors.headerBg(dialogContext),
                border: Border(
                  bottom: BorderSide(color: borderCol, width: 4.0),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: TextStyle(
                        color: textCol,
                        fontWeight: FontWeight.w900,
                        fontSize: 16.0,
                        letterSpacing: 0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      AudioService().playClickSound();
                      Navigator.of(dialogContext).pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(4.0),
                      decoration: BoxDecoration(
                        color: NeoColors.dangerRedLight,
                        border: Border.all(color: NeoColors.black, width: 2.0),
                        boxShadow: NeoColors.hardShadow(offset: 2.0),
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 20,
                        color: NeoColors.black,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Konten Modal
            Flexible(
              child: SingleChildScrollView(
                padding: contentPadding,
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: textCol),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    required Widget child,
    bool barrierDismissible = true,
    bool blurBackground = false,
    double blurSigma = 6.0,
    EdgeInsetsGeometry contentPadding = const EdgeInsets.all(20.0),
  }) {
    AudioService().playClickSound();

    if (!blurBackground) {
      return showDialog<T>(
        context: context,
        barrierDismissible: barrierDismissible,
        barrierColor: const Color(0x99000000),
        builder: (BuildContext dialogContext) {
          return _buildDialogCard(
            dialogContext: dialogContext,
            title: title,
            child: child,
            contentPadding: contentPadding,
          );
        },
      );
    }

    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: const Color(0xAD000000),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (BuildContext dialogContext, _, __) {
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Center(
              child: _buildDialogCard(
                dialogContext: dialogContext,
                title: title,
                child: child,
                contentPadding: contentPadding,
              ),
            ),
          ],
        );
      },
      transitionBuilder: (context, animation, _, dialogChild) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: dialogChild,
          ),
        );
      },
    );
  }
}
