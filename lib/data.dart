import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cross_file/cross_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// ఒక బాక్సు (పాట / వీడియో / పాఠం / కథ)
class Item {
  final String key;
  final String title;
  final String sub;
  final String emoji;
  final String glyph;
  final String color;
  final bool lock;
  const Item({
    required this.key,
    required this.title,
    this.sub = '',
    this.emoji = '',
    this.glyph = '',
    this.color = 'teal',
    this.lock = false,
  });
}

/// ఒక విభాగం (తెలుగు పాటలు, PP1 తెలుగు, తెలుగు కథలు ...)
class Section {
  final String key;
  final String name;
  final String emoji;
  final String color;
  final String? icon; // assets/icons/... (పై 4 MP3 బాక్సులకు)
  final String label; // icon కింద చిన్న పేరు
  final List<Item> items;
  final bool lock;
  const Section({
    required this.key,
    required this.name,
    required this.items,
    this.emoji = '',
    this.color = 'teal',
    this.icon,
    this.label = '',
    this.lock = false,
  });
}

class BannerData {
  final String asset;
  final String title;
  final String go; // audio:0, cat, pp1:0 ...
  const BannerData(this.asset, this.title, this.go);
}

const Map<String, String> kEmoji = {
  'చందమామ రావే': '🌕', 'చిట్టి చిలకమ్మ': '🦜', 'బుజ్జి మేక': '🐐', 'ఏనుగమ్మ ఏనుగు': '🐘', 'వానా వానా వల్లప్పా': '🌧️',
  'తారంగం తారంగం': '🎠', 'బుర్రు పిట్ట': '🐦', 'చేత వెన్న ముద్ద': '🧈', 'ఉడతా ఉడతా ఊచ్': '🐿️', 'కాకీ కాకీ': '🐦',
  'ఒప్పుల కుప్ప': '👧', 'చుక్ చుక్ రైలు': '🚂',
  'Twinkle Twinkle': '⭐', 'Baa Baa Black Sheep': '🐑', 'Johny Johny': '🍬', 'Humpty Dumpty': '🥚', 'Rain Rain Go Away': '🌧️',
  'Jack and Jill': '⛰️', 'Hickory Dickory Dock': '🕰️', 'Row Your Boat': '🚣', 'Old MacDonald': '🐄', 'Wheels on the Bus': '🚌',
  'Mary Had a Little Lamb': '🐏', 'London Bridge': '🌉',
  'దాహం వేసిన కాకి': '🐦', 'కుందేలు – తాబేలు': '🐢', 'సింహం – ఎలుక': '🦁', 'నక్క – ద్రాక్షపళ్ళు': '🦊', 'బంగారు గుడ్డు బాతు': '🦆',
  'చీమ – మిడత': '🐜', 'తెలివైన కుందేలు': '🐰', 'ఏనుగు – ఎలుక': '🐘', 'నిజాయితీ కట్టెలవాడు': '🪓',
  'The Thirsty Crow': '🐦', 'The Hare and the Tortoise': '🐢', 'The Lion and the Mouse': '🦁', 'The Fox and the Grapes': '🦊',
  'The Golden Egg': '🦆', 'The Ant and the Grasshopper': '🐜', 'The Boy Who Cried Wolf': '🐺', 'The Ugly Duckling': '🦢',
  'The Honest Woodcutter': '🪓',
  'జంతువులు': '🐯', 'పక్షులు': '🦚', 'పండ్లు': '🍉', 'కూరగాయలు': '🥕', 'రంగులు': '🎨', 'వాహనాలు': '🚗', 'మన శరీరం': '🧍',
  'వారంలో రోజులు': '📅', 'పువ్వులు': '🌻',
  'నిజమే చెప్పాలి': '😇', 'పెద్దలను గౌరవించాలి': '🙏', 'పంచుకుని తినాలి': '🍱', 'శుభ్రంగా ఉండాలి': '🛁', 'ధన్యవాదాలు చెప్పాలి': '💐',
  'అందరికీ సహాయం చేయాలి': '🤝', 'చేతులు కడుక్కోవాలి': '🧼', 'సమయానికి నిద్రపోవాలి': '😴', 'చెత్త డబ్బాలో వేయాలి': '🗑️',
};

