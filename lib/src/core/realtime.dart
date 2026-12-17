import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'errors.dart';

/// One Server-Sent Events message: the `event:` field ("message" when
/// absent), the joined `data:` lines and the last `id:` seen.
class SseMessage {
  const SseMessage({this.event = 'message', required this.data, this.id});

  final String event;
  final String data;
  final String? id;

  @override
  bool operator ==(Object other) =>
      other is SseMessage &&
      other.event == event &&
      other.data == data &&
      other.id == id;

  @override
  int get hashCode => Object.hash(event, data, id);

  @override
  String toString() => 'SseMessage($event, $data, $id)';
}

/// Incremental SSE wire parser: feed it bytes as they arrive, it returns the
/// complete messages. Handles LF, CRLF and CR line ends (also a CRLF split
/// across two chunks), comment lines (`:` — the gateway's keep-alives),
/// multi-line `data:` (joined with "\n") and the one space after a colon.
/// `retry:` is ignored: the client owns its reconnect policy.
class SseLineParser {
  final List<int> _buffer = [];
  bool _heldCr = false;
  String _event = 'message';
  final List<String> _dataLines = [];
  String? _lastId;

  /// Feeds one chunk; returns the messages it completed.
  List<SseMessage> feed(List<int> chunk) {
    final out = <SseMessage>[];
    for (final b in chunk) {
      if (_heldCr) {
        _heldCr = false;
        if (b == 0x0A) continue; // CRLF: the LF ends the line the CR ended
      }
      if (b == 0x0A) {
        _line(out);
      } else if (b == 0x0D) {
        _line(out);
        _heldCr = true;
      } else {
        _buffer.add(b);
      }
    }
    return out;
  }

  /// Ends the stream: a last line without a line end is still read.
  List<SseMessage> finish() {
    final out = <SseMessage>[];
    if (_buffer.isNotEmpty) _line(out);
    return out;
  }

  void _line(List<SseMessage> out) {
    final text = utf8.decode(_buffer, allowMalformed: true);
    _buffer.clear();
    if (text.isEmpty) {
      if (_dataLines.isNotEmpty || _event != 'message') {
        out.add(SseMessage(
            event: _event, data: _dataLines.join('\n'), id: _lastId));
      }
      _event = 'message';
      _dataLines.clear();
      return;
    }
    if (text.startsWith(':')) return;
    final colon = text.indexOf(':');
    final field = colon < 0 ? text : text.substring(0, colon);
    var value = colon < 0 ? '' : text.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'event':
        _event = value;
      case 'data':
        _dataLines.add(value);
      case 'id':
        _lastId = value;
    }
  }
}

/// One gateway frame: the name after `cmd.` (`onConnect`,
/// `picture.progress`, …) and the decoded JSON body.
class SseFrame {
  const SseFrame(this.command, this.body);
  final String? command;
  final Object? body;
}

/// Reads one SSE message the way the gateway (ServiceStack server events)
/// writes it: `data: <selector> <json>`, where the selector is `cmd.<name>`
/// or `<channel>@cmd.<name>`. A bare JSON `data:` (selector in `event:`) is
/// accepted too. Null when the body is not JSON.
SseFrame? parseSseFrame(SseMessage message) {
  final data = message.data.trimLeft();
  var selector = message.event;
  var json = data;
  if (!data.startsWith('{') && !data.startsWith('[')) {
    final space = data.indexOf(' ');
    if (space <= 0) return null;
    selector = data.substring(0, space);
    json = data.substring(space + 1);
  }
  Object? body;
  try {
    body = jsonDecode(json);
  } on FormatException {
    return null;
  }
  final at = selector.lastIndexOf('@');
  final cmd = at >= 0 ? selector.substring(at + 1) : selector;
  return SseFrame(cmd.startsWith('cmd.') ? cmd.substring(4) : null, body);
}

/// One realtime event, as the gateway sends it to an app user (its
/// `RealtimeEnvelope`). A workflow `sse.publish` step sends:
///
/// ```json
/// { "channel": "inapp", "eventName": "picture.progress", "projectId": "pr_…",
///   "notificationId": null, "createdAtUtc": "2026-12-17T10:00:00.0000000Z",
///   "payload": { "type": "event",
///                "data": { "workflowId": "wf_…", "runId": "wfr_…", "stepId": "progress",
///                          "pictureId": "pic-7", "percent": "40" } } }
/// ```
class NorbixRealtimeEvent {
  const NorbixRealtimeEvent({
    required this.name,
    this.channel = 'inapp',
    this.projectId = '',
    this.notificationId,
    this.createdAt = '',
    this.type,
    this.data = const {},
    this.payload,
  });

