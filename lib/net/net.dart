import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const int kLanTcpPort = 48750;
const int kLanUdpPort = 48751;
const int kMaxPlayers = 4;

abstract class HostNet {
  void Function(int pid)? onJoin;
  void Function(int pid)? onLeave;
  void Function(int pid, Map m)? onMsg;
  String get info;
  void broadcast(Map m);
  void sendTo(int pid, Map m);
  Future<void> close();
}

abstract class ClientNet {
  void Function(Map m)? onMsg;
  void Function()? onClosed;
  void send(Map m);
  Future<void> close();
}

/// Holds the active multiplayer connection while moving from lobby to game.
class NetCtx {
  static HostNet? host;
  static ClientNet? client;
  static int myPid = 0;
  static void reset() {
    host?.close();
    client?.close();
    host = null;
    client = null;
    myPid = 0;
  }
}

// ---------------------------------------------------------------- LAN
class LanHost extends HostNet {
  ServerSocket? _srv;
  RawDatagramSocket? _udp;
  final Map<int, Socket> _socks = {};
  int _next = 1;
  final String hostName;
  String _info = '';
  LanHost(this.hostName);

  @override
  String get info => _info;

  static Future<LanHost> start(String name) async {
    final LanHost h = LanHost(name);
    h._srv = await ServerSocket.bind(InternetAddress.anyIPv4, kLanTcpPort, shared: true);
    h._srv!.listen(h._accept);
    try {
      h._udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, kLanUdpPort, reuseAddress: true);
      h._udp!.listen((RawSocketEvent e) {
        if (e == RawSocketEvent.read) {
          final Datagram? d = h._udp!.receive();
          if (d != null && utf8.decode(d.data, allowMalformed: true) == 'KJ?') {
            h._udp!.send(utf8.encode('KJ!$name'), d.address, d.port);
          }
        }
      });
    } catch (_) {}
    try {
      final List<NetworkInterface> ifs = await NetworkInterface.list(type: InternetAddressType.IPv4);
      final List<String> ips = [];
      for (final NetworkInterface i in ifs) {
        for (final InternetAddress a in i.addresses) {
          ips.add(a.address);
        }
      }
      h._info = ips.join(' / ');
    } catch (_) {}
    return h;
  }

  void _accept(Socket s) {
    if (_socks.length >= kMaxPlayers - 1) {
      s.destroy();
      return;
    }
    final int pid = _next++;
    _socks[pid] = s;
    try {
      s.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}
    sendTo(pid, {'t': 'pid', 'pid': pid});
    utf8.decoder.bind(s).transform(const LineSplitter()).listen((String line) {
      try {
        onMsg?.call(pid, jsonDecode(line) as Map);
      } catch (_) {}
    }, onDone: () {
      _socks.remove(pid);
      onLeave?.call(pid);
    }, onError: (Object e) {
      _socks.remove(pid);
      onLeave?.call(pid);
    });
    onJoin?.call(pid);
  }

  @override
  void broadcast(Map m) {
    final String line = '${jsonEncode(m)}\n';
    for (final Socket s in _socks.values) {
      try {
        s.write(line);
      } catch (_) {}
    }
  }

  @override
  void sendTo(int pid, Map m) {
    try {
      _socks[pid]?.write('${jsonEncode(m)}\n');
    } catch (_) {}
  }

  @override
  Future<void> close() async {
    for (final Socket s in _socks.values) {
      s.destroy();
    }
    _socks.clear();
    await _srv?.close();
    _udp?.close();
  }
}

class LanClient extends ClientNet {
  Socket? _s;

  static Future<LanClient> connect(String ip) async {
    final LanClient c = LanClient();
    c._s = await Socket.connect(ip, kLanTcpPort, timeout: const Duration(seconds: 4));
    try {
      c._s!.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}
    utf8.decoder.bind(c._s!).transform(const LineSplitter()).listen((String line) {
      try {
        c.onMsg?.call(jsonDecode(line) as Map);
      } catch (_) {}
    }, onDone: () => c.onClosed?.call(), onError: (Object e) => c.onClosed?.call());
    return c;
  }

