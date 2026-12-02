import 'package:cam_board_core/cam_board_core.dart';
import 'package:test/test.dart';

void main() {
  group('ViewerSession（鄉民端）', () {
    test('正常流程：清單 → 連線中 → 觀看中 → 按「不看了」回到清單', () {
      final session = ViewerSession();
      expect(session.state, ViewerState.browsing);

      session.startConnecting();
      expect(session.state, ViewerState.connecting);

      session.videoArrived();
      expect(session.state, ViewerState.watching);

      session.end(ByeReason.viewerLeft);
      expect(session.state, ViewerState.browsing);
      expect(session.lastEndReason, ByeReason.viewerLeft);
    });

    test('一次只能看一個看板', () {
      final session = ViewerSession()..startConnecting();
      expect(session.startConnecting, throwsStateError);

      session.videoArrived();
      expect(session.startConnecting, throwsStateError);
    });

    test('沒有在連線時收到畫面是錯誤', () {
      expect(ViewerSession().videoArrived, throwsStateError);
    });

    test('連線中被看板端結束，會記下原因', () {
      final session = ViewerSession()
        ..startConnecting()
        ..end(ByeReason.boardStopped);
      expect(session.state, ViewerState.browsing);
      expect(session.lastEndReason, ByeReason.boardStopped);
    });

    test('連線中斷或逾時沒有明確的原因，記成 null', () {
      final session = ViewerSession()
        ..startConnecting()
        ..end(null);
      expect(session.state, ViewerState.browsing);
      expect(session.lastEndReason, isNull);
    });

    test('在清單時結束不做任何事', () {
      final session = ViewerSession()..end(ByeReason.viewerLeft);
      expect(session.state, ViewerState.browsing);
      expect(session.lastEndReason, isNull);
    });

    test('重新連線會清掉上一次的結束原因', () {
      final session = ViewerSession()
        ..startConnecting()
        ..end(ByeReason.boardStopped)
        ..startConnecting();
      expect(session.lastEndReason, isNull);
    });
  });

  group('BoardSession（看板端）', () {
    test('註冊後等候，有人看時變成顯示中', () {
      final session = BoardSession();
      expect(session.state, BoardState.unregistered);

      session.register(' 教室白板 ');
      expect(session.name, '教室白板');
      expect(session.state, BoardState.waiting);

      session.viewerJoined('mac-1');
      expect(session.state, BoardState.showing);
    });

    test('名字不合規定時註冊失敗，狀態不變', () {
      final session = BoardSession();
      expect(() => session.register('  '), throwsA(isA<BoardNameException>()));
      expect(session.state, BoardState.unregistered);
    });

    test('不能重複註冊', () {
      final session = BoardSession()..register('A');
      expect(() => session.register('B'), throwsStateError);
    });

    test('沒註冊時不能被觀看', () {
      expect(() => BoardSession().viewerJoined('mac-1'), throwsStateError);
    });

    test('多個鄉民端可以同時看，全部離開後回到等候', () {
      final session = BoardSession()
        ..register('A')
        ..viewerJoined('mac-1')
        ..viewerJoined('mac-2');
      expect(session.viewerCount, 2);

      session.viewerLeft('mac-1');
      expect(session.state, BoardState.showing);

      session.viewerLeft('mac-2');
      expect(session.state, BoardState.waiting);
    });

    test('同一個鄉民端重複加入只算一個', () {
      final session = BoardSession()
        ..register('A')
        ..viewerJoined('mac-1')
        ..viewerJoined('mac-1');
      expect(session.viewerCount, 1);
    });

    test('「不給看了」結束所有鄉民端，但仍留在清單上', () {
      final session = BoardSession()
        ..register('A')
        ..viewerJoined('mac-1')
        ..viewerJoined('mac-2');

      expect(session.stopShowing(), {'mac-1', 'mac-2'});
      expect(session.state, BoardState.waiting);
      expect(session.name, 'A');
    });

    test('撤銷註冊會結束所有鄉民端並從清單消失', () {
      final session = BoardSession()
        ..register('A')
        ..viewerJoined('mac-1');

      expect(session.unregister(), {'mac-1'});
      expect(session.state, BoardState.unregistered);
      expect(session.name, isNull);
    });
  });

  group('BoardSession：請出去', () {
    late BoardSession session;

    setUp(() {
      session = BoardSession()
        ..register('A')
        ..viewerJoined('mac-1')
        ..viewerJoined('mac-2');
    });

    test('請出去一位：回傳 true，只少了這一位', () {
      expect(session.removeViewer('mac-1', address: '192.168.43.20'), isTrue);

      expect(session.viewerCount, 1);
      expect(session.state, BoardState.showing);
    });

    test('請出去之後，它的位址算被請出去過', () {
      session.removeViewer('mac-1', address: '192.168.43.20');

      expect(session.isRemoved('192.168.43.20'), isTrue);
    });

    test('沒被請出去過的位址不算', () {
      session.removeViewer('mac-1', address: '192.168.43.20');

      expect(session.isRemoved('192.168.43.21'), isFalse);
    });

    test('一開始沒有任何位址被請出去過', () {
      expect(BoardSession().isRemoved('192.168.43.20'), isFalse);
      expect(session.isRemoved('192.168.43.20'), isFalse);
    });

    test('另一位留下來的人離開時不受影響：只有最後一位走了才回到等候', () {
      session.removeViewer('mac-1', address: '192.168.43.20');
      expect(session.state, BoardState.showing);

      session.viewerLeft('mac-2');
      expect(session.state, BoardState.waiting);
    });

    test('請出去最後一位：回到等候，看板仍然註冊著', () {
      session.removeViewer('mac-1', address: '192.168.43.20');
      session.removeViewer('mac-2', address: '192.168.43.21');

      expect(session.state, BoardState.waiting);
      expect(session.name, 'A');
    });

    test('本來就不在看的鄉民端：回傳 false，人數不變', () {
      expect(
        session.removeViewer('stranger', address: '192.168.43.99'),
        isFalse,
      );
      expect(session.viewerCount, 2);
    });

    test('本來就不在看的鄉民端：它的位址不會被記下來', () {
      session.removeViewer('stranger', address: '192.168.43.99');

      expect(session.isRemoved('192.168.43.99'), isFalse);
    });

    test('對同一位請出去兩次：第二次回傳 false，不出錯', () {
      expect(session.removeViewer('mac-1', address: '192.168.43.20'), isTrue);
      expect(session.removeViewer('mac-1', address: '192.168.43.20'), isFalse);
      expect(session.viewerCount, 1);
    });

    test('第二次請出去帶的是別的位址：因為人已經不在，那個位址不會被記', () {
      session.removeViewer('mac-1', address: '192.168.43.20');
      session.removeViewer('mac-1', address: '192.168.43.77');

      expect(session.isRemoved('192.168.43.77'), isFalse);
    });

    test('不知道位址（空字串）：照樣請得出去', () {
      expect(session.removeViewer('mac-1', address: ''), isTrue);
      expect(session.viewerCount, 1);
    });

    test('不知道位址（空字串）：不會把「不知道位址」記成被請出去過', () {
      session.removeViewer('mac-1', address: '');

      expect(session.isRemoved(''), isFalse);
    });

    test('同一個位址的兩位，請出去一位：另一位還在看，位址被記下來', () {
      session.removeViewer('mac-1', address: '192.168.43.20');

      expect(session.viewerCount, 1);
      expect(session.isRemoved('192.168.43.20'), isTrue);
      // 另一位之後自己離開，照常算離開。
      session.viewerLeft('mac-2');
      expect(session.viewerCount, 0);
    });

    test('兩位從不同位址被請出去：兩個位址都記著', () {
      session.removeViewer('mac-1', address: '192.168.43.20');
      session.removeViewer('mac-2', address: '192.168.43.21');

      expect(session.isRemoved('192.168.43.20'), isTrue);
      expect(session.isRemoved('192.168.43.21'), isTrue);
    });

    test('「不給看了」不會清掉被請出去過的位址', () {
      session.removeViewer('mac-1', address: '192.168.43.20');
      session.stopShowing();

      expect(session.isRemoved('192.168.43.20'), isTrue);
    });

    test('「不給看了」只回傳還在看的人，不含已經被請出去的', () {
      session.removeViewer('mac-1', address: '192.168.43.20');

      expect(session.stopShowing(), {'mac-2'});
    });

    test('撤銷註冊會清掉被請出去過的位址', () {
      session.removeViewer('mac-1', address: '192.168.43.20');
      session.unregister();

      expect(session.isRemoved('192.168.43.20'), isFalse);
    });

    test('撤銷註冊再註冊之後，同一個位址不算被請出去過', () {
      session.removeViewer('mac-1', address: '192.168.43.20');
      session
        ..unregister()
        ..register('A');

      expect(session.isRemoved('192.168.43.20'), isFalse);
    });

    test('沒註冊時請出去：沒有人在看，回傳 false，位址不記', () {
      final fresh = BoardSession();

      expect(fresh.removeViewer('mac-1', address: '192.168.43.20'), isFalse);
      expect(fresh.isRemoved('192.168.43.20'), isFalse);
    });
  });
}