  /// The event name (`eventName`), e.g. `picture.progress`. A workflow step
  /// with no event name sends `workflow.step.{stepId}`.
  final String name;

  /// The channel family: `inapp` for events sent to a user or to everyone.
  final String channel;
  final String projectId;

  /// Set when the event was also stored in the user's inbox (`persist`).
  final String? notificationId;

  /// When the gateway sent it, ISO-8601 text.
  final String createdAt;

  /// `payload.type` (`event` unless the sender set `payloadType`).
  final String? type;

  /// The values: `payload.data` (workflow / trigger events: the mapped
  /// tokens, plus `workflowId`, `runId`, `stepId` or `sourceEvent`), or the
  /// payload's own fields for typed payloads with no `data`. Mapped token
  /// values are text.
  final Map<String, dynamic> data;

  /// The whole payload as sent.
  final Map<String, dynamic>? payload;

  /// `data[key]` as text, or null.
  String? string(String key) => data[key]?.toString();

  /// Reads an envelope; null when it has no `eventName`.
  static NorbixRealtimeEvent? fromEnvelope(Object? envelope) {
    if (envelope is! Map) return null;
    final name = envelope['eventName'];
    if (name is! String) return null;
    final rawPayload = envelope['payload'];
    final payload =
        rawPayload is Map ? Map<String, dynamic>.from(rawPayload) : null;
    final rawData = payload?['data'];
    final data = rawData is Map
        ? Map<String, dynamic>.from(rawData)
        : payload == null
            ? <String, dynamic>{}
            : (Map<String, dynamic>.from(payload)..remove('type'));
    return NorbixRealtimeEvent(
      name: name,
      channel: envelope['channel']?.toString() ?? '',
      projectId: envelope['projectId']?.toString() ?? '',
      notificationId: envelope['notificationId']?.toString(),
      createdAt: envelope['createdAtUtc']?.toString() ?? '',
      type: payload?['type']?.toString(),
      data: data,
      payload: payload,
    );
  }

  @override
  String toString() => 'NorbixRealtimeEvent($name, $data)';
}

/// Connection state of [NorbixRealtimeClient].
enum NorbixRealtimeStatus {
  connecting,
  open,
  reconnecting,

  /// The gateway answered 401 / 403 / 404 on connect: the client stops and
  /// does not reconnect.
  refused,
  closed,
}

/// Reconnect backoff: exponential with full jitter.
class NorbixRealtimeReconnect {
  const NorbixRealtimeReconnect({
    this.enabled = true,
    this.baseDelay = const Duration(milliseconds: 500),
    this.maxDelay = const Duration(seconds: 10),
  });

  final bool enabled;
  final Duration baseDelay;
  final Duration maxDelay;

  /// The longest wait before attempt [attempt] (0-based).
  Duration ceiling(int attempt) {
    final ms = baseDelay.inMilliseconds * math.pow(2, math.min(attempt, 30));
    return Duration(
        milliseconds: math
            .min(maxDelay.inMilliseconds.toDouble(), ms.toDouble())
            .toInt());
  }
}

/// Channel names the gateway authorizes (`project:{projectId}:{family}`).
abstract final class NorbixRealtimeChannels {
  /// `project:{projectId}:inapp` — events a workflow or trigger sends to
  /// everyone (`ToAll`). Events for one user need no channel.
  static String inApp(String projectId) => 'project:$projectId:inapp';

  static String project(String projectId, String family) =>
      'project:$projectId:$family';

  /// `ai-chat:{projectId}:{authId}` — the signed-in user's own AI chat channel.
  static String aiChat(String projectId, String authId) =>
      'ai-chat:$projectId:$authId';
}

/// A request for a realtime route, built from the client's config.
class RealtimeRequest {
  const RealtimeRequest(this.url, this.method, this.headers);
  final Uri url;
  final String method;
  final Map<String, String> headers;
}

