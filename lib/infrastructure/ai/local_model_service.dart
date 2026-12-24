import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:llama_flutter_android/llama_flutter_android.dart';

import 'local_model_config.dart';
import 'local_model_guard.dart';
import 'local_model_storage.dart';
import 'local_prompt_builder.dart';

/// Cihaz içinde çalışan llama.cpp motorunu yönetir. Rolü: Dinleyici.
///
/// Güvenlik ilkeleri:
/// - Native motor (llama.cpp) açılışta DOKUNULMAZ; ilk yükleme kullanıcının
///   elle yaptığı "Hızlı test" ile doğrulanır.
/// - Her riskli native işlem [LocalModelGuard] ile işaretlenir; uygulama o sırada
///   çökerse bir sonraki açılışta fark edilir ve model otomatik kullanımdan çıkar.
/// - Çökme sonrası yeniden denemeler daha küçük (güvenli) profille yapılır.
class LocalModelService {
  LocalModelService({LlamaController? controller, LocalModelStorage? storage, LocalModelGuard? guard})
      : _controller = controller,
        _storage = storage ?? LocalModelStorage(),
        _guard = guard ?? LocalModelGuard();

  LlamaController? _controller;
  final LocalModelStorage _storage;
  final LocalModelGuard _guard;
  final LocalPromptBuilder _promptBuilder = const LocalPromptBuilder();
  final LocalOutputCleaner _cleaner = const LocalOutputCleaner();

  bool _disposed = false;
  bool _loading = false;
  Future<bool>? _loadingFuture;
  Future<void> _tail = Future<void>.value();

  /// Motor ilk kullanımda oluşturulur (açılışta native koda dokunulmaz).
  LlamaController get _native => _controller ??= LlamaController();

  /// Açılışta okunan koruyucu durumu.
  LocalModelGuardState guardState = const LocalModelGuardState();

  /// Son yükleme hatası (başarılı yüklemede boşalır).
  String lastError = '';

  /// Yüklenen modelin bağlam boyutu (token).
  int activeContext = 0;

  bool get isLoading => _loading;

  /// Motor henüz hiç oluşturulmadıysa yüklü olamaz; native koda dokunmadan false döner.
  Future<bool> get isModelLoaded async {
    final controller = _controller;
    if (controller == null) return false;
    try {
      return await controller.isModelLoaded();
    } catch (_) {
      return false;
    }
  }

  /// Açılışta bir kez çağrılır: önceki çalışmada native çökme olup olmadığını okur.
  Future<LocalModelGuardState> initialize() async {
    guardState = await _guard.initialize();
    return guardState;
  }

  Future<LocalModelGuardState> currentGuardState() => _guard.current();

  /// Tüm modellerin koruyucu durumları (kimliğe göre).
  Future<Map<String, LocalModelGuardState>> allGuardStates() => _guard.statesById();

  /// Modeli seçer. Yüklü bir model varken çağrılmamalıdır (arayüz bunu engeller).
  Future<void> selectModel(String id) => _guard.select(id);

  /// Hızlı test başarıyla bittiğinde çağrılır: otomatik kullanıma izin verir.
  Future<void> markVerified() => _guard.markVerified();

  /// Seçilen profille modeli yükler ve yüklendiğini doğrular.
  Future<void> _loadWith(String modelPath, LocalLoadProfile profile) async {
    if (_disposed) {
      throw StateError('ARES yerel model servisi kapatılmış.');
    }
    final file = File(modelPath);
    if (!await file.exists()) {
      throw FileSystemException('Yerel model dosyası bulunamadı.', modelPath);
    }
    final size = await file.length();
    if (size == 0) {
      throw FileSystemException('Yerel model dosyası boş.', modelPath);
    }
    final detail = 'ctx=${profile.contextSize} threads=${profile.threads} boyut=$size';
    debugPrint('ARES_MODEL: yükleme başladı. $detail');
    await _guard.begin('load', detail);
    try {
      await _native.loadModel(
        modelPath: modelPath,
        threads: profile.threads,
        contextSize: profile.contextSize,
        gpuLayers: 0,
      );
      if (!await _native.isModelLoaded()) {
        throw StateError('Yükleme çağrısı bitti ama llama.cpp modeli yüklü göstermedi.');
      }
      activeContext = profile.contextSize;
    } finally {
      await _guard.end();
    }
    debugPrint('ARES_MODEL: yükleme tamamlandı.');
  }