String emojiFor(String t) => kEmoji[t] ?? '';

String _first(String t) {
  final s = t.replaceAll(RegExp(r'[\[\]]'), '').trim();
  if (s.isEmpty) return '?';
  final it = s.runes.toList();
  final out = <int>[it.first];
  for (var i = 1; i < it.length; i++) {
    final c = it[i];
    final mark = (c >= 0x0C00 && c <= 0x0C03) || (c >= 0x0C3E && c <= 0x0C56);
    if (!mark) break;
    out.add(c);
  }
  return String.fromCharCodes(out);
}

List<Item> _songs(String cat, String color, List<String> names) {
  return [
    for (var i = 0; i < names.length; i++)
      Item(
        key: 'SG|$cat|$i',
        title: names[i],
        sub: cat,
        emoji: emojiFor(names[i]),
        glyph: _first(names[i]),
        color: kPalOrder[(i + names.length) % kPalOrder.length],
      ),
  ];
}

List<Item> _plain(String prefix, String sub, List<String> names, {bool lock = false}) {
  return [
    for (var i = 0; i < names.length; i++)
      Item(
        key: '$prefix|$i',
        title: names[i],
        sub: sub,
        emoji: emojiFor(names[i]),
        glyph: _first(names[i]),
        color: kPalOrder[i % kPalOrder.length],
        lock: lock,
      ),
  ];
}

List<Item> _reels(String prefix, String sub, List<List<String>> r) {
  return [
    for (var i = 0; i < r.length; i++)
      Item(key: '$prefix|$i', title: r[i][1], sub: sub, glyph: r[i][0], color: kPalOrder[i % kPalOrder.length]),
  ];
}

class Catalog {
  static const banners = [
    BannerData('assets/banners/b1.jpg', 'చిన్నారి', 'audio:0'),
    BannerData('assets/banners/b2.jpg', 'చందమామ రావే', 'audio:0'),
    BannerData('assets/banners/b3.jpg', 'అక్షరాల ఆట ABCD రైమ్', 'audio:1'),
    BannerData('assets/banners/b4.jpg', 'పిచుకమ్మ సాయం', 'story:0'),
    BannerData('assets/banners/b5.jpg', 'అలిగిన చిన్నపిల్లా', 'audio:0'),
  ];

