/// English-typed names → Telugu letters, so the Telugu voice says them clearly.
/// Common names come from the list; others by sound rules.
library;

const _known = <String, String>{
  'krishna': 'కృష్ణ', 'santhi': 'శాంతి', 'shanthi': 'శాంతి', 'swathi': 'స్వాతి', 'rao': 'రావు', 'kiran': 'కిరణ్',
  'bhaskar': 'భాస్కర్', 'shankar': 'శంకర్', 'sankar': 'శంకర్', 'rajesh': 'రాజేష్', 'sekhar': 'శేఖర్', 'shekar': 'శేఖర్',
  'ramana': 'రమణ', 'mani': 'మణి', 'maniraj': 'మణిరాజ్', 'murali': 'మురళి', 'nagaraju': 'నాగరాజు', 'kavali': 'కావలి',
  'rama': 'రామ', 'ramu': 'రాము', 'sita': 'సీత', 'seetha': 'సీత', 'siva': 'శివ', 'shiva': 'శివ', 'sai': 'సాయి',
  'naidu': 'నాయుడు', 'chowdary': 'చౌదరి', 'choudary': 'చౌదరి', 'rani': 'రాణి', 'venu': 'వేణు', 'srinivas': 'శ్రీనివాస్',
  'srinivasa': 'శ్రీనివాస', 'srinu': 'శ్రీను', 'satish': 'సతీష్', 'sathish': 'సతీష్', 'naresh': 'నరేష్', 'ganesh': 'గణేష్',
  'kumari': 'కుమారి', 'devi': 'దేవి', 'anitha': 'అనిత', 'sunitha': 'సునీత', 'kavitha': 'కవిత', 'latha': 'లత',
  'madhavi': 'మాధవి', 'priya': 'ప్రియ', 'divya': 'దివ్య', 'sravani': 'శ్రావణి', 'sravan': 'శ్రవణ్', 'kalyan': 'కళ్యాణ్',
  'rajasekhar': 'రాజశేఖర్', 'chandrasekhar': 'చంద్రశేఖర్', 'rambabu': 'రాంబాబు', 'balaji': 'బాలాజీ', 'raghu': 'రఘు',
  'subba': 'సుబ్బ', 'subbarao': 'సుబ్బారావు', 'venkata': 'వెంకట', 'venkateswarlu': 'వెంకటేశ్వర్లు',
  'anjaneyulu': 'ఆంజనేయులు', 'nageswara': 'నాగేశ్వర', 'nageswararao': 'నాగేశ్వరరావు', 'swamy': 'స్వామి',
  'lakshmi': 'లక్ష్మి', 'laxmi': 'లక్ష్మి', 'padma': 'పద్మ', 'durga': 'దుర్గ', 'ravi': 'రవి', 'raju': 'రాజు',
  'babu': 'బాబు', 'ravindra': 'రవీంద్ర', 'kumar': 'కుమార్', 'prasad': 'ప్రసాద్', 'gopal': 'గోపాల్', 'naveen': 'నవీన్',
  'geetha': 'గీత', 'gita': 'గీత', 'anil': 'అనిల్', 'sunil': 'సునీల్', 'vijay': 'విజయ్', 'prem': 'ప్రేమ్',
  'chandra': 'చంద్ర', 'mahesh': 'మహేష్', 'suresh': 'సురేష్', 'ramesh': 'రమేష్', 'venkatesh': 'వెంకటేష్',
  'abhishek': 'అభిషేక్', 'reddy': 'రెడ్డి', 'madhu': 'మధు', 'harish': 'హరీష్', 'girish': 'గిరీష్', 'mohan': 'మోహన్',
  'ashok': 'అశోక్', 'arun': 'అరుణ్', 'varun': 'వరుణ్', 'karthik': 'కార్తీక్', 'kishore': 'కిషోర్', 'pavan': 'పవన్',
  'pawan': 'పవన్', 'praveen': 'ప్రవీణ్', 'sandeep': 'సందీప్', 'srikanth': 'శ్రీకాంత్', 'sridhar': 'శ్రీధర్',
  'sudheer': 'సుధీర్', 'sudhir': 'సుధీర్', 'teja': 'తేజ', 'vamsi': 'వంశీ', 'vamshi': 'వంశీ', 'yadav': 'యాదవ్',
  'flex': 'ఫ్లెక్స్', 'shop': 'షాప్', 'printing': 'ప్రింటింగ్', 'printers': 'ప్రింటర్స్', 'board': 'బోర్డు',
  'boards': 'బోర్డులు', 'school': 'స్కూల్', 'hospital': 'హాస్పిటల్', 'hotel': 'హోటల్', 'mobiles': 'మొబైల్స్',
  'mobile': 'మొబైల్', 'stores': 'స్టోర్స్', 'store': 'స్టోర్', 'traders': 'ట్రేడర్స్', 'enterprises': 'ఎంటర్‌ప్రైజెస్',
  'center': 'సెంటర్', 'centre': 'సెంటర్', 'medical': 'మెడికల్', 'bank': 'బ్యాంక్', 'sir': 'సార్', 'madam': 'మేడమ్',
  'garu': 'గారు', 'church': 'చర్చి', 'temple': 'టెంపుల్', 'college': 'కాలేజ్', 'academy': 'అకాడమీ',
};

