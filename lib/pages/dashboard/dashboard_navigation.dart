import 'package:flutter/material.dart';

/// Exposes the dashboard PageView navigation to its child pages.
class DashboardNavigation extends InheritedWidget {
  const DashboardNavigation({
    super.key,
    required this.onSelectPage,
    required super.child,
  });

  final ValueChanged<int> onSelectPage;

  static DashboardNavigation? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DashboardNavigation>();

  @override
  bool updateShouldNotify(DashboardNavigation oldWidget) =>
      onSelectPage != oldWidget.onSelectPage;
}