  static final List<Section> audio = [
    Section(
      key: 'AC|తెలుగు పాటలు', name: 'తెలుగు పాటలు', emoji: '🎤', color: 'teal',
      icon: 'assets/icons/songs.png', label: 'అభినయ గేయాలు',
      items: _songs('తెలుగు పాటలు', 'teal', ['చందమామ రావే', 'చిట్టి చిలకమ్మ', 'బుజ్జి మేక', 'ఏనుగమ్మ ఏనుగు', 'వానా వానా వల్లప్పా', 'తారంగం తారంగం', 'బుర్రు పిట్ట', 'చేత వెన్న ముద్ద', 'ఉడతా ఉడతా ఊచ్']),
    ),
    Section(
      key: 'AC|English Rhymes', name: 'English Rhymes', emoji: '🎸', color: 'blue',
      icon: 'assets/icons/rhymes.png', label: 'Rhymes',
      items: _songs('English Rhymes', 'blue', ['Twinkle Twinkle', 'Baa Baa Black Sheep', 'Johny Johny', 'Humpty Dumpty', 'Rain Rain Go Away', 'Jack and Jill', 'Hickory Dickory Dock', 'Row Your Boat', 'Wheels on the Bus']),
    ),
    Section(
      key: 'AC|ప్రత్యేక పాటలు', name: 'ప్రత్యేక పాటలు', emoji: '🎉', color: 'orange',
      icon: 'assets/icons/special.png', label: 'Special Songs',
      items: _songs('ప్రత్యేక పాటలు', 'orange', [for (var i = 1; i <= 9; i++) 'ప్రత్యేక పాట $i']),
    ),
    Section(
      key: 'AC|పద్యాలు', name: 'పద్యాలు', emoji: '🪔', color: 'rose',
      icon: 'assets/icons/padyalu.png', label: 'Padyaalu',
      items: _songs('పద్యాలు', 'rose', ['వేమన పద్యం 1', 'వేమన పద్యం 2', 'వేమన పద్యం 3', 'సుమతీ శతకం 1', 'సుమతీ శతకం 2', 'సుమతీ శతకం 3', 'భాస్కర శతకం 1', 'భాస్కర శతకం 2', 'భాస్కర శతకం 3']),
    ),
    // కథలు, మంచి మాటలు — ఇవి కూడా MP3 (వినేవి); admin లో పాటల లాగే upload
    Section(
      key: 'AC|కథలు', name: 'కథలు', emoji: '📖', color: 'green', label: 'Stories',
      items: _songs('కథలు', 'green', ['దాహం వేసిన కాకి', 'కుందేలు – తాబేలు', 'సింహం – ఎలుక', 'నక్క – ద్రాక్షపళ్ళు', 'బంగారు గుడ్డు బాతు', 'చీమ – మిడత']),
    ),
    Section(
      key: 'AC|మంచి మాటలు', name: 'మంచి మాటలు', emoji: '💛', color: 'plum', label: 'Good words',
      items: _songs('మంచి మాటలు', 'plum', ['నిజమే చెప్పాలి', 'పెద్దలను గౌరవించాలి', 'పంచుకుని తినాలి', 'శుభ్రంగా ఉండాలి', 'ధన్యవాదాలు చెప్పాలి', 'అందరికీ సహాయం చేయాలి']),
    ),
  ];

  static final List<Section> pp1 = [
    Section(key: 'S1|తెలుగు', name: 'తెలుగు', emoji: '✍️', color: 'teal', items: _reels('R1|తెలుగు', 'Pre Primary 1 · తెలుగు', [
      ['అ', 'అ – అమ్మ'], ['ఆ', 'ఆ – ఆవు'], ['ఇ', 'ఇ – ఇల్లు'], ['ఈ', 'ఈ – ఈగ'], ['ఉ', 'ఉ – ఉడుత'], ['ఊ', 'ఊ – ఊయల'], ['ఋ', 'ఋ – ఋషి'], ['ఎ', 'ఎ – ఎలుక'], ['ఏ', 'ఏ – ఏనుగు'],
    ])),
    Section(key: 'S1|గణితం', name: 'గణితం', emoji: '🔢', color: 'orange', items: _reels('R1|గణితం', 'Pre Primary 1 · గణితం', [
      ['1', 'ఒకటి – One'], ['2', 'రెండు – Two'], ['3', 'మూడు – Three'], ['4', 'నాలుగు – Four'], ['5', 'ఐదు – Five'], ['6', 'ఆరు – Six'], ['7', 'ఏడు – Seven'], ['8', 'ఎనిమిది – Eight'], ['9', 'తొమ్మిది – Nine'],
    ])),
    Section(key: 'S1|English', name: 'English', emoji: '🔤', color: 'blue', items: _reels('R1|English', 'Pre Primary 1 · English', [
      ['A', 'A for Apple'], ['B', 'B for Ball'], ['C', 'C for Cat'], ['D', 'D for Dog'], ['E', 'E for Elephant'], ['F', 'F for Fish'], ['G', 'G for Goat'], ['H', 'H for Hat'], ['I', 'I for Ice cream'],
    ])),
  ];

