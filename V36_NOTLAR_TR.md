# DEST-OS ARES V36 — Kimlik, çökme koruması ve Dinleyici rolü

## 1) Launcher uygulamasının üzerine yazma sorunu
Neden: Bu uygulama da launcher ile aynı uygulama kimliğini (com.destos.ares) kullanıyordu; Android bunu aynı uygulamanın güncellemesi sanıyordu.
Çözüm:
- Uygulama kimliği `com.destos.ares.ofis` oldu, ad "ARES Ofis" oldu. Launcher (com.destos.ares) artık ayrı kalır ve silinmesi gerekmez.
- Sabit imza anahtarı eklendi (android/app/ares-ofis.keystore). Her derleme aynı anahtarla imzalanır; yeni APK'yı eskisinin üstüne
  kurunca veriler (indirilen yerel model dahil) silinmez. Not: bu anahtar depoda durur; yalnızca kişisel kullanım içindir.
- İlk kurulumda eski "ARES Ofis" sürümü (launcher kimliğiyle kurulmuş olan) varsa bir kez kaldırın; launcher'a dokunmayın.

## 2) Açılışta çökme döngüsü
Neden: V35 modeli her açılışta otomatik yüklüyordu. Yükleme native katmanda (llama.cpp) çökünce uygulama her açılışta kapanıyordu.
Çözüm (LocalModelGuard):
- Açılışta native motora hiç dokunulmaz (motor ilk kullanımda oluşturulur).
- Her riskli native işlem (yükleme/üretim) dosyaya işaretlenir. Uygulama o sırada çökerse bir sonraki açılışta fark edilir:
  model otomatik kullanımdan çıkarılır, ana ekranda bildirim çıkar, uygulama normal açılır.
- Model yalnızca "Hızlı test" başarıyla bitince "doğrulanmış" sayılır; ancak o zaman açılışta otomatik yüklenir.
- Çökme sonrası "Güvenli modda yeniden dene" daha küçük ayarlarla (bağlam 512 → 256, iş parçacığı 2 → 1) dener.
- Ayarlar > Genel AI Ayarları kartı son çökmenin nerede olduğunu (yükleme/üretim, ayarlar) gösterir.

## 3) Yerel model = yalnızca Dinleyici
- Komutu (yazılı veya sesli) alır, yazım/konuşma tanıma hatalarını düzeltip netleştirir, CEO'ya iletir. İşi yapmaz, cevap vermez.
- Küçük model yanılabileceği için çıktısı denetlenir (orijinal komutla kelime örtüşmesi, uzunluk). Güvenilmezse veya model hazır değilse
  komut AYNEN iletilir; orijinal komut her zaman korunur.
- Sohbette Dinleyici "Komutu şöyle anladım: … CEO'ya iletiyorum." mesajı gösterir.
- CEO, ekipler, kod ve içerik üretimi gömülü modeli KULLANMAZ; Ayarlar > API Anahtarları'ndaki sağlayıcıları (veya Ollama) kullanır.
  Bunlardan hiçbiri bağlı değilse komut alınır ama iş yapılamaz; ekranda ne yapılacağı yazar.
- Yerel model Model Sıralaması listesinden çıkarıldı (yalnızca işi yapan yapay zekâlar sıralanır).
- Bağlam 512, cevap en fazla 96 token: Dinleyici için yeterli, bellek yükü çok düşük.

## 4) Sesli komut (bu pakette var)
- Sohbetteki mikrofon düğmesi: dokunun, konuşun; konuşma Türkçe yazıya çevrilir, susunca komut otomatik gönderilir.
  Dinlerken düğme kırmızı yanar, yazı kutusunda "Dinliyorum… konuşun" görünür. Tekrar dokunursanız dinleme durur.
- Ana ekranda İletişim > "Sesli Komut": sohbeti açar ve hemen dinlemeye başlar.
- İletişim > "Sürekli Dinleme": her cevaptan sonra otomatik yeniden dinler (3 sessiz denemeden sonra durur); mikrofona dokununca kapanır.
- İlk kullanımda mikrofon izni istenir. Tanıma cihazın konuşma servisiyle (çoğu cihazda Google) yapılır; internet gerekebilir.
- Yeni eklenti: speech_to_text. Derleme bu eklenti yüzünden hata verirse "V36 (sessiz)" paketini kullanın.

## Henüz yok
- Dinleyici'nin sesli cevap vermesi (metni seslendirme).
- Dosya seçici ile belge/görsel paylaşımı.

## V36b düzeltmesi
V36'da ProviderStore içinde `workers` özelliği eksikti (derleme hatası: "The getter 'workers' isn't defined for the type 'ProviderStore'"). Eklendi; ses ve sessiz paketlerin ikisinde de düzeltildi.

