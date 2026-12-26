import 'cloud_config.dart';
import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';

/// రంగుల జతలు (పై నుంచి కిందకి gradient)
const Map<String, List<Color>> kPal = {
  'teal': [Color(0xFF34B9B5), Color(0xFF0D4656)],
  'orange': [Color(0xFFF2A541), Color(0xFFA9431F)],
  'blue': [Color(0xFF6F7CF0), Color(0xFF28277F)],
  'green': [Color(0xFF5CC27F), Color(0xFF1A5F41)],
  'plum': [Color(0xFFC06AD6), Color(0xFF4F1C66)],
  'rose': [Color(0xFFEE7A8E), Color(0xFF83243F)],
};
const List<String> kPalOrder = ['teal', 'orange', 'blue', 'green', 'plum', 'rose'];

/// ఒక విభాగం: తెలుగు పాటలు / English Rhymes / పద్యాలు
class Sec {
  final String id;
  final String name;
  final String label;
  final String icon;
  final List<Color> grad;
  const Sec(this.id, this.name, this.label, this.icon, this.grad);
}

const kSecs = [
  Sec('bg', 'బాల గేయాలు', 'బాల గేయాలు', 'assets/icons/songs.png', [Color(0xFF5CC27F), Color(0xFF1A5F41)]),
  Sec('te', 'తెలుగు పాటలు', 'తెలుగు పాటలు', 'assets/icons/songs.png', [Color(0xFFD9619F), Color(0xFF8E1F5C)]),
  Sec('en', 'English Rhymes', 'Rhymes', 'assets/icons/rhymes.png', [Color(0xFF4E9FE0), Color(0xFF1A4E9A)]),
  Sec('pa', 'పద్యాలు', 'పద్యాలు', 'assets/icons/padyalu.png', [Color(0xFFE0904A), Color(0xFF93421A)]),
];

const kSecShort = {'bg': 'Bala Geyalu', 'te': 'Geyalu', 'en': 'Rhymes', 'pa': 'Padyalu'};

Sec secOf(String id) => kSecs.firstWhere((s) => s.id == id, orElse: () => kSecs.first);

const kClassNames = ['Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5'];

/// 0 = Special songs, 1–5 = తరగతులు
String clsName(int c) => c == 0 ? 'Special Songs' : (c == -1 ? 'Padyalu' : (c == -2 ? 'Patalu' : 'Class $c'));

/// ఒక పాట
class Song {
  String id;
  String title;
  String subtitle; // చిన్న వివరణ (banner, player లో)
  String? media; // MP3 path (యాప్ ఫోల్డర్‌లో)
  String? thumb; // 700 × 1000 బొమ్మ path
  String? cover; // player పైన cover బొమ్మ
  String? reel; // Music Flow (reels) బొమ్మ — 1080 × 2340
  String? video; // పాట video — player లో Video నొక్కితే reels లాగా
  String color;
  double order; // server లో వరుస (-1 = మామూలు వరుస)
  Song({required this.id, required this.title, this.subtitle = '', this.media, this.thumb, this.cover, this.reel, this.video, this.color = 'teal', this.order = -1});

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'subtitle': subtitle, 'media': media, 'thumb': thumb, 'cover': cover, 'reel': reel, 'video': video, 'color': color, 'order': order};

  /// server కి పంపే వివరాలు (phone లోని file paths పంపం)
  Map<String, dynamic> toCloud(int c, String sec) => {
        'cls': c,
        'sec': sec,
        'title': title,
        'subtitle': subtitle,
        'color': color,
        'order': order,
        'media': isUrl(media) ? media : null,
        'thumb': isUrl(thumb) ? thumb : null,
        'cover': isUrl(cover) ? cover : null,
        'reel': isUrl(reel) ? reel : null,
        'video': isUrl(video) ? video : null,
        'deleted': false,
      };

  static bool isUrl(String? p) => p != null && p.startsWith('http');
  static bool ok(String? p) => p != null && (isUrl(p) || File(p).existsSync());
  factory Song.fromJson(Map m) => Song(
        id: m['id'] as String,
        title: m['title'] as String,
        subtitle: (m['subtitle'] as String?) ?? '',
        media: m['media'] as String?,
        thumb: m['thumb'] as String?,
        cover: m['cover'] as String?,
        reel: m['reel'] as String?,
        video: m['video'] as String?,
        color: (m['color'] as String?) ?? 'teal',
        order: (m['order'] as num?)?.toDouble() ?? -1,
      );

  bool get hasAudio => ok(media);
  bool get hasVideo => ok(video);
  String? get image => ok(thumb) ? thumb : null;
  String? get coverImage => ok(cover) ? cover : image;
  /// Music Flow: reels బొమ్మ ఉంటే అది, లేకపోతే thumbnail
  String? get reelImage => ok(reel) ? reel : (image ?? coverImage);
  String get emoji => kEmoji[title] ?? '';
  String get glyph {
    final s = title.trim();
    if (s.isEmpty) return '♪';
    final r = s.runes.toList();
    final out = <int>[r.first];
    for (var i = 1; i < r.length; i++) {
      final c = r[i];
      final mark = (c >= 0x0C00 && c <= 0x0C03) || (c >= 0x0C3E && c <= 0x0C56);
      if (!mark) break;
      out.add(c);
    }
    return String.fromCharCodes(out);
  }
}

