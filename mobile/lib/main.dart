// The app keeps compatibility with the Material widgets shipped in Flutter stable.
// ignore_for_file: deprecated_member_use, prefer_interpolation_to_compose_strings

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'local_database.dart';
import 'offline_app.dart';

const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000');
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalDatabase.instance.database;
  runApp(const OfflineEnglishMasterApp());
}

class ApiClient {
  String? token;
  Map<String, String> get headers => {'Content-Type':'application/json', if(token != null) 'Authorization':'Bearer ' + token!};
  Future<dynamic> get(String path) async {
    final r = await http.get(Uri.parse(apiBaseUrl + path), headers: headers).timeout(const Duration(seconds:20));
    return decode(r);
  }
  Future<dynamic> post(String path, Map<String,dynamic> body) async {
    final r = await http.post(Uri.parse(apiBaseUrl + path), headers: headers, body:jsonEncode(body)).timeout(const Duration(seconds:20));
    return decode(r);
  }
  Future<dynamic> put(String path, Map<String,dynamic> body) async {
    final r = await http.put(Uri.parse(apiBaseUrl + path), headers: headers, body:jsonEncode(body)).timeout(const Duration(seconds:20));
    return decode(r);
  }
  dynamic decode(http.Response r) {
    dynamic data;
    try { data=jsonDecode(r.body); } catch (_) { data={}; }
    if(r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception(data is Map ? (data['detail'] ?? '请求失败').toString() : '请求失败');
    }
    return data;
  }
}

class EnglishMasterApp extends StatelessWidget {
  const EnglishMasterApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title:'English Master', debugShowCheckedModeBanner:false,
    theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xFF4658D8)),useMaterial3:true),
    home:const SessionGate());
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override State<SessionGate> createState()=>_SessionGateState();
}
class _SessionGateState extends State<SessionGate> {
  final api=ApiClient(); Map<String,dynamic>? user; bool loading=true;
  @override void initState(){super.initState();restore();}
  Future<void> restore() async {
    final p=await SharedPreferences.getInstance(); api.token=p.getString('em_token');
    if(api.token!=null){try{user=Map<String,dynamic>.from(await api.get('/api/v1/me'));}catch(_){await p.remove('em_token');api.token=null;}}
    if(mounted)setState(()=>loading=false);
  }
  Future<void> authenticated(Map<String,dynamic> result) async {
    api.token=result['access_token']; user=Map<String,dynamic>.from(result['user']);
    final p=await SharedPreferences.getInstance(); await p.setString('em_token',api.token!);
    if(mounted)setState((){});
  }
  Future<void> logout() async {
    final p=await SharedPreferences.getInstance(); await p.remove('em_token');
    api.token=null; if(mounted)setState(()=>user=null);
  }
  @override Widget build(BuildContext context){
    if(loading)return const Scaffold(body:Center(child:CircularProgressIndicator()));
    if(user==null)return AuthPage(api:api,onAuth:authenticated);
    return LearningShell(api:api,user:user!,onLogout:logout);
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key,required this.api,required this.onAuth});
  final ApiClient api; final ValueChanged<Map<String,dynamic>> onAuth;
  @override State<AuthPage> createState()=>_AuthPageState();
}
class _AuthPageState extends State<AuthPage>{
  final email=TextEditingController(),password=TextEditingController(),name=TextEditingController();
  bool registering=false,busy=false; String? error;
  @override void dispose(){email.dispose();password.dispose();name.dispose();super.dispose();}
  Future<void> submit() async {
    setState(() { busy=true; error=null; });
    try{
      final result=await widget.api.post(registering?'/api/v1/auth/register':'/api/v1/auth/login',
        registering?{'email':email.text.trim(),'password':password.text,'display_name':name.text.trim()}:{'email':email.text.trim(),'password':password.text});
      widget.onAuth(Map<String,dynamic>.from(result));
    }catch(e){if(mounted)setState(()=>error=e.toString().replaceFirst('Exception: ',''));}
    if(mounted)setState(()=>busy=false);
  }
  @override Widget build(BuildContext context)=>Scaffold(body:Center(child:SingleChildScrollView(
    padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:440),
    child:Card(child:Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Icon(Icons.school,size:48),const SizedBox(height:12),
      const Text('English Master',textAlign:TextAlign.center,style:TextStyle(fontSize:28,fontWeight:FontWeight.bold)),
      Text(registering?'创建账号，开启英语学习':'登录后同步学习进度',textAlign:TextAlign.center),
      const SizedBox(height:24),
      TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'邮箱',border:OutlineInputBorder())),
      if(registering) ...[const SizedBox(height:12),TextField(controller:name,decoration:const InputDecoration(labelText:'昵称',border:OutlineInputBorder()))],
      const SizedBox(height:12),
      TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'密码（注册至少 8 位）',border:OutlineInputBorder())),
      if(error!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(error!,style:const TextStyle(color:Colors.red))),
      const SizedBox(height:18),
      FilledButton(onPressed:busy?null:submit,child:Text(busy?'请稍候…':registering?'注册':'登录')),
      TextButton(onPressed:busy?null:()=>setState(()=>registering=!registering),child:Text(registering?'已有账号？返回登录':'没有账号？立即注册'))
    ])))))));
}

