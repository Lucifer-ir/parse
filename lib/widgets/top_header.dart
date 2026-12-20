import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../core/notification_state.dart';

class TopHeader extends StatefulWidget {
  const TopHeader({super.key});

  @override
  State<TopHeader> createState() => _TopHeaderState();
}

class _TopHeaderState extends State<TopHeader> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    lowerBound: 0.25,
    upperBound: 1,
  )..repeat(reverse: true);
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    ParseNotificationState.refresh();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => ParseNotificationState.refresh(),
    );
  }

  Future<void> _openNotifications() async {
    await Navigator.pushNamed(context, AppRoutes.notifications);
    if (mounted) ParseNotificationState.refresh();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Row(
            children: [
              Image.asset('assets/images/Parseh_Language_Academy-2.png', width: 82, height: 82, fit: BoxFit.contain),
              const Spacer(),
              _HeaderIcon(
                icon: Icons.person_outline,
                onTap: () => Navigator.pushNamed(context, AppRoutes.account),
              ),
              _HeaderIcon(
                icon: Icons.settings_outlined,
                onTap: () => Navigator.pushNamed(context, AppRoutes.settings),
              ),
              ValueListenableBuilder<int>(
                valueListenable: ParseNotificationState.unreadCount,
                builder: (context, count, _) => _HeaderIcon(
                  icon: Icons.notifications_none,
                  onTap: _openNotifications,
                  hasUnread: count > 0,
                  blink: _blink,
                  unreadCount: count,
                ),
              ),
            ],
          ),
        ),
      );
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.icon,
    required this.onTap,
    this.hasUnread = false,
    this.blink,
    this.unreadCount = 0,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool hasUnread;
  final Animation<double>? blink;
  final int unreadCount;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Material(
              color: const Color(0xFFE7ECEA).withValues(alpha: .86),
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Icon(icon, size: 21, color: const Color(0xFF183B33)),
                      if (hasUnread)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: FadeTransition(
                            opacity: blink ?? const AlwaysStoppedAnimation(1),
                            child: Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF303B),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 1.2),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x55FF303B),
                                    blurRadius: 5,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (hasUnread && unreadCount > 0)
                        Positioned(
                          left: 3,
                          top: 2,
                          child: Semantics(
                            label: '$unreadCount اعلان خوانده‌نشده',
                            child: const SizedBox(width: 1, height: 1),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
