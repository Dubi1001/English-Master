// ignore_for_file: deprecated_member_use, prefer_interpolation_to_compose_strings, curly_braces_in_flow_control_structures

import 'dart:convert';
import 'package:flutter/material.dart';
import 'local_database.dart';
const tracks = {'ALL':'综合英语','CET4':'大学英语四级','CET6':'大学英语六级','IELTS':'雅思 IELTS','TOEFL':'托福 TOEFL'};
class OfflineEnglishMasterApp extends StatelessWidget {
 const OfflineEnglishMasterApp({super.key});
 @override Widget build(BuildContext context)=>MaterialApp(title:'English Master',debugShowCheckedModeBanner:false,theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xFF4658D8)),useMaterial3:true),home:const OfflineHome());
}
class OfflineHome extends StatefulWidget { const OfflineHome({super.key}); @override State<OfflineHome> createState()=>_OfflineHomeState(); }
class _OfflineHomeState extends State<OfflineHome> {
 int tab=0; String exam='ALL';
 @override Widget build(BuildContext context) {
 final pages=[Dashboard(exam:exam,onExam:(v)=>setState(()=>exam=v),onGo:(v)=>setState(()=>tab=v)),VocabularyPage(exam:exam),PracticePage(exam:exam),CoursesPage(exam:exam),const ProgressPage()];
 return Scaffold(appBar:AppBar(title:const Text('English Master · 离线版'),actions:[IconButton(tooltip:'备份数据',onPressed:backup,icon:const Icon(Icons.backup))]),body:IndexedStack(index:tab,children:pages),bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const [NavigationDestination(icon:Icon(Icons.home),label:'首页'),NavigationDestination(icon:Icon(Icons.style),label:'词汇'),NavigationDestination(icon:Icon(Icons.quiz),label:'刷题'),NavigationDestination(icon:Icon(Icons.menu_book),label:'课程'),NavigationDestination(icon:Icon(Icons.insights),label:'进度')]));
 }
 Future<void> backup() async {
 final data=await LocalDatabase.instance.exportBackup(); final c=TextEditingController();
 if(!mounted)return;
 await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('学习数据备份'),content:SizedBox(width:600,child:SingleChildScrollView(child:SelectableText(data))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('关闭')),FilledButton(onPressed:() async { await showDialog<void>(context:ctx,builder:(inner)=>AlertDialog(title:const Text('导入备份'),content:TextField(controller:c,maxLines:6,decoration:const InputDecoration(hintText:'粘贴备份 JSON')),actions:[TextButton(onPressed:()=>Navigator.pop(inner),child:const Text('取消')),FilledButton(onPressed:() async {try{await LocalDatabase.instance.importBackup(c.text);if(inner.mounted)Navigator.pop(inner);if(ctx.mounted)Navigator.pop(ctx);}catch(e){if(inner.mounted)ScaffoldMessenger.of(inner).showSnackBar(SnackBar(content:Text('导入失败：'+e.toString())));}},child:const Text('导入'))]));},child:const Text('导入备份'))]));
 c.dispose();
 }
}
class Dashboard extends StatelessWidget {
 const Dashboard({super.key,required this.exam,required this.onExam,required this.onGo});
 final String exam; final ValueChanged<String> onExam; final ValueChanged<int> onGo;
 @override Widget build(BuildContext context)=>FutureBuilder<Map<String,int>>(future:LocalDatabase.instance.summary(),builder:(context,snap){final s=snap.data??{};return ListView(padding:const EdgeInsets.all(18),children:[
 Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[Color(0xFF293D9E),Color(0xFF7180EF)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('WELCOME TO ENGLISH MASTER',style:TextStyle(color:Colors.white70)),SizedBox(height:12),Text('每天进步一点点。',style:TextStyle(color:Colors.white,fontSize:28,fontWeight:FontWeight.bold)),Text('无需账号 · 无需联网 · 数据保存在本机',style:TextStyle(color:Colors.white70))])),
 const SizedBox(height:18),const Text('学习方向',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),DropdownButtonFormField<String>(value:exam,items:tracks.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),onChanged:(v){if(v!=null)onExam(v);}),
 Row(children:[metric('已学词汇',s['tracked_words']??0),metric('待复习',s['currently_due']??0),metric('已完成课程',s['lessons_completed']??0)]),
 action(context,'词汇记忆','闪卡与间隔复习',Icons.style,1),action(context,'开始刷题','释义选择与拼写练习',Icons.quiz,2),action(context,'课程学习','语法、阅读、听力与考试训练',Icons.menu_book,3)
 ]);});
 Widget metric(String label,int value)=>Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[Text(label),Text(value.toString(),style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold))]))));
 Widget action(BuildContext c,String title,String sub,IconData icon,int index)=>Card(child:ListTile(leading:Icon(icon),title:Text(title),subtitle:Text(sub),trailing:const Icon(Icons.chevron_right),onTap:()=>onGo(index)));
}
class VocabularyPage extends StatefulWidget { const VocabularyPage({super.key,required this.exam}); final String exam; @override State<VocabularyPage> createState()=>_VocabularyPageState(); }
class _VocabularyPageState extends State<VocabularyPage> {
 List<Map<String,Object?>> words=[];int index=0;bool reveal=false,loading=true;
 @override void initState(){super.initState();load();}
 @override void didUpdateWidget(covariant VocabularyPage old){super.didUpdateWidget(old);if(old.exam!=widget.exam)load();}
 Future<void> load() async {setState(()=>loading=true);words=await LocalDatabase.instance.dueVocabulary(exam:widget.exam);if(words.isEmpty)words=await LocalDatabase.instance.vocabulary(exam:widget.exam);index=0;reveal=false;if(mounted)setState(()=>loading=false);}
 Future<void> review(bool ok) async {if(words.isEmpty)return;await LocalDatabase.instance.recordReview(words[index]['id'].toString(),ok);if(!mounted)return;setState((){index=(index+1)%words.length;reveal=false;});}
 @override Widget build(BuildContext context){if(loading)return const Center(child:CircularProgressIndicator());if(words.isEmpty)return const Center(child:Text('暂无词汇数据'));final w=words[index];return ListView(padding:const EdgeInsets.all(20),children:[Text('单词 '+(index+1).toString()+'/'+words.length.toString()),Card(child:Padding(padding:const EdgeInsets.all(32),child:Column(children:[Text(w['word'].toString(),style:const TextStyle(fontSize:36,fontWeight:FontWeight.bold)),Text(w['phonetic']?.toString()??''),if(reveal)...[const Divider(),Text(w['meaning'].toString(),style:const TextStyle(fontSize:24)),Text(w['part_of_speech']?.toString()??''),Text(w['example']?.toString()??'')]]))),if(!reveal)FilledButton(onPressed:()=>setState(()=>reveal=true),child:const Text('显示释义')),if(reveal)Row(children:[Expanded(child:OutlinedButton(onPressed:()=>review(false),child:const Text('没记住'))),Expanded(child:FilledButton(onPressed:()=>review(true),child:const Text('记住了')))]),TextButton(onPressed:load,child:const Text('刷新'))]);}
}
class PracticePage extends StatefulWidget {const PracticePage({super.key,required this.exam});final String exam;@override State<PracticePage> createState()=>_PracticePageState();}
class _PracticePageState extends State<PracticePage>{
 Map<String,Object?>? word;List<String> options=[];String mode='meaning'; String? feedback;final input=TextEditingController();
 @override void initState(){super.initState();next();}
 @override void didUpdateWidget(covariant PracticePage old){super.didUpdateWidget(old);if(old.exam!=widget.exam)next();}
 Future<void> next() async {input.clear();feedback=null;word=await LocalDatabase.instance.randomWord(exam:widget.exam);if(word!=null&&mode=='meaning'){final all=await LocalDatabase.instance.vocabulary(exam:widget.exam);final distractors=all.where((x)=>x['id']!=word!['id']).map((x)=>x['meaning'].toString()).toList()..shuffle();options=[word!['meaning'].toString(),...distractors.take(3)]..shuffle();}if(mounted)setState((){});}
 Future<void> submit(String value) async {if(word==null||feedback!=null)return;final r=await LocalDatabase.instance.checkAnswer(word!['id'].toString(),mode,value);if(mounted)setState(()=>feedback=(r['correct']==true?'正确！':'正确答案：'+r['correct_answer'].toString())+'\n'+(r['example']??'').toString());}
 @override Widget build(BuildContext context){if(word==null)return const Center(child:Text('当前方向暂无词汇'));return ListView(padding:const EdgeInsets.all(20),children:[SegmentedButton<String>(segments:const [ButtonSegment(value:'meaning',label:Text('选择释义')),ButtonSegment(value:'spelling',label:Text('英文拼写'))],selected:{mode},onSelectionChanged:(v){mode=v.first;next();}),const SizedBox(height:24),Text(mode=='meaning'?word!['word'].toString():word!['meaning'].toString(),textAlign:TextAlign.center,style:const TextStyle(fontSize:30,fontWeight:FontWeight.bold)),if(mode=='meaning')for(final o in options)OutlinedButton(onPressed:feedback==null?()=>submit(o):null,child:Text(o)),if(mode=='spelling')TextField(controller:input,decoration:const InputDecoration(labelText:'输入英文单词'),onSubmitted:submit),if(mode=='spelling')FilledButton(onPressed:feedback==null?()=>submit(input.text):null,child:const Text('提交')),if(feedback!=null)Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(feedback!))),FilledButton(onPressed:next,child:const Text('下一题'))]);}
 @override void dispose(){input.dispose();super.dispose();}
}
class CoursesPage extends StatefulWidget {const CoursesPage({super.key,required this.exam});final String exam;@override State<CoursesPage> createState()=>_CoursesPageState();}
class _CoursesPageState extends State<CoursesPage>{
 List<Map<String,Object?>> lessons=[];List<String> done=[];
 @override void initState(){super.initState();load();}
 @override void didUpdateWidget(covariant CoursesPage old){super.didUpdateWidget(old);if(old.exam!=widget.exam)load();}
 Future<void> load() async {lessons=await LocalDatabase.instance.lessons(exam:widget.exam);done=await LocalDatabase.instance.completedLessonIds();if(mounted)setState((){});}
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(12),children:[const Padding(padding:EdgeInsets.all(8),child:Text('课程与训练',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold))),for(final l in lessons)Card(child:ListTile(leading:Icon(done.contains(l['id'])?Icons.check_circle:Icons.menu_book),title:Text(l['title'].toString()),subtitle:Text((l['level']??'').toString()+' · '+(l['skill']??'综合').toString()),onTap:()=>openLesson(l))),if(lessons.isEmpty)const Text('该方向暂无课程')]);
 Future<void> openLesson(Map<String,Object?> l) async {
 final content=jsonDecode(l['content'] as String) as Map<String,dynamic>;final qs=jsonDecode(l['questions'] as String) as List<dynamic>;final widgets=<Widget>[];
 for(final k in ['explanation','instruction','focus','passage','transcript','sentence','translation']){if(content[k]!=null)widgets.add(Padding(padding:const EdgeInsets.only(bottom:10),child:Text(content[k].toString())));}
 if(content['examples'] is List)for(final e in content['examples'])widgets.add(Text((e['sentence']??'').toString()+'\n'+(e['translation']??'').toString()));
 if(qs.isNotEmpty){final q=Map<String,dynamic>.from(qs.first as Map);widgets.add(Text(q['prompt']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.bold)));if(q['options'] is List)for(final o in q['options'])widgets.add(OutlinedButton(onPressed:(){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(o.toString()==q['answer'].toString()?'回答正确':'再看看解析')));},child:Text(o.toString())));if(q['explanation']!=null)widgets.add(Text('解析：'+q['explanation'].toString()));}
 await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(l['title'].toString()),content:SizedBox(width:560,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:widgets))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('关闭')),FilledButton(onPressed:() async {await LocalDatabase.instance.completeLesson(l['id'].toString());if(ctx.mounted)Navigator.pop(ctx);load();},child:const Text('标记完成'))]));
 }
}
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, int>>(
      future: LocalDatabase.instance.summary(),
      builder: (context, snapshot) {
        final data = snapshot.data ?? <String, int>{};
        const labels = {
          'tracked_words': '已学词汇',
          'currently_due': '待复习',
          'lessons_completed': '完成课程',
          'practice_attempts': '刷题次数',
        };
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              '学习统计',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
            for (final entry in labels.entries)
              Card(
                child: ListTile(
                  title: Text(entry.value),
                  trailing: Text(
                    (data[entry.key] ?? 0).toString(),
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
              ),
            const Text(
              '错题本',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            FutureBuilder<List<Map<String, Object?>>>(
              future: LocalDatabase.instance.mistakes(),
              builder: (context, mistakesSnapshot) {
                final mistakes = mistakesSnapshot.data ?? [];
                if (mistakesSnapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (mistakes.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('暂无错题'),
                  );
                }
                return Column(
                  children: [
                    for (final item in mistakes)
                      ListTile(
                        title: Text(item['word'].toString()),
                        subtitle: Text(item['meaning'].toString()),
                        trailing: Text('错 ${item['wrong_count']} 次'),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}
