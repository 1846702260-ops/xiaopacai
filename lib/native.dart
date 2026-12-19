part of 'main.dart';

const fullEdition = bool.fromEnvironment('PACAI_FULL');
const nativeRooms = ['chat', 'feed', 'ideas', 'goals', 'library'];
const _catalog = <String, List<(String, IconData, String)>>{
  '智能体': [
    ('chat', Icons.forum_outlined, '原生主聊天'),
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
    ('library', Icons.widgets_outlined, '原生资源库'),
  ],
  '模型与用量': [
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
  '原生设置': [
    ('settings', Icons.settings_outlined, '全部原生设置'),
    ('appearance', Icons.palette_outlined, '外观与显示'),
    ('permissions', Icons.shield_outlined, '工具权限'),
    ('background', Icons.notifications_none, '后台与通知'),
    ('network', Icons.wifi, '网络与代理'),
    ('privacy', Icons.lock_outline, '数据控制'),
    ('logs', Icons.receipt_long_outlined, '运行日志'),
  ],
};

extension LocalMuse on _StudioState {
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
        notice('无法打开原生功能，请确认安装的是完整版');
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
      '本机工作台',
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
              Text(
                '使用内置 nanoMuse。原生会话和模型独立保存，返回后保留小趴菜草稿。',
                style: style(13, muted),
              ),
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
