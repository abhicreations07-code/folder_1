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
          final name = (pf['name'] as String?)?.isNotEmpty == true ? pf['name'] as String : 'Your name';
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
              _link(context, Icons.edit_rounded, 'Edit profile', 'Name, photo, class', () => showEditProfile(context)),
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
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final hasPhoto = photo != null && File(photo!).existsSync();
      return Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: const Color(0x334C7BEA)),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF16224A), Color(0xFF0E1530), Color(0xFF0A0F1E)], stops: [0, .45, 1]),
        ),
        padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Edit Profile', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.2)),
                  SizedBox(height: 3),
                  Text('Update your name, photo and class', style: TextStyle(color: Color(0xFF8C96AA), fontSize: 12.5)),
                ]),
              ),
              GestureDetector(
                onTap: () => Navigator.pop(ctx),
                child: Container(width: 34, height: 34, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x14FFFFFF)), child: const Icon(Icons.close_rounded, size: 19, color: Colors.white70)),
              ),
            ]),
            const SizedBox(height: 22),
            Center(
              child: GestureDetector(
                onTap: () async {
                  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 90);
                  if (x == null) return;
                  final kept = await Store.I.keepFile(x.path);
                  set(() => photo = kept);
                },
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: 104,
                    height: 104,
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [Color(0xFF8FB0FF), Color(0xFF2B55C4)]),
                      boxShadow: [BoxShadow(color: Color(0x554C7BEA), blurRadius: 22)],
                    ),
                    child: Container(
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF0E1530)),
                      padding: const EdgeInsets.all(3),
                      child: CircleAvatar(
                        backgroundColor: const Color(0xFF16204A),
                        backgroundImage: hasPhoto ? FileImage(File(photo!)) : null,
                        child: hasPhoto ? null : const Icon(Icons.person_rounded, size: 46, color: Color(0xFF8C96AA)),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 2,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: [Color(0xFF5B8AF5), Color(0xFF2B55C4)]),
                        border: Border.all(color: const Color(0xFF0E1530), width: 3),
                      ),
                      child: const Icon(Icons.photo_camera_rounded, size: 15, color: Colors.white),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            const Center(child: Text('Change photo', style: TextStyle(color: Color(0xFF8FB0FF), fontSize: 12.5, fontWeight: FontWeight.w500))),
            const SizedBox(height: 22),
            _label('NAME'),
            _field('Enter name', name, TextInputType.name, Icons.person_outline_rounded),
            const SizedBox(height: 14),
            _label('MOBILE NUMBER'),
            _field('Enter mobile number', mob, TextInputType.phone, Icons.phone_iphone_rounded),
            const SizedBox(height: 16),
            _label('CLASS'),
            Row(children: [
              for (final c in ['Pre Primary 1', 'Pre Primary 2']) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => set(() => cls = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: cls == c ? const LinearGradient(colors: [Color(0xFF3D6BE0), Color(0xFF2B55C4)]) : null,
                        color: cls == c ? null : const Color(0x0DFFFFFF),
                        border: Border.all(color: cls == c ? const Color(0x668FB0FF) : const Color(0x1AFFFFFF)),
                        boxShadow: cls == c ? const [BoxShadow(color: Color(0x404C7BEA), blurRadius: 14, offset: Offset(0, 4))] : null,
                      ),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(cls == c ? Icons.check_circle_rounded : Icons.circle_outlined, size: 17, color: cls == c ? Colors.white : const Color(0xFF8C96AA)),
                        const SizedBox(width: 7),
                        Text(c, style: TextStyle(color: cls == c ? Colors.white : const Color(0xFFC9CFDA), fontSize: 14, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                ),
                if (c == 'Pre Primary 1') const SizedBox(width: 10),
              ],
            ]),
            const SizedBox(height: 26),
            GestureDetector(
              onTap: () {
                Store.I.profile = {'name': name.text.trim(), 'mobile': mob.text.trim(), 'cls': cls, 'photo': photo};
                Store.I.save();
                Navigator.pop(ctx);
                toast(context, 'Profile saved ✓');
              },
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(colors: [Color(0xFF4C7BEA), Color(0xFF2B55C4)]),
                  boxShadow: const [BoxShadow(color: Color(0x554C7BEA), blurRadius: 18, offset: Offset(0, 6))],
                ),
                child: const Text('Save Changes', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: .2)),
              ),
            ),
          ]),
        ),
      );
    }),
  );
}

Widget _label(String t) => Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(t, style: const TextStyle(color: Color(0xFF8C96AA), fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.4)),
    );

Widget _field(String hint, TextEditingController c, TextInputType type, IconData icon) {
  OutlineInputBorder b(Color col, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: col, width: w));
  return TextField(
    controller: c,
    keyboardType: type,
    cursorColor: const Color(0xFF8FB0FF),
    style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w500),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF5E6880)),
      prefixIcon: Icon(icon, size: 20, color: const Color(0xFF8FB0FF)),
      filled: true,
      fillColor: const Color(0x0DFFFFFF),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      enabledBorder: b(const Color(0x1AFFFFFF)),
      focusedBorder: b(const Color(0xFF4C7BEA), 1.4),
      border: b(const Color(0x1AFFFFFF)),
    ),
  );
}
