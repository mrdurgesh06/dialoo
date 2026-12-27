import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../network/api_client.dart';
import '../network/json.dart';
import '../providers.dart';
import '../widgets/common.dart';
import 'media_image_viewer.dart';

class DraftAttachments extends ChangeNotifier {
  DraftAttachments(this.purpose,{this.bookingId});
  final String purpose;
  final int? bookingId;
  final files = <XFile>[];
  CancelToken? _cancel;
  int? uploaded;
  bool _disposed = false;

  Future<void> save(
    ApiClient api,
    Future<void> Function(List<String>) operation,
  ) async {
    if (_cancel != null) return;
    final token = CancelToken();
    _cancel = token;
    final drafts = <String>[];
    uploaded = 0;
    notifyListeners();
    try {
      for (final file in files) {
        final mime = contentType(file.name);
        if (mime == null) throw ArgumentError('Unsupported attachment');
        final body = FormData.fromMap({
          'file': await MultipartFile.fromFile(
            file.path,
            filename: file.name,
            contentType: DioMediaType.parse(mime),
          ),
        });
        if (token.isCancelled) return;
        final result = asMap(
          await api.post('/media-drafts/$purpose', query: {if (bookingId != null) 'bookingId':bookingId}, body: body, cancel: token),
        );
        final id = toStr(result['id']);
        if (id == null) throw StateError('Missing media draft ID');
        drafts.add(id);
        uploaded = drafts.length;
        if (!_disposed) notifyListeners();
      }
      if (token.isCancelled) return;
      await operation(drafts);
      files.clear();
    } catch (_) {
      if (!token.isCancelled) rethrow;
    } finally {
      for (final id in drafts) {
        try {
          await api.delete('/media-drafts/$purpose/$id');
        } catch (_) {}
      }
      _cancel = null;
      uploaded = null;
      if (!_disposed) notifyListeners();
    }
  }

  static String? contentType(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    return null;
  }

  void changed() => notifyListeners();
  void cancel() => _cancel?.cancel();

  @override
  void dispose() {
    _disposed = true;
    cancel();
    super.dispose();
  }
}

class DraftPicker extends ConsumerStatefulWidget {
  const DraftPicker({super.key, required this.drafts, this.disabled = false});
  final DraftAttachments drafts;
  final bool disabled;

  @override
  ConsumerState<DraftPicker> createState() => _DraftPickerState();
}

class _DraftPickerState extends ConsumerState<DraftPicker> {
  bool _enabled = false;
  bool _video = false;
  bool _picking = false;
  int _limit = 0;

  @override
  void initState() {
    super.initState();
    _configure();
  }

  Future<void> _configure() async {
    try {
      final config = asMap(
        await ref
            .read(apiClientProvider)
            .get('/media-drafts/${widget.drafts.purpose}'),
      );
      if (!mounted) return;
      setState(() {
        _enabled = toBool(config['enabled']);
        _video = toBool(config['video']);
        _limit = toInt(config['limit']) ?? 0;
      });
    } catch (_) {}
  }

  Future<void> _pick(ImageSource source, bool video) async {
    if (_picking || widget.disabled) return;
    setState(() => _picking = true);
    try {
      final picker = ImagePicker();
      final file = video
          ? await picker.pickVideo(
              source: source,
              maxDuration: const Duration(seconds: 30),
            )
          : await picker.pickImage(
              source: source,
              maxWidth: 1920,
              maxHeight: 1920,
              imageQuality: 85,
            );
      if (file == null || !mounted || widget.disabled) return;
      final mime = DraftAttachments.contentType(file.name);
      final videoCount = widget.drafts.files
          .where(
            (file) => DraftAttachments.contentType(file.name) == 'video/mp4',
          )
          .length;
      if (mime == null ||
          (video && mime != 'video/mp4') ||
          (!video && mime == 'video/mp4') ||
          (video && videoCount >= 2) ||
          await file.length() > (video ? 25 : 5) * 1024 * 1024) {
        if (mounted) {
          showSnack(
            context,
            context.tr(video ? 'video.format' : 'photo.format'),
            error: true,
          );
        }
        return;
      }
      if (mounted && !widget.disabled && widget.drafts.files.length < _limit) {
        widget.drafts.files.add(file);
        widget.drafts.changed();
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: widget.drafts,
      builder: (context, _) {
        final controller = widget.drafts;
        final disabled =
            widget.disabled || _picking || controller.uploaded != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (final (source, video, label) in [
                  (ImageSource.camera, false, 'photo.camera'),
                  (ImageSource.gallery, false, 'photo.gallery'),
                  if (_video) (ImageSource.camera, true, 'video.record'),
                  if (_video) (ImageSource.gallery, true, 'video.select'),
                ])
                  OutlinedButton(
                    onPressed: disabled || controller.files.length >= _limit
                        ? null
                        : () => _pick(source, video),
                    child: Text(context.tr(label)),
                  ),
              ],
            ),
            for (final file in controller.files)
              ListTile(
                leading: DraftAttachments.contentType(file.name) == 'video/mp4'
                    ? const Icon(Icons.movie_outlined)
                    : Image.file(
                        File(file.path),
                        width: 42,
                        height: 42,
                        fit: BoxFit.cover,
                        cacheWidth: 84,
                      ),
                title: Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  tooltip: context.tr('photo.remove'),
                  icon: const Icon(Icons.close),
                  onPressed: disabled
                      ? null
                      : () {
                          controller.files.remove(file);
                          controller.changed();
                        },
                ),
              ),
            if (controller.uploaded case final uploaded?
                when controller.files.isNotEmpty) ...[
              LinearProgressIndicator(
                value: uploaded / controller.files.length,
              ),
              TextButton(
                onPressed: controller.cancel,
                child: Text(context.tr('photo.cancel')),
              ),
            ],
          ],
        );
      },
    );
  }
}

