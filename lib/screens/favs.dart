import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';
import 'lists.dart';

/// ఇష్టమైన పాటలు (♥ నొక్కినవి)
class FavsTab extends StatelessWidget {
  const FavsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageHead('Favourites', back: false, groove: true),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final list = <Pick>[];
          for (final r in Store.I.likes) {
            final m = RegExp(r'^c(-?\d)\|(\w+)#').firstMatch(r);
            final s = Store.I.find(r);
            if (m != null && s != null) list.add(Pick(int.parse(m.group(1)!), m.group(2)!, s));
          }
          if (list.isEmpty) return const EmptyNote('Nothing here yet.\nTap ♥ while listening to add songs.');
          return ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            children: [
              Grid3(children: [
                for (var i = 0; i < list.length; i++) SongTile(list[i].song, liked: true, onTap: () => openPlayer(context, 'Favourites', list, i)),
              ]),
            ],
          );
        },
      ),
    );
  }
}