const tracks={'ALL':'综合英语','CET4':'大学英语四级','CET6':'大学英语六级','IELTS':'雅思 IELTS','TOEFL':'托福 TOEFL'};

class LearningShell extends StatefulWidget{
  const LearningShell({super.key,required this.api,required this.user,required this.onLogout});
  final ApiClient api; final Map<String,dynamic> user; final Future<void> Function() onLogout;
  @override State<LearningShell> createState()=>_LearningShellState();
}
class _LearningShellState extends State<LearningShell>{
  int tab=0; String exam='ALL'; Map<String,dynamic> progress={}; bool loading=false;
  @override void initState(){super.initState();refresh();}
  Future<void> refresh() async{
    setState(()=>loading=true);
    try{progress=Map<String,dynamic>.from(await widget.api.get('/api/v1/progress/summary'));}catch(_){}
    if(mounted)setState(()=>loading=false);
  }
  void toast(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));
  @override Widget build(BuildContext context){
    final pages=[
      HomeTab(user:widget.user,exam:exam,onExam:(v)=>setState(()=>exam=v),progress:progress,onStart:()=>setState(()=>tab=1)),
      VocabularyTab(api:widget.api,exam:exam,onToast:toast,onReviewed:refresh),
      PracticeTab(api:widget.api,exam:exam,onToast:toast),
      ProgressTab(progress:progress,loading:loading,onRefresh:refresh),
      LessonsTab(api:widget.api,exam:exam,onToast:toast)
    ];
    return Scaffold(appBar:AppBar(title:const Text('English Master'),actions:[IconButton(onPressed:()=>widget.onLogout(),icon:const Icon(Icons.logout))]),
      body:IndexedStack(index:tab,children:pages),
      bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const[
        NavigationDestination(icon:Icon(Icons.home_outlined),label:'首页'),
        NavigationDestination(icon:Icon(Icons.style_outlined),label:'词汇'),
        NavigationDestination(icon:Icon(Icons.quiz_outlined),label:'刷题'),
        NavigationDestination(icon:Icon(Icons.insights_outlined),label:'进度'),
        NavigationDestination(icon:Icon(Icons.menu_book_outlined),label:'课程')
      ]));
  }
}

