import 'dart:convert';
import 'dart:io';

/// GitHub listesinde bulunan bir ücretsiz sağlayıcı.
class FreeProviderEntry {
  const FreeProviderEntry({required this.name, this.url = ''});

  final String name;
  final String url;
}

/// Ücretsiz model ve sağlayıcı bulucu.
///
/// - OpenRouter'ın herkese açık model listesinden ücretsiz modelleri ayıklar.
/// - GitHub'daki "free-llm-api-resources" listesinden ücretsiz sağlayıcı adlarını okur.
/// Kaynaklar internetten çekilir; adres veya biçim değişirse hata mesajı gösterilir.
class FreeModelFinder {
  const FreeModelFinder();

  static const String openRouterModelsUrl = 'https://openrouter.ai/api/v1/models';
  static const String githubReadmeUrl =
      'https://raw.githubusercontent.com/cheahjs/free-llm-api-resources/main/README.md';

  Future<List<String>> openRouterFreeModels() async {
    final body = await _get(openRouterModelsUrl);
    return parseOpenRouterFree(body);
  }

  static const String huggingFaceModelsUrl =
      'https://huggingface.co/api/models?inference_provider=all&pipeline_tag=text-generation&sort=downloads&direction=-1&limit=100';

  /// HuggingFace'te en az bir sağlayıcıyla sunulan, en çok indirilen metin modelleri.
  Future<List<String>> huggingFaceModels() async {
    final body = await _get(huggingFaceModelsUrl);
    return parseHubModels(body);
  }

  Future<List<FreeProviderEntry>> githubFreeProviders() async {
    final body = await _get(githubReadmeUrl);
    return parseGithubReadme(body);
  }

  Future<String> _get(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'ARES/0.1 (Android)');
      final response = await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode} ($url)');
      }
      return await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 30));
    } finally {
      client.close(force: true);
    }
  }

  /// OpenRouter /models cevabından ücretsiz modelleri (":free" sonekli veya fiyatı 0) ayıklar.
  static List<String> parseOpenRouterFree(String body) {
    final decoded = jsonDecode(body);
    final data = decoded is Map ? decoded['data'] : null;
    if (data is! List) return <String>[];
    final result = <String>{};
    for (final item in data) {
      if (item is! Map) continue;
      final id = item['id'];
      if (id is! String || id.isEmpty) continue;
      final pricing = item['pricing'];
      final freeByPrice = pricing is Map && _isZero(pricing['prompt']) && _isZero(pricing['completion']);
      if (id.endsWith(':free') || freeByPrice) result.add(id);
    }
    final list = result.toList()..sort();
    return list;
  }

  /// HuggingFace Hub /api/models cevabından model kimliklerini okur (sıra korunur).
  static List<String> parseHubModels(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! List) return <String>[];
    final result = <String>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final id = item['id'] ?? item['modelId'];
      if (id is String && id.isNotEmpty && !result.contains(id)) result.add(id);
    }
    return result;
  }

  static bool _isZero(Object? value) {
    if (value == null) return false;
    final number = double.tryParse('$value');
    return number != null && number == 0;
  }

  /// README'de "Free Providers" bölümü altındaki sağlayıcı başlıklarını okur.
  static List<FreeProviderEntry> parseGithubReadme(String markdown) {
    final heading = RegExp(r'^(#{1,6})\s+(.*)$');
    final link = RegExp(r'\[([^\]]+)\]\((https?://[^)\s]+)\)');
    final entries = <FreeProviderEntry>[];
    final seen = <String>{};
    var sectionLevel = 0;

    for (final raw in markdown.split('\n')) {
      final line = raw.trim();
      final match = heading.firstMatch(line);
      if (match == null) continue;
      final level = match.group(1)!.length;
      final text = match.group(2)!.trim();

      if (sectionLevel == 0) {
        if (text.toLowerCase().contains('free providers')) sectionLevel = level;
        continue;
      }
      if (level <= sectionLevel) break; // Bölüm bitti.

      final linkMatch = link.firstMatch(text);
      final name = (linkMatch != null ? linkMatch.group(1)! : text).replaceAll(RegExp(r'[*_`]'), '').trim();
      final url = linkMatch != null ? linkMatch.group(2)! : '';
      if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
      entries.add(FreeProviderEntry(name: name, url: url));
    }
    return entries;
  }
}
