import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';

const _ink = Color(0xFF172B3A), _muted = Color(0xFF718096), _mint = Color(0xFF138A83);
const _line = Color(0xFFE5ECEF), _canvas = Color(0xFFF4F7F8), _green = Color(0xFF168653), _red = Color(0xFFD94B55);

Map<String, dynamic> _map(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  if (value is String) { try { final v = jsonDecode(value); if (v is Map) return Map<String, dynamic>.from(v); } catch (_) {} }
  return {};
}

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
      final response = await ParseApi.get('student/exercises');
      if (mounted) setState(() { rows = ParseApi.dataList(response); loading = false; });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: _canvas,
      body: SafeArea(child: RefreshIndicator(color: _mint, onRefresh: load, child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
        children: [
          Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('تمرین‌های من', style: TextStyle(color: _ink, fontSize: 25, fontWeight: FontWeight.w900)),
              SizedBox(height: 6), Text('تمرین کن، یاد بگیر و پیشرفتت را ببین', style: TextStyle(color: _muted, fontSize: 12)),
            ])),
            IconButton(onPressed: load, icon: const Icon(Icons.refresh_rounded), style: IconButton.styleFrom(backgroundColor: Colors.white, side: const BorderSide(color: _line))),
          ]),
          const SizedBox(height: 22),
          if (loading) const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator(color: _mint)))
          else if (error != null) _empty(error!, Icons.cloud_off_rounded, retry: true)
          else if (rows.isEmpty) _empty('هنوز تمرینی برای شما منتشر نشده است.', Icons.auto_stories_rounded)
          else ...rows.map(_card),
        ],
      ))),
    ),
  );

  Widget _empty(String message, IconData icon, {bool retry = false}) => Container(
    padding: const EdgeInsets.all(26),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _line)),
    child: Column(children: [
      Icon(icon, size: 38, color: _muted), const SizedBox(height: 12),
      Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _muted, height: 1.8)),
      if (retry) ...[const SizedBox(height: 12), OutlinedButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: const Text('تلاش مجدد'))],
    ]),
  );

  Widget _card(Map<String, dynamic> row) {
    final c = _map(row['content_json']);
    final list = c['items'] is List ? c['items'] as List : const [];
    final status = (row['submission_status'] ?? '').toString().toLowerCase();
    final done = status.isNotEmpty;
    final score = row['score_percent'];
    final title = (row['title'] ?? c['title'] ?? 'تمرین آموزشی').toString();
    final label = status == 'graded' ? 'تحلیل‌شده' : status == 'needs_review' ? 'در انتظار بررسی' : done ? 'ثبت‌شده' : 'جدید';
    final color = status == 'graded' ? _green : done ? const Color(0xFFB7791F) : _mint;
    return Container(
      margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _line), boxShadow: [BoxShadow(color: _ink.withOpacity(.035), blurRadius: 18, offset: const Offset(0, 7))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: const Color(0xFFEAF5F3), borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.menu_book_rounded, color: _mint, size: 24)),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w900))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: color.withOpacity(.09), borderRadius: BorderRadius.circular(30)), child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800))),
        ]),
        if ((row['description'] ?? c['description'] ?? '').toString().trim().isNotEmpty) ...[
          const SizedBox(height: 12), Text((row['description'] ?? c['description']).toString(), style: const TextStyle(color: _muted, height: 1.8, fontSize: 12)),
        ],
        const SizedBox(height: 15),
        Wrap(spacing: 16, runSpacing: 10, children: [
          _meta(Icons.quiz_outlined, list.length.toString() + ' سؤال'),
          _meta(Icons.signal_cellular_alt_rounded, (row['level'] ?? 'عمومی').toString()),
          _meta(Icons.event_outlined, _date(row['due_at'])),
          if (score != null) _meta(Icons.stars_rounded, 'نمره ' + score.toString() + '٪'),
        ]),
        const SizedBox(height: 16),
        SizedBox(height: 48, child: FilledButton(
          onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => StudentExercisePage(exercise: row))); load(); },
          style: FilledButton.styleFrom(backgroundColor: done ? const Color(0xFFEAF5F3) : _mint, foregroundColor: done ? _mint : Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          child: Text(done ? 'مشاهده پاسخ‌ها و تحلیل' : 'شروع تمرین', style: const TextStyle(fontWeight: FontWeight.w800)),
        )),
      ]),
    );
  }

  Widget _meta(IconData icon, String value) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: _muted), const SizedBox(width: 5), Text(value, style: const TextStyle(color: _muted, fontSize: 11))]);

  String _date(dynamic raw) {
    if (raw == null || raw.toString().isEmpty) return 'بدون مهلت';
    final d = DateTime.tryParse(raw.toString().replaceFirst(' ', 'T'));
    if (d == null) return raw.toString();
    return d.year.toString() + '/' + d.month.toString().padLeft(2, '0') + '/' + d.day.toString().padLeft(2, '0');
  }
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
  int current = 0;
  bool submitting = false, loadingReview = false;
  Map<String, dynamic>? result;
  Map<String, dynamic> saved = {};
  String? error;

  Map<String, dynamic> get content => _map(widget.exercise['content_json']);
  List<Map<String, dynamic>> get questions {
    final raw = content['items'];
    return raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }
  bool get review => (widget.exercise['submission_status'] ?? '').toString().isNotEmpty || result != null;
  String _type(Map<String, dynamic> q) => (q['type'] ?? 'short_answer').toString().toLowerCase();
  String _prompt(Map<String, dynamic> q) => (q['prompt'] ?? q['question'] ?? q['question_text'] ?? '').toString();

  @override
  void initState() { super.initState(); if (review) _loadReview(); }

  Future<void> _loadReview() async {
    setState(() => loadingReview = true);
    try {
      final response = await ParseApi.get('student/results');
      final data = ParseApi.dataMap(response);
      final raw = data['exercises'];
      if (raw is List) {
        final found = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e))
            .where((e) => e['exercise_id'].toString() == widget.exercise['id'].toString()).toList();
        if (found.isNotEmpty) {
          found.sort((a, b) => (b['submission_id'] ?? 0).toString().compareTo((a['submission_id'] ?? 0).toString()));
          saved = found.first;
          final analysis = _map(saved['analysis_json']);
          if (analysis.isNotEmpty) result = {'grading': analysis, 'message': 'تحلیل پاسخ‌های ثبت‌شده'};
        }
      }
    } catch (_) {}
    if (mounted) setState(() => loadingReview = false);
  }

  Future<void> _audio(String raw) async {
    try {
      final uri = raw.startsWith('http') ? Uri.parse(raw) : Uri.parse(ParseApi.uri('').origin + '/' + raw.replaceFirst(RegExp(r'^/+'), ''));
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('پخش فایل صوتی ممکن نشد.')));
    }
  }

  Future<bool> _askExit() async {
    if (review) return true;
    final choice = await showDialog<String>(
      context: context, barrierDismissible: false,
      builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('خروج از تمرین؟', style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('می‌خواهید پاسخ‌های فعلی را ثبت کنید و تمرین را به پایان برسانید؟ در صورت خروج بدون ثبت، پاسخ‌ها ارسال نمی‌شوند.', style: TextStyle(height: 1.8)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'stay'), child: const Text('ادامه تمرین')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'discard'), child: const Text('خروج بدون ثبت', style: TextStyle(color: _red))),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'submit'), style: FilledButton.styleFrom(backgroundColor: _mint), child: const Text('ثبت و پایان')),
        ],
      )),
    );
    if (choice == 'submit') { await _submit(skipConfirm: true); return result != null; }
    return choice == 'discard';
  }

  Future<void> _back() async { if (await _askExit() && mounted) Navigator.pop(context); }

  Widget _editor(int index, Map<String, dynamic> q) {
    final type = _type(q);
    final opts = q['options'] is List ? (q['options'] as List).map((e) => e.toString()).toList() : <String>[];
    if (type == 'multiple_choice' || type == 'true_false') {
      final choices = opts.isNotEmpty ? opts : (type == 'true_false' ? ['درست', 'نادرست'] : <String>[]);
      return Column(children: choices.map((v) {
        final selected = answers[index]?.toString() == v;
        return Padding(padding: const EdgeInsets.only(bottom: 8), child: InkWell(
          borderRadius: BorderRadius.circular(14), onTap: () => setState(() => answers[index] = v),
          child: AnimatedContainer(duration: const Duration(milliseconds: 150), padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: selected ? const Color(0xFFEAF5F3) : const Color(0xFFF8FAFB), border: Border.all(color: selected ? _mint : _line, width: selected ? 1.5 : 1), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? _mint : _muted), const SizedBox(width: 10), Expanded(child: Text(v, style: const TextStyle(color: _ink, fontWeight: FontWeight.w600)))]),
          ),
        ));
      }).toList());
    }
    final controller = controllers.putIfAbsent(index, () => TextEditingController(text: answers[index]?.toString() ?? ''));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if ((type == 'listening' || type == 'speaking') && (q['audio_url'] ?? '').toString().isNotEmpty)
        OutlinedButton.icon(onPressed: () => _audio(q['audio_url'].toString()), icon: const Icon(Icons.volume_up_rounded), label: const Text('پخش فایل صوتی')),
      if (type == 'listening' || type == 'speaking') const SizedBox(height: 8),
      TextField(controller: controller, minLines: 2, maxLines: 5, onChanged: (v) => answers[index] = v,
        decoration: InputDecoration(hintText: type == 'fill_blank' ? 'پاسخ جای خالی را وارد کنید...' : 'پاسخ خود را بنویسید...', filled: true, fillColor: const Color(0xFFF8FAFB), contentPadding: const EdgeInsets.all(15), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _line)))),
    ]);
  }

  Future<void> _submit({bool skipConfirm = false}) async {
    if (submitting || result != null || review) return;
    if (answers.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ابتدا به سؤال‌ها پاسخ دهید.'))); return; }
    if (!skipConfirm) {
      final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('پایان تمرین'), content: const Text('پس از ثبت نهایی، امکان تغییر یا ارسال دوباره پاسخ‌ها وجود ندارد.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('بازگشت')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت نهایی'))],
      ));
      if (ok != true) return;
    }
    setState(() { submitting = true; error = null; });
    try {
      final id = int.parse(widget.exercise['id'].toString());
      final response = await ParseApi.post('exercises/' + id.toString() + '/submissions', {'answers': answers.map((k, v) => MapEntry(k.toString(), v))});
      if (mounted) setState(() { result = response; submitting = false; });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); submitting = false; });
    }
  }

  dynamic get _grading {
    final g = result?['grading'];
    if (g is Map) return g;
    final a = _map(saved['analysis_json']);
    return a['grading'] ?? a;
  }

  Map<String, dynamic> _questionAnalysis(int index) {
    final g = _grading;
    if (g is! Map) return {};
    final a = g['analysis'];
    if (a is List) {
      for (final entry in a) {
        if (entry is Map && (entry['question_index'] == index || entry['index'] == index || entry['question_number'] == index + 1)) return Map<String, dynamic>.from(entry);
      }
      if (index < a.length && a[index] is Map) return Map<String, dynamic>.from(a[index]);
    }
    if (a is Map) {
      final list = a['questions'] ?? a['items'] ?? a['question_analysis'];
      if (list is List && index < list.length && list[index] is Map) return Map<String, dynamic>.from(list[index]);
      if (a[index.toString()] is Map) return Map<String, dynamic>.from(a[index.toString()]);
    }
    return {};
  }

  String _text(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) { final v = m[k]; if (v != null && v.toString().trim().isNotEmpty) return v.toString(); }
    return '';
  }

  dynamic _answerFor(int index, Map<String, dynamic> analysis) {
    final raw = _map(saved['answers_json'] ?? result?['answers']);
    return raw[index.toString()] ?? raw[index] ?? answers[index] ?? analysis['student_answer'] ?? analysis['your_answer'] ?? analysis['selected_answer'];
  }

  Widget _answerBox(String title, String value, Color color) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color.withOpacity(.07), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(.25))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900)),
      const SizedBox(height: 5), Text(value, style: const TextStyle(color: _ink, height: 1.7)),
    ]),
  );

  Widget _answerBox(String title, String value, Color color) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color.withOpacity(.07), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(.25))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900)),
      const SizedBox(height: 5), Text(value, style: const TextStyle(color: _ink, height: 1.7)),
    ]),
  );

  bool _isCorrectOption(String correct, String option, int optionIndex) {
    final normalized = correct.trim().toLowerCase();
    final value = option.trim().toLowerCase();
    final letter = String.fromCharCode(65 + optionIndex).toLowerCase();
    return normalized == value ||
        normalized == letter ||
        normalized == (letter + '.') ||
        value.startsWith(normalized + '.') ||
        (normalized.isNotEmpty && value.startsWith(normalized + ' '));
  }

  Widget _reviewQuestion(int index, Map<String, dynamic> q) {
    final a = _questionAnalysis(index);
    final answer = _answerFor(index, a)?.toString() ?? '';
    final correct = _text(a, ['correct_answer', 'expected_answer', 'answer']);
    final explanation = _text(a, ['persian_explanation', 'explanation_fa', 'feedback_fa', 'feedback', 'explanation', 'analysis']);
    final ok = a['is_correct'] == true || a['correct'] == true || a['status'] == 'correct';
    final type = _type(q);
    final opts = q['options'] is List ? (q['options'] as List).map((e) => e.toString()).toList() : <String>[];
    return Container(
      margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 32, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFEAF5F3), borderRadius: BorderRadius.circular(10)), child: Text((index + 1).toString(), style: const TextStyle(color: _mint, fontWeight: FontWeight.w900))),
          const SizedBox(width: 9), Expanded(child: Text('سؤال ' + (index + 1).toString(), style: const TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w800))),
          if (a.isNotEmpty) Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: (ok ? _green : _red).withOpacity(.09), borderRadius: BorderRadius.circular(20)), child: Text(ok ? 'درست' : 'نیاز به تمرین', style: TextStyle(color: ok ? _green : _red, fontSize: 10, fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 12), Text(_prompt(q), style: const TextStyle(color: _ink, fontSize: 14, height: 1.8, fontWeight: FontWeight.w800)),
        const SizedBox(height: 13),
        if (type == 'multiple_choice' || type == 'true_false') ...opts.map((option) {
          final selected = answer == option;
          final right = correct == option || correct == option.split('.').first.trim();
          final color = right ? _green : selected ? _red : _line;
          return Container(
            margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: right ? const Color(0xFFEAF7F0) : selected ? const Color(0xFFFFEFF0) : Colors.white, border: Border.all(color: color, width: selected || right ? 1.4 : 1), borderRadius: BorderRadius.circular(13)),
            child: Row(children: [
              Icon(right ? Icons.check_circle_rounded : selected ? Icons.cancel_rounded : Icons.circle_outlined, color: right ? _green : selected ? _red : _muted, size: 19),
              const SizedBox(width: 9), Expanded(child: Text(option, style: const TextStyle(color: _ink, fontWeight: FontWeight.w600))),
              if (selected) const Text('پاسخ شما', style: TextStyle(fontSize: 10, color: _red, fontWeight: FontWeight.w800)),
              if (right) const Text('پاسخ صحیح', style: TextStyle(fontSize: 10, color: _green, fontWeight: FontWeight.w800)),
            ]),
          );
        }),
        if (type != 'multiple_choice' && type != 'true_false') ...[
          _answerBox('پاسخ شما', answer.isEmpty ? 'پاسخی ثبت نشده' : answer, _red),
          if (correct.isNotEmpty) ...[const SizedBox(height: 8), _answerBox('پاسخ مورد انتظار', correct, _green)],
        ],
        if (explanation.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF1F7FA), borderRadius: BorderRadius.circular(14)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.lightbulb_outline_rounded, color: _mint, size: 19), const SizedBox(width: 9),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('راهنمای هوشمند', style: TextStyle(color: _mint, fontWeight: FontWeight.w900, fontSize: 12)),
              const SizedBox(height: 5), Text(explanation, style: const TextStyle(color: _ink, height: 1.8, fontSize: 12)),
            ])),
          ])),
        ] else if (a.isEmpty)
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('تحلیل این سؤال هنوز در دسترس نیست.', style: TextStyle(color: _muted, fontSize: 11))),
      ]),
    );
  }

  Widget _reviewQuestion(int index, Map<String, dynamic> q) {
    final a = _questionAnalysis(index);
    final answer = _answerFor(index, a)?.toString() ?? '';
    final correct = _text(a, ['correct_answer', 'expected_answer', 'answer']);
    final explanation = _text(a, ['persian_explanation', 'explanation_fa', 'feedback_fa', 'feedback', 'explanation', 'analysis']);
    final ok = a['is_correct'] == true || a['correct'] == true || a['status'] == 'correct';
    final type = _type(q);
    final options = q['options'] is List ? (q['options'] as List).map((e) => e.toString()).toList() : <String>[];
    return Container(
      margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 32, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFEAF5F3), borderRadius: BorderRadius.circular(10)), child: Text((index + 1).toString(), style: const TextStyle(color: _mint, fontWeight: FontWeight.w900))),
          const SizedBox(width: 9), Expanded(child: Text('سؤال ' + (index + 1).toString(), style: const TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w800))),
          if (a.isNotEmpty) Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: (ok ? _green : _red).withOpacity(.09), borderRadius: BorderRadius.circular(20)), child: Text(ok ? 'درست' : 'نیاز به تمرین', style: TextStyle(color: ok ? _green : _red, fontSize: 10, fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 12), Text(_prompt(q), style: const TextStyle(color: _ink, fontSize: 14, height: 1.8, fontWeight: FontWeight.w800)),
        const SizedBox(height: 13),
        if (type == 'multiple_choice' || type == 'true_false') ...options.map((option) {
          final selected = answer == option;
          final right = correct == option || correct == option.split('.').first.trim();
          final color = right ? _green : selected ? _red : _line;
          return Container(
            margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: right ? const Color(0xFFEAF7F0) : selected ? const Color(0xFFFFEFF0) : Colors.white, border: Border.all(color: color, width: selected || right ? 1.4 : 1), borderRadius: BorderRadius.circular(13)),
            child: Row(children: [
              Icon(right ? Icons.check_circle_rounded : selected ? Icons.cancel_rounded : Icons.circle_outlined, color: right ? _green : selected ? _red : _muted, size: 19),
              const SizedBox(width: 9), Expanded(child: Text(option, style: const TextStyle(color: _ink, fontWeight: FontWeight.w600))),
              if (selected) const Text('پاسخ شما', style: TextStyle(fontSize: 10, color: _red, fontWeight: FontWeight.w800)),
              if (right) const Text('پاسخ صحیح', style: TextStyle(fontSize: 10, color: _green, fontWeight: FontWeight.w800)),
            ]),
          );
        }),
        if (type != 'multiple_choice' && type != 'true_false') ...[
          _answerBox('پاسخ شما', answer.isEmpty ? 'پاسخی ثبت نشده' : answer, _red),
          if (correct.isNotEmpty) ...[const SizedBox(height: 8), _answerBox('پاسخ مورد انتظار', correct, _green)],
        ],
        if (explanation.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF1F7FA), borderRadius: BorderRadius.circular(14)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.lightbulb_outline_rounded, color: _mint, size: 19), const SizedBox(width: 9),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('راهنمای هوشمند', style: TextStyle(color: _mint, fontWeight: FontWeight.w900, fontSize: 12)),
              const SizedBox(height: 5), Text(explanation, style: const TextStyle(color: _ink, height: 1.8, fontSize: 12)),
            ])),
          ])),
        ] else if (a.isEmpty)
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('تحلیل این سؤال هنوز در دسترس نیست.', style: TextStyle(color: _muted, fontSize: 11))),
      ]),
    );
  }

  @override
  void dispose() { for (final c in controllers.values) { c.dispose(); } super.dispose(); }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: PopScope(
      canPop: review,
      onPopInvokedWithResult: (didPop, value) async { if (!didPop && !review) await _back(); },
      child: Scaffold(
        backgroundColor: _canvas,
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: _back),
          title: Text((widget.exercise['title'] ?? 'تمرین').toString(), style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w900)),
          backgroundColor: _canvas, foregroundColor: _ink, surfaceTintColor: _canvas, elevation: 0,
        ),
        body: review ? _reviewBody() : _quizBody(),
      ),
    ),
  );

  Widget _quizBody() {
    final qs = questions;
    if (qs.isEmpty) return const Center(child: Text('محتوای سؤال‌های این تمرین در دسترس نیست.'));
    final q = qs[current];
    final progress = (current + 1) / qs.length;
    return Column(children: [
      Container(margin: const EdgeInsets.fromLTRB(16, 5, 16, 12), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _line)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('سؤال ' + (current + 1).toString() + ' از ' + qs.length.toString(), style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 12)),
          Text((progress * 100).round().toString() + '٪', style: const TextStyle(color: _mint, fontWeight: FontWeight.w900, fontSize: 12)),
        ]),
        const SizedBox(height: 11), ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(value: progress, minHeight: 7, backgroundColor: const Color(0xFFEAF0F2), color: _mint)),
      ])),
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
        Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _line)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFFEAF5F3), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.help_outline_rounded, color: _mint)), const SizedBox(width: 10), Text(_type(q).replaceAll('_', ' ').toUpperCase(), style: const TextStyle(color: _mint, fontSize: 10, fontWeight: FontWeight.w900))]),
          const SizedBox(height: 18), Text(_prompt(q), style: const TextStyle(color: _ink, fontSize: 17, height: 1.9, fontWeight: FontWeight.w900)),
          const SizedBox(height: 22), _editor(current, q),
        ])),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: _red, fontSize: 12))),
      ])),
      SafeArea(top: false, child: Container(padding: const EdgeInsets.fromLTRB(16, 12, 16, 14), decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: _line))), child: Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: current > 0 && !submitting ? () => setState(() => current--) : null, icon: const Icon(Icons.arrow_forward_rounded, size: 18), label: const Text('قبلی'), style: OutlinedButton.styleFrom(foregroundColor: _ink, side: const BorderSide(color: _line), minimumSize: const Size(0, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))))),
        const SizedBox(width: 10),
        Expanded(flex: 2, child: current < qs.length - 1
          ? FilledButton.icon(onPressed: () => setState(() => current++), icon: const Icon(Icons.arrow_back_rounded, size: 18), label: const Text('سؤال بعدی'), style: FilledButton.styleFrom(backgroundColor: _mint, foregroundColor: Colors.white, minimumSize: const Size(0, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))))
          : FilledButton(onPressed: submitting ? null : () => _submit(), style: FilledButton.styleFrom(backgroundColor: _mint, foregroundColor: Colors.white, minimumSize: const Size(0, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: submitting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('ثبت و پایان تمرین'))),
      ]))),
    ]);
  }

  Widget _reviewBody() {
    final g = _grading;
    final score = g is Map ? (g['score_percent'] ?? saved['score_percent'] ?? widget.exercise['score_percent']) : (saved['score_percent'] ?? widget.exercise['score_percent']);
    final status = g is Map ? (g['status'] ?? saved['status'] ?? '') : (saved['status'] ?? '');
    if (loadingReview) return const Center(child: CircularProgressIndicator(color: _mint));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF137E78), Color(0xFF1BA39A)], begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(22)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [Icon(Icons.verified_rounded, color: Colors.white, size: 22), SizedBox(width: 8), Text('تمرین به پایان رسیده', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15))]),
        const SizedBox(height: 12), Text(score == null ? 'پاسخ‌های شما ثبت شده است' : 'نمره شما: ' + score.toString() + '٪', style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6), Text(status.toString() == 'needs_review' ? 'پاسخ‌ها ثبت شده و در انتظار بررسی هستند.' : 'پاسخ‌ها و راهنمای هر سؤال را مرور کنید.', style: const TextStyle(color: Colors.white70, height: 1.7, fontSize: 12)),
      ])),
      const SizedBox(height: 18),
      if (questions.isEmpty) const Text('سؤال‌های این تمرین در دسترس نیست.')
      else ...List.generate(questions.length, (i) => _reviewQuestion(i, questions[i])),
      const SizedBox(height: 8),
      SizedBox(height: 48, child: FilledButton(onPressed: () => Navigator.pop(context), style: FilledButton.styleFrom(backgroundColor: _mint, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: const Text('بازگشت به فهرست تمرین‌ها'))),
    ]);
  }
}