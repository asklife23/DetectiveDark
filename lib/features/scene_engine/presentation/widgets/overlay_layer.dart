import 'package:detective_dark/core/content/content_text_scope.dart';
import 'package:detective_dark/core/widgets/overlay_text.dart';
import 'package:detective_dark/features/scene_engine/domain/entities/scene_visual.dart';
import 'package:flutter/widgets.dart';

/// Draws the overlays of a visual: text and numbers that are not part of
/// the image (ADR 0011), placed with the same normalized coordinates as the
/// image itself.
class OverlayLayer extends StatelessWidget {
  const OverlayLayer({required this.overlays, super.key});

  final List<VisualOverlay> overlays;

  @override
  Widget build(BuildContext context) {
    if (overlays.isEmpty) return const SizedBox.expand();
    final texts = context.storyTexts;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Stack(
          children: [
            for (final overlay in overlays)
              Positioned(
                left: overlay.rect.x * size.width,
                top: overlay.rect.y * size.height,
                width: overlay.rect.width * size.width,
                height: overlay.rect.height * size.height,
                child: switch (overlay) {
                  TextOverlay(:final textKey, :final style, :final rotation) =>
                    OverlayText(
                      texts.text(textKey),
                      style: style,
                      rotation: rotation,
                    ),
                },
              ),
          ],
        );
      },
    );
  }
}
