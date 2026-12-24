
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../infrastructure/ai/gguf_info.dart';
import '../../infrastructure/ai/local_model_config.dart';
import '../../infrastructure/ai/local_model_downloader.dart';
import '../../infrastructure/ai/local_model_guard.dart';
import '../../infrastructure/ai/native_diagnostics.dart';
import '../../infrastructure/ai/local_model_service.dart';
import '../../infrastructure/ai/local_model_storage.dart';

/// ARES gömülü yerel modelinin indirme, yükleme ve hızlı test kontrolleri.
class LocalModelManagerCard extends StatefulWidget {
  const LocalModelManagerCard({
    super.key,
    required this.service,
    required this.downloader,
  });

  final LocalModelService service;
  final LocalModelDownloader downloader;

  @override
  State<LocalModelManagerCard> createState() => _LocalModelManagerCardState();
}

class _LocalModelManagerCardState extends State<LocalModelManagerCard> {
  final LocalModelStorage _storage = LocalModelStorage();

  bool _busy = false;
  bool _modelAvailable = false;
  bool _modelLoaded = false;
  LocalModelGuardState _guard = const LocalModelGuardState();
  Map<String, LocalModelGuardState> _states = <String, LocalModelGuardState>{};
  double? _progress;
  String _bytesText = '';
  String _fileSizeText = '';
  String _status = 'Model durumu kontrol ediliyor…';
  String _testOutput = '';

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  Future<void> _refreshStatus() async {
    try {
      final file = await _storage.getModelFile();
      final available = file != null;
      final size = file == null ? 0 : await file.length();
      final loaded = await widget.service.isModelLoaded;
      final guard = await widget.service.currentGuardState();
      final states = await widget.service.allGuardStates();
      if (!mounted) return;
      setState(() {
        _guard = guard;
        _states = states;
        _modelAvailable = available;
        _modelLoaded = loaded;
        _fileSizeText = available ? '${_mb(size)} MB' : '';
        _status = loaded
            ? 'Hazır: model belleğe yüklü (bağlam ${widget.service.activeContext} token).'
            : available
                ? (_guard.verified
                    ? 'Model cihazda var ve doğrulanmış; açılışta otomatik yüklenir.'
                    : 'Model cihazda var; henüz doğrulanmadı. "Hızlı test" ile doğrulayın.')
                : 'Model henüz indirilmedi.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = 'Model durumu alınamadı: $error');
    }
  }

  Future<void> _loadWithFeedback() async {
    setState(() {
      _progress = null;
      _bytesText = '';
      _status = 'Model belleğe yükleniyor… (birkaç saniye sürebilir)';
    });
    final ok = await widget.service.ensureLoaded(manual: true);
    if (ok) {
      await _storage.deleteLegacyModel();
    }
    await _refreshStatus();
    if (!mounted) return;
    if (!ok) {
      final reason = widget.service.lastError;
      setState(() => _status = 'Model yüklenemedi: ${reason.isEmpty ? 'bilinmeyen hata' : reason}');
    }
  }

  Future<void> _downloadAndLoad() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _progress = 0;
      _bytesText = '';
      _status = 'Model indiriliyor (≈ ${_mb(LocalModelConfig.approxSizeBytes)} MB). Wi-Fi önerilir; bu ekranı açık tutun.';
    });
    try {
      await widget.downloader.downloadModel(
        onProgress: (value) {
          if (!mounted) return;
          setState(() => _progress = value);
        },
        onBytes: (received, total) {
          if (!mounted) return;
          setState(() => _bytesText = '${_mb(received)} / ${_mb(total)} MB');
        },
      );
      if (!mounted) return;
      await _loadWithFeedback();
    } catch (error) {
      if (!mounted) return;
      await _refreshStatus();
      if (!mounted) return;
      setState(() {
        _progress = null;
        _status = 'İndirme başarısız: $error';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadExistingModel() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _loadWithFeedback();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _quickTest() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _testOutput = '';
      _status = 'Test çalışıyor…';
    });
    final watch = Stopwatch()..start();
    try {
      final loaded = await widget.service.ensureLoaded(manual: true);
      if (!loaded) {
        throw StateError('Model yüklü değil: ${widget.service.lastError}');
      }
      final text = await widget.service.generateText(
        'Merhaba! Kendini tek cümleyle tanıt.',
        maxTokens: 80,
      );
      watch.stop();
      final seconds = watch.elapsedMilliseconds / 1000;
      final approxTokens = (text.length / 3).round();
      if (text.isNotEmpty) {
        // Yükleme ve üretim çökmeden tamamlandı: otomatik kullanıma izin ver.
        await widget.service.markVerified();
      }
      if (!mounted) return;
      setState(() {
        _testOutput = text.isEmpty ? '(boş cevap)' : text;
        _status = text.isEmpty
            ? 'Test: model cevap üretmedi.'
            : 'Test tamam: ${seconds.toStringAsFixed(1)} sn, yaklaşık ${(approxTokens / (seconds <= 0 ? 1 : seconds)).toStringAsFixed(1)} token/sn.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _testOutput = '';
        _status = 'Test başarısız: $error';
      });
    } finally {
      await _refreshStatusKeepingMessage();
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Durum satırını ezmeden yalnızca düğme durumlarını tazeler.
  Future<void> _refreshStatusKeepingMessage() async {
    try {
      final available = await _storage.isModelAvailable();
      final loaded = await widget.service.isModelLoaded;
      if (!mounted) return;
      setState(() {
        _modelAvailable = available;
        _modelLoaded = loaded;
      });
    } catch (_) {
      // Düğme durumu tazelenemezse mevcut değerler korunur.
    }
  }

  Future<void> _deleteOtherModels() async {
    if (_busy) return;
    final freed = await _storage.deleteOtherModels();
    if (!mounted) return;
    setState(() {
      _status = freed > 0
          ? 'Diğer model dosyalarından ${_mb(freed)} MB yer açıldı.'
          : 'Silinecek başka model dosyası yok.';
    });
  }

  Future<void> _selectModel(String id) async {
    if (_busy || id == LocalModelConfig.selected.id) return;
    if (_modelLoaded) {
      setState(() => _status = 'Model değiştirmek için uygulamayı tamamen kapatıp yeniden açın, sonra seçin.');
      return;
    }
    await widget.service.selectModel(id);
    if (!mounted) return;
    setState(() => _testOutput = '');
    await _refreshStatus();
  }

  String _chipLabel(LocalModelSpec model) {
    final state = _states[model.id];
    if (state == null) return model.title;
    if (state.verified) return '${model.title}  ✓';
    if (state.crashCount > 0) return '${model.title}  ⚠${state.crashCount}';
    return model.title;
  }

  Future<void> _showCrashDetails() async {
    final trace = await const NativeDiagnostics().lastExitReasons();
    final guard = await widget.service.currentGuardState();
    final modelPath = await _storage.getModelPath();
    final gguf = await GgufInfo.describe(modelPath);
    final full = 'Model: ${LocalModelConfig.fileName}\n'
        'Dosya: $gguf\n'
        'Çökme sayısı: ${guard.crashCount}\n'
        'Son çöken işlem: ${guard.crashStage} (${guard.crashDetail})\n\n'
        '$trace';
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çökme ayrıntısı'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(child: SelectableText(full)),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: full));
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Panoya kopyala ve kapat'),
          ),
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Kapat')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repeatedCrash = _guard.crashCount >= LocalModelConfig.profiles.length;
    final statusColor = _modelLoaded
        ? Colors.greenAccent
        : _modelAvailable
            ? Colors.orangeAccent
            : Colors.white70;

    return Card(
      color: const Color(0xFF0A1722),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF123A57)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.memory, color: Colors.cyanAccent),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ARES Gömülü Yerel AI',
                    style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final model in LocalModelConfig.models)
                  ChoiceChip(
                    label: Text(_chipLabel(model)),
                    selected: model.id == LocalModelConfig.selected.id,
                    onSelected: _busy ? null : (_) => _selectModel(model.id),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(LocalModelConfig.selected.note, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 6),
            Text(LocalModelConfig.fileName, style: const TextStyle(color: Colors.white)),
            if (_fileSizeText.isNotEmpty)
              Text('Cihazdaki dosya: $_fileSizeText', style: const TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 4),
            Text(
              'Rolü: Dinleyici. Yazılı veya sesli komutunuzu anlar, netleştirir ve CEO\'ya iletir. '
              'İşin kendisini CEO ve ekip yapay zekâları (Ayarlar > API Anahtarları) yapar. '
              'İlk indirme için internet ve yaklaşık ${_mb(LocalModelConfig.approxSizeBytes)} MB boş alan gerekir; sonra cihaz üzerinde çalışır. '
              'Model bağlı olmasa da komutlarınız olduğu gibi CEO\'ya iletilir.',
              style: const TextStyle(color: Colors.white60, height: 1.4),
            ),
            const SizedBox(height: 12),
            Text(_status, style: TextStyle(color: statusColor, height: 1.3)),
            if (_guard.crashCount > 0) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A1512),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF8A3B2E)),
                ),
                child: Text(
                  'Önceki çalışmada yerel model uygulamayı çökertti '
                  '(${_guard.crashStage == 'load' ? 'model yüklenirken' : 'cevap üretirken'}; '
                  '${_guard.crashDetail}). Toplam çökme: ${_guard.crashCount}. '
                  'Otomatik kullanım kapatıldı; komutlarınız olduğu gibi CEO\'ya iletilir. '
                  '${repeatedCrash ? 'Aynı noktada tekrar tekrar çöküyor; ayarı küçültmek işe yaramıyor, yeniden denemek büyük olasılıkla yine çökertir. "Çökme ayrıntısını göster" ile bilgiyi kopyalayıp geliştiriciye gönderin.' : '"Güvenli modda yeniden dene" daha küçük ayarlarla tekrar dener.'}',
                  style: const TextStyle(color: Color(0xFFFFB27A), height: 1.35),
                ),
              ),
            ],
            if (_busy && _progress != null) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: _progress, color: Colors.cyanAccent, backgroundColor: Colors.white12),
              const SizedBox(height: 4),
              Text(
                '${((_progress ?? 0) * 100).toStringAsFixed(1)}%  ${_bytesText}',
                style: const TextStyle(color: Colors.white70),
              ),
            ] else if (_busy) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(color: Colors.cyanAccent),
            ],
            if (_testOutput.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF05111B),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF123A57)),
                ),
                child: SelectableText(_testOutput, style: const TextStyle(color: Colors.white, height: 1.35)),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _busy || _modelLoaded
                      ? null
                      : _modelAvailable
                          ? _loadExistingModel
                          : _downloadAndLoad,
                  icon: Icon(_modelAvailable ? Icons.play_arrow : Icons.download),
                  label: Text(
                    !_modelAvailable
                        ? 'İndir ve yükle'
                        : (repeatedCrash
                            ? 'Yine de dene (önerilmez)'
                            : (_guard.crashCount > 0 ? 'Güvenli modda yeniden dene' : 'Modeli yükle')),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _busy || !_modelAvailable ? null : _quickTest,
                  icon: const Icon(Icons.bolt),
                  label: const Text('Hızlı test'),
                ),
                if (_guard.crashCount > 0)
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _showCrashDetails,
                    icon: const Icon(Icons.bug_report_outlined),
                    label: const Text('Çökme ayrıntısını göster'),
                  ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _deleteOtherModels,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Diğer modelleri sil'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _refreshStatus,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Durumu yenile'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
