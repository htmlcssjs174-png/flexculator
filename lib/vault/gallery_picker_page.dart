import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import 'vault_home_page.dart';

/// In-app gallery used to pick photos/videos to hide.
///
/// Unlike the system photo picker, this reads the device media library
/// directly, which is what makes it possible to delete the originals after
/// they have been copied into the vault (so they disappear from Gallery).
///
/// Pops with the selected [AssetEntity] list, or with the string
/// `'system_picker'` if the user prefers the permission-free copy-only picker.
class GalleryPickerPage extends StatefulWidget {
  const GalleryPickerPage({super.key});

  @override
  State<GalleryPickerPage> createState() => _GalleryPickerPageState();
}

class _GalleryPickerPageState extends State<GalleryPickerPage> {
  static const _pageSize = 80;

  PermissionState? _permission;
  List<AssetPathEntity> _albums = [];
  AssetPathEntity? _album;
  final List<AssetEntity> _assets = [];
  final Set<String> _selected = {};
  final Map<String, Future<Uint8List?>> _thumbs = {};
  int _page = 0;
  bool _hasMore = true;
  bool _loadingPage = false;

  @override
  void initState() {
    super.initState();
    _requestPermission();
  }

  Future<void> _requestPermission() async {
    final state = await VaultSession.withoutAutoLock(
      () => PhotoManager.requestPermissionExtend(),
    );
    if (!mounted) return;
    setState(() => _permission = state);
    if (state.hasAccess) await _loadAlbums();
  }

  Future<void> _loadAlbums() async {
    final albums = await PhotoManager.getAssetPathList(type: RequestType.common);
    if (!mounted) return;
    setState(() {
      _albums = albums;
      _album = albums.isEmpty ? null : albums.first; // "Recent" / "All"
    });
    await _resetAndLoad();
  }

  Future<void> _resetAndLoad() async {
    setState(() {
      _assets.clear();
      _thumbs.clear();
      _page = 0;
      _hasMore = true;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    final album = _album;
    if (album == null || _loadingPage || !_hasMore) return;
    _loadingPage = true;
    final batch = await album.getAssetListPaged(page: _page, size: _pageSize);
    _loadingPage = false;
    if (!mounted) return;
    setState(() {
      _assets.addAll(batch);
      _page++;
      _hasMore = batch.length == _pageSize;
    });
  }

  Future<Uint8List?> _thumb(AssetEntity a) => _thumbs[a.id] ??=
      a.thumbnailDataWithSize(const ThumbnailSize.square(240), quality: 80);

  void _toggle(AssetEntity a) => setState(() {
        if (!_selected.remove(a.id)) _selected.add(a.id);
      });

  void _done() {
    final picked = _assets.where((a) => _selected.contains(a.id)).toList();
    Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final permission = _permission;
    return Scaffold(
      appBar: AppBar(
        title: _albums.length > 1
            ? DropdownButtonHideUnderline(
                child: DropdownButton<AssetPathEntity>(
                  value: _album,
                  isExpanded: true,
                  items: [
                    for (final a in _albums)
                      DropdownMenuItem(value: a, child: Text(a.name, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (a) {
                    if (a == null) return;
                    setState(() => _album = a);
                    _resetAndLoad();
                  },
                ),
              )
            : const Text('Choose photos & videos'),
        actions: [
          if (_assets.isNotEmpty)
            TextButton(
              onPressed: () => setState(() {
                final allSelected = _assets.every((a) => _selected.contains(a.id));
                if (allSelected) {
                  _selected.removeAll(_assets.map((a) => a.id));
                } else {
                  _selected.addAll(_assets.map((a) => a.id));
                }
              }),
              child: const Text('Select all'),
            ),
        ],
      ),
      body: switch (permission) {
        null => const Center(child: CircularProgressIndicator()),
        _ when !permission.hasAccess => _noAccess(context),
        _ => Column(
            children: [
              if (permission == PermissionState.limited) _limitedBanner(context),
              Expanded(child: _grid()),
            ],
          ),
      },
      bottomNavigationBar: _selected.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _done,
                  icon: const Icon(Icons.visibility_off_outlined),
                  label: Text('Hide ${_selected.length} item${_selected.length == 1 ? '' : 's'}'),
                ),
              ),
            ),
    );
  }

  Widget _grid() {
    if (_assets.isEmpty && !_loadingPage) {
      return const Center(child: Text('No photos or videos found.'));
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) _loadMore();
        return false;
      },
      child: GridView.builder(
        padding: const EdgeInsets.all(2),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 120,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
        ),
        itemCount: _assets.length,
        itemBuilder: (context, i) {
          final a = _assets[i];
          final selected = _selected.contains(a.id);
          return GestureDetector(
            onTap: () => _toggle(a),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FutureBuilder<Uint8List?>(
                  future: _thumb(a),
                  builder: (context, snap) => snap.data == null
                      ? const ColoredBox(color: Colors.black12)
                      : Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true),
                ),
                if (a.type == AssetType.video)
                  Positioned(
                    left: 4,
                    bottom: 4,
                    child: Row(children: [
                      const Icon(Icons.videocam, color: Colors.white, size: 16),
                      const SizedBox(width: 2),
                      Text(_duration(a.videoDuration),
                          style: const TextStyle(color: Colors.white, fontSize: 11,
                              shadows: [Shadow(blurRadius: 3)])),
                    ]),
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  color: selected ? Colors.black38 : Colors.transparent,
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: Icon(
                    selected ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: selected ? Theme.of(context).colorScheme.primary : Colors.white,
                    shadows: const [Shadow(blurRadius: 4)],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _limitedBanner(BuildContext context) {
    return MaterialBanner(
      content: const Text('You allowed access to selected photos only.'),
      actions: [
        TextButton(
          onPressed: () async {
            await VaultSession.withoutAutoLock(() => PhotoManager.presentLimited());
            _loadAlbums();
          },
          child: const Text('Select more'),
        ),
      ],
    );
  }

  Widget _noAccess(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_library_outlined, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Allow access to photos', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'To hide photos from your Gallery, Flexculator needs access to them so it can '
              'move the ones you choose into the vault. Nothing is uploaded anywhere.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () async {
                await VaultSession.withoutAutoLock(() => PhotoManager.openSetting());
                _requestPermission();
              },
              child: const Text('Open settings'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop('system_picker'),
              child: const Text('Use system picker instead (copies only, originals stay in Gallery)'),
            ),
          ],
        ),
      ),
    );
  }

  static String _duration(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
