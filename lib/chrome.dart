part of 'main.dart';

// Nested clips accumulate blur toward the safe area. Leave the content edge
// transparent so the last line of text never hits a tinted rectangle.
class _EdgeGlass extends StatelessWidget {
  final bool top;
  const _EdgeGlass({this.top = false});
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        for (final (fraction, sigma) in const [(.80, 1.65), (.55, 6.0)])
          Align(
            alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
            child: FractionallySizedBox(
              widthFactor: 1,
              heightFactor: fraction,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: top ? Alignment.topCenter : Alignment.bottomCenter,
              end: top ? Alignment.bottomCenter : Alignment.topCenter,
              colors: const [
                Color(0x99000000),
                Color(0x57000000),
                Color(0x00000000),
              ],
              stops: const [0, .48, 1],
            ),
          ),
        ),
      ],
    ),
  );
}

const _tabs = [0, 1, 2, 3, 4];

class _Dock extends StatefulWidget {
  final int section;
  final bool motion, badge;
  final ValueChanged<int> jump;
  const _Dock(this.section, this.motion, this.badge, this.jump);
  @override
  State<_Dock> createState() => _DockState();
}

class _DockState extends State<_Dock> {
  double? drag;
  @override
  Widget build(BuildContext context) {
    final selected = widget.section;
    final animate = widget.motion && !MediaQuery.disableAnimationsOf(context);
    return Center(
      child: SizedBox(
        width: math.min(430, MediaQuery.sizeOf(context).width - 36),
        height: 52,
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth / _tabs.length;
            void move(Offset p) {
              final next = (p.dx / width - .5).clamp(0.0, 4.0);
              final previous = drag?.round() ?? selected;
              setState(() => drag = next);
              if (next.round() != previous) {
                widget.jump(_tabs[next.round()]);
              }
            }

            void release() => setState(() => drag = null);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => move(d.localPosition),
              onHorizontalDragUpdate: (d) => move(d.localPosition),
              onHorizontalDragEnd: (_) => release(),
              onHorizontalDragCancel: release,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TweenAnimationBuilder<double>(
                    duration: Duration(
                      milliseconds: !animate
                          ? 0
                          : drag != null
                          ? 55
                          : 290,
                    ),
                    curve: Curves.easeOutCubic,
                    tween: Tween(end: drag ?? selected.toDouble()),
                    builder: (_, x, child) {
                      final stretch = animate
                          ? math.sin(x * math.pi).abs() * .19
                          : 0;
                      return Align(
                        alignment: Alignment(x / 2 - 1, 0),
                        child: Transform.scale(
                          scaleX: 1.0 + stretch,
                          scaleY: 1 - stretch * .43,
                          child: child,
                        ),
                      );
                    },
                    child: SizedBox(
                      width: width,
                      child: Center(
                        child: Container(
                          width: width * .81,
                          height: 45,
                          decoration: BoxDecoration(
                            color: const Color(0x22b5b5bc),
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final (index, id) in _tabs.indexed)
                        Expanded(
                          child: Semantics(
                            selected: selected == index,
                            button: true,
                            child: Tooltip(
                              message: sections[id],
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => widget.jump(id),
                                child: Center(
                                  child: AnimatedScale(
                                    scale: selected == index ? 1.07 : .92,
                                    curve: Curves.easeOutBack,
                                    duration: Duration(
                                      milliseconds: animate ? 285 : 0,
                                    ),
                                    child: Badge(
                                      isLabelVisible:
                                          index == 3 && widget.badge,
                                      backgroundColor: lime,
                                      child: index == 0 || index == 4
                                          ? CustomPaint(
                                              size: const Size.square(24),
                                              painter: _TabGlyph(
                                                index,
                                                selected == index,
                                              ),
                                            )
                                          : Icon(
                                              selected == index
                                                  ? [
                                                      Icons.chat,
                                                      Icons.feed_rounded,
                                                      Icons.lightbulb_rounded,
                                                      Icons.check_box_rounded,
                                                      Icons.widgets,
                                                    ][index]
                                                  : symbols[index],
                                              size: 24,
                                              color: selected == index
                                                  ? Colors.white
                                                  : Colors.white70,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TabGlyph extends CustomPainter {
  final int index;
  final bool active;
  const _TabGlyph(this.index, this.active);
  @override
  void paint(Canvas c, Size size) {
    final paint = Paint()
      ..color = active ? Colors.white : const Color(0xaaffffff)
      ..style = active ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.85;
    if (index == 0) {
      final path = Path()
        ..moveTo(7, 4)
        ..quadraticBezierTo(11, -1, 16, 3)
        ..quadraticBezierTo(22, 3, 21, 10)
        ..quadraticBezierTo(25, 15, 19, 18)
        ..quadraticBezierTo(17, 24, 11, 21)
        ..quadraticBezierTo(4, 23, 4, 16)
        ..quadraticBezierTo(-1, 12, 3, 8)
        ..quadraticBezierTo(3, 5, 7, 4)
        ..close();
      if (active) c.saveLayer(Offset.zero & size, Paint());
      c.drawPath(path, paint);
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      if (active) paint.blendMode = BlendMode.clear;
      for (final x in [7.0, 13.0]) {
        c.drawPath(
          Path()
            ..moveTo(x, 12)
            ..quadraticBezierTo(x + 1.6, 9.4, x + 3.3, 11.5),
          paint,
        );
      }
      if (active) c.restore();
    } else {
      for (final x in [6.8, 17.2]) {
        for (final y in [6.8, 17.2]) {
          c.drawCircle(Offset(x, y), active ? 4.1 : 3.6, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_TabGlyph old) =>
      old.active != active || old.index != index;
}

// Keep the platform selection handles, magnifier and clipboard actions.
Widget _editMenu(BuildContext context, EditableTextState editor) {
  const labels = {
    ContextMenuButtonType.copy: '复制',
    ContextMenuButtonType.cut: '剪切',
    ContextMenuButtonType.paste: '粘贴',
    ContextMenuButtonType.selectAll: '全选',
    ContextMenuButtonType.lookUp: '查询',
    ContextMenuButtonType.searchWeb: '搜索网页',
    ContextMenuButtonType.share: '分享',
    ContextMenuButtonType.liveTextInput: '扫描文本',
  };
  final actions = editor.contextMenuButtonItems;
  return AdaptiveTextSelectionToolbar.buttonItems(
    anchors: editor.contextMenuAnchors,
    buttonItems: [
      for (final type in labels.keys)
        for (final item in actions)
          if (item.type == type) item.copyWith(label: labels[type]),
    ],
  );
}

extension ActionMenu on _StudioState {
  Future<void> showActions() async {
    FocusScope.of(context).unfocus();
    final animate = motion && !MediaQuery.disableAnimationsOf(context);
    final actions = <(String, IconData, VoidCallback)>[
      ('新对话', Icons.edit_square, open),
      ('搜索会话', Icons.search_rounded, openMenu),
      ('模型与思考强度', Icons.layers_outlined, models),
      if (fullEdition) ...[
        ('本机工作台', Icons.apps_rounded, nativeHub),
        ('原生主聊天', Icons.forum_outlined, () => launchNative('chat')),
        if (input.text.trim().isNotEmpty && !recording && section == 0)
          (
            '带入草稿文字',
            Icons.edit_note,
            () => launchNative('draft:${input.text}'),
          ),
      ],
      (
        fullEdition ? 'nanoMuse 远程服务' : 'nanoMuse 工作台',
        Icons.bubble_chart_outlined,
        museHub,
      ),
      if (isMuse && museBound && current['thread'] != null)
        ('重命名远程会话', Icons.drive_file_rename_outline, renameMuse),
      if (items.isNotEmpty) ('分享对话文字', Icons.ios_share, shareChat),
      ('设置', Icons.tune_rounded, settings),
    ];
    final action = await showGeneralDialog<VoidCallback>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '关闭更多操作',
      barrierColor: const Color(0x30000000),
      transitionDuration: Duration(milliseconds: animate ? 165 : 0),
      pageBuilder: (c, animation, secondary) => SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 14),
        child: Padding(
          padding: const EdgeInsets.only(top: 58, bottom: 8),
          child: Align(
            alignment: Alignment.topRight,
            child: ScaleTransition(
              alignment: Alignment.topRight,
              scale: Tween(begin: .90, end: 1.0).animate(
                animation.drive(CurveTween(curve: Curves.easeOutCubic)),
              ),
              child: FadeTransition(
                opacity: animation,
                child: RepaintBoundary(
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: 224,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(color: Colors.white24, width: .7),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x50000000),
                            blurRadius: 24,
                            offset: Offset(0, 10),
                          ),
                        ],
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xfa303438), Color(0xfa17191b)],
                        ),
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (i, (label, icon, run))
                                in actions.indexed) ...[
                              if (i != 0)
                                const Divider(
                                  height: 1,
                                  thickness: .5,
                                  color: Colors.white12,
                                  indent: 16,
                                  endIndent: 16,
                                ),
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => Navigator.pop(c, run),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 17,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          icon,
                                          size: 20,
                                          color: i == 0 ? lime : Colors.white,
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text(label, style: style(15)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (_, a, b, child) => child,
    );
    if (mounted) action?.call();
  }
}
