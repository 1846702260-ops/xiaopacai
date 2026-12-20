part of 'legacy.dart';

const fullEdition = bool.fromEnvironment('PACAI_FULL');
const nativeRooms = ['chat', 'feed', 'ideas', 'goals', 'library'];
const _catalog = <String, List<(String, IconData, String)>>{
  '智能体': [
    ('chat', Icons.forum_outlined, '智能对话'),
    ('classic', Icons.view_sidebar_outlined, '经典会话与工作区'),
    ('soul', Icons.favorite_border_rounded, '性格与身份'),
    ('avatar', Icons.face_retouching_natural, '形象工作室'),
    ('memory', Icons.psychology_outlined, '本机长期记忆'),
    ('skills', Icons.extension_outlined, '技能管理'),
  ],
  '探索与执行': [
    ('feed', Icons.feed_outlined, '智能动态'),
    ('ideas', Icons.lightbulb_outline, '灵感与建议'),
    ('goals', Icons.flag_outlined, '智能目标'),
    ('routines', Icons.schedule_rounded, '定时任务'),
    ('library', Icons.widgets_outlined, '智能文件'),
  ],
  '模型与用量': [
    ('setup', Icons.tips_and_updates_outlined, '连接向导'),
    ('chatModel', Icons.chat_outlined, '智能对话模型'),
    ('providers', Icons.layers_outlined, '模型服务商'),
    ('models', Icons.tune, '模型分配'),
    ('media', Icons.movie_filter_outlined, '图像与视频模型'),
    ('usage', Icons.data_usage, '用量统计'),
    ('cloud', Icons.cloud_outlined, 'nanoMuse 云账户'),
  ],
  '设备与工具': [
    ('connectors', Icons.hub_outlined, '连接器'),
    ('devices', Icons.computer, '电脑与设备'),
    ('coding', Icons.code_rounded, '编程智能体'),
    ('terminal', Icons.terminal, 'Linux 终端'),
    ('env', Icons.key_outlined, '环境变量'),
    ('hands', Icons.touch_app_outlined, '设备操作 · 实验性'),
  ],
  '文件与存储': [
    ('chatFiles', Icons.attach_file, '会话文件'),
    ('systemFiles', Icons.folder_open, '系统文件'),
    ('shared', Icons.folder_shared_outlined, '共享文件夹'),
    ('mounts', Icons.drive_folder_upload_outlined, '挂载外部文件夹'),
    ('storage', Icons.storage, '存储管理'),
    ('backup', Icons.restore_rounded, '备份与恢复'),
  ],
  '系统设置': [
    ('settings', Icons.settings_outlined, '全部系统设置'),
    ('appearance', Icons.palette_outlined, '外观与显示'),
    ('permissions', Icons.shield_outlined, '工具权限'),
    ('background', Icons.notifications_none, '后台与通知'),
    ('network', Icons.wifi, '网络与代理'),
    ('privacy', Icons.lock_outline, '数据控制'),
    ('logs', Icons.receipt_long_outlined, '运行日志'),
  ],
};

final shellObserver = ShellObserver();

class ShellObserver extends NavigatorObserver {
  VoidCallback? change;
  bool modal = false;
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    modal = !topRoute.isFirst;
    change?.call();
  }
}

extension LocalMuse on _StudioState {
  Future<void> shellEvent(String event) async {
    try {
      await _StudioState.platform.invokeMethod<void>('shellEvent', {
        'event': event,
      });
    } on MissingPluginException {
      /* Standalone edition owns its own dock. */
    }
  }

  void syncCover() {
    if (!integrated) return;
    final covered = voice || shellObserver.modal || !menu.isDismissed;
    if (covered == sentCover) return;
    sentCover = covered;
    shellEvent(covered ? 'cover' : 'reveal');
  }

  void syncPocket() {
    if (!integrated) return;
    sentBusy = busy;
    final state = jsonEncode({
      'name': petName,
      'background': backdrop,
      'haze': haze,
      'remaining': todos.where((row) => row['done'] != true).length,
      'tasks': todos.indexed
          .where((pair) => pair.$2['done'] != true)
          .take(3)
          .map((pair) => {'index': pair.$1, 'title': taskLabel(pair.$2)})
          .toList(),
      'skin': skin,
      'size': petSize,
      'pet': showPet,
      'accent': lime.toARGB32(),
      'busy': busy,
      'titles': [for (final row in history) pocketTitle(row)],
    });
    if (state == sentState) return;
    sentState = state;
    shellEvent('state:$state');
  }

