// 「抄錄」的規則：看板端按拍照，抄錄中的鄉民端各自把那張照片存下來。

import 'raw_frame.dart';
import 'recovery.dart';

/// 把名稱變成可以當資料夾或檔案名稱的樣子。
///
/// macOS 和 Windows 不能用在檔名裡的字元（`/ \ : * ? " < > |` 與控制字元）
/// 換成底線；Windows 不允許結尾是句點或空白，所以一併去掉。
/// 什麼都不剩時用「看板」。
String safeFileName(String name) {
  final replaced = name.replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1f]'), '_');
  final trimmed = replaced.trim().replaceAll(RegExp(r'[. ]+$'), '');
  return trimmed.isEmpty ? '看板' : trimmed;
}

/// 鄉民端的使用者沒取名稱時，報給看板端的名稱。
/// 不用電腦的名稱：那通常帶著擁有者的名字，不該在使用者沒同意時送出去。
const String defaultViewerName = '路邊的不知名鄉民';

/// 鄉民名稱最多幾個字。它會顯示在看板端的提示裡。
const int maxViewerNameLength = 30;

/// 整理鄉民端報上來的名稱：去掉控制字元和頭尾空白，太長就截短。
String cleanViewerName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim();
  final characters = cleaned.runes.toList();
  if (characters.length <= maxViewerNameLength) return cleaned;
  return String.fromCharCodes(characters.take(maxViewerNameLength)).trim();
}

/// 一次抄錄用的資料夾名稱：`{看板名稱}抄錄紀錄_26-11-25-14-30-05`。
String recordingFolderName(String boardName, DateTime startedAt) {
  String two(int value) => (value % 100).toString().padLeft(2, '0');
  final time = [
    startedAt.year,
    startedAt.month,
    startedAt.day,
    startedAt.hour,
    startedAt.minute,
    startedAt.second,
  ].map(two).join('-');
  return '${safeFileName(boardName)}抄錄紀錄_$time';
}

/// [name] 是不是 [recordingFolderName] 產生的那種資料夾名稱。
///
/// 鄉民端清理留下來的暫時檔時，只進這種名稱的資料夾，不碰使用者其他的資料夾。
bool isRecordingFolderName(String name) => _recordingFolder.hasMatch(name);

final _recordingFolder = RegExp(r'抄錄紀錄_\d{2}(-\d{2}){5}$');

/// 一次抄錄裡第 [number] 張照片的檔名，從 1 開始。
///
/// 前面加上這次抄錄開始的時間：`2026_11_27_11_31_10_001.png`（年四位，其餘各兩位，
/// 用 `_` 連接）。這樣把好幾次抄錄的照片放進同一個資料夾也不會撞名，
/// 單看檔名就知道是哪一次拍的。沒給 [startedAt] 時只有流水號：`001.png`。
String shotFileName(int number, [DateTime? startedAt]) {
  final serial = number.toString().padLeft(3, '0');
  if (startedAt == null) return '$serial.png';
  String two(int value) => value.toString().padLeft(2, '0');
  final stamp = [
    startedAt.year.toString().padLeft(4, '0'),
    two(startedAt.month),
    two(startedAt.day),
    two(startedAt.hour),
    two(startedAt.minute),
    two(startedAt.second),
  ].join('_');
  return '${stamp}_$serial.png';
}

/// 鄉民端這一邊的抄錄狀態。
class ViewerRecording {
  String? _folder;
  DateTime? _startedAt;
  int _saved = 0;

  /// 已經用掉的流水號。通常等於存好的張數；有一張存檔等太久、不知道最後
  /// 有沒有寫成時，它的號碼也算用掉（見 [abandoned]）。
  int _number = 0;

  /// 這次抄錄已經收過的照片編號。照片卡住時看板端會補送，補送的那一張
  /// 可能其實已經收過了（只是回報沒送到），不能再存一次。
  final Set<int> _received = {};

  bool get active => _folder != null;

  /// 這次抄錄存放照片的資料夾。沒有在抄錄時是 null。
  String? get folder => _folder;

  /// 這次抄錄已經存了幾張。
  int get savedCount => _saved;

  /// 開始抄錄，照片存到 [folder]。[startedAt] 是這次抄錄開始的時間
  /// （跟資料夾名稱裡的是同一個），會加在每一張照片的檔名前面。
  void start(String folder, [DateTime? startedAt]) {
    if (active) throw StateError('已經在抄錄了，要先按「抄錄完了」');
    _folder = folder;
    _startedAt = startedAt;
    _saved = 0;
    _number = 0;
    _received.clear();
  }