const _cons = <(String, String, int)>[
  ('ksh', 'క్ష', 2), ('chh', 'ఛ', 1), ('sh', 'ష', 1), ('ch', 'చ', 1), ('kh', 'ఖ', 1), ('gh', 'ఘ', 1), ('jh', 'ఝ', 1),
  ('th', 'త', 1), ('dh', 'ధ', 1), ('ph', 'ఫ', 1), ('bh', 'భ', 1),
  ('dd', 'డ్డ', 2), ('tt', 'ట్ట', 2), ('ll', 'ల్ల', 2), ('nn', 'న్న', 2), ('mm', 'మ్మ', 2), ('pp', 'ప్ప', 2),
  ('kk', 'క్క', 2), ('ss', 'స్స', 2), ('rr', 'ర్ర', 2),
  ('k', 'క', 1), ('g', 'గ', 1), ('j', 'జ', 1), ('t', 'ట', 1), ('d', 'ద', 1), ('n', 'న', 1), ('p', 'ప', 1), ('b', 'బ', 1),
  ('m', 'మ', 1), ('y', 'య', 1), ('r', 'ర', 1), ('l', 'ల', 1), ('v', 'వ', 1), ('w', 'వ', 1), ('s', 'స', 1), ('h', 'హ', 1),
  ('c', 'క', 1), ('f', 'ఫ', 1), ('z', 'జ', 1), ('q', 'క', 1), ('x', 'క్స', 2),
];
const _vow = <(String, String, String)>[
  ('aa', 'ఆ', 'ా'), ('ee', 'ఈ', 'ీ'), ('ii', 'ఈ', 'ీ'), ('oo', 'ఊ', 'ూ'), ('uu', 'ఊ', 'ూ'), ('ai', 'ఐ', 'ై'),
  ('au', 'ఔ', 'ౌ'), ('ou', 'ఔ', 'ౌ'), ('a', 'అ', ''), ('i', 'ఇ', 'ి'), ('u', 'ఉ', 'ు'), ('e', 'ఏ', 'ే'), ('o', 'ఓ', 'ో'),
];
const _asp = {'sh', 'ch', 'kh', 'gh', 'jh', 'th', 'dh', 'ph', 'bh', 'chh', 'ksh'};

class _T {
  _T(this.v, this.key, this.a, this.b, this.w);
  final bool v; // vowel?
  final String key;
  String a, b; // consonant: a = letter. vowel: a = alone, b = sign
  int w;
}

