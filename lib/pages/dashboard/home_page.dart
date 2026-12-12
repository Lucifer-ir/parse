import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/api_client.dart';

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
  List<Color> get sectionColors {
    final sorted=[...exams]..sort((a,b)=>(int.tryParse('${a['section_no']??0}'.toString())??0).compareTo(int.tryParse('${b['section_no']??0}'.toString())??0));
    final bySection=<int,Map<String,dynamic>>{};
    for(var i=0;i<sorted.length;i++){
      final section=int.tryParse('${sorted[i]['section_no']??(i+1)}'.toString())??(i+1);
      bySection[section]=sorted[i];
    }
    return List.generate(total,(i){
      final exam=bySection[i+1];
      if(exam==null)return const Color(0xFFE2E5E9);
      if((int.tryParse('${exam['response_count']??0}'.toString())??0)>0)return const Color(0xFF18A66A);
      final due=_homeDate(exam['due_at']);
      if(exam['availability']=='expired')return const Color(0xFFE34D59);
      if(due!=null){
        final now=DateTime.now(),today=DateTime(now.year,now.month,now.day),dueDay=DateTime(due.year,due.month,due.day);
        if(dueDay.isBefore(today))return const Color(0xFFE34D59);
        if(dueDay==today)return const Color(0xFFF29A28);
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
      final exams=ParseApi.dataList(r[0]),exercises=ParseApi.dataList(r[1]),books=ParseApi.dataList(r[2]);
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
      final dashboard=ParseApi.dataMap(r[0]),exams=ParseApi.dataList(r[1]);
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

class _CourseCard extends StatefulWidget {
  const _CourseCard();
  @override State<_CourseCard> createState()=>_CourseCardState();
}
class _CourseCardState extends State<_CourseCard>{
  bool _loading=true;String _title='دوره آموزشی';int _next=1;
  List<Color> _colors=List.filled(12,const Color(0xFFE2E5E9));
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{
      final r=await Future.wait([ParseApi.get('student/dashboard'),ParseApi.get('student/exams')]);
      final dashboard=ParseApi.dataMap(r[0]),exams=ParseApi.dataList(r[1]);
      final courseTitle=((){final c=dashboard['classes'];if(c is List&&c.isNotEmpty&&c.first is Map){final t=(c.first as Map)['title']?.toString().trim();if(t!=null&&t.isNotEmpty)return t;}return 'دوره آموزشی';})();
      final completed=exams.where((e)=>(int.tryParse('${e['response_count']??0}'.toString())??0)>0).length;
      final data=_HomeCourseData(r[0],exams);
      if(mounted)setState(()=>{_title=courseTitle,_next=(completed+1).clamp(1,12),_colors=data.sectionColors,_loading=false});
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
      SizedBox(width:82,height:86,child:Image.asset('assets/images/home_illustration.png',fit:BoxFit.contain,alignment:Alignment.topCenter,errorBuilder:(_,__,___)=>const Icon(Icons.menu_book_rounded,size:60,color:_mint))),
    ]),
    const Spacer(),
    Wrap(spacing:8,runSpacing:10,alignment:WrapAlignment.center,children:[for(final color in _colors)Container(width:13,height:13,decoration:BoxDecoration(color:color,shape:BoxShape.circle))]),
    const SizedBox(height:8),
    const Text('وضعیت آزمون‌های دوره',textAlign:TextAlign.center,style:TextStyle(color:_muted,fontSize:10,fontWeight:FontWeight.w600)),
  ]));
}

// ─── Next exam ─────────────────────────────────────────────────────────

class _NextExamCard extends StatefulWidget {
  const _NextExamCard();

  @override
  State<_NextExamCard> createState() => _NextExamCardState();
}

class _NextExamCardState extends State<_NextExamCard> {
  bool _detailsExpanded = false;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      padding: const EdgeInsets.fromLTRB(21, 13, 21, 12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 57,
                height: 57,
                decoration: BoxDecoration(
                  color: _softMint,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: const Icon(
                  Icons.assignment_outlined,
                  color: _mint,
                  size: 34,
                ),
              ),
              const SizedBox(width: 16),
              Container(width: 1, height: 45, color: _line),
              const SizedBox(width: 15),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'آزمون بعدی',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'جلسه ۶ دوره',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'سه‌شنبه ۱۳ آبان',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 9),
            child: Divider(height: 1, color: _line),
          ),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      setState(() => _detailsExpanded = !_detailsExpanded);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: _ink,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _detailsExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.chevron_left_rounded,
                          size: 22,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'مشاهده جزئیات',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 158),
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  color: _softMint,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 16, color: _ink),
                    SizedBox(width: 7),
                    Text(
                      '۳ روز دیگر',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: _detailsExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: const _ExamDetails(),
          ),
        ],
      ),
    );
  }
}

