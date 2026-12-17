import 'package:flutter/material.dart';

import '../widgets/common.dart';

class MediaImageViewer extends StatefulWidget {
  const MediaImageViewer({super.key, required this.images, required this.index, this.canRefresh = false});
  final List<Uri> images;
  final int index;
  final bool canRefresh;

  @override
  State<MediaImageViewer> createState() => _MediaImageViewerState();
}

class _MediaImageViewerState extends State<MediaImageViewer> {
  late final PageController _pages = PageController(initialPage: widget.index);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(title: Text(context.tr('photo.view'))),
    body: SafeArea(child: PageView.builder(
      controller: _pages,
      itemCount: widget.images.length,
      itemBuilder: (_, index) => InteractiveViewer(
        child: Center(child: Image.network(
          widget.images[index].toString(),
          fit: BoxFit.contain,
          semanticLabel: '${context.tr('work.photo')} ${index + 1}',
          loadingBuilder: (_, child, progress) => progress == null ? child : const CircularProgressIndicator(),
          errorBuilder: (context, _, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.tr('photo.error'), style: const TextStyle(color: Colors.white)),
              if (widget.canRefresh) FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(context.tr('retry')),
              ),
            ],
          ),
        )),
      ),
    )),
  );
}