List<_T> _toks(String w) {
  final out = <_T>[];
  var i = 0;
  outer:
  while (i < w.length) {
    for (final x in _vow) {
      if (w.startsWith(x.$1, i)) {
        out.add(_T(true, x.$1, x.$2, x.$3, 1));
        i += x.$1.length;
        continue outer;
      }
    }
    for (final x in _cons) {
      if (w.startsWith(x.$1, i)) {
        out.add(_T(false, x.$1, x.$2, '', x.$3));
        i += x.$1.length;
        continue outer;
      }
    }
    i++;
  }
  // a last y after a consonant is a vowel: Reddy
  if (out.length >= 2 && !out.last.v && out.last.key == 'y' && !out[out.length - 2].v) {
    out[out.length - 1] = _T(true, 'i', 'ఇ', 'ి', 1);
  }
  return out;
}

String _rules(String word) {
  final t = _toks(word);
  final s = StringBuffer();
  final pend = <String>[];
  final nv = t.where((x) => x.v).length;
  var vi = 0;
  for (var i = 0; i < t.length; i++) {
    final x = t[i];
    if (!x.v) {
      final nx = i + 1 < t.length ? t[i + 1] : null;
      if ((x.key == 'n' || x.key == 'm') && nx != null && !nx.v && !{'y', 'r', 'l', 'v', 'h'}.contains(nx.key) && pend.isEmpty && s.isNotEmpty) {
        s.write('ం');
        x.w = 2;
        continue;
      }
      pend.add(x.a);
      continue;
    }
    vi++;
    var alone = x.a, sign = x.b;
    final after = <_T>[];
    for (var j = i + 1; j < t.length && !t[j].v; j++) {
      after.add(t[j]);
    }
    final wa = after.fold(0, (p, e) => p + e.w);
    final atEnd = i + 1 + after.length == t.length;
    if ((x.key == 'e' || x.key == 'o') && wa >= 2) {
      alone = x.key == 'e' ? 'ఎ' : 'ఒ';
      sign = x.key == 'e' ? 'ె' : 'ొ';
    }
    if (x.key == 'a') {
      var wb = 0;
      for (var j = i - 1; j >= 0 && !t[j].v; j--) {
        wb += t[j].w;
      }
      // the last part closed by one sound: Prasad, Gopal, Kumar (not Bhaskar, Vijay)
      if (atEnd && after.length == 1 && !{'y', 'h'}.contains(after[0].key) && after[0].w == 1 && wb <= 1 && vi > 1) {
        alone = 'ఆ';
        sign = 'ా';
      }
      // two parts, C-a-C-u: Raju, Ramu, Babu
      if (nv == 2 && vi == 1 && after.length == 1 && after[0].w == 1 && !_asp.contains(after[0].key) && t.last.key == 'u' && i + 2 == t.length - 1) {
        alone = 'ఆ';
        sign = 'ా';
      }
    }
    if (pend.isNotEmpty) {
      s.write('${pend.join('్')}$sign');
      pend.clear();
    } else {
      s.write(alone);
    }
  }
  if (pend.isNotEmpty) s.write('${pend.join('్')}్');
  return s.toString();
}

String _word(String w) {
  final l = w.toLowerCase();
  final k = _known[l];
  if (k != null) return k;
  // Sri / Sree at the start: శ్రీ
  for (final p in ['shri', 'sree', 'sri']) {
    if (l.startsWith(p) && l.length > p.length + 1) return 'శ్రీ${_word(l.substring(p.length))}';
  }
  // two names joined: Venkatarao, Subbareddy
  for (final end in ['reddy', 'rao', 'babu', 'raju', 'kumar', 'devi', 'lakshmi', 'naidu', 'swamy']) {
    if (l.endsWith(end) && l.length > end.length + 2) {
      return '${_word(l.substring(0, l.length - end.length))}${_known[end]}';
    }
  }
  return _rules(l);
}

/// Every word in English letters in the sentence, written in Telugu.
String teluguNames(String text) =>
    text.replaceAllMapped(RegExp(r'[A-Za-z]+'), (m) => m[0]!.length == 1 ? m[0]! : _word(m[0]!));
