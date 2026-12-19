import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import 'student_exam_page.dart';
import 'exams_page.dart';
import 'exercises_page.dart';
import 'dashboard_navigation.dart';

const _ink = Color(0xFF152238);
const _muted = Color(0xFF777982);
const _mint = Color(0xFF08CDBB);
const _mintDeep = Color(0xFF008E70);
const _line = Color(0xFFEEF0F3);
const _boxBg = Color(0xFFFAFBFC);
const _softMint = Color(0xFFE7FBF7);

String _faNumber(Object? value) {
  const digits=['۰','۱','۲','۳','۴','۵','۶','۷','۸','۹'];
  return value.toString().replaceAllMapped(RegExp(r'[0-9]'),(m)=>digits[int.parse(m[0]!)]);
}
DateTime? _homeDate(Object? value) {
  if(value==null)return null;
  final raw=value.toString().trim();
  if(raw.isEmpty)return null;
  return DateTime.tryParse(raw.replaceFirst(' ','T'));
}

List<Map<String,dynamic>> _latestRunExams(List<Map<String,dynamic>> exams) {
  final runNumbers = exams.map((e) => int.tryParse((e['run_number'] ?? '').toString())).whereType<int>().toList();
  if (runNumbers.isNotEmpty) {
    final latest = runNumbers.reduce((a, b) => a > b ? a : b);
    return exams.where((e) => int.tryParse((e['run_number'] ?? '').toString()) == latest).toList();
  }
  final runIds = exams.map((e) => int.tryParse((e['run_id'] ?? '').toString())).whereType<int>().toList();
  if (runIds.isEmpty) return exams;
  final latest = runIds.reduce((a, b) => a > b ? a : b);
  return exams.where((e) => int.tryParse((e['run_id'] ?? '').toString()) == latest).toList();
}

String _jalaliDate(DateTime date) {
  final gy=date.year,gm=date.month,gd=date.day;
  const gdm=[0,31,59,90,120,151,181,212,243,273,304,334];
  var jy=gy<=1600?0:979;
  final year=gy<=1600?gy-621:gy-1600;
  final gy2=gm>2?year+1:year;
  var days=365*year+((gy2+3)~/4)-((gy2+99)~/100)+((gy2+399)~/400)-80+gd+gdm[gm-1];
  jy+=33*(days~/12053);days%=12053;
  jy+=4*(days~/1461);days%=1461;
  if(days>365){jy+=(days-1)~/365;days=(days-1)%365;}
  final jm=days<186?1+days~/31:7+(days-186)~/30;
  final jd=1+(days<186?days%31:(days-186)%30);
  return '${_faNumber(jy)}/${_faNumber(jm.toString().padLeft(2,'0'))}/${_faNumber(jd.toString().padLeft(2,'0'))}';
}

