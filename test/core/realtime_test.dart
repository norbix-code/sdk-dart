import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:norbix/norbix_api.dart';
import 'package:test/test.dart';

/// The frames the gateway sends. The event line is the frame a real host sent in the gateway test
/// `SseUserChannelIsolationTests.A_Workflow_Event_Reaches_The_App_User_As_These_Frames`
/// (support case sup_3N1h97M7pWrRNZL4bHWw73); the onConnect line uses the keys and the timing
/// values (as text) that test captured. Ids and URLs are stand-ins. The Swift and Kotlin SDK tests use the same lines.
const onConnect =
    'data: cmd.onConnect {"id":"sub-1","userId":"usr_anna","isAuthenticated":"true","heartbeatIntervalMs":"5000","idleTimeoutMs":"30000","heartbeatUrl":"https://h/event-heartbeat?id=sub-1","unRegisterUrl":"https://h/event-unregister?id=sub-1"}';
const workflowEvent =
    'data: cmd.picture.progress {"channel":"inapp","eventName":"picture.progress","projectId":"pr_5XvmrTA6JVggZdmEE5bGdm","notificationId":null,"createdAtUtc":"2026-12-17T10:00:00.0000000Z","payload":{"type":"event","data":{"workflowId":"wf_5eyZVuvhi5ZqvIFuiSdW4","runId":"wfr_3dKA0KTahjevstCtUfs9Hw","stepId":"progress","pictureId":"pic-7","percent":"40"}}}';
const otherEvent =
    'data: cmd.order.paid {"channel":"inapp","eventName":"order.paid","projectId":"pr_5XvmrTA6JVggZdmEE5bGdm","notificationId":"ntf_1","createdAtUtc":"2026-12-17T10:00:01.0000000Z","payload":{"type":"event","data":{"sourceEvent":"OrderPaid","orderId":"o-1"}}}';

sealed class Script {}

class Fail extends Script {
  Fail(this.error);
  final Object error;
}

class Status extends Script {
  Status(this.code, this.body);
  final int code;
  final String body;
}

class Open extends Script {
  Open(this.chunks);
  final List<String> chunks;
}

/// A scripted network: each open takes the next script; send answers from a queue.
class FakeConnector implements SseConnector {
  FakeConnector(this.scripts, {List<int>? sendStatuses})
      : sendStatuses = sendStatuses ?? [];

  final List<Script> scripts;
  final List<int> sendStatuses;
  final opened = <RealtimeRequest>[];
  final sent = <RealtimeRequest>[];

  @override
  Future<SseOpenedStream> open(RealtimeRequest request) async {
    opened.add(request);
    final script = scripts.isEmpty ? Open([]) : scripts.removeAt(0);
    switch (script) {
      case Fail(:final error):
        throw error;
      case Status(:final code, :final body):
        return SseOpenedStream(code, Stream.value(utf8.encode(body)), () {});
      case Open(:final chunks):
        final controller = StreamController<List<int>>();
        for (final c in chunks) {
          controller.add(utf8.encode(c));
        }
        return SseOpenedStream(
            200, controller.stream, () => controller.close());
    }
  }

  @override
  Future<int> send(RealtimeRequest request) async {
    sent.add(request);
    return sendStatuses.isEmpty ? 200 : sendStatuses.removeAt(0);
  }
}

RealtimeRequest request(
        String path, String method, Map<String, String> query) =>
    RealtimeRequest(
      Uri.parse('https://pr-x.api.norbix.ai$path')
          .replace(queryParameters: query.isEmpty ? null : query),
      method,
      {'authorization': 'Bearer token-1'},
    );

