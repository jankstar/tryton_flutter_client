import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../config/tryton_config.dart';

// TLS (spec T12): the certificates of `ca_certs` are trusted in addition
// to those of the system. There is no `badCertificateCallback` anywhere:
// a certificate that fails the normal check always ends the connection.

/// The trusted certificates of the system plus [pems]; null without any
/// (the default context). A broken certificate is skipped: added at once
/// it would make the whole file unusable.
SecurityContext? trustedContext(List<String> pems) {
  if (pems.isEmpty) return null;
  final context = SecurityContext(withTrustedRoots: true);
  for (final pem in pems) {
    try {
      context.setTrustedCertificatesBytes(ascii.encode(pem));
    } catch (_) {
      // not a certificate
    }
  }
  return context;
}

/// Every HTTP client of the app (RPC, bus, images of the server) trusts
/// `ca_certs`; a client created with its own context keeps it.
class TrytonHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => super
      .createHttpClient(
          context ?? trustedContext(TrytonConfig.instance.caCerts()));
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