  static final List<Section> pp2 = [
    Section(key: 'S2|తెలుగు', name: 'తెలుగు', emoji: '📝', color: 'teal', lock: true, items: _plain('R2|తెలుగు', 'Pre Primary 2 · తెలుగు', ['క గుణింతం', 'ఖ గుణింతం', 'గ గుణింతం', 'ఒత్తులు', 'ద్విత్వాక్షరాలు', 'చిన్న పదాలు', 'చిన్న వాక్యాలు', 'కథ చదవడం', 'రాత అభ్యాసం'], lock: true)),
    Section(key: 'S2|English', name: 'English', emoji: '💬', color: 'blue', lock: true, items: _plain('R2|English', 'Pre Primary 2 · English', ['Three-letter words', 'Sight words', 'My family', 'Fruits', 'Animals', 'Colours', 'Opposites', 'Small sentences', 'Reading practice'], lock: true)),
    Section(key: 'S2|గణితం', name: 'గణితం', emoji: '🧮', color: 'orange', lock: true, items: _plain('R2|గణితం', 'Pre Primary 2 · గణితం', ['కూడికలు 1–10', 'తీసివేతలు 1–10', 'అంకెలు 1–50', 'అంకెలు 1–100', 'ఎక్కువ – తక్కువ', 'ఆకారాలు', 'డబ్బు', 'సమయం', 'పద లెక్కలు'], lock: true)),
  ];

  // ───────── Library (PDF + వీడియో) ─────────
  /// కథలు tab
  static final List<Section> stories = [
    Section(key: 'ST|తెలుగు కథలు', name: 'కథలు', emoji: '📖', color: 'green', items: _plain('SI|తెలుగు కథలు', 'కథలు', ['దాహం వేసిన కాకి', 'కుందేలు – తాబేలు', 'సింహం – ఎలుక', 'నక్క – ద్రాక్షపళ్ళు', 'బంగారు గుడ్డు బాతు', 'చీమ – మిడత', 'తెలివైన కుందేలు', 'ఏనుగు – ఎలుక', 'నిజాయితీ కట్టెలవాడు', 'కథ 10', 'కథ 11', 'కథ 12'])),
    Section(key: 'ST|English Stories', name: 'Stories', emoji: '📚', color: 'blue', items: _plain('SI|English Stories', 'Stories', ['The Thirsty Crow', 'The Hare and the Tortoise', 'The Lion and the Mouse', 'The Fox and the Grapes', 'The Golden Egg', 'The Ant and the Grasshopper', 'The Boy Who Cried Wolf', 'The Ugly Duckling', 'The Honest Woodcutter', 'Story 10', 'Story 11', 'Story 12'])),
    Section(key: 'ST|పద్యాలు', name: 'పద్యాలు', emoji: '🪔', color: 'rose', items: _plain('SI|పద్యాలు', 'పద్యాలు', [for (var i = 1; i <= 12; i++) 'పద్యం $i'])),
    Section(key: 'ST|మంచి మాటలు', name: 'మంచి మాటలు', emoji: '💛', color: 'plum', items: _plain('SI|మంచి మాటలు', 'మంచి మాటలు', ['నిజమే చెప్పాలి', 'పెద్దలను గౌరవించాలి', 'పంచుకుని తినాలి', 'శుభ్రంగా ఉండాలి', 'ధన్యవాదాలు చెప్పాలి', 'అందరికీ సహాయం చేయాలి', 'చేతులు కడుక్కోవాలి', 'సమయానికి నిద్రపోవాలి', 'చెత్త డబ్బాలో వేయాలి', 'మంచి మాట 10', 'మంచి మాట 11', 'మంచి మాట 12'])),
  ];

