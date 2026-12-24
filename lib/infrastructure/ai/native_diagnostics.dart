import 'package:flutter/services.dart';

/// Android'in tuttuğu son çıkış/çökme kayıtlarını okur (özellikle native çökme izi).
/// Yerel modelin neden çöktüğünü anlamak için kullanılır.
class NativeDiagnostics {
  const NativeDiagnostics();

  static const MethodChannel _channel = MethodChannel('ares/diagnostics');

  Future<String> lastExitReasons() async {
    try {
      final text = await _channel.invokeMethod<String>('lastExitReasons');
      return text == null || text.isEmpty ? 'Kayıt yok.' : text;
    } catch (error) {
      return 'Tanı bilgisi okunamadı: $error';
    }
  }
}
