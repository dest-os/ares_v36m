import 'package:flutter_test/flutter_test.dart';

import '../../../lib/infrastructure/radar/free_model_finder.dart';

void main() {
  test('OpenRouter: :free sonekli ve fiyatı sıfır olan modeller ayıklanır', () {
    const body = '{"data":['
        '{"id":"vendor/model-a:free","pricing":{"prompt":"0","completion":"0"}},'
        '{"id":"vendor/model-b","pricing":{"prompt":"0.000001","completion":"0.000002"}},'
        '{"id":"vendor/model-c","pricing":{"prompt":"0","completion":"0"}},'
        '{"id":"openrouter/auto","pricing":{"prompt":"-1","completion":"-1"}}'
        ']}';
    expect(FreeModelFinder.parseOpenRouterFree(body), <String>['vendor/model-a:free', 'vendor/model-c']);
  });

  test('OpenRouter: beklenmeyen biçimde boş liste döner', () {
    expect(FreeModelFinder.parseOpenRouterFree('{"x":1}'), isEmpty);
  });

  test('GitHub README: Free Providers bölümündeki başlıklar okunur, sonrası okunmaz', () {
    const md = '# Başlık\n'
        '## Free Providers\n'
        '### [OpenRouter](https://openrouter.ai)\n'
        'Limits: ...\n'
        '### Groq\n'
        '### [Google AI Studio](https://aistudio.google.com)\n'
        '## Providers with trial credits\n'
        '### [Baseten](https://baseten.co)\n';
    final entries = FreeModelFinder.parseGithubReadme(md);
    expect(entries.map((e) => e.name).toList(), <String>['OpenRouter', 'Groq', 'Google AI Studio']);
    expect(entries.first.url, 'https://openrouter.ai');
    expect(entries[1].url, '');
  });

  test('HuggingFace Hub listesi: kimlikler sırayla ve tekrarsız okunur', () {
    const body = '[{"id":"org/model-a"},{"modelId":"org/model-b"},{"id":"org/model-a"},{"x":1}]';
    expect(FreeModelFinder.parseHubModels(body), <String>['org/model-a', 'org/model-b']);
    expect(FreeModelFinder.parseHubModels('{"a":1}'), isEmpty);
  });
}