/// Builds the request for a realtime route (credentials, host, headers) from
/// the client's current config.
typedef RealtimeRequestFactory = RealtimeRequest Function(
    String path, String method, Map<String, String> query);

/// An open stream: its HTTP status and its body.
class SseOpenedStream {
  SseOpenedStream(this.status, this.body, this.cancel);
  final int status;
  final Stream<List<int>> body;

  /// Stops the request (the body ends).
  final void Function() cancel;
}

/// The network seam of [NorbixRealtimeClient]. Tests replace it.
abstract class SseConnector {
  /// Opens [request]; completes once the response headers arrived.
  Future<SseOpenedStream> open(RealtimeRequest request);

  /// A short call (heartbeat, unregister); returns the HTTP status.
  Future<int> send(RealtimeRequest request);
}

/// `package:http` implementation: one client per stream, closed to stop it.
/// On the Dart VM and Flutter (iOS, Android, desktop) the body streams as it
/// arrives. The browser client of `package:http` buffers the whole response,
/// so on Flutter web pass a streaming client (e.g. `package:fetch_client`)
/// as [newClient].
class HttpSseConnector implements SseConnector {
  HttpSseConnector({http.Client Function()? newClient})
      : _newClient = newClient ?? http.Client.new;

  final http.Client Function() _newClient;

  @override
  Future<SseOpenedStream> open(RealtimeRequest request) async {
    final client = _newClient();
    final req = http.Request(request.method, request.url)
      ..headers.addAll(request.headers);
    try {
      final response = await client.send(req);
      return SseOpenedStream(
          response.statusCode, response.stream, () => client.close());
    } catch (_) {
      client.close();
      rethrow;
    }
  }

  @override
  Future<int> send(RealtimeRequest request) async {
    final client = _newClient();
    try {
      final req = http.Request(request.method, request.url)
        ..headers.addAll(request.headers);
      final response =
          await client.send(req).timeout(const Duration(seconds: 30));
      await response.stream.drain<void>();
      return response.statusCode;
    } finally {
      client.close();
    }
  }
}

/// Receives realtime events over Server-Sent Events: what a workflow
/// `sse.publish` step or a trigger's SSE action sends to the signed-in user.
///
/// ```dart
/// final realtime = api.realtime();                // this user's own events
/// realtime.on('picture.progress', (e) => print(e.string('percent')));
/// await realtime.connect();                       // completes once the stream is open
/// // …
/// await realtime.close();
/// ```
///
/// Or as a `Stream` (Flutter: `StreamBuilder`):
///
/// ```dart
/// realtime.events.where((e) => e.name == 'picture.progress').listen(...);
/// ```
///
/// - Events for one user (`ToCurrentUser`, `ToSpecifiedUsers`) need no
///   channel; add [NorbixRealtimeChannels.inApp] to also get `ToAll` events.
/// - The client keeps the subscription alive (the gateway drops one that
///   sends no heartbeat for 30 s) and reconnects with backoff. A 401 / 403 /
///   404 on connect is final: status `refused`, [connect] throws a
///   [NorbixError] with the gateway's code, no retry.
/// - No replay: read the current state once the status is `open`.
class NorbixRealtimeClient {
  NorbixRealtimeClient({
    required RealtimeRequestFactory requests,
    this.channels = const [],
    this.reconnect = const NorbixRealtimeReconnect(),
    SseConnector? connector,
    Future<void> Function(Duration)? sleep,
    Duration Function(Duration ceiling)? jitter,
  })  : _requests = requests,
        _connector = connector ?? HttpSseConnector(),
        _sleep = sleep ?? Future<void>.delayed,
        _jitter = jitter ??
            ((c) => Duration(
                milliseconds: c.inMilliseconds <= 0
                    ? 0
                    : _random.nextInt(c.inMilliseconds + 1)));

  static final _random = math.Random();
  static const _defaultHeartbeat = Duration(seconds: 5);

  final RealtimeRequestFactory _requests;
  final SseConnector _connector;
  final Future<void> Function(Duration) _sleep;
  final Duration Function(Duration) _jitter;

  /// Channels joined on connect; none = only the user's own events.
  final List<String> channels;
  final NorbixRealtimeReconnect reconnect;

