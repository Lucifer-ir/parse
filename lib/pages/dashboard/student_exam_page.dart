import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import '../../core/api_client.dart';

class StudentExamPage extends StatefulWidget {
  final int examId;
  final String title;
  const StudentExamPage({super.key, required this.examId, required this.title});

  @override
  State<StudentExamPage> createState() => _StudentExamPageState();
}

class _StudentExamPageState extends State<StudentExamPage> {
  final Map<int, dynamic> _answers = {};
  final Map<int, TextEditingController> _textControllers = {};
  final Map<int, Timer> _saveTimers = {};
  final Map<int, bool> _saving = {};
  final Set<int> _audioUploading = {};
  final Map<int, String> _audioNames = {};
  final Map<int, int> _audioPlayCounts = {};
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AudioRecorder _recorder = AudioRecorder();
  final Set<int> _recording = {};
  final Set<int> _audioLoading = {};
  final Map<int, String> _recordedPaths = {};
  int? _playingPromptId;
  bool _promptPlaying = false;
  List<Map<String, dynamic>> _questions = [];
  int _index = 0;
  DateTime? _expiresAt;
  DateTime? _startsAt;
  DateTime? _closesAt;
  Timer? _timer;
  bool _waitingForStart = false;
  bool _attemptStarted = false;
  bool _loading = true;
  bool _submitting = false;
  bool _completed = false;
  String? _error;
  Map<String, dynamic>? _result;
  int? _responseId;

  @override
  void initState() {
    super.initState();
    _loadExam();
  }

