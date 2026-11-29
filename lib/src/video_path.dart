/// 視訊連線可以走哪一種網路路徑。
///
/// WebRTC 預設兩種都找：優先走 UDP，另外準備一條 TCP 的備用。有些網路會讓
/// UDP 那一條幾乎不通、卻又偶爾漏過一個封包，WebRTC 就在兩條之間來回切，
/// 畫面「通幾秒、斷幾秒」。只留一種，它就沒得切。
enum VideoPath {
  /// 兩種都留，照 WebRTC 自己的選擇（優先 UDP）。
  any,

  /// 只留 UDP。
  udp,

  /// 只留 TCP。
  tcp;

  /// 從設定的文字讀出來，看不懂的回傳 null。
  static VideoPath? parse(String text) {
    for (final path in values) {
      if (path.name == text.trim().toLowerCase()) return path;
    }
    return null;
  }

  /// 這一條網路路徑（[candidate] 是 `candidate:…` 那一行）留不留。
  ///
  /// 看不出是哪一種的照留：寧可多一條路徑，也不要因為讀不懂就連不上。
  bool keeps(String candidate) {
    if (this == any) return true;
    final protocol = candidateProtocol(candidate);
    return protocol == null || protocol == name;
  }

  /// 把連線資訊（SDP）裡不留的網路路徑拿掉。
  ///
  /// 網路路徑通常是另外一則一則送的，但連線資訊裡也可以直接帶著，
  /// 那些不拿掉的話，另外送的過濾得再乾淨也沒有用。
  String filterSdp(String sdp) {
    if (this == any) return sdp;
    final lines = sdp.split('\n');
    return [
      for (final line in lines)
        if (!line.startsWith('a=candidate:') ||
            keeps(line.substring(2).trimRight()))
          line,
    ].join('\n');
  }
}

/// 一條網路路徑走的是 `udp` 還是 `tcp`；讀不出來回傳 null。
///
/// 格式是 `candidate:<代號> <第幾部分> <udp 或 tcp> <優先順序> <位址> <埠> typ <種類> …`。
String? candidateProtocol(String candidate) {
  final parts = _parts(candidate);
  if (parts.length < 3) return null;
  final protocol = parts[2].toLowerCase();
  return protocol == 'udp' || protocol == 'tcp' ? protocol : null;
}

/// 把一條網路路徑寫成紀錄裡看得懂的短句，例如 `tcp host passive 192.168.43.1:9`。
String describeCandidate(String candidate) {
  final parts = _parts(candidate);
  if (parts.length < 6) return candidate;
  String? after(String key) {
    final at = parts.indexOf(key);
    return at >= 0 && at + 1 < parts.length ? parts[at + 1] : null;
  }

  return [
    parts[2].toLowerCase(),
    ?after('typ'),
    ?after('tcptype'),
    '${parts[4]}:${parts[5]}',
  ].join(' ');
}

List<String> _parts(String candidate) =>
    candidate.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
