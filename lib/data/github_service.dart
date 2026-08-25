import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dev_settings.dart';

/// One file in a push.
class RepoFile {
  final String path;
  final List<int> bytes;

  const RepoFile(this.path, this.bytes);

  factory RepoFile.text(String path, String text) =>
      RepoFile(path, utf8.encode(text));
}

/// What a push did, or why it could not.
class PushResult {
  final bool ok;

  /// Message already phrased for the maintainer, in their language.
  final String message;

  /// Web URL of the commit, when there is one to open.
  final String? commitUrl;
  final String? sha;

  const PushResult.success(this.message, {this.commitUrl, this.sha}) : ok = true;
  const PushResult.failure(this.message)
      : ok = false,
        commitUrl = null,
        sha = null;
}

/// Commits the catalog corrections to GitHub.
///
/// Uses the Git Data API -- blobs, tree, commit, ref -- rather than the
/// simpler Contents API, because the Contents API writes one file per request
/// and a push carries the edits file plus every replaced photograph. Fifty
/// separate commits for one contribution would be unreadable, and a failure
/// halfway would leave the branch in a state that never existed on anyone's
/// device. This way the whole contribution lands as one commit or none of it
/// does.
class GitHubService {
  static const _api = 'api.github.com';

  final http.Client _client;
  GitHubService({http.Client? client}) : _client = client ?? http.Client();

  Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'Content-Type': 'application/json',
        'User-Agent': 'cars-collector-app',
      };

  /// Checks the token and the target before anything is written.
  ///
  /// Worth its own round trip: "your token cannot write to this repository" an
  /// hour before you needed to know is better than a failure three requests
  /// into a push, with blobs already uploaded and dangling.
  Future<PushResult> verify({
    required GitHubTarget target,
    required String token,
    required bool es,
  }) async {
    try {
      final res = await _client.get(
        Uri.https(_api, '/repos/${target.owner}/${target.repo}'),
        headers: _headers(token),
      );
      if (res.statusCode == 401) {
        return PushResult.failure(es
            ? 'El token no es válido o caducó.'
            : 'The token is invalid or expired.');
      }
      if (res.statusCode == 404) {
        return PushResult.failure(es
            ? 'No se encontró ${target.slug}. Revisa el nombre, o que el token '
                'tenga permiso sobre repositorios privados.'
            : '${target.slug} not found. Check the name, or that the token can '
                'see private repositories.');
      }
      if (res.statusCode != 200) {
        return PushResult.failure(_httpMessage(res, es));
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final perms = (body['permissions'] as Map?)?.cast<String, dynamic>();
      final canPush = perms?['push'] == true;
      if (!canPush) {
        return PushResult.failure(es
            ? 'El token puede leer ${target.slug} pero no escribir en él. '
                'Necesitas permiso de escritura sobre "Contents", o usar tu '
                'propio fork.'
            : 'The token can read ${target.slug} but not write to it. It needs '
                'write access to "Contents", or point this at your own fork.');
      }
      final branchRes = await _client.get(
        Uri.https(_api,
            '/repos/${target.owner}/${target.repo}/branches/${target.branch}'),
        headers: _headers(token),
      );
      if (branchRes.statusCode == 404) {
        return PushResult.failure(es
            ? 'La rama "${target.branch}" no existe en ${target.slug}.'
            : 'Branch "${target.branch}" does not exist in ${target.slug}.');
      }
      return PushResult.success(es
          ? 'Listo: se puede escribir en ${target.label}.'
          : 'Ready: ${target.label} is writable.');
    } catch (e) {
      return PushResult.failure(_networkMessage(e, es));
    }
  }

  /// Commits [files] to the target branch in a single commit.
  ///
  /// [onProgress] reports completed steps out of the total, so a push carrying
  /// forty photos over a phone connection shows movement instead of a spinner.
  Future<PushResult> pushFiles({
    required GitHubTarget target,
    required String token,
    required List<RepoFile> files,
    required String commitMessage,
    required bool es,
    void Function(int done, int total)? onProgress,
  }) async {
    if (files.isEmpty) {
      return PushResult.failure(
          es ? 'No hay nada que subir.' : 'Nothing to push.');
    }
    final base = '/repos/${target.owner}/${target.repo}';
    // blobs + ref read + commit read + tree + commit + ref update
    final total = files.length + 5;
    var done = 0;
    void step() => onProgress?.call(++done, total);

    try {
      // 1. Where the branch currently points.
      final refRes = await _client.get(
        Uri.https(_api, '$base/git/ref/heads/${target.branch}'),
        headers: _headers(token),
      );
      if (refRes.statusCode == 401) {
        return PushResult.failure(es
            ? 'El token no es válido o caducó.'
            : 'The token is invalid or expired.');
      }
      if (refRes.statusCode == 404) {
        return PushResult.failure(es
            ? 'No se encontró ${target.slug} o su rama "${target.branch}".'
            : '${target.slug} or its "${target.branch}" branch was not found.');
      }
      if (refRes.statusCode != 200) {
        return PushResult.failure(_httpMessage(refRes, es));
      }
      final baseSha = ((jsonDecode(refRes.body) as Map)['object']
          as Map)['sha'] as String;
      step();

      // 2. The tree that commit points at, so unrelated files are carried
      //    over instead of being deleted by an incomplete tree.
      final commitRes = await _client.get(
        Uri.https(_api, '$base/git/commits/$baseSha'),
        headers: _headers(token),
      );
      if (commitRes.statusCode != 200) {
        return PushResult.failure(_httpMessage(commitRes, es));
      }
      final baseTree =
          ((jsonDecode(commitRes.body) as Map)['tree'] as Map)['sha'] as String;
      step();

      // 3. One blob per file. Base64 for all of them, including the JSON:
      //    a UTF-8 "utf-8" encoding here would still have to be escaped, and
      //    base64 is the one path that cannot mangle a photograph.
      final entries = <Map<String, dynamic>>[];
      for (final f in files) {
        final blobRes = await _client.post(
          Uri.https(_api, '$base/git/blobs'),
          headers: _headers(token),
          body: jsonEncode({
            'content': base64Encode(f.bytes),
            'encoding': 'base64',
          }),
        );
        if (blobRes.statusCode != 201) {
          return PushResult.failure(_httpMessage(blobRes, es,
              prefix: es ? 'Subiendo ${f.path}' : 'Uploading ${f.path}'));
        }
        entries.add({
          'path': f.path,
          'mode': '100644',
          'type': 'blob',
          'sha': (jsonDecode(blobRes.body) as Map)['sha'],
        });
        step();
      }

      // 4. A tree layered on the branch's current one.
      final treeRes = await _client.post(
        Uri.https(_api, '$base/git/trees'),
        headers: _headers(token),
        body: jsonEncode({'base_tree': baseTree, 'tree': entries}),
      );
      if (treeRes.statusCode != 201) {
        return PushResult.failure(_httpMessage(treeRes, es));
      }
      final treeSha = (jsonDecode(treeRes.body) as Map)['sha'] as String;
      step();

      // 5. The commit.
      final newCommitRes = await _client.post(
        Uri.https(_api, '$base/git/commits'),
        headers: _headers(token),
        body: jsonEncode({
          'message': commitMessage,
          'tree': treeSha,
          'parents': [baseSha],
        }),
      );
      if (newCommitRes.statusCode != 201) {
        return PushResult.failure(_httpMessage(newCommitRes, es));
      }
      final newCommit = jsonDecode(newCommitRes.body) as Map<String, dynamic>;
      final newSha = newCommit['sha'] as String;
      step();

      // 6. Move the branch. Not forced: if somebody else pushed while this was
      //    being assembled, the update is rejected and the maintainer is told
      //    to pull -- far better than quietly discarding their commit.
      final updateRes = await _client.patch(
        Uri.https(_api, '$base/git/refs/heads/${target.branch}'),
        headers: _headers(token),
        body: jsonEncode({'sha': newSha, 'force': false}),
      );
      if (updateRes.statusCode != 200) {
        if (updateRes.statusCode == 422) {
          return PushResult.failure(es
              ? 'La rama "${target.branch}" avanzó mientras se preparaba el '
                  'envío. Actualiza el repositorio y vuelve a intentarlo.'
              : 'Branch "${target.branch}" moved on while this was being '
                  'prepared. Refresh the repository and try again.');
        }
        return PushResult.failure(_httpMessage(updateRes, es));
      }
      step();

      final short = newSha.substring(0, 7);
      return PushResult.success(
        es
            ? 'Subido a ${target.label} · commit $short'
            : 'Pushed to ${target.label} · commit $short',
        commitUrl:
            'https://github.com/${target.owner}/${target.repo}/commit/$newSha',
        sha: newSha,
      );
    } catch (e) {
      return PushResult.failure(_networkMessage(e, es));
    }
  }

  /// Turns a GitHub error body into a sentence, keeping the status code so an
  /// unmapped case is still diagnosable rather than becoming "algo salió mal".
  static String _httpMessage(http.Response res, bool es, {String? prefix}) {
    String detail = '';
    try {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      detail = (body['message'] as String?) ?? '';
    } catch (_) {}
    if (res.statusCode == 403 && detail.toLowerCase().contains('rate limit')) {
      detail = es
          ? 'GitHub limitó las peticiones; espera unos minutos.'
          : 'GitHub rate-limited the request; wait a few minutes.';
    }
    final head = prefix == null ? '' : '$prefix: ';
    return '$head${es ? 'GitHub respondió' : 'GitHub replied'} '
        '${res.statusCode}${detail.isEmpty ? '' : ' — $detail'}';
  }

  static String _networkMessage(Object e, bool es) => es
      ? 'No se pudo contactar con GitHub: $e'
      : 'Could not reach GitHub: $e';

  void dispose() => _client.close();
}
