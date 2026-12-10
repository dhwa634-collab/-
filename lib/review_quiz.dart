// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'academic_stages.dart';
import 'review_question_bank.dart';

class ReviewQuizScreen extends StatefulWidget {
 final AcademicStage stage; final String branch;
 const ReviewQuizScreen({super.key,required this.stage,this.branch='العلمي'});
 @override State<ReviewQuizScreen> createState()=>_ReviewQuizScreenState();
}
class _ReviewQuizScreenState extends State<ReviewQuizScreen> {
 ReviewSubject? _subject; String? _chapter; int _index=0; int? _selected; int _score=0; bool _finished=false;
 List<ReviewSubject> get _subjects=>reviewSubjectsFor(widget.stage,branch:widget.branch);
 List<ReviewQuestion> get _questions=>_subject==null||_chapter==null?const[]:_subject!.chapters[_chapter!]??const[];
 String get _stageTitle=>widget.stage==AcademicStage.preparatorySixth?'السادس ${widget.branch}':widget.stage.label;
 void _start(ReviewSubject s,String c) {
  setState(() {
   _subject=s; _chapter=c; _index=0; _selected=null; _score=0; _finished=false;
  });
 }
 void _back() {
  setState(() {
   _subject=null; _chapter=null; _index=0; _selected=null; _score=0; _finished=false;
  });
 }
 void _choose(int i) {
  if(_selected!=null)return;
  setState(() {
   _selected=i;
   if(i==_questions[_index].correctIndex) _score++;
  });
 }
 void _next() {
  if(_index+1>=_questions.length) {
   setState(()=>_finished=true);
  } else {
   setState(() { _index++; _selected=null; });
  }
 }
 @override Widget build(BuildContext context){
  final cs=Theme.of(context).colorScheme;
  return Directionality(textDirection:TextDirection.rtl,child:Scaffold(
   appBar:AppBar(title:Text('مراجعة • $_stageTitle'),actions:[if(_subject!=null)IconButton(onPressed:_back,icon:const Icon(Icons.restart_alt_rounded))]),
   body:AnimatedSwitcher(duration:const Duration(milliseconds:220),child:_subject==null?_subjectsView(cs):_chapter==null?_chaptersView(cs):_quizView(cs)),
  ));
 }
 Widget _subjectsView(ColorScheme cs)=>ListView(key:const ValueKey('review-subjects'),padding:const EdgeInsets.all(16),children:[
  Text('اختَر المادة',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:cs.onSurface)),
  Text('بنك أسئلة محلي يعمل دون إنترنت. الفصول غير الجاهزة موضّحة بأنها قيد الإضافة.',style:TextStyle(color:cs.onSurfaceVariant,height:1.6)),
  const SizedBox(height:12),
  if(_subjects.isEmpty) const Card(child:ListTile(leading:Icon(Icons.info_outline),title:Text('لا يتوفر بنك موثّق لهذه المرحلة حالياً'),subtitle:Text('لن يتم خلط مواد المراحل أو الفروع.'))),
  ..._subjects.map((s)=>Card(child:ExpansionTile(
   leading:CircleAvatar(backgroundColor:s.color.withValues(alpha:.13),child:Icon(s.icon,color:s.color)),
   title:Text(s.name,style:const TextStyle(fontWeight:FontWeight.w800)),
   subtitle:Text('${s.chapters.length} فصول جاهزة • ${s.pending.length} قيد الإضافة'),
   children:[
    ...s.chapters.entries.map((e)=>ListTile(leading:const Icon(Icons.play_circle_outline),title:Text(e.key),subtitle:Text('${e.value.length} أسئلة اختيار من متعدد'),onTap:()=>_start(s,e.key))),
    ...s.pending.map((p)=>ListTile(leading:const Icon(Icons.hourglass_top,color:Colors.orange),title:const Text('قيد الإضافة والتحديث'),subtitle:Text(p))),
   ],
  ))),
  const SizedBox(height:8),Text('الأسئلة مستندة إلى النصوص والفهارس المقروءة وليست أسئلة وزارية رسمية.',style:TextStyle(fontSize:11,color:cs.onSurfaceVariant)),
 ]);
 Widget _chaptersView(ColorScheme cs)=>ListView(padding:const EdgeInsets.all(16),children:[
  Text(_subject!.name,style:TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:cs.onSurface)),
  ..._subject!.chapters.entries.map((e)=>Card(child:ListTile(title:Text(e.key),subtitle:Text('${e.value.length} أسئلة'),onTap:()=>_start(_subject!,e.key)))),
  TextButton(onPressed:_back,child:const Text('العودة للمواد')),
 ]);
 Widget _quizView(ColorScheme cs){
  if(_finished) {
   return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
   const Icon(Icons.emoji_events,size:60),const Text('أحسنت! أكملت التحدّي'),
   Text('نتيجتك: $_score من ${_questions.length}'),
   FilledButton(onPressed:()=>_start(_subject!,_chapter!),child:const Text('إعادة الفصل')),
   TextButton(onPressed:_back,child:const Text('اختيار مادة أخرى')),
  ]));
  }
  final q=_questions[_index]; final answered=_selected!=null;
  return ListView(padding:const EdgeInsets.all(16),children:[
   Text('${_subject!.name} • $_chapter'),
   LinearProgressIndicator(value:(_index+(answered?1:0))/_questions.length),
   Card(child:Padding(padding:const EdgeInsets.all(18),child:Text(q.question,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)))),
   ...List.generate(4,(i){final correct=i==q.correctIndex,wrong=answered&&i==_selected&&!correct;return Card(color:answered&&correct?Colors.green.withValues(alpha:.12):wrong?cs.errorContainer:null,child:ListTile(title:Text(q.options[i]),leading:CircleAvatar(child:Text(String.fromCharCode(65+i))),trailing:answered&&correct?const Icon(Icons.check,color:Colors.green):null,onTap:answered?null:()=>_choose(i)));}),
   if(answered)Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('الإجابة الصحيحة: ${q.options[q.correctIndex]}',style:const TextStyle(fontWeight:FontWeight.bold)),
    Text(q.explanation),
   ]))),
   if(answered)FilledButton(onPressed:_next,child:Text(_index+1==_questions.length?'عرض النتيجة':'السؤال التالي')),
   if(answered&&_selected!=q.correctIndex)TextButton(onPressed:()=>setState(()=>_selected=null),child:const Text('إعادة المحاولة')),
  ]);
 }
}
