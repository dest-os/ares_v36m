import 'package:flutter_test/flutter_test.dart';

import '../../../lib/application/office/listener_service.dart';
import '../../../lib/core/result/ares_result.dart';
import '../../../lib/domain/ai/ai_response.dart';

ListenerService _service(String Function(String) reply, {bool fail = false}) {
  return ListenerService(
    ask: (instruction) async {
      if (fail) return const AresFailure<AiResponse>('hazır değil');
      return AresSuccess<AiResponse>(AiResponse(text: reply(instruction), modelName: 'test'));
    },
  );
}

void main() {
  test('sadık cevap kabul edilir', () async {
    final brief = await _service((_) => 'Görev takip uygulaması yap.').listen('gorev takip uygulamasi yap');
    expect(brief.usedModel, isTrue);
    expect(brief.understood, 'Görev takip uygulaması yap.');
    expect(brief.original, 'gorev takip uygulamasi yap');
  });

  test('uydurma veya alakasız cevap reddedilir ve komut aynen iletilir', () async {
    final brief = await _service((_) => 'Dünya Kupası 2026 hakkında uzun bir yazı hazırladım ve başka konular.')
        .listen('hava durumu nasıl olacak yarın');
    expect(brief.usedModel, isFalse);
    expect(brief.understood, brief.original);
  });

  test('model hazır değilse komut aynen iletilir', () async {
    final brief = await _service((_) => '', fail: true).listen('yarın için görev planla');
    expect(brief.usedModel, isFalse);
    expect(brief.understood, 'yarın için görev planla');
    expect(brief.note, isNotEmpty);
  });

  test('uzun komut modele gönderilmez', () async {
    var called = false;
    final service = ListenerService(ask: (_) async {
      called = true;
      return const AresFailure<AiResponse>('x');
    });
    final brief = await service.listen('a' * 600);
    expect(called, isFalse);
    expect(brief.usedModel, isFalse);
  });

  test('çıktı temizleme etiket ve tırnakları siler', () {
    expect(ListenerService.sanitize('Düzeltilmiş komut: "Merhaba dünya"\nbaşka satır'), 'Merhaba dünya');
  });
}
