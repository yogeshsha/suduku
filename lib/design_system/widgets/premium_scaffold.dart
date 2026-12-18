import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';
import 'aurora_background.dart';

/// Shared premium page frame: animated aurora background, transparent app bar,
/// safe-area handling and a centered max-width content column for responsive
/// layouts on phones, foldables and tablets.
class PremiumScaffold extends StatelessWidget {
  const PremiumScaffold({
    super.key,
    required this.title,
    required this.body,
    this.titleWidget,
    this.actions,
    this.leading,
    this.maxWidth,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.auroraIntensity = 1.0,
  });

  final String title;
  final Widget? titleWidget;
  final Widget body;
  final List<Widget>? actions;
  final Widget? leading;
  final double? maxWidth;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final double auroraIntensity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final contentWidth = maxWidth ?? AppBreakpoints.contentMaxWidth(context);
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
      child: AuroraBackground(
        intensity: auroraIntensity,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            leading: leading,
            title:
                titleWidget ??
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
            actions: actions,
          ),
          bottomNavigationBar: bottomNavigationBar,
          floatingActionButton: floatingActionButton,
          body: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(top: topInset),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: contentWidth),
                  child: body,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