  String _faDigits(String value) => value.replaceAllMapped(
        RegExp(r'[0-9]'),
        (match) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(match.group(0)!)],
      );

  DateTime? _parseScheduleDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  Future<void> _loadExam() async {
    try {
      final schedule = await ParseApi.get('student/exams');
      final exams = ParseApi.dataList(schedule);
      Map<String, dynamic>? scheduledExam;
      for (final item in exams) {
        final id = int.tryParse((item['id'] ?? '').toString());
        if (id == widget.examId) {
          scheduledExam = item;
          break;
        }
      }
      if (scheduledExam == null) {
        throw ApiException('این آزمون در برنامه آزمون‌های شما پیدا نشد.');
      }

      _startsAt = _parseScheduleDate(scheduledExam['start_at']);
      _closesAt = _parseScheduleDate(scheduledExam['due_at']);
      final availability = (scheduledExam['availability'] ?? '').toString();

      final responseCount = int.tryParse(
            (scheduledExam['response_count'] ?? 0).toString(),
          ) ??
          0;
      if (responseCount > 0) {
        throw ApiException('پاسخ این آزمون قبلاً ثبت شده است و امکان ورود مجدد وجود ندارد.');
      }

      if (availability == 'upcoming' ||
          (_startsAt != null && DateTime.now().isBefore(_startsAt!))) {
        if (_startsAt == null) {
          throw ApiException('زمان شروع این آزمون از سرور دریافت نشد.');
        }
        if (!mounted) return;
        setState(() {
          _waitingForStart = true;
          _loading = false;
          _error = null;
        });
        _startTimer();
        return;
      }

      if (availability == 'expired' ||
          (_closesAt != null && DateTime.now().isAfter(_closesAt!))) {
        throw ApiException('مهلت شرکت در این آزمون به پایان رسیده است.');
      }

      // Student endpoint: GET /exams/{id}/questions
      final detail = await ParseApi.get('exams/${widget.examId}/questions');
      final rows = ParseApi.dataList(detail).map((item) {
        final question = Map<String, dynamic>.from(item);
        question['question_text'] ??= question['text'] ?? '';
        if ((question['audio_ready'] == true ||
                question['audio_ready'].toString() == '1') &&
            (question['audio_url'] ?? '').toString().isEmpty) {
          question['audio_url'] = 'questions/${question['id']}/audio';
        }
        return question;
      }).toList();

      if (rows.isEmpty) {
        throw ApiException('این آزمون هنوز سؤال منتشرشده ندارد.');
      }

      final durationMinutes =
          int.tryParse((scheduledExam['duration_minutes'] ?? 0).toString()) ?? 0;
      if (durationMinutes > 0) {
        final durationEnd = DateTime.now().add(Duration(minutes: durationMinutes));
        _expiresAt = _closesAt != null && _closesAt!.isBefore(durationEnd)
            ? _closesAt
            : durationEnd;
      } else {
        _expiresAt = _closesAt;
      }
      if (_expiresAt == null) {
        throw ApiException('زمان پایان آزمون از سرور دریافت نشد.');
      }

      if (!mounted) return;
      setState(() {
        _attemptStarted = true;
        _waitingForStart = false;
        _questions = rows;
        _loading = false;
        _error = null;
      });
      _startTimer();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _scheduleSave(int questionId) {
    // This backend stores exam answers in one final submission.
    // Keep answers in memory while the student is taking the exam.
  }

  Future<bool> _saveQuestion(int questionId) async => true;

  Future<void> _flushAnswers() async {
    for (final timer in _saveTimers.values) {
      timer.cancel();
    }
    _saveTimers.clear();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_waitingForStart) {
        if (_startsAt != null && !DateTime.now().isBefore(_startsAt!)) {
          _timer?.cancel();
          setState(() => _loading = true);
          _loadExam();
        } else {
          setState(() {});
        }
        return;
      }
      if (_expiresAt == null) return;
      if (DateTime.now().isAfter(_expiresAt!)) {
        _timer?.cancel();
        _submitExam(autoSubmit: true);
      } else {
        setState(() {});
      }
    });
  }

  Duration get _remaining {
    if (_expiresAt == null) return Duration.zero;
    final value = _expiresAt!.difference(DateTime.now().toUtc());
    return value.isNegative ? Duration.zero : value;
  }

  String get _timeLabel {
    final minutes = _remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = _remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    return _faDigits('${_remaining.inHours.toString().padLeft(2, '0')}:$minutes:$seconds');
  }

  String _typeLabel(String value) => ({
    'multiple_choice': 'چهارگزینه‌ای',
    'written': 'تشریحی',
    'true_false': 'درست / نادرست',
    'fill_blank': 'جای خالی',
    'matching': 'وصل‌کردنی',
    'ordering': 'مرتب‌سازی',
    'listening': 'شنیداری',
    'speaking': 'گفتاری',
  })[value] ?? 'سؤال';

  List<Map<String, dynamic>> _options(dynamic raw) {
    if (raw is! List) return [];
    return raw.asMap().entries.map((entry) {
      final item = entry.value;
      if (item is Map) return Map<String, dynamic>.from(item);
      return <String, dynamic>{
        'id': item.toString(),
        'text': item.toString(),
      };
    }).toList();
  }

  String _optionId(Map<String, dynamic> item, int index) =>
      (item['id'] ?? item['key'] ?? item['value'] ?? String.fromCharCode(65 + index)).toString();

  String _optionText(Map<String, dynamic> item) =>
      (item['text'] ?? item['label'] ?? item['title'] ?? item['value'] ?? '').toString();

  Future<void> _uploadSpeakingAudio(int questionId) async {
    if (_audioUploading.contains(questionId)) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowMultiple: false,
        withData: true,
        allowedExtensions: const ['mp3','m4a','wav','ogg','oga','webm','aac','mp4','3gp'],
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw ApiException('خواندن فایل انتخاب‌شده ممکن نشد. فایل دیگری انتخاب کنید.');
      }
      final directory = await getTemporaryDirectory();
      final localPath = '${directory.path}/parse_exam_${widget.examId}_question_${questionId}_${file.name}';
      await File(localPath).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      setState(() {
        _recordedPaths[questionId] = localPath;
        _audioNames[questionId] = file.name;
        _answers[questionId] = 'audio';
        _audioUploading.remove(questionId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('فایل صوتی آماده ارسال همراه با ثبت نهایی آزمون است.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _audioUploading.remove(questionId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Uri _mediaUri(String rawUrl) {
    final raw = rawUrl.trim();
    return raw.startsWith('http') ? Uri.parse(raw) : ParseApi.uri(raw);
  }

  Future<void> _playAudioPrompt(int questionId, String rawUrl) async {
    final plays = _audioPlayCounts[questionId] ?? 0;
    if (plays >= 2) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('امکان پخش این فایل فقط دو بار وجود دارد.')));
      return;
    }
    _audioPlayCounts[questionId] = plays + 1;
    if (mounted) setState(() {});
    try {
      if (mounted) setState(() => _audioLoading.add(questionId));
      final uri = _mediaUri(rawUrl.trim());
      await _audioPlayer.stop();
      if (mounted) setState(() { _playingPromptId = questionId; _promptPlaying = false; });
      await _audioPlayer.setUrl(uri.toString(), headers: await ParseApi.mediaHeaders());
      await _audioPlayer.play();
      if (mounted) setState(() => _promptPlaying = true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('پخش فایل صوتی ناموفق بود: $error')),
        );
      }
    } finally { if (mounted) setState(() => _audioLoading.remove(questionId)); }
  }

  Future<void> _startSpeakingRecording(int id) async {
    try {
      if (!await _recorder.hasPermission()) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('دسترسی میکروفون لازم است.'))); return; }
      final directory = await getTemporaryDirectory();
      final path = '${directory.path}/parse_exam_${widget.examId}_question_$id.m4a';
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      if (mounted) setState(() => _recording.add(id));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('شروع ضبط ناموفق بود: $e'))); }
  }

  Future<void> _stopSpeakingRecording(int id) async {
    try {
      final path = await _recorder.stop();
      if (path == null || path.isEmpty) throw ApiException('فایل ضبط‌شده پیدا نشد.');
      if (mounted) setState(() => _recording.remove(id));
      final file = File(path);
      if (!await file.exists()) throw ApiException('فایل ضبط‌شده در حافظه موقت موجود نیست.');
      final bytes = await file.readAsBytes();
      if (mounted) setState(() {
        _recordedPaths[id] = path;
        _audioNames[id] = path.split('/').last;
        _answers[id] = 'audio';
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('فایل صوتی برای ارسال نهایی آماده شد.')));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال ضبط ناموفق بود: $e'))); }
  }

  Future<void> _sendRecordedSpeaking(int id) async {
    final path = _recordedPaths[id];
    if (path == null) return;
    if (!mounted) return;
    setState(() {
      _answers[id] = 'audio';
      _audioNames[id] = path.split('/').last;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('پاسخ صوتی برای ارسال همراه با ثبت نهایی آماده شد.')),
    );
  }

  Widget _questionInput(Map<String, dynamic> question) {
    final id = int.parse(question['id'].toString());
    final type = (question['question_type'] ?? 'written').toString();
    final options = _options(question['options_json'] ?? question['options']);
    if (type == 'ordering' || type == 'matching') {
      if (options.isEmpty) return const Text('گزینه‌های این سؤال در API ارسال نشده‌اند.');
      final current = (_answers[id] is List) ? List<dynamic>.from(_answers[id]) : options.map((o) => _optionId(o, options.indexOf(o))).toList();
      final display = current.map((v) => options.firstWhere((o) => _optionId(o, options.indexOf(o)) == v.toString(), orElse: () => {'text':v.toString()})).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFEAF5F4), borderRadius: BorderRadius.circular(12)), child: const Row(children: [Icon(Icons.touch_app,color: Color(0xFF168F89)), SizedBox(width: 8), Expanded(child: Text('برای تغییر ترتیب، گزینه را نگه دارید و جابه‌جا کنید.',style: TextStyle(fontSize: 12,color: Color(0xFF286C66))))])), const SizedBox(height: 10), ReorderableListView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: display.length, onReorder: (oldIndex, newIndex) { if (newIndex > oldIndex) newIndex--; final ids = List<dynamic>.from(current); final item = ids.removeAt(oldIndex); ids.insert(newIndex, item); setState(() => _answers[id] = ids); _scheduleSave(id); }, itemBuilder: (context, index) => Padding(key: ValueKey('${id}_${current[index]}'),padding: const EdgeInsets.only(bottom: 8),child: Container(decoration: BoxDecoration(color: Colors.white,borderRadius: BorderRadius.circular(14),border: Border.all(color: const Color(0xFFE1E8EC))),child: ListTile(leading: Container(padding: const EdgeInsets.all(8),decoration: BoxDecoration(color: const Color(0xFFEAF5F4),borderRadius: BorderRadius.circular(8)),child: const Icon(Icons.drag_indicator,color: Color(0xFF168F89))),title: Text(_optionText(display[index]),style: const TextStyle(fontWeight: FontWeight.w700))))))]);
    }
    if (type == 'speaking') {
      final uploading = _audioUploading.contains(id);
      final restored = _answers[id] is Map ? (_answers[id]['file_name'] ?? '').toString() : '';
      final name = _audioNames[id] ?? (restored.isNotEmpty ? restored : null);
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF5FAF9),
          border: Border.all(color: const Color(0xFFE2E8ED)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('پاسخ گفتاری',style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text(
              'پاسخ خود را ضبط کنید و فایل صوتی را از دستگاه انتخاب و ارسال کنید. فایل در پاسخ‌نامه ذخیره می‌شود.',
              style: TextStyle(fontSize: 12,height: 1.7,color: Color(0xFF77858E)),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: FilledButton.icon(onPressed: uploading ? null : (_recording.contains(id) ? () => _stopSpeakingRecording(id) : () => _startSpeakingRecording(id)), icon: Icon(_recording.contains(id) ? Icons.stop_circle : Icons.mic), label: Text(_recording.contains(id) ? 'توقف ضبط' : 'ضبط پاسخ'))),
              const SizedBox(width: 8), Expanded(child: OutlinedButton.icon(onPressed: uploading ? null : () => _uploadSpeakingAudio(id), icon: const Icon(Icons.upload_file), label: Text(uploading ? 'در حال ارسال...' : 'انتخاب فایل'))),
            ]),
            if(_recordedPaths.containsKey(id)) ...[
              const SizedBox(height: 10),
              Row(children: [Expanded(child: OutlinedButton.icon(onPressed: () async { await _audioPlayer.stop(); await _audioPlayer.setFilePath(_recordedPaths[id]!); await _audioPlayer.play(); },icon: const Icon(Icons.play_arrow),label: const Text('پخش ضبط'))),const SizedBox(width: 8),Expanded(child: FilledButton.icon(onPressed: uploading ? null : () => _sendRecordedSpeaking(id),icon: const Icon(Icons.cloud_upload),label: Text(uploading ? 'در حال ارسال...' : 'ارسال پاسخ')))])
            ],
            if(name!=null) ...[
              const SizedBox(height: 6),
              Text('فایل ذخیره‌شده: $name',style: const TextStyle(color: Color(0xFF168F89),fontSize: 11)),
            ],
          ],
        ),
      );
    }
    if (type == 'multiple_choice' || type == 'true_false') {
      final values = type == 'true_false' ? <Map<String, dynamic>>[
        {'id': 'true', 'text': 'True'},
        {'id': 'false', 'text': 'False'},
      ] : options;
      return Column(
        children: values.asMap().entries.map((entry) {
          final value = _optionId(entry.value, entry.key);
          final selected = _answers[id]?.toString() == value;
          return Padding(padding: const EdgeInsets.only(bottom: 9), child: InkWell(borderRadius: BorderRadius.circular(16), onTap: () { setState(() => _answers[id] = value); _scheduleSave(id); }, child: AnimatedContainer(duration: const Duration(milliseconds: 180), padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: selected ? const Color(0xFFE5F7F4) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: selected ? const Color(0xFF138C80) : const Color(0xFFE2E8ED), width: selected ? 1.8 : 1)), child: Row(children: [Container(width: 24,height: 24, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? const Color(0xFF138C80) : Colors.grey),color: selected ? const Color(0xFF138C80) : Colors.transparent), child: selected ? const Icon(Icons.check,color: Colors.white,size: 15) : null), const SizedBox(width: 12), Expanded(child: Text(_optionText(entry.value), style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w500, fontSize: 16), textDirection: TextDirection.rtl)), if(selected) const SizedBox.shrink()]))));
        }).toList(),
      );
    }
    final controller = _textControllers.putIfAbsent(id, () {
      final current = _answers[id]?.toString() ?? '';
      return TextEditingController(text: current);
    });
    return TextField(
      controller: controller,
      minLines: type == 'written' ? 4 : 2,
      maxLines: 8,
      textDirection: TextDirection.rtl,
      onChanged: (value) { _answers[id] = value; _scheduleSave(id); },
      decoration: InputDecoration(
        hintText: type == 'listening'
            ? 'پاسخ خود را درباره محتوای شنیداری بنویسید...'
            : 'پاسخ خود را بنویسید...',
        filled: true,
        fillColor: const Color(0xFFF8FAFB),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFE2E8ED))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFFE2E8ED))),
      ),
    );
  }

  Future<void> _confirmExit() async {
    if (!_attemptStarted || _completed || _submitting) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('خروج و ثبت نهایی آزمون'),
        content: const Text(
          'با خروج از آزمون، امکان ورود مجدد و تغییر پاسخ‌ها را نخواهید داشت. '
          'پاسخ‌های ثبت‌شده ذخیره می‌شوند و آزمون به‌صورت نهایی ارسال خواهد شد. ادامه می‌دهید؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('لغو و بازگشت به آزمون'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأیید و ثبت نهایی'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _submitExam(autoSubmit: true, exitAfterSubmit: true);
    }
  }

  Future<void> _submitExam({
    bool autoSubmit = false,
    bool exitAfterSubmit = false,
  }) async {
    if (_submitting || _completed) return;
    if (!autoSubmit) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('ثبت نهایی آزمون'),
          content: const Text('بعد از ثبت نهایی امکان تغییر پاسخ‌ها وجود ندارد. ادامه می‌دهید؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('بازگشت')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('ثبت آزمون')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _submitting = true);
    try {
      await _flushAnswers();
      final submittedAnswers = <Map<String, dynamic>>[];
      for (final question in _questions) {
        final questionId = int.tryParse(question['id'].toString());
        if (questionId == null) continue;
        final answer = _answers[questionId];
        String answerText = '';
        if (answer != null && answer != 'audio') {
          final type = (question['question_type'] ?? '').toString();
          if (type == 'multiple_choice') {
            final options = _options(question['options_json'] ?? question['options']);
            final selected = options.where((option) =>
                _optionId(option, options.indexOf(option)) == answer.toString());
            answerText = selected.isEmpty ? answer.toString() : _optionText(selected.first);
          } else if (type == 'true_false') {
            answerText = answer.toString();
          } else if (answer is String) {
            answerText = answer;
          } else {
            answerText = jsonEncode(answer);
          }
        }
        submittedAnswers.add({
          'question_id': questionId,
          'answer_text': answerText,
        });
      }

      // Create the response once; keep its ID so failed audio uploads can be retried
      // without creating a duplicate response row.
      if (_responseId == null) {
        final response = await ParseApi.post('exam-responses', {
          'exam_id': widget.examId,
          'answers': submittedAnswers,
        });
        _responseId = int.tryParse(
          (response['response_id'] ?? ParseApi.dataMap(response)['response_id'] ?? '').toString(),
        );
        if (_responseId == null) {
          throw ApiException('آزمون ارسال شد اما شناسه پاسخ‌نامه از سرور دریافت نشد.');
        }
        _result ??= <String, dynamic>{};
      }

      // Audio files are uploaded only after the response rows exist.
      for (final entry in _recordedPaths.entries) {
        final file = File(entry.value);
        if (!await file.exists()) continue;
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        await ParseApi.uploadFile(
          'exam-responses/$_responseId/audio',
          bytes: bytes,
          filename: file.uri.pathSegments.last,
          fields: {'question_id': entry.key.toString()},
        );
      }
      _timer?.cancel();
      if (!mounted) return;
      setState(() {
        _result ??= <String, dynamic>{};
        _completed = true;
        _attemptStarted = false;
        _submitting = false;
      });
      if (exitAfterSubmit && mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final timer in _saveTimers.values) { timer.cancel(); }
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    _audioPlayer.dispose();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_attemptStarted || _completed,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _attemptStarted && !_completed) {
          _confirmExit();
        }
      },
      child: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F8FA),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'بازگشت',
            icon: const Icon(Icons.arrow_back),
            onPressed: _confirmExit,
          ),
          title: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
                : _waitingForStart
                    ? _waitingView()
                    : _completed
                        ? _resultView()
                        : _examView(),
      ),
      ),
    );
  }

  Widget _waitingView() {
    final remaining = _startsAt == null
        ? Duration.zero
        : _startsAt!.difference(DateTime.now());
    final safeRemaining = remaining.isNegative ? Duration.zero : remaining;
    final days = safeRemaining.inDays;
    final hours = _faDigits(safeRemaining.inHours.remainder(24).toString().padLeft(2, '0'));
    final minutes = _faDigits(safeRemaining.inMinutes.remainder(60).toString().padLeft(2, '0'));
    final seconds = _faDigits(safeRemaining.inSeconds.remainder(60).toString().padLeft(2, '0'));
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE3E9ED)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_clock_outlined, size: 52, color: Color(0xFF168F89)),
              const SizedBox(height: 16),
              const Text('آزمون هنوز فعال نشده است',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              const Text('به محض رسیدن زمان شروع، سؤال‌های آزمون به‌صورت خودکار نمایش داده می‌شوند.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF77858E), height: 1.7)),
              const SizedBox(height: 20),
              Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (days > 0) ...[
                      Text(
                        '${_faDigits(days.toString())} روز',
                        style: const TextStyle(
                          color: Color(0xFF168F89),
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      '$hours:$minutes:$seconds',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        color: Color(0xFF168F89),
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              const Text('زمان باقی‌مانده تا شروع آزمون',
                  style: TextStyle(color: Color(0xFF77858E), fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _examView() {
    final question = _questions[_index];
    final questionId = int.tryParse(question['id'].toString()) ?? 0;
    final type = (question['question_type'] ?? 'written').toString();
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          color: Colors.white,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('سؤال ${_index + 1} از ${_questions.length}', style: const TextStyle(fontWeight: FontWeight.w800)),
              Row(children: [
                const Icon(Icons.timer_outlined, size: 18, color: Color(0xFF168F89)),
                const SizedBox(width: 6),
                Text(_timeLabel, textDirection: TextDirection.ltr, style: TextStyle(fontWeight: FontWeight.w900, color: _remaining.inMinutes < 5 ? Colors.red : const Color(0xFF168F89))),
              ]),
            ],
          ),
        ),
        LinearProgressIndicator(value: (_index + 1) / _questions.length, minHeight: 3, color: const Color(0xFF168F89), backgroundColor: const Color(0xFFE8EEEE)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE3E9ED)), borderRadius: BorderRadius.circular(8)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(_typeLabel(type), style: const TextStyle(color: Color(0xFF168F89), fontSize: 12, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
                  if ((question['audio_url'] ?? '').toString().trim().isNotEmpty) ...[
                    Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF0F7F7),borderRadius: BorderRadius.circular(18),border: Border.all(color: const Color(0xFFDDEBEA))),child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,children: [Row(children: [const Icon(Icons.headphones_rounded,color: Color(0xFF138C80)),const SizedBox(width: 8),const Expanded(child: Text('فایل شنیداری',style: TextStyle(fontWeight: FontWeight.w800))),Text('${2 - (_audioPlayCounts[questionId] ?? 0)} بار',style: const TextStyle(fontSize: 11,color: Color(0xFF6A8280)))]),const SizedBox(height: 12),Row(children: List.generate(24,(i)=>Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1),child: Container(height: [8.0,13.0,18.0,10.0,20.0,12.0,16.0,7.0,14.0,19.0,10.0,16.0,9.0,20.0,13.0,7.0,15.0,18.0,11.0,8.0,17.0,12.0,19.0,9.0][i],decoration: BoxDecoration(color: const Color(0xFF52B5A8),borderRadius: BorderRadius.circular(3))))))),const SizedBox(height: 12),FilledButton.icon(onPressed: (_audioPlayCounts[questionId] ?? 0) >= 2 || _audioLoading.contains(questionId) ? null : () => _playAudioPrompt(questionId, question['audio_url'].toString()),icon: _audioLoading.contains(questionId) ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.play_arrow_rounded),label: Text(_audioLoading.contains(questionId) ? 'در حال دریافت و آماده‌سازی...' : 'پخش داخل برنامه'))])),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    (question['question_text'] ??
                            question['question'] ??
                            question['text'] ??
                            question['prompt'] ??
                            question['body'] ??
                            '')
                        .toString(),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      height: 1.8,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _questionInput(question),
                ]),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          color: Colors.white,
          child: Row(children: [
            OutlinedButton(
              onPressed: _index > 0 ? () async { await _audioPlayer.stop(); if (mounted) setState(() {_playingPromptId=null;_promptPlaying=false;_index--;}); } : null,
              child: const Text('قبلی'),
            ),
            const Spacer(),
            Text((_answers.containsKey(questionId) || _audioNames.containsKey(questionId)) ? 'پاسخ ثبت شده' : 'بدون پاسخ', style: const TextStyle(color: Color(0xFF77858E), fontSize: 12)),
            const Spacer(),
            if (_index < _questions.length - 1)
              FilledButton(onPressed: () async { await _audioPlayer.stop(); if (mounted) setState(() {_playingPromptId=null;_promptPlaying=false;_index++;}); }, child: const Text('بعدی'))
            else
              FilledButton(
                onPressed: _submitting ? null : () => _submitExam(),
                child: Text(_submitting ? 'در حال ثبت...' : 'ثبت نهایی'),
              ),
          ]),
        ),
      ],
    );
  }

  Widget _resultView() {
    final grading = _result?['grading'] is Map
        ? Map<String, dynamic>.from(_result!['grading'] as Map)
        : <String, dynamic>{};
    final score = grading['score'] ?? grading['total_score'] ?? _result?['score'] ?? 'در انتظار تصحیح';
    final total = grading['max_score'] ?? grading['total_points'] ?? _result?['total_points'] ?? '—';
    final pending = grading['pending_manual_review'] ?? grading['pending'] ?? 0;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE3E9ED)), borderRadius: BorderRadius.circular(8)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_outline, size: 54, color: Color(0xFF168F89)),
            const SizedBox(height: 16),
            const Text('آزمون با موفقیت ثبت شد', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Text('نمره: $score از $total', style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 8),
            Text(pending > 0 ? '$pending پاسخ برای بررسی مدرس باقی مانده است.' : 'همه پاسخ‌ها به‌صورت خودکار بررسی شدند.'),
            const SizedBox(height: 20),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بازگشت به آزمون‌ها')),
          ]),
        ),
      ),
    );
  }
}