  /// 收到編號 [shotId] 的照片。第一次收到回傳 true（要存）；
  /// 已經收過回傳 false（只要再回報一次收到，不要再存）。
  bool firstTime(int shotId) => _received.add(shotId);

  /// 下一張照片該用的檔名。
  String nextFileName() {
    if (!active) throw StateError('沒有在抄錄');
    return shotFileName(_number + 1, _startedAt);
  }

  /// 剛才那張存好了。
  void saved() {
    if (!active) return;
    _saved++;
    _number++;
  }

  /// 剛才那張存檔等太久，不等了，但它可能晚一點還是會寫成。這個檔名不能再給
  /// 下一張用，否則晚寫成的那張和下一張會互相蓋掉。存檔明確失敗（什麼都沒寫成）
  /// 不用呼叫這個，下一張照樣用同一個檔名。
  void abandoned() {
    if (active) _number++;
  }

  /// 抄錄完了。沒有在抄錄時不做任何事。
  void stop() => _folder = null;
}

/// 看板端這一邊：記錄每個鄉民端的名稱，以及哪些正在抄錄。
class BoardRecorders {
  final Map<String, String> _names = {};
  final Set<String> _recording = {};

  /// 每個鄉民端還沒回報「收到了」的照片，照編號排。畫面留著是為了補送：
  /// 鄉民端沒拿到時，看板端要能把同一張再給一次。
  final Map<String, Map<int, PendingShot>> _awaiting = {};

  /// 每個鄉民端「等太久、已經放棄」的照片編號。放棄之後它才回報收到的話，
  /// 照片其實是存下來了，還是要讓使用者知道（見 [shotConfirmed]）。
  final Map<String, Set<int>> _gaveUp = {};

  /// 每個鄉民端最多記幾張放棄過的照片。
  static const _gaveUpLimit = 50;

  /// 一個鄉民端加入了。
  ///
  /// 名稱是鄉民端自己報的，可能跟別人一樣。已經有人用了就在後面加編號
  /// （「阿明」「阿明（2）」），看板端的提示才分得出是哪一位。
  void joined(String viewerId, String name) {
    final taken = {
      for (final entry in _names.entries)
        if (entry.key != viewerId) entry.value,
    };
    var unique = name;
    for (var number = 2; taken.contains(unique); number++) {
      unique = '$name（$number）';
    }
    _names[viewerId] = unique;
  }

  /// 現在在場的鄉民端和它們顯示用的名稱（重複的已經加上編號），照加入的先後排。
  /// 看板端用它列出「誰正在看」。
  Map<String, String> get names => Map.unmodifiable(_names);

  /// 一個鄉民端離開了。它如果在抄錄，也跟著結束。
  void left(String viewerId) {
    _names.remove(viewerId);
    _recording.remove(viewerId);
    _awaiting.remove(viewerId);
    _gaveUp.remove(viewerId);
  }

  /// 鄉民端開始抄錄。還沒加入的鄉民端不算。
  void started(String viewerId) {
    if (_names.containsKey(viewerId)) _recording.add(viewerId);
  }

  /// 鄉民端抄錄完了。它還沒回報的照片不再等，也不會再補送：留著的話，
  /// 它下一次抄錄時接回連線，這些舊照片會被補送進新的那一次。
  void stopped(String viewerId) {
    _recording.remove(viewerId);
    _awaiting.remove(viewerId);
    _gaveUp.remove(viewerId);
  }

  /// 正在抄錄的鄉民端，拍照時要把照片傳給它們。
  Set<String> get recording => Set.unmodifiable(_recording);

  bool isRecording(String viewerId) => _recording.contains(viewerId);

  /// 編號 [shotId] 的照片傳給這個鄉民端了，等它回報收到。
  /// 有給 [frame] 的話留著，之後才能補送。
  void shotSent(String viewerId, int shotId, [RawFrame? frame]) {
    if (_names.containsKey(viewerId)) {
      _awaiting.putIfAbsent(viewerId, () => {})[shotId] = PendingShot._(
        shotId,
        frame,
      );
    }
  }

  /// 還沒被確認的照片總共佔多少記憶體。同一張傳給好幾個鄉民端只算一次，
  /// 因為它們共用同一份畫面。
  int get pendingBytes {
    final sizes = <int, int>{};
    for (final shots in _awaiting.values) {
      for (final shot in shots.values) {
        final frame = shot.frame;
        if (frame != null) sizes[shot.id] = frame.i420.length;
      }
    }
    return sizes.values.fold(0, (sum, size) => sum + size);
  }