  /// Picture Dictionary tab
  static final List<Section> dict = [
    Section(key: 'PD|తెలుగు', name: 'తెలుగు', emoji: '🦜', color: 'teal', label: 'బొమ్మలతో పదాలు', items: _plain('PI|తెలుగు', 'Picture Dictionary · తెలుగు', [for (var i = 1; i <= 12; i++) 'తెలుగు $i'])),
    Section(key: 'PD|English', name: 'English', emoji: '🍎', color: 'blue', label: 'Words with pictures', items: _plain('PI|English', 'Picture Dictionary · English', [for (var i = 1; i <= 12; i++) 'English $i'])),
    Section(key: 'PD|Maths', name: 'Maths', emoji: '🔢', color: 'orange', label: 'Numbers & shapes', items: _plain('PI|Maths', 'Picture Dictionary · Maths', [for (var i = 1; i <= 12; i++) 'Maths $i'])),
    Section(key: 'ST|GK', name: 'GK', emoji: '🌍', color: 'green', label: 'General knowledge', items: _plain('SI|GK', 'GK', ['జంతువులు', 'పక్షులు', 'పండ్లు', 'కూరగాయలు', 'రంగులు', 'వాహనాలు', 'మన శరీరం', 'వారంలో రోజులు', 'పువ్వులు', 'GK 10', 'GK 11', 'GK 12'])),
  ];

  /// Spoken English tab
  static final List<Section> spoken = [
    Section(key: 'PD|Spoken English', name: 'Spoken English', emoji: '🗣️', color: 'plum', label: 'Lessons', items: _plain('PI|Spoken English', 'Spoken English', [for (var i = 1; i <= 12; i++) 'Lesson $i'])),
  ];

  static List<Section> get library => [...stories, ...dict, ...spoken];
  static bool isLibrary(Section s) => library.any((x) => x.key == s.key);

  /// Entertainment: పాటల వీడియోలు (MP3 కాకుండా వీడియో keys)
  static final List<Section> videos = [
    // Sing & Dance: పాటలు, Rhymes, Special Songs (పద్యాలు వీడియోలు కాదు)
    for (final a in audio.take(3))
      Section(
        key: 'VC|${a.name}',
        name: const {'తెలుగు పాటలు': 'పాటలు', 'English Rhymes': 'Rhymes', 'ప్రత్యేక పాటలు': 'Special Songs'}[a.name] ?? a.name,
        emoji: a.emoji,
        color: a.color,
        items: [
          for (var i = 0; i < a.items.length; i++)
            Item(key: 'VD|${a.name}|$i', title: a.items[i].title, sub: '${a.name} · వీడియో', emoji: a.items[i].emoji, glyph: a.items[i].glyph, color: a.items[i].color),
        ],
      ),
  ];

  /// Pre Primary 2 పక్కన — Spoken English, GK వీడియోలు
  static final List<Section> extraVideos = [
    Section(
      key: 'VC|Spoken English',
      name: 'Spoken English',
      emoji: '🗣️',
      color: 'plum',
      items: [for (var i = 0; i < 12; i++) Item(key: 'VD|Spoken English|$i', title: 'Spoken English ${i + 1}', sub: 'Spoken English · వీడియో', glyph: 'S', color: kPalOrder[i % kPalOrder.length])],
    ),
    Section(
      key: 'VC|GK',
      name: 'GK',
      emoji: '🌍',
      color: 'green',
      items: _plain('VD|GK', 'GK · వీడియో', ['జంతువులు', 'పక్షులు', 'పండ్లు', 'కూరగాయలు', 'రంగులు', 'వాహనాలు', 'మన శరీరం', 'వారంలో రోజులు', 'పువ్వులు', 'GK 10', 'GK 11', 'GK 12']),
    ),
  ];

  static List<Item> get reelsFeed => [for (final s in pp1) ...Store.I.itemsOf(s), for (final s in stories) ...Store.I.itemsOf(s)];

  /// అన్ని విభాగాలు (Admin లో జరపడం / మార్చడం కోసం)
  static List<Section> get allSections => [...audio, ...videos, ...extraVideos, ...pp1, ...pp2, ...library];
  static bool isAudio(Section s) => audio.any((a) => a.key == s.key);

