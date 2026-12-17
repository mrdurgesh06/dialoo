import '../../core/media/media_image_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';

import '../../core/widgets/common.dart';
import 'booking_data.dart';

class BookingPhotoGallery extends ConsumerStatefulWidget {
  const BookingPhotoGallery({
    super.key,
    required this.bookingId,
    this.workStage,
  });
  final int bookingId;
  final String? workStage;

  @override
  ConsumerState<BookingPhotoGallery> createState() =>
      _BookingPhotoGalleryState();
}

class _BookingPhotoGalleryState extends ConsumerState<BookingPhotoGallery> {
  List<BookingPhotoView>? _photos;
  bool _uploadEnabled = false;
  bool _uploading = false;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.workStage != null) _loadConfig();
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _load(); });
  }

  @override
  void didUpdateWidget(covariant BookingPhotoGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.workStage != null && oldWidget.workStage == null) _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      final enabled = await ref
          .read(bookingRepositoryProvider)
          .workPhotoUploadEnabled();
      if (mounted) setState(() => _uploadEnabled = enabled);
    } catch (_) {
      // Existing galleries remain available if the upload check fails.
    }
  }

  Future<void> _upload(ImageSource source) async {
    final purpose = widget.workStage;
    if (purpose == null || _uploading) return;
    setState(() => _uploading = true);
    try {
      final photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (!mounted || photo == null || widget.workStage != purpose) return;
      final lower = photo.name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : (lower.endsWith('.jpg') || lower.endsWith('.jpeg'))
          ? 'image/jpeg'
          : null;
      if (mime == null || await photo.length() > 5 * 1024 * 1024) {
        if (mounted) {
          showSnack(context, context.tr('photo.format'), error: true);
        }
        return;
      }
      final bytes = await photo.readAsBytes();
      if (!mounted || widget.workStage != purpose) return;
      await ref
          .read(bookingRepositoryProvider)
          .uploadWorkPhoto(widget.bookingId, purpose, photo.name, bytes, mime);
      if (mounted) await _load();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _load() async {
    if (_loading || !mounted) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final photos = await ref
          .read(bookingRepositoryProvider)
          .bookingPhotos(widget.bookingId);
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(List<BookingPhotoView> photos, Uri selected) async {
    final images = photos.where((photo) => !photo.video).toList();
    final retry = await Navigator.of(context).push<bool>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => MediaImageViewer(
        images: images.map((image) => image.url).toList(),
        canRefresh: true,
        index: images.indexWhere((image) => image.url == selected),
      ),
    ));
    if (retry == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final stage = widget.workStage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_uploadEnabled && stage != null) ...[
          Text(context.tr(stage == 'BEFORE' ? 'photo.before' : 'photo.after')),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _uploading
                    ? null
                    : () => _upload(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(context.tr('photo.camera')),
              ),
              OutlinedButton.icon(
                onPressed: _uploading
                    ? null
                    : () => _upload(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(context.tr('photo.gallery')),
              ),
            ],
          ),
          if (_uploading) const LinearProgressIndicator(),
        ],
        OutlinedButton.icon(
          onPressed: _loading || _uploading ? null : _load,
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(context.tr(_loading ? 'loading' : _failed ? 'retry' : 'photo.view')),
        ),
        if (_loading && _photos == null)
          const SkeletonBox(height: 76),
        if (_failed) Text(context.tr('photo.error')),
        if (_photos?.isEmpty == true) Text(context.tr('photo.empty')),
        if (_photos case final photos?)
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              for (final (purpose, title) in [
                ('ATTACHMENT', 'photo.attachments'),
                ('BEFORE', 'photo.before'),
                ('AFTER', 'photo.after'),
              ])
                if (photos.any((photo) => photo.purpose == purpose))
                  _group(
                    context,
                    title,
                    photos.where((photo) => photo.purpose == purpose).toList(),
                  ),
            ],
          ),
      ],
    );
  }

  Widget _group(
    BuildContext context,
    String title,
    List<BookingPhotoView> photos,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr(title), style: Theme.of(context).textTheme.titleSmall),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final photo in photos)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (photo.video)
                    SizedBox.square(
                      dimension: 88,
                      child: Stack(fit: StackFit.expand, children: [
                        if (photo.thumbnailUrl case final Uri poster when poster.scheme == 'https' && poster.host.isNotEmpty)
                          Image.network(poster.toString(), fit: BoxFit.cover, cacheWidth: 176,
                            errorBuilder: (_, _, _) => const SizedBox.shrink()),
                        IconButton.filledTonal(
                          onPressed: () async {
                            final retry = await showDialog<bool>(context: context,
                              builder: (_) => _BookingVideoDialog(url: photo.url, canRefresh: true));
                            if (retry == true && mounted) await _load();
                          },
                          icon: const Icon(Icons.play_circle_outline),
                          tooltip: context.tr('video.play'),
                        ),
                      ]),
                    )
                  else
                  InkWell(
                    onTap: () => _open(photos, photo.url),
                    child: Image.network(
                      photo.url.toString(),
                      width: 88,
                      height: 88,
                      cacheWidth: 176,
                      fit: BoxFit.cover,
                      semanticLabel: context.tr(title),
                      frameBuilder: (_, child, frame, synchronous) =>
                          synchronous || frame != null ? child : const SkeletonBox(height: 88, width: 88),
                      errorBuilder: (_, _, _) => SizedBox.square(
                        dimension: 88,
                        child: IconButton(
                          tooltip: context.tr('retry'),
                          onPressed: _loading || _uploading ? null : _load,
                          icon: const Icon(Icons.refresh),
                        ),
                      ),
                    ),
                  ),
                  if (photo.uploadedAt case final uploadedAt?)
                    Text(
                      DateFormat.MMMd().add_jm().format(uploadedAt.toLocal()),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _BookingVideoDialog extends StatefulWidget {
  const _BookingVideoDialog({required this.url, this.canRefresh = false});
  final bool canRefresh;
  final Uri url;

  @override
  State<_BookingVideoDialog> createState() => _BookingVideoDialogState();
}

class _BookingVideoDialogState extends State<_BookingVideoDialog> {
  late final VideoPlayerController _controller;
  late final Future<void> _ready;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(widget.url);
    _ready = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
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
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: FutureBuilder<void>(
        future: _ready,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _failure(context);
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(height: 140, child: Center(child: CircularProgressIndicator()));
          }
          return ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: _controller,
          builder: (context, state, _) {
            if (state.hasError) return _failure(context);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(aspectRatio: state.aspectRatio, child: VideoPlayer(_controller)),
                VideoProgressIndicator(_controller, allowScrubbing: true),
                Text(state.duration.toString().split('.').first),
                IconButton(
                  tooltip: context.tr(state.isPlaying ? 'video.pause' : 'video.play'),
                  onPressed: state.isPlaying ? _controller.pause : _controller.play,
                  icon: Icon(state.isPlaying ? Icons.pause : Icons.play_arrow),
                ),
              ],
            );
          },
        );
        },
      ),
    ),
  );
}
