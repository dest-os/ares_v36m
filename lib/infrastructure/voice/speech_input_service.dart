import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Sesli komut girişi (Android konuşma tanıma). Dinleyici'nin kulağıdır.
///
/// Konuşma Türkçe tanınır, yazıya çevrilir ve sohbete verilir. Tanıma işi
/// cihazın konuşma servisi (çoğu cihazda Google) tarafından yapılır.
class SpeechInputService {
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  String _localeId = '';
  void Function()? _onDone;

  /// Son hata (kullanıcıya gösterilir).
  String lastError = '';

  bool get isListening => _stt.isListening;

  /// Mikrofon iznini ister ve tanıma servisini hazırlar.
  Future<bool> initialize() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(onError: _handleError, onStatus: _handleStatus);
      if (_ready) {
        final locales = await _stt.locales();
        for (final locale in locales) {
          final id = locale.localeId.toLowerCase().replaceAll('-', '_');
          if (id.startsWith('tr')) {
            _localeId = locale.localeId;
            break;
          }
        }
      }
    } catch (error) {
      lastError = '$error';
      _ready = false;
    }
    if (!_ready && lastError.isEmpty) {
      lastError = 'Mikrofon izni verilmedi veya cihazda konuşma tanıma servisi yok.';
    }
    return _ready;
  }

  /// Dinlemeyi başlatır. [onText] her kısmi ve son sonuçta çağrılır, [onDone] dinleme bitince.
  Future<void> listen({
    required void Function(String words, bool isFinal) onText,
    required void Function() onDone,
  }) async {
    _onDone = onDone;
    await _stt.listen(
      onResult: (SpeechRecognitionResult result) => onText(result.recognizedWords, result.finalResult),
      localeId: _localeId.isEmpty ? null : _localeId,
      listenFor: const Duration(seconds: 90),
      pauseFor: const Duration(seconds: 4),
    );
  }

  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {
      // Durdurma hatası dinlemenin bittiği sonucunu değiştirmez.
    }
  }

  void _handleStatus(String status) {
    if (status == 'done' || status == 'notListening') {
      _onDone?.call();
    }
  }

  void _handleError(SpeechRecognitionError error) {
    lastError = error.errorMsg;
  }
}