## V36c: Yerel model yüklenirken çökme tanısı
Gözlem: çökme koruması çalışıyor (uygulama açılıyor) ama model yüklenirken çökme her profilde (bağlam 512 ve 256, iş parçacığı 2 ve 1)
tekrarlanıyor. Yani sorun bellek/ayar değil, yüklemenin kendisi (llama.cpp eklentisi veya model/cihaz uyumu).
Eklenenler:
- Ayarlar > Genel AI Ayarları kartında "Çökme ayrıntısını göster": Android'in kaydettiği son çökme kaydını (native çökme izi,
  ilgili kütüphane/işlev adları) okur; "Panoya kopyala" ile kopyalanıp geliştiriciye gönderilebilir.
- Aynı noktada tekrar çökme algılanınca kart bunu açıkça yazar ve yeniden denemeyi "önerilmez" olarak işaretler.
Dinleyici, model olmadan da komutları aynen CEO'ya iletmeye devam eder.

## V36d: Çökme analizi ve model seçimi
Çökme kaydından çıkan bilgi: iki çökme de SIGABRT; eklentinin `nativeLoadModel` işlevi içinde, farklı ayarlarda (bağlam 512 ve 256) aynı şekilde.
Yani eklenti bu modeli yüklerken kendisi "abort" çağırıyor; ayar küçültmek işe yaramıyor. Büyük olasılıkla modelin mimarisi (qwen3)
veya sıkıştırması (Q4_0) eklentideki llama.cpp sürümüyle uyuşmuyor; ama bu henüz kanıtlanmadı.
Eklenenler:
- Çökme ayrıntısındaki filtre düzeltildi: önceki sürüm abort mesajını eliyordu. Artık abort mesajı ve işlev adları da görünür.
- Çökme ayrıntısına GGUF dosyasının mimarisi eklendi (ör. "mimari: qwen3").
- Kartta model seçimi: Qwen3-0.6B Q4_0 (varsayılan), Qwen2.5-0.5B Q4_0, Qwen2.5-0.5B Q8_0, SmolLM2-360M Q8_0.
  Çökme/doğrulama kayıtları model başınadır; çöken modelin yanında ⚠, doğrulananın yanında ✓ görünür.
  Deneme sırası önerisi: Qwen2.5-0.5B Q4_0 (aynı sıkıştırma, eski mimari) → Qwen2.5-0.5B Q8_0 (başka sıkıştırma).
  Hangisinin yüklendiğine bakarak sorunun mimaride mi, sıkıştırmada mı, yoksa eklentinin kendisinde mi olduğu anlaşılır.

## V36e: ÇÖKMENİN GERÇEK SEBEBİ BULUNDU VE DÜZELTİLDİ
Çökme kaydındaki abort mesajı: `NoSuchMethodError: no non-static method "Lf0/p;.invoke(Ljava/lang/Object;)Ljava/lang/Object;"`
(nativeLoadModel içinde). `f0/p` gibi anlamsız bir ad, Android'in release derlemesindeki kod küçültücünün (R8) yeniden adlandırdığı
bir Kotlin sınıfıdır. llama_flutter_android'in native kodu bu sınıfı/işlevi adıyla aradığı için bulamıyor ve uygulama sonlandırılıyordu.
Yani sorun modelde veya cihazda değil, derleme ayarındaydı; dört model de bu yüzden çöktü.
Düzeltme:
- android/app/build.gradle: release için minifyEnabled=false, shrinkResources=false.
- android/app/proguard-rules.pro: küçültme bir şekilde açık kalırsa kotlin ve eklenti adları korunur.
- CI: `flutter build apk --release --no-shrink`.
- Eski çökme kayıtları (bu sebepten doğanlar) açılışta bir kez temizlenir; seçili model Qwen3-0.6B Q4_0'a döner.
- Kartta "Diğer modelleri sil": denemek için indirilen diğer model dosyalarını siler, yer açar.