class FeatureAssetGallery extends StatelessWidget {
  const FeatureAssetGallery({super.key, required this.assets, this.onRefresh});
  final Object? assets;
  final Future<void> Function()? onRefresh;

  Uri? _https(Object? value) {
    final uri = Uri.tryParse(toStr(value) ?? '');
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty ? uri : null;
  }

  @override
  Widget build(BuildContext context) {
    final rows = asMapList(assets);
    final photos = [
      for (final row in rows)
        if (row['contentType'] != 'video/mp4' && _https(row['url']) != null) _https(row['url'])!,
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final row in rows)
          if (Uri.tryParse(toStr(row['url']) ?? '') case final Uri uri
              when uri.scheme == 'https' && uri.host.isNotEmpty)
            if (row['contentType'] == 'video/mp4')
              SizedBox.square(
                dimension: 88,
                child: Stack(fit: StackFit.expand, children: [
                  if (_https(row['thumbnailUrl']) case final Uri thumbnail)
                    Image.network(thumbnail.toString(), fit: BoxFit.cover, cacheWidth: 176,
                      errorBuilder: (_, _, _) => const SizedBox.shrink()),
                  IconButton.filledTonal(
                    tooltip: context.tr('video.play'),
                    icon: const Icon(Icons.play_circle_outline),
                    onPressed: () async {
                      final retry = await showDialog<bool>(context: context,
                        builder: (_) => _VideoPlayer(url: uri, canRefresh: onRefresh != null));
                      if (retry == true && context.mounted) {
                        try { await onRefresh?.call(); }
                        catch (error) { if (context.mounted) showError(context, error); }
                      }
                    },
                  ),
                ]),
              )
            else
              InkWell(
                onTap: () async {
                  final retry = await Navigator.of(context).push<bool>(MaterialPageRoute(
                    fullscreenDialog: true,
                    builder: (_) => MediaImageViewer(images: photos, index: photos.indexOf(uri),
                      canRefresh: onRefresh != null),
                  ));
                  if (retry == true && context.mounted) {
                    try { await onRefresh?.call(); }
                    catch (error) { if (context.mounted) showError(context, error); }
                  }
                },
                child: Image.network(
                  (_https(row['thumbnailUrl']) ?? uri).toString(),
                  width: 88,
                  height: 88,
                  fit: BoxFit.cover,
                  cacheWidth: 176,
                  semanticLabel: context.tr('photo.view'),
                  frameBuilder: (context, child, frame, synchronous) {
                    if (synchronous || frame != null) return child;
                    return const SizedBox(width: 88, height: 88,
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                  },
                  errorBuilder: (_, _, _) => SizedBox(
                    width: 88, height: 88,
                    child: onRefresh == null
                      ? const Icon(Icons.broken_image_outlined)
                      : IconButton(icon: const Icon(Icons.refresh),
                          tooltip: context.tr('photo.view'),
                          onPressed: () async {
                            try { await onRefresh!(); }
                            catch (error) { if (context.mounted) showError(context, error); }
                          }),
                  ),
                ),
              ),
      ],
    );
  }
}

class _VideoPlayer extends StatefulWidget {
  const _VideoPlayer({required this.url, this.canRefresh = false});
  final bool canRefresh;
  final Uri url;
  @override
  State<_VideoPlayer> createState() => _VideoPlayerState();
}

class _VideoPlayerState extends State<_VideoPlayer> {
  late final _player = VideoPlayerController.networkUrl(widget.url);
  late final _ready = _player.initialize();

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Widget _failure(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(context.tr('video.error'), textAlign: TextAlign.center),
      if (widget.canRefresh)
        TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text(context.tr('retry'))),
    ],
  );

  @override
  Widget build(BuildContext context) => Dialog(
    child: FutureBuilder<void>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _failure(context);
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: _player,
          builder: (context, state, _) {
            if (state.hasError) return _failure(context);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(aspectRatio: state.aspectRatio, child: VideoPlayer(_player)),
                VideoProgressIndicator(_player, allowScrubbing: true),
                Text(state.duration.toString().split('.').first),
                IconButton(
                  tooltip: context.tr(state.isPlaying ? 'video.pause' : 'video.play'),
                  onPressed: state.isPlaying ? _player.pause : _player.play,
                  icon: Icon(state.isPlaying ? Icons.pause : Icons.play_arrow),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}
