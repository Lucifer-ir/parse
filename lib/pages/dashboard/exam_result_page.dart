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

  Map<String, dynamic> _decodeMap(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return {};
  }

  Map<String, dynamic> get analysis => _decodeMap(
    report['analysis'] ?? report['analysis_json'] ?? report['exam_analysis'] ?? report['ai_analysis'],
  );

  // The personal coaching analysis is stored separately from the original exam analysis.
  // Read legacy and API response aliases so the report works with both response shapes.
  Map<String, dynamic> get studentAnalysis => _decodeMap(
    report['student_analysis_json'] ??
    report['student_analysis'] ??
    report['personal_analysis_json'] ??
    report['personal_analysis'] ??
    report['student_ai_analysis'],
  );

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

  List<String> _coachingItems(dynamic raw) {
    if (raw is! List) return [];
    return raw.map((item) {
      if (item is String) return item;
      if (item is Map) return value(item['title'] ?? item['text'] ?? item['description'] ?? item['reason'] ?? item['practice'], '');
      return item.toString();
    }).where((item) => item.trim().isNotEmpty).toList();
  }

  Widget _coachingCard(String title, Map<String, dynamic> data, IconData icon) {
    final score = number(data['score'] ?? data['grade'] ?? data['score_out_of_100']);
    final analysisText = value(data['analysis'] ?? data['feedback'] ?? data['summary'] ?? data['comment'], '');
    final evidence = value(data['evidence'] ?? data['basis'], '');
    final strengths = _coachingItems(data['strengths']);
    final improvements = _coachingItems(data['needs_improvement'] ?? data['weaknesses'] ?? data['improvements']);
    if (score == null && analysisText.isEmpty && evidence.isEmpty && strengths.isEmpty && improvements.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, color: primary, size: 19), const SizedBox(width: 8),
          Expanded(child: Text(title, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 13))),
          if (score != null) Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: primary.withOpacity(.1), borderRadius: BorderRadius.circular(20)),
            child: Text('${score.toStringAsFixed(0)} از ۱۰۰', style: const TextStyle(color: primary, fontSize: 11, fontWeight: FontWeight.w900)),
          ) else const Text('داده کافی نیست', style: TextStyle(color: muted, fontSize: 10)),
        ]),
        if (analysisText.isNotEmpty) ...[const SizedBox(height: 9), Text(analysisText, style: const TextStyle(color: ink, fontSize: 12, height: 1.8))],
        if (evidence.isNotEmpty) ...[const SizedBox(height: 6), Text('مبنای ارزیابی: $evidence', style: const TextStyle(color: muted, fontSize: 10, height: 1.7))],
        if (strengths.isNotEmpty) ...[const SizedBox(height: 8), const Text('نقاط قوت', style: TextStyle(color: Color(0xFF168653), fontSize: 11, fontWeight: FontWeight.w900)), ...strengths.map((x) => Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $x', style: const TextStyle(color: ink, fontSize: 11, height: 1.7))))],
        if (improvements.isNotEmpty) ...[const SizedBox(height: 8), const Text('نیازمند بهبود', style: TextStyle(color: Color(0xFFD97706), fontSize: 11, fontWeight: FontWeight.w900)), ...improvements.map((x) => Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $x', style: const TextStyle(color: ink, fontSize: 11, height: 1.7))))],
      ]),
    );
  }

  Widget _studentCoachingSection() {
    final data = studentAnalysis;
    if (data.isEmpty) return const Padding(
      padding: EdgeInsets.only(top: 12),
      child: InfoBox(text: 'تحلیل اختصاصی مهارت‌های شما هنوز در کارنامه ثبت نشده است. پس از تکمیل تحلیل هوشمند، این بخش به‌روزرسانی می‌شود.'),
    );
    final grammar = _decodeMap(data['grammar']);
    final skills = _decodeMap(data['skills']);
    final scoreMap = _decodeMap(data['skill_scores']);
    final examplesRaw = grammar['examples'] ?? data['grammar_examples'];
    final examples = examplesRaw is List ? examplesRaw : <dynamic>[];
    final improvements = data['priority_improvements'] ?? data['recommendations'];
    Map<String, dynamic> skill(String key, Iterable<String> aliases) {
      for (final candidate in aliases) {
        final item = skills[candidate] ?? data[candidate];
        if (item is Map) return Map<String, dynamic>.from(item);
        if (item is num) return {'score': item};
        if (item is String && item.trim().isNotEmpty) return {'analysis': item};
      }
      final score = scoreMap[key] ?? data['${key}_score'];
      return score == null ? <String, dynamic>{} : <String, dynamic>{'score': score};
    }
    final overallScore = number(data['overall_score'] ?? data['total_score']);
    final summary = value(data['student_summary'] ?? data['summary'] ?? data['overall_feedback'], '');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 24),
      const Text('تحلیل اختصاصی عملکرد شما', style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w900)),
      const SizedBox(height: 6),
      const Text('این ارزیابی جدا از نمره خام آزمون است و فقط مهارت‌هایی را امتیازدهی می‌کند که در پاسخ‌های شما شواهد کافی داشته‌اند.', style: TextStyle(color: muted, fontSize: 11, height: 1.7)),
      if (overallScore != null || summary.isNotEmpty) ...[
        const SizedBox(height: 10),
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFEFF8F6), borderRadius: BorderRadius.circular(13)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (overallScore != null) Text('امتیاز کلی مهارت‌ها: ${overallScore.toStringAsFixed(0)} از ۱۰۰', style: const TextStyle(color: primary, fontWeight: FontWeight.w900, fontSize: 13)),
          if (summary.isNotEmpty) ...[if (overallScore != null) const SizedBox(height: 7), Text(summary, style: const TextStyle(color: ink, fontSize: 12, height: 1.9))],
        ])),
      ],
      _coachingCard('گرامر (اولویت اصلی ارزیابی)', grammar, Icons.rule_rounded),
      _coachingCard('واژگان', skill('vocabulary', ['vocabulary']), Icons.menu_book_rounded),
      _coachingCard('درک مطلب و Reading', skill('reading', ['reading', 'comprehension']), Icons.chrome_reader_mode_outlined),
      _coachingCard('شنیداری و Listening', skill('listening', ['listening', 'aural_comprehension']), Icons.headphones_rounded),
      _coachingCard('گفتاری و Speaking', skill('speaking', ['speaking', 'oral_fluency']), Icons.record_voice_over_rounded),
      _coachingCard('نوشتن و Writing', skill('writing', ['writing']), Icons.edit_note_rounded),
      _coachingCard('تلفظ', skill('pronunciation', ['pronunciation']), Icons.graphic_eq_rounded),
      if (examples.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Text('نمونه‌های گرامری و اصلاح آن‌ها', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 13)),
        ...examples.whereType<Map>().map((item) => Container(
          margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('پاسخ شما: ${value(item['student_form'] ?? item['original'] ?? item['incorrect'])}', style: const TextStyle(color: Color(0xFFD94B55), fontSize: 11)),
            const SizedBox(height: 4),
            Text('شکل صحیح: ${value(item['correct_form'] ?? item['corrected'] ?? item['correction'])}', style: const TextStyle(color: Color(0xFF168653), fontSize: 11, fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(value(item['explanation'] ?? item['reason']), style: const TextStyle(color: ink, fontSize: 11, height: 1.7)),
          ]),
        )),
      ],
      if (improvements is List && improvements.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Text('اولویت‌های بهبود و تمرین', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 13)),
        ...improvements.map((item) {
          final entry = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{'title': item.toString()};
          return Container(
            margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(value(entry['title'] ?? entry['skill']), style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 12)),
              const SizedBox(height: 5),
              Text(value(entry['reason'] ?? entry['description'], ''), style: const TextStyle(color: muted, fontSize: 11, height: 1.7)),
              if (value(entry['practice'] ?? entry['action'], '') != '') ...[
                const SizedBox(height: 5),
                Text('تمرین پیشنهادی: ${value(entry['practice'] ?? entry['action'])}', style: const TextStyle(color: primary, fontSize: 11, height: 1.7)),
              ],
            ]),
          );
        }),
      ],
      if (value(data['study_plan'] ?? data['learning_plan'], '') != '') ...[
        const SizedBox(height: 12),
        _analysisSection('برنامه پیشنهادی مطالعه', [data['study_plan'] ?? data['learning_plan']], Icons.event_note_rounded, const Color(0xFF426B9A)),
      ],
    ]);
  }

  String _skillLabel(String key) {
    switch (key.toLowerCase().trim()) {
      case 'listening': case 'listen': case 'aural_comprehension': case 'شنیداری': return 'Listening';
      case 'speaking': case 'speak': case 'oral_fluency': case 'گفتاری': return 'Speaking';
      case 'reading': case 'read': case 'comprehension': case 'درک مطلب': return 'Reading';
      case 'writing': case 'write': case 'نوشتاری': return 'Writing';
      case 'grammar': case 'گرامر': return 'Grammar';
      case 'vocabulary': case 'vocab': case 'واژگان': return 'Vocabulary';
      case 'pronunciation': case 'تلفظ': return 'Pronunciation';
      default: return key.isEmpty ? 'سایر' : key;
    }
  }

  Map<String, Map<String, double>> get skillStats {
    dynamic raw = report['skill_percentages'] ?? report['skill_scores'] ?? report['skills_breakdown'] ?? report['skill_breakdown'];
    if (raw is String) { try { raw = jsonDecode(raw); } catch (_) { raw = null; } }
    final result = <String, Map<String, double>>{};
    if (raw is Map) {
      raw.forEach((key, item) {
        final map = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{'percent': item};
        final earned = number(map['earned'] ?? map['score'] ?? map['points'] ?? map['earned_score']);
        final max = number(map['max'] ?? map['max_score'] ?? map['total'] ?? map['total_points']);
        final supplied = number(map['percent'] ?? map['percentage'] ?? map['score_percent']);
        final percent = supplied ?? (earned != null && max != null && max > 0 ? earned / max * 100 : null);
        if (percent == null) return;
        result[_skillLabel(key.toString())] = {'percent': percent.clamp(0, 100).toDouble(), if (earned != null) 'earned': earned, if (max != null) 'max': max};
      });
    }
    if (result.isEmpty) {
      final aggregate = <String, Map<String, double>>{};
      for (final row in answers) {
        final skill = _skillLabel(value(row['skill'] ?? row['skill_name'] ?? row['question_skill'], ''));
        final earned = number(row['score'] ?? row['earned_score']);
        final max = number(row['max_score'] ?? row['points'] ?? row['question_points']);
        if (earned == null || max == null || max <= 0) continue;
        aggregate.putIfAbsent(skill, () => {'earned': 0, 'max': 0});
        aggregate[skill]!['earned'] = aggregate[skill]!['earned']! + earned;
        aggregate[skill]!['max'] = aggregate[skill]!['max']! + max;
      }
      aggregate.forEach((key, v) {
        if (v['max']! > 0) result[key] = {'percent': (v['earned']! / v['max']! * 100).clamp(0, 100).toDouble(), 'earned': v['earned']!, 'max': v['max']!};
      });
    }
    return result;
  }

  Widget _skillPerformanceSection() {
    final stats = skillStats;
    if (stats.isEmpty) return const SizedBox.shrink();
    final entries = stats.entries.toList()..sort((a, b) => a.value['percent']!.compareTo(b.value['percent']!));
    return Container(
      margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [const Icon(Icons.insights_rounded, color: primary, size: 21), const SizedBox(width: 8), const Expanded(child: Text('عملکرد مهارت‌ها در این آزمون', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 14))), Text('${entries.length} مهارت', style: const TextStyle(color: muted, fontSize: 10))]),
        const SizedBox(height: 8),
        const Text('درصد هر مهارت بر اساس نمره‌های ثبت‌شده همین آزمون محاسبه شده است.', style: TextStyle(color: muted, fontSize: 10, height: 1.7)),
        const SizedBox(height: 14),
        ...entries.map((entry) {
          final percent = entry.value['percent']!;
          final color = percent >= 80 ? const Color(0xFF168653) : percent >= 60 ? primary : const Color(0xFFD97706);
          final earned = entry.value['earned']; final max = entry.value['max'];
          final scoreText = earned != null && max != null ? '${earned.toStringAsFixed(earned % 1 == 0 ? 0 : 1)} از ${max.toStringAsFixed(max % 1 == 0 ? 0 : 1)}' : 'نمره ثبت‌شده';
          return Padding(padding: const EdgeInsets.only(bottom: 15), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: Text(entry.key, style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800))), Text(scoreText, style: const TextStyle(color: muted, fontSize: 10)), const SizedBox(width: 10), Text('${percent.toStringAsFixed(0)}٪', style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w900))]),
            const SizedBox(height: 7),
            ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(value: percent / 100, minHeight: 8, backgroundColor: const Color(0xFFF0F3F4), color: color)),
            const SizedBox(height: 4),
            Text(percent >= 80 ? 'نقطه قوت' : percent < 60 ? 'نیازمند تمرین بیشتر' : 'عملکرد متوسط', style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
          ]));
        }),
        const Divider(height: 8, color: line),
        Row(children: [const Icon(Icons.star_rounded, color: Color(0xFF168653), size: 18), const SizedBox(width: 6), Expanded(child: Text('قوی‌ترین مهارت: ${entries.last.key}', style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800))), if (entries.first.value['percent']! < 60) ...[const Icon(Icons.flag_rounded, color: Color(0xFFD97706), size: 17), const SizedBox(width: 5), Expanded(child: Text('نیازمند تقویت: ${entries.first.key}', style: const TextStyle(color: Color(0xFFD97706), fontSize: 11, fontWeight: FontWeight.w800)))]]),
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
        _skillPerformanceSection(),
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
        _studentCoachingSection(),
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
