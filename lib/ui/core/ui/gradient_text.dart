import 'package:flutter/material.dart';

import '../themes/gradients.dart';

/// Headline text filled with a gradient. Use for headlines only; body and
/// label text stays solid for readability.
///
/// The gradient is the text's own paint, sized to the laid-out text, not a
/// ShaderMask: a mask draws the text into an offscreen layer, which on
/// every frame of a tab switch or page transition costs an extra GPU pass.
class GradientText extends StatelessWidget {
  const GradientText(
    this.text, {
    super.key,
    required this.style,
    this.gradient,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  final String text;
  final TextStyle? style;

  /// Defaults to the headline gradient.
  final Gradient? gradient;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final gradient = this.gradient ?? context.gradients.headline;
    final base = DefaultTextStyle.of(context).style.merge(style);
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // The text's size as Text will lay it out, so the gradient spans
        // the letters rather than the space around them.
        final painter = TextPainter(
          text: TextSpan(text: text, style: base),
          textDirection: direction,
          textAlign: textAlign ?? TextAlign.start,
          textScaler: scaler,
          maxLines: maxLines,
          ellipsis: overflow == TextOverflow.ellipsis ? '…' : null,
        )..layout(maxWidth: constraints.maxWidth);
        final bounds = Offset.zero & painter.size;
        painter.dispose();
        // The paint goes on an inner span: a style may not have both a
        // colour and a foreground, and the outer style keeps its colour.
        return Text.rich(
          TextSpan(
            text: text,
            style: TextStyle(
              foreground: Paint()..shader = gradient.createShader(bounds),
            ),
          ),
          style: style,
          maxLines: maxLines,
          overflow: overflow,
          textAlign: textAlign,
        );
      },
    );
  }
}
