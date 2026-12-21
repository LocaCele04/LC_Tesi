import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Dove si tiene la chiave dell'AI (REQ-FUN-22). Non sta nel database né
/// nelle preferenze, quindi non entra nel backup e non si copia con il
/// database.
abstract interface class CustodeChiave {
  Future<String?> leggi();

  /// `null` o vuota la cancella.
  Future<void> scrivi(String? chiave);
}

/// Nella memoria protetta del telefono (Keystore di Android), cifrata.
class CustodeChiaveSicuro implements CustodeChiave {
  CustodeChiaveSicuro([FlutterSecureStorage? archivio]) : _archivio = archivio ?? const FlutterSecureStorage();

  static const _nome = 'assistente.chiave';
  final FlutterSecureStorage _archivio;

  @override
  Future<String?> leggi() => _archivio.read(key: _nome);

  @override
  Future<void> scrivi(String? chiave) async {
    final pulita = chiave?.trim() ?? '';
    if (pulita.isEmpty) {
      await _archivio.delete(key: _nome);
    } else {
      await _archivio.write(key: _nome, value: pulita);
    }
  }
}

/// Solo in RAM, per i test.
class CustodeChiaveInRam implements CustodeChiave {
  CustodeChiaveInRam([this._chiave]);

  String? _chiave;

  @override
  Future<String?> leggi() async => _chiave;

  @override
  Future<void> scrivi(String? chiave) async {
    final pulita = chiave?.trim() ?? '';
    _chiave = pulita.isEmpty ? null : pulita;
  }
}
