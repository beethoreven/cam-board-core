import 'package:cam_board_core/cam_board_core.dart';
import 'package:test/test.dart';

/// 做一個資料框。[opcode]：1 文字、2 二進位、0 接續、9 ping。
List<int> frame(
  int length, {
  bool fin = true,
  int opcode = 1,
  bool masked = true,
}) {
  final bytes = <int>[(fin ? 0x80 : 0) | opcode];
  final mask = masked ? 0x80 : 0;
  if (length < 126) {
    bytes.add(mask | length);
  } else if (length < 65536) {
    bytes
      ..add(mask | 126)
      ..addAll([length >> 8, length & 0xFF]);
  } else {
    bytes
      ..add(mask | 127)
      ..addAll([
        for (var shift = 56; shift >= 0; shift -= 8) length >> shift & 0xFF,
      ]);
  }
  if (masked) bytes.addAll([1, 2, 3, 4]);
  bytes.addAll(List.filled(length, 0x41));
  return bytes;
}

void main() {
  test('在上限內的訊息，一則接一則都收', () {
    final guard = MessageSizeGuard(1000);
    for (var i = 0; i < 50; i++) {
      expect(guard.add(frame(900)), isTrue);
    }
    expect(guard.exceeded, isFalse);
  });

  test('單一個資料框就超過上限：讀到開頭就擋，不用等內容', () {
    final guard = MessageSizeGuard(1000);
    final big = frame(1001);
    // 只給開頭（種類、長度、遮罩），內容一個 byte 都還沒到。
    expect(guard.add(big.sublist(0, 8)), isFalse);
    expect(guard.exceeded, isTrue);
  });

  test('拆成很多個小資料框、加起來超過上限：擋', () {
    final guard = MessageSizeGuard(1000);
    expect(guard.add(frame(400, fin: false)), isTrue);
    expect(guard.add(frame(400, fin: false, opcode: 0)), isTrue);
    expect(guard.add(frame(400, fin: false, opcode: 0)), isFalse);
  });

  test('拆開送但加起來沒超過：收，而且下一則重新算', () {
    final guard = MessageSizeGuard(1000);
    for (var i = 0; i < 20; i++) {
      expect(guard.add(frame(400, fin: false)), isTrue);
      expect(guard.add(frame(400, opcode: 0)), isTrue);
    }
  });

  test('夾在中間的 ping 不算進訊息的大小', () {
    final guard = MessageSizeGuard(1000);
    expect(guard.add(frame(600, fin: false)), isTrue);
    for (var i = 0; i < 20; i++) {
      expect(guard.add(frame(100, opcode: 9)), isTrue);
    }
    expect(guard.add(frame(400, opcode: 0)), isTrue);
  });

  test('資料怎麼切都一樣：一個 byte 一個 byte 給', () {
    final bytes = [
      ...frame(400, fin: false),
      ...frame(300, fin: false, opcode: 0),
      ...frame(10, opcode: 9),
      ...frame(300, opcode: 0),
      ...frame(999),
      ...frame(600, fin: false),
      ...frame(600, opcode: 0),
    ];
    final guard = MessageSizeGuard(1000);
    var accepted = 0;
    for (final byte in bytes) {
      if (!guard.add([byte])) break;
      accepted++;
    }
    // 最後一個資料框的開頭讀完的那一刻才超過：前面的全部通過。
    final lastFrameStart = bytes.length - frame(600, opcode: 0).length;
    expect(accepted, lastFrameStart + 7);
    expect(guard.exceeded, isTrue);
  });

  test('用 2 個或 8 個 bytes 寫長度的資料框都讀得對', () {
    expect(MessageSizeGuard(70000).add(frame(65535)), isTrue);
    expect(MessageSizeGuard(70000).add(frame(65536)), isTrue);
    expect(MessageSizeGuard(70000).add(frame(70001).sublist(0, 14)), isFalse);
  });

  test('宣告了天文數字的長度：擋，不會算到溢位', () {
    final guard = MessageSizeGuard(1000);
    expect(
      guard.add([
        0x82,
        0x80 | 127,
        0x7F,
        0xFF,
        0xFF,
        0xFF,
        0xFF,
        0xFF,
        0xFF,
        0xFF,
        1,
        2,
        3,
        4,
      ]),
      isFalse,
    );
  });

  test('沒有遮罩的資料框也讀得對', () {
    final guard = MessageSizeGuard(1000);
    expect(guard.add(frame(500, masked: false)), isTrue);
    expect(guard.add(frame(500, masked: false)), isTrue);
    expect(guard.add(frame(1001, masked: false)), isFalse);
  });

  test('超過之後不管再給什麼都是擋', () {
    final guard = MessageSizeGuard(10);
    expect(guard.add(frame(11)), isFalse);
    expect(guard.add(frame(1)), isFalse);
  });
}
