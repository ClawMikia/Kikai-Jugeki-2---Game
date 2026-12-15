// Kikai Jugeki 2 online relay server.
// Run on any machine reachable by your players:
//   dart run server/relay_server.dart 8080
// Then in the game: Multiplayer > Online, enter ws://<server-ip>:8080 and a room code.
import 'dart:convert';
import 'dart:io';

class _Room {
  WebSocket? host;
  final Map<int, WebSocket> clients = {};
  int next = 1;
}

final Map<String, _Room> rooms = {};

Future<void> main(List<String> args) async {
  final int port = args.isNotEmpty ? int.parse(args[0]) : 8080;
  final HttpServer server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  stdout.writeln('Kikai Jugeki 2 relay listening on port $port');
  await for (final HttpRequest req in server) {
    if (WebSocketTransformer.isUpgradeRequest(req)) {
      final WebSocket ws = await WebSocketTransformer.upgrade(req);
      _handle(ws, req.uri.queryParameters);
    } else {
      req.response
        ..statusCode = 200
        ..write('Kikai Jugeki 2 relay OK')
        ..close();
    }
  }
}

void _handle(WebSocket ws, Map<String, String> q) {
  final String code = (q['room'] ?? '').toUpperCase();
  final String role = q['role'] ?? 'join';
  if (code.isEmpty) {
    ws.close();
    return;
  }
  if (role == 'host') {
    final _Room? old = rooms[code];
    if (old != null && old.host != null && old.host!.closeCode == null) {
      ws.add(jsonEncode({'t': 'err', 'm': 'room exists'}));
      ws.close();
      return;
    }
    final _Room room = _Room()..host = ws;
    rooms[code] = room;
    stdout.writeln('room $code opened');
    ws.listen((dynamic raw) {
      try {
        final Map m = jsonDecode(raw as String) as Map;
        final int to = m['_to'] as int;
        final String out = jsonEncode(m['m']);
        if (to < 0) {
          for (final WebSocket c in room.clients.values) {
            c.add(out);
          }
        } else {
          room.clients[to]?.add(out);
        }
      } catch (_) {}
    }, onDone: () {
      for (final WebSocket c in room.clients.values) {
        c.add(jsonEncode({'t': 'closed'}));
        c.close();
      }
      rooms.remove(code);
      stdout.writeln('room $code closed');
    });
  } else {
    final _Room? room = rooms[code];
    if (room == null || room.host == null) {
      ws.add(jsonEncode({'t': 'err', 'm': 'room not found'}));
      ws.close();
      return;
    }
    if (room.clients.length >= 3) {
      ws.add(jsonEncode({'t': 'err', 'm': 'room full'}));
      ws.close();
      return;
    }
    final int pid = room.next++;
    room.clients[pid] = ws;
    ws.add(jsonEncode({'t': 'pid', 'pid': pid}));
    room.host!.add(jsonEncode({'_join': pid}));
    ws.listen((dynamic raw) {
      try {
        room.host?.add(jsonEncode({'_from': pid, 'm': jsonDecode(raw as String)}));
      } catch (_) {}
    }, onDone: () {
      room.clients.remove(pid);
      room.host?.add(jsonEncode({'_leave': pid}));
    });
  }
}
