// lib/services/integrity_service.dart
import 'dart:developer';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_jailbreak_detection/flutter_jailbreak_detection.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import '../config/institution_config.dart';
import 'app_exceptions.dart';

class IntegrityService {
  static const _channel = MethodChannel('com.bmsce.quizify/integrity');
  
  // 🚨 SECURITY NOTE: In a real production app, you would replace these 
  // with your actual release package name and signing signature.
  static const String _expectedPackageName = InstitutionConfig.expectedPackageName;
  
  // This is a placeholder. You can get your SHA-256 signature by running:
  // keytool -list -v -keystore your_keystore.jks

  /// Performs a full integrity check on the application.
  /// Throws an exception if any check fails.
  Future<void> performFullIntegrityCheck() async {
    if (!AppConfig.strictSecurityChecks) return;
    // 🌐 Skip checks on Web (dart:io and native signature not supported)
    if (kIsWeb) return;
    if (!Platform.isAndroid && !Platform.isIOS) return;

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      
      // 1. Verify Package Name
      if (packageInfo.packageName != _expectedPackageName) {
        throw SecurityException('Integrity Check Failed: Invalid Package Name.');
      }

      // 2. Verify Installer (Prevent sideloading/unauthorized distribution)
      // Note: On Android, 'com.android.vending' is the Play Store.
      // During development, this is often null or 'com.google.android.packageinstaller'.
      final installer = packageInfo.installerStore;
      log('App installer: $installer');
      
      // Uncomment below to enforce Play Store only installs in production
      /*
      if (installer != 'com.android.vending' && installer != 'com.apple.AppStore') {
        throw Exception('Integrity Check Failed: Unofficial installation source detected.');
      }
      */

      // 3. Verify Signing Signature (Android only via native channel)
      if (Platform.isAndroid) {
        final String? signature = await _channel.invokeMethod('getAppSignature');
        log('Current App Signature: $signature');
        if (signature == null || signature.isEmpty) {
          log('Integrity: signature unavailable — skipping strict check.');
          return;
        }

        // Check if signature matches expected (Uncomment when you have your release key)
        /*
        if (signature != _expectedSignature) {
          throw Exception('Integrity Check Failed: Digital signature mismatch. This app may have been tampered with.');
        }
        */
      }

      // 4. Jailbreak / Root Detection
      final bool jailbroken = await FlutterJailbreakDetection.jailbroken;
      if (jailbroken) {
        throw SecurityException('Integrity Check Failed: Device is jailbroken or rooted.');
      }
    } catch (e) {
      log('Integrity check error: $e');
      rethrow;
    }
  }
}
