import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'ui.dart';

/// Fixed sentences that can be replaced with the user's own recorded voice.
const clipList = <(String, String)>[
  ('hi', 'హాయ్ మణిరాజ్, వెల్కమ్'),
  ('deliveries', 'ఈరోజు మీరు డెలివరీలు ఇవ్వాలి'),
  ('no_delivery', 'ఈరోజు డెలివరీలు ఏమీ లేవు'),
  ('give_board', 'గారికి board ఇవ్వాలి'),
  ('late', 'కొన్ని ఆర్డర్లు ఆలస్యం అయ్యాయి'),
  ('will_pay', 'గారు ఈరోజు డబ్బులు ఇస్తామన్నారు'),
  ('no_pay', 'ఈరోజు డబ్బులు ఇస్తామన్న వాళ్ళు ఎవరూ లేరు'),
  ('delivery_now', 'ఇప్పుడు డెలివరీ సమయం అయ్యింది'),
];

/// One piece of speech: a recorded clip if uploaded, otherwise the phone voice reads [text].
class P {
  final String? clip;
  final String text;
  final String? en;
  const P(this.text, [this.clip, this.en]);
}

/// 'te' = Telugu, 'en' = English. Saved in Profile → Voice.
String voiceLang = 'te';

const clipEn = <String, String>{
  'hi': 'Hi Maniraj, welcome',
  'deliveries': 'You have deliveries today',
  'no_delivery': 'No deliveries today',
  'give_board': 'board to be delivered',
  'late': 'Some orders are late',
  'will_pay': 'promised to pay today',
  'no_pay': 'Nobody promised to pay today',
  'delivery_now': 'It is delivery time now',
};

String clipKey(String k) => voiceLang == 'en' ? '${k}_en' : k;

Future<Directory> _dir() async {
  final d = Directory('${(await getApplicationDocumentsDirectory()).path}/clips');
  if (!d.existsSync()) d.createSync(recursive: true);
  return d;
}

Future<File?> clipFile(String key) async {
  if (kIsWeb) return null;
  final d = await _dir();
  for (final f in d.listSync().whereType<File>()) {
    final n = f.uri.pathSegments.last;
    if (n.startsWith('$key.')) return f;
  }
  return null;
}

final _player = AudioPlayer();

Future<void> playFile(File f) async {
  final done = Completer<void>();
  final sub = _player.onPlayerComplete.listen((_) {
    if (!done.isCompleted) done.complete();
  });
  try {
    await _player.stop();
    await _player.play(DeviceFileSource(f.path));
    await done.future.timeout(const Duration(seconds: 30));
  } catch (_) {
  } finally {
    await sub.cancel();
  }
}

Future<void> stopClips() async {
  try {
    await _player.stop();
  } catch (_) {}
}

/// Speak parts in order. Recorded clips play when present; the rest uses [tts].
Future<void> playParts(List<P> parts, FlutterTts tts, {bool Function()? alive}) async {
  for (final p in parts) {
    if (alive != null && !alive()) return;
    final f = p.clip == null ? null : await clipFile(clipKey(p.clip!));
    final txt = voiceLang == 'en' && p.en != null ? p.en! : p.text;
    if (f != null) {
      await playFile(f);
    } else if (txt.trim().isNotEmpty) {
      try {
        await tts.speak(txt);
      } catch (_) {}
    }
  }
}

Future<void> clipsSheet(BuildContext context) async {
  final have = <String, bool>{};
  Future<void> refresh() async {
    for (final c in clipList) {
      have[c.$1] = await clipFile(clipKey(c.$1)) != null;
    }
  }

  await refresh();
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .85),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 2),
              child: Text(voiceLang == 'en' ? 'Recorded voice · English' : 'Recorded voice · Telugu', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 0, 18, 8),
              child: Text(
                  'Record each sentence in a female voice (phone voice recorder) and upload it. '
                  'The app plays your recording in the welcome popup and reminders. Customer names are read by the phone voice.',
                  style: TextStyle(fontSize: 12.5, color: C.mute)),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final cl in clipList)
                  Container(
                    margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFD5DCE6))),
                    child: Row(children: [
                      Icon(have[cl.$1] == true ? Icons.check_circle_rounded : Icons.mic_none_rounded,
                          color: have[cl.$1] == true ? C.ok : C.mute, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(
                              '${cl.$1 == 'give_board' || cl.$1 == 'will_pay' ? '(name) ' : ''}${voiceLang == 'en' ? clipEn[cl.$1] : cl.$2}',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
                      if (have[cl.$1] == true) ...[
                        IconButton(
                            icon: const Icon(Icons.play_arrow_rounded, color: C.v),
                            onPressed: () async {
                              final f = await clipFile(clipKey(cl.$1));
                              if (f != null) playFile(f);
                            }),
                        IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: C.red),
                            onPressed: () async {
                              (await clipFile(clipKey(cl.$1)))?.deleteSync();
                              await refresh();
                              set(() {});
                            }),
                      ] else
                        TextButton(
                            onPressed: () async {
                              final x = await openFile(acceptedTypeGroups: [
                                const XTypeGroup(
                                    label: 'Audio',
                                    extensions: ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'opus', 'amr', '3gp'],
                                    mimeTypes: ['audio/*'])
                              ]);
                              if (x == null) return;
                              final ext = x.name.contains('.') ? x.name.split('.').last.toLowerCase() : 'm4a';
                              (await clipFile(clipKey(cl.$1)))?.deleteSync();
                              final d = await _dir();
                              await File('${d.path}/${clipKey(cl.$1)}.$ext').writeAsBytes(await x.readAsBytes());
                              await refresh();
                              set(() {});
                              if (c.mounted) toast(c, 'Voice saved');
                            },
                            child: const Text('Upload')),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
          ]),
        ),
      ),
    ),
  );
}
