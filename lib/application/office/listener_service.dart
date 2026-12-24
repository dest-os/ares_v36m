import '../../core/result/ares_result.dart';
import '../../domain/ai/ai_response.dart';
import '../archive/archive_similarity.dart';

/// Dinleyici'nin komut hakkındaki özeti.
class ListenerBrief {
  const ListenerBrief({
    required this.original,
    required this.understood,
    required this.usedModel,
    this.note = '',
  });

  /// Kullanıcının yazdığı veya söylediği komut (değiştirilmeden saklanır).
  final String original;

  /// Dinleyici'nin netleştirdiği komut (model kullanılmadıysa [original] ile aynı).
  final String understood;

  /// Yerel model komutu işledi mi.
  final bool usedModel;

  /// Modelin kullanılamama nedeni vb. kısa not.
  final String note;

  /// Dinleyici komutu anlamlı biçimde yeniden ifade etti mi.
  bool get changed => usedModel && understood.trim() != original.trim();
}

/// Dinleyici: yazılı veya sesli komutu alır, (yerel model hazırsa) netleştirir ve
/// CEO'ya iletilmek üzere hazırlar. İşin kendisini yapmaz, cevap vermez.
///
/// Küçük model yanılabilir; bu yüzden çıktısı sıkı denetlenir. Güvenilir değilse
/// veya model hazır değilse komut AYNEN iletilir. Orijinal komut her zaman korunur.
class ListenerService {
  ListenerService({required this.ask});

  /// Gömülü yerel modele soru gönderir.
  final Future<AresResult<AiResponse>> Function(String instruction) ask;

  /// Bu uzunluğun üstündeki komutlar yeniden ifade edilmez (küçük bağlam).
  static const int maxCommandChars = 400;

  Future<ListenerBrief> listen(String text) async {
    final original = text.trim();
    if (original.isEmpty) {
      return ListenerBrief(original: original, understood: original, usedModel: false);
    }
    if (original.length > maxCommandChars) {
      return ListenerBrief(
        original: original,
        understood: original,
        usedModel: false,
        note: 'Uzun komut olduğu gibi iletildi.',
      );
    }

    AresResult<AiResponse> result;
    try {
      result = await ask(_instruction(original));
    } catch (error) {
      result = AresFailure<AiResponse>('$error');
    }

    if (result is AresSuccess<AiResponse>) {
      final cleaned = sanitize(result.value.text);
      if (isFaithful(original, cleaned)) {
        return ListenerBrief(original: original, understood: cleaned, usedModel: true);
      }
      return ListenerBrief(
        original: original,
        understood: original,
        usedModel: false,
        note: 'Yerel Dinleyici özeti güvenilir bulunmadı; komut olduğu gibi iletildi.',
      );
    }
    return ListenerBrief(
      original: original,
      understood: original,
      usedModel: false,
      note: 'Yerel Dinleyici hazır değil; komut olduğu gibi iletildi.',
    );
  }

  String _instruction(String original) {
    return 'Aşağıdaki komutu CEO\'ya iletmek için tek cümleye çevir. '
        'Yazım ve konuşma tanıma hatalarını düzelt. Anlamı değiştirme, bilgi ekleme, cevap verme.\n'
        'KOMUT: $original\n'
        'DÜZELTİLMİŞ KOMUT:';
  }

  /// Model çıktısından ilk anlamlı satırı alır, etiket ve tırnakları temizler.
  static String sanitize(String raw) {
    final lines = raw.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return '';
    var text = lines.first.trim();
    text = text.replaceFirst(RegExp(r'^(düzeltilmiş komut|komut)\s*:\s*', caseSensitive: false), '');
    text = text.replaceAll(RegExp(r'''^["“']+|["”']+$'''), '');
    return text.trim();
  }

  /// Çıktı orijinal komuta sadık mı? (Küçük modelin uydurmasına karşı koruma.)
  static bool isFaithful(String original, String output) {
    if (output.isEmpty) return false;
    if (output.length > original.length * 2 + 40) return false;
    final a = ArchiveSimilarity.stems(original);
    final b = ArchiveSimilarity.stems(output);
    if (a.length < 2) return output.length <= original.length + 20;
    final shared = a.where(b.contains).length;
    return shared / a.length >= 0.5;
  }
}