  /// Home పైన 5 boxes: పాటలు, Rhymes, పద్యాలు, కథలు, మంచి మాటలు (ప్రత్యేక పాటలు కాదు)
  static List<(String, String, Section)> get home5 {
    Section k(String key) => audio.firstWhere((a) => a.key == key);
    return [
      ('♪', 'పాటలు', k('AC|తెలుగు పాటలు')),
      ('ABC', 'Rhymes', k('AC|English Rhymes')),
      ('ప', 'పద్యాలు', k('AC|పద్యాలు')),
      ('క', 'కథలు', k('AC|కథలు')),
      ('మ', 'మంచి మాటలు', k('AC|మంచి మాటలు')),
    ];
  }
}

class Plan {
  final String id, name;
  final int price, mrp, months;
  const Plan(this.id, this.name, this.price, this.mrp, this.months);
}

const kPlans = [
  Plan('m1', 'Monthly', 99, 99, 1),
  Plan('m6', '6 Months', 499, 594, 6),
  Plan('y1', 'Yearly', 899, 1188, 12),
];

/// ఫోన్‌లో సేవ్ అయ్యే సమాచారం
class Store extends ChangeNotifier {
  Store._();
  static final Store I = Store._();

  late SharedPreferences _sp;
  Map<String, dynamic> meta = {}; // key -> {thumb, media, type}
  Set<String> likes = {};
  bool subscribed = false; // Profile లో Subscribe (కొత్త పాటలు / పాఠాల notifications)
  void toggleSub() {
    subscribed = !subscribed;
    save();
  }

  Map<String, int> views = {};
  Map<String, dynamic> profile = {};
  Map<String, dynamic>? plan; // {id, start, until}
  Map<String, dynamic> bannerImg = {}; // index -> path
  List<bool> bannerOn = List.filled(Catalog.banners.length, true);

  /// banners — ఎన్నైనా add / delete. ఒక్కోటి: {asset?, title, go?, item?}
  List<Map<String, dynamic>> banners = [for (final b in Catalog.banners) {'asset': b.asset, 'title': b.title, 'go': b.go}];

  /// Admin లో జరిపిన వరుస (విభాగం key -> item keys) మరియు వేరే విభాగానికి మార్చినవి (item key -> విభాగం key)
  Map<String, List<String>> order = {};
  Map<String, String> moved = {};

  Map<String, Item>? _all;
  Map<String, Item> get _allItems => _all ??= {for (final sec in Catalog.allSections) for (final it in sec.items) it.key: it};

  /// ఒక విభాగంలో ఇప్పుడు ఉన్న బాక్సులు — Admin లో జరిపిన వరుసలో
  List<Item> itemsOf(Section sec) {
    final out = <Item>[
      for (final it in sec.items)
        if (moved[it.key] == null || moved[it.key] == sec.key) it,
      for (final e in moved.entries)
        if (e.value == sec.key && !sec.items.any((x) => x.key == e.key) && _allItems[e.key] != null) _allItems[e.key]!,
    ];
    final o = order[sec.key];
    if (o != null && o.isNotEmpty) {
      int rank(Item it) {
        final i = o.indexOf(it.key);
        return i < 0 ? 1 << 20 : i;
      }
      final base = {for (var i = 0; i < out.length; i++) out[i].key: i};
      out.sort((a, b) {
        final c = rank(a).compareTo(rank(b));
        return c != 0 ? c : base[a.key]!.compareTo(base[b.key]!);
      });
    }
    return out;
  }

  void reorder(Section sec, int from, int to) {
    final l = itemsOf(sec);
    if (to > from) to -= 1;
    final it = l.removeAt(from);
    l.insert(to.clamp(0, l.length), it);
    order[sec.key] = [for (final x in l) x.key];
    save();
  }

  void moveTo(Item it, Section to) {
    moved[it.key] = to.key;
    order[to.key] = [...itemsOf(to).map((x) => x.key).where((k) => k != it.key), it.key];
    save();
  }

  int get bannerCount => banners.length;

  void addBanner(Item it) {
    banners.add({'title': it.title, 'item': it.key});
    bannerOn.add(true);
    save();
  }

