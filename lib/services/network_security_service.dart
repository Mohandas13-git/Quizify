import 'dart:io';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import '../config/env.dart';
import 'app_exceptions.dart';

class NetworkSecurityService {
  /// Checks if the device is currently using a system-wide proxy.
  /// Hackers often use proxies (like Burp Suite) to intercept exam traffic.
  Future<void> verifyNetworkIntegrity() async {
    if (!AppConfig.strictSecurityChecks) return;
    // 🌐 Skip checks on Web (dart:io not supported)
    if (kIsWeb) return;

    try {
      // 1. Check for basic proxy configuration
      final String? httpProxy = Platform.environment['http_proxy'];
      final String? httpsProxy = Platform.environment['https_proxy'];

      if ((httpProxy != null && httpProxy.isNotEmpty) || 
          (httpsProxy != null && httpsProxy.isNotEmpty)) {
        throw SecurityException('Security Warning: A network proxy is active. Please disable VPN or Proxy settings.');
      }

      // 2. Advanced: Dart HttpClient Proxy check
      // We use dynamic to avoid compilation errors on Web (where findProxy doesn't exist)
      final dynamic client = HttpClient();
      final String proxy = (client as dynamic).findProxy(Uri.parse(Env.supabaseUrl));
      
      // 'DIRECT' means no proxy is used. Anything else is a potential risk.
      if (proxy != 'DIRECT') {
        throw SecurityException('Security Warning: Network proxy/interception detected ($proxy). Access blocked.');
      }
    } catch (e) {
      log('Network integrity error: $e');
      rethrow;
    }
  }

  /// 🚨 PRO TIP: Full SSL Pinning
  /// To implement strict SSL Pinning (verifying the server's fingerprint), 
  /// you would need to use a package like `http_certificate_pinning` 
  /// or a custom `HttpClient` in `Supabase.initialize`.
  /// 
  /// Example Fingerprint for Supabase: 
  /// '6A:05:41:A4:...'
}
