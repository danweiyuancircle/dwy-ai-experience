import 'package:dwy_design/dwy_design.dart';
import 'package:dwy_design/playground.dart';
import 'package:dwy_image/dwy_image.dart';
import 'package:foundations/flutter/widgets.dart';

/// The catalog groups related controls so theme and state changes are observable.
class ECatalog extends StatefulWidget {
  const ECatalog({super.key});
  @override
  State<ECatalog> createState() => _ECatalogState();
}

class _ECatalogState extends State<ECatalog> {
  static const _entries = [
    (
      '按钮与反馈',
      'EButton · EMenu · EDialog · ESheet · EToast',
      CupertinoIcons.hand_point_right,
    ),
    (
      '选择与进度',
      'ESwitch · ESlider · EStepper · EChip · EProgressIndicator',
      CupertinoIcons.slider_horizontal_3,
    ),
    ('输入与日期', 'ETextField · EPicker · EDatePicker', CupertinoIcons.calendar),
    ('分页列表', 'EPagedList · EStatusView', CupertinoIcons.list_bullet),
    ('图片与标记', 'EImage · EBadge', CupertinoIcons.photo),
  ];
  String _category = '全部', _query = '';
  static const _combined = '组合示例';

  @override
  Widget build(BuildContext context) {
    final groups = EGlassExample.groups;
    final total = groups.values.fold<int>(0, (sum, g) => sum + g.length);
    bool matches(String text) => text.toLowerCase().contains(_query);
    final results = <String, List<EGlassExample>>{};
    for (final group in groups.entries) {
      if (_category != '全部' && _category != group.key) continue;
      final items = group.value
          .where(
            (e) => matches('${group.key} ${e.title} ${e.name} ${e.api ?? ""}'),
          )
          .toList();
      if (items.isNotEmpty) results[group.key] = items;
    }
    final combinations = [
      if (_category == _combined || _category == '全部')
        for (final (i, entry) in _entries.indexed)
          if (matches('${entry.$1} ${entry.$2}')) (i, entry),
    ];
    final count = results.values.fold<int>(0, (sum, g) => sum + g.length);
    const arrow = Icon(CupertinoIcons.chevron_right, size: 16);
    return EScaffold(
      maxContentWidth: 680,
      title: '组件目录',
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: ESearchField(
              placeholder: '搜索中文名、Glass 或 E 组件',
              onChanged: (text) =>
                  setState(() => _query = text.trim().toLowerCase()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Text(
              _query.isEmpty && _category == '全部'
                  ? '上游 $total 项 · ${groups.length} 类 · ${_entries.length} 个组合示例'
                  : '上游 $count 项 · ${combinations.length} 个组合示例',
              style: ETheme.captionOf(context),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Row(
              spacing: 8,
              children: [
                for (final label in ['全部', _combined, ...groups.keys])
                  EChip(
                    label: label,
                    selected: label == _category,
                    onTap: () => setState(() => _category = label),
                  ),
              ],
            ),
          ),
          if (count == 0 && combinations.isEmpty)
            const EStatusView(message: '当前分类没有匹配项'),
          for (final group in results.entries)
            ESettingsGroup(
              title: '${group.key} · ${group.value.length}',
              children: [
                for (final entry in group.value)
                  ESettingsTile(
                    title: entry.title,
                    subtitle: entry.api == null
                        ? entry.name
                        : '${entry.name} · ${entry.api}',
                    trailing: arrow,
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      EApp.push<void>(context, entry.page);
                    },
                  ),
              ],
            ),
          if (combinations.isNotEmpty)
            ESettingsGroup(
              title: '组合示例 · ${combinations.length}',
              children: [
                for (final (i, (label, caption, icon)) in combinations)
                  ESettingsTile(
                    title: label,
                    subtitle: caption,
                    leading: Icon(icon, color: ETheme.accentOf(context)),
                    trailing: arrow,
                    onTap: () => EApp.push<void>(
                      context,
                      (_) => _EExample(index: i, title: label),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _EExample extends StatefulWidget {
  const _EExample({required this.index, required this.title});
  final int index;
  final String title;
  @override
  State<_EExample> createState() => _EExampleState();
}

class _EExampleState extends State<_EExample> {
  bool _enabled = true;
  double _progress = .6, _count = 2;
  final Set<String> _labels = {'徒步'};
  String _transport = '火车';
  DateTime _date = DateTime.now();
  Future<void> _dialog() async {
    final confirmed = await EDialog.confirm(
      context,
      title: '保存这条路线？',
      message: '示例只展示确认结果。',
    );
    if (mounted) EToast.show(context, confirmed ? '已确认' : '已取消');
  }

  Future<void> _picker() async {
    final result = await EPicker.show<String>(
      context,
      title: '出行方式',
      items: const {'火车': '火车', '飞机': '飞机', '自驾': '自驾'},
      initialValue: _transport,
    );
    if (mounted && result != null) setState(() => _transport = result);
  }

  Future<void> _calendar() async {
    final result = await EDatePicker.show(
      context,
      title: '出发日期',
      initialDate: _date,
    );
    if (mounted && result != null) setState(() => _date = result);
  }

  @override
  Widget build(BuildContext context) {
    final actions = widget.index == 0;
    return EScaffold(
      maxContentWidth: 680,
      title: widget.title,
      actions: [
        if (actions)
          EMenu<String>(
            label: '更多',
            icon: CupertinoIcons.ellipsis_circle,
            items: const {'复制': '复制', '收藏': '收藏'},
            onSelected: (item) => EToast.show(context, '选择了$item'),
          ),
      ],
      toolbar: actions
          ? EToolbar(
              children: [
                EBarAction(
                  icon: CupertinoIcons.bell,
                  label: '提示',
                  onPressed: () => EToast.show(context, '这是一条轻提示'),
                ),
                EBarAction(
                  icon: CupertinoIcons.ellipsis_circle,
                  label: '确认',
                  onPressed: _dialog,
                ),
              ],
            )
          : null,
      body: widget.index == 3
          ? EPagedList<int>(
              load: (page) async => (
                items: List.generate(12, (i) => 12 * (page - 1) + i + 1),
                hasMore: page < 3,
              ),
              itemBuilder: (_, i) => ESettingsTile(
                title: '行程 $i',
                subtitle: '第 ${(i - 1) ~/ 12 + 1} 页',
              ),
            )
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 22,
                    children: [
                      if (actions) ...[
                        EButton(label: '确认弹窗', onPressed: _dialog),
                        EButton(
                          label: '底部面板',
                          onPressed: () async {
                            await ESheet.show<void>(
                              context,
                              title: '旅行提示',
                              builder: (_) => const Padding(
                                padding: EdgeInsets.all(20),
                                child: Text('长内容可以滚动。向下轻扫或轻点关闭返回。'),
                              ),
                            );
                          },
                        ),
                        EButton(
                          label: '轻提示',
                          onPressed: () => EToast.show(context, '这是一条轻提示'),
                        ),
                        const EButton(label: '不可用'),
                      ] else if (widget.index == 1) ...[
                        ESettingsTile(
                          title: '允许调整',
                          trailing: ESwitch(
                            value: _enabled,
                            onChanged: (v) => setState(() => _enabled = v),
                          ),
                        ),
                        Text('进度  ${(_progress * 100).round()}%'),
                        ESlider(
                          value: _progress,
                          onChanged: _enabled
                              ? (v) => setState(() => _progress = v)
                              : null,
                        ),
                        EProgressIndicator(value: _progress, linear: true),
                        ESettingsTile(
                          title: '${_count.toInt()} 人',
                          trailing: EStepper(
                            value: _count,
                            min: 1,
                            max: 12,
                            onChanged: _enabled
                                ? (v) => setState(() => _count = v)
                                : null,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final tag in ['徒步', '摄影', '露营'])
                              EChip(
                                label: tag,
                                selected: _labels.contains(tag),
                                onTap: () => setState(() {
                                  if (!_labels.remove(tag)) _labels.add(tag);
                                }),
                              ),
                          ],
                        ),
                      ] else if (widget.index == 2) ...[
                        const ETextField(
                          label: '姓名',
                          placeholder: '请输入姓名',
                          maxLength: 24,
                        ),
                        const ETextField(
                          label: '密码',
                          placeholder: '输入测试文字',
                          obscureText: true,
                        ),
                        EButton(
                          label: '出行方式 · $_transport',
                          onPressed: _picker,
                        ),
                        EButton(
                          label:
                              '出发日期 · ${_date.year}/${_date.month}/${_date.day}',
                          onPressed: _calendar,
                        ),
                      ] else ...[
                        Center(
                          child: EBadge(
                            count: 3,
                            child: EImage(
                              source: EImageSource.asset('assets/sample.png'),
                              width: 110,
                              height: 110,
                              borderRadius: BorderRadius.circular(24),
                              semanticLabel: '本地示例图',
                            ),
                          ),
                        ),
                        const Text(
                          '本地资源 · 110 × 110',
                          textAlign: TextAlign.center,
                        ),
                        const EStatusView(message: '暂无更多图片'),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// Applies system, light or dark appearance to the whole playground.
class EAppearance extends StatelessWidget {
  const EAppearance({super.key, required this.value, required this.onChanged});
  final Brightness? value;
  final ValueChanged<Brightness?> onChanged;
  @override
  Widget build(BuildContext context) => EScaffold(
    maxContentWidth: 680,
    title: '外观',
    body: ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(18),
          child: ESegmentedControl<int>(
            segments: const {0: '跟随系统', 1: '浅色', 2: '深色'},
            value: value == null
                ? 0
                : value == Brightness.light
                ? 1
                : 2,
            onChanged: (i) =>
                onChanged([null, Brightness.light, Brightness.dark][i]),
          ),
        ),
        ESettingsGroup(
          title: '主题',
          children: [
            ESettingsTile(
              title: '当前外观',
              subtitle: ETheme.brightnessOf(context) == Brightness.dark
                  ? '深色'
                  : '浅色',
            ),
            const ESettingsTile(
              title: '玻璃风格',
              subtitle: 'Liquid Glass · iOS 27',
            ),
            const ESettingsTile(title: '内容表面', subtitle: '导航和浮层使用玻璃，长列表保持实色。'),
          ],
        ),
      ],
    ),
  );
}
