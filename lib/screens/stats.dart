import 'package:flutter/material.dart';

import '../cloud.dart';
import '../data.dart';
import '../ui.dart';

/// Admin: ఒక రోజులో ఏ పాటలు, ఏ తరగతి ఎక్కువ సేపు విన్నారు
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  DateTime _day = DateTime.now();
  Map<String, dynamic>? _d;
  bool _loading = true;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final d = await Cloud.stats(Cloud.dayKey(_day));
      if (!mounted) return;
      setState(() {
        _d = d;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _err = 'Could not load. Check internet.';
        _loading = false;
      });
    }
  }

  bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  String _mins(num secs) {
    final m = secs / 60;
    if (m < 1) return '${secs.round()} sec';
    if (m < 60) return '${m.toStringAsFixed(m < 10 ? 1 : 0)} min';
    return '${(m / 60).toStringAsFixed(1)} hr';
  }

  Widget _chip(String t, bool on, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? C.sel : C.chip, borderRadius: BorderRadius.circular(10), border: Border.all(color: on ? C.sel : C.soft2)),
            child: Text(t, style: TextStyle(color: on ? C.onSel : C.text, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ),
      );

  Widget _card({required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
        child: child,
      );

  Widget _big(String n, String label, IconData ic) => Expanded(
        child: _card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(ic, color: C.gold, size: 20),
            const SizedBox(height: 8),
            Text(n, style: TextStyle(color: C.text, fontSize: 22, fontWeight: FontWeight.w800)),
            Text(label, style: TextStyle(color: C.sub, fontSize: 12)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final yest = now.subtract(const Duration(days: 1));
    final d = _d ?? {};
    final songs = <MapEntry<String, Map>>[
      for (final e in ((d['songs'] as Map?) ?? {}).entries)
        if (e.value is Map) MapEntry('${e.key}', e.value as Map),
    ]..sort((a, b) => ((b.value['secs'] as num?) ?? 0).compareTo((a.value['secs'] as num?) ?? 0));
    final classes = (d['classes'] as Map?) ?? {};
    final clsRows = [
      for (final c in [-2, 1, 2, 3, 4, 5, 0])
        (c: c, plays: ((classes['c$c'] as Map?)?['plays'] as num?) ?? 0, secs: ((classes['c$c'] as Map?)?['secs'] as num?) ?? 0),
    ]..sort((a, b) => b.secs.compareTo(a.secs));
    final maxSecs = clsRows.isEmpty ? 0 : clsRows.first.secs;

    return Scaffold(
      backgroundColor: C.bg,
      appBar: const PageHead('Stats'),
      body: RefreshIndicator(
        onRefresh: _load,
        color: C.gold,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 30),
          children: [
            Row(children: [
              _chip('Today', _same(_day, now), () {
                _day = now;
                _load();
              }),
              const SizedBox(width: 8),
              _chip('Yesterday', _same(_day, yest), () {
                _day = yest;
                _load();
              }),
              const SizedBox(width: 8),
              _chip(_same(_day, now) || _same(_day, yest) ? 'Pick date' : '${_day.day}/${_day.month}/${_day.year}',
                  !_same(_day, now) && !_same(_day, yest), () async {
                final p = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(2026, 1, 1), lastDate: now);
                if (p != null) {
                  _day = p;
                  _load();
                }
              }),
            ]),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator(color: C.gold)))
            else if (_err != null)
              Padding(padding: const EdgeInsets.only(top: 60), child: Center(child: Text(_err!, style: TextStyle(color: C.sub))))
            else if (songs.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Center(child: Text('No listening on this day yet.', style: TextStyle(color: C.sub, fontSize: 14))),
              )
            else ...[
              Row(children: [
                _big('${(d['plays'] as num?) ?? 0}', 'Songs played', Icons.play_circle_fill_rounded),
                const SizedBox(width: 10),
                _big(_mins((d['secs'] as num?) ?? 0), 'Total listening', Icons.headphones_rounded),
              ]),
              _card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('By class', style: TextStyle(color: C.text, fontSize: 15.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  for (final r in clsRows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        SizedBox(width: 96, child: Text(clsName(r.c), style: TextStyle(color: C.text, fontSize: 13.5, fontWeight: FontWeight.w600))),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: maxSecs == 0 ? 0 : r.secs / maxSecs,
                              minHeight: 8,
                              color: C.gold,
                              backgroundColor: C.soft,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 92,
                          child: Text('${_mins(r.secs)} · ${r.plays}×', textAlign: TextAlign.right, style: TextStyle(color: C.sub, fontSize: 12)),
                        ),
                      ]),
                    ),
                ]),
              ),
              _card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Top songs', style: TextStyle(color: C.text, fontSize: 15.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  for (var i = 0; i < songs.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(children: [
                        SizedBox(
                          width: 26,
                          child: Text('${i + 1}', style: TextStyle(color: i < 3 ? C.gold : C.sub, fontSize: 14, fontWeight: FontWeight.w800)),
                        ),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${songs[i].value['title'] ?? ''}',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontSize: 14, fontWeight: FontWeight.w600)),
                            Text('${clsName(((songs[i].value['cls'] as num?) ?? 1).toInt())}  •  ${kSecShort[songs[i].value['sec']] ?? ''}',
                                style: TextStyle(color: C.sub, fontSize: 11.5)),
                          ]),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(_mins((songs[i].value['secs'] as num?) ?? 0), style: TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
                          Text('${(songs[i].value['plays'] as num?) ?? 0} plays', style: TextStyle(color: C.sub, fontSize: 11.5)),
                        ]),
                      ]),
                    ),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
