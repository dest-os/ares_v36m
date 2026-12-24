import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'local_model_config.dart';

/// Bir modelin koruyucu durumu.
class LocalModelGuardState {
  const LocalModelGuardState({
    this.modelId = '',
    this.crashed = false,
    this.crashStage = '',
    this.crashDetail = '',
    this.crashCount = 0,
    this.verified = false,
    this.disabled = false,
  });

  final String modelId;

  /// Bu açılışta, önceki çalışmada yarım kalmış (çökmüş) bir model işlemi bulundu.
  final bool crashed;

  /// Çöken işlem: load (yükleme) veya generate (üretim).
  final String crashStage;
  final String crashDetail;

  /// Bu modelin toplam çökme sayısı; güvenli profil seçiminde kullanılır.
  final int crashCount;

  /// Yükleme ve hızlı test başarıyla tamamlandı; otomatik kullanıma izin verilir.
  final bool verified;

  /// Çökme nedeniyle otomatik kullanım kapatıldı.
  final bool disabled;
}

/// Native (llama.cpp) çökmelerini fark eder ve çökme döngüsünü engeller.
///
/// Riskli native işlemden önce dosyaya "açık işlem" yazılır, işlem bitince silinir.
/// Uygulama işlem sırasında çökerse işaret dosyada kalır; bir sonraki açılışta
/// bu işaret çökme olarak yorumlanır ve o model otomatik kullanımdan çıkarılır.
/// Kayıtlar model başına tutulur ve seçili model dosyada saklanır.
class LocalModelGuard {
  LocalModelGuard({Directory? directory}) : _directory = directory;

  /// Kayıt dönemi. Dönem değişince eski çökme kayıtları silinir (V36e: önceki çökmeler
  /// modelden değil, derleme ayarındaki kod küçültmeden kaynaklanıyordu).
  static const int _epoch = 2;

  final Directory? _directory;
  Map<String, dynamic> _data = <String, dynamic>{};
  bool _loaded = false;