  final List<void Function(NorbixRealtimeEvent)> _handlers = [];
  final Map<String, List<void Function(NorbixRealtimeEvent)>> _named = {};
  final List<void Function(NorbixRealtimeStatus)> _statusHandlers = [];
  final List<void Function(Object)> _errorHandlers = [];
  final StreamController<NorbixRealtimeEvent> _events =
      StreamController.broadcast();

  NorbixRealtimeStatus _status = NorbixRealtimeStatus.closed;
  bool _closed = true;
  bool _running = false;
  int _attempt = 0;
  String? _lastEventId;
  String? _subscriptionId;
  SseOpenedStream? _current;
  void Function()? _heartbeatStop;
  bool _heartbeatBusy = false;
  Completer<void>? _firstOpen;

  /// Every event, as a broadcast stream.
  Stream<NorbixRealtimeEvent> get events => _events.stream;

  /// The connection state.
  NorbixRealtimeStatus get status => _status;

  /// Every event, whatever its name.
  NorbixRealtimeClient onMessage(void Function(NorbixRealtimeEvent) handler) {
    _handlers.add(handler);
    return this;
  }

  /// Events with one name, e.g. `picture.progress`.
  NorbixRealtimeClient on(
      String eventName, void Function(NorbixRealtimeEvent) handler) {
    _named.putIfAbsent(eventName, () => []).add(handler);
    return this;
  }

  /// Events of the `inapp` channel family (everything a workflow or trigger sends).
  NorbixRealtimeClient onInApp(void Function(NorbixRealtimeEvent) handler) =>
      onMessage((e) {
        if (e.channel == 'inapp') handler(e);
      });

  /// Connection state changes.
  NorbixRealtimeClient onStatus(void Function(NorbixRealtimeStatus) handler) {
    _statusHandlers.add(handler);
    return this;
  }

  /// Each failed attempt (before a reconnect) and a refusal.
  NorbixRealtimeClient onError(void Function(Object) handler) {
    _errorHandlers.add(handler);
    return this;
  }

  /// Opens the stream. Completes once it is open; it then keeps running (and
  /// reconnecting) until [close]. Throws, without retry, when the gateway
  /// refuses the subscription (401 / 403 / 404) before it opened, and with
  /// the first error when reconnect is off. [close] before it opened
  /// completes it.
  Future<void> connect() {
    if (_running && !_closed) return _firstOpen!.future;
    _closed = false;
    _running = true;
    _attempt = 0;
    final firstOpen = _firstOpen = Completer<void>();
    unawaited(_runLoop());
    return firstOpen.future;
  }

  /// Stops the stream for good (no reconnect) and tells the gateway.
  Future<void> close() async {
    _closed = true;
    _stopHeartbeat();
    final id = _subscriptionId;
    _subscriptionId = null;
    _current?.cancel();
    _current = null;
    _setStatus(NorbixRealtimeStatus.closed);
    _settle();
    if (id != null) {
      try {
        await _connector
            .send(_requests('/event-unregister', 'POST', {'id': id}));
      } catch (_) {
        // best effort: the gateway drops an idle subscription anyway
      }
    }
  }

