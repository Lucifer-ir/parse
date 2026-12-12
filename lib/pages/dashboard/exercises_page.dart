import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';

const ink = Color(0xFF263746), muted = Color(0xFF7B8993), mint = Color(0xFF168F89), line = Color(0xFFE4EAEE);

class ExercisesPage extends StatefulWidget {
  const ExercisesPage({super.key});
  @override
  State<ExercisesPage> createState() => _ExercisesPageState();
}

class _ExercisesPageState extends State<ExercisesPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? error;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      // The deployed PHP API exposes the student's exercise list at student/exercises.
      final response = await ParseApi.get('student/exercises');
      if (!mounted) return;
      setState(() { rows = ParseApi.dataList(response); loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  Map<String, dynamic> contentOf(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String) { try { final v = jsonDecode(raw); if (v is Map) return Map<String, dynamic>.from(v); } catch (_) {} }
    return {};
  }

  String dateOf(dynamic raw) {
    if (raw == null || raw.toString().isEmpty) return 'بدون مهلت';
    final d = DateTime.tryParse(raw.toString().replaceFirst(' ', 'T'));
    return d == null ? raw.toString() : d.toLocal().toString().substring(0, 16);
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: const Color(0xFFF6F8FA),
    body: SafeArea(child: RefreshIndicator(color: mint, onRefresh: load, child: ListView(padding: const EdgeInsets.all(18), children: [
      Row(children: [
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('تمرین‌های من', style: TextStyle(color: ink, fontSize: 24, fontWeight: FontWeight.w900)),
          SizedBox(height: 6), Text('تمرین‌های اختصاصی و تکالیف منتشرشده برای شما', style: TextStyle(color: muted, fontSize: 12)),
        ])),
        IconButton(onPressed: load, icon: const Icon(Icons.refresh_rounded), style: IconButton.styleFrom(backgroundColor: Colors.white, side: const BorderSide(color: line))),
      ]),
      const SizedBox(height: 18),
      if (loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: mint)))
      else if (error != null) stateCard(error!, Icons.cloud_off_outlined, retry: true)
      else if (rows.isEmpty) stateCard('هنوز تمرینی برای حساب شما منتشر نشده است.', Icons.assignment_outlined)
      else ...rows.map(card),
    ]))),
  ));

  Widget stateCard(String text, IconData icon, {bool retry = false}) => Container(
    padding: const EdgeInsets.all(26), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(9)),
    child: Column(children: [
      Icon(icon, size: 36, color: muted), const SizedBox(height: 12),
      Text(text, textAlign: TextAlign.center, style: const TextStyle(color: muted, height: 1.8)),
      if (retry) ...[const SizedBox(height: 12), OutlinedButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: const Text('تلاش مجدد'))],
    ]),
  );

  Widget card(Map<String, dynamic> row) {
    final c = contentOf(row['content_json']);
    final items = c['items'] is List ? c['items'] as List : const [];
    final status = (row['submission_status'] ?? '').toString();
    final done = status.isNotEmpty;
    final label = status == 'graded' ? 'تصحیح‌شده' : status == 'needs_review' ? 'در انتظار بررسی' : done ? 'ارسال‌شده' : 'انجام‌نشده';
    return Container(
      margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(9)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFEAF4F3), borderRadius: BorderRadius.circular(7)), child: const Icon(Icons.assignment_outlined, color: mint)),
          const SizedBox(width: 12),
          Expanded(child: Text((row['title'] ?? c['title'] ?? 'تمرین آموزشی').toString(), style: const TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w800))),
          Chip(label: Text(label, style: const TextStyle(fontSize: 10)), visualDensity: VisualDensity.compact),
        ]),
        if ((row['description'] ?? c['description'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 10), Text((row['description'] ?? c['description']).toString(), style: const TextStyle(color: muted, height: 1.7, fontSize: 12)),
        ],
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 8, children: [
          meta(Icons.quiz_outlined, items.length.toString() + ' سؤال'),
          meta(Icons.calendar_today_outlined, dateOf(row['due_at'])),
          meta(Icons.bar_chart_rounded, (row['level'] ?? 'A1').toString()),
          if (row['score_percent'] != null) meta(Icons.grade_outlined, 'نمره ' + row['score_percent'].toString() + '٪'),
        ]),
        const SizedBox(height: 14),
        SizedBox(height: 42, child: FilledButton(
          onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => StudentExercisePage(exercise: row))); load(); },
          style: FilledButton.styleFrom(backgroundColor: mint, foregroundColor: Colors.white, elevation: 0),
          child: Text(done ? 'مشاهده تمرین' : 'شروع تمرین'),
        )),
      ]),
    );
  }

  Widget meta(IconData icon, String value) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: muted), const SizedBox(width: 5), Text(value, style: const TextStyle(color: muted, fontSize: 11))]);
}

