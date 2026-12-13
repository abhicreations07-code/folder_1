import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data.dart';
import '../ui.dart';
import 'admin.dart';
import 'premium.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageHead('Profile', back: false, blackTop: false),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final pf = Store.I.profile;
          final photo = pf['photo'] as String?;
          final likes = Store.I.likes.length;
          final seen = Store.I.views.values.fold<int>(0, (a, b) => a + b);
          final songs = Catalog.audio.fold<int>(0, (a, s) => a + s.items.length);
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white10),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1B2A5E), Color(0xFF121A36), Color(0xFF0E1428)]),
                ),
                child: Column(children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 66,
                      height: 66,
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: [Color(0xFFF5B54A), Color(0xFFE4677A), Color(0xFF7C6BF0), Color(0xFF2EC4B6), Color(0xFFF5B54A)])),
                      child: ClipOval(
                        child: Container(
                          color: const Color(0xFF141B33),
                          alignment: Alignment.center,
                          child: (photo != null && File(photo).existsSync())
                              ? Image.file(File(photo), fit: BoxFit.cover, width: 60, height: 60)
                              : const Text('🧒', style: TextStyle(fontSize: 32)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text((pf['name'] as String?)?.isNotEmpty == true ? pf['name'] : 'పిల్లల పేరు',
                            style: const TextStyle(color: C.text, fontSize: 19, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text((pf['mobile'] as String?)?.isNotEmpty == true ? '📱 ${pf['mobile']}' : 'మొబైల్ నంబర్ జోడించండి',
                            style: const TextStyle(color: Color(0xFFAEB7C7), fontSize: 12.5)),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(color: const Color(0x24E8A33D), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0x4DE8A33D))),
                          child: Text('${pf['cls'] ?? 'Pre Primary 1'} · ${Store.I.premium ? 'Premium' : 'Free plan'}',
                              style: const TextStyle(color: Color(0xFFFFD48A), fontSize: 11, fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    ),
                    Pressable(
                      onTap: () => showEditProfile(context),
                      child: Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(9)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.edit_outlined, size: 15, color: C.text),
                          SizedBox(width: 5),
                          Text('Edit', style: TextStyle(color: C.text, fontSize: 12.5, fontWeight: FontWeight.w500)),
                        ]),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(.06), borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      _stat('$likes', '❤️ Likes'),
                      _vl(),
                      _stat('$seen', '👀 చూసినవి'),
                      _vl(),
                      _stat('$songs', '🎵 పాటలు'),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              _item(context, '👑', 'Get Premium', 'PP2 పాఠాలు అన్నీ తెరుచుకుంటాయి', const [C.blue, Color(0xFF1E3F9E)], () => Navigator.push(context, slideRoute(const PremiumPage()))),
              _item(context, '⚙️', 'Admin Panel', 'బ్యానర్లు, బొమ్మలు, ఫైల్స్', null, () => Navigator.push(context, slideRoute(const AdminPage()))),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(String n, String l) => Expanded(
        child: Column(children: [
          Text(n, style: const TextStyle(color: C.text, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(l, style: const TextStyle(color: C.sub, fontSize: 11)),
        ]),
      );

  Widget _vl() => Container(width: 1, height: 30, color: Colors.white12);

  Widget _item(BuildContext context, String ic, String t, String s, List<Color>? g, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: g == null ? Colors.white10 : null,
                gradient: g == null ? null : LinearGradient(colors: g),
              ),
              child: Text(ic, style: const TextStyle(fontSize: 20)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(s, style: const TextStyle(color: C.sub, fontSize: 12)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF5E6880)),
          ]),
        ),
      ),
    );
  }
}

void showEditProfile(BuildContext context) {
  final pf = Store.I.profile;
  final name = TextEditingController(text: pf['name'] as String? ?? '');
  final mob = TextEditingController(text: pf['mobile'] as String? ?? '');
  String cls = pf['cls'] as String? ?? 'Pre Primary 1';
  String? photo = pf['photo'] as String?;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(18, 10, 18, 18 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          const Text('Profile మార్చండి', style: TextStyle(color: C.text, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: () async {
                final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 90);
                if (x == null) return;
                final kept = await Store.I.keepFile(x.path);
                set(() => photo = kept);
              },
              child: Stack(clipBehavior: Clip.none, children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: const Color(0xFF141B33),
                  backgroundImage: (photo != null && File(photo!).existsSync()) ? FileImage(File(photo!)) : null,
                  child: (photo != null && File(photo!).existsSync()) ? null : const Text('🧒', style: TextStyle(fontSize: 42)),
                ),
                const Positioned(right: -2, bottom: -2, child: CircleAvatar(radius: 15, backgroundColor: C.gold, child: Icon(Icons.photo_camera, size: 15, color: Colors.white))),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          _field('పిల్లల పేరు', name, TextInputType.name),
          const SizedBox(height: 12),
          _field('మొబైల్ నంబర్', mob, TextInputType.phone),
          const SizedBox(height: 14),
          const Text('తరగతి', style: TextStyle(color: C.sub, fontSize: 12.5)),
          const SizedBox(height: 8),
          Row(children: [
            for (final c in ['Pre Primary 1', 'Pre Primary 2']) ...[
              ChoiceChip(
                label: Text(c),
                selected: cls == c,
                onSelected: (_) => set(() => cls = c),
                selectedColor: C.deepBlue,
                backgroundColor: Colors.white10,
                showCheckmark: false,
              ),
              const SizedBox(width: 8),
            ],
          ]),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.deepBlue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                Store.I.profile = {'name': name.text.trim(), 'mobile': mob.text.trim(), 'cls': cls, 'photo': photo};
                Store.I.save();
                Navigator.pop(ctx);
                toast(context, 'Profile సేవ్ అయింది ✓');
              },
              child: const Text('సేవ్ చేయండి', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ),
    ),
  );
}

Widget _field(String label, TextEditingController c, TextInputType type) {
  return TextField(
    controller: c,
    keyboardType: type,
    style: const TextStyle(color: C.text),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: C.sub),
      filled: true,
      fillColor: Colors.white.withOpacity(.05),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    ),
  );
}