class _HomeCourseData {
  final Map<String,dynamic> dashboard;
  final List<Map<String,dynamic>> exams;
  const _HomeCourseData(this.dashboard,this.exams);
  int get completed=>exams.where((e)=>(int.tryParse('${e['response_count']??0}'.toString())??0)>0).length;
  int get total=>12;
  int get remaining=>math.max(0,total-completed);
  double get remainingRatio=>remaining/total;
  String get courseTitle {
    final classes=dashboard['data'] is Map?(dashboard['data'] as Map)['classes']:null;
    if(classes is List&&classes.isNotEmpty&&classes.first is Map){
      final title=(classes.first as Map)['title']?.toString().trim();
      if(title!=null&&title.isNotEmpty)return title;
    }
    return 'دوره آموزشی';
  }
  int? _sectionNumber(Map<String,dynamic> exam) {
    for (final key in ['section_no','section_number','section_order','section_index']) {
      final value = int.tryParse((exam[key] ?? '').toString());
      if (value != null && value >= 1 && value <= total) return value;
    }
    final title = (exam['section_title'] ?? '').toString();
    final match = RegExp(r'(?:بخش|section)?\s*([0-9۰-۹]{1,2})', caseSensitive: false).firstMatch(title);
    if (match != null) {
      final raw = match.group(1)!.replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '۰۱۲۳۴۵۶۷۸۹'.indexOf(m[0]!).toString());
      final value = int.tryParse(raw);
      if (value != null && value >= 1 && value <= total) return value;
    }
    return null;
  }

  bool _hasSubmittedResponse(Map<String,dynamic> exam) {
    final count = int.tryParse((exam['response_count'] ?? 0).toString()) ?? 0;
    final status = (exam['response_status'] ?? exam['response_state'] ?? '').toString().toLowerCase();
    return count > 0 || ['submitted','grading','needs_review','graded','completed'].contains(status)
        || exam['availability'] == 'completed';
  }

  List<Color> get sectionColors {
    final bySection = <int,Map<String,dynamic>>{};
    final unnumbered = <Map<String,dynamic>>[];
    for (final exam in exams) {
      final section = _sectionNumber(exam);
      if (section == null) {
        unnumbered.add(exam);
      } else {
        bySection[section] = exam;
      }
    }
    // Older API records may not contain section_no. Keep their stable API order
    // and map them to the remaining circles instead of silently losing them.
    var fallbackSection = 1;
    for (final exam in unnumbered) {
      while (bySection.containsKey(fallbackSection) && fallbackSection <= total) {
        fallbackSection++;
      }
      if (fallbackSection > total) break;
      bySection[fallbackSection++] = exam;
    }

    return List.generate(total,(i){
      final exam = bySection[i+1];
      if (exam == null) return const Color(0xFFE2E5E9);
      if (_hasSubmittedResponse(exam)) return const Color(0xFF18A66A);

      final due = _homeDate(exam['due_at']);
      final start = _homeDate(exam['start_at']);
      final now = DateTime.now();
      final availability = (exam['availability'] ?? '').toString().toLowerCase();
      final assignmentStatus = (exam['assignment_status'] ?? '').toString().toLowerCase();

      if (availability == 'expired' || (due != null && now.isAfter(due))) {
        return const Color(0xFFE34D59); // مهلت تمام‌شده
      }
      if (['cancelled','canceled','disabled','inactive'].contains(assignmentStatus)) {
        return const Color(0xFFE2E5E9); // غیرفعال
      }
      if (availability == 'upcoming' || (start != null && now.isBefore(start))) {
        final startsIn = (start ?? due)?.difference(now);
        if (startsIn != null && startsIn <= const Duration(hours: 24)) {
          return const Color(0xFF8B5CF6); // نزدیک به شروع؛ تا ۲۴ ساعت آینده
        }
        return const Color(0xFF60A5FA); // زمان‌بندی‌شده؛ بیش از ۲۴ ساعت مانده
      }
      if (availability == 'available' ||
          (start != null && !now.isBefore(start)) ||
          (start == null && (due == null || !now.isAfter(due)))) {
        return const Color(0xFFF29A28); // در حال حاضر قابل شرکت
      }
      return const Color(0xFFE2E5E9);
    });
  }
}


class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(7, 16, 7, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: const [
                _GreetingBanner(),
                SizedBox(height: 14),
                _WeeklyStats(),
                SizedBox(height: 18),
                _TopDashboard(),
                SizedBox(height: 20),
                _NextExamCard(),
                SizedBox(height: 30),
                _PracticesHeader(),
                SizedBox(height: 18),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 9),
                  child: _PracticeCarousel(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GreetingBanner extends StatefulWidget {
  const _GreetingBanner();
  @override State<_GreetingBanner> createState()=>_GreetingBannerState();
}
class _GreetingBannerState extends State<_GreetingBanner>{
  String _name='دانش‌آموز';
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{try{final data=await ParseApi.get('auth/me');final user=data['user'];final name=(user is Map?(user['name']??user['username']):null)?.toString();if(name!=null&&name.trim().isNotEmpty&&mounted)setState(()=>_name=name);}catch(_) {}}
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.fromLTRB(16,15,16,15),decoration:BoxDecoration(color:_ink,borderRadius:BorderRadius.circular(22)),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('سلام، $_name!',style:const TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w900)),const SizedBox(height:5),const Text('مسیر یادگیری و فعالیت‌های آموزشی تو.',style:TextStyle(color:Color(0xFFBBD7D0),fontSize:11))])),Container(width:42,height:42,decoration:BoxDecoration(color:_mint.withValues(alpha:.2),shape:BoxShape.circle),child:const Icon(Icons.auto_awesome_rounded,color:_mint,size:23))]));
}