  void removeBanner(int i) {
    if (i < 0 || i >= banners.length) return;
    final r = <String, dynamic>{};
    bannerImg.forEach((k, v) {
      final n = int.tryParse(k);
      if (n == null || n == i) return;
      r['${n > i ? n - 1 : n}'] = v;
    });
    bannerImg = r;
    banners.removeAt(i);
    bannerOn.removeAt(i);
    save();
  }

  Item? itemByKey(String k) => _allItems[k];

  /// ఈ బాక్సు ఇప్పుడు ఏ విభాగంలో ఉంది
  Section? sectionOf(String key) {
    for (final sec in Catalog.allSections) {
      if (itemsOf(sec).any((x) => x.key == key)) return sec;
    }
    return null;
  }

  /// Notifications: {id, title, body, kind, time}
  List<Map<String, dynamic>> notes = _defaultNotes();
  Set<String> readNotes = {};

  /// Download చేసినవి (యాప్ లోపలే ఉంటాయి, phone gallery లోకి వెళ్ళవు)
  Set<String> downloads = {};
  bool downloaded(String key) => downloads.contains(key) && media(key) != null;

  /// true: download అయింది; false: ఈ ఫైల్ ఇంకా అందుబాటులో లేదు
  bool download(String key) {
    if (media(key) == null) return false;
    downloads.add(key);
    save();
    return true;
  }

  void removeDownload(String key) {
    downloads.remove(key);
    save();
  }