Future<void> waitUntil(bool Function() condition) async {
  final end = DateTime.now().add(const Duration(seconds: 3));
  while (!condition() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  group('SSE parser', () {
    test('golden frames parse into a workflow event', () {
      final messages =
          SseLineParser().feed(utf8.encode('$onConnect\n\n$workflowEvent\n\n'));
      expect(messages, hasLength(2));
      final connect = parseSseFrame(messages[0])!;
      expect(connect.command, 'onConnect');
      expect((connect.body as Map)['heartbeatIntervalMs'], '5000');

      final frame = parseSseFrame(messages[1])!;
      expect(frame.command, 'picture.progress');
      final event = NorbixRealtimeEvent.fromEnvelope(frame.body)!;
      expect(event.name, 'picture.progress');
      expect(event.channel, 'inapp');
      expect(event.type, 'event');
      expect(event.notificationId, isNull);
      expect(event.string('percent'), '40');
      expect(event.data['workflowId'], 'wf_5eyZVuvhi5ZqvIFuiSdW4');
      expect(event.data['stepId'], 'progress');
      expect(event.data['pictureId'], 'pic-7');
    });

    test('CRLF split across chunks, comments and multi-line data', () {
      final parser = SseLineParser();
      final out = [
        ...parser.feed(utf8.encode(': keep-alive\r')),
        ...parser.feed(utf8.encode('\nid: 7\r\ndata: line one\r')),
        ...parser.feed(utf8.encode('\ndata: line two\r\n\r\n')),
      ];
      expect(out, [const SseMessage(data: 'line one\nline two', id: '7')]);
    });

    test('channel selector, bare JSON and non-JSON', () {
      expect(
          parseSseFrame(const SseMessage(
                  data:
                      'project:pr_x:inapp@cmd.order.new {"eventName":"order.new"}'))
              ?.command,
          'order.new');
      expect(
          parseSseFrame(
                  const SseMessage(event: 'cmd.x', data: '{"eventName":"x"}'))
              ?.command,
          'x');
      expect(parseSseFrame(const SseMessage(data: 'cmd.onHeartbeat not-json')),
          isNull);
    });

    test('backoff ceiling doubles up to the max', () {
      const r = NorbixRealtimeReconnect();
      expect([for (var i = 0; i < 7; i++) r.ceiling(i).inMilliseconds],
          [500, 1000, 2000, 4000, 8000, 10000, 10000]);
    });
  });

  group('NorbixRealtimeClient', () {
    late List<Duration> sleeps;

    NorbixRealtimeClient client(FakeConnector connector,
            {List<String> channels = const []}) =>
        NorbixRealtimeClient(
          requests: request,
          channels: channels,
          connector: connector,
          sleep: (d) {
            sleeps.add(d);
            return Future<void>.delayed(const Duration(milliseconds: 2));
          },
          jitter: (ceiling) => ceiling,
        );

    setUp(() => sleeps = []);

    test('routes events by name to handlers and the stream', () async {
      final connector = FakeConnector([
        Open(['$onConnect\n\n', '$workflowEvent\n\n$otherEvent\n\n'])
      ]);
      final realtime = client(connector);
      final progress = <String?>[];
      final all = <String>[];
      realtime.on('picture.progress', (e) => progress.add(e.string('percent')));
      realtime.onMessage((e) => all.add(e.name));
      final paid = realtime.events.firstWhere((e) => e.name == 'order.paid');

      await realtime.connect();
      final event = await paid.timeout(const Duration(seconds: 3));
      await realtime.close();

      expect(event.notificationId, 'ntf_1');
      expect(progress, ['40']);
      expect(all, ['picture.progress', 'order.paid']);
      expect(realtime.status, NorbixRealtimeStatus.closed);
    });

    test('reconnects with backoff after a network error and a 5xx', () async {
      final connector = FakeConnector([
        Fail(const SocketException('connection lost')),
        Status(502, 'bad gateway'),
        Open(['$workflowEvent\n\n']),
      ]);
      final statuses = <NorbixRealtimeStatus>[];
      final errors = <String>[];
      final realtime = client(connector)
        ..onStatus(statuses.add)
        ..onError((e) => errors.add(e is NorbixError ? e.code : 'network'));

      await realtime.connect();
      await realtime.close();

      expect(connector.opened, hasLength(3));
      expect(statuses, [
        NorbixRealtimeStatus.connecting,
        NorbixRealtimeStatus.reconnecting,
        NorbixRealtimeStatus.reconnecting,
        NorbixRealtimeStatus.open,
        NorbixRealtimeStatus.closed,
      ]);
      expect(errors, ['network', 'HTTP_502']);
      expect(sleeps.take(2).map((d) => d.inMilliseconds), [500, 1000],
          reason: 'full jitter up to base × 2^attempt');
    });

    test('a refusal is final and carries the gateway code', () async {
      const body =
          '{"responseStatus":{"errorCode":"AiChatChannelRefused","message":"Not your channel."}}';
      final connector = FakeConnector([Status(403, body)]);
      final statuses = <NorbixRealtimeStatus>[];
      final realtime = client(connector, channels: ['ai-chat:pr_x:usr_other'])
        ..onStatus(statuses.add);

      await expectLater(
          realtime.connect(),
          throwsA(isA<NorbixError>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.code, 'code', 'AiChatChannelRefused')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(connector.opened, hasLength(1), reason: 'never retried');
      expect(statuses,
          [NorbixRealtimeStatus.connecting, NorbixRealtimeStatus.refused]);
      expect(connector.opened.single.url.queryParameters['channels'],
          'ai-chat:pr_x:usr_other');
    });

    test(
        'heartbeats at the asked interval and reopens when the gateway forgets the subscription',
        () async {
      final connector = FakeConnector([
        Open(['$onConnect\n\n']),
        Open([]),
      ], sendStatuses: [
        200,
        404
      ]);
      final realtime = client(connector);
      await realtime.connect();
      await waitUntil(() => connector.opened.length == 2);
      await realtime.close();

      final beats = connector.sent
          .where((r) => r.url.path == '/event-heartbeat')
          .toList();
      expect(beats.length, greaterThanOrEqualTo(2));
      expect(beats.first.method, 'POST');
      expect(beats.first.url.queryParameters['id'], 'sub-1');
      expect(sleeps, contains(const Duration(seconds: 5)),
          reason: 'heartbeatIntervalMs 5000 → every 5 s');
      expect(connector.opened, hasLength(2),
          reason: 'a 404 heartbeat opens a new stream');
    });

    test('close unregisters the subscription', () async {
      final connector = FakeConnector([
        Open(['$onConnect\n\n'])
      ]);
      final realtime = client(connector);
      await realtime.connect();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await realtime.close();
      final unregister =
          connector.sent.firstWhere((r) => r.url.path == '/event-unregister');
      expect(unregister.url.queryParameters['id'], 'sub-1');
    });

    test('the stream request asks for events', () async {
      final connector = FakeConnector([Open([])]);
      final realtime =
          client(connector, channels: [NorbixRealtimeChannels.inApp('pr_x')]);
      await realtime.connect();
      await realtime.close();
      final sent = connector.opened.single;
      expect(sent.url.path, '/event-stream');
      expect(sent.url.queryParameters['channels'], 'project:pr_x:inapp');
      expect(sent.headers['accept'], 'text/event-stream');
      expect(sent.headers['authorization'], 'Bearer token-1');
    });
  });

  group('NorbixApi.realtime', () {
    test('the stream uses the project host and the current session', () async {
      final api = NorbixApi(
        config: NorbixConfig(
            baseUrl: kNorbixApiDefaultBaseUrl, bearerToken: 'old-token'),
        projectId: 'pr_5XvmrTA6JVggZdmEE5bGdm',
        env: 'TEST',
        region: 'nb-eu-germany',
      );
      final connector = FakeConnector([Open([])]);
      final realtime =
          api.realtime(channels: ['project:pr_x:inapp'], connector: connector);
      api.setBearerToken('renewed-token');
      await realtime.connect();
      await realtime.close();
      final request = connector.opened.single;
      expect(request.url.host,
          'pr-022c4aca9f9e4df787ab0a20c83c44b6.api.norbix.ai');
      expect(request.url.path, '/event-stream');
      expect(request.url.queryParameters['channels'], 'project:pr_x:inapp');
      expect(request.headers['authorization'], 'Bearer renewed-token');
      expect(request.headers['norbix-project-id'], 'pr_5XvmrTA6JVggZdmEE5bGdm');
      expect(request.headers['norbix-env'], 'TEST');
      expect(request.headers['nb-region'], 'nb-eu-germany');
    });

    test('no session, no stream: final, not retried', () async {
      final api = NorbixApi(projectId: 'pr_5XvmrTA6JVggZdmEE5bGdm');
      final connector = FakeConnector([]);
      final realtime = api.realtime(connector: connector);
      await expectLater(
          realtime.connect(),
          throwsA(isA<NorbixError>()
              .having((e) => e.code, 'code', 'NORBIX_NOT_AUTHENTICATED')));
      expect(realtime.status, NorbixRealtimeStatus.refused);
      expect(connector.opened, isEmpty);
    });
  });
}