class HomeTab extends StatelessWidget{
  const HomeTab({super.key,required this.user,required this.exam,required this.onExam,required this.progress,required this.onStart});
  final Map<String,dynamic> user,progress; final String exam; final ValueChanged<String> onExam; final VoidCallback onStart;
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),gradient:const LinearGradient(colors:[Color(0xFF293D9E),Color(0xFF7180EF)])),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('你好，'+(user['display_name']??'同学').toString(),style:const TextStyle(color:Colors.white70)),
        const SizedBox(height:10),const Text('让英语学习成为习惯。',style:TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.bold)),
        const Text('Build your English every day.',style:TextStyle(color:Colors.white70))
      ])),
    const SizedBox(height:16),
    Row(children:[
      _Stat(label:'已跟踪',value:progress['tracked_words']),const SizedBox(width:6),
      _Stat(label:'待复习',value:progress['currently_due']),const SizedBox(width:6),
      _Stat(label:'记忆成功',value:progress['last_reviews_remembered'])
    ]),
    const SizedBox(height:20),Text('选择学习方向',style:Theme.of(context).textTheme.titleLarge),
    for(final e in tracks.entries)Card(child:RadioListTile<String>(value:e.key,groupValue:exam,onChanged:(v){if(v!=null)onExam(v);},title:Text(e.value),subtitle:Text(e.key=='ALL'?'General English':e.key))),
    FilledButton.icon(onPressed:onStart,icon:const Icon(Icons.play_arrow),label:const Text('开始学习')),
    const SizedBox(height:12),const Text('当前版本包含词汇卡、选择题、拼写练习和错题记录。完整课程与考试题库仍在建设中。')
  ]);
}
class _Stat extends StatelessWidget{
  const _Stat({required this.label,required this.value}); final String label; final dynamic value;
  @override Widget build(BuildContext context)=>Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[Text(label,style:const TextStyle(fontSize:11)),Text((value??0).toString(),style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold))]))));
}

class VocabularyTab extends StatefulWidget{
  const VocabularyTab({super.key,required this.api,required this.exam,required this.onToast,required this.onReviewed});
  final ApiClient api; final String exam; final ValueChanged<String> onToast; final VoidCallback onReviewed;
  @override State<VocabularyTab> createState()=>_VocabularyTabState();
}
class _VocabularyTabState extends State<VocabularyTab>{
  List<dynamic> words=[]; int index=0; bool revealed=false,busy=false;
  @override void initState(){super.initState();load();}
  @override void didUpdateWidget(covariant VocabularyTab old){super.didUpdateWidget(old);if(old.exam!=widget.exam)load();}
  Future<void> load() async{
    setState(()=>busy=true);
    try{final suffix=widget.exam=='ALL'?'':'&exam='+widget.exam;words=List<dynamic>.from(await widget.api.get('/api/v1/vocabulary?limit=100'+suffix));index=0;revealed=false;}
    catch(e){widget.onToast(e.toString());}
    if(mounted)setState(()=>busy=false);
  }
  Future<void> review(bool remembered) async{
    if(words.isEmpty)return;if(!revealed){widget.onToast('请先显示释义，再判断是否记住。');return;}
    final w=words[index];
    try{
      final r=await widget.api.post('/api/v1/vocabulary/'+w['id'].toString()+'/review',{'remembered':remembered});
      widget.onToast(remembered?'已记录复习！下次复习时间：'+r['next_review_at'].toString():'已安排明天重新复习。');
      setState(() { index=(index+1)%words.length; revealed=false; });widget.onReviewed();
    }catch(e){widget.onToast(e.toString());}
  }
  @override Widget build(BuildContext context){
    if(busy)return const Center(child:CircularProgressIndicator());
    if(words.isEmpty)return Center(child:TextButton(onPressed:load,child:const Text('暂无词汇，点击重试')));
    final w=words[index] as Map;
    return ListView(padding:const EdgeInsets.all(18),children:[
      Text('词汇练习 · '+tracks[widget.exam]!,style:Theme.of(context).textTheme.titleLarge),
      Text((index+1).toString()+' / '+words.length.toString()),
      Card(child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Wrap(spacing:4,children:[for(final t in (w['exam_tags'] as List? ?? []))Chip(label:Text(t.toString()))]),
        Text(w['word'].toString(),style:const TextStyle(fontSize:34,fontWeight:FontWeight.bold)),
        Text((w['phonetic']??'').toString(),style:const TextStyle(color:Colors.black54)),
        const SizedBox(height:20),
        if(revealed)Text(w['meaning'].toString(),style:const TextStyle(fontSize:21,fontWeight:FontWeight.w600)) else const Text('先回忆含义，再点击显示释义。'),
        if(revealed)Padding(padding:const EdgeInsets.only(top:12),child:Text((w['example']??'').toString()))
      ]))),
      OutlinedButton(onPressed:()=>setState(()=>revealed=true),child:const Text('显示释义')),
      Row(children:[Expanded(child:OutlinedButton(onPressed:()=>review(false),child:const Text('没记住'))),const SizedBox(width:8),Expanded(child:FilledButton(onPressed:()=>review(true),child:const Text('记住了')))]),
      TextButton(onPressed:load,child:const Text('重新加载'))
    ]);
  }
}

