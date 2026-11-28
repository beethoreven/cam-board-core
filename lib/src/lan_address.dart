/// 一張網路介面上的一個 IPv4 位址。
typedef InterfaceAddress = ({String interfaceName, String address});

/// 從手機的所有網路位址裡，挑出鄉民端連得到的那一個。
///
/// 手機同時可能有 Wi-Fi、自己開的熱點、行動網路的位址。鄉民端只能連到
/// 區域網路的位址，所以只挑私有網段，並且避開行動網路的介面。
/// 挑不到（例如沒連任何網路）時回傳 null。
String? pickLanAddress(Iterable<InterfaceAddress> candidates) {
  final usable = candidates
      .where((c) => _isPrivate(c.address) && !_isCellular(c.interfaceName))
      .toList();
  if (usable.isEmpty) return null;
  usable.sort(
    (a, b) => _rank(a.interfaceName).compareTo(_rank(b.interfaceName)),
  );
  return usable.first.address;
}

/// 私有網段：10.x.x.x、172.16～31.x.x、192.168.x.x。
bool _isPrivate(String address) {
  final parts = address.split('.').map(int.tryParse).toList();
  if (parts.length != 4 || parts.contains(null)) return false;
  final a = parts[0]!;
  final b = parts[1]!;
  return a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168);
}

/// 私有網段裡的哪一大段：10、172 或 192；不是私有網段時是 null。
int? _privateBlock(String address) =>
    _isPrivate(address) ? int.parse(address.split('.').first) : null;

/// 這台裝置在區域網路（Wi-Fi、熱點）上的所有位址，不含行動網路的。
List<String> lanAddressesOf(Iterable<InterfaceAddress> candidates) => [
  for (final c in candidates)
    if (_isPrivate(c.address) && !_isCellular(c.interfaceName)) c.address,
];

/// Android 行動網路的介面名稱（rmnet、ccmni、pdp 開頭）。
bool _isCellular(String name) =>
    name.startsWith('rmnet') ||
    name.startsWith('ccmni') ||
    name.startsWith('pdp');

/// 數字越小越優先：Wi-Fi 與熱點的介面排在其他介面前面。
int _rank(String name) {
  const wifiPrefixes = ['wlan', 'ap', 'swlan', 'softap', 'en'];
  return wifiPrefixes.any(name.startsWith) ? 0 : 1;
}

/// 連進來的對方是不是在區域網路上：私有網段、同一台裝置（127.x）、
/// 或沒有 DHCP 時自動取得的位址（169.254.x.x）。
///
/// 看板端的伺服器開在手機的所有網路介面上（位址會隨著換網路而變，沒辦法只綁一個），
/// 所以改成檢查對方的位址：從行動網路那一側連進來的不收。
///
/// 有給 [localAddresses]（這台裝置自己在 Wi-Fi／熱點上的位址，見
/// [lanAddressesOf]）時再多擋一種：對方的私有網段跟我們任何一個區域網路位址都
/// 不是同一大段（10.x、172.16～31.x、192.168.x 各算一大段）。有些電信業者給
/// 手機的行動網路位址也是 10.x，光看「是不是私有網段」分不出來。只比大段、
/// 不比到更細，是因為學校這類網路常常分成好幾個小網段，電腦和手機不一定同一段。
bool isLanPeer(String address, {Iterable<String>? localAddresses}) {
  // 有些系統會把 IPv4 的對方寫成 ::ffff:192.168.1.5。
  final text = address.startsWith('::ffff:') ? address.substring(7) : address;
  if (_isPrivate(text)) {
    if (localAddresses == null) return true;
    final block = _privateBlock(text);
    return localAddresses.any((local) => _privateBlock(local) == block);
  }
  final parts = text.split('.').map(int.tryParse).toList();
  if (parts.length != 4 || parts.contains(null)) return false;
  return parts[0] == 127 || (parts[0] == 169 && parts[1] == 254);
}
