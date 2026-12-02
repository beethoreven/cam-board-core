import 'package:cam_board_core/cam_board_core.dart';
import 'package:test/test.dart';

// 練習用：故意寫錯期望值，用來確認測試失敗時 Claude 會在 PR 上留言。不合併。
void main() {
  test('沒填名稱的鄉民端叫「不知名的鄉民」', () {
    expect(defaultViewerName, '不知名的鄉民');
  });

  test('通訊協定版本是 8', () {
    expect(protocolVersion, 8);
  });
}