class _WeeklyStats extends StatefulWidget {
  const _WeeklyStats();
  @override State<_WeeklyStats> createState()=>_WeeklyStatsState();
}
class _WeeklyStatsState extends State<_WeeklyStats>{
  int _examCount=0,_activityCount=0,_bookCount=0;bool _loading=true;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{
      final r=await Future.wait([ParseApi.get('student/exams'),ParseApi.get('student/exercises'),ParseApi.get('student/books')]);
      final exams=_latestRunExams(ParseApi.dataList(r[0])),exercises=ParseApi.dataList(r[1]),books=ParseApi.dataList(r[2]);
      if(!mounted)return;
      setState((){
        _examCount=exams.where((e)=>(int.tryParse('${e['response_count']??0}'.toString())??0)==0&&e['availability']!='expired').length;
        _activityCount=exercises.where((e)=>e['submission_id']==null).length;
        _bookCount=books.length;_loading=false;
      });
    }catch(_){if(mounted)setState(()=>_loading=false);}
  }
  @override Widget build(BuildContext context)=>Row(children:[
    Expanded(child:_StatPill(value:_loading?'…':_faNumber(_examCount),label:'آزمون فعال',icon:Icons.quiz_outlined)),
    const SizedBox(width:7),Expanded(child:_StatPill(value:_loading?'…':_faNumber(_activityCount),label:'تمرین و تکلیف',icon:Icons.assignment_outlined)),
    const SizedBox(width:7),Expanded(child:_StatPill(value:_loading?'…':_faNumber(_bookCount),label:'منابع آموزشی',icon:Icons.menu_book_rounded)),
  ]);
}

class _StatPill extends StatelessWidget {
  final String value, label; final IconData icon;
  const _StatPill({required this.value,required this.label,required this.icon});
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.symmetric(vertical:12,horizontal:5),decoration:BoxDecoration(color:_boxBg,borderRadius:BorderRadius.circular(17),border:Border.all(color:_line)),child:Column(children:[Icon(icon,color:_mint,size:20),const SizedBox(height:5),Text(value,style:const TextStyle(color:_ink,fontSize:15,fontWeight:FontWeight.w900)),const SizedBox(height:2),Text(label,textAlign:TextAlign.center,style:const TextStyle(color:_muted,fontSize:9))]));
}

// ─── Top dashboard ─────────────────────────────────────────────────────

class _TopDashboard extends StatelessWidget {
  const _TopDashboard();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 293,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: const [
          // In RTL, the first child is placed on the right.
          Expanded(flex: 9, child: _CourseCard()),
          SizedBox(width: 7),
          Expanded(flex: 5, child: _ProgressColumn()),
        ],
      ),
    );
  }
}

class _ProgressColumn extends StatelessWidget {
  const _ProgressColumn();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        Expanded(child: _BookProgressCard()),
        SizedBox(height: 8),
        Expanded(child: _LevelCard()),
      ],
    );
  }
}

class _Surface extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const _Surface({
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _boxBg,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: _line, width: .8),
      ),
      child: child,
    );
  }
}

