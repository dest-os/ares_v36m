import '../../domain/office/ai_provider.dart';

/// Uygulama ilk açıldığındaki başlangıç kataloğu.
List<AiProviderConfig> seedProviders() {
  return <AiProviderConfig>[
    AiProviderConfig(
      id: 'ares_embedded_local',
      name: 'ARES Yerel AI (llama.cpp)',
      vendor: 'Yerel GGUF / llama.cpp',
      category: ProviderCategory.local,
      capabilities: 'Dinleyici: komutu anlar, CEO\'ya iletir (çevrimdışı)',
      baseUrl: 'embedded://ares',
      model: 'Qwen3-0.6B-Q4_0.gguf',
      siteUrl: 'https://huggingface.co/ggml-org/Qwen3-0.6B-GGUF',
      needsKey: false,
      enabled: true,
    ),
    AiProviderConfig(
      id: 'ares-core',
      name: 'ARES Çekirdek (Ollama)',
      vendor: 'Açık kaynak / Yerel',
      category: ProviderCategory.local,
      capabilities: 'Metin, Kod',
      baseUrl: 'http://localhost:11434',
      model: 'qwen3:4b',
      siteUrl: 'https://ollama.com',
      needsKey: false,
      enabled: true,
    ),
    AiProviderConfig(
      id: 'lmstudio',
      name: 'LM Studio',
      vendor: 'Yerel sunucu',
      category: ProviderCategory.local,
      capabilities: 'Metin, Kod',
      baseUrl: 'http://localhost:1234/v1',
      siteUrl: 'https://lmstudio.ai',
      needsKey: false,
    ),
    AiProviderConfig(
      id: 'groq',
      name: 'Groq',
      vendor: 'Groq',
      category: ProviderCategory.limitedFree,
      capabilities: 'Metin, Kod (hızlı çıkarım)',
      baseUrl: 'https://api.groq.com/openai/v1',
      siteUrl: 'https://console.groq.com',
    ),
    AiProviderConfig(
      id: 'openrouter',
      name: 'OpenRouter',
      vendor: 'OpenRouter',
      category: ProviderCategory.limitedFree,
      capabilities: 'Metin, Kod (çok sayıda model)',
      baseUrl: 'https://openrouter.ai/api/v1',
      siteUrl: 'https://openrouter.ai',
    ),
    AiProviderConfig(
      id: 'gemini',
      name: 'Google Gemini',
      vendor: 'Google',
      category: ProviderCategory.limitedFree,
      capabilities: 'Metin, Görsel, Kod',
      baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions',
      siteUrl: 'https://aistudio.google.com',
    ),
    AiProviderConfig(
      id: 'openai',
      name: 'OpenAI',
      vendor: 'OpenAI',
      category: ProviderCategory.paid,
      capabilities: 'Metin, Görsel, Kod',
      baseUrl: 'https://api.openai.com/v1',
      siteUrl: 'https://platform.openai.com',
    ),
    AiProviderConfig(
      id: 'anthropic',
      name: 'Anthropic Claude',
      vendor: 'Anthropic',
      category: ProviderCategory.paid,
      capabilities: 'Metin, Görsel, Kod',
      siteUrl: 'https://console.anthropic.com',
      chat: false,
    ),
    AiProviderConfig(
      id: 'huggingface',
      name: 'HuggingFace',
      vendor: 'Hugging Face',
      category: ProviderCategory.limitedFree,
      capabilities: 'Metin, Kod (Inference Providers, OpenAI uyumlu)',
      baseUrl: 'https://router.huggingface.co/v1',
      siteUrl: 'https://huggingface.co/settings/tokens',
    ),
    AiProviderConfig(
      id: 'nvidia',
      name: 'NVIDIA NIM',
      vendor: 'NVIDIA',
      category: ProviderCategory.limitedFree,
      capabilities: 'Metin, Kod (build.nvidia.com, OpenAI uyumlu)',
      baseUrl: 'https://integrate.api.nvidia.com/v1',
      model: 'meta/llama-3.1-8b-instruct',
      siteUrl: 'https://build.nvidia.com',
    ),
    AiProviderConfig(
      id: 'perplexity',
      name: 'Perplexity',
      vendor: 'Perplexity',
      category: ProviderCategory.other,
      capabilities: 'Web araştırması',
      baseUrl: 'https://api.perplexity.ai/chat/completions',
      siteUrl: 'https://www.perplexity.ai',
    ),
    AiProviderConfig(
      id: 'dalle',
      name: 'DALL-E 3',
      vendor: 'OpenAI',
      category: ProviderCategory.tool,
      capabilities: 'Görsel üretim',
      siteUrl: 'https://platform.openai.com',
      chat: false,
    ),
    AiProviderConfig(
      id: 'elevenlabs',
      name: 'ElevenLabs',
      vendor: 'ElevenLabs',
      category: ProviderCategory.tool,
      capabilities: 'Ses üretim',
      siteUrl: 'https://elevenlabs.io',
      chat: false,
    ),
    AiProviderConfig(
      id: 'tavily',
      name: 'Tavily',
      vendor: 'Tavily',
      category: ProviderCategory.tool,
      capabilities: 'Web arama',
      siteUrl: 'https://tavily.com',
      chat: false,
    ),
  ];
}

