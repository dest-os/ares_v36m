import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/office/provider_store.dart';
import '../../infrastructure/radar/free_model_finder.dart';

/// Ücretsiz model ve sağlayıcı bulucu: OpenRouter ücretsiz modelleri ve GitHub listesi.
class FreeModelFinderCard extends StatefulWidget {
  const FreeModelFinderCard({super.key, required this.providers});

  final ProviderStore providers;

  @override
  State<FreeModelFinderCard> createState() => _FreeModelFinderCardState();
}

class _FreeModelFinderCardState extends State<FreeModelFinderCard> {
  final FreeModelFinder _finder = const FreeModelFinder();
  bool _busy = false;
  String _message = '';

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _findOpenRouter() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = 'OpenRouter listesi alınıyor…';
    });
    try {
      final models = await _finder.openRouterFreeModels();
      if (!mounted) return;
      setState(() => _message = models.isEmpty
          ? 'Ücretsiz model bulunamadı (liste boş veya biçim değişmiş olabilir).'
          : '${models.length} ücretsiz model bulundu.');
      if (models.isNotEmpty) {
        await _showModels(
          models,
          providerId: 'openrouter',
          title: 'OpenRouter ücretsiz modelleri',
          hint: 'OpenRouter için API anahtarı gerekir (ücretsiz hesapla alınır).',
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _message = 'OpenRouter listesi alınamadı: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _findHuggingFace() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = 'HuggingFace listesi alınıyor…';
    });
    try {
      final models = await _finder.huggingFaceModels();
      if (!mounted) return;
      setState(() => _message = models.isEmpty
          ? 'HuggingFace listesi boş döndü (adres veya biçim değişmiş olabilir).'
          : '${models.length} model bulundu.');
      if (models.isNotEmpty) {
        await _showModels(
          models,
          providerId: 'huggingface',
          title: 'HuggingFace modelleri',
          hint: 'Liste, en az bir sağlayıcıyla sunulan en çok indirilen metin modelleridir. '
              'Ücretsiz kredi sınırlıdır; bazı modeller için sağlayıcı ücreti çıkabilir.',
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _message = 'HuggingFace listesi alınamadı: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showModels(
    List<String> models, {
    required String providerId,
    required String title,
    required String hint,
  }) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 560,
          height: 420,
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Bir modele dokunursanız sağlayıcının modeli o olur. $hint'),
              ),
              for (final model in models)
                ListTile(
                  dense: true,
                  title: Text(model),
                  onTap: () => Navigator.of(ctx).pop(model),
                ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Kapat'))],
      ),
    );
    if (chosen == null) return;
    final provider = widget.providers.byId(providerId);
    if (provider == null) {
      _notice('Katalogda $providerId bulunamadı.');
      return;
    }
    await widget.providers.upsert(
      provider.copyWith(model: chosen, enabled: provider.hasKey ? true : provider.enabled),
    );
    _notice(provider.hasKey
        ? '${provider.name} modeli: $chosen (etkinleştirildi).'
        : '${provider.name} modeli: $chosen. Çalışması için API Anahtarları bölümünden anahtarı girin.');
  }

  Future<void> _findGithub() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = 'GitHub listesi alınıyor…';
    });
    try {
      final entries = await _finder.githubFreeProviders();
      if (!mounted) return;
      setState(() => _message = entries.isEmpty
          ? 'Listede sağlayıcı okunamadı (sayfa biçimi değişmiş olabilir).'
          : '${entries.length} ücretsiz sağlayıcı okundu.');
      if (entries.isNotEmpty) await _showEntries(entries);
    } catch (error) {
      if (!mounted) return;
      setState(() => _message = 'GitHub listesi alınamadı: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _inCatalog(FreeProviderEntry entry) {
    final name = entry.name.toLowerCase();
    for (final p in widget.providers.ordered) {
      final catalogName = p.name.toLowerCase();
      if (catalogName.isEmpty) continue;
      if (name.contains(catalogName) || catalogName.contains(name)) return true;
    }
    return false;
  }

  Future<void> _showEntries(List<FreeProviderEntry> entries) async {
    final text = entries
        .map((e) => '${e.name}${e.url.isEmpty ? '' : ' — ${e.url}'}${_inCatalog(e) ? '  [katalogda]' : ''}')
        .join('\n');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('GitHub: ücretsiz AI sağlayıcıları'),
        content: SizedBox(
          width: 560,
          height: 420,
          child: SingleChildScrollView(
            child: SelectableText(
              'Kaynak: cheahjs/free-llm-api-resources (GitHub). Sınırlar ve koşullar sağlayıcıdan sağlayıcıya '
              'değişir; sitesinden kontrol edin. Bu liste yalnızca bilgidir, hiçbir şey eklenmez.\n\n$text',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Kopyala ve kapat'),
          ),
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Kapat')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                Icon(Icons.travel_explore, color: Colors.cyanAccent),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ücretsiz Model Bulucu',
                    style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'OpenRouter\'ın herkese açık listesinden ücretsiz modelleri bulur; GitHub\'daki ücretsiz '
              'AI listesinden sağlayıcı adlarını getirir. İnternet gerekir; hiçbir şey sizin seçiminiz olmadan eklenmez.',
              style: TextStyle(color: Colors.white60, height: 1.4),
            ),
            if (_message.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(_message, style: const TextStyle(color: Colors.orangeAccent, height: 1.3)),
            ],
            if (_busy) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(color: Colors.cyanAccent),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _busy ? null : _findOpenRouter,
                  icon: const Icon(Icons.search),
                  label: const Text('OpenRouter ücretsiz modeller'),
                ),
                FilledButton.tonalIcon(
                  onPressed: _busy ? null : _findHuggingFace,
                  icon: const Icon(Icons.hub_outlined),
                  label: const Text('HuggingFace modelleri'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _findGithub,
                  icon: const Icon(Icons.public),
                  label: const Text('GitHub ücretsiz AI listesi'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