class StudentExercisePage extends StatefulWidget {
  final Map<String, dynamic> exercise;
  const StudentExercisePage({super.key, required this.exercise});
  @override
  State<StudentExercisePage> createState() => _StudentExercisePageState();
}

class _StudentExercisePageState extends State<StudentExercisePage> {
  final Map<int, dynamic> answers = {};
  final Map<int, TextEditingController> controllers = {};
  bool submitting = false;
  Map<String, dynamic>? result;
  String? error;

  Map<String, dynamic> get content {
    final raw = widget.exercise['content_json'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String) { try { final v = jsonDecode(raw); if (v is Map) return Map<String, dynamic>.from(v); } catch (_) {} }
    return {};
  }

  List<Map<String, dynamic>> get items {
    final raw = content['items'];
    return raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }

  String typeOf(Map<String, dynamic> item) => (item['type'] ?? 'short_answer').toString().toLowerCase();
  String promptOf(Map<String, dynamic> item) => (item['prompt'] ?? item['question'] ?? '').toString();

  Future<void> play(String raw) async {
    try {
      final path = raw.trim();
      final uri = path.startsWith('http') ? Uri.parse(path) : Uri.parse(ParseApi.uri('').origin + '/' + path.replaceFirst(RegExp(r'^/+'), ''));
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('پخش فایل صوتی ممکن نشد.')));
    }
  }

  Widget answerField(int i, Map<String, dynamic> item) {
    final type = typeOf(item);
    final options = item['options'] is List ? (item['options'] as List).map((e) => e.toString()).toList() : <String>[];
    if (type == 'multiple_choice' || type == 'true_false') {
      final choices = options.isNotEmpty ? options : (type == 'true_false' ? ['True', 'False'] : <String>[]);
      return Column(children: choices.map((v) => RadioListTile<String>(
        value: v, groupValue: answers[i]?.toString(), activeColor: mint, contentPadding: EdgeInsets.zero,
        title: Text(v, style: const TextStyle(color: ink)), onChanged: (next) => setState(() => answers[i] = next),
      )).toList());
    }
    final controller = controllers.putIfAbsent(i, () => TextEditingController());
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (type == 'listening' && (item['audio_url'] ?? '').toString().isNotEmpty)
        OutlinedButton.icon(onPressed: () => play(item['audio_url'].toString()), icon: const Icon(Icons.volume_up_rounded), label: const Text('پخش فایل شنیداری')),
      if (type == 'listening') const SizedBox(height: 8),
      TextField(controller: controller, minLines: 2, maxLines: 5, textDirection: TextDirection.ltr,
        onChanged: (v) => answers[i] = v,
        decoration: InputDecoration(hintText: type == 'fill_blank' ? 'پاسخ جای خالی را وارد کنید.' : 'پاسخ خود را بنویسید.', filled: true, fillColor: const Color(0xFFF8FAFB),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(7), borderSide: const BorderSide(color: line)))),
    ]);
  }

  Future<void> submit() async {
    if (submitting || result != null) return;
    if (answers.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لطفاً حداقل به یک سؤال پاسخ دهید.'))); return; }
    final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('ارسال تمرین'), content: const Text('پس از ارسال، پاسخ‌ها برای تصحیح ثبت می‌شوند. ادامه می‌دهید؟'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('بازگشت')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('ارسال پاسخ‌ها'))],
    ));
    if (confirm != true) return;
    setState(() { submitting = true; error = null; });
    try {
      final id = int.parse(widget.exercise['id'].toString());
      // The server grader expects a map keyed by each item's zero-based index.
      final response = await ParseApi.post('exercises/' + id.toString() + '/submissions', {
        'answers': answers.map((k, v) => MapEntry(k.toString(), v)),
      });
      if (!mounted) return;
      setState(() { result = response; submitting = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); submitting = false; });
    }
  }

  @override
  void dispose() { for (final c in controllers.values) { c.dispose(); } super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final qs = items;
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(title: Text((widget.exercise['title'] ?? 'تمرین').toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), backgroundColor: Colors.white, foregroundColor: ink, surfaceTintColor: Colors.white, elevation: 0),
      body: result != null ? resultView() : qs.isEmpty ? const Center(child: Text('محتوای سؤال‌های این تمرین در دسترس نیست.')) : Column(children: [
        if ((content['instructions'] ?? widget.exercise['instructions'] ?? '').toString().isNotEmpty)
          Container(width: double.infinity, color: Colors.white, padding: const EdgeInsets.all(14), child: Text((content['instructions'] ?? widget.exercise['instructions']).toString(), style: const TextStyle(color: muted, height: 1.7))),
        Expanded(child: ListView.builder(padding: const EdgeInsets.all(16), itemCount: qs.length, itemBuilder: (context, i) {
          final item = qs[i];
          return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(8)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('سؤال ' + (i + 1).toString(), style: const TextStyle(color: mint, fontSize: 11, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8), Text(promptOf(item), style: const TextStyle(color: ink, fontSize: 14, height: 1.7, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12), answerField(i, item),
            ]),
          );
        })),
        if (error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(error!, style: const TextStyle(color: Colors.red, fontSize: 12))),
        SafeArea(top: false, child: Container(width: double.infinity, padding: const EdgeInsets.all(16), color: Colors.white,
          child: SizedBox(height: 46, child: FilledButton(onPressed: submitting ? null : submit, style: FilledButton.styleFrom(backgroundColor: mint, foregroundColor: Colors.white),
            child: submitting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('ثبت و ارسال تمرین'))))),
      ]),
    ));
  }

  Widget resultView() {
    final grading = result?['grading'];
    final score = grading is Map ? grading['score_percent'] : null;
    final status = grading is Map ? (grading['status'] ?? '').toString() : '';
    return Center(child: Padding(padding: const EdgeInsets.all(24), child: Container(width: double.infinity, padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: line), borderRadius: BorderRadius.circular(10)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.check_circle_outline_rounded, color: mint, size: 48), const SizedBox(height: 14),
        const Text('تمرین ثبت شد', style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8), Text((result?['message'] ?? 'پاسخ‌های شما ثبت شد.').toString(), textAlign: TextAlign.center, style: const TextStyle(color: muted, height: 1.7)),
        if (score != null) ...[const SizedBox(height: 12), Text('نمره: ' + score.toString() + '٪', style: const TextStyle(color: mint, fontSize: 20, fontWeight: FontWeight.w900))],
        if (status == 'needs_review') const Padding(padding: EdgeInsets.only(top: 8), child: Text('این تمرین برای بررسی بیشتر به مدرس ارجاع شده است.', textAlign: TextAlign.center, style: TextStyle(color: muted))),
        const SizedBox(height: 18), OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('بازگشت به تمرین‌ها')),
      ]),
    )));
  }
}
