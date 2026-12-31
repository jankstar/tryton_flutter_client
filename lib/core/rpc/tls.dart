import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../config/tryton_config.dart';

// TLS (spec T12): the certificates of `ca_certs` are trusted in addition
// to those of the system. There is no `badCertificateCallback` anywhere:
// a certificate that fails the normal check always ends the connection.

/// [pem] can be used as a trusted certificate.
bool isCertificate(String pem) {
  try {
    SecurityContext(withTrustedRoots: false)
        .setTrustedCertificatesBytes(ascii.encode(pem));
    return true;
  } catch (_) {
    return false;
  }
}

/// Every HTTP client of the app (RPC, bus, images of the server) trusts
/// the certificates of the system and `ca_certs`; a client created with
/// its own context keeps it.
class TrytonHttpOverrides extends HttpOverrides {
  /// One context for all clients: a certificate added later (import on
  /// iOS/Android) also counts for the clients that exist already.
  final SecurityContext _context = SecurityContext(withTrustedRoots: true);
  final Set<String> _added = {};

  /// Trusts the certificates new in `ca_certs`, one by one: a broken one
  /// would make the whole file unusable. A removed certificate stays
  /// trusted until the next start.
  void refresh() {
    for (final pem in TrytonConfig.instance.caCerts()) {
      if (!_added.add(pem)) continue;
      try {
        _context.setTrustedCertificatesBytes(ascii.encode(pem));
      } catch (_) {
        // not a certificate
      }
    }
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    if (context == null) refresh();
    return super.createHttpClient(context ?? _context);
  }
}

/// Trusts certificates just added to `ca_certs` without a restart.
void refreshTrustedCertificates() {
  final overrides = HttpOverrides.current;
  if (overrides is TrytonHttpOverrides) overrides.refresh();
}

/// SHA-1 of the DER certificate like Python `jsonrpc.format_hash`:
/// `AA:BB:…`, 59 characters.
String certificateFingerprint(X509Certificate certificate) => [
      for (final b in certificate.sha1)
        b.toRadixString(16).padLeft(2, '0').toUpperCase()
    ].join(':');

/// The RPC connections remember the fingerprint of the server in
/// `known_hosts` like the Python client (a changed one is replaced).
///
/// Dio calls `validateCertificate` only with an answer, i.e. after the
/// handshake with the normal check succeeded: it can refuse, but never
/// accept a certificate the check refused.
HttpClientAdapter? fingerprintAdapter() => kIsWeb
    ? null
    : IOHttpClientAdapter(validateCertificate: (certificate, host, port) {
        if (certificate != null) {
          TrytonConfig.instance.setFingerprint(
              '$host:$port', certificateFingerprint(certificate));
        }
        return true;
      });

/// Only the system's certificates (GitHub release check).
HttpClientAdapter? systemTrustAdapter() => kIsWeb
    ? null
    : IOHttpClientAdapter(
        createHttpClient: () =>
            HttpClient(context: SecurityContext.defaultContext)
              ..idleTimeout = const Duration(seconds: 3));