## V36f: CEO için yapay zekâ bağlama kolaylaştırıldı
Gözlem: yerel Dinleyici çalışıyor (Hızlı test ✓, komut düzeltilip CEO'ya iletiliyor). "Cevap alamadım" nedeni: işi yapacak bulut yapay zekâ yoktu.
Gemini anahtarı kaydedilmişti ama sağlayıcı "etkin" değildi (etkinleştirme AI Kataloğu'ndaki ayrı bir anahtarla yapılıyordu) ve ayrıca
ücretsiz kota (HTTP 429, model başına günlük 20 istek) doluydu.
- Ücretsiz / sınırlı ücretsiz sağlayıcıda anahtar kaydedilince (adres ve model doluysa) sağlayıcı OTOMATİK etkinleşir. Ücretliler onayınız olmadan etkinleşmez.
- "Kaydet ve test et" HTTP 429 (kota dolu) alırsa bunu "anahtar geçerli, kota dolu" diye açıklar ve sağlayıcıyı bugün için "kota doldu" işaretler;
  işler sıradaki yapay zekâya devredilir.
- CEO için yapay zekâ yokken Dinleyici'nin mesajı, anahtarı kayıtlı ama etkin olmayan sağlayıcıları adıyla söyler.

## V36g: HuggingFace artık kullanılabilir
Neden listede görünmüyordu: HuggingFace katalogda yalnızca bilgi satırıydı (sohbet dışı, adres ve model yok). Bu yüzden anahtar girilse de
Model Sıralaması'nda çıkmıyor, "Kaydet ve test et" düğmesi görünmüyor ve CEO tarafından kullanılamıyordu.
- HuggingFace artık OpenAI uyumlu "Inference Providers" adresiyle (https://router.huggingface.co/v1) sohbet sağlayıcısı; kategori: sınırlı ücretsiz.
- Mevcut kaydınızdaki anahtar ve model korunur; anahtar ve model doluysa sağlayıcı bir kez otomatik etkinleşir.
- Model seçmek için AI Kataloğu > HuggingFace kartını düzenleyip "Modelleri getir"e basın. Anahtar, "Inference Providers" çağrısı iznine sahip olmalıdır.
- Ücretsiz hesapların aylık kredisi sınırlıdır; güncel sınırı Hugging Face sitesinden kontrol edin.

## V36h: Ücretsiz Model Bulucu
Radar ücretsiz model aramak için tasarlanmamıştı (fiyat bilgisi görmüyor, yalnızca yeni çıkan modelleri ve sabit öneri listesini onaya sunuyor).
Ayarlar > Genel AI Ayarları altına "Ücretsiz Model Bulucu" kartı eklendi:
- "OpenRouter ücretsiz modeller": OpenRouter'ın herkese açık model listesinden ":free" sonekli veya fiyatı sıfır modelleri listeler.
  Birine dokunursanız OpenRouter sağlayıcısının modeli o olur (anahtar girilmişse sağlayıcı etkinleşir).
- "GitHub ücretsiz AI listesi": GitHub'daki cheahjs/free-llm-api-resources listesinden ücretsiz sağlayıcı adlarını getirir; katalogda olanları işaretler.
  Yalnızca bilgidir, hiçbir şey eklenmez; "Kopyala ve kapat" ile panoya alınabilir.
- Kaynak adresleri veya sayfa biçimi değişmişse kart hatayı gösterir.
Ayrıca Radar artık gömülü yerel modeli taramıyor (gereksiz hata kaydı vardı).

## V36i: HuggingFace "Modelleri getir" düzeltmesi
- Hata mesajı artık gerçek nedeni gösterir (HTTP kodu, adres yolu, cevabın ilk satırı); önceden yalnızca "Liste alınamadı" görünüyordu.
- HuggingFace yönlendirici listesi (router.huggingface.co/v1/models) alınamazsa veya boş gelirse HuggingFace Hub'ın herkese açık
  model listesine (anahtarsız) geçilir.
- Adres kutusu boşsa HuggingFace için varsayılan adres yazılır.
- Ücretsiz Model Bulucu kartına "HuggingFace modelleri" düğmesi eklendi: listeden dokunulan model HuggingFace sağlayıcısına atanır.

## V36j: NVIDIA NIM sağlayıcısı
build.nvidia.com API anahtarıyla (nvapi-...) kullanılabilen NVIDIA NIM, OpenAI uyumlu adresiyle (https://integrate.api.nvidia.com/v1) kataloğa eklendi
(kategori: sınırlı ücretsiz; varsayılan model: meta/llama-3.1-8b-instruct). Mevcut kurulumlarda kayıtlarınız korunarak eklenir.
Anahtarı API Anahtarları'na girip "Kaydet" demek yeterlidir (sağlayıcı otomatik etkinleşir). Varsayılan model yoksa 404 gelir;
o zaman AI Kataloğu > NVIDIA NIM > "Modelleri getir" ile bir model seçin.

## V36k: HuggingFace yanlış adres düzeltmesi
Belirti: "Liste alınamadı: FormatException ... <!doctype html>". Neden: HuggingFace'in Adres kutusunda sitenin adresi (https://huggingface.co) vardı;
API değil, web sayfası döndüğü için liste okunamıyordu (sohbet isteği de aynı nedenle çalışmazdı). V36g geçişi kullanıcının girdiği bu adresi koruyordu.
- Açılışta HuggingFace adresi site adresiyse (veya boşsa) otomatik olarak https://router.huggingface.co/v1 yapılır.
- "Modelleri getir"e basılınca da aynı düzeltme uygulanır.
- Bir adres API yerine web sayfası (HTML) döndürürse "Bu adres bir API değil, web sayfası döndürdü" der.