class _BookProgressCard extends StatefulWidget {
  const _BookProgressCard();
  @override State<_BookProgressCard> createState()=>_BookProgressCardState();
}
class _BookProgressCardState extends State<_BookProgressCard>{
  bool _loading=true;int _remaining=12;double _progress=1;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{
      final r=await Future.wait([ParseApi.get('student/dashboard'),ParseApi.get('student/exams')]);
      final dashboard=ParseApi.dataMap(r[0]),exams=_latestRunExams(ParseApi.dataList(r[1]));
      final completed=exams.where((e)=>(int.tryParse('${e['response_count']??0}'.toString())??0)>0).length;
      if(mounted)setState(()=>{_remaining=math.max(0,12-completed),_progress=math.max(0,12-completed)/12,_loading=false});
    }catch(_){if(mounted)setState(()=>_loading=false);}
  }
  @override Widget build(BuildContext context)=>_Surface(padding:const EdgeInsets.symmetric(horizontal:7,vertical:13),child:Column(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
    const Text('باقی‌مانده دوره',maxLines:1,style:TextStyle(color:_muted,fontSize:14,fontWeight:FontWeight.w700)),
    SizedBox(width:126,height:72,child:Stack(alignment:Alignment.center,children:[CustomPaint(size:const Size(126,68),painter:_ProgressArcPainter(progress:_progress)),Positioned(bottom:5,child:Text(_loading?'…':'${_faNumber((_progress*100).round())}٪',style:const TextStyle(color:_ink,fontSize:26,fontWeight:FontWeight.w900)))])),
    Text(_loading?'در حال دریافت':'${_faNumber(_remaining)} آزمون باقی‌مانده',style:const TextStyle(color:_muted,fontSize:12,fontWeight:FontWeight.w700)),
  ]));
}

class _ProgressArcPainter extends CustomPainter {
  final double progress;
  const _ProgressArcPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(5, 4, size.width - 10, size.height * 1.75);
    const start = math.pi;
    const sweep = math.pi;

    final base = Paint()
      ..color = const Color(0xFFEDEFF2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    final active = Paint()
      ..color = _mint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, start, sweep, false, base);
    canvas.drawArc(rect, start, sweep * progress, false, active);
  }

  @override
  bool shouldRepaint(covariant _ProgressArcPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _LevelCard extends StatefulWidget {
  const _LevelCard();
  @override State<_LevelCard> createState()=>_LevelCardState();
}
class _LevelCardState extends State<_LevelCard>{
  String _level='—';
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{try{final r=await ParseApi.get('student/dashboard');final d=ParseApi.dataMap(r);final student=d['student'];if(mounted&&student is Map)setState(()=>_level=(student['level']??'—').toString());}catch(_){}}
  @override Widget build(BuildContext context)=>_Surface(padding:const EdgeInsets.symmetric(horizontal:8,vertical:12),child:Column(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
    const Text('سطح شما',style:TextStyle(color:_muted,fontSize:14,fontWeight:FontWeight.w700)),
    Row(mainAxisAlignment:MainAxisAlignment.center,children:[const Icon(Icons.spa_rounded,color:_mint,size:22),Container(padding:const EdgeInsets.symmetric(horizontal:13,vertical:8),decoration:BoxDecoration(color:_softMint,borderRadius:BorderRadius.circular(13)),child:Text(_level,style:const TextStyle(color:_mintDeep,fontSize:22,fontWeight:FontWeight.w900))),const Icon(Icons.spa_rounded,color:_mint,size:22)]),
    const SizedBox(height:2),
  ]));
}

String _homeLanguageImage(Map<String, dynamic> dashboard) {
  // Match the language shown in the account page: student.language.
  // Class and dashboard language fields remain fallbacks for older API shapes.
  final student = dashboard['student'] is Map
      ? Map<String, dynamic>.from(dashboard['student'] as Map)
      : <String, dynamic>{};
  final data = dashboard['data'] is Map
      ? Map<String, dynamic>.from(dashboard['data'] as Map)
      : dashboard;
  final classes = data['classes'] ?? dashboard['classes'];
  final course = classes is List && classes.isNotEmpty && classes.first is Map
      ? Map<String, dynamic>.from(classes.first as Map)
      : <String, dynamic>{};

  final candidates = [
    student['language'],
    course['language'],
    data['language'],
    data['language_code'],
    data['course_language'],
    data['target_language'],
    course['language_code'],
    course['course_language'],
    course['target_language'],
  ];

  final language = candidates
      .where((value) => value != null)
      .map((value) => value.toString().trim().toLowerCase())
      .firstWhere((value) => value.isNotEmpty, orElse: () => '');

  if (RegExp(r'^(en|eng|english)([-_].*)?$').hasMatch(language) ||
      language.contains('انگلی')) {
    return 'assets/images/english_home.png';
  }
  if (RegExp(r'^(de|deu|ger|german)([-_].*)?$').hasMatch(language) ||
      language.contains('آلمان')) {
    return 'assets/images/german_home.png';
  }
  if (RegExp(r'^(fr|fra|fre|french)([-_].*)?$').hasMatch(language) ||
      language.contains('فرانس')) {
    return 'assets/images/french_home.png';
  }

  return 'assets/images/home_illustration.png';
}

