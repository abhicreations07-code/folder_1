import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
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
  Sec('te', 'తెలుగు పాటలు', 'తెలుగు పాటలు', 'assets/icons/songs.png', [Color(0xFFD9619F), Color(0xFF8E1F5C)]),
  Sec('en', 'English Rhymes', 'Rhymes', 'assets/icons/rhymes.png', [Color(0xFF4E9FE0), Color(0xFF1A4E9A)]),
  Sec('pa', 'పద్యాలు', 'పద్యాలు', 'assets/icons/padyalu.png', [Color(0xFFE0904A), Color(0xFF93421A)]),
];

const kSecShort = {'te': 'పాటలు', 'en': 'Rhymes', 'pa': 'పద్యాలు'};

Sec secOf(String id) => kSecs.firstWhere((s) => s.id == id, orElse: () => kSecs.first);

const kClassNames = ['Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5'];

/// 0 = Special songs, 1–5 = తరగతులు
String clsName(int c) => c == 0 ? 'ప్రత్యేక పాటలు' : 'Class $c';

/// ఒక పాట
class Song {
  String id;
  String title;
  String subtitle; // చిన్న వివరణ (banner, player లో)
  String? media; // MP3 path (యాప్ ఫోల్డర్‌లో)
  String? thumb; // 700 × 1000 బొమ్మ path
  String? cover; // player పైన 5 × 3.3 cover బొమ్మ
  String color;
  Song({required this.id, required this.title, this.subtitle = '', this.media, this.thumb, this.cover, this.color = 'teal'});

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'subtitle': subtitle, 'media': media, 'thumb': thumb, 'cover': cover, 'color': color};
  factory Song.fromJson(Map m) => Song(
        id: m['id'] as String,
        title: m['title'] as String,
        subtitle: (m['subtitle'] as String?) ?? '',
        media: m['media'] as String?,
        thumb: m['thumb'] as String?,
        cover: m['cover'] as String?,
        color: (m['color'] as String?) ?? 'teal',
      );

  bool get hasAudio => media != null && File(media!).existsSync();
  String? get image => (thumb != null && File(thumb!).existsSync()) ? thumb : null;
  String? get coverImage => (cover != null && File(cover!).existsSync()) ? cover : image;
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
  Set<String> likes = {}; // 'c1|te#id'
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
  Map<String, dynamic> bannerTitle = {}; // index -> title (Admin లో మార్చింది)
  Map<String, dynamic> bannerSub = {}; // index -> subtitle
  bool subscribed = false;
  String? phone; // login అయిన mobile number

  String bTitle(int i) {
    final t = bannerTitle['$i'] as String?;
    return (t != null && t.trim().isNotEmpty) ? t : kBanners[i].title;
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

  /// ప్రత్యేక పాటలు — 18 బాక్సులు (MP3 / బొమ్మలు Admin లో)
  static const _special = [
    'వందేమాతరం', 'జనగణమన', 'మా తెలుగు తల్లికి', 'బతుకమ్మ పాట', 'సంక్రాంతి పాట', 'దీపావళి పాట',
    'వినాయక చవితి పాట', 'ఉగాది పాట', 'బాలల దినోత్సవం పాట', 'గురువు పాట', 'అమ్మ పాట', 'నాన్న పాట',
    'స్వాతంత్ర్య దినోత్సవం', 'గణతంత్ర దినోత్సవం', 'పుట్టినరోజు పాట', 'జెండా పండుగ', 'ప్రకృతి పాట', 'స్నేహం పాట',
  ];
  bool spSeeded = false;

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
        final names = kSeed[s.id]![c - 1];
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
      final raw = _sp.getString('ch_state');
      if (raw == null) {
        _seed();
        _seedSpecial();
        return;
      }
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final l = (m['lib'] as Map?) ?? {};
      lib = {for (final e in l.entries) e.key as String: [for (final s in (e.value as List)) Song.fromJson(s as Map)]};
      cls = ((m['cls'] as num?) ?? 1).clamp(0, 5).toInt();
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
      subscribed = (m['subscribed'] as bool?) ?? false;
      phone = m['phone'] as String?;
      final on = (m['bannerOn'] as List?)?.cast<bool>();
      if (on != null && on.length == bannerOn.length) bannerOn = List<bool>.from(on);
      if (lib.isEmpty) _seed();
      spSeeded = m['spSeeded'] == true;
      _seedSpecial();
    } catch (_) {
      _seed();
      _seedSpecial();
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
        'pin': pin,
        'bannerImg': bannerImg,
        'bannerOn': bannerOn,
        'bannerTitle': bannerTitle,
        'bannerSub': bannerSub,
        'subscribed': subscribed,
        'phone': phone,
      }),
    );
    notifyListeners();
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

  void startRoom(String name, String code, {required bool host}) {
    userName = name;
    room = code;
    roomHost = host;
    roomMembers = [name];
    save();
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

  void addSong(int c, String sec, String title, {String subtitle = ''}) {
    final l = songs(c, sec);
    l.add(Song(
        id: 'u${DateTime.now().microsecondsSinceEpoch}', title: title, subtitle: subtitle, color: kPalOrder[l.length % kPalOrder.length]));
    save();
  }

  void removeSong(int c, String sec, Song s) {
    songs(c, sec).remove(s);
    final ref = '${libKey(c, sec)}#${s.id}';
    likes.remove(ref);
    recent.remove(ref);
    save();
  }

  void move(int c, String sec, int from, int to) {
    final l = songs(c, sec);
    if (to > from) to--;
    final s = l.removeAt(from);
    l.insert(to, s);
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