const Map<String, String> kEmoji = {
  'చందమామ రావే': '🌕', 'చిట్టి చిలకమ్మ': '🦜', 'బుజ్జి మేక': '🐐', 'ఏనుగమ్మ ఏనుగు': '🐘', 'వానా వానా వల్లప్పా': '🌧️',
  'తారంగం తారంగం': '🎠', 'బుర్రు పిట్ట': '🐦', 'చేత వెన్న ముద్ద': '🧈', 'ఉడతా ఉడతా ఊచ్': '🐿️', 'కాకీ కాకీ': '🐦',
  'ఒప్పుల కుప్ప': '👧', 'చుక్ చుక్ రైలు': '🚂', 'అమ్మ ఒడి': '🤱', 'మా బడి': '🏫', 'పూల తోట': '🌻',
  'పచ్చని చెట్టు': '🌳', 'సీతాకోక చిలుక': '🦋', 'నెమలి నాట్యం': '🦚', 'మన జెండా': '🇮🇳', 'రంగుల హరివిల్లు': '🌈',
  'వెన్నెల రాత్రి': '🌙', 'బంగారు పాప': '👶', 'చిన్ని చేప': '🐟', 'పల్లె పాట': '🏡', 'సూర్యుడు వచ్చాడు': '☀️',
  'Twinkle Twinkle': '⭐', 'Baa Baa Black Sheep': '🐑', 'Johny Johny': '🍬', 'Humpty Dumpty': '🥚', 'Rain Rain Go Away': '🌧️',
  'Jack and Jill': '⛰️', 'Hickory Dickory Dock': '🕰️', 'Row Your Boat': '🚣', 'Old MacDonald': '🐄', 'Wheels on the Bus': '🚌',
  'Mary Had a Little Lamb': '🐏', 'London Bridge': '🌉', 'Hot Cross Buns': '🥯', 'One Two Buckle My Shoe': '👞', 'Pussy Cat Pussy Cat': '🐱',
  'Little Bo Peep': '🐑', 'Ding Dong Bell': '🔔', 'Little Miss Muffet': '🕷️', 'Hey Diddle Diddle': '🐮', 'Rock-a-bye Baby': '🍼',
  'Itsy Bitsy Spider': '🕷️', "If You're Happy": '😊', 'Five Little Ducks': '🦆', 'Ten Little Fingers': '🖐️', 'Head Shoulders Knees and Toes': '🧍',
};

/// మొదట కనిపించే పాటల పేర్లు (Admin లో మార్చుకోవచ్చు, MP3 జోడించుకోవచ్చు)
const Map<String, List<List<String>>> kSeed = {
  'te': [
    ['చందమామ రావే', 'చిట్టి చిలకమ్మ', 'బుజ్జి మేక', 'ఏనుగమ్మ ఏనుగు', 'వానా వానా వల్లప్పా'],
    ['తారంగం తారంగం', 'బుర్రు పిట్ట', 'చేత వెన్న ముద్ద', 'ఉడతా ఉడతా ఊచ్', 'కాకీ కాకీ'],
    ['ఒప్పుల కుప్ప', 'చుక్ చుక్ రైలు', 'అమ్మ ఒడి', 'మా బడి', 'పూల తోట'],
    ['పచ్చని చెట్టు', 'సీతాకోక చిలుక', 'నెమలి నాట్యం', 'మన జెండా', 'రంగుల హరివిల్లు'],
    ['వెన్నెల రాత్రి', 'బంగారు పాప', 'చిన్ని చేప', 'పల్లె పాట', 'సూర్యుడు వచ్చాడు'],
  ],
  'en': [
    ['Twinkle Twinkle', 'Baa Baa Black Sheep', 'Johny Johny', 'Humpty Dumpty', 'Rain Rain Go Away'],
    ['Jack and Jill', 'Hickory Dickory Dock', 'Row Your Boat', 'Old MacDonald', 'Wheels on the Bus'],
    ['Mary Had a Little Lamb', 'London Bridge', 'Hot Cross Buns', 'One Two Buckle My Shoe', 'Pussy Cat Pussy Cat'],
    ['Little Bo Peep', 'Ding Dong Bell', 'Little Miss Muffet', 'Hey Diddle Diddle', 'Rock-a-bye Baby'],
    ['Itsy Bitsy Spider', "If You're Happy", 'Five Little Ducks', 'Ten Little Fingers', 'Head Shoulders Knees and Toes'],
  ],
  'pa': [
    ['వేమన పద్యం – 1', 'వేమన పద్యం – 2', 'సుమతీ పద్యం – 1', 'సుమతీ పద్యం – 2', 'భాస్కర పద్యం – 1'],
    ['వేమన పద్యం – 3', 'వేమన పద్యం – 4', 'సుమతీ పద్యం – 3', 'సుమతీ పద్యం – 4', 'భాస్కర పద్యం – 2'],
    ['వేమన పద్యం – 5', 'సుమతీ పద్యం – 5', 'భాస్కర పద్యం – 3', 'దాశరథీ పద్యం – 1', 'కృష్ణ పద్యం – 1'],
    ['వేమన పద్యం – 6', 'సుమతీ పద్యం – 6', 'భాస్కర పద్యం – 4', 'దాశరథీ పద్యం – 2', 'కృష్ణ పద్యం – 2'],
    ['వేమన పద్యం – 7', 'సుమతీ పద్యం – 7', 'భాస్కర పద్యం – 5', 'దాశరథీ పద్యం – 3', 'కృష్ణ పద్యం – 3'],
  ],
};

String libKey(int cls, String sec) => 'c$cls|$sec';

// ───────── తరగతి పాఠాలు (Videos + PDF) ─────────
/// grp: 'rd' = Readiness, 'sub' = తరగతి subjects, 'pd' = Picture Dictionary
/// subj: 'te' తెలుగు, 'en' English, 'ma' గణితం
class Subj {
  final String id, name, emoji, color;
  const Subj(this.id, this.name, this.emoji, this.color);
}