class _CourseCard extends StatefulWidget {
  const _CourseCard();
  @override State<_CourseCard> createState()=>_CourseCardState();
}
class _CourseCardState extends State<_CourseCard>{
  bool _loading=true;String _title='دوره آموزشی';String _homeImage='assets/images/home_illustration.png';int _next=1;
  List<Color> _colors=List.filled(12,const Color(0xFFE2E5E9));
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{
      final r=await Future.wait([ParseApi.get('student/dashboard'),ParseApi.get('student/exams')]);
      final dashboard=ParseApi.dataMap(r[0]),exams=_latestRunExams(ParseApi.dataList(r[1]));
      final courseTitle=((){final c=dashboard['classes'];if(c is List&&c.isNotEmpty&&c.first is Map){final t=(c.first as Map)['title']?.toString().trim();if(t!=null&&t.isNotEmpty)return t;}return 'دوره آموزشی';})();
      final completed=exams.where((e)=>(int.tryParse('${e['response_count']??0}'.toString())??0)>0).length;
      final data=_HomeCourseData(r[0],exams);
      if(mounted)setState(()=>{_title=courseTitle,_homeImage=_homeLanguageImage(dashboard),_next=(completed+1).clamp(1,12),_colors=data.sectionColors,_loading=false});
    }catch(_){if(mounted)setState(()=>_loading=false);}
  }
  @override Widget build(BuildContext context)=>_Surface(padding:const EdgeInsets.fromLTRB(16,17,16,14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(_loading?'در حال دریافت دوره…':_title,maxLines:2,overflow:TextOverflow.ellipsis,textAlign:TextAlign.right,style:const TextStyle(color:_muted,fontSize:16,fontWeight:FontWeight.w700)),
        const SizedBox(height:12),
        Text('آزمون ${_faNumber(_next)} از ${_faNumber(12)}',textAlign:TextAlign.right,style:const TextStyle(color:_ink,fontSize:22,fontWeight:FontWeight.w900)),
      ])),
      const SizedBox(width:4),
      SizedBox(width:82,height:86,child:Image.asset(_homeImage,fit:BoxFit.contain,alignment:Alignment.topCenter,errorBuilder:(_,__,___)=>const Icon(Icons.menu_book_rounded,size:60,color:_mint))),
    ]),
    const Spacer(),
    SizedBox(height:76,child:GridView.builder(
      physics:const NeverScrollableScrollPhysics(),padding:EdgeInsets.zero,
      itemCount:12,gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:6,mainAxisSpacing:9,crossAxisSpacing:8,childAspectRatio:1),
      itemBuilder:(context,index)=>Center(child:Container(width:23,height:23,decoration:BoxDecoration(color:_colors[index],shape:BoxShape.circle,border:Border.all(color:_colors[index]==const Color(0xFFE2E5E9)?const Color(0xFFD4D9DE):Colors.transparent,width:1)))),
    )),
    const SizedBox(height:8),
    const Text('وضعیت آزمون‌های دوره',textAlign:TextAlign.center,style:TextStyle(color:_muted,fontSize:10,fontWeight:FontWeight.w600)),
  ]));
}

// ─── Next exam ─────────────────────────────────────────────────────────

