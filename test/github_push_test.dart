import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:disney_cars_diecast_collector/data/contribution_push.dart';
import 'package:disney_cars_diecast_collector/data/dev_settings.dart';
import 'package:disney_cars_diecast_collector/data/github_service.dart';

/// The push is the one part of the app that writes somewhere other people can
/// see, and the one part that carries a credential. Both halves are pinned
/// here against a stub GitHub rather than the real one.
void main() {
  const target = GitHubTarget(
    owner: 'MiguelDLM',
    repo: 'cars-collector',
    branch: 'main',
    path: 'tools/source/app_edits.json',
  );

  /// A GitHub that accepts everything, recording what it was asked to do.
  MockClient happyGitHub(List<http.Request> log) => MockClient((req) async {
        log.add(req);
        final path = req.url.path;
        if (path.endsWith('/git/ref/heads/main')) {
          return http.Response(
              jsonEncode({
                'object': {'sha': 'base000'}
              }),
              200);
        }
        if (path.contains('/git/commits/base000')) {
          return http.Response(
              jsonEncode({
                'tree': {'sha': 'tree000'}
              }),
              200);
        }
        if (path.endsWith('/git/blobs')) {
          return http.Response(jsonEncode({'sha': 'blob${log.length}'}), 201);
        }
        if (path.endsWith('/git/trees')) {
          return http.Response(jsonEncode({'sha': 'tree111'}), 201);
        }
        if (path.endsWith('/git/commits')) {
          return http.Response(jsonEncode({'sha': 'c0ffee1234567890'}), 201);
        }
        if (path.endsWith('/git/refs/heads/main')) {
          return http.Response(jsonEncode({'ref': 'refs/heads/main'}), 200);
        }
        return http.Response('{"message":"unexpected ${req.method} $path"}', 500);
      });

  test('a contribution lands as exactly one commit', () async {
    final log = <http.Request>[];
    final result = await GitHubService(client: happyGitHub(log)).pushFiles(
      target: target,
      token: 'test-token',
      files: [
        RepoFile.text('tools/source/app_edits.json', '{"format":"x"}'),
        const RepoFile('tools/source/app_photos/a.jpg', [1, 2, 3]),
      ],
      commitMessage: 'test',
      es: false,
    );

    expect(result.ok, isTrue, reason: result.message);
    expect(result.sha, 'c0ffee1234567890');
    expect(result.commitUrl, contains('MiguelDLM/cars-collector/commit/'));

    // Two blobs, one tree, one commit, one ref move: the whole contribution
    // arrives together or not at all.
    expect(log.where((r) => r.url.path.endsWith('/git/blobs')).length, 2);
    expect(log.where((r) => r.url.path.endsWith('/git/commits')
        && r.method == 'POST').length, 1);
    expect(log.where((r) => r.method == 'PATCH').length, 1);
  });

  test('the new tree is layered on the branch, not substituted for it',
      () async {
    final log = <http.Request>[];
    await GitHubService(client: happyGitHub(log)).pushFiles(
      target: target,
      token: 'test-token',
      files: [RepoFile.text('a.json', '{}')],
      commitMessage: 'test',
      es: false,
    );

    final tree = log.firstWhere((r) => r.url.path.endsWith('/git/trees'));
    final body = jsonDecode(tree.body) as Map<String, dynamic>;
    expect(body['base_tree'], 'tree000',
        reason: 'without base_tree the commit would delete every other file '
            'in the repository');
  });

  test('the branch is moved without force', () async {
    final log = <http.Request>[];
    await GitHubService(client: happyGitHub(log)).pushFiles(
      target: target,
      token: 'test-token',
      files: [RepoFile.text('a.json', '{}')],
      commitMessage: 'test',
      es: false,
    );
    final patch = log.firstWhere((r) => r.method == 'PATCH');
    expect((jsonDecode(patch.body) as Map)['force'], isFalse,
        reason: "a force push would discard somebody else's commit");
  });

  test('the token travels only in the Authorization header', () async {
    final log = <http.Request>[];
    await GitHubService(client: happyGitHub(log)).pushFiles(
      target: target,
      token: 'super-secret-token',
      files: [RepoFile.text('a.json', '{}')],
      commitMessage: 'test',
      es: false,
    );
    for (final r in log) {
      expect(r.url.toString(), isNot(contains('super-secret-token')),
          reason: 'a token in a URL ends up in server logs and history');
      expect(r.body, isNot(contains('super-secret-token')));
      expect(r.headers['Authorization'], 'Bearer super-secret-token');
    }
  });

  test('progress is reported over every step, ending at one', () async {
    final steps = <double>[];
    await GitHubService(client: happyGitHub([])).pushFiles(
      target: target,
      token: 't',
      files: [
        RepoFile.text('a.json', '{}'),
        const RepoFile('b.jpg', [1]),
        const RepoFile('c.jpg', [2]),
      ],
      commitMessage: 'test',
      es: false,
      onProgress: (done, total) => steps.add(done / total),
    );
    expect(steps.last, 1.0);
    expect(steps, equals([...steps]..sort()));
  });

  group('failures are explained rather than swallowed', () {
    Future<PushResult> pushAgainst(MockClient client) =>
        GitHubService(client: client).pushFiles(
          target: target,
          token: 't',
          files: [RepoFile.text('a.json', '{}')],
          commitMessage: 'test',
          es: false,
        );

    test('a bad token', () async {
      final r = await pushAgainst(MockClient(
          (_) async => http.Response('{"message":"Bad credentials"}', 401)));
      expect(r.ok, isFalse);
      expect(r.message.toLowerCase(), contains('token'));
    });

    test('a repository the token cannot see', () async {
      final r = await pushAgainst(
          MockClient((_) async => http.Response('{"message":"Not Found"}', 404)));
      expect(r.ok, isFalse);
      expect(r.message, contains('MiguelDLM/cars-collector'));
    });

    test('somebody else pushed first', () async {
      final r = await pushAgainst(MockClient((req) async {
        if (req.method == 'PATCH') {
          return http.Response('{"message":"Update is not a fast forward"}', 422);
        }
        return happyGitHub([]).send(http.Request(req.method, req.url)
              ..headers.addAll(req.headers)
              ..body = req.body)
            .then((s) async =>
                http.Response(await s.stream.bytesToString(), s.statusCode));
      }));
      expect(r.ok, isFalse);
      expect(r.message.toLowerCase(), contains('moved on'));
    });

    test('the network is gone', () async {
      final r = await pushAgainst(
          MockClient((_) async => throw const SocketishException()));
      expect(r.ok, isFalse);
      expect(r.message.toLowerCase(), contains('could not reach github'));
    });

    test('nothing to push is refused before any request is made', () async {
      final log = <http.Request>[];
      final r = await GitHubService(client: happyGitHub(log)).pushFiles(
        target: target,
        token: 't',
        files: const [],
        commitMessage: 'test',
        es: false,
      );
      expect(r.ok, isFalse);
      expect(log, isEmpty);
    });
  });

  group('verify checks write access before anything is written', () {
    test('read-only access is reported as read-only', () async {
      final r = await GitHubService(
        client: MockClient((_) async => http.Response(
            jsonEncode({
              'permissions': {'admin': false, 'push': false, 'pull': true}
            }),
            200)),
      ).verify(target: target, token: 't', es: false);
      expect(r.ok, isFalse);
      expect(r.message, contains('fork'));
    });

    test('write access on an existing branch passes', () async {
      final r = await GitHubService(
        client: MockClient((req) async {
          if (req.url.path.contains('/branches/')) {
            return http.Response('{"name":"main"}', 200);
          }
          return http.Response(
              jsonEncode({
                'permissions': {'push': true}
              }),
              200);
        }),
      ).verify(target: target, token: 't', es: false);
      expect(r.ok, isTrue, reason: r.message);
    });

    test('a branch that does not exist is named', () async {
      final r = await GitHubService(
        client: MockClient((req) async {
          if (req.url.path.contains('/branches/')) {
            return http.Response('{"message":"Branch not found"}', 404);
          }
          return http.Response(
              jsonEncode({
                'permissions': {'push': true}
              }),
              200);
        }),
      ).verify(target: target, token: 't', es: false);
      expect(r.ok, isFalse);
      expect(r.message, contains('main'));
    });
  });

  group('what the commit contains', () {
    test('a photo is named after the release it belongs to', () {
      expect(
        ContributionPush.repoPhotoName('mini_2022_30', 'mini_2022_30_lx9k.jpg'),
        'mini_2022_30.jpg',
      );
      // Device filenames carry a timestamp so the widget tree reloads them;
      // the repository does not need that, and would sort worse for it.
      expect(
        ContributionPush.repoPhotoName('custom_abc', 'custom_abc_9z.PNG'),
        'custom_abc.png',
      );
    });
  });
}

/// Stands in for a transport failure without depending on `dart:io` types the
/// mock client would not normally raise.
class SocketishException implements Exception {
  const SocketishException();
  @override
  String toString() => 'connection refused';
}