/// ప్రతి భాగంలోని boxes (titles English లోనే)
const kGroups = <String, List<Subj>>{
  'rd': [
    Subj('te', 'Telugu', '✍️', 'teal'),
    Subj('en', 'English', '🔤', 'blue'),
    Subj('ma', 'Maths', '🔢', 'orange'),
    Subj('so', 'Songs', '🎤', 'green'),
    Subj('rh', 'Rhymes', '🎸', 'plum'),
    Subj('sp', 'Special Songs', '⭐', 'rose'),
  ],
  'sub': [Subj('te', 'Telugu', '✍️', 'teal'), Subj('en', 'English', '🔤', 'blue'), Subj('ma', 'Maths', '🔢', 'orange')],
  'ss': [Subj('so', 'Songs', '🎶', 'green'), Subj('rh', 'Rhymes', '🎸', 'blue'), Subj('kt', 'Kathalu', '📖', 'orange'), Subj('st', 'Stories', '📚', 'rose')],
  'lib': [Subj('te', 'Telugu', '📖', 'teal'), Subj('en', 'English', '📘', 'blue'), Subj('ts', 'Telugu Stories', '🐘', 'orange'), Subj('es', 'English Stories', '🦊', 'green')],
  // Class 3–5 Work Books (lesson → worksheets)
  'wb': [Subj('te', 'Telugu', '📗', 'teal'), Subj('en', 'English', '📘', 'blue'), Subj('ma', 'Maths', '📙', 'orange'), Subj('ev', 'EVS', '🌿', 'green')],
  // మొదటి page "Learn more" — అన్ని classes కి ఒకటే (cls 0)
  // మంచి మాటలు — topics లేవు, నేరుగా reels
  'mm': [Subj('all', 'మంచి మాటలు', '💬', 'rose')],
  'gk': [
    Subj('an', 'Animals', '🐘', 'orange'), Subj('bd', 'Birds', '🐦', 'teal'), Subj('fr', 'Fruits', '🍎', 'rose'), Subj('vg', 'Vegetables', '🥕', 'green'),
    Subj('fl', 'Flowers', '🌸', 'plum'), Subj('vh', 'Vehicles', '🚌', 'blue'), Subj('st', 'States', '🗺️', 'green'), Subj('in', 'Our India', '🇮🇳', 'orange'),
    Subj('pl', 'Planets', '🪐', 'blue'), Subj('co', 'Colours', '🎨', 'rose'), Subj('dy', 'Days & Months', '📅', 'teal'), Subj('jb', 'Jobs', '🧑‍🚒', 'orange'),
  ],
  // Tables — నేరుగా line కి 3 (PDF / video)
  'tb': [Subj('au', 'Audio', '🎧', 'teal'), Subj('vd', 'Videos', '🎬', 'blue')],
  'spk': [Subj('gr', 'Greetings', '👋', 'blue'), Subj('dl', 'Daily Use', '🗨️', 'teal'), Subj('sc', 'At School', '🏫', 'orange'), Subj('hm', 'At Home', '🏠', 'green'), Subj('qs', 'Questions', '❓', 'plum'), Subj('wd', 'Words', '🔤', 'rose')],
};
const kLearnMore = ['mm', 'gk', 'spk', 'tb'];
const kGrpNames = {'rd': 'Readiness', 'sub': 'Subjects', 'ss': 'Songs & Stories', 'lib': 'Library', 'bn': 'Banners', 'wb': 'Work Books', 'ws': 'Worksheets', 'mm': 'మంచి మాటలు', 'gk': 'GK', 'spk': 'Spoken', 'tb': 'Tables'};
/// ప్రతి class పైన banners (నొక్కితే video)
const kBannerSubj = [Subj('bn', 'Banners', '🎬', 'blue')];

/// Readiness Class 1 లో మాత్రమే
List<String> groupsOf(int cls) => cls == 0 ? kLearnMore : ['rd', 'sub', if (cls >= 3) 'wb', 'ss', 'lib'];

class Lesson {
  String id;
  int cls;
  String grp, subj, title;
  String? thumb, video, pdf;
  String? banner; // class పైన banners లో చూపించే బొమ్మ (1000×1100)
  int pages;
  double order;
  Lesson({required this.id, required this.cls, required this.grp, required this.subj, required this.title, this.thumb, this.video, this.pdf, this.banner, this.pages = 0, this.order = 0});

  factory Lesson.fromMap(String id, Map m) => Lesson(
        id: id,
        cls: (m['cls'] as num?)?.toInt() ?? 1,
        grp: (m['grp'] as String?) ?? 'sub',
        subj: (m['subj'] as String?) ?? 'te',
        title: (m['title'] as String?) ?? '',
        thumb: m['thumb'] as String?,
        video: m['video'] as String?,
        pdf: m['pdf'] as String?,
        banner: m['banner'] as String?,
        pages: (m['pages'] as num?)?.toInt() ?? 0,
        order: (m['order'] as num?)?.toDouble() ?? 0,
      );