  static List<Map<String, dynamic>> _defaultNotes() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return [
      {'id': 'n_welcome', 'title': 'బుజ్జి బడికి స్వాగతం! 🎉', 'body': 'పాటలు, రైమ్స్, కథలు, PP1 పాఠాలు — అన్నీ ఒకే చోట. పిల్లలతో కలిసి ఆనందంగా నేర్చుకోండి.', 'kind': 'hello', 'time': now},
      {'id': 'n_songs', 'title': 'కొత్త అభినయ గేయాలు', 'body': 'చందమామ రావే, చిట్టి చిలకమ్మ లాంటి పాటలు MP3 లో వినండి.', 'kind': 'audio', 'time': now - 3600000},
      {'id': 'n_stories', 'title': 'Story Time', 'body': 'తెలుగు కథలు, English Stories, GK, మంచి మాటలు — రోజుకో కథ చూపించండి.', 'kind': 'story', 'time': now - 86400000},
      {'id': 'n_premium', 'title': 'Pre Primary 2 — Premium', 'body': 'గుణింతాలు, కూడికలు, English words — PP2 పాఠాలన్నీ Premium తో తెరుచుకుంటాయి.', 'kind': 'premium', 'time': now - 2 * 86400000},
    ];
  }

  int get unreadNotes => notes.where((n) => !readNotes.contains(n['id'])).length;

  void markAllRead() {
    readNotes.addAll(notes.map((n) => n['id'] as String));
    save();
  }

  void addNote(String title, String body) {
    final t = DateTime.now().millisecondsSinceEpoch;
    notes.insert(0, {'id': 'n_$t', 'title': title, 'body': body, 'kind': 'news', 'time': t});
    save();
  }

  void removeNote(String id) {
    notes.removeWhere((n) => n['id'] == id);
    save();
  }

  Future<void> load() async {
    _sp = await SharedPreferences.getInstance();
    try {
      final raw = _sp.getString('bb_state');
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        meta = Map<String, dynamic>.from(m['meta'] ?? {});
        likes = Set<String>.from(m['likes'] ?? []);
        subscribed = m['subscribed'] == true;
        views = Map<String, int>.from((m['views'] ?? {}).map((k, v) => MapEntry(k as String, (v as num).toInt())));
        profile = Map<String, dynamic>.from(m['profile'] ?? {});
        plan = m['plan'] == null ? null : Map<String, dynamic>.from(m['plan']);
        bannerImg = Map<String, dynamic>.from(m['bannerImg'] ?? {});
        final bl = m['banners'] as List?;
        if (bl != null) banners = [for (final b in bl) Map<String, dynamic>.from(b as Map)];
        final on = (m['bannerOn'] as List?)?.cast<bool>();
        bannerOn = [for (var k = 0; k < banners.length; k++) (on != null && k < on.length) ? on[k] : true];
        order = {for (final e in Map<String, dynamic>.from(m['order'] ?? {}).entries) e.key: List<String>.from(e.value as List)};
        moved = Map<String, String>.from(m['moved'] ?? {});
        final ns = m['notes'] as List?;
        if (ns != null) notes = [for (final n in ns) Map<String, dynamic>.from(n as Map)];
        readNotes = Set<String>.from(m['readNotes'] ?? []);
        downloads = Set<String>.from(m['downloads'] ?? []);
      }
    } catch (_) {}
  }

  void save() {
    _sp.setString(
      'bb_state',
      jsonEncode({'meta': meta, 'likes': likes.toList(), 'subscribed': subscribed, 'views': views, 'profile': profile, 'plan': plan, 'bannerImg': bannerImg, 'bannerOn': bannerOn, 'banners': banners, 'order': order, 'moved': moved, 'notes': notes, 'readNotes': readNotes.toList(), 'downloads': downloads.toList()}),
    );
    notifyListeners();
  }

  void touch() => notifyListeners();

  String? thumb(String key) {
    final p = (meta[key] as Map?)?['thumb'] as String?;
    return (p != null && File(p).existsSync()) ? p : null;
  }

  /// Library: PDF ఫైల్
  String? pdf(String key) {
    final p = (meta[key] as Map?)?['pdf'] as String?;
    return (p != null && File(p).existsSync()) ? p : null;
  }

  int pages(String key) => int.tryParse('${(meta[key] as Map?)?['pages'] ?? ''}') ?? 0;

  /// Admin లో మార్చిన పేరు (లేకపోతే అసలు పేరు)
  String titleOf(Item it) {
    final t = (meta[it.key] as Map?)?['title'] as String?;
    return (t != null && t.trim().isNotEmpty) ? t : it.title;
  }

  /// Music Flow (reels) బొమ్మ — 1080 × 2340
  String? reel(String key) {
    final p = (meta[key] as Map?)?['reel'] as String?;
    return (p != null && File(p).existsSync()) ? p : null;
  }

  String? media(String key) {
    final p = (meta[key] as Map?)?['media'] as String?;
    return (p != null && File(p).existsSync()) ? p : null;
  }

  void setMeta(String key, String field, String? value) {
    final m = Map<String, dynamic>.from((meta[key] as Map?) ?? {});
    if (value == null) {
      m.remove(field);
    } else {
      m[field] = value;
    }
    meta[key] = m;
    save();
  }

  bool liked(String key) => likes.contains(key);
  void toggleLike(String key) {
    likes.contains(key) ? likes.remove(key) : likes.add(key);
    save();
  }

  int viewsOf(String key) => views[key] ?? 0;
  void addView(String key) {
    views[key] = (views[key] ?? 0) + 1;
    save();
  }

  bool get premium => plan != null && (plan!['until'] as num) > DateTime.now().millisecondsSinceEpoch;

  /// ఎంచుకున్న ఫైల్‌ని యాప్ ఫోల్డర్‌లోకి కాపీ చేస్తుంది
  Future<String> keepFile(String src) async {
    final dir = await getApplicationDocumentsDirectory();
    final ext = src.contains('.') ? src.substring(src.lastIndexOf('.')) : '';
    final dst = '${dir.path}/bb_${DateTime.now().microsecondsSinceEpoch}$ext';
    await File(src).copy(dst);
    return dst;
  }

  Future<String> keepXFile(XFile x) async {
    final dir = await getApplicationDocumentsDirectory();
    final n = x.name;
    final ext = n.contains('.') ? n.substring(n.lastIndexOf('.')) : '';
    final dst = '${dir.path}/bb_${DateTime.now().microsecondsSinceEpoch}$ext';
    await x.saveTo(dst);
    return dst;
  }
}