class PracticeTab extends StatefulWidget{
  const PracticeTab({super.key,required this.api,required this.exam,required this.onToast});
  final ApiClient api; final String exam; final ValueChanged<String> onToast;
  @override State<PracticeTab> createState()=>_PracticeTabState();
}
class _PracticeTabState extends State<PracticeTab>{
  String mode='meaning_choice'; Map<String,dynamic>? question,feedback; final input=TextEditingController();
  List<dynamic> mistakes=[]; bool busy=false;
  @override void initState(){super.initState();next();loadMistakes();}
  @override void didUpdateWidget(covariant PracticeTab old){super.didUpdateWidget(old);if(old.exam!=widget.exam)next();}
  @override void dispose(){input.dispose();super.dispose();}
  Future<void> next() async{
    setState(() { busy=true; feedback=null; });input.clear();
    try{final suffix=widget.exam=='ALL'?'':'&exam='+widget.exam;question=Map<String,dynamic>.from(await widget.api.get('/api/v1/practice/question?mode='+mode+suffix));}
    catch(e){widget.onToast(e.toString());}
    if(mounted)setState(()=>busy=false);
  }
  Future<void> submit(String answer) async{
    if(question==null||answer.trim().isEmpty)return;setState(()=>busy=true);
    try{feedback=Map<String,dynamic>.from(await widget.api.post('/api/v1/practice/answer',{'vocabulary_id':question!['vocabulary_id'],'mode':question!['mode'],'answer':answer.trim()}));await loadMistakes();}
    catch(e){widget.onToast(e.toString());}
    if(mounted)setState(()=>busy=false);
  }
  Future<void> loadMistakes() async{
    try{mistakes=List<dynamic>.from(await widget.api.get('/api/v1/practice/mistakes'));if(mounted)setState((){});}catch(_){}
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    Text('专项刷题',style:Theme.of(context).textTheme.titleLarge),
    DropdownButtonFormField<String>(value:mode,decoration:const InputDecoration(labelText:'练习类型',border:OutlineInputBorder()),items:const[
      DropdownMenuItem(value:'meaning_choice',child:Text('单词释义选择')),
      DropdownMenuItem(value:'spelling',child:Text('中文释义拼写'))
    ],onChanged:(v){if(v!=null){setState(()=>mode=v);next();}}),
    Card(child:Padding(padding:const EdgeInsets.all(18),child:busy?const Center(child:CircularProgressIndicator()):question==null?const Text('点击下一题开始'):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(question!['prompt'].toString(),style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      const SizedBox(height:14),
      if(mode=='meaning_choice')for(final option in (question!['options'] as List? ?? []))
        Padding(padding:const EdgeInsets.only(bottom:6),child:OutlinedButton(onPressed:feedback==null?()=>submit(option.toString()):null,child:Text(option.toString())))
      else ...[
        TextField(controller:input,enabled:feedback==null,decoration:const InputDecoration(hintText:'输入英文单词',border:OutlineInputBorder()),onSubmitted:submit),
        FilledButton(onPressed:feedback==null?()=>submit(input.text):null,child:const Text('提交答案'))
      ],
      if(feedback!=null)...[
        Text(feedback!['correct']==true?'回答正确！':'再接再厉！',style:TextStyle(fontWeight:FontWeight.bold,color:feedback!['correct']==true?Colors.green:Colors.deepOrange)),
        Text('正确答案：'+feedback!['correct_answer'].toString()),
        Text((feedback!['example']??'').toString())
      ]
    ]))),
    FilledButton.icon(onPressed:busy?null:next,icon:const Icon(Icons.skip_next),label:const Text('下一题')),
    const SizedBox(height:18),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('错题本',style:Theme.of(context).textTheme.titleLarge),IconButton(onPressed:loadMistakes,icon:const Icon(Icons.refresh))]),
    if(mistakes.isEmpty)const Text('目前还没有错题，继续保持！'),
    for(final w in mistakes)Card(child:ListTile(title:Text(w['word'].toString()),subtitle:Text(w['meaning'].toString()),trailing:Text('错 '+w['wrong_count'].toString()+' 次')))
  ]);
}