  /// Admin ఇంకా upload చేయని చోట్ల — చూడటానికి sample పాఠాలు, banners
  static Map<String, Lesson> demos(Set<String> filled) {
    final out = <String, Lesson>{};
    for (var c = 1; c <= 5; c++) {
      for (final g in groupsOf(c)) {
        for (final s in kGroups[g]!) {
          if (filled.contains('$c|$g|${s.id}')) continue;
          if (g == 'wb') {
            // sample: 3 lessons, ఒక్కో దానిలో 6 worksheets (PDF)
            const names = {'te': ['అక్షరాలు', 'గుణింతాలు', 'పదాలు'], 'en': ['Letters', 'Words', 'Sentences'], 'ma': ['Numbers', 'Addition', 'Shapes'], 'ev': ['My Family', 'Plants', 'Animals']};
            for (var i = 1; i <= 3; i++) {
              final id = 'demo-$c-wb-${s.id}-$i';
              out[id] = Lesson(id: id, cls: c, grp: 'wb', subj: s.id, title: names[s.id]![i - 1], order: i.toDouble());
              for (var k = 1; k <= 6; k++) {
                final wid = '$id-ws$k';
                out[wid] = Lesson(id: wid, cls: c, grp: 'ws', subj: id, title: 'Worksheet $k', pdf: 'asset:assets/demo/p_${s.id == 'ev' ? 'en' : s.id}.pdf', pages: 3, order: k.toDouble());
              }
            }
            continue;
          }
          for (var i = 1; i <= 3; i++) {
            final pdf = g == 'lib' || (const ['te', 'en', 'ma'].contains(s.id) && i == 2);
            final pk = g == 'lib' ? 'lib_${s.id}' : s.id;
            final id = 'demo-$c-$g-${s.id}-$i';
            out[id] = Lesson(
              id: id, cls: c, grp: g, subj: s.id,
              title: '${s.name} · Lesson $i',
              thumb: 'asset:assets/demo/t_${g}_${s.id}_$i.jpg',
              video: pdf ? null : 'asset:assets/demo/v_lesson.mp4',
              pdf: pdf ? 'asset:assets/demo/p_$pk.pdf' : null,
              pages: pdf ? 3 : 0,
              order: i.toDouble(),
            );
          }
        }
      }
      if (c == 1) {
        // GK, Spoken sample reels (Admin ఒక్క video పెట్టినా పోతాయి)
        for (final g in const ['gk', 'spk']) {
          if (filled.any((f) => f.startsWith('0|$g|'))) continue;
          final t0 = kGroups[g]!.first.id;
          for (var j = 1; j <= 3; j++) {
            final id = 'demo-0-$g-$t0-$j';
            out[id] = Lesson(id: id, cls: 0, grp: g, subj: t0, title: '${kGrpNames[g]} $j', thumb: 'asset:assets/demo/t_ss_${const ['so', 'rh', 'kt'][j - 1]}_$j.jpg', video: 'asset:assets/demo/v_lesson.mp4', order: j.toDouble());
          }
        }
      }
      if (c == 1 && !filled.contains('0|mm|all')) {
        // మంచి మాటలు sample reels (Admin upload చేయగానే పోతాయి)
        for (var j = 1; j <= 3; j++) {
          final id = 'demo-0-mm-all-$j';
          out[id] = Lesson(id: id, cls: 0, grp: 'mm', subj: 'all', title: 'మంచి మాట $j', thumb: 'asset:assets/demo/t_ss_st_$j.jpg', video: 'asset:assets/demo/v_lesson.mp4', order: j.toDouble());
        }
      }
      // Tables — 1 నుంచి 20 వరకు boxes (Audio, Videos); Admin పెట్టగానే samples పోతాయి
      if (c == 1) {
        for (final sub in const ['au', 'vd']) {
          if (filled.contains('0|tb|$sub')) continue;
          for (var t = 1; t <= 20; t++) {
            final id = 'demo-0-tb-$sub-$t';
            out[id] = Lesson(id: id, cls: 0, grp: 'tb', subj: sub, title: '$t Table', video: sub == 'vd' ? 'asset:assets/demo/v_lesson.mp4' : null, order: t.toDouble());
          }
        }
      }
      if (!filled.contains('$c|bn|bn')) {
        for (var j = 1; j <= 2; j++) {
          final id = 'demo-$c-bn-bn-$j';
          out[id] = Lesson(id: id, cls: c, grp: 'bn', subj: 'bn', title: j == 1 ? 'Welcome to Class $c' : 'Fun Learning Videos', thumb: 'asset:assets/demo/b_${c}_$j.jpg', video: 'asset:assets/demo/v_banner.mp4', order: j.toDouble());
        }
      }
    }
    return out;
  }

  Map<String, dynamic> toMap() => {'cls': cls, 'grp': grp, 'subj': subj, 'title': title, 'thumb': thumb, 'video': video, 'pdf': pdf, 'banner': banner, 'pages': pages, 'order': order, 'deleted': false};
  /// http link లేదా app లోపలి sample (asset:)
  static bool isSrc(String? p) => p != null && (p.startsWith('http') || p.startsWith('asset:'));
  bool get demo => id.startsWith('demo-');
  bool get hasPdf => isSrc(pdf);
  bool get hasVideo => isSrc(video);
  bool get ready => hasPdf || hasVideo;
}

class BannerData {
  final String asset;
  final String title;
  final String sec; // నొక్కితే ఏ విభాగం
  const BannerData(this.asset, this.title, this.sec);
}

const kBanners = [
  BannerData('assets/banners/b1.jpg', 'చిన్నారి', 'te'),
  BannerData('assets/banners/b2.jpg', 'చందమామ రావే', 'te'),
  BannerData('assets/banners/b3.jpg', 'అక్షరాల ఆట ABCD రైమ్', 'en'),
  BannerData('assets/banners/b4.jpg', 'అలిగిన చిన్నపిల్లా', 'te'),
];

/// ఫోన్‌లో సేవ్ అయ్యే సమాచారం
class Store extends ChangeNotifier {
  Store._();
  static final Store I = Store._();

  late SharedPreferences _sp;
  Map<String, List<Song>> lib = {};
  int cls = 1; // ఎంచుకున్న తరగతి
  Map<String, Lesson> lessons = Lesson.demos(const <String>{}); // తరగతి పాఠాలు (server నుంచి; లేని చోట్ల sample)
  Set<String> likes = {}; // 'c1|te#id'
  /// మొదటి page boxes బొమ్మలు (Admin upload): '0' = Audio, '1'–'5' = Class 1–5
  Map<String, String> hubImg = {};
  /// Admin ఆపేసినవి (ఉదా: 'hub3' = Class 3 box, 'gk', 'c3|wb' = Class 3 Work Books) — ఇవి app లో కనిపించవు
  Set<String> hidden = {};
  bool shown(String k) => !hidden.contains(k);
  void applyHidden(Map<String, dynamic> m) {
    final n = {for (final e in m.entries) if (e.value == true) e.key};
    if (n.length == hidden.length && n.containsAll(hidden)) return;
    hidden = n;
    try {
      _sp.setString('ch_hide', jsonEncode(n.toList()));
    } catch (_) {}
    notifyListeners();
  }

