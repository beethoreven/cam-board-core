import 'dart:math';

import 'package:cam_board_core/cam_board_core.dart';
import 'package:test/test.dart';

void main() {
  const zero = Duration.zero;

  test('配對碼是六位數字', () {
    for (var seed = 0; seed < 20; seed++) {
      expect(newPairingCode(Random(seed)), matches(RegExp(r'^\d{6}$')));
    }
  });

  group('PairingGate', () {
    late PairingGate gate;
    setUp(() => gate = PairingGate());

    test('預設不要求：帶什麼都可以看', () {
      expect(gate.on, isFalse);
      expect(gate.code, isNull);
      expect(gate.check('', zero), PairingResult.ok);
      expect(gate.check('亂打', zero), PairingResult.ok);
    });

    test('打開之後：沒帶、帶錯、帶對各有各的結果', () {
      gate.turnOn('123456');

      expect(gate.on, isTrue);
      expect(gate.code, '123456');
      expect(gate.check('', zero), PairingResult.missing);
      expect(gate.check('654321', zero), PairingResult.wrong);
      expect(gate.check('123456', zero), PairingResult.ok);
      // 前後多打了空白不算錯。
      expect(gate.check(' 123456 ', zero), PairingResult.ok);
    });

    test('關掉之後又是帶什麼都可以', () {
      gate
        ..turnOn('123456')
        ..turnOff();
      expect(gate.check('', zero), PairingResult.ok);
    });

    test('連續錯 10 次：之後 30 秒內帶對了也不收，時間到才恢復', () {
      gate.turnOn('123456');
      for (var i = 0; i < 10; i++) {
        expect(gate.check('000000', zero), PairingResult.wrong);
      }

      expect(gate.check('123456', zero), PairingResult.locked);
      expect(
        gate.check('123456', const Duration(seconds: 29)),
        PairingResult.locked,
      );
      expect(
        gate.check('123456', const Duration(seconds: 30)),
        PairingResult.ok,
      );
    });

    test('沒帶配對碼不算錯：第一次點看板的人再多也不會把別人鎖在外面', () {
      gate.turnOn('123456');
      for (var i = 0; i < 50; i++) {
        expect(gate.check('', zero), PairingResult.missing);
      }
      expect(gate.check('123456', zero), PairingResult.ok);
    });

    test('中間對過一次，錯的次數重新算', () {
      gate.turnOn('123456');
      for (var i = 0; i < 9; i++) {
        gate.check('000000', zero);
      }
      gate.check('123456', zero);
      for (var i = 0; i < 9; i++) {
        gate.check('000000', zero);
      }
      expect(gate.check('123456', zero), PairingResult.ok);
    });

    test('重新打開會換一組，鎖住的狀態也解除', () {
      gate.turnOn('123456');
      for (var i = 0; i < 10; i++) {
        gate.check('000000', zero);
      }
      gate.turnOn('222222');

      expect(gate.check('123456', zero), PairingResult.wrong);
      expect(gate.check('222222', zero), PairingResult.ok);
    });
  });

  test('加入的訊息帶得了配對碼；太長的當成沒帶', () {
    final join = SignalMessage.decode(
      const JoinMessage(name: '阿明', code: '123456').encode(),
    );
    expect((join as JoinMessage).code, '123456');

    final none = SignalMessage.decode(const JoinMessage(name: '阿明').encode());
    expect((none as JoinMessage).code, '');

    final long = SignalMessage.decode(
      JoinMessage(name: '阿明', code: '1' * 100).encode(),
    );
    expect((long as JoinMessage).code, '');
  });

  test('配對碼的三種結束原因都傳得過去', () {
    for (final reason in [
      ByeReason.pairingRequired,
      ByeReason.pairingWrong,
      ByeReason.pairingLocked,
    ]) {
      final bye = SignalMessage.decode(ByeMessage(reason).encode());
      expect((bye as ByeMessage).reason, reason);
    }
  });
}
