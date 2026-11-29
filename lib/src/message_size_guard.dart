/// 看著一條 WebSocket 連線上對方送來的原始資料，算出每一則訊息已經多大。
///
/// 一則訊息可以拆成很多個資料框送。只限制單一資料框大小的話，對方把一則訊息
/// 拆成無數個小資料框、永遠不送最後一個，收的那一邊會一直把它們接起來，
/// 直到記憶體用完。這裡只讀每個資料框開頭的幾個 bytes（種類、是不是最後一個、
/// 多長），內容本身不看也不留，所以不管對方送多少，自己用的記憶體是固定的。
///
/// 格式見 RFC 6455 第 5.2 節。
class MessageSizeGuard {
  MessageSizeGuard(this.maxMessageBytes);

  /// 一則訊息（所有資料框加起來）最多幾個 bytes。
  final int maxMessageBytes;

  /// 目前這一則訊息已經宣告了幾個 bytes。
  int _message = 0;

  /// 目前這個資料框的內容還有幾個 bytes 沒經過。
  int _payloadLeft = 0;

  /// 目前這個資料框的開頭讀到哪裡。
  final List<int> _header = [];
  bool _exceeded = false;

  /// 已經超過上限。之後不管再給什麼都是 false。
  bool get exceeded => _exceeded;

  /// 對方又送來一段資料。還在上限內回傳 true；一發現某一則訊息會超過上限
  /// （讀到資料框的開頭就知道，不用等內容到齊）就回傳 false，這條連線應該直接關掉。
  bool add(List<int> chunk) {
    if (_exceeded) return false;
    var at = 0;
    while (at < chunk.length) {
      if (_payloadLeft > 0) {
        final skip = chunk.length - at < _payloadLeft
            ? chunk.length - at
            : _payloadLeft;
        _payloadLeft -= skip;
        at += skip;
        continue;
      }
      _header.add(chunk[at++]);
      if (_header.length < _headerLength()) continue;
      if (!_headerComplete()) {
        _exceeded = true;
        return false;
      }
    }
    return true;
  }

  /// 這個資料框的開頭總共幾個 bytes；還看不出來時回傳比目前多的數字。
  int _headerLength() {
    if (_header.length < 2) return 2;
    final masked = _header[1] & 0x80 != 0;
    final short = _header[1] & 0x7F;
    final extended = short == 126
        ? 2
        : short == 127
        ? 8
        : 0;
    return 2 + extended + (masked ? 4 : 0);
  }

  /// 開頭讀完了：把這個資料框的長度算進目前的訊息。超過上限回傳 false。
  bool _headerComplete() {
    final fin = _header[0] & 0x80 != 0;
    final control = _header[0] & 0x08 != 0;
    final short = _header[1] & 0x7F;
    var length = short;
    if (short >= 126) {
      length = 0;
      final count = short == 126 ? 2 : 8;
      for (var i = 0; i < count; i++) {
        // 長度大到這個程度一定超過上限，不用再算下去（也避免數字溢位）。
        if (length > maxMessageBytes) return false;
        length = length << 8 | _header[2 + i];
      }
    }
    _header.clear();
    _payloadLeft = length;
    // 控制用的資料框（ping、pong、關閉）最多 125 bytes，不屬於任何一則訊息。
    if (control) return true;
    _message += length;
    if (_message > maxMessageBytes) return false;
    if (fin) _message = 0;
    return true;
  }
}
