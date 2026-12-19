import 'dart:convert';

import 'package:flutter/material.dart';
import '../../core/api_client.dart';

class ExamResultPage extends StatefulWidget {
  final int responseId;
  final bool showAnswers;
  const ExamResultPage({super.key, required this.responseId, this.showAnswers = false});
  @override
  State<ExamResultPage> createState() => _ExamResultPageState();
}

class _ExamResultPageState extends State<ExamResultPage> {
  static const primary = Color(0xFF168F89);
  static const ink = Color(0xFF152238);
  static const muted = Color(0xFF777982);
  static const line = Color(0xFFEEF0F3);
  bool loading = true;
  String? error;
  Map<String, dynamic> report = {};

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final response = await ParseApi.get('student/results/' + widget.responseId.toString());
      if (!mounted) return;
      setState(() { report = ParseApi.dataMap(response); loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  List<Map<String, dynamic>> get answers {
    final raw = report['answers'];
    if (raw is! List) return [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  String value(dynamic v, [String fallback = '—']) =>
      v == null || v.toString().trim().isEmpty ? fallback : v.toString();

  double? number(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '');
  }

  bool? isCorrect(Map<String, dynamic> row) {
    final v = row['is_correct'] ?? row['correct'];
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      if (['1', 'true', 'yes', 'correct'].contains(v.toLowerCase())) return true;
      if (['0', 'false', 'no', 'incorrect'].contains(v.toLowerCase())) return false;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFFF7FAF8),
      appBar: AppBar(
        title: Text(widget.showAnswers ? 'بررسی آزمون' : 'کارنامه آزمون',
          style: const TextStyle(color: ink, fontWeight: FontWeight.w900)),
        backgroundColor: Colors.white, foregroundColor: ink, surfaceTintColor: Colors.white, elevation: 0,
      ),
      body: loading
        ? const Center(child: CircularProgressIndicator(color: primary))
        : error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded, color: muted, size: 42),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: muted, height: 1.7)),
              const SizedBox(height: 14),
              FilledButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: const Text('تلاش مجدد')),
            ])))
          : body(),
    ),
  );

  Map<String, dynamic> get analysis {
    final raw = report['analysis'] ??
        report['analysis_json'] ??
        report['exam_analysis'] ??
        report['ai_analysis'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return {};
  }

  List<dynamic> _analysisList(Iterable<String> keys) {
    for (final key in keys) {
      final raw = analysis[key];
      if (raw is List) return raw;
      if (raw is String && raw.trim().isNotEmpty) return [raw];
    }
    return [];
  }

  String _analysisText(dynamic item) {
    if (item is String) return item;
    if (item is Map) {
      return value(item['title'] ?? item['name'] ?? item['skill'] ??
          item['text'] ?? item['description'] ?? item['feedback'] ??
          item['recommendation'] ?? item['message'], '');
    }
    return item?.toString() ?? '';
  }

  Widget _analysisSection(String title, List<dynamic> items, IconData icon,
      Color color, {String? emptyText}) {
    final usable = items.map(_analysisText).where((e) => e.trim().isNotEmpty).toList();
    if (usable.isEmpty && emptyText == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: const TextStyle(
            color: ink, fontSize: 14, fontWeight: FontWeight.w900))),
        ]),
        const SizedBox(height: 10),
        if (usable.isEmpty)
          Text(emptyText!, style: const TextStyle(color: muted, fontSize: 12, height: 1.8))
        else
          ...usable.map((item) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 6, height: 6, margin: const EdgeInsets.only(top: 7),
                decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 9),
              Expanded(child: Text(item, style: const TextStyle(
                color: ink, fontSize: 12, height: 1.8))),
            ]),
          )),
      ]),
    );
  }

  Widget body() {
    final score = number(report['score']);
    final maxScore = number(report['max_score'] ?? report['total_score']);
    final percent = number(report['score_percent']) ??
      (score != null && maxScore != null && maxScore > 0 ? score / maxScore * 100 : null);
    final status = value(report['status'], 'ثبت‌شده');
    final title = value(report['exam_title'] ?? report['title'], 'آزمون');
    final ai = analysis;
    final strengths = _analysisList(['strengths', 'strong_points', 'positive_points', 'strength_areas']);
    final improvements = _analysisList([
      'needs_improvement', 'areas_to_improve', 'improvement_areas',
      'weaknesses', 'weak_points', 'recommendations', 'suggestions',
    ]);
    final summary = value(ai['summary'] ?? ai['overall_feedback'] ??
      ai['overall_assessment'] ?? ai['general_analysis'] ?? ai['feedback'], '');
    final hasAnalysis = ai.isNotEmpty;
    return RefreshIndicator(
      onRefresh: load,
      color: primary,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 28), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF137E78), Color(0xFF1BA39A)]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            Text(percent == null ? 'نتیجه در انتظار ثبت نمره' : percent.toStringAsFixed(1) + '٪',
              style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            Text(score == null ? 'وضعیت: ' + status : 'نمره ' + score.toStringAsFixed(2) + ' از ' + (maxScore?.toStringAsFixed(2) ?? '—') + ' • ' + status,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          metric('تعداد پاسخ', answers.length.toString(), Icons.quiz_outlined),
          const SizedBox(width: 9),
          metric('وضعیت', status, Icons.fact_check_outlined),
        ]),
        const SizedBox(height: 22),
        const Text('تحلیل کامل آزمون', style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w900)),
        if (hasAnalysis) ...[
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: const Color(0xFFEFF8F6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD8EEEA))),
              child: Text(summary, style: const TextStyle(color: ink, fontSize: 12, height: 1.9))),
          ],
          _analysisSection('نقاط قوت شما', strengths, Icons.trending_up_rounded,
            const Color(0xFF168653), emptyText: 'نقطه قوت مشخصی در تحلیل ثبت نشده است.'),
          _analysisSection('بخش‌های نیازمند بهبود', improvements,
            Icons.track_changes_rounded, const Color(0xFFD97706),
            emptyText: 'مورد مشخصی برای بهبود در تحلیل ثبت نشده است.'),
          _analysisSection('پیشنهادهای آموزشی', _analysisList([
            'learning_recommendations', 'study_recommendations',
            'action_items', 'next_steps', 'practice_suggestions',
          ]), Icons.lightbulb_outline_rounded, const Color(0xFF426B9A)),
        ] else
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: InfoBox(text: 'تحلیل هوشمند این آزمون هنوز در کارنامه ثبت نشده است. پس از تکمیل فرایند تحلیل، نتیجه در همین بخش نمایش داده می‌شود.'),
          ),
        if (widget.showAnswers) ...[
          const SizedBox(height: 22),
          const Text('پاسخ‌ها و بازخورد سؤال‌ها', style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          if (answers.isEmpty)
            const InfoBox(text: 'جزئیات پاسخ‌های این آزمون هنوز از سرور دریافت نشده است.')
          else
            ...List.generate(answers.length, (i) => answerCard(i, answers[i])),
        ],
      ]),
    );
  }

  Widget metric(String label, String val, IconData icon) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Row(children: [
        Icon(icon, color: primary, size: 20), const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: muted, fontSize: 10)),
          const SizedBox(height: 4),
          Text(val, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
        ])),
      ]),
    ),
  );

  Widget answerCard(int index, Map<String, dynamic> row) {
    final correct = isCorrect(row);
    final color = correct == true ? const Color(0xFF168653) : correct == false ? const Color(0xFFD94B55) : primary;
    final question = value(row['question_text'] ?? row['text'], 'سؤال ' + (index + 1).toString());
    final studentAnswer = value(row['answer_text'] ?? row['student_answer'] ?? row['response_text'], 'بدون پاسخ');
    final expected = value(row['correct_answer'], '');
    final feedback = value(row['feedback_fa'] ?? row['teacher_note'] ?? row['explanation'], '');
    final rawOptions = row['options_json'];
    final options = rawOptions is List ? rawOptions : <dynamic>[];
    return Container(
      margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 30, height: 30, alignment: Alignment.center,
            decoration: BoxDecoration(color: color.withOpacity(.1), borderRadius: BorderRadius.circular(9)),
            child: Text((index + 1).toString(), style: TextStyle(color: color, fontWeight: FontWeight.w900))),
          const SizedBox(width: 9),
          Expanded(child: Text('سؤال ' + (index + 1).toString(), style: const TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w800))),
          if (correct != null) Text(correct ? 'درست' : 'نادرست', style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11)),
        ]),
        const SizedBox(height: 12),
        Text(question, style: const TextStyle(color: ink, fontSize: 14, height: 1.8, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        answerValue('پاسخ شما', studentAnswer, const Color(0xFFD94B55)),
        if (expected.isNotEmpty) ...[
          const SizedBox(height: 8),
          answerValue('پاسخ صحیح', expected, const Color(0xFF168653)),
        ],
        if (options.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...options.map((option) {
            final text = option is Map ? value(option['text'] ?? option['label'] ?? option['value'], '') : option.toString();
            return Padding(padding: const EdgeInsets.only(bottom: 5),
              child: Text('• ' + text, style: const TextStyle(color: muted, fontSize: 12, height: 1.6)));
          }),
        ],
        if (feedback.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFF1F7FA), borderRadius: BorderRadius.circular(12)),
            child: Text(feedback, style: const TextStyle(color: ink, fontSize: 12, height: 1.8))),
        ],
        if (row['score'] != null)
          Padding(padding: const EdgeInsets.only(top: 10),
            child: Text('نمره سؤال: ' + row['score'].toString(), style: const TextStyle(color: primary, fontWeight: FontWeight.w800, fontSize: 11))),
      ]),
    );
  }

  Widget answerValue(String title, String val, Color color) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color.withOpacity(.06), borderRadius: BorderRadius.circular(11), border: Border.all(color: color.withOpacity(.2))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900)),
      const SizedBox(height: 5),
      Text(val, style: const TextStyle(color: ink, height: 1.7, fontSize: 12)),
    ]),
  );
}

class InfoBox extends StatelessWidget {
  final String text;
  const InfoBox({super.key, required this.text});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEEF0F3))),
    child: Text(text, style: const TextStyle(color: Color(0xFF777982), height: 1.8, fontSize: 12)),
  );
}
