import 'package:flutter/material.dart';

const nativeRooms = ['chat', 'feed', 'ideas', 'goals', 'library'];
const catalog = <String, List<(String, IconData, String)>>{
  '智能体': [
    ('design', Icons.brush_outlined, '主题与宠物'),
    ('soul', Icons.favorite_border_rounded, '性格与身份'),
    ('avatar', Icons.face_retouching_natural, '形象工作室'),
    ('memory', Icons.psychology_outlined, '本机长期记忆'),
    ('skills', Icons.extension_outlined, '技能管理'),
  ],
  '探索与执行': [('routines', Icons.schedule_rounded, '定时任务')],
  '模型与用量': [
    ('setup', Icons.tips_and_updates_outlined, '连接向导'),
    ('chatModel', Icons.chat_outlined, '默认聊天模型'),
    ('providers', Icons.layers_outlined, '模型服务商'),
    ('models', Icons.tune, '模型分配'),
    ('media', Icons.movie_filter_outlined, '图像与视频模型'),
    ('usage', Icons.data_usage, '用量统计'),
    ('cloud', Icons.cloud_outlined, 'nanoMuse 云账户'),
  ],
  '设备与工具': [
    ('hermes', Icons.bolt_rounded, '接入 Hermes Agent'),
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
    ('settings', Icons.settings_outlined, '高级偏好'),
    ('appearance', Icons.palette_outlined, '外观与显示'),
    ('permissions', Icons.shield_outlined, '工具权限'),
    ('background', Icons.notifications_none, '后台与通知'),
    ('network', Icons.wifi, '网络与代理'),
    ('privacy', Icons.lock_outline, '数据控制'),
    ('logs', Icons.receipt_long_outlined, '运行日志'),
  ],
};