class _NextExamCard extends StatefulWidget {
  const _NextExamCard();
  @override State<_NextExamCard> createState()=>_NextExamCardState();
}
class _NextExamCardState extends State<_NextExamCard>{
  bool _expanded=false,_loading=true;
  List<Map<String,dynamic>> _exams=[];
  Timer? _timer;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{final response=await ParseApi.get('student/exams');final rows=_latestRunExams(ParseApi.dataList(response));
      if(!mounted)return;setState(()=>{_exams=rows,_loading=false});
      _timer?.cancel();_timer=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState((){});});
    }catch(_){if(mounted)setState(()=>_loading=false);}
  }
  DateTime? _date(dynamic value)=>_homeDate(value);
  Map<String,dynamic>? get _next{
    final now=DateTime.now();
    final pending=_exams.where((e)=>(int.tryParse('${e['response_count']??0}'.toString())??0)==0&&e['availability']!='expired'&&(_date(e['due_at'])==null||!now.isAfter(_date(e['due_at'])!))).toList();
    pending.sort((a,b)=>(_date(a['start_at'])??DateTime.fromMillisecondsSinceEpoch(0)).compareTo(_date(b['start_at'])??DateTime.fromMillisecondsSinceEpoch(0)));
    return pending.isEmpty?null:pending.first;
  }
  bool get _isAvailable{final e=_next;if(e==null)return false;final start=_date(e['start_at']);final due=_date(e['due_at']);final now=DateTime.now();return (e['availability']=='available'||(start!=null&&!now.isBefore(start)))&&(due==null||!now.isAfter(due));}
  String _countdown(DateTime? target){
    if(target==null)return 'زمان شروع مشخص نشده';
    final d=target.difference(DateTime.now());if(d.isNegative)return 'اکنون قابل شرکت است';
    final days=d.inDays,h=d.inHours.remainder(24),m=d.inMinutes.remainder(60),sec=d.inSeconds.remainder(60);
    final parts=<String>[];if(days>0)parts.add('${_faNumber(days)} روز');parts.add('${_faNumber(h.toString().padLeft(2,'0'))}:${_faNumber(m.toString().padLeft(2,'0'))}:${_faNumber(sec.toString().padLeft(2,'0'))}');
    return parts.join(' و ');
  }
  void _open(Map<String,dynamic> exam){
    final id=int.tryParse('${exam['id']??''}');if(id==null)return;
    Navigator.push(context,MaterialPageRoute(builder:(_)=>StudentExamPage(examId:id,title:(exam['title']??'آزمون').toString())));
  }
  @override void dispose(){_timer?.cancel();super.dispose();}
  @override Widget build(BuildContext context){
    final exam=_next;final start=exam==null?null:_date(exam['start_at']);final due=exam==null?null:_date(exam['due_at']);
    final title=exam==null?'آزمون فعالی ندارید':(exam['title']??'آزمون بعدی').toString();
    return _Surface(padding:const EdgeInsets.fromLTRB(19,15,19,14),child:Column(children:[
      Row(children:[
        Container(width:52,height:52,decoration:BoxDecoration(color:_softMint,borderRadius:BorderRadius.circular(16)),child:const Icon(Icons.assignment_outlined,color:_mint,size:31)),
        const SizedBox(width:13),Container(width:1,height:45,color:_line),const SizedBox(width:13),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('آزمون بعدی',style:TextStyle(color:_muted,fontSize:12,fontWeight:FontWeight.w700)),
          const SizedBox(height:3),Text(_loading?'در حال دریافت…':title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:_ink,fontSize:16,fontWeight:FontWeight.w900)),
          const SizedBox(height:3),Text(exam==null?'': 'مهلت شرکت: ${due==null?'نامشخص':_jalaliDate(due)}',style:const TextStyle(color:_muted,fontSize:11)),
        ])),
      ]),
      const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Divider(height:1,color:_line)),
      Row(children:[
        Expanded(child:Text(exam==null?(_loading?'در حال دریافت اطلاعات آزمون…':'در حال حاضر آزمون منتشرشده‌ای ندارید'):_isAvailable?'آزمون اکنون فعال است': 'شروع آزمون: ${_countdown(start)}',style:const TextStyle(color:_muted,fontSize:12,fontWeight:FontWeight.w700))),
        if(exam!=null)FilledButton(
          onPressed:_isAvailable?()=>_open(exam):null,
          style:FilledButton.styleFrom(backgroundColor:_mintDeep,disabledBackgroundColor:_softMint,foregroundColor:Colors.white,disabledForegroundColor:_mintDeep,padding:const EdgeInsets.symmetric(horizontal:14,vertical:9),minimumSize:const Size(0,36),shape:const StadiumBorder()),
          child:Text(_isAvailable?'شرکت در آزمون':'در انتظار شروع',style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800)),
        ),
        IconButton(onPressed:()=>setState(()=>_expanded=!_expanded),icon:Icon(_expanded?Icons.keyboard_arrow_up:Icons.keyboard_arrow_down,color:_ink)),
      ]),
      if(_expanded&&exam!=null)Container(width:double.infinity,margin:const EdgeInsets.only(top:10),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14),border:Border.all(color:_line)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        _ExamInfoRow(icon:Icons.menu_book_outlined,title:'بخش دوره',value:(exam['section_title']??'—').toString()),
        const SizedBox(height:7),_ExamInfoRow(icon:Icons.timer_outlined,title:'مدت آزمون',value:'${_faNumber(exam['duration_minutes']??'—')} دقیقه'),
        const SizedBox(height:7),_ExamInfoRow(icon:Icons.quiz_outlined,title:'تعداد سؤال',value:_faNumber(exam['question_count']??'—')),
      ])),
    ]));
  }
}