  void applyHub(Map<String, dynamic> m) {
    m = Map<String, dynamic>.from(r2fix(m) as Map);
    final n = {for (final e in m.entries) if (e.value is String && (e.value as String).startsWith('http')) e.key: e.value as String};
    final same = n.length == hubImg.length && n.entries.every((e) => hubImg[e.key] == e.value);
    hubImg = n;
    try {
      _sp.setString('ch_hub', jsonEncode(n)); // తర్వాత app తెరిస్తే వెంటనే — server కోసం ఆగకుండా
    } catch (_) {}
    if (!same) notifyListeners();
  }
  List<String> recent = []; // 'c1|te#id'
  List<String> downloads = []; // download చేసిన పాటలు
  List<String> searches = []; // search history
  String? userName; // Listen Together పేరు
  bool autoApprove = false;
  bool light = false; // తెల్లని theme
  // Listen Together room (యాప్ తెరిచి ఉన్నంత వరకే)
  String? room;
  bool roomHost = false;
  List<String> roomMembers = [];
  String? pin;
  Map<String, dynamic> bannerImg = {}; // index -> path
  List<bool> bannerOn = List.filled(kBanners.length, true);
  // ఒక్కో banner కి app లోని బొమ్మ (కొత్తగా add చేసినవాటికి null) — ఎన్నైనా add / delete
  List<String?> bannerAsset = [for (final b in kBanners) b.asset];
  int get bannerCount => bannerAsset.length;
  BannerData? bData(int i) {
    final a = i < bannerAsset.length ? bannerAsset[i] : null;
    for (final b in kBanners) {
      if (b.asset == a) return b;
    }
    return null;
  }

  String bSec(int i) => bData(i)?.sec ?? 'te';

  /// కొత్త banner — చివర
  void addBanner() {
    bannerAsset.add(null);
    bannerOn.add(true);
    putBanners();
    notifyListeners();
  }

  /// banner తీసేయడం — తర్వాతి వాటి నంబర్లు ఒకటి తగ్గుతాయి
  void removeBanner(int i) {
    if (i < 0 || i >= bannerAsset.length) return;
    Map<String, dynamic> shift(Map<String, dynamic> m) {
      final r = <String, dynamic>{};
      m.forEach((k, v) {
        final n = int.tryParse(k);
        if (n == null || n == i) return;
        r['${n > i ? n - 1 : n}'] = v;
      });
      return r;
    }
    bannerImg = shift(bannerImg);
    bannerTitle = shift(bannerTitle);
    bannerSub = shift(bannerSub);
    bannerSong = shift(bannerSong);
    bannerAsset.removeAt(i);
    bannerOn.removeAt(i);
    putBanners();
    notifyListeners();
  }

  void _readBannerList(dynamic assets, dynamic on) {
    if (assets is List) bannerAsset = [for (final a in assets) a is String && a.isNotEmpty ? a : null];
    final o = (on as List?)?.map((e) => e == true).toList();
    if (o != null && o.length == bannerAsset.length) {
      bannerOn = o;
    } else {
      bannerOn = [for (var k = 0; k < bannerAsset.length; k++) (o != null && k < o.length) ? o[k] : true];
    }
  }
  Map<String, dynamic> bannerTitle = {}; // index -> title (Admin లో మార్చింది)
  Map<String, dynamic> bannerSub = {}; // index -> subtitle
  Map<String, dynamic> bannerSong = {}; // index -> song id (banner నొక్కితే ఈ పాట play)
  bool subscribed = false;
  String? phone; // login అయిన mobile number

  String bTitle(int i) {
    final t = bannerTitle['$i'] as String?;
    return (t != null && t.trim().isNotEmpty) ? t : (bData(i)?.title ?? '');
  }

  String bSub(int i) => (bannerSub['$i'] as String?) ?? '';

  void toggleSub() {
    subscribed = !subscribed;
    save();
  }

  List<Song> songs(int c, String sec) => lib[libKey(c, sec)] ??= [];

  int countFor(int c) => kSecs.fold(0, (a, s) => a + songs(c, s.id).length);

  Song? find(String ref) {
    final i = ref.indexOf('#');
    if (i < 0) return null;
    final l = lib[ref.substring(0, i)];
    if (l == null) return null;
    for (final s in l) {
      if (s.id == ref.substring(i + 1)) return s;
    }
    return null;
  }

  /// Special Songs — 18 బాక్సులు (MP3 / బొమ్మలు Admin లో)
  static const _special = [
    'వందేమాతరం', 'జనగణమన', 'మా తెలుగు తల్లికి', 'బతుకమ్మ పాట', 'సంక్రాంతి పాట', 'దీపావళి పాట',
    'వినాయక చవితి పాట', 'ఉగాది పాట', 'బాలల దినోత్సవం పాట', 'గురువు పాట', 'అమ్మ పాట', 'నాన్న పాట',
    'స్వాతంత్ర్య దినోత్సవం', 'గణతంత్ర దినోత్సవం', 'పుట్టినరోజు పాట', 'జెండా పండుగ', 'ప్రకృతి పాట', 'స్నేహం పాట',
  ];
  bool spSeeded = false;
  bool bgSeeded = false;
  bool bgOrdered = false; // ఒక్కసారి మాత్రమే వరుస — తర్వాత Admin ఇష్టం

  /// Class 1 బాల గేయాలు — మొదటి పేర్లు (Admin లో MP3 / బొమ్మ జోడించవచ్చు)
  static const _bala1 = ['నా కాళ్ల గజ్జెలు', 'కొయ్యగుర్రం', 'ఆనందం', 'ఏనుగమ్మ', 'చిట్టి చిలకమ్మ', 'తారంగం', 'దాగుడు మూతలు'];