  Future<File> _file() async {
    final base = _directory ?? await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/ares');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/local_model_guard.json');
  }

  Future<void> _read() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = await _file();
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map) _data = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      _data = <String, dynamic>{};
    }
    _migrateOldFormat();
    if (_data['epoch'] != _epoch) {
      _data = <String, dynamic>{
        'selected': LocalModelConfig.models.first.id,
        'epoch': _epoch,
      };
      await _write();
    }
  }

  /// Eski (tek modelli) kayıt biçimini ilk modele taşır.
  void _migrateOldFormat() {
    if (_data.containsKey('models')) return;
    final hasOld = _data.containsKey('crashCount') || _data.containsKey('verified') || _data.containsKey('disabled');
    if (!hasOld) return;
    final entry = <String, dynamic>{
      'crashCount': _data['crashCount'],
      'crashStage': _data['crashStage'],
      'crashDetail': _data['crashDetail'],
      'verified': _data['verified'],
      'disabled': _data['disabled'],
    };
    for (final key in <String>['crashCount', 'crashStage', 'crashDetail', 'verified', 'disabled']) {
      _data.remove(key);
    }
    _data['models'] = <String, dynamic>{LocalModelConfig.models.first.id: entry};
  }

  Future<void> _write() async {
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode(_data), flush: true);
    } catch (_) {
      // Koruyucu yazılamazsa uygulama yine de çalışmaya devam eder.
    }
  }

  Map<String, dynamic> _models() {
    final raw = _data['models'];
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  Map<String, dynamic> _entry(String id) {
    final raw = _models()[id];
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  void _setEntry(String id, Map<String, dynamic> entry) {
    final models = _models();
    models[id] = entry;
    _data['models'] = models;
  }

  String _selectedId() {
    final raw = _data['selected'];
    if (raw is String && LocalModelConfig.models.any((m) => m.id == raw)) return raw;
    return LocalModelConfig.models.first.id;
  }

  LocalModelGuardState _stateFor(String id, {bool crashed = false}) {
    final e = _entry(id);
    return LocalModelGuardState(
      modelId: id,
      crashed: crashed,
      crashStage: e['crashStage'] is String ? e['crashStage'] as String : '',
      crashDetail: e['crashDetail'] is String ? e['crashDetail'] as String : '',
      crashCount: e['crashCount'] is int ? e['crashCount'] as int : 0,
      verified: e['verified'] == true,
      disabled: e['disabled'] == true,
    );
  }

  /// Açılışta bir kez çağrılır: yarım kalmış işlem varsa çökme olarak kaydeder
  /// ve kayıtlı model seçimini yapılandırmaya uygular.
  Future<LocalModelGuardState> initialize() async {
    await _read();
    LocalModelConfig.select(_selectedId());
    final open = _data['openStage'];
    if (open is String && open.isNotEmpty) {
      final modelRaw = _data['openModel'];
      final id = modelRaw is String && modelRaw.isNotEmpty ? modelRaw : _selectedId();
      final entry = _entry(id);
      final count = entry['crashCount'] is int ? entry['crashCount'] as int : 0;
      entry['crashCount'] = count + 1;
      entry['crashStage'] = open;
      entry['crashDetail'] = _data['openDetail'] is String ? _data['openDetail'] as String : '';
      entry['disabled'] = true;
      entry['verified'] = false;
      _setEntry(id, entry);
      _data['openStage'] = '';
      _data['openDetail'] = '';
      _data['openModel'] = '';
      await _write();
      return _stateFor(id, crashed: true);
    }
    return _stateFor(_selectedId());
  }

  /// Seçili modelin durumu.
  Future<LocalModelGuardState> current() async {
    await _read();
    return _stateFor(_selectedId());
  }

  /// Tüm modellerin durumu (kimliğe göre).
  Future<Map<String, LocalModelGuardState>> statesById() async {
    await _read();
    return <String, LocalModelGuardState>{
      for (final model in LocalModelConfig.models) model.id: _stateFor(model.id),
    };
  }

  /// Modeli seçer ve yapılandırmaya uygular.
  Future<void> select(String id) async {
    await _read();
    if (!LocalModelConfig.models.any((m) => m.id == id)) return;
    _data['selected'] = id;
    LocalModelConfig.select(id);
    await _write();
  }

  /// Riskli native işlemden hemen önce çağrılır (seçili model için).
  Future<void> begin(String stage, String detail) async {
    await _read();
    _data['openStage'] = stage;
    _data['openDetail'] = detail;
    _data['openModel'] = _selectedId();
    await _write();
  }

  /// Native işlem sorunsuz bittiğinde (veya Dart hatasıyla döndüğünde) çağrılır.
  Future<void> end() async {
    await _read();
    _data['openStage'] = '';
    _data['openDetail'] = '';
    _data['openModel'] = '';
    await _write();
  }

  /// Yükleme ve hızlı test başarılı: seçili modelin otomatik kullanımına izin verir.
  Future<void> markVerified() async {
    await _read();
    final id = _selectedId();
    final entry = _entry(id);
    entry['verified'] = true;
    entry['disabled'] = false;
    _setEntry(id, entry);
    await _write();
  }

  /// Kullanıcı elle "yeniden dene" dediğinde otomatik kullanım kilidini açar.
  /// Çökme sayısı korunur; böylece bir sonraki deneme daha güvenli profille yapılır.
  Future<void> allowRetry() async {
    await _read();
    final id = _selectedId();
    final entry = _entry(id);
    entry['disabled'] = false;
    _setEntry(id, entry);
    await _write();
  }

  /// Tüm kayıtları siler (model seçimi korunur).
  Future<void> reset() async {
    await _read();
    final selected = _selectedId();
    _data = <String, dynamic>{'selected': selected};
    await _write();
  }
}
