import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Shared unread count for the dashboard header and notifications page.
/// The server remains the source of truth; local updates keep the badge
/// responsive while read/unread requests are being saved.
abstract final class ParseNotificationState {
  static final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);

  static void setUnreadCount(int value) {
    final safeValue = value < 0 ? 0 : value;
    if (unreadCount.value != safeValue) unreadCount.value = safeValue;
  }

  static int? unreadCountFromResponse(Map<String, dynamic> response) {
    final data = response['data'];
    final nested = data is Map ? Map<String, dynamic>.from(data) : null;

    for (final source in <Map<String, dynamic>>[
      response,
      if (nested != null) nested,
    ]) {
      for (final key in const ['unread_count', 'unreadCount', 'unread']) {
        final value = source[key];
        if (value is num) return value.toInt();
        if (value != null) {
          final parsed = int.tryParse(value.toString());
          if (parsed != null) return parsed;
        }
      }
    }

    final rows = ParseApi.dataList(response);
    if (response['data'] is List || response['rows'] is List || response['items'] is List) {
      return rows.where((row) {
        final read = row['is_read'];
        return !(read == true || read?.toString() == '1');
      }).length;
    }
    return null;
  }

  static Future<void> refresh() async {
    if (!await ParseApi.hasAuthToken()) return;
    try {
      final response = await ParseApi.get('student/notifications?limit=100');
      final count = unreadCountFromResponse(response);
      if (count != null) setUnreadCount(count);
    } catch (error) {
      debugPrint('Parse unread notification count refresh failed: $error');
    }
  }
}