/// AI Radar'ın kullanıcıya önerebileceği sağlayıcılar.
List<AiProviderConfig> curatedSuggestions() {
  return <AiProviderConfig>[
    AiProviderConfig(
      id: 'mistral',
      name: 'Mistral AI',
      vendor: 'Mistral',
      category: ProviderCategory.limitedFree,
      capabilities: 'Metin, Kod',
      baseUrl: 'https://api.mistral.ai/v1',
      siteUrl: 'https://console.mistral.ai',
    ),
    AiProviderConfig(
      id: 'together',
      name: 'Together AI',
      vendor: 'Together',
      category: ProviderCategory.paid,
      capabilities: 'Metin, Kod (açık kaynak modeller)',
      baseUrl: 'https://api.together.xyz/v1',
      siteUrl: 'https://api.together.ai',
    ),
    AiProviderConfig(
      id: 'deepseek',
      name: 'DeepSeek',
      vendor: 'DeepSeek',
      category: ProviderCategory.paid,
      capabilities: 'Metin, Kod',
      baseUrl: 'https://api.deepseek.com',
      siteUrl: 'https://platform.deepseek.com',
    ),
    AiProviderConfig(
      id: 'cerebras',
      name: 'Cerebras',
      vendor: 'Cerebras',
      category: ProviderCategory.limitedFree,
      capabilities: 'Metin, Kod (hızlı çıkarım)',
      baseUrl: 'https://api.cerebras.ai/v1',
      siteUrl: 'https://cloud.cerebras.ai',
    ),
    AiProviderConfig(
      id: 'fireworks',
      name: 'Fireworks AI',
      vendor: 'Fireworks',
      category: ProviderCategory.paid,
      capabilities: 'Metin, Kod',
      baseUrl: 'https://api.fireworks.ai/inference/v1',
      siteUrl: 'https://fireworks.ai',
    ),
    AiProviderConfig(
      id: 'xai',
      name: 'xAI Grok',
      vendor: 'xAI',
      category: ProviderCategory.paid,
      capabilities: 'Metin, Kod',
      baseUrl: 'https://api.x.ai/v1',
      siteUrl: 'https://console.x.ai',
    ),
  ];
}

/// HuggingFace'in OpenAI uyumlu Inference Providers adresi.
const String huggingFaceRouterUrl = 'https://router.huggingface.co/v1';

/// Kullanıcı HuggingFace için site adresini (https://huggingface.co) girmişse veya adres boşsa
/// API adresine çevirir; başka (ör. router.huggingface.co) adresleri olduğu gibi bırakır.
String normalizeHuggingFaceUrl(String url) {
  final value = url.trim();
  if (value.isEmpty) return huggingFaceRouterUrl;
  final host = Uri.tryParse(value)?.host.toLowerCase() ?? '';
  if (host == 'huggingface.co' || host == 'www.huggingface.co') return huggingFaceRouterUrl;
  return value;
}