  String pocketTitle(dynamic row) {
    final entries = row['items'] as List;
    final value =
        (row['title'] ??
                (entries.isEmpty ? '' : entries.first['content']) ??
                '')
            .toString()
            .trim();
    return value.isEmpty ? '图片对话' : value.characters.take(44).toString();
  }

  String taskLabel(dynamic row) =>
      row['text'].toString().characters.take(100).toString();

  void handleRoom(dynamic data) {
    final index = nativeRooms.indexOf(data['room']);
    if (index < 0) return;
    if (!integrated) {
      integrated = true;
      syncPocket();
      syncCover();
    }
    agentModel = data['model'] ?? '';
    nativeActive = data['visible'] != true;
    final command = data['command'] as String? ?? '';
    if (command.startsWith('done:')) {
      final n = int.tryParse(command.split(':')[1]);
      if (n != null &&
          n >= 0 &&
          n < todos.length &&
          command == 'done:$n:${taskLabel(todos[n])}' &&
          todos[n]['done'] != true) {
        todos[n]['done'] = true;
        persist();
      }
    }
    if (nativeActive) {
      composerFocus.unfocus();
      if (recording) stopMic();
      if (speaking >= 0) stopSound();
      return;
    }
    if (section != index || command == 'top') jump(index, fromHost: true);
    if (command == 'settings') settings();
    if (command == 'spaces') manageSpaces();
    if (command.startsWith('history:')) {
      final n = int.tryParse(command.substring(8));
      if (n != null && n >= 0 && n < history.length) {
        if (busy) {
          notice('当前对话仍在回复中');
        } else {
          open(history[n]);
        }
      }
    }
    if (section == 0 && !upwards && busy) bottom();
  }

  Future<void> launchNative(String route) async {
    if (!fullEdition || nativeActive) return;
    FocusScope.of(context).unfocus();
    stopMic();
    stopSound();
    if (input.text.isNotEmpty) persist();
    nativeActive = true;
    refresh();
    try {
      await _StudioState.platform.invokeMethod<void>('openNative', route);
    } catch (_) {
      nativeActive = false;
      if (mounted) {
        refresh();
        notice('打开失败，请稍后重试');
      }
    }
  }

  Widget nativeLinks(List<String> links, {BuildContext? modal}) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            for (final route in links)
              for (final (id, icon, title) in _catalog.values.expand((v) => v))
                if (id == route)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: Icon(icon, size: 17, color: lime),
                      backgroundColor: lime.withValues(alpha: .075),
                      shape: const StadiumBorder(),
                      side: BorderSide(color: lime.withValues(alpha: .22)),
                      label: Text(title, style: style(13)),
                      onPressed: () {
                        if (modal != null) Navigator.pop(modal);
                        launchNative(route);
                      },
                    ),
                  ),
          ],
        ),
      );

  void nativeHub() {
    var filter = '';
    sheet(
      '全部工具',
      (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final results = {
            for (final e in _catalog.entries)
              e.key: e.value
                  .where(
                    (v) => '${e.key} ${v.$1} ${v.$3}'.toLowerCase().contains(
                      filter,
                    ),
                  )
                  .toList(),
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('搜索聊天、创作、设备和文件工具。', style: style(13, muted)),
              gap,
              TextField(
                onChanged: (s) => update(() => filter = s.trim().toLowerCase()),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: '搜索功能',
                ),
              ),
              if (results.values.every((v) => v.isEmpty))
                const Padding(
                  padding: EdgeInsets.all(22),
                  child: Text('没有匹配的功能'),
                ),
              for (final group in results.entries)
                if (group.value.isNotEmpty) ...[
                  gap,
                  Text(group.key, style: style(13, lime, FontWeight.w600)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: glass(radius: 20),
                    child: Column(
                      children: [
                        for (final (id, icon, name) in group.value)
                          ListTile(
                            key: ValueKey('native-$id'),
                            leading: Icon(
                              icon,
                              color: Colors.white70,
                              size: 21,
                            ),
                            title: Text(name, style: style(15)),
                            trailing: const Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: muted,
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              launchNative(id);
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              gap,
              Text(
                '原生功能基于 nanoMuse 1.0.12 与 OpenMinis，遵循 GPL-3.0-or-later。部分功能需要账号或 Apple 签名权限。',
                style: style(12, muted),
              ),
            ],
          );
        },
      ),
    );
  }
}
