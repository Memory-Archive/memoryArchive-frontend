// One-time Android setup for fingerprint / face unlock (local_auth).
//
// The android/ folder isn't in git (each machine makes it with
// `flutter create .`), so run this once after creating it:
//
//   dart run tool/setup_android_biometrics.dart
//
// It is safe to run more than once. It:
//   1. makes MainActivity extend FlutterFragmentActivity,
//   2. adds the USE_BIOMETRIC permission to AndroidManifest.xml,
//   3. makes sure minSdk is at least 24 (local_auth needs it).
// Anything it can't find is printed so you can do it by hand (see README).

import 'dart:io';

void main() {
  final android = Directory('android');
  if (!android.existsSync()) {
    stderr.writeln('No android/ folder. Run this from the project root after:\n'
        '  flutter create . --project-name dawenha --platforms=android,ios,web');
    exit(1);
  }

  var problems = 0;
  problems += _mainActivity();
  problems += _manifest();
  problems += _minSdk();

  if (problems == 0) {
    stdout.writeln('\nDone. Run: flutter clean && flutter pub get && flutter run');
  } else {
    stdout.writeln('\n$problems step(s) need doing by hand; see "Fingerprint / face unlock" in README.md.');
    exit(2);
  }
}

int _mainActivity() {
  final files = Directory('android/app/src/main')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('MainActivity.kt') || f.path.endsWith('MainActivity.java'))
      .toList();
  if (files.isEmpty) {
    stdout.writeln('✗ MainActivity not found under android/app/src/main.');
    return 1;
  }
  for (final file in files) {
    final text = file.readAsStringSync();
    if (text.contains('FlutterFragmentActivity')) {
      stdout.writeln('✓ ${file.path} already uses FlutterFragmentActivity.');
      continue;
    }
    final updated = text
        .replaceAll('io.flutter.embedding.android.FlutterActivity', 'io.flutter.embedding.android.FlutterFragmentActivity')
        .replaceAll(RegExp(r'\bFlutterActivity\('), 'FlutterFragmentActivity(')
        .replaceAll(RegExp(r'extends FlutterActivity\b'), 'extends FlutterFragmentActivity');
    if (updated == text) {
      stdout.writeln('✗ ${file.path}: couldn\'t find FlutterActivity to replace.');
      return 1;
    }
    file.writeAsStringSync(updated);
    stdout.writeln('✓ ${file.path} now extends FlutterFragmentActivity.');
  }
  return 0;
}

int _manifest() {
  final file = File('android/app/src/main/AndroidManifest.xml');
  if (!file.existsSync()) {
    stdout.writeln('✗ ${file.path} not found.');
    return 1;
  }
  final text = file.readAsStringSync();
  if (text.contains('android.permission.USE_BIOMETRIC')) {
    stdout.writeln('✓ USE_BIOMETRIC permission already in the manifest.');
    return 0;
  }
  final at = text.indexOf('<application');
  if (at < 0) {
    stdout.writeln('✗ No <application> tag in ${file.path}.');
    return 1;
  }
  file.writeAsStringSync('${text.substring(0, at)}'
      '<uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n    '
      '${text.substring(at)}');
  stdout.writeln('✓ Added USE_BIOMETRIC permission to the manifest.');
  return 0;
}

int _minSdk() {
  final kts = File('android/app/build.gradle.kts');
  final groovy = File('android/app/build.gradle');
  if (kts.existsSync()) {
    final text = kts.readAsStringSync();
    if (text.contains('maxOf(flutter.minSdkVersion, 24)')) {
      stdout.writeln('✓ minSdk already at least 24.');
      return 0;
    }
    final updated = text.replaceFirst(RegExp(r'minSdk\s*=\s*flutter\.minSdkVersion'), 'minSdk = maxOf(flutter.minSdkVersion, 24)');
    if (updated == text) {
      stdout.writeln('? ${kts.path}: minSdk isn\'t flutter.minSdkVersion; check it is 24 or more.');
      return 0;
    }
    kts.writeAsStringSync(updated);
    stdout.writeln('✓ minSdk set to at least 24.');
    return 0;
  }
  if (groovy.existsSync()) {
    final text = groovy.readAsStringSync();
    if (text.contains('Math.max(flutter.minSdkVersion, 24)')) {
      stdout.writeln('✓ minSdk already at least 24.');
      return 0;
    }
    final updated = text.replaceFirst(
        RegExp(r'minSdk(Version)?\s*=?\s*flutter\.minSdkVersion'), 'minSdkVersion Math.max(flutter.minSdkVersion, 24)');
    if (updated == text) {
      stdout.writeln('? ${groovy.path}: minSdk isn\'t flutter.minSdkVersion; check it is 24 or more.');
      return 0;
    }
    groovy.writeAsStringSync(updated);
    stdout.writeln('✓ minSdk set to at least 24.');
    return 0;
  }
  stdout.writeln('✗ android/app/build.gradle(.kts) not found.');
  return 1;
}