  @override
  void send(Map m) {
    try {
      _s?.write('${jsonEncode(m)}\n');
    } catch (_) {}
  }

  @override
  Future<void> close() async {
    _s?.destroy();
  }
}

class LanFound {
  final String ip, name;
  LanFound(this.ip, this.name);
}

class LanScanner {
  static Future<List<LanFound>> scan({Duration wait = const Duration(milliseconds: 1800)}) async {
    final List<LanFound> found = [];
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
      sock.listen((RawSocketEvent e) {
        if (e == RawSocketEvent.read) {
          final Datagram? d = sock!.receive();
          if (d == null) return;
          final String s = utf8.decode(d.data, allowMalformed: true);
          if (s.startsWith('KJ!') && !found.any((LanFound f) => f.ip == d.address.address)) {
            found.add(LanFound(d.address.address, s.substring(3)));
          }
        }
      });
      final List<int> data = utf8.encode('KJ?');
      sock.send(data, InternetAddress('255.255.255.255'), kLanUdpPort);
      try {
        final List<NetworkInterface> ifs = await NetworkInterface.list(type: InternetAddressType.IPv4);
        for (final NetworkInterface i in ifs) {
          for (final InternetAddress a in i.addresses) {
            final List<String> p = a.address.split('.');
            if (p.length == 4) sock.send(data, InternetAddress('${p[0]}.${p[1]}.${p[2]}.255'), kLanUdpPort);
          }
        }
      } catch (_) {}
      await Future<void>.delayed(wait);
    } catch (_) {}
    sock?.close();
    return found;
  }
}

// ---------------------------------------------------------------- Online (relay server)
class WsHost extends HostNet {
  WebSocketChannel? _ch;
  final String room;
  WsHost(this.room);

  @override
  String get info => 'ROOM $room';

  static Future<WsHost> connect(String url, String room) async {
    final WsHost h = WsHost(room);
    final Uri u = Uri.parse(url).replace(queryParameters: {'room': room, 'role': 'host'});
    h._ch = IOWebSocketChannel.connect(u, pingInterval: const Duration(seconds: 15));
    await h._ch!.ready;
    h._ch!.stream.listen((dynamic raw) {
      try {
        final Map m = jsonDecode(raw as String) as Map;
        if (m.containsKey('_join')) {
          h.onJoin?.call(m['_join'] as int);
        } else if (m.containsKey('_leave')) {
          h.onLeave?.call(m['_leave'] as int);
        } else if (m.containsKey('_from')) {
          h.onMsg?.call(m['_from'] as int, m['m'] as Map);
        }
      } catch (_) {}
    });
    return h;
  }

  @override
  void broadcast(Map m) => _ch?.sink.add(jsonEncode({'_to': -1, 'm': m}));

  @override
  void sendTo(int pid, Map m) => _ch?.sink.add(jsonEncode({'_to': pid, 'm': m}));

  @override
  Future<void> close() async {
    await _ch?.sink.close();
  }
}

class WsClient extends ClientNet {
  WebSocketChannel? _ch;

  static Future<WsClient> connect(String url, String room) async {
    final WsClient c = WsClient();
    final Uri u = Uri.parse(url).replace(queryParameters: {'room': room, 'role': 'join'});
    c._ch = IOWebSocketChannel.connect(u, pingInterval: const Duration(seconds: 15));
    await c._ch!.ready;
    c._ch!.stream.listen((dynamic raw) {
      try {
        c.onMsg?.call(jsonDecode(raw as String) as Map);
      } catch (_) {}
    }, onDone: () => c.onClosed?.call(), onError: (Object e) => c.onClosed?.call());
    return c;
  }

  @override
  void send(Map m) => _ch?.sink.add(jsonEncode(m));

  @override
  Future<void> close() async {
    await _ch?.sink.close();
  }
}
