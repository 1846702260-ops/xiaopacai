part of 'main.dart';

// Use a single bounded blur toward the safe area. Leave the content edge
// transparent so the last line of text never hits a tinted rectangle.
class _EdgeGlass extends StatelessWidget {
  final bool top;
  final double frost;
  const _EdgeGlass({this.top = false, this.frost = 5});
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (frost > 0 && !RenderBudget.saving(context))
          Align(
            alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
            child: FractionallySizedBox(
              widthFactor: 1,
              heightFactor: .60,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: frost, sigmaY: frost),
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
              colors: daylight
                  ? const [
                      Color(0xcaeff5fa),
                      Color(0x76eff5fa),
                      Color(0x00eff5fa),
                    ]
                  : const [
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
        ('全部工具', Icons.apps_rounded, nativeHub),
        ('智能对话', Icons.forum_outlined, () => launchNative('chat')),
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
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: daylight
                              ? const [Colors.white, Color(0xfaf1f3f6)]
                              : const [Color(0xfa303438), Color(0xfa17191b)],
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
                                          color: i == 0 ? lime : foregroundInk,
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
