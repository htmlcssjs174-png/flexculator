import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

enum VaultItemType { image, video, file }

class VaultItem {
  VaultItem(this.file, this.type, this.name, this.size, this.added);

  final File file;
  final VaultItemType type;

  /// Original file name, shown to the user.
  final String name;
  final int size;
  final DateTime added;
}

class VaultNote {
  VaultNote({required this.id, required this.title, required this.body, required this.updated});

  final String id;
  String title;
  String body;
  DateTime updated;

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'body': body, 'updated': updated.toIso8601String()};

  factory VaultNote.fromJson(Map<String, dynamic> j) => VaultNote(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        updated: DateTime.tryParse(j['updated'] as String? ?? '') ?? DateTime.now(),
      );
}

/// Keeps vault content inside the app's private internal storage
/// (Android: `/data/data/PACKAGE/files/vault`, iOS: Application Support).
///
/// That directory is sandboxed: the Gallery, MediaStore scanner, file managers
/// and other apps cannot read it, and Android encrypts it at rest with the
/// device's file-based encryption. A `.nomedia` marker is added as an extra
/// safeguard. Everything here is deleted if the app is uninstalled.
class VaultStorage {
  VaultStorage._(this._root);

  static VaultStorage? _instance;

  static Future<VaultStorage> instance() async {
    if (_instance != null) return _instance!;
    final support = await getApplicationSupportDirectory();
    final root = Directory(p.join(support.path, 'vault'));
    final storage = VaultStorage._(root);
    await storage._ensureDirs();
    return _instance = storage;
  }

  final Directory _root;

  Directory get _media => Directory(p.join(_root.path, 'media'));
  Directory get _files => Directory(p.join(_root.path, 'files'));
  File get _notesFile => File(p.join(_root.path, 'notes.json'));

  static const _imageExt = {'.jpg', '.jpeg', '.png', '.gif', '.webp', '.heic', '.heif', '.bmp'};
  static const _videoExt = {'.mp4', '.mov', '.m4v', '.3gp', '.mkv', '.webm', '.avi'};

  Future<void> _ensureDirs() async {
    for (final d in [_root, _media, _files]) {
      await d.create(recursive: true);
      final noMedia = File(p.join(d.path, '.nomedia'));
      if (!await noMedia.exists()) await noMedia.create();
    }
  }

  static VaultItemType typeOf(String path) {
    final ext = p.extension(path).toLowerCase();
    if (_imageExt.contains(ext)) return VaultItemType.image;
    if (_videoExt.contains(ext)) return VaultItemType.video;
    return VaultItemType.file;
  }

  // ---------------------------------------------------------------------------
  // Files
  // ---------------------------------------------------------------------------

  /// Copies [sourcePath] into the vault. Photos/videos go to the media
  /// section, everything else to files. Temporary copies made by the pickers
  /// in the app cache are deleted afterwards so no extra copy is left behind.
  Future<VaultItem> import(String sourcePath, {String? originalName, bool asMedia = true}) async {
    await _ensureDirs();
    final name = _sanitize(originalName ?? p.basename(sourcePath));
    final type = typeOf(name);
    final dir = asMedia && type != VaultItemType.file ? _media : _files;
    final id = '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(9999).toString().padLeft(4, '0')}';
    final dest = File(p.join(dir.path, '${id}__$name'));

    final source = File(sourcePath);
    final expectedSize = await source.length();
    await source.copy(dest.path);

    // Never report success (which may lead to the original being deleted)
    // unless the vault copy is complete.
    if (await dest.length() != expectedSize) {
      await dest.delete();
      throw const FileSystemException('Copy into vault was incomplete');
    }
    await _deleteIfTemporary(source);

    return _itemFor(dest)!;
  }

  Future<void> _deleteIfTemporary(File f) async {
    try {
      final temp = (await getTemporaryDirectory()).path;
      if (p.isWithin(temp, f.path) && await f.exists()) await f.delete();
    } catch (_) {
      // Best effort only.
    }
  }

  Future<List<VaultItem>> mediaItems() => _list(_media);
  Future<List<VaultItem>> fileItems() => _list(_files);

  Future<List<VaultItem>> _list(Directory dir) async {
    if (!await dir.exists()) return [];
    final items = <VaultItem>[];
    await for (final e in dir.list()) {
      if (e is File) {
        final item = _itemFor(e);
        if (item != null) items.add(item);
      }
    }
    items.sort((a, b) => b.added.compareTo(a.added));
    return items;
  }

  VaultItem? _itemFor(File f) {
    final base = p.basename(f.path);
    if (base == '.nomedia') return null;
    final sep = base.indexOf('__');
    final name = sep >= 0 ? base.substring(sep + 2) : base;
    final stat = f.statSync();
    final idMicros = sep > 4 ? int.tryParse(base.substring(0, sep - 4)) : null;
    final added = idMicros != null
        ? DateTime.fromMicrosecondsSinceEpoch(idMicros)
        : stat.modified;
    return VaultItem(f, typeOf(name), name, stat.size, added);
  }

  Future<void> delete(VaultItem item) async {
    if (await item.file.exists()) await item.file.delete();
  }

  /// "Unhide": saves a copy back to the device gallery.
  Future<void> restoreToGallery(VaultItem item) async {
    if (!await Gal.hasAccess()) {
      final granted = await Gal.requestAccess();
      if (!granted) throw const FileSystemException('Gallery permission denied');
    }
    if (item.type == VaultItemType.video) {
      await Gal.putVideo(item.file.path);
    } else {
      await Gal.putImage(item.file.path);
    }
  }

  /// Exports through the system share sheet (Save to Files, Drive, etc).
  Future<void> share(VaultItem item) async {
    final temp = await getTemporaryDirectory();
    // Share with the original file name rather than the internal one.
    final copy = await item.file.copy(p.join(temp.path, item.name));
    await SharePlus.instance.share(ShareParams(files: [XFile(copy.path)]));
  }

  // ---------------------------------------------------------------------------
  // Notes
  // ---------------------------------------------------------------------------

  Future<List<VaultNote>> loadNotes() async {
    if (!await _notesFile.exists()) return [];
    try {
      final list = jsonDecode(await _notesFile.readAsString()) as List;
      final notes = list.map((e) => VaultNote.fromJson(e as Map<String, dynamic>)).toList();
      notes.sort((a, b) => b.updated.compareTo(a.updated));
      return notes;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveNotes(List<VaultNote> notes) async {
    await _ensureDirs();
    final tmp = File('${_notesFile.path}.tmp');
    await tmp.writeAsString(jsonEncode(notes.map((n) => n.toJson()).toList()), flush: true);
    await tmp.rename(_notesFile.path); // atomic replace
  }

  /// Deletes everything in the vault.
  Future<void> wipe() async {
    if (await _root.exists()) await _root.delete(recursive: true);
    await _ensureDirs();
  }

  static String _sanitize(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_').trim();
    return cleaned.isEmpty ? 'file' : cleaned;
  }

  static String formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }
}
