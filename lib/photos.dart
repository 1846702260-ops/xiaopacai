part of 'legacy.dart';

List<String> pictures(Map message) => [
  if (message['image'] is String) message['image'],
  ...?(message['images'] as List?)?.cast<String>(),
];

String summaryText(Map m) =>
    m['content'] == '' && pictures(m).isNotEmpty ? '[图片]' : m['content'] ?? '';

List<Data> visionParts(Map message) => [
  if (message['content'].isNotEmpty)
    {'type': 'text', 'text': message['content']},
  for (final data in pictures(message))
    {
      'type': 'image_url',
      'image_url': {'url': 'data:image/jpeg;base64,$data'},
    },
];

extension Pictures on _StudioState {
  MemoryImage source(String data) {
    final hit = photoCache.remove(data);
    if (photoCache.length >= 32) photoCache.remove(photoCache.keys.first);
    return photoCache[data] = hit ?? MemoryImage(base64Decode(data));
  }

  void attach(String data) {
    if (photos.length >= 6) {
      notice('每次最多添加 6 张图片');
      return;
    }
    photos.add(data);
    refresh();
  }

  void preview(List<String> images, int start) {
    FocusManager.instance.primaryFocus?.unfocus();
    final list = List<String>.of(images);
    final controller = PageController(initialPage: start);
    var index = start;
    showDialog<void>(
      context: context,
      useSafeArea: false,
      barrierColor: Colors.black,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => Material(
          color: Colors.black,
          child: Stack(
            children: [
              PageView.builder(
                controller: controller,
                itemCount: list.length,
                onPageChanged: (i) => update(() => index = i),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => Navigator.pop(c),
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 6,
                    child: Image(image: source(list[i]), fit: BoxFit.contain),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      frost(
                        IconButton(
                          tooltip: '关闭预览',
                          onPressed: () => Navigator.pop(c),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                      Text('${index + 1} / ${list.length}', style: style(15)),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  Widget photoGrid(List<String> images, {bool draft = false}) {
    final single = !draft && images.length == 1;
    final side = math.min(
      99.0,
      (MediaQuery.sizeOf(context).width * .78 - 40) / 2,
    );
    Widget tile(int i) => RepaintBoundary(
      child: SizedBox(
        width: single
            ? math.min(250.0, MediaQuery.sizeOf(context).width * .78 - 34)
            : draft
            ? 78
            : side,
        height: single
            ? 215
            : draft
            ? 78
            : side,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              label: '预览图片 ${i + 1}',
              child: GestureDetector(
                key: ValueKey('${draft ? "draft" : "sent"}-photo-$i'),
                onTap: () => preview(images, i),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image(
                    image: source(images[i]),
                    gaplessPlayback: true,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
            ),
            if (draft)
              Positioned(
                top: 1,
                right: 1,
                child: IconButton(
                  tooltip: '移除图片',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black87,
                    minimumSize: const Size(30, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () {
                    photos.removeAt(i);
                    refresh();
                  },
                  icon: const Icon(Icons.close, size: 18),
                ),
              ),
          ],
        ),
      ),
    );
    if (draft)
      return SizedBox(
        height: 88,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
          scrollDirection: Axis.horizontal,
          itemCount: images.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => tile(i),
        ),
      );
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: List.generate(images.length, tile),
    );
  }
}
