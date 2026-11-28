// 「配對碼」的規則：看板端可以要求鄉民端先輸入一組數字才給看。
//
// 預設是關的：註冊就代表同意被看，同一個網路上的人點了就看得到。打開之後，
// 看板端畫面上顯示一組數字，鄉民端加入時要帶對，否則不給看。
//
// 它擋的是「隨手點進來看」，不是竊聽：連線本身沒有加密，同一個網路上會抓封包的人
// 看得到畫面，也看得到配對碼。

import 'dart:math';

/// 配對碼有幾位數字。
const int pairingCodeLength = 6;

/// 鄉民端送來的配對碼最多收幾個字，超過的當成沒帶。
const int maxPairingCodeLength = 16;

/// 連續錯幾次就先不收任何配對碼。
const int maxWrongPairingCodes = 10;

/// 錯太多次之後要等多久。六位數一個一個試，這樣要試上一個多月。
const Duration pairingLockout = Duration(seconds: 30);

/// 產生一組新的配對碼。
String newPairingCode([Random? random]) {
  final source = random ?? Random.secure();
  return [for (var i = 0; i < pairingCodeLength; i++) source.nextInt(10)]
      .join();
}

/// 檢查配對碼的結果。
enum PairingResult {
  /// 可以看（沒有要求配對碼，或帶對了）。
  ok,

  /// 需要配對碼，但對方沒帶。不算錯一次：鄉民端第一次點看板時都是這樣。
  missing,

  /// 帶錯了。
  wrong,

  /// 錯太多次，這段時間帶對了也不收。
  locked,
}

/// 看板端的配對碼開關與檢查。
class PairingGate {
  String? _code;
  int _wrongInARow = 0;
  Duration? _lockedUntil;

  /// 有沒有要求配對碼。
  bool get on => _code != null;

  /// 目前的配對碼，顯示在看板端畫面上。沒有要求時是 null。
  String? get code => _code;

  /// 開始要求配對碼。每次打開都要給一組新的。已經在看的鄉民端不受影響。
  void turnOn(String code) {
    _code = code;
    _wrongInARow = 0;
    _lockedUntil = null;
  }

  /// 不再要求配對碼。
  void turnOff() {
    _code = null;
    _wrongInARow = 0;
    _lockedUntil = null;
  }

  /// 鄉民端要加入，帶了 [given]（沒帶是空字串）。[now] 是目前的時間（單調遞增即可）。
  PairingResult check(String given, Duration now) {
    final code = _code;
    if (code == null) return PairingResult.ok;
    final lockedUntil = _lockedUntil;
    if (lockedUntil != null) {
      if (now < lockedUntil) return PairingResult.locked;
      _lockedUntil = null;
    }
    final text = given.trim();
    if (text.isEmpty) return PairingResult.missing;
    if (text == code) {
      _wrongInARow = 0;
      return PairingResult.ok;
    }
    if (++_wrongInARow >= maxWrongPairingCodes) {
      _wrongInARow = 0;
      _lockedUntil = now + pairingLockout;
    }
    return PairingResult.wrong;
  }
}
