import 'package:flutter_test/flutter_test.dart';

import '../../../lib/application/office/provider_catalog_seed.dart';

void main() {
  test('HuggingFace sohbet sağlayıcısıdır ve OpenAI uyumlu adresi vardır', () {
    final hf = seedProviders().firstWhere((p) => p.id == 'huggingface');
    expect(hf.chat, isTrue);
    expect(hf.baseUrl, 'https://router.huggingface.co/v1');
    expect(hf.needsKey, isTrue);
  });

  test('NVIDIA NIM sohbet sağlayıcısıdır ve OpenAI uyumlu adresi vardır', () {
    final nvidia = seedProviders().firstWhere((p) => p.id == 'nvidia');
    expect(nvidia.chat, isTrue);
    expect(nvidia.baseUrl, 'https://integrate.api.nvidia.com/v1');
    expect(nvidia.model, isNotEmpty);
  });

  test('HuggingFace site adresi API adresine çevrilir, diğerleri korunur', () {
    expect(normalizeHuggingFaceUrl('https://huggingface.co'), huggingFaceRouterUrl);
    expect(normalizeHuggingFaceUrl(''), huggingFaceRouterUrl);
    expect(normalizeHuggingFaceUrl('https://www.huggingface.co/'), huggingFaceRouterUrl);
    expect(normalizeHuggingFaceUrl('https://router.huggingface.co/v1'), 'https://router.huggingface.co/v1');
    expect(normalizeHuggingFaceUrl('http://localhost:8080/v1'), 'http://localhost:8080/v1');
  });
}
