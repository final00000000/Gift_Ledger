import 'package:flutter/material.dart';

class DashboardFab extends StatelessWidget {
  const DashboardFab({
    super.key,
    required this.bottomPadding,
    required this.onPressed,
  });

  final double bottomPadding;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    final fabBottom = 64.0 + (bottomPadding > 12 ? bottomPadding : 12.0) + 16.0;

    return Positioned(
      right: 16,
      bottom: fabBottom,
      child: FloatingActionButton(
        onPressed: onPressed,
        child: const Icon(Icons.add),
      ),
    );
  }
}
