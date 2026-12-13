import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data.dart';
import '../ui.dart';
import '../plan_card.dart';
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
          final st = Store.I;
          final name = (pf['name'] as String?)?.isNotEmpty == true ? pf['name'] as String : 'పిల్లల పేరు';
          final mob = (pf['mobile'] as String?) ?? '';
          // చిన్నారి Profile లాగా: మధ్యలో గుండ్రటి photo, పేరు, 3 లెక్కల boxes, Subscribe, links
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              Center(
                child: Pressable(
                  onTap: () => showEditProfile(context),
                  child: Container(
                    width: 92,
                    height: 92,
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFE8A33D), Color(0xFFE53958)])),
                    child: ClipOval(
                      child: Container(
                        color: C.card,
                        alignment: Alignment.center,
                        child: (photo != null && File(photo).existsSync())
                            ? Image.file(File(photo), fit: BoxFit.cover, width: 86, height: 86)
                            : const Icon(Icons.person_rounded, size: 48, color: C.sub),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Center(child: Text(name, style: const TextStyle(color: C.text, fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: .2))),
              const SizedBox(height: 4),
              Center(
                child: Text('${mob.isEmpty ? 'Bujji Badi' : '+91 $mob'}  ·  ${pf['cls'] ?? 'Pre Primary 1'}  ·  ${st.premium ? 'Premium' : 'Free plan'}',
                    style: const TextStyle(color: C.sub, fontSize: 12.5)),
              ),
              const SizedBox(height: 22),
              // Plan తీసుకుంటే — Subscription box (round %, రోజులు, validity)
              if (st.premium) ...[
                PlanCard(
                  planName: kPlans.firstWhere((x) => x.id == st.plan!['id'], orElse: () => kPlans.last).name,
                  start: (st.plan!['start'] as num).toInt(),
                  until: (st.plan!['until'] as num).toInt(),
                  onTap: () => Navigator.push(context, slideRoute(const PremiumPage())),
                ),
                const SizedBox(height: 12),
              ],
              Row(children: [
                _stat('$seen', 'Watched', Icons.history_rounded),
                const SizedBox(width: 10),
                _stat('$likes', 'Liked', Icons.favorite_rounded),

              ]),
              const SizedBox(height: 18),
              // YouTube లాగా Subscribe — కొత్త పాటలు, పాఠాల notifications
              Pressable(
                onTap: st.toggleSub,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: st.subscribed ? C.card : C.red, borderRadius: BorderRadius.circular(14)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(st.subscribed ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, color: st.subscribed ? C.text : Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(st.subscribed ? 'Subscribed' : 'Subscribe', style: TextStyle(color: st.subscribed ? C.text : Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              if (!st.premium) _link(context, Icons.workspace_premium_rounded, 'Get Premium', 'PP2 పాఠాలు అన్నీ తెరుచుకుంటాయి', () => Navigator.push(context, slideRoute(const PremiumPage())), gold: true),
              _link(context, Icons.edit_rounded, 'Edit profile', 'పేరు, photo, తరగతి', () => showEditProfile(context)),
              _link(context, Icons.tune_rounded, 'Admin Panel', 'Banners, songs, videos', () => Navigator.push(context, slideRoute(const AdminPage()))),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(String n, String label, IconData ic) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 4))]),
        child: Column(children: [
          Icon(ic, size: 20, color: C.sub),
          const SizedBox(height: 8),
          Text(n, style: const TextStyle(color: C.text, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: C.sub, fontSize: 11.5)),
        ]),
      ),
    );
  }

  Widget _link(BuildContext context, IconData ic, String t, String sub, VoidCallback onTap, {bool gold = false}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(14),
            border: gold ? Border.all(color: C.gold.withOpacity(.45)) : null,
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 4))],
          ),
          child: Row(children: [
            Icon(ic, color: gold ? C.gold : C.sub, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: TextStyle(color: gold ? C.gold : C.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
                Text(sub, style: const TextStyle(color: C.sub, fontSize: 12)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: C.sub),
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
