import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'ui.dart';

/// This app's build, given at build time (the GitHub run number).
const kBuild = int.fromEnvironment('APP_BUILD');

/// The newest build for everybody: a small file on the chinnari-live branch.
const _live = 'https://raw.githubusercontent.com/abhicreations07-code/folder_1/chinnari-live/update.json';

bool _asked = false;

/// Looks once per opening; a newer build shows a card, and one tap downloads and installs it.
Future<void> checkUpdate(BuildContext context) async {
  if (kIsWeb || !Platform.isAndroid || kBuild == 0 || _asked) return;
  _asked = true;
  try {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    final rq = await c.getUrl(Uri.parse('$_live?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}'));
    final r = await rq.close().timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return;
    final j = jsonDecode(await r.transform(utf8.decoder).join()) as Map;
    c.close();
    final b = (j['build'] as num?)?.toInt() ?? 0;
    final url = '${j['apk'] ?? ''}';
    if (b <= kBuild || url.isEmpty || !context.mounted) return;
    final news = [for (final x in (j['news'] as List? ?? [])) '$x'];
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _UpdateCard(url: url, news: news),
    );
  } catch (_) {}
}

class _UpdateCard extends StatefulWidget {
  final String url;
  final List<String> news;
  const _UpdateCard({required this.url, required this.news});
  @override
  State<_UpdateCard> createState() => _UpdateCardState();
}

class _UpdateCardState extends State<_UpdateCard> {
  double? got; // 0..1 while downloading
  String? err;

  Future<void> _go() async {
    setState(() {
      got = 0;
      err = null;
    });
    try {
      final f = File('${(await getTemporaryDirectory()).path}/Chinnari-update.apk');
      final c = HttpClient();
      final r = await (await c.getUrl(Uri.parse(widget.url))).close();
      if (r.statusCode != 200) throw 'net';
      final all = r.contentLength, sink = f.openWrite();
      var n = 0;
      await for (final x in r) {
        sink.add(x);
        n += x.length;
        if (all > 0 && mounted) setState(() => got = n / all);
      }
      await sink.close();
      c.close();
      await OpenFilex.open(f.path, type: 'application/vnd.android.package-archive');
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          got = null;
          err = 'Internet సరిగ్గా లేదు. మళ్ళీ నొక్కండి.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(24)),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: C.gold.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.system_update_rounded, color: C.gold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('కొత్త update వచ్చింది',
                    style: TextStyle(fontFamily: kRam, fontSize: 20, color: C.text)),
              ),
            ]),
            if (widget.news.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final x in widget.news)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('•  $x', style: TextStyle(fontSize: 14, color: C.sub)),
                ),
            ],
            if (err != null) ...[
              const SizedBox(height: 8),
              Text(err!, style: const TextStyle(fontSize: 13, color: C.red)),
            ],
            const SizedBox(height: 16),
            if (got != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LinearProgressIndicator(value: got, minHeight: 8, backgroundColor: C.soft, color: C.gold),
              ),
              const SizedBox(height: 8),
              Text('Download అవుతోంది… ${((got ?? 0) * 100).round()}%', style: TextStyle(fontSize: 13, color: C.sub)),
            ] else
              Row(children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('తర్వాత', style: TextStyle(color: C.sub, fontSize: 15)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: C.gold, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      onPressed: _go,
                      child: const Text('Update చేయండి', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
                ),
              ]),
          ]),
        ),
      );
}
