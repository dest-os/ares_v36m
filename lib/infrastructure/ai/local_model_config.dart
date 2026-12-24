/// Seçilebilir bir yerel model.
class LocalModelSpec {
  const LocalModelSpec({
    required this.id,
    required this.title,
    required this.fileName,
    required this.downloadUrl,
    required this.approxSizeBytes,
    required this.usesThinkTags,
    required this.note,
  });

  final String id;
  final String title;
  final String fileName;
  final String downloadUrl;

  /// Yaklaşık dosya boyutu (bayt); yalnızca sunucu boyut bildirmezse ilerleme için kullanılır.
  final int approxSizeBytes;

  /// Qwen3 gibi "düşünme" etiketi kullanan model mi (komuta boş düşünme bloğu eklenir).
  final bool usesThinkTags;

  final String note;
}

/// ARES yerel yapay zekâ (Dinleyici) yapılandırması.
class LocalModelConfig {
  LocalModelConfig._();

  /// Denenebilecek modeller. İlki varsayılandır.
  static const List<LocalModelSpec> models = <LocalModelSpec>[
    LocalModelSpec(
      id: 'qwen3-0.6b-q4_0',
      title: 'Qwen3-0.6B Q4_0',
      fileName: 'Qwen3-0.6B-Q4_0.gguf',
      downloadUrl: 'https://huggingface.co/ggml-org/Qwen3-0.6B-GGUF/resolve/main/Qwen3-0.6B-Q4_0.gguf',
      approxSizeBytes: 429000000,
      usesThinkTags: true,
      note: 'Türkçe için en iyi seçenek; yeni mimari (qwen3).',
    ),
    LocalModelSpec(
      id: 'qwen2.5-0.5b-q4_0',
      title: 'Qwen2.5-0.5B Q4_0',
      fileName: 'qwen2.5-0.5b-instruct-q4_0.gguf',
      downloadUrl:
          'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_0.gguf',
      approxSizeBytes: 352000000,
      usesThinkTags: false,
      note: 'Eski ve yaygın mimari (qwen2), aynı sıkıştırma. Qwen3 çökerse önce bunu deneyin.',
    ),
    LocalModelSpec(
      id: 'qwen2.5-0.5b-q8_0',
      title: 'Qwen2.5-0.5B Q8_0',
      fileName: 'qwen2.5-0.5b-instruct-q8_0.gguf',
      downloadUrl:
          'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q8_0.gguf',
      approxSizeBytes: 531000000,
      usesThinkTags: false,
      note: 'Aynı model, farklı sıkıştırma (Q8_0). Q4_0 çöküyorsa deneyin.',
    ),
    LocalModelSpec(
      id: 'smollm2-360m-q8_0',
      title: 'SmolLM2-360M Q8_0',
      fileName: 'smollm2-360m-instruct-q8_0.gguf',
      downloadUrl:
          'https://huggingface.co/HuggingFaceTB/SmolLM2-360M-Instruct-GGUF/resolve/main/smollm2-360m-instruct-q8_0.gguf',
      approxSizeBytes: 386000000,
      usesThinkTags: false,
      note: 'En uyumlu mimari (llama); Türkçesi zayıf, yedek seçenek.',
    ),
  ];

  static LocalModelSpec _selected = models.first;

  /// Şu an seçili model.
  static LocalModelSpec get selected => _selected;

  /// Kimliğe göre modeli seçer (bilinmeyen kimlikte değişiklik yapmaz).
  static void select(String id) {
    for (final model in models) {
      if (model.id == id) {
        _selected = model;
        return;
      }
    }
  }

  static String get fileName => _selected.fileName;
  static String get downloadUrl => _selected.downloadUrl;
  static int get approxSizeBytes => _selected.approxSizeBytes;

  /// Kesin dosya boyutu doğrulaması (0 = kapalı). İndirici bunun yerine
  /// HTTP içerik uzunluğunu ve GGUF imzasını denetler.
  static const int expectedSizeBytes = 0;

  /// Varsayılan bağlam boyutu. Yerel model yalnızca Dinleyici olduğu için
  /// (kısa komutlar) küçük bağlam yeterlidir; bellek yükü düşük kalır.
  static const int contextSize = 512;

  /// Yükleme profilleri: önce ilki denenir; bir native çökme kaydedilirse
  /// sonraki denemeler daha güvenli (küçük) profille yapılır.
  static const List<LocalLoadProfile> profiles = <LocalLoadProfile>[
    LocalLoadProfile(contextSize: 512, threads: 2),
    LocalLoadProfile(contextSize: 256, threads: 1),
  ];

  /// Metin üretim ayarları (Dinleyici kısa cevap üretir).
  static const int maxTokens = 96;
  static const double temperature = 0.2;

  /// Tek bir üretimde olay (token) arası en uzun bekleme.
  static const Duration tokenTimeout = Duration(seconds: 90);
}

/// Model yükleme profili.
class LocalLoadProfile {
  const LocalLoadProfile({required this.contextSize, required this.threads});

  final int contextSize;
  final int threads;
}
