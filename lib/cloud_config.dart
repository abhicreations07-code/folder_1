/// Firebase project "chinnari" (chinnari-1cc41, Blaze) — manidesigns1981 account
const kFbApiKey = 'AIzaSyCGh-qK6y2Yn_u6ltwselBuNeGmzCOGzew';
const kFbAppId = '1:1022738899031:android:a12061428da59b67328312';
const kFbSender = '1022738899031';
const kFbProject = 'chinnari-1cc41';
const kFbBucket = 'chinnari-1cc41.firebasestorage.app';

/// ఈ numbers తో login అయితే Admin tab కనిపిస్తుంది (మొదటిసారి admin key అడుగుతుంది)
const kAdminPhones = ['8184995371', 'manidesigns1981@gmail.com']; // admin number లేదా admin email

/// నిజమైన SMS OTP admin number
const kAdminPhoneE164 = '+918184995371';

/// కొత్త uploads ఇక్కడికి (Cloudflare R2, worker/ చూడండి). ఖాళీ అయితే పాత Firebase Storage.
const kFilesBase = 'https://chinnari-files.chinnari-app.workers.dev';

/// పాత Firebase Storage links → అదే file R2 లో (files అన్నీ అదే పేరుతో అక్కడికి కాపీ చేశాం)
final _fbLink = RegExp(r'^https://firebasestorage\.googleapis\.com/v0/b/[^/]+/o/([^?]+)');
dynamic r2fix(dynamic v) {
  if (kFilesBase.isEmpty) return v;
  if (v is String) {
    final m = _fbLink.firstMatch(v);
    if (m == null) return v;
    final path = Uri.decodeComponent(m.group(1)!);
    return '$kFilesBase/f/${path.split('/').map(Uri.encodeComponent).join('/')}';
  }
  if (v is Map) return {for (final e in v.entries) e.key: r2fix(e.value)};
  if (v is List) return [for (final x in v) r2fix(x)];
  return v;
}

/// Google login (Web client ID — రహస్యం కాదు)
const kGoogleWebClientId = '1022738899031-29ga95esgkdksj08evv2eh81r4msnmk8.apps.googleusercontent.com';