  Future<void> _runLoop() async {
    try {
      while (!_closed) {
        _setStatus(_attempt == 0
            ? NorbixRealtimeStatus.connecting
            : NorbixRealtimeStatus.reconnecting);
        try {
          await _readOnce();
        } catch (e) {
          if (_closed) break;
          for (final h in List.of(_errorHandlers)) {
            _safe(() => h(e));
          }
          if (e is NorbixError &&
              (const {401, 403, 404}.contains(e.status) ||
                  e.code == 'NORBIX_NOT_AUTHENTICATED')) {
            // Refused (or no session to send): a retry repeats the same answer.
            _closed = true;
            _stopHeartbeat();
            _setStatus(NorbixRealtimeStatus.refused);
            _settle(e);
            return;
          }
          if (!reconnect.enabled) _settle(e);
        }
        _stopHeartbeat();
        _subscriptionId = null;
        _current = null;
        if (_closed) break;
        if (!reconnect.enabled) {
          _closed = true;
          _setStatus(NorbixRealtimeStatus.closed);
          _settle(NorbixError(
              message: 'The realtime stream ended before it opened.',
              code: 'NORBIX_REALTIME_ENDED'));
          break;
        }
        await _sleep(_jitter(reconnect.ceiling(_attempt)));
        _attempt++;
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _readOnce() async {
    final request = _requests('/event-stream', 'GET',
        channels.isEmpty ? const {} : {'channels': channels.join(',')});
    request.headers['accept'] = 'text/event-stream';
    request.headers['cache-control'] = 'no-cache';
    if (_lastEventId != null) request.headers['last-event-id'] = _lastEventId!;

    final opened = await _connector.open(request);
    if (_closed) {
      opened.cancel();
      return;
    }
    _current = opened;

    if (opened.status < 200 || opened.status > 299) {
      final bytes = <int>[];
      try {
        await for (final chunk in opened.body) {
          bytes.addAll(chunk);
        }
      } catch (_) {}
      opened.cancel();
      throw _errorOf(opened.status, utf8.decode(bytes, allowMalformed: true));
    }

    _attempt = 0;
    _setStatus(NorbixRealtimeStatus.open);
    _settle();

    final parser = SseLineParser();
    try {
      await for (final chunk in opened.body) {
        for (final m in parser.feed(chunk)) {
          _dispatch(m);
        }
      }
    } catch (e) {
      // A stream we stopped ourselves (failed heartbeat, close) is not an error.
      if (!identical(_current, opened) || _closed) return;
      rethrow;
    }
    for (final m in parser.finish()) {
      _dispatch(m);
    }
  }

  void _dispatch(SseMessage message) {
    if (message.id != null) _lastEventId = message.id;
    final frame = parseSseFrame(message);
    if (frame == null) return;
    if (frame.command == 'onConnect') {
      final args = frame.body;
      if (args is Map) _startHeartbeat(args);
      return;
    }
    final event = NorbixRealtimeEvent.fromEnvelope(frame.body);
    if (event == null) return;
    for (final h in List.of(_handlers)) {
      _safe(() => h(event));
    }
    for (final h in List.of(_named[event.name] ?? const [])) {
      _safe(() => h(event));
    }
    if (!_events.isClosed) _events.add(event);
  }

  void _startHeartbeat(Map<dynamic, dynamic> args) {
    _stopHeartbeat();
    final id = args['id']?.toString();
    if (id == null || id.isEmpty) return;
    _subscriptionId = id;
    final asked = double.tryParse('${args['heartbeatIntervalMs']}') ?? 0;
    final interval =
        asked > 0 ? Duration(milliseconds: asked.toInt()) : _defaultHeartbeat;
    final stream = _current;
    // Driven by the injected sleep, so tests control time.
    var running = true;
    _heartbeatStop = () => running = false;
    () async {
      while (running && !_closed) {
        await _sleep(interval);
        if (!running || _closed) return;
        if (_heartbeatBusy) continue;
        _heartbeatBusy = true;
        try {
          final status = await _connector
              .send(_requests('/event-heartbeat', 'POST', {'id': id}));
          if (status < 200 || status > 299) {
            // The gateway no longer knows this subscription: open a new one.
            running = false;
            if (identical(_current, stream)) {
              _current = null;
              stream?.cancel();
            }
            return;
          }
        } catch (_) {
          // a missed heartbeat is retried at the next tick
        } finally {
          _heartbeatBusy = false;
        }
      }
    }();
  }

  void _stopHeartbeat() {
    _heartbeatStop?.call();
    _heartbeatStop = null;
  }

  void _setStatus(NorbixRealtimeStatus s) {
    _status = s;
    for (final h in List.of(_statusHandlers)) {
      _safe(() => h(s));
    }
  }

  void _settle([Object? error]) {
    final c = _firstOpen;
    if (c == null || c.isCompleted) return;
    if (error == null) {
      c.complete();
    } else {
      c.completeError(error);
    }
  }

  static void _safe(void Function() f) {
    try {
      f();
    } catch (_) {}
  }

  static NorbixError _errorOf(int status, String body) {
    Object? parsed;
    try {
      parsed = jsonDecode(body);
    } catch (_) {}
    if (parsed is Map<String, dynamic>) {
      return NorbixError.fromBody(status: status, body: parsed);
    }
    return NorbixError.fromHttp(
        status: status,
        message: 'Request failed (HTTP $status)',
        code: 'HTTP_$status',
        body: body);
  }
}