class _ExamDetails extends StatelessWidget {
  const _ExamDetails();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _line),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'اطلاعات آزمون',
            style: TextStyle(
              color: _ink,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 9),
          _ExamInfoRow(
            icon: Icons.menu_book_outlined,
            title: 'محتوا',
            value: 'مطالب جلسات ۱ تا ۶',
          ),
          SizedBox(height: 7),
          _ExamInfoRow(
            icon: Icons.timer_outlined,
            title: 'مدت آزمون',
            value: '۳۰ دقیقه',
          ),
          SizedBox(height: 7),
          _ExamInfoRow(
            icon: Icons.quiz_outlined,
            title: 'نوع آزمون',
            value: 'چهارگزینه‌ای و تشریحی',
          ),
        ],
      ),
    );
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

  @override
  State<_PracticeHub> createState() => _PracticeHubState();
}

class _PracticeHubState extends State<_PracticeHub> {
  int _selected = 0;
  final List<String> _skills = const ['اسپیکینگ', 'لیسنینگ', 'رایتینگ', 'ریدینگ', 'گرامر', 'واژگان'];

  final List<IconData> _icons = const [
    Icons.mic_rounded, Icons.headphones_rounded, Icons.edit_note_rounded,
    Icons.menu_book_rounded, Icons.rule_rounded, Icons.translate_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = width * .74;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('تمرین‌ها و آزمون‌ها',
                style: TextStyle(color: _ink, fontSize: 19, fontWeight: FontWeight.w900, fontFamily: 'Estedad')),
            ),
            FilledButton(
              onPressed: () {},
              style: FilledButton.styleFrom(
                backgroundColor: _softMint, foregroundColor: _mintDeep,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: const Size(0, 34), shape: const StadiumBorder(),
              ),
              child: const Text('همه', style: TextStyle(fontFamily: 'Estedad', fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text('فعالیت‌ها را بر اساس نوع و مهارت انتخاب کن',
          style: TextStyle(color: _muted, fontSize: 12, fontFamily: 'Estedad')),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: _boxBg, border: Border.all(color: _line), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Expanded(child: _tab('آزمون‌ها', 0)),
            Expanded(child: _tab('تکالیف و تمرین‌ها', 1)),
          ]),
        ),
        const SizedBox(height: 15),
        SizedBox(
          height: 164,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.only(left: 2, right: 2),
            itemCount: _skills.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) => SizedBox(
              width: cardWidth,
              child: _SkillCard(
                skill: _skills[i], icon: _icons[i], isExam: _selected == 0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tab(String label, int index) => GestureDetector(
    onTap: () => setState(() => _selected = index),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
      decoration: BoxDecoration(
        color: _selected == index ? _mintDeep : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label, textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'Estedad', fontSize: 12,
          fontWeight: FontWeight.w800, color: _selected == index ? Colors.white : _muted)),
    ),
  );
}

class _SkillCard extends StatelessWidget {
  final String skill;
  final IconData icon;
  final bool isExam;
  const _SkillCard({required this.skill, required this.icon, required this.isExam});

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: _boxBg, borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _line),
    ),
    child: Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: _softMint, borderRadius: BorderRadius.circular(10)),
              child: Text(isExam ? 'آزمون مهارتی' : 'تمرین مهارتی',
                style: const TextStyle(fontFamily: 'Estedad', fontSize: 11, color: _mintDeep, fontWeight: FontWeight.w800)),
            ),
            Text(skill, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'Estedad', fontSize: 20, color: _ink, fontWeight: FontWeight.w900)),
            FilledButton(
              onPressed: () {},
              style: FilledButton.styleFrom(backgroundColor: _mintDeep, foregroundColor: Colors.white,
                minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 18),
                shape: const StadiumBorder()),
              child: Text(isExam ? 'شروع آزمون' : 'شروع تمرین',
                style: const TextStyle(fontFamily: 'Estedad', fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ]),
      ),
      const SizedBox(width: 12),
      Container(width: 82, height: 82, decoration: BoxDecoration(color: _softMint, borderRadius: BorderRadius.circular(20)),
        child: Icon(icon, color: _mintDeep, size: 44)),
    ]),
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
