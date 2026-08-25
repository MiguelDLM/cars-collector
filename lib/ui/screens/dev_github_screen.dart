import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../data/contribution_push.dart';
import '../../data/dev_settings.dart';
import '../../data/github_service.dart';
import '../theme/app_theme.dart';

/// Publishes the catalog corrections to a GitHub repository.
///
/// The target defaults to this project's repository but is editable, because
/// anyone else running the app has no write access to it: they point this at
/// their own fork and open a pull request. Hard-coding the owner would make
/// the whole feature the maintainer's alone.
class DevGitHubScreen extends StatefulWidget {
  const DevGitHubScreen({super.key});

  @override
  State<DevGitHubScreen> createState() => _DevGitHubScreenState();
}

class _DevGitHubScreenState extends State<DevGitHubScreen> {
  final _repo = TextEditingController();
  final _branch = TextEditingController();
  final _path = TextEditingController();
  final _token = TextEditingController();

  final _github = GitHubService();

  bool _includePhotos = true;
  bool _busy = false;
  double? _progress;
  PushResult? _result;

  @override
  void initState() {
    super.initState();
    final t = context.read<AppState>().dev.target;
    _repo.text = t.slug;
    _branch.text = t.branch;
    _path.text = t.path;
  }

  @override
  void dispose() {
    _repo.dispose();
    _branch.dispose();
    _path.dispose();
    _token.dispose();
    _github.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final dev = state.dev;
    final es = state.isEs;
    final o = state.overlay;
    final dim = Colors.white.withValues(alpha: 0.5);

    return Scaffold(
      appBar: AppBar(title: Text(es ? 'Subir al repositorio' : 'Push to repo')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          _Section(es ? 'Qué se va a subir' : 'What will be pushed'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CountRow(
                    label: es ? 'Registros corregidos' : 'Corrected records',
                    value: o.edits.length),
                _CountRow(
                    label: es ? 'Eliminados' : 'Deleted',
                    value: o.deleted.length),
                _CountRow(
                    label: es ? 'Fusionados' : 'Merged',
                    value: o.mergedInto.length),
                _CountRow(
                    label: es ? 'Autos añadidos' : 'Cars added',
                    value: state.customCount),
                _CountRow(
                    label: es ? 'Fotos propias' : 'Own photos',
                    value: state.replacedPhotoCount),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            value: _includePhotos,
            onChanged: _busy ? null : (v) => setState(() => _includePhotos = v),
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AppTheme.racingRed,
            title: Text(es ? 'Incluir las fotos' : 'Include the photos',
                style: const TextStyle(
                    fontSize: 14.5, fontWeight: FontWeight.w700)),
            subtitle: Text(
              es
                  ? 'Cada foto es una petición aparte. Con datos móviles conviene desactivarlo.'
                  : 'Each photo is a separate request. Worth turning off on mobile data.',
              style: TextStyle(fontSize: 11.5, color: dim),
            ),
          ),

          _Section(es ? 'Destino' : 'Target'),
          TextField(
            controller: _repo,
            enabled: !_busy,
            decoration: InputDecoration(
              labelText: es ? 'Repositorio' : 'Repository',
              hintText: 'MiguelDLM/cars-collector',
              helperText: es
                  ? 'Pega la URL o escribe usuario/repositorio'
                  : 'Paste the URL or type owner/repository',
              helperStyle: TextStyle(fontSize: 11, color: dim),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _branch,
                  enabled: !_busy,
                  decoration:
                      InputDecoration(labelText: es ? 'Rama' : 'Branch'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _path,
                  enabled: !_busy,
                  decoration: InputDecoration(
                      labelText: es ? 'Archivo' : 'File path'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _busy ? null : _saveTarget,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: Text(es ? 'Guardar destino' : 'Save target'),
          ),

          _Section(es ? 'Autorización' : 'Authorisation'),
          Text(
            es
                ? 'Hace falta un token de acceso personal de GitHub con permiso de escritura sobre "Contents" del repositorio. Se guarda en el almacén seguro del sistema, nunca en las copias de seguridad ni en las exportaciones.'
                : 'This needs a GitHub personal access token with write access to the repository\'s "Contents". It is kept in the system keystore, never in a backup or an export.',
            style: TextStyle(fontSize: 12.5, height: 1.45, color: dim),
          ),
          const SizedBox(height: 10),
          if (!dev.secureStorageAvailable)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Banner(
                icon: Icons.lock_open,
                color: AppTheme.racingRed,
                text: es
                    ? 'Este dispositivo no ofrece almacén seguro, así que el token no se puede guardar. Puedes pegarlo para una subida y se olvidará al cerrar la app.'
                    : 'This device offers no secure storage, so the token cannot be saved. You can paste it for one push; it is forgotten when the app closes.',
              ),
            ),
          if (dev.hasToken)
            Row(
              children: [
                const Icon(Icons.key, size: 18, color: AppTheme.pistonGold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    es
                        ? 'Token guardado · ${dev.tokenHint}'
                        : 'Token saved · ${dev.tokenHint}',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : () => dev.setToken(''),
                  child: Text(es ? 'Borrar' : 'Clear'),
                ),
              ],
            )
          else
            TextField(
              controller: _token,
              enabled: !_busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: es ? 'Token de acceso' : 'Access token',
                hintText: 'github_pat_… / ghp_…',
                suffixIcon: IconButton(
                  tooltip: es ? 'Guardar' : 'Save',
                  icon: const Icon(Icons.check),
                  onPressed: _busy ? null : _saveToken,
                ),
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _verify,
            icon: const Icon(Icons.verified_user_outlined, size: 18),
            label: Text(es ? 'Comprobar acceso' : 'Check access'),
          ),

          const SizedBox(height: 26),
          if (_busy) ...[
            LinearProgressIndicator(value: _progress, minHeight: 4),
            const SizedBox(height: 16),
          ],
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.racingRed,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: _busy ? null : _push,
            icon: const Icon(Icons.cloud_upload_outlined),
            label: Text(
              es ? 'Subir las correcciones' : 'Push the corrections',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          if (dev.lastPush != null) ...[
            const SizedBox(height: 10),
            Text(
              es
                  ? 'Última subida: ${dev.lastPush!.substring(0, 16).replaceFirst('T', ' ')}'
                  : 'Last push: ${dev.lastPush!.substring(0, 16).replaceFirst('T', ' ')}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: dim),
            ),
          ],
          if (_result != null) ...[
            const SizedBox(height: 18),
            _Banner(
              icon: _result!.ok ? Icons.check_circle : Icons.error_outline,
              color: _result!.ok ? AppTheme.pistonGold : AppTheme.racingRed,
              text: _result!.message,
            ),
            if (_result!.commitUrl != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => Clipboard.setData(
                    ClipboardData(text: _result!.commitUrl!)),
                icon: const Icon(Icons.copy, size: 16),
                label: Text(
                    es ? 'Copiar el enlace del commit' : 'Copy commit link'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Reads the four fields back into a target, accepting a pasted URL in the
  /// repository box.
  GitHubTarget? _readTarget() {
    final parsed = GitHubTarget.parse(_repo.text, branch: _branch.text.trim());
    if (parsed == null) return null;
    return parsed.copyWith(path: _path.text);
  }

  Future<void> _saveTarget() async {
    final state = context.read<AppState>();
    final es = state.isEs;
    final target = _readTarget();
    final messenger = ScaffoldMessenger.of(context);
    if (target == null || !target.isComplete) {
      messenger.showSnackBar(SnackBar(
        content: Text(es
            ? 'El repositorio debe ser "usuario/repositorio" o su URL.'
            : 'The repository must be "owner/repo" or its URL.'),
      ));
      return;
    }
    await state.dev.setTarget(target);
    _repo.text = target.slug;
    messenger.showSnackBar(SnackBar(
      content: Text(es
          ? 'Destino guardado: ${target.label}'
          : 'Target saved: ${target.label}'),
    ));
  }

  Future<void> _saveToken() async {
    final state = context.read<AppState>();
    final es = state.isEs;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await state.dev.setToken(_token.text);
    _token.clear();
    if (!ok) {
      messenger.showSnackBar(SnackBar(
        content: Text(es
            ? 'No se pudo guardar en el almacén seguro.'
            : 'Could not write to the secure store.'),
      ));
    }
  }

  /// The token to use: the saved one, or whatever is in the field for a device
  /// with no keystore.
  String _activeToken() {
    final saved = context.read<AppState>().dev.token ?? '';
    return saved.isNotEmpty ? saved : _token.text.trim();
  }

  Future<void> _verify() async {
    final state = context.read<AppState>();
    final es = state.isEs;
    final target = _readTarget();
    final token = _activeToken();
    if (target == null || token.isEmpty) {
      setState(() => _result = PushResult.failure(es
          ? 'Faltan el repositorio o el token.'
          : 'Repository or token missing.'));
      return;
    }
    setState(() {
      _busy = true;
      _progress = null;
      _result = null;
    });
    final result =
        await _github.verify(target: target, token: token, es: es);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result;
    });
  }

  Future<void> _push() async {
    final state = context.read<AppState>();
    final es = state.isEs;
    final target = _readTarget();
    final token = _activeToken();

    if (target == null || !target.isComplete) {
      setState(() => _result = PushResult.failure(es
          ? 'El repositorio debe ser "usuario/repositorio" o su URL.'
          : 'The repository must be "owner/repo" or its URL.'));
      return;
    }
    if (token.isEmpty) {
      setState(() => _result = PushResult.failure(es
          ? 'Configura primero un token con permiso de escritura.'
          : 'Set a token with write access first.'));
      return;
    }

    final exporter = await state.exporter();
    if (!exporter.hasContribution) {
      if (!mounted) return;
      setState(() => _result = PushResult.failure(es
          ? 'No hay correcciones que subir todavía.'
          : 'There are no corrections to push yet.'));
      return;
    }

    if (!mounted) return;

    // Confirmed because a push writes to a repository other people read, and
    // the button that does it should not be one thumb-width from the one that
    // saves a setting.
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(es ? '¿Subir a ${target.slug}?' : 'Push to ${target.slug}?'),
        content: Text(
          es
              ? 'Se creará un commit en la rama "${target.branch}" con ${exporter.contributionSummary()}. Quedará visible para cualquiera que vea el repositorio.'
              : 'This creates a commit on "${target.branch}" with ${exporter.contributionSummary()}. It will be visible to anyone who can see the repository.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(es ? 'Cancelar' : 'Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(es ? 'Subir' : 'Push')),
        ],
      ),
    );
    if (go != true || !mounted) return;

    setState(() {
      _busy = true;
      _progress = null;
      _result = null;
    });

    await state.dev.setTarget(target);
    final push = ContributionPush(
      exporter: exporter,
      photos: state.userPhotos,
      target: target,
    );
    final files = await push.files(includePhotos: _includePhotos);
    final result = await _github.pushFiles(
      target: target,
      token: token,
      files: files,
      commitMessage: push.commitMessage(),
      es: es,
      onProgress: (done, total) {
        if (mounted) setState(() => _progress = done / total);
      },
    );
    if (result.ok) await state.dev.markPushed();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _progress = null;
      _result = result;
    });
  }
}

class _Section extends StatelessWidget {
  final String title;
  const _Section(this.title);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 24, 0, 12),
        child: Text(title,
            style:
                const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
      );
}

class _CountRow extends StatelessWidget {
  final String label;
  final int value;
  const _CountRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.7))),
            ),
            Text('$value',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: value == 0
                      ? Colors.white.withValues(alpha: 0.3)
                      : AppTheme.pistonGold,
                )),
          ],
        ),
      );
}

class _Banner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _Banner({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 12.5, height: 1.4)),
            ),
          ],
        ),
      );
}