  /// Model yüklü değilse yüklemeyi dener. Başarılıysa true döner.
  ///
  /// [manual] false ise (otomatik yollar: açılış, Dinleyici) yalnızca daha önce
  /// doğrulanmış ve çökme nedeniyle kapatılmamış modele dokunulur.
  /// [manual] true ise (kullanıcı düğmeye bastı) kilit açılır ve güvenli profille denenir.
  Future<bool> ensureLoaded({bool manual = false}) {
    final running = _loadingFuture;
    if (running != null) return running;
    final future = _ensureLoadedInner(manual);
    _loadingFuture = future;
    future.whenComplete(() => _loadingFuture = null);
    return future;
  }

  Future<bool> _ensureLoadedInner(bool manual) async {
    if (_disposed) return false;
    _loading = true;
    try {
      if (await isModelLoaded) return true;

      final state = await _guard.current();
      if (!manual) {
        if (state.disabled) {
          lastError = 'Yerel model önceki bir çökme nedeniyle otomatik kullanımdan çıkarıldı. '
              'Ayarlar > Genel AI Ayarları bölümünden yeniden deneyin.';
          return false;
        }
        if (!state.verified) {
          lastError = 'Yerel model henüz doğrulanmadı. Ayarlar > Genel AI Ayarları bölümünde "Hızlı test" yapın.';
          return false;
        }
      } else if (state.disabled) {
        await _guard.allowRetry();
      }

      final path = await _storage.getModelPath();
      if (!await File(path).exists()) {
        lastError = 'Model dosyası cihazda yok.';
        return false;
      }

      final profiles = LocalModelConfig.profiles;
      final start = state.crashCount < profiles.length ? state.crashCount : profiles.length - 1;
      Object? failure;
      for (var i = start; i < profiles.length; i++) {
        try {
          await _loadWith(path, profiles[i]);
          lastError = '';
          return true;
        } catch (error) {
          failure = error;
          debugPrint('ARES_MODEL: profil $i ile yükleme başarısız: $error');
        }
      }
      lastError = '$failure';
      return false;
    } catch (error) {
      lastError = '$error';
      return false;
    } finally {
      _loading = false;
    }
  }

  /// [instruction] metnini Qwen3 sohbet biçiminde modele verir, temizlenmiş cevabı döndürür.
  Future<String> generateText(
    String instruction, {
    int maxTokens = LocalModelConfig.maxTokens,
    double temperature = LocalModelConfig.temperature,
    String? system,
  }) {
    return _serial<String>(() => _generate(instruction, maxTokens, temperature, system));
  }

  Future<String> _generate(String instruction, int maxTokens, double temperature, String? system) async {
    if (_disposed) {
      throw StateError('ARES yerel model servisi kapatılmış.');
    }
    if (instruction.trim().isEmpty) {
      throw ArgumentError('İstek boş olamaz.');
    }
    if (!await isModelLoaded) {
      throw StateError('Yerel model yüklenmemiş.');
    }

    final context = activeContext > 0 ? activeContext : LocalModelConfig.contextSize;
    final limit = context < 1024 ? (context ~/ 4) : maxTokens;
    final tokens = limit < maxTokens ? limit : maxTokens;
    final prompt = _promptBuilder.build(
      instruction,
      contextTokens: context,
      maxTokens: tokens,
      system: system,
      includeEmptyThink: LocalModelConfig.selected.usesThinkTags,
    );

    final output = StringBuffer();
    await _guard.begin('generate', 'komut=${prompt.length} karakter, en çok $tokens token, ctx=$context');
    try {
      await for (final token in _native
          .generate(prompt: prompt, maxTokens: tokens, temperature: temperature)
          .timeout(LocalModelConfig.tokenTimeout)) {
        output.write(token);
      }
    } on TimeoutException {
      try {
        await _native.stop();
      } catch (_) {
        // Durdurma başarısız olsa da zaman aşımı hatası bildirilir.
      }
      throw StateError('Yerel model zamanında cevap vermedi.');
    } finally {
      await _guard.end();
    }
    return _cleaner.clean(output.toString());
  }

  Future<T> _serial<T>(Future<T> Function() task) {
    final next = _tail.then((_) => task());
    _tail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> stop() async {
    final controller = _controller;
    if (_disposed || controller == null) return;
    await controller.stop();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final controller = _controller;
    if (controller != null) await controller.dispose();
  }
}
