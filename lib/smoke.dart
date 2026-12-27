import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'deck.dart';
import 'screens/lists.dart';
import 'screens/learn.dart';
import 'screens/player.dart';
import 'ui.dart';

Future<String> _file(String a) async {
  final f = File('${Directory.systemTemp.path}/${a.split('/').last}');
  await f.writeAsBytes((await rootBundle.load(a)).buffer.asUint8List());
  return f.path;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.I.load();
  C.light = false;
  final v1 = await _file('assets/demo/v_lesson.mp4'), v2 = await _file('assets/demo/v_banner.mp4');
  final t1 = await _file('assets/demo/t_ss_so_1.jpg'), t2 = await _file('assets/demo/t_ss_rh_2.jpg'), t3 = await _file('assets/demo/t_ss_kt_3.jpg');
  final l = [
    Pick(1, 'te', Song(id: 'a', title: 'చందమామ రావే', media: v1, thumb: t1, video: v1)),
    Pick(1, 'te', Song(id: 'b', title: 'బుజ్జి మేక', media: v2, thumb: t2, video: v2)),
    Pick(1, 'te', Song(id: 'c', title: 'మా బడి', media: v1, thumb: t3)),
  ];
  final b1 = await _file('assets/demo/b_2_1.jpg'), b2 = await _file('assets/demo/b_3_1.jpg');
  // Reels జాబితా: పాఠం, banner, వేరే తరగతి, పాట — అన్నీ రావాలి; sample, రెండోసారి వచ్చినది రాకూడదు
  Store.I.lessons['x1'] = Lesson(id: 'x1', cls: 1, grp: 'sub', subj: 'te', title: 'Lesson class 1', video: 'https://example.com/a.mp4', thumb: t1);
  Store.I.lessons['x2'] = Lesson(id: 'x2', cls: 1, grp: 'bn', subj: 'bn', title: 'Banner class 1', video: 'https://example.com/b.mp4', thumb: t2);
  Store.I.lessons['x3'] = Lesson(id: 'x3', cls: 3, grp: 'sub', subj: 'ma', title: 'Lesson class 3', video: 'https://example.com/c.mp4', thumb: t3);
  Store.I.lessons['x4'] = Lesson(id: 'x4', cls: 0, grp: 'mm', subj: 'all', title: 'General', video: 'https://example.com/d.mp4', thumb: t3);
  Store.I.lessons['x5'] = Lesson(id: 'x5', cls: 2, grp: 'sub', subj: 'te', title: 'Same file again', video: 'https://example.com/a.mp4', thumb: t3);
  Store.I.songs(2, kSecs.first.id).add(Song(id: 's1', title: 'Song class 2', media: v1, thumb: t2, video: 'https://example.com/s.mp4'));
  String reels(int c) => [for (final l in allVideos(c)) l.title].join('\n');
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.dark, scaffoldBackgroundColor: C.bg, fontFamily: 'Inter', fontFamilyFallback: const ['Noto Sans Telugu', 'Noto Color Emoji']),
    home: Builder(
      builder: (c) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            BannerDeck(bg: C.bg, items: [
              for (final b in [t1, b1, b2])
                DeckItem(image: FileImage(File(b)), title: 'చందమామ రావే', sub: 'Class 1  •  Geyalu', button: 'Listen Now', onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => PlayerPage(title: 'Test', list: l, start: 0)))),
            ]),
            Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text('CLASS 1 REELS\n${reels(1)}')), Expanded(child: Text('OUTSIDE REELS\n${reels(0)}'))])),
          ]),
        ),
      ),
    ),
  ));
}