  /// 再留一張 [bytes] 這麼大的照片，會不會超過上限（[maxPendingShotBytes]）。
  /// 會的話先用 [dropOldest] 騰出位置：新拍的比還沒送到的舊照片重要，不能擋著不給拍。
  bool hasRoomFor(int bytes) => pendingBytes + bytes <= maxPendingShotBytes;

  /// 放棄最舊的那一張還沒被確認的照片（所有還在等它的鄉民端都不再等），
  /// 把它佔的位置空出來。回傳沒收到它的鄉民端，用來告訴使用者；沒有照片可丟時是空的。
  List<({String viewerId, String name, int id})> dropOldest() {
    int? oldest;
    for (final shots in _awaiting.values) {
      for (final shot in shots.values) {
        if (shot.frame != null && (oldest == null || shot.id < oldest)) {
          oldest = shot.id;
        }
      }
    }
    if (oldest == null) return const [];
    final dropped = <({String viewerId, String name, int id})>[];
    for (final viewerId in _awaiting.keys.toList()) {
      final name = giveUp(viewerId, oldest);
      if (name != null) {
        dropped.add((viewerId: viewerId, name: name, id: oldest));
      }
    }
    return dropped;
  }

  /// 這個鄉民端接回來了：回傳要補送給它的照片（照編號），並各記一次補送。
  /// 已經補送過 [maxShotResends] 次的不再送，等時間到了由 [giveUp] 放棄。
  List<PendingShot> resend(String viewerId) {
    final shots = _awaiting[viewerId];
    if (shots == null) return const [];
    final ids = shots.keys.toList()..sort();
    return [
      for (final id in ids)
        if (shots[id]!.frame != null && shots[id]!._resends < maxShotResends)
          shots[id]!.._resends += 1,
    ];
  }

  /// 編號 [shotId] 的照片等太久了，不再等這個鄉民端。它還沒回報的話回傳它的名稱
  /// （用來告訴使用者誰沒收到）；已經回報過或已經離開就回傳 null。
  String? giveUp(String viewerId, int shotId) {
    if (_awaiting[viewerId]?.remove(shotId) == null) return null;
    final gaveUp = _gaveUp.putIfAbsent(viewerId, () => {})..add(shotId);
    if (gaveUp.length > _gaveUpLimit) {
      gaveUp.remove(gaveUp.reduce((a, b) => a < b ? a : b));
    }
    return _names[viewerId];
  }

  /// 鄉民端回報收到編號 [shotId] 的照片。真的傳過這一張給它、而且它還沒回報過，
  /// 才回傳它的名稱（用來顯示誰抄錄了）；其他情況回傳 null，不能顯示提示：
  /// 沒在抄錄的鄉民端、亂編的編號、重複回報，都不代表有人抄錄了。
  String? shotConfirmed(String viewerId, int shotId) {
    //
    // 已經放棄的那一張之後才回報，也算數（只算一次）：看板端說過它沒收到，
    // 但它其實存下來了，要讓使用者知道，才不會照著提示多拍一張重複的。
    final waited = _awaiting[viewerId]?.remove(shotId) != null;
    final late = !waited && (_gaveUp[viewerId]?.remove(shotId) ?? false);
    if (!waited && !late) return null;
    return _names[viewerId];
  }

  /// 鄉民端的名稱。不認得這個鄉民端時是 null。
  String? nameOf(String viewerId) => _names[viewerId];

  /// 全部清掉（不給看了、撤銷註冊）。
  void clear() {
    _names.clear();
    _recording.clear();
    _awaiting.clear();
    _gaveUp.clear();
  }
}

/// 一張送出去、還在等鄉民端回報的照片。
class PendingShot {
  PendingShot._(this.id, this.frame);

  final int id;

  /// 這張照片的畫面。沒有留（不打算補送）時是 null。
  final RawFrame? frame;
  int _resends = 0;

  /// 已經補送過幾次。
  int get resends => _resends;
}

/// 看板端顯示的提示：誰把這張照片存下來了。
String shotSavedNotice(String viewerName) => '$viewerName抄錄了這個內容';

/// 看板端顯示的提示：補送到最後，這位鄉民還是沒收到這一張。
String shotLostNotice(String viewerName) => '$viewerName沒收到這張，請再拍一次';
