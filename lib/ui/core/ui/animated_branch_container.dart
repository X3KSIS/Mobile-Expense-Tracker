import 'package:flutter/material.dart';

import '../themes/motion.dart';
import '../themes/colors.dart';

/// Holds the main tabs' navigators and fades through between them (old
/// tab out, then new tab in with a slight upward slide) instead of
/// switching instantly.
///
/// Every branch stays mounted so its state survives tab switches. The tab
/// being left stays visible only until its fade-out ends, then goes
/// offstage (no painting, no tickers, no hit testing).
///
/// The fade is drawn as a cover in the background colour whose opacity
/// changes, not as opacity on the whole tab. Behind a tab is only that
/// background, so the two look the same, but fading a whole screen makes
/// the GPU draw it into an offscreen texture every frame (enough to drop
/// frames on a 120 Hz phone), while a see-through cover is one rectangle.
class AnimatedBranchContainer extends StatefulWidget {
  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  static const Duration duration = Duration(milliseconds: 340);

  @override
  State<AnimatedBranchContainer> createState() =>
      _AnimatedBranchContainerState();
}

class _AnimatedBranchContainerState extends State<AnimatedBranchContainer> {
  /// Branches that are fading out.
  final Set<int> _leaving = {};

  @override
  void didUpdateWidget(covariant AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _leaving
        ..add(oldWidget.currentIndex)
        ..remove(widget.currentIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [for (var i = 0; i < widget.children.length; i++) _branch(i)],
    );
  }

  Widget _branch(int index) {
    final active = index == widget.currentIndex;
    final visible = active || _leaving.contains(index);
    return Positioned.fill(
      child: Offstage(
        offstage: !visible,
        child: TickerMode(
          enabled: visible,
          child: IgnorePointer(
            ignoring: !active,
            child: _FadeCover(
              shown: active,
              onHidden: () {
                if (mounted) setState(() => _leaving.remove(index));
              },
              child: AnimatedSlide(
                offset: active ? Offset.zero : const Offset(0, 0.015),
                duration: AnimatedBranchContainer.duration,
                curve: AppMotion.enter,
                child: widget.children[index],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows [child] fully when [shown], else covers it in the background
/// colour, animating between the two with the fade-through curves.
class _FadeCover extends StatelessWidget {
  const _FadeCover({
    required this.shown,
    required this.onHidden,
    required this.child,
  });

  final bool shown;
  final VoidCallback onHidden;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: shown ? 1 : 0),
      duration: AnimatedBranchContainer.duration,
      curve: shown ? AppMotion.fadeThroughIn : AppMotion.fadeThroughOutForward,
      onEnd: () {
        if (!shown) onHidden();
      },
      child: child,
      // The tab stays the first child throughout, so adding and removing
      // the cover never rebuilds it.
      builder: (context, visibility, child) => Stack(
        fit: StackFit.passthrough,
        children: [
          // Fully covered, the tab is not painted at all (an opacity of
          // exactly 0 or 1 never needs an offscreen layer).
          Opacity(opacity: visibility > 0 ? 1 : 0, child: child),
          if (visibility > 0 && visibility < 1)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: context.colors.background.withValues(
                    alpha: 1 - visibility,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
