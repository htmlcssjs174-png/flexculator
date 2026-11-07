import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:video_player/video_player.dart';

import 'vault_home_page.dart';
import 'vault_storage.dart';

IconData fileIcon(String name) => switch (p.extension(name).toLowerCase()) {
      '.pdf' => Icons.picture_as_pdf_outlined,
      '.doc' || '.docx' || '.txt' || '.rtf' || '.odt' => Icons.description_outlined,
      '.xls' || '.xlsx' || '.csv' => Icons.table_chart_outlined,
      '.zip' || '.rar' || '.7z' => Icons.folder_zip_outlined,
      '.mp3' || '.wav' || '.m4a' || '.aac' || '.ogg' => Icons.audiotrack_outlined,
      _ => Icons.insert_drive_file_outlined,
    };

/// Shared handler for restore / share / delete. Returns true if the item was
/// deleted.
Future<bool> runItemAction(
    BuildContext context, VaultStorage storage, VaultItem item, String action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    switch (action) {
      case 'restore':
        // "Unhide" moves the item back: save to Gallery, then remove it here.
        await VaultSession.withoutAutoLock(() => storage.restoreToGallery(item));
        await storage.delete(item);
        messenger.showSnackBar(const SnackBar(content: Text('Moved back to your Gallery.')));
        return true;
      case 'share':
        await VaultSession.withoutAutoLock(() => storage.share(item));
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Delete permanently?'),
            content: Text('"${item.name}" will be removed from the vault. This cannot be undone.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
            ],
          ),
        );
        if (ok == true) {
          await storage.delete(item);
          return true;
        }
    }
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Something went wrong: $e')));
  }
  return false;
}

// -----------------------------------------------------------------------------
// Photo / video viewer
// -----------------------------------------------------------------------------

class MediaViewerPage extends StatefulWidget {
  const MediaViewerPage({super.key, required this.items, required this.initialIndex, required this.storage});

  final List<VaultItem> items;
  final int initialIndex;
  final VaultStorage storage;

  @override
  State<MediaViewerPage> createState() => _MediaViewerPageState();
}

class _MediaViewerPageState extends State<MediaViewerPage> {
  late final List<VaultItem> _items = [...widget.items];
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _action(String action) async {
    final item = _items[_index];
    final deleted = await runItemAction(context, widget.storage, item, action);
    if (!deleted || !mounted) return;
    setState(() {
      _items.removeAt(_index);
      if (_index >= _items.length) _index = _items.length - 1;
    });
    if (_items.isEmpty) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final item = _items.isEmpty ? null : _items[_index];
    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text(item?.name ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: 'Unhide (move back to Gallery)',
              icon: const Icon(Icons.restore),
              onPressed: () => _action('restore'),
            ),
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.ios_share),
              onPressed: () => _action('share'),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _action('delete'),
            ),
          ],
        ),
        body: PageView.builder(
          controller: _pages,
          itemCount: _items.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (context, i) {
            final it = _items[i];
            return it.type == VaultItemType.video
                ? _VideoView(key: ValueKey(it.file.path), item: it)
                : InteractiveViewer(
                    maxScale: 5,
                    child: Center(child: Image.file(it.file, fit: BoxFit.contain)),
                  );
          },
        ),
      ),
    );
  }
}

class _VideoView extends StatefulWidget {
  const _VideoView({super.key, required this.item});
  final VaultItem item;

  @override
  State<_VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<_VideoView> {
  late final VideoPlayerController _controller = VideoPlayerController.file(widget.item.file);
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller.initialize().then((_) {
      if (mounted) setState(() {});
    }).catchError((Object _) {
      if (mounted) setState(() => _failed = true);
    });
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const Center(child: Text("This video format can't be played."));
    }
    if (!_controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return GestureDetector(
      onTap: () => _controller.value.isPlaying ? _controller.pause() : _controller.play(),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(aspectRatio: _controller.value.aspectRatio, child: VideoPlayer(_controller)),
          if (!_controller.value.isPlaying)
            const Icon(Icons.play_circle_fill, size: 72, color: Colors.white70),
          Positioned(
            left: 0,
            right: 0,
            bottom: 24,
            child: VideoProgressIndicator(_controller, allowScrubbing: true,
                padding: const EdgeInsets.symmetric(horizontal: 16)),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Notes
// -----------------------------------------------------------------------------

sealed class NoteEditResult {}

class NoteSaved extends NoteEditResult {
  NoteSaved(this.note);
  final VaultNote note;
}

class NoteDeleted extends NoteEditResult {
  NoteDeleted(this.id);
  final String id;
}

class NoteEditorPage extends StatefulWidget {
  const NoteEditorPage({super.key, this.note, required this.onSave});
  final VaultNote? note;

  /// Called once when the editor closes, for any reason (back button, save
  /// button or the vault auto-locking), so nothing typed is ever lost.
  final void Function(NoteEditResult result) onSave;

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  late final _title = TextEditingController(text: widget.note?.title ?? '');
  late final _body = TextEditingController(text: widget.note?.body ?? '');
  bool _handled = false;

  @override
  void dispose() {
    if (!_handled) {
      final result = _result();
      if (result != null) widget.onSave(result);
    }
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  NoteEditResult? _result() {
    final title = _title.text.trim();
    final body = _body.text;
    final original = widget.note;
    if (title.isEmpty && body.trim().isEmpty) {
      return original == null ? null : NoteDeleted(original.id);
    }
    if (original != null && original.title == title && original.body == body) return null;
    return NoteSaved(VaultNote(
      id: original?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      body: body,
      updated: DateTime.now(),
    ));
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete note?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) {
      _handled = true;
      widget.onSave(NoteDeleted(widget.note!.id));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.note == null ? 'New note' : 'Edit note'),
        actions: [
          if (widget.note != null)
            IconButton(
              tooltip: 'Delete note',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          IconButton(
            tooltip: 'Save',
            icon: const Icon(Icons.check),
            onPressed: () => Navigator.of(context).pop(), // saved in dispose()
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              style: Theme.of(context).textTheme.titleLarge,
              decoration: const InputDecoration(hintText: 'Title', border: InputBorder.none),
            ),
            const Divider(height: 1),
            Expanded(
              child: TextField(
                controller: _body,
                autofocus: widget.note == null,
                maxLines: null,
                expands: true,
                textCapitalization: TextCapitalization.sentences,
                keyboardType: TextInputType.multiline,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(
                  hintText: 'Write something private…',
                  border: InputBorder.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