class _ExamInfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _ExamInfoRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: _mintDeep, size: 17),
        const SizedBox(width: 7),
        Text(
          '$title: ',
          style: const TextStyle(
            color: _muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: _ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Practice section ──────────────────────────────────────────────────

class _PracticesHeader extends StatelessWidget {
  const _PracticesHeader();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _PracticeCarousel extends StatelessWidget {
  const _PracticeCarousel();

  @override
  Widget build(BuildContext context) => const _PracticeHub();
}

class _PracticeHub extends StatefulWidget {
  const _PracticeHub({super.key});
  @override State<_PracticeHub> createState()=>_PracticeHubState();
}
class _PracticeHubState extends State<_PracticeHub>{
  int _selected=0;bool _loading=true;String? _error;
  List<Map<String,dynamic>> _exams=[],_exercises=[];
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{
      final r=await Future.wait([ParseApi.get('student/exams'),ParseApi.get('student/exercises')]);
      if(!mounted)return;
      setState(()=>{_exams=_latestRunExams(ParseApi.dataList(r[0])),_exercises=ParseApi.dataList(r[1]),_loading=false,_error=null});
    }catch(e){if(mounted)setState(()=>{_loading=false,_error=e.toString()});}
  }
  List<Map<String,dynamic>> get _items=>_selected==0?_exams:_exercises;
  void _openAll(){
    final navigation = DashboardNavigation.maybeOf(context);
    if (navigation != null) {
      navigation.onSelectPage(_selected == 0 ? 1 : 2);
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => _selected == 0 ? const ExamsPage() : const ExercisesPage()));
  }
  void _openExam(Map<String,dynamic> exam){
    final rawId = exam['id'] ?? exam['exam_id'];
    final id = int.tryParse(rawId?.toString() ?? '');
    if(id==null)return;
    Navigator.push(context,MaterialPageRoute(builder:(_)=>StudentExamPage(examId:id,title:(exam['title']??'آزمون').toString())));
  }
  @override Widget build(BuildContext context){
    final items=_items.take(6).toList();
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[
        const Expanded(child:Text('تمرین‌ها و آزمون‌ها',style:TextStyle(color:_ink,fontSize:19,fontWeight:FontWeight.w900,fontFamily:'Estedad'))),
        TextButton(onPressed:_openAll,child:const Text('مشاهده همه',style:TextStyle(color:_mintDeep,fontWeight:FontWeight.w800))),
      ]),
      const SizedBox(height:5),
      const Text('آخرین آزمون‌ها و تمرین‌های منتشرشده',style:TextStyle(color:_muted,fontSize:12,fontFamily:'Estedad')),
      const SizedBox(height:13),
      Container(padding:const EdgeInsets.all(4),decoration:BoxDecoration(color:_boxBg,border:Border.all(color:_line),borderRadius:BorderRadius.circular(16)),child:Row(children:[
        Expanded(child:_tab('آزمون‌ها',0)),Expanded(child:_tab('تکالیف و تمرین‌ها',1)),
      ])),
      const SizedBox(height:13),
      if(_loading)const SizedBox(height:150,child:Center(child:CircularProgressIndicator(color:_mint)))
      else if(_error!=null)Container(height:120,alignment:Alignment.center,child:Text(_error!,textAlign:TextAlign.center,style:const TextStyle(color:_muted)))
      else if(items.isEmpty)Container(height:110,alignment:Alignment.center,decoration:BoxDecoration(color:_boxBg,borderRadius:BorderRadius.circular(16),border:Border.all(color:_line)),child:Text(_selected==0?'آزمونی برای نمایش وجود ندارد':'تمرینی برای نمایش وجود ندارد',style:const TextStyle(color:_muted,fontSize:12)))
      else SizedBox(height:154,child:ListView.separated(
        scrollDirection:Axis.horizontal,clipBehavior:Clip.none,itemCount:items.length,
        separatorBuilder:(_,__)=>const SizedBox(width:10),
        itemBuilder:(context,index){
          final item=items[index];
          final title=(item['title']??item['name']??(_selected==0?'آزمون':'تمرین آموزشی')).toString();
          final done=_selected==0
            ?(int.tryParse('${item['response_count']??0}'.toString())??0)>0
            :(item['submission_id']!=null&&(item['submission_status']??'').toString().isNotEmpty);
          final status=_selected==0
            ?(done?'انجام‌شده':(item['availability']=='expired'?'مهلت تمام‌شده':item['availability']=='available'?'آماده شرکت':'زمان‌بندی‌شده'))
            :(done?'ثبت‌شده':'جدید');
          final color=done?const Color(0xFF168653):(status=='مهلت تمام‌شده'?const Color(0xFFD94B55):_mintDeep);
          return SizedBox(width:MediaQuery.sizeOf(context).width*.68,child:InkWell(
            onTap:()=>_selected==0?_openExam(item):_openAll(),
            borderRadius:BorderRadius.circular(18),
            child:Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:_boxBg,borderRadius:BorderRadius.circular(18),border:Border.all(color:_line)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
              Row(children:[
                Container(width:38,height:38,decoration:BoxDecoration(color:_softMint,borderRadius:BorderRadius.circular(12)),child:Icon(_selected==0?Icons.assignment_outlined:Icons.menu_book_rounded,color:_mintDeep,size:21)),
                const Spacer(),
                Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:color.withOpacity(.09),borderRadius:BorderRadius.circular(20)),child:Text(status,style:TextStyle(color:color,fontSize:10,fontWeight:FontWeight.w800))),
              ]),
              Text(title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:_ink,fontSize:14,fontWeight:FontWeight.w900)),
              Text(_selected==0?'آزمون دوره':(item['level']??'تمرین آموزشی').toString(),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:_muted,fontSize:11)),
            ])),
          ));
        },
      )),
    ]);
  }
  Widget _tab(String label,int index)=>GestureDetector(
    onTap:()=>setState(()=>_selected=index),
    child:AnimatedContainer(duration:const Duration(milliseconds:180),padding:const EdgeInsets.symmetric(vertical:11,horizontal:8),decoration:BoxDecoration(color:_selected==index?_mintDeep:Colors.transparent,borderRadius:BorderRadius.circular(12)),child:Text(label,textAlign:TextAlign.center,style:TextStyle(fontFamily:'Estedad',fontSize:12,fontWeight:FontWeight.w800,color:_selected==index?Colors.white:_muted))),
  );
}

// ─── Kept for compatibility with the existing app ──────────────────────

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    required this.title,
    required this.body,
    super.key,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              title,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              body,
              textDirection: TextDirection.rtl,
              style: const TextStyle(color: _muted, fontSize: 16),
            ),
          ],
        ),
      );
}
