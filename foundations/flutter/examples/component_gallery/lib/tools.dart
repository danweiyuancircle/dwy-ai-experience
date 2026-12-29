import 'package:dwy_design/dwy_design.dart';
import 'package:dwy_preferences/dwy_preferences.dart';
import 'package:dwy_sign_in/dwy_sign_in.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'device_tools.dart';
import 'web_tools.dart' if (dart.library.io) 'native_tools.dart';

/// Playground actions run only when selected. Android may also restore a picker result.
class ETools extends StatefulWidget {
  const ETools({super.key});

  @override
  State<ETools> createState() => _EToolsState();
}

class _EToolsState extends State<ETools> {
  String? _recovered;
  bool _recovering = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _recovering = true;
      _recover();
    }
  }

  Future<void> _recover() async {
    try {
      _recovered = await recoverImage();
    } on Exception catch (error) {
      debugPrint('ESystemMediaPicker recovery failed: ${error.runtimeType}');
      _recovered = '未能恢复上次选择，请重新选择';
    } finally {
      if (mounted) setState(() => _recovering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android);
    return EScaffold(
      title: '基础工具',
      maxContentWidth: 680,
      body: ListView(
        children: [
          const ESettingsGroup(
            title: '网络与诊断',
            children: [
              _ETool(
                '网络请求',
                'EHttpClient',
                CupertinoIcons.wifi,
                '本机服务返回状态码 503 和损坏的 JSON，检查客户端能否保留状态码。',
                '发送本机请求',
                checkNetwork,
              ),
              _ETool(
                '日志脱敏',
                'ELogger',
                CupertinoIcons.doc_text,
                '写入一条含示例凭据的日志，读回文件并检查敏感字段是否已替换。',
                '写入并检查',
                checkLog,
              ),
            ],
          ),
          ESettingsGroup(
            title: '本地数据',
            children: [
              const _ETool(
                '数据库',
                'EDatabase',
                CupertinoIcons.square_stack,
                '在临时 SQLite 数据库中写入一条笔记，读回核对后删除临时文件。',
                '运行读写',
                checkDatabase,
              ),
              _ETool(
                '偏好设置',
                'EPreferences',
                CupertinoIcons.slider_horizontal_3,
                '每次把示例计数加一，再从偏好存储读回。重新打开应用后仍保留。',
                '计数加一',
                _increment,
              ),
              _ETool(
                '安全存储',
                'ESecureStorage',
                CupertinoIcons.lock,
                kIsWeb
                    ? '写入并读回示例值后删除。请使用本机回环地址或 HTTPS 访问。'
                    : '使用独立测试账号写入示例值，读回核对后删除。',
                '验证存取',
                mobile || kIsWeb ? checkSecureStorage : null,
              ),
            ],
          ),
          ESettingsGroup(
            title: '设备与账号',
            children: [
              _ETool(
                '相机权限',
                'EPermissions',
                CupertinoIcons.camera,
                '查询当前相机权限，不会申请授权或打开相机。',
                '查询状态',
                mobile ? checkPermission : null,
              ),
              _ETool(
                '选择图片',
                'ESystemMediaPicker',
                CupertinoIcons.photo,
                '仅显示所选图片的大小，不上传。系统选择器可能生成临时缓存。',
                '选择一张图片',
                mobile || kIsWeb ? pickImage : null,
                waiting: _recovering,
                initialResult: _recovered,
              ),
              ESettingsTile(
                title: '登录资料',
                subtitle: 'dwy_sign_in · joinDisplayName',
                leading: Icon(
                  CupertinoIcons.person_crop_circle,
                  color: ETheme.accentOf(context),
                ),
                trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
                onTap: () =>
                    EApp.push<void>(context, (_) => const _ENameDemo()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<String> _increment() async {
    final prefs = EPreferences(product: 'dwy_playground', scope: 'tools');
    final key = DwyPreferenceKey.integer('counter');
    final count = (await prefs.read(key) ?? 0) + 1;
    await prefs.write(key, count);
    final value = await prefs.read(key);
    if (value != count) throw StateError('偏好计数不一致');
    return '当前计数为 $value';
  }
}

class _ETool extends StatelessWidget {
  const _ETool(
    this.title,
    this.api,
    this.icon,
    this.description,
    this.label,
    this.run, {
    this.waiting = false,
    this.initialResult,
  });

  final String title, api, description, label;
  final IconData icon;
  final Future<String> Function()? run;
  final bool waiting;
  final String? initialResult;

  @override
  Widget build(BuildContext context) => ESettingsTile(
    title: title,
    subtitle: waiting
        ? '正在恢复上次选择'
        : initialResult ?? (run == null ? '$api · 请在手机端体验' : api),
    leading: Icon(icon, color: ETheme.accentOf(context)),
    trailing: run == null
        ? null
        : const Icon(CupertinoIcons.chevron_right, size: 16),
    enabled: !waiting && run != null,
    onTap: () => EApp.push<void>(context, (_) => _EToolDemo(this)),
  );
}

class _EToolDemo extends StatefulWidget {
  const _EToolDemo(this.tool);
  final _ETool tool;

  @override
  State<_EToolDemo> createState() => _EToolDemoState();
}

class _EToolDemoState extends State<_EToolDemo> {
  late String? _result = widget.tool.initialResult;

  Future<void> _run() async {
    final tool = widget.tool;
    setState(() => _result = null);
    String result;
    try {
      result = await tool.run!();
    } catch (error) {
      // Platform failures may contain account IDs or private file paths.
      debugPrint('${tool.api} failed: ${error.runtimeType}');
      result = '操作失败，请重试';
    }
    if (mounted) setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    final tool = widget.tool;
    return EScaffold(
      title: tool.title,
      maxContentWidth: 680,
      body: ListView(
        children: [
          ESettingsGroup(
            title: tool.api,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tool.description),
              ),
            ],
          ),
          Center(
            child: EButton(label: tool.label, onPressed: _run),
          ),
          if (_result case final result?)
            ESettingsGroup(
              title: '运行结果',
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Semantics(liveRegion: true, child: Text(result)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ENameDemo extends StatefulWidget {
  const _ENameDemo();

  @override
  State<_ENameDemo> createState() => _ENameDemoState();
}

class _ENameDemoState extends State<_ENameDemo> {
  String _given = '', _family = '';
  String? _result;

  @override
  Widget build(BuildContext context) => EScaffold(
    title: '登录资料',
    maxContentWidth: 680,
    body: ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              const Text('体验 Apple 登录资料的姓名合并。可只填一项，不会发起登录。'),
              ETextField(
                label: '名',
                placeholder: 'Lin',
                onChanged: (v) => _given = v,
              ),
              ETextField(
                label: '姓',
                placeholder: 'Chen',
                onChanged: (v) => _family = v,
              ),
              EButton(
                label: '合并姓名',
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  setState(
                    () => _result = joinDisplayName(_given, _family) ?? '未提供姓名',
                  );
                },
              ),
              if (_result case final result?)
                Semantics(liveRegion: true, child: Text(result)),
            ],
          ),
        ),
      ],
    ),
  );
}
