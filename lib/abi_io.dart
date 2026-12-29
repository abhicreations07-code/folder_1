import 'dart:ffi' show Abi;

/// An older phone that only runs 32-bit programs.
bool get oldPhone => Abi.current() == Abi.androidArm;