class LessonsTab extends StatefulWidget {
  const LessonsTab({super.key, required this.api, required this.exam, required this.onToast});
  final ApiClient api;
  final String exam;
  final ValueChanged<String> onToast;
  @override State<LessonsTab> createState() => _LessonsTabState();
}
class _LessonsTabState extends State<LessonsTab> {
  List<dynamic> lessons = [];
  Map<String,dynamic>? selected;
  String? chosen;
  final answer = TextEditingController();
  final goal = TextEditingController(text:'20');
  Map<String,dynamic> today = {};
  bool busy = false;
  @override void initState(){super.initState();load();}
  @override void didUpdateWidget(covariant LessonsTab old){super.didUpdateWidget(old);if(old.exam!=widget.exam){selected=null;load();}}
  @override void dispose(){answer.dispose();goal.dispose();super.dispose();}
  Future<void> load() async {
    setState(()=>busy=true);
    try {
      final suffix=widget.exam=='ALL'?'':'?exam='+widget.exam;
      lessons=List<dynamic>.from(await widget.api.get('/api/v1/lessons'+suffix));
      today=Map<String,dynamic>.from(await widget.api.get('/api/v1/learning/today'));
      goal.text=(today['daily_goal_minutes']??20).toString();
    } catch(e){widget.onToast(e.toString());}
    if(mounted)setState(()=>busy=false);
  }
  Future<void> saveGoal() async {
    try {
      final value=int.parse(goal.text);
      await widget.api.put('/api/v1/learning/goal',{'daily_goal_minutes':value});
      await load();widget.onToast('每日学习目标已更新');
    } catch(e){widget.onToast(e.toString());}
  }
  Future<void> complete(String id) async {
    try {
      final result=await widget.api.post('/api/v1/lessons/'+id+'/complete',{});
      widget.onToast('课时完成，累计 '+result['total_lessons_completed'].toString()+' 个');
      await load();
    } catch(e){widget.onToast(e.toString());}
  }
  Future<void> submitAnswer() async {
    if(selected==null)return;
    final questions=selected!['questions'] as List? ?? [];
    if(questions.isEmpty){await complete(selected!['id'].toString());return;}
    final q=Map<String,dynamic>.from(questions.first);
    final value=(q['options'] is List)?chosen:answer.text.trim();
    if(value==null||value.toString().isEmpty){widget.onToast('请先选择或填写答案');return;}
    try {
      final result=Map<String,dynamic>.from(await widget.api.post('/api/v1/lessons/'+selected!['id'].toString()+'/answer',{'question_index':0,'answer':value.toString()}));
      widget.onToast((result['correct']==true?'回答正确！':'再试一次。')+' '+(result['explanation']??'').toString());
      if(result['correct']==true)await complete(selected!['id'].toString());
    } catch(e){widget.onToast(e.toString());}
  }
  Widget lessonContent(Map<String,dynamic> c) {
    final keys={'passage':'阅读材料','transcript':'听力文本','sentence':'练习句子','instruction':'学习任务','explanation':'知识讲解','focus':'学习重点','translation':'参考翻译','sample':'参考范文'};
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      for(final entry in keys.entries) if(c[entry.key]!=null) Padding(padding:const EdgeInsets.only(bottom:12),child:Text(entry.value+'\n'+c[entry.key].toString(),style:const TextStyle(height:1.5))),
      if(c['structure'] is List) ...[
        const Text('写作结构建议',style:TextStyle(fontWeight:FontWeight.bold)),
        for(final item in c['structure']) Text('• '+item.toString())
      ],
      if(c['examples'] is List) for(final item in c['examples']) Text((item['sentence']??'').toString()+'\n'+(item['translation']??'').toString())
    ]);
  }
  @override Widget build(BuildContext context) {
    if(busy && lessons.isEmpty)return const Center(child:CircularProgressIndicator());
    return ListView(padding:const EdgeInsets.all(16),children:[
      Text('今日学习计划',style:Theme.of(context).textTheme.titleLarge),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('今日完成 '+(today['completed_lessons_today']??0).toString()+' 个课时 · 累计 '+(today['total_lessons_completed']??0).toString()+' 个'),
        Text('待复习词汇 '+(today['due_vocabulary_count']??0).toString()),
        Row(children:[Expanded(child:TextField(controller:goal,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'每日目标（分钟）'))),const SizedBox(width:8),FilledButton(onPressed:saveGoal,child:const Text('保存目标'))])
      ]))),
      const SizedBox(height:12),
      Text(selected==null?'课程课时':'正在学习',style:Theme.of(context).textTheme.titleLarge),
      if(selected==null) ...[
        for(final item in lessons) Card(child:ListTile(title:Text(item['title'].toString()),subtitle:Text(item['level'].toString()+' · '+item['skill'].toString()+' · '+((item['exam_tags'] as List? ?? []).join(', '))),trailing:const Icon(Icons.chevron_right),onTap:(){setState((){selected=Map<String,dynamic>.from(item);chosen=null;answer.clear();});}))
      ] else ...[
        Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(selected!['title'].toString(),style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:12),
          lessonContent(Map<String,dynamic>.from(selected!['content']??{})),
          const Divider(),
          if((selected!['questions'] as List? ?? []).isNotEmpty) ...[
            Text((selected!['questions'][0]['prompt']??'').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
            if(selected!['questions'][0]['options'] is List)
              for(final option in selected!['questions'][0]['options']) RadioListTile<String>(dense:true,value:option.toString(),groupValue:chosen,title:Text(option.toString()),onChanged:(v)=>setState(()=>chosen=v))
            else TextField(controller:answer,maxLines:4,decoration:const InputDecoration(labelText:'填写答案',border:OutlineInputBorder()))
          ] else TextField(controller:answer,maxLines:5,decoration:const InputDecoration(labelText:'完成写作或翻译练习（自我检查）',border:OutlineInputBorder())),
          const SizedBox(height:10),
          FilledButton(onPressed:submitAnswer,child:Text((selected!['questions'] as List? ?? []).isEmpty?'标记课时完成':'提交答案')),
          TextButton(onPressed:()=>setState(()=>selected=null),child:const Text('返回课程列表'))
        ])))
      ],
      const SizedBox(height:20),
      OutlinedButton.icon(onPressed:load,icon:const Icon(Icons.refresh),label:const Text('刷新课程与计划'))
    ]);
  }
}

class ProgressTab extends StatelessWidget{
  const ProgressTab({super.key,required this.progress,required this.loading,required this.onRefresh});
  final Map<String,dynamic> progress;final bool loading;final VoidCallback onRefresh;
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    Text('学习进度',style:Theme.of(context).textTheme.titleLarge),
    if(loading)const LinearProgressIndicator(),
    _ProgressTile('已跟踪词汇',progress['tracked_words']),
    _ProgressTile('待复习词汇',progress['currently_due']),
    _ProgressTile('最近记忆成功记录',progress['last_reviews_remembered']),
    OutlinedButton.icon(onPressed:onRefresh,icon:const Icon(Icons.refresh),label:const Text('刷新统计')),
    const SizedBox(height:16),const Text('说明：当前统计基于已记录的词汇复习；学习时长、连续打卡和课程完成统计将在后续版本加入。')
  ]);
}
class _ProgressTile extends StatelessWidget{
  const _ProgressTile(this.title,this.value);final String title;final dynamic value;
  @override Widget build(BuildContext context)=>Card(child:ListTile(title:Text(title),trailing:Text((value??0).toString(),style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold))));
}
