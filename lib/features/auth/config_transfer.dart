import 'dart:convert';
import 'dart:typed_data';

import '../../core/config/config_storage.dart';
import '../../core/config/ini_file.dart';
import '../../core/config/tryton_config.dart';
import '../../core/rpc/tls.dart';
import '../../core/session/profiles.dart';

// Import and export of `ca_certs` and `profiles.cfg` on iOS and Android
// (spec T12), in the formats of the Python client.

/// The usable certificates in a PEM or DER file. Only the certificates
/// are taken: a private key in the same file is never stored.
List<String> certificatesOf(Uint8List bytes) {
  var blocks = TrytonConfig.pemBlocks(decodeConfigText(bytes));
  // DER (`.cer`, `.crt`): an ASN.1 sequence
  if (blocks.isEmpty && bytes.length > 2 && bytes[0] == 0x30) {
    final lines = RegExp('.{1,64}').allMatches(base64.encode(bytes));
    blocks = [
      '-----BEGIN CERTIFICATE-----\n'
          '${lines.map((m) => m[0]).join('\n')}\n'
          '-----END CERTIFICATE-----'
    ];
  }
  return [
    for (final pem in blocks)
      if (isCertificate(pem)) pem
  ];
}

/// Adds [pems] to `ca_certs` and trusts them without a restart; false
/// when the file could not be written.
bool importCertificates(List<String> pems) {
  if (!TrytonConfig.instance.addCaCerts(pems)) return false;
  refreshTrustedCertificates();
  return true;
}

/// The profiles (sections with a `host`) of a `profiles.cfg`; empty for
/// any other file.
List<ConnectionProfile> profilesOf(Uint8List bytes) {
  try {
    final ini = IniFile.parse(decodeConfigText(bytes));
    return [
      for (final section in ini.sections)
        if ((ini.get(section, 'host') ?? '').isNotEmpty)
          readProfile(ini, section)
    ];
  } on FormatException {
    return const [];
  }
}

/// [profiles] and the ones of [imported] with another server, database or
/// user; a name already used gets a number.
List<ConnectionProfile> addProfiles(
    List<ConnectionProfile> profiles, List<ConnectionProfile> imported) {
  final result = [...profiles];
  for (final profile in imported) {
    if (result.any((p) => p.sameTarget(profile))) continue;
    result.add(profile.copyWith(
        name: ProfileStore.uniqueName(result, profile.name)));
  }
  return result;
}

Uint8List exportProfiles(List<ConnectionProfile> profiles) {
  final ini = IniFile.empty();
  for (final profile in profiles) {
    writeProfile(ini, profile);
  }
  return utf8.encode('$ini');
}

Uint8List exportCertificates() =>
    utf8.encode('${TrytonConfig.instance.caCerts().join('\n')}\n');
