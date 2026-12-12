import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../widgets/page_sections.dart';
import '../../app/app_routes.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _user = {};
  Map<String, dynamic> _student = {};
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _classes = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final responses = await Future.wait([
        ParseApi.get('auth/me'),
        ParseApi.get('student/dashboard'),
      ]);
      final me = responses[0]['user'];
      final dashboard = ParseApi.dataMap(responses[1]);
      if (!mounted) return;
      setState(() {
        _user = me is Map ? Map<String, dynamic>.from(me) : {};
        _student = dashboard['student'] is Map
            ? Map<String, dynamic>.from(dashboard['student']) : {};
        _stats = dashboard['stats'] is Map
            ? Map<String, dynamic>.from(dashboard['stats']) : {};
        _classes = (dashboard['classes'] is List ? dashboard['classes'] as List : [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = e.toString(); });
    }
  }

  String _text(dynamic value, [String fallback = 'ثبت نشده']) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text == 'null' ? fallback : text;
  }

  String _fa(dynamic value) {
    const digits = '۰۱۲۳۴۵۶۷۸۹';
    return value.toString().replaceAllMapped(RegExp(r'[0-9]'),
      (m) => digits[int.parse(m[0]!)]);
  }

  @override
  Widget build(BuildContext context) => PageSection(
    title: 'حساب من',
    subtitle: 'اطلاعات حساب و وضعیت آموزشی شما',
    children: [
      if (_loading)
        const Padding(padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator(color: pageMint)))
      else if (_error != null)
        PageCard(child: Column(children: [
          const Icon(Icons.cloud_off_outlined, color: pageMuted, size: 34),
          const SizedBox(height: 10),
          Text(_error!, textAlign: TextAlign.center,
            style: const TextStyle(color: pageMuted, fontSize: 12)),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _load,
            icon: const Icon(Icons.refresh), label: const Text('تلاش مجدد')),
        ]))
      else ...[
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF123B3A), Color(0xFF087E78)],
              begin: Alignment.topRight, end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [BoxShadow(color: Color(0x22087E78), blurRadius: 18, offset: Offset(0, 8))],
          ),
          child: Row(children: [
            Container(width: 58, height: 58,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(19)),
              child: const Icon(Icons.person_rounded, color: Colors.white, size: 32)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_text(_student['name'], _text(_user['name'], 'دانش‌آموز')),
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 5),
              Text('@${_text(_user['username'], '—')}',
                style: const TextStyle(color: Color(0xFFD4F3EE), fontSize: 12)),
              const SizedBox(height: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .15), borderRadius: BorderRadius.circular(30)),
                child: Text('سطح ${_text(_student['level'])}  •  ${_text(_student['language'])}',
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))),
            ])),
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, color: Colors.white)),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          const CircleAvatar(radius: 31, backgroundColor: Color(0xFFE7FBF7),
            child: Icon(Icons.person_rounded, color: pageMint, size: 34)),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_text(_student['name'], _text(_user['name'], 'دانش‌آموز')),
              style: const TextStyle(color: pageInk, fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            Text('@${_text(_user['username'], '—')}',
              style: const TextStyle(color: pageMuted, fontSize: 11)),
            const SizedBox(height: 4),
            Text('${_text(_student['language'])} · سطح ${_text(_student['level'])}',
              style: const TextStyle(color: pageMuted, fontSize: 11)),
          ])),
          IconButton(tooltip: 'بروزرسانی اطلاعات', onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, color: pageMuted)),
        ])),
        const SizedBox(height: 14),
        Row(children: [
          MetricCard(icon: Icons.quiz_outlined, value: _fa(_stats['total'] ?? 0), label: 'کل پاسخ‌ها'),
          const SizedBox(width: 8),
          MetricCard(icon: Icons.task_alt_rounded, value: _fa(_stats['graded'] ?? 0), label: 'بررسی‌شده'),
          const SizedBox(width: 8),
          MetricCard(icon: Icons.insights_rounded,
            value: _stats['average'] == null ? '—' : '${_fa(_stats['average'])}٪',
            label: 'میانگین نمره'),
        ]),
        const SizedBox(height: 14),
        PageCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('اطلاعات آموزشی',
            style: TextStyle(color: pageInk, fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          _InfoRow(label: 'نام کاربری', value: _text(_user['username'])),
          _InfoRow(label: 'شماره تماس', value: _text(_user['phone'])),
          _InfoRow(label: 'زبان آموزشی', value: _text(_student['language'])),
          _InfoRow(label: 'سطح', value: _text(_student['level'])),
          _InfoRow(label: 'شماره ترم', value: _fa(_student['term_number'] ?? '—')),
          _InfoRow(label: 'وضعیت حساب', value: _text(_student['status'])),
        ])),
        const SizedBox(height: 14),
        PageCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('کلاس‌های فعال',
            style: TextStyle(color: pageInk, fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          if (_classes.isEmpty)
            const Text('در حال حاضر کلاس فعالی برای شما ثبت نشده است.',
              style: TextStyle(color: pageMuted, fontSize: 12))
          else ..._classes.map((item) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.school_outlined, color: pageMint),
            title: Text(_text(item['title'], 'کلاس آموزشی'),
              style: const TextStyle(color: pageInk, fontSize: 13, fontWeight: FontWeight.w700)),
            subtitle: Text('${_text(item['language'])} · ${_text(item['level'])}',
              style: const TextStyle(color: pageMuted, fontSize: 11)),
          )),
        ])),
        const SizedBox(height: 14),
        PageCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('دسترسی سریع',
            style: TextStyle(color: pageInk, fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          _AccountAction(icon: Icons.settings_outlined, title: 'تنظیمات حساب',
            onTap: () => Navigator.pushNamed(context, AppRoutes.settings)),
          _AccountAction(icon: Icons.notifications_none_rounded, title: 'اعلان‌ها',
            onTap: () => Navigator.pushNamed(context, AppRoutes.notifications)),

        ])),
      ],
    ],
  );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: [
      Text(label, style: const TextStyle(color: pageMuted, fontSize: 12)),
      const Spacer(),
      Flexible(child: Text(value, textAlign: TextAlign.left,
        style: const TextStyle(color: pageInk, fontSize: 12, fontWeight: FontWeight.w700))),
    ]),
  );
}

class _AccountAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _AccountAction({required this.icon, required this.title, required this.onTap});
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    onTap: onTap,
    leading: Icon(icon, color: pageMint),
    title: Text(title, style: const TextStyle(color: pageInk, fontSize: 13, fontWeight: FontWeight.w700)),
    trailing: const Icon(Icons.chevron_right_rounded, color: pageMuted),
  );
}
