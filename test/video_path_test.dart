import 'package:cam_board_core/cam_board_core.dart';
import 'package:test/test.dart';

void main() {
  const udp =
      'candidate:842163049 1 udp 2122260223 192.168.43.1 51234 typ host '
      'generation 0 ufrag abcd network-id 1';
  const tcpActive =
      'candidate:1876313031 1 tcp 1518280447 192.168.43.1 9 typ host '
      'tcptype active generation 0 ufrag abcd network-id 1';
  const upperCase = 'candidate:1 1 UDP 2122260223 192.168.43.1 51234 typ host';

  group('讀出網路路徑是哪一種', () {
    test('udp 和 tcp 都讀得出來', () {
      expect(candidateProtocol(udp), 'udp');
      expect(candidateProtocol(tcpActive), 'tcp');
    });

    test('大寫也認得', () {
      expect(candidateProtocol(upperCase), 'udp');
    });

    test('讀不懂的回傳 null', () {
      expect(candidateProtocol(''), isNull);
      expect(candidateProtocol('candidate:1 1'), isNull);
      expect(candidateProtocol('candidate:1 1 sctp 1 192.168.43.1 9'), isNull);
    });
  });

  group('留不留', () {
    test('都留的時候什麼都留', () {
      expect(VideoPath.any.keeps(udp), isTrue);
      expect(VideoPath.any.keeps(tcpActive), isTrue);
    });

    test('只走 TCP 時丟掉 UDP 的', () {
      expect(VideoPath.tcp.keeps(udp), isFalse);
      expect(VideoPath.tcp.keeps(upperCase), isFalse);
      expect(VideoPath.tcp.keeps(tcpActive), isTrue);
    });

    test('只走 UDP 時丟掉 TCP 的', () {
      expect(VideoPath.udp.keeps(udp), isTrue);
      expect(VideoPath.udp.keeps(tcpActive), isFalse);
    });

    test('只留一種時，本機迴路位址的不留；都留的時候不動', () {
      const loopback4 =
          'candidate:1 1 tcp 1518280447 127.0.0.1 42725 typ host tcptype passive';
      const loopback6 =
          'candidate:1 1 tcp 1518280447 ::1 41989 typ host tcptype passive';
      const loopbackUdp =
          'candidate:1 1 udp 2122260223 127.0.0.1 39613 typ host';
      expect(VideoPath.tcp.keeps(loopback4), isFalse);
      expect(VideoPath.tcp.keeps(loopback6), isFalse);
      expect(VideoPath.udp.keeps(loopbackUdp), isFalse);
      expect(VideoPath.any.keeps(loopback4), isTrue);
      expect(VideoPath.any.keeps(loopbackUdp), isTrue);
      expect(candidateIsLoopback(udp), isFalse);
      expect(candidateIsLoopback('看不懂'), isFalse);
    });

    test('讀不懂的照留，不因為讀不懂就連不上', () {
      expect(VideoPath.tcp.keeps('看不懂的東西'), isTrue);
      expect(VideoPath.udp.keeps(''), isTrue);
    });
  });

  group('連線資訊裡帶著的網路路徑', () {
    const sdp =
        'v=0\r\n'
        'm=video 9 UDP/TLS/RTP/SAVPF 96\r\n'
        'a=$udp\r\n'
        'a=$tcpActive\r\n'
        'a=sendonly\r\n';

    test('都留的時候原封不動', () {
      expect(VideoPath.any.filterSdp(sdp), sdp);
    });

    test('只走 TCP 時拿掉 UDP 的那一行，其他不動', () {
      expect(
        VideoPath.tcp.filterSdp(sdp),
        'v=0\r\n'
        'm=video 9 UDP/TLS/RTP/SAVPF 96\r\n'
        'a=$tcpActive\r\n'
        'a=sendonly\r\n',
      );
    });

    test('只走 UDP 時拿掉 TCP 的那一行', () {
      expect(VideoPath.udp.filterSdp(sdp), isNot(contains('tcptype')));
      expect(VideoPath.udp.filterSdp(sdp), contains('51234'));
    });

    test('m= 那一行裡的 UDP 字樣不是網路路徑，不能動到', () {
      expect(VideoPath.tcp.filterSdp(sdp), contains('UDP/TLS/RTP/SAVPF'));
    });

    test('沒有帶網路路徑的連線資訊不變', () {
      const plain = 'v=0\r\na=sendonly\r\n';
      expect(VideoPath.tcp.filterSdp(plain), plain);
    });
  });

  group('從設定讀', () {
    test('三種都讀得出來，大小寫和空白不影響', () {
      expect(VideoPath.parse('tcp'), VideoPath.tcp);
      expect(VideoPath.parse(' UDP '), VideoPath.udp);
      expect(VideoPath.parse('any'), VideoPath.any);
    });

    test('看不懂的回傳 null', () {
      expect(VideoPath.parse('quic'), isNull);
      expect(VideoPath.parse(''), isNull);
    });
  });

  group('寫進紀錄的短句', () {
    test('帶種類、TCP 的方向、位址和埠', () {
      expect(describeCandidate(udp), 'udp host 192.168.43.1:51234');
      expect(describeCandidate(tcpActive), 'tcp host active 192.168.43.1:9');
    });

    test('讀不懂的原樣寫出來', () {
      expect(describeCandidate('看不懂'), '看不懂');
    });
  });
}
