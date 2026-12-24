import 'dart:io';
import 'dart:typed_data';

/// GGUF model dosyasının başlığından mimari bilgisini okur (tanı amaçlı).
class GgufInfo {
  const GgufInfo._();

  /// Örn. "GGUF v3, mimari: qwen3". Okunamazsa nedenini yazar.
  static Future<String> describe(String path) async {
    RandomAccessFile? file;
    try {
      final handle = File(path);
      if (!await handle.exists()) return 'dosya yok';
      file = await handle.open();
      final bytes = Uint8List.fromList(await file.read(4096));
      if (bytes.length < 40) return 'dosya çok küçük';
      if (bytes[0] != 0x47 || bytes[1] != 0x47 || bytes[2] != 0x55 || bytes[3] != 0x46) {
        return 'GGUF imzası yok (dosya bozuk olabilir)';
      }
      final data = ByteData.sublistView(bytes);
      final version = data.getUint32(4, Endian.little);
      // Başlık: imza(4) + sürüm(4) + tensör sayısı(8) + anahtar sayısı(8) = 24 bayt.
      var offset = 24;
      final keyLength = data.getUint64(offset, Endian.little);
      offset += 8;
      if (keyLength > 256 || offset + keyLength + 12 > bytes.length) {
        return 'GGUF v$version (mimari okunamadı)';
      }
      final key = String.fromCharCodes(bytes.sublist(offset, offset + keyLength));
      offset += keyLength;
      final type = data.getUint32(offset, Endian.little);
      offset += 4;
      if (key != 'general.architecture' || type != 8) {
        return 'GGUF v$version (ilk anahtar: $key)';
      }
      final valueLength = data.getUint64(offset, Endian.little);
      offset += 8;
      if (valueLength > 64 || offset + valueLength > bytes.length) {
        return 'GGUF v$version (mimari okunamadı)';
      }
      final architecture = String.fromCharCodes(bytes.sublist(offset, offset + valueLength));
      return 'GGUF v$version, mimari: $architecture';
    } catch (error) {
      return 'okunamadı ($error)';
    } finally {
      await file?.close();
    }
  }
}