  /// మీరు చెప్పిన బాల గేయాలు ఇప్పటికే Class 1 లో వేరే విభాగంలో (Patalu లాంటివి) ఉంటే — అవే పాటలు (MP3 తో సహా) బాల గేయాల్లోకి
  void _moveBala() {
    // ళ్ళ / ళ్ల, ఖాళీలు, గుర్తులు — అన్నీ ఒకేలా చూసి పోల్చుతాం
    String n(String t) => t.replaceAll('ళ్ళ', 'ళ్ల').replaceAll(RegExp(r'[\s\-–.,!\u200c\u200d]'), '');
    bool same(String a, String b) {
      final x = n(a), y = n(b);
      return x.isNotEmpty && y.isNotEmpty && (x == y || x.contains(y) || y.contains(x));
    }

    // బాల గేయాలు అన్నీ "పాటలు" box (-2) లోనే — 1–5 తరగతుల్లో ఉన్నవి ఇక్కడికి
    final bg = songs(-2, 'bg');
    for (final r in likes.toList()) {
      final m = RegExp(r'^c[1-5]\|bg#(.+)$').firstMatch(r);
      if (m != null && bg.any((y) => y.id == m.group(1))) {
        likes.remove(r);
        likes.add('${libKey(-2, 'bg')}#${m.group(1)}');
      }
    }
    var moved = 0;
    for (var c = 1; c <= 5; c++) {
      final l = songs(c, 'bg');
      for (final x in [...l]) {
        l.remove(x);
        if (!bg.any((y) => y.id == x.id)) bg.add(x);
        // ఇష్టమైనవి (♥) కూడా కొత్త చోటుకి
        if (likes.remove('${libKey(c, 'bg')}#${x.id}')) likes.add('${libKey(-2, 'bg')}#${x.id}');
        moved++;
        if (Cloud.ready && Cloud.admin) Cloud.setSong(x.id, x.toCloud(-2, 'bg')).catchError((_) {});
      }
    }
    for (var i = 0; i < _bala1.length; i++) {
      Song? found;
      String? from;
      for (final sec in ['te', 'en', 'pa']) {
        for (final x in songs(1, sec)) {
          if (same(x.title, _bala1[i])) {
            found = x;
            from = sec;
            break;
          }
        }
        if (found != null) break;
      }
      if (found == null) continue;
      songs(1, from!).remove(found);
      moved++;
      // అదే పేరుతో ఉన్న ఖాళీ (MP3 లేని) placeholder ని దీనితో మార్చుతాం
      final ph = bg.indexWhere((x) => x.id.startsWith('bg1_') && !x.hasAudio && same(x.title, _bala1[i]));
      if (ph >= 0) {
        bg[ph] = found;
      } else if (!bg.contains(found)) {
        bg.add(found);
      }
      if (Cloud.ready && Cloud.admin) Cloud.setSong(found.id, found.toCloud(-2, 'bg')).catchError((_) {});
    }
    if (moved == 0 && bgOrdered) return;
    bgOrdered = true;
    // మీరు చెప్పిన వరుసలోనే — నా కాళ్ల గజ్జెలు మొదట
    int rank(Song x) {
      final k = _bala1.indexWhere((t) => same(x.title, t));
      return k < 0 ? 100 + bg.indexOf(x) : k;
    }

    final ranked = [...bg]..sort((a, b) => rank(a).compareTo(rank(b)));
    bg
      ..clear()
      ..addAll(ranked);
    for (var i = 0; i < bg.length; i++) {
      if (bg[i].order != i.toDouble()) {
        bg[i].order = i.toDouble();
        if (Cloud.ready && Cloud.admin) Cloud.setSong(bg[i].id, bg[i].toCloud(-2, 'bg')).catchError((_) {});
      }
    }
  }

  void _seedBala() {
    if (bgSeeded) return;
    bgSeeded = true;
    final l = songs(-2, 'bg');
    if (l.isNotEmpty || songs(1, 'bg').isNotEmpty) return;
    for (var i = 0; i < _bala1.length; i++) {
      l.add(Song(id: 'bg1_$i', title: _bala1[i], color: kPalOrder[i % kPalOrder.length], order: i.toDouble()));
    }
  }

  void _seedSpecial() {
    if (spSeeded) return;
    spSeeded = true;
    final l = songs(0, 'te');
    if (l.isEmpty && songs(0, 'en').isEmpty && songs(0, 'pa').isEmpty) {
      for (var i = 0; i < _special.length; i++) {
        l.add(Song(id: 'sp_$i', title: _special[i], color: kPalOrder[i % kPalOrder.length]));
      }
    }
  }

  void _seed() {
    for (var c = 1; c <= 5; c++) {
      for (final s in kSecs) {
        final names = kSeed[s.id]?[c - 1] ?? const <String>[];
        lib[libKey(c, s.id)] = [
          for (var i = 0; i < names.length; i++)
            Song(id: 's${c}_${s.id}_$i', title: names[i], color: kPalOrder[(i + c) % kPalOrder.length]),
        ];
      }
    }
  }

