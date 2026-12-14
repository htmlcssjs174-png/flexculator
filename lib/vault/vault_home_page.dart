import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'pin_pad.dart';
import 'vault_settings_page.dart';
import 'vault_storage.dart';
import 'vault_viewers.dart';

/// Suspends auto-lock while a system screen (photo picker, share sheet) that
/// we launched ourselves is in front of the app.
class VaultSession {
  static int _suppress = 0;
  static bool get autoLockSuppressed => _suppress > 0;

  static Future<T> withoutAutoLock<T>(Future<T> Function() action) async {
    _suppress++;
    try {
      return await action();
    } finally {
      // Give the "resumed" lifecycle event time to arrive first.
      Future.delayed(const Duration(milliseconds: 800), () => _suppress--);
    }
  }
}

class VaultHomePage extends StatefulWidget {
  const VaultHomePage({super.key, this.showWelcome = false});
  final bool showWelcome;

  @override
  State<VaultHomePage> createState() => _VaultHomePageState();
}

class _VaultHomePageState extends State<VaultHomePage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this)
    ..addListener(() => setState(() {}));

  VaultStorage? _storage;
  List<VaultItem> _media = [];
  List<VaultItem> _files = [];
  List<VaultNote> _notes = [];
  bool _loading = true;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    if (widget.showWelcome) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showWelcome());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs.dispose();
    super.dispose();
  }

  /// Lock the vault as soon as the user leaves the app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !VaultSession.autoLockSuppressed && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _load() async {
    final storage = _storage ??= await VaultStorage.instance();
    final results = await Future.wait([storage.mediaItems(), storage.fileItems()]);
    final notes = await storage.loadNotes();
    if (!mounted) return;
    setState(() {
      _media = results[0];
      _files = results[1];
      _notes = notes;
      _loading = false;
    });
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  void _showWelcome() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.check_circle_outline),
        title: const Text('Vault is ready'),
        content: const Text(
          'Next time, open the calculator, type your PIN and press "=".\n\n'
          'You can hide "Private Vault" from the menu in vault settings so nobody knows it exists.',
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Got it'))],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Importing
  // ---------------------------------------------------------------------------

  /// Adds photos/videos through the system photo picker. This needs no
  /// photo/video permission: the app only receives the items the user picks.
  /// Without broad media access the app cannot delete the originals, so the
  /// confirmation dialog asks the user to delete them from the Gallery.
  Future<void> _addMedia() async {
    final picked = await VaultSession.withoutAutoLock(
      () => ImagePicker().pickMultipleMedia(requestFullMetadata: false),
    );
    await _importAll([for (final x in picked) (x.path, x.name)], asMedia: true);
  }

  Future<void> _addFiles() async {
    final picked = await VaultSession.withoutAutoLock(() => FilePicker.pickFiles());
    await _importAll(
      [for (final f in picked) if (f.path != null) (f.path!, f.name)],
      asMedia: false,
    );
  }

  Future<void> _importAll(List<(String, String)> sources, {required bool asMedia}) async {
    if (sources.isEmpty) return;
    setState(() => _importing = true);
    var failed = 0;
    for (final (path, name) in sources) {
      try {
        await _storage!.import(path, originalName: name, asMedia: asMedia);
      } catch (_) {
        failed++;
      }
    }
    await _load();
    if (!mounted) return;
    setState(() => _importing = false);

    final added = sources.length - failed;
    if (added > 0) {
      showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('$added item${added == 1 ? '' : 's'} added to the vault'),
          content: Text(
            'A private copy ${added == 1 ? 'is' : 'of each is'} now in the vault.\n\n'
            'Last step: open your ${asMedia ? 'Gallery' : 'file manager'}, delete the '
            'original${added == 1 ? '' : 's'}, then empty its Trash / Recently deleted folder. '
            'Until then, the original${added == 1 ? ' is' : 's are'} still visible there.',
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
    }
    if (failed > 0) _snack('$failed item(s) could not be added.');
  }

  // ---------------------------------------------------------------------------
  // Item actions
  // ---------------------------------------------------------------------------

  Future<void> _itemActions(VaultItem item) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(item.name), subtitle: Text(VaultStorage.formatSize(item.size))),
            if (item.type != VaultItemType.file)
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Unhide (move back to Gallery)'),
                onTap: () => Navigator.pop(c, 'restore'),
              ),
            ListTile(
              leading: const Icon(Icons.ios_share),
              title: const Text('Share / Export'),
              onTap: () => Navigator.pop(c, 'share'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete permanently'),
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    await runItemAction(context, _storage!, item, action);
    await _load();
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return VaultSecure(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Private Vault'),
          actions: [
            IconButton(
              tooltip: 'Vault settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () async {
                await Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const VaultSettingsPage()));
                _load();
              },
            ),
            IconButton(
              tooltip: 'Lock',
              icon: const Icon(Icons.lock_outline),
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            ),
          ],
          bottom: TabBar(
            controller: _tabs,
            tabs: [
              Tab(icon: const Icon(Icons.photo_library_outlined), text: 'Media (${_media.length})'),
              Tab(icon: const Icon(Icons.folder_outlined), text: 'Files (${_files.length})'),
              Tab(icon: const Icon(Icons.sticky_note_2_outlined), text: 'Notes (${_notes.length})'),
            ],
          ),
        ),
        floatingActionButton: _importing
            ? const FloatingActionButton(onPressed: null, child: CircularProgressIndicator())
            : FloatingActionButton.extended(
                onPressed: switch (_tabs.index) {
                  0 => _addMedia,
                  1 => _addFiles,
                  _ => () => _openNote(null),
                },
                icon: const Icon(Icons.add),
                label: Text(switch (_tabs.index) {
                  0 => 'Add photos',
                  1 => 'Add files',
                  _ => 'New note',
                }),
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabs,
                children: [_mediaGrid(), _fileList(), _noteList()],
              ),
      ),
    );
  }

  Widget _empty(IconData icon, String text) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: scheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _mediaGrid() {
    if (_media.isEmpty) {
      return _empty(Icons.photo_library_outlined,
          'No photos or videos yet.\nTap "Add photos" to keep private copies here.');
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 96),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 130,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemCount: _media.length,
      itemBuilder: (context, i) {
        final item = _media[i];
        return GestureDetector(
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => MediaViewerPage(items: _media, initialIndex: i, storage: _storage!),
            ));
            _load();
          },
          onLongPress: () => _itemActions(item),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: item.type == VaultItemType.image
                ? Image.file(
                    item.file,
                    fit: BoxFit.cover,
                    cacheWidth: 300,
                    errorBuilder: (_, _, _) => const ColoredBox(
                      color: Colors.black26,
                      child: Icon(Icons.broken_image_outlined),
                    ),
                  )
                : ColoredBox(
                    color: Colors.black87,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const Icon(Icons.play_circle_outline, color: Colors.white, size: 40),
                        Positioned(
                          left: 6,
                          right: 6,
                          bottom: 4,
                          child: Text(item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ),
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _fileList() {
    if (_files.isEmpty) {
      return _empty(Icons.folder_outlined, 'No files yet.\nAdd documents, PDFs or any other file.');
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: _files.length,
      itemBuilder: (context, i) {
        final f = _files[i];
        return ListTile(
          leading: Icon(fileIcon(f.name)),
          title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${VaultStorage.formatSize(f.size)} · ${_date(f.added)}'),
          trailing: const Icon(Icons.more_vert),
          onTap: () => _itemActions(f),
        );
      },
    );
  }

  Widget _noteList() {
    if (_notes.isEmpty) {
      return _empty(Icons.sticky_note_2_outlined,
          'No notes yet.\nKeep passwords, ideas or anything private here.');
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: _notes.length,
      itemBuilder: (context, i) {
        final n = _notes[i];
        return ListTile(
          leading: const Icon(Icons.sticky_note_2_outlined),
          title: Text(n.title.isEmpty ? 'Untitled' : n.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            n.body.replaceAll('\n', ' '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(_date(n.updated), style: Theme.of(context).textTheme.bodySmall),
          onTap: () => _openNote(n),
        );
      },
    );
  }

  Future<void> _openNote(VaultNote? note) async {
    final storage = _storage!;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => NoteEditorPage(note: note, onSave: (r) => _saveNote(storage, r)),
    ));
  }

  /// Works even if this page is already gone (e.g. the vault auto-locked
  /// while a note was being edited).
  Future<void> _saveNote(VaultStorage storage, NoteEditResult result) async {
    final notes = await storage.loadNotes();
    switch (result) {
      case NoteSaved(:final note):
        notes.removeWhere((n) => n.id == note.id);
        notes.insert(0, note);
      case NoteDeleted(:final id):
        notes.removeWhere((n) => n.id == id);
    }
    await storage.saveNotes(notes);
    if (mounted) await _load();
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
