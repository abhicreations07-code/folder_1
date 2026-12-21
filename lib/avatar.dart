import 'package:flutter/material.dart';

import 'data.dart';

/// Round owner photo with an Instagram-style gradient ring.
class OwnerAvatar extends StatelessWidget {
  final double size;
  final bool plain;
  const OwnerAvatar({super.key, this.size = 48, this.plain = false});
  @override
  Widget build(BuildContext context) {
    final ph = Store.i.shop.photo;
    final img = ph != null ? MemoryImage(ph) as ImageProvider : const AssetImage('assets/img/owner.jpg');
    if (plain) {
      return Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            shape: BoxShape.circle, color: Colors.white, border: Border.all(color: const Color(0xFFD5DCE6), width: 1)),
        child: ClipOval(child: Image(image: img, fit: BoxFit.cover, width: size, height: size)),
      );
    }
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .05),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(colors: [
          Color(0xFFF5B400),
          Color(0xFFD61F26),
          Color(0xFF1D4ED8),
          Color(0xFF0B2A6B),
          Color(0xFFF5B400),
        ]),
      ),
      child: Container(
        padding: EdgeInsets.all(size * .045),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black),
        child: ClipOval(child: Image(image: img, fit: BoxFit.cover, width: size, height: size)),
      ),
    );
  }
}