  Future<void> load() async {
    _sp = await SharedPreferences.getInstance();
    try {
      final h = _sp.getString('ch_hub');
      if (h != null) hubImg = Map<String, String>.from(jsonDecode(h) as Map);
      final hd = _sp.getString('ch_hide');
      if (hd != null) hidden = Set<String>.from(jsonDecode(hd) as List);
    } catch (_) {}
    try {
      final raw = _sp.getString('ch_state');
      if (raw == null) {
        _seed();
        _seedSpecial();
        _seedBala();
        return;
      }
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final l = (m['lib'] as Map?) ?? {};
      lib = {for (final e in l.entries) e.key as String: [for (final s in (e.value as List)) Song.fromJson(s as Map)]};
      cls = ((m['cls'] as num?) ?? 1).clamp(-2, 5).toInt(); // -1 = పద్యాలు box, -2 = బాల గేయాలు box
      likes = Set<String>.from(m['likes'] ?? []);
      recent = List<String>.from(m['recent'] ?? []);
      downloads = List<String>.from(m['downloads'] ?? []);
      searches = List<String>.from(m['searches'] ?? []);
      userName = m['userName'] as String?;
      autoApprove = m['autoApprove'] == true;
      light = m['light'] == true;
      pin = m['pin'] as String?;
      bannerImg = Map<String, dynamic>.from(m['bannerImg'] ?? {});
      bannerTitle = Map<String, dynamic>.from(m['bannerTitle'] ?? {});
      bannerSub = Map<String, dynamic>.from(m['bannerSub'] ?? {});
      bannerSong = Map<String, dynamic>.from(m['bannerSong'] ?? {});
      subscribed = (m['subscribed'] as bool?) ?? false;
      phone = m['phone'] as String?;
      _readBannerList(m['bannerAsset'] ?? [for (final b in kBanners) b.asset], m['bannerOn']);
      if (lib.isEmpty) _seed();
      spSeeded = m['spSeeded'] == true;
      bgSeeded = m['bgSeeded'] == true;
      bgOrdered = m['bgOrdered'] == true;
      _seedSpecial();
      _seedBala();
      _moveBala();
    } catch (_) {
      _seed();
      _seedSpecial();
      _seedBala();
    }
  }

  void save() {
    _sp.setString(
      'ch_state',
      jsonEncode({
        'lib': {for (final e in lib.entries) e.key: [for (final s in e.value) s.toJson()]},
        'cls': cls,
        'likes': likes.toList(),
        'recent': recent,
        'downloads': downloads,
        'searches': searches,
        'userName': userName,
        'autoApprove': autoApprove,
        'light': light,
        'spSeeded': spSeeded,
        'bgSeeded': bgSeeded,
        'bgOrdered': bgOrdered,
        'pin': pin,
        'bannerImg': bannerImg,
        'bannerOn': bannerOn,
        'bannerAsset': bannerAsset,
        'bannerTitle': bannerTitle,
        'bannerSub': bannerSub,
        'bannerSong': bannerSong,
        'subscribed': subscribed,
        'phone': phone,
      }),
    );
    notifyListeners();
  }

  void applyLessons(Map<String, dynamic> m) {
    m = Map<String, dynamic>.from(r2fix(m) as Map);
    final out = <String, Lesson>{};
    m.forEach((id, v) {
      if (v is! Map || v['deleted'] == true) return;
      out[id] = Lesson.fromMap(id, v);
    });
    out.addAll(Lesson.demos({for (final l in out.values) '${l.cls}|${l.grp}|${l.subj}'}));
    lessons = out;
    notifyListeners();
  }

  /// Admin కోసం — sample లేకుండా
  List<Lesson> realLessonsOf(int cls, String grp, String subj) => lessonsOf(cls, grp, subj).where((l) => !l.demo).toList();

  List<Lesson> lessonsOf(int cls, String grp, String subj) {
    final l = lessons.values.where((x) => x.cls == cls && x.grp == grp && x.subj == subj).toList();
    l.sort((a, b) => a.order.compareTo(b.order));
    return l;
  }

  void setClass(int c) {
    cls = c;
    save();
  }

  bool liked(String ref) => likes.contains(ref);
  void toggleLike(String ref) {
    likes.contains(ref) ? likes.remove(ref) : likes.add(ref);
    save();
  }

  void played(String ref) {
    recent.remove(ref);
    recent.insert(0, ref);
    if (recent.length > 60) recent = recent.sublist(0, 60);
    save();
  }

  void addSearch(String q) {
    q = q.trim();
    if (q.isEmpty) return;
    searches.remove(q);
    searches.insert(0, q);
    if (searches.length > 10) searches = searches.sublist(0, 10);
    save();
  }

  void removeSearch(String q) {
    searches.remove(q);
    save();
  }

  // server room లో ఉన్నవాళ్లు: id → పేరు
  Map<String, String> roomPeople = {};
  Map<String, String> roomPending = {};
  bool roomWaiting = false; // host ఒప్పుకోవాలి

  void startRoom(String name, String code, {required bool host}) {
    userName = name;
    room = code;
    roomHost = host;
    roomMembers = [name];
    roomPeople = {};
    roomPending = {};
    roomWaiting = false;
    save();
  }

  void setRoomPeople(Map<String, String> people, Map<String, String> pending, {required bool waiting, required bool auto}) {
    roomPeople = people;
    roomPending = pending;
    roomWaiting = waiting;
    autoApprove = auto;
    roomMembers = people.values.toList();
    notifyListeners();
  }

  void leaveRoom() {
    room = null;
    roomHost = false;
    roomMembers = [];
    notifyListeners();
  }

  void removeMember(String name) {
    roomMembers.remove(name);
    notifyListeners();
  }

  void toggleAutoApprove() {
    autoApprove = !autoApprove;
    save();
  }

  void logout() {
    phone = null;
    save();
  }

  void addDownload(String ref) {
    downloads.remove(ref);
    downloads.insert(0, ref);
    save();
  }

  Song addSong(int c, String sec, String title, {String subtitle = ''}) {
    final l = songs(c, sec);
    final s = Song(
        id: 'u${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        subtitle: subtitle,
        color: kPalOrder[l.length % kPalOrder.length],
        order: l.length.toDouble());
    l.add(s);
    save();
    putSong(c, sec, s);
    return s;
  }

  /// పాటలో మార్పు — phone లో వెంటనే, server లో కూడా (అందరికీ)
  Future<void> putSong(int c, String sec, Song s) async {
    final l = songs(c, sec);
    if (s.order < 0) s.order = l.indexOf(s).toDouble();
    save();
    await Cloud.setSong(s.id, s.toCloud(c, sec));
  }

