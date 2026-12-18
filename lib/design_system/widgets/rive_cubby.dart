import 'package:flutter/material.dart';
import 'package:rive/rive.dart';

import '../tokens.dart';

/// Rive-backed interactive animation with an automatic graceful fallback.
///
/// Rive assets are loaded through [FileLoader] with the Flutter renderer so
/// they work consistently on Android and iOS. When native Rive cannot load
/// (widget tests, unsupported hosts, or a missing asset) [fallback] is shown
/// instead, keeping the UI functional and testable.
class RiveCubby extends StatefulWidget {
  const RiveCubby({
    super.key,
    required this.asset,
    required this.fallback,
    this.width,
    this.height,
    this.fit = Fit.contain,
    this.alignment = Alignment.center,
    this.interactive = true,
  });

  final String asset;
  final Widget fallback;
  final double? width;
  final double? height;
  final Fit fit;
  final Alignment alignment;
  final bool interactive;

  @override
  State<RiveCubby> createState() => _RiveCubbyState();
}

class _RiveCubbyState extends State<RiveCubby> {
  FileLoader? _loader;

  @override
  void initState() {
    super.initState();
    _createLoader();
  }

  @override
  void didUpdateWidget(covariant RiveCubby oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset) {
      _loader?.dispose();
      _loader = null;
      _createLoader();
    }
  }

  void _createLoader() {
    if (!MotionConfig.supportsRive) return;
    _loader = FileLoader.fromAsset(widget.asset, riveFactory: Factory.flutter);
  }

  @override
  void dispose() {
    _loader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loader = _loader;
    final fallback = SizedBox(
      width: widget.width,
      height: widget.height,
      child: widget.fallback,
    );
    if (loader == null) return fallback;

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: RiveWidgetBuilder(
        fileLoader: loader,
        builder: (context, state) => switch (state) {
          RiveLoaded() => RiveWidget(
            controller: state.controller,
            fit: widget.fit,
            alignment: widget.alignment,
            hitTestBehavior: widget.interactive
                ? RiveHitTestBehavior.opaque
                : RiveHitTestBehavior.translucent,
          ),
          RiveFailed() => fallback,
          RiveLoading() => fallback,
        },
      ),
    );
  }
}