  void removeSong(int c, String sec, Song s) {
    songs(c, sec).remove(s);
    final ref = '${libKey(c, sec)}#${s.id}';
    likes.remove(ref);
    recent.remove(ref);
    save();
    Cloud.setSong(s.id, {'cls': c, 'sec': sec, 'deleted': true}).catchError((_) {});
  }

  /// Admin లో swipe — పాటను వేరే తరగతి / విభాగంలోకి మార్చడం
  void transfer(int c, String sec, Song s, int toC, String toSec) {
    if (c == toC && sec == toSec) return;
    songs(c, sec).remove(s);
    final l2 = songs(toC, toSec);
    s.order = l2.length.toDouble();
    l2.add(s);
    final oldRef = '${libKey(c, sec)}#${s.id}', newRef = '${libKey(toC, toSec)}#${s.id}';
    if (likes.remove(oldRef)) likes.add(newRef);
    recent.remove(oldRef);
    save();
    Cloud.setSong(s.id, s.toCloud(toC, toSec)).catchError((_) {});
  }

  void move(int c, String sec, int from, int to) {
    final l = songs(c, sec);
    if (to > from) to--;
    final s = l.removeAt(from);
    l.insert(to, s);
    for (var i = 0; i < l.length; i++) {
      l[i].order = i.toDouble();
    }
    save();
    // మొదటిసారి server కి వెళ్లని పాటలు కూడా పూర్తిగా పంపుతాం
    for (final x in l) {
      Cloud.setSong(x.id, x.toCloud(c, sec)).catchError((_) {});
    }
  }

  /// Banners మార్పు — server కి
  void putBanners() {
    save();
    Cloud.setBanners({
      'img': {for (final e in bannerImg.entries) if (Song.isUrl(e.value as String?)) e.key: e.value},
      'title': bannerTitle,
      'sub': bannerSub,
      'song': bannerSong,
      'on': bannerOn,
      'assets': [for (final a in bannerAsset) a ?? ''],
    }).catchError((_) {});
  }

  /// Server నుంచి వచ్చిన catalog ని phone లోని జాబితాలో కలుపుతుంది
  void applyCatalog(Map<String, dynamic> songsMap, Map<String, dynamic> banners) {
    songsMap = Map<String, dynamic>.from(r2fix(songsMap) as Map);
    banners = Map<String, dynamic>.from(r2fix(banners) as Map);
    songsMap.forEach((id, v) {
      if (v is! Map) return;
      final d = Map<String, dynamic>.from(v);
      Song? cur;
      String? curKey;
      for (final e in lib.entries) {
        for (final x in e.value) {
          if (x.id == id) {
            cur = x;
            curKey = e.key;
          }
        }
      }
      if (cur != null) lib[curKey]!.remove(cur);
      if (d['deleted'] == true) return;
      final c = (d['cls'] as num?)?.toInt() ?? 1;
      final sec = (d['sec'] as String?) ?? 'te';
      final s = cur ?? Song(id: id, title: '');
      s.title = (d['title'] as String?) ?? s.title;
      s.subtitle = (d['subtitle'] as String?) ?? s.subtitle;
      s.color = (d['color'] as String?) ?? s.color;
      if (d.containsKey('order')) s.order = (d['order'] as num?)?.toDouble() ?? s.order;
      if (d.containsKey('media')) s.media = (d['media'] as String?) ?? (Song.isUrl(s.media) ? null : s.media);
      if (d.containsKey('thumb')) s.thumb = (d['thumb'] as String?) ?? (Song.isUrl(s.thumb) ? null : s.thumb);
      if (d.containsKey('cover')) s.cover = (d['cover'] as String?) ?? (Song.isUrl(s.cover) ? null : s.cover);
      if (d.containsKey('reel')) s.reel = (d['reel'] as String?) ?? (Song.isUrl(s.reel) ? null : s.reel);
      if (d.containsKey('video')) s.video = (d['video'] as String?) ?? (Song.isUrl(s.video) ? null : s.video);
      songs(c, sec).add(s);
    });
    for (final l in lib.values) {
      final idx = {for (var i = 0; i < l.length; i++) l[i].id: i};
      l.sort((a, b) => (a.order >= 0 ? a.order : idx[a.id]!.toDouble()).compareTo(b.order >= 0 ? b.order : idx[b.id]!.toDouble()));
    }
    if (banners.isNotEmpty) {
      if (banners['img'] is Map) bannerImg = Map<String, dynamic>.from(banners['img'] as Map);
      if (banners['title'] is Map) bannerTitle = Map<String, dynamic>.from(banners['title'] as Map);
      if (banners['sub'] is Map) bannerSub = Map<String, dynamic>.from(banners['sub'] as Map);
      if (banners['song'] is Map) bannerSong = Map<String, dynamic>.from(banners['song'] as Map);
      if (banners['assets'] is List) {
        _readBannerList(banners['assets'], banners['on']);
      } else {
        _readBannerList([for (final b in kBanners) b.asset], banners['on']);
      }
    }
    _moveBala();
    save();
  }


  /// ఎంచుకున్న ఫైల్‌ని యాప్ ఫోల్డర్‌లోకి కాపీ చేస్తుంది
  Future<String> keepFile(String src) async {
    final dir = await getApplicationDocumentsDirectory();
    final ext = src.contains('.') ? src.substring(src.lastIndexOf('.')) : '';
    final dst = '${dir.path}/ch_${DateTime.now().microsecondsSinceEpoch}$ext';
    await File(src).copy(dst);
    return dst;
  }

  Future<String> keepXFile(XFile x) async {
    final dir = await getApplicationDocumentsDirectory();
    final n = x.name;
    final ext = n.contains('.') ? n.substring(n.lastIndexOf('.')) : '';
    final dst = '${dir.path}/ch_${DateTime.now().microsecondsSinceEpoch}$ext';
    await x.saveTo(dst);
    return dst;
  }
}
