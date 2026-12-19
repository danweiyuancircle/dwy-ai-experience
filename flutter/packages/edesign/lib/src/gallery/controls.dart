part of '../../playground.dart';

class _ControlDemo<T> extends StatefulWidget {
  const _ControlDemo(this.initial, this.builder);
  final T initial;
  final Widget Function(T, ValueChanged<T>) builder;

  @override
  State<_ControlDemo<T>> createState() => _ControlDemoState<T>();
}

class _ControlDemoState<T> extends State<_ControlDemo<T>> {
  late T value = widget.initial;
  @override
  Widget build(BuildContext context) => widget.builder(value, (next) {
    if (mounted) setState(() => value = next);
  });
}

Widget _swipeDemo(String title) => _ControlDemo(
  false,
  (marked, update) => ESwipeActions(
    actions: [
      ESwipeAction(
        label: marked ? '取消' : '标记',
        icon: CupertinoIcons.flag,
        onPressed: () => update(!marked),
      ),
    ],
    child: ESettingsTile(
      title: title,
      subtitle: '向左滑动操作',
      trailing: marked ? const Icon(CupertinoIcons.flag_fill) : null,
    ),
  ),
);

const _swatches = [
  GlassPaletteOption.color(
    value: Color(0xff2976e8),
    color: Color(0xff2976e8),
    semanticLabel: '蓝色',
  ),
  GlassPaletteOption.color(
    value: Color(0xff27a477),
    color: Color(0xff27a477),
    semanticLabel: '绿色',
  ),
  GlassPaletteOption.color(
    value: Color(0xffd35265),
    color: Color(0xffd35265),
    semanticLabel: '红色',
  ),
];

final List<EGlassExample> _controlExamples = [
  EGlassExample(
    'GlassContainer',
    '玻璃容器',
    (context) => const GlassContainer(
      padding: EdgeInsets.all(24),
      child: Text('浮动工具区域'),
    ),
  ),
  EGlassExample(
    'GlassContainer.card',
    '内容卡片',
    (context) => const GlassContainer.card(
      surfaceStyle: GlassSurfaceStyle.solid,
      child: ESettingsTile(
        title: '本周阅读',
        subtitle: '已完成 7 篇文章',
        leading: Icon(CupertinoIcons.book),
      ),
    ),
  ),
  EGlassExample(
    'GlassGroupedSection',
    '分组列表',
    (context) => const ESettingsGroup(
      title: '账户',
      children: [
        ESettingsTile(title: '个人资料', leading: Icon(CupertinoIcons.person)),
        ESettingsTile(title: '安全与隐私', leading: Icon(CupertinoIcons.lock)),
      ],
    ),
  ),
  EGlassExample(
    'SliverGlassGroupedSection',
    '滚动分组列表',
    (context) => CustomScrollView(
      slivers: [
        SliverGlassGroupedSection.builder(
          itemCount: 40,
          itemBuilder: (_, i) => ESettingsTile(title: '第 ${i + 1} 章'),
          header: const Text('目录'),
        ),
      ],
    ),
    fullPage: true,
  ),
  EGlassExample(
    'GlassListTile',
    '列表行',
    (context) => _ControlDemo(
      false,
      (star, change) => ESettingsTile(
        title: '周末计划',
        subtitle: '轻点切换收藏',
        onTap: () => change(!star),
        trailing: Icon(star ? CupertinoIcons.star_fill : CupertinoIcons.star),
      ),
    ),
  ),
  EGlassExample(
    'GlassDivider',
    '分隔线',
    (context) => const Column(
      children: [
        ESettingsTile(title: '个人空间'),
        GlassDivider(),
        ESettingsTile(title: '共享空间'),
      ],
    ),
  ),
  EGlassExample(
    'GlassDisclosureGroup',
    '折叠分组',
    (context) => const GlassDisclosureGroup.standalone(
      title: Text('下载选项'),
      children: [
        ESettingsTile(title: '无线局域网'),
        ESettingsTile(title: '蜂窝网络'),
      ],
    ),
  ),
  EGlassExample(
    'GlassReorderableList',
    '拖动排序',
    (context) => _ControlDemo(
      const ['阅读', '运动', '写作', '音乐'],
      (items, change) => GlassReorderableList.grouped(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        itemBuilder: (_, i) => ReorderableDragStartListener(
          key: ValueKey(items[i]),
          index: i,
          child: ESettingsTile(
            title: items[i],
            trailing: const Icon(CupertinoIcons.line_horizontal_3),
          ),
        ),
        onReorderItem: (from, to) {
          final next = items.toList();
          final moved = next.removeAt(from);
          next.insert(to, moved);
          change(next);
        },
      ),
    ),
  ),
  EGlassExample(
    'GlassStepper',
    '步进器',
    (context) => _ControlDemo(
      2.0,
      (v, set) => ESettingsTile(
        title: '${v.toInt()} 份',
        trailing: GlassStepper(value: v, onChanged: set, min: 1, max: 10),
      ),
    ),
  ),
  EGlassExample('GlassSwipeActions', '侧滑操作', (context) => _swipeDemo('旅行清单')),
  EGlassExample(
    'GlassSwipeActionScope',
    '侧滑互斥',
    (context) => GlassSwipeActionScope(
      child: Column(
        children: [_swipeDemo('旅行清单'), _swipeDemo('读书笔记'), _swipeDemo('家庭采购')],
      ),
    ),
  ),
  EGlassExample(
    'GlassButton',
    '按钮',
    (context) => _ControlDemo(
      0,
      (v, set) => Center(
        child: EButton(label: '轻点计数 · $v', onPressed: () => set(v + 1)),
      ),
    ),
  ),
  EGlassExample(
    'GlassIconButton',
    '图标按钮',
    (context) => _ControlDemo(
      false,
      (saved, set) => Center(
        child: EButton(
          label: saved ? '取消收藏' : '收藏',
          iconOnly: true,
          icon: saved ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
          onPressed: () => set(!saved),
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassToggle.button',
    '状态按钮',
    (context) => _ControlDemo(
      false,
      (v, set) => Center(
        child: GlassToggle.button(
          value: v,
          onChanged: set,
          icon: const Icon(CupertinoIcons.pin),
          label: v ? '已置顶' : '置顶',
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassSwitch',
    '开关',
    (context) => _ControlDemo(
      true,
      (v, set) => ESettingsTile(
        title: '新消息提醒',
        trailing: ESwitch(value: v, onChanged: set, semanticLabel: '新消息提醒'),
      ),
    ),
  ),
  EGlassExample(
    'GlassSlider',
    '滑块',
    (context) => _ControlDemo(
      0.6,
      (v, set) => Column(
        children: [
          Text('音量 ${(v * 100).round()}%'),
          GlassSlider(value: v, onChanged: set),
        ],
      ),
    ),
  ),
  EGlassExample(
    'GlassSegmentedControl',
    '分段选择',
    (context) => _ControlDemo(
      0,
      (v, set) => Column(
        spacing: 16,
        children: [
          ESegmentedControl(
            segments: const {0: '日', 1: '周', 2: '月'},
            value: v,
            onChanged: set,
          ),
          _ControlDemo(
            0,
            (i, select) => GlassSegmentedControl.scrollable(
              segments: [
                for (final label in ['日', '周', '月', '季度', '半年', '全年', '全部'])
                  GlassSegment(label: label),
              ],
              selectedIndex: i,
              onSegmentSelected: select,
            ),
          ),
        ],
      ),
    ),
  ),
  EGlassExample(
    'GlassPullDownButton',
    '下拉按钮',
    (context) => _ControlDemo(
      '时间',
      (v, set) => Center(
        child: GlassPullDownButton(
          label: v,
          items: [
            for (final name in ['时间', '名称', '大小'])
              GlassMenuItem(
                title: name,
                isSelected: v == name,
                onTap: () => set(name),
              ),
          ],
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassButtonGroup',
    '按钮组',
    (context) => _ControlDemo(
      0,
      (v, set) => Column(
        spacing: 12,
        children: [
          Text('第 ${v + 1} 页'),
          GlassButtonGroup.icons(
            items: [
              GlassButtonGroupItem(
                icon: const Icon(CupertinoIcons.chevron_left),
                label: '上一页',
                onTap: () => set((v + 4) % 5),
              ),
              GlassButtonGroupItem(
                icon: const Icon(CupertinoIcons.chevron_right),
                label: '下一页',
                onTap: () => set((v + 1) % 5),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
  EGlassExample(
    'GlassBadge',
    '角标',
    (context) => _ControlDemo(
      3,
      (v, set) => Center(
        child: GlassBadge(
          count: v,
          child: EButton(
            label: '标为已读',
            icon: CupertinoIcons.bell,
            iconOnly: true,
            onPressed: () => set(v == 0 ? 3 : v - 1),
          ),
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassPageControl',
    '分页指示器',
    (context) => _ControlDemo(
      0,
      (v, set) => Column(
        spacing: 16,
        children: [
          Text('第 ${v + 1} 页'),
          GlassPageControl(count: 5, currentPage: v, onPageChanged: set),
        ],
      ),
    ),
  ),
  EGlassExample(
    'GlassEditButton',
    '编辑按钮',
    (context) => _ControlDemo(
      false,
      (v, set) => Center(
        child: GlassEditButton.explicit(
          isEditing: v,
          onPressed: () => set(!v),
          editLabel: '编辑',
          doneLabel: '完成',
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassEditScope',
    '共享编辑状态',
    (context) => GlassEditScope(
      child: Builder(
        builder: (ctx) => Column(
          children: [
            const GlassEditButton(editLabel: '编辑', doneLabel: '完成'),
            Text(GlassEditScope.isEditing(ctx) ? '正在编辑' : '正在浏览'),
          ],
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassTextField',
    '文本框',
    (context) =>
        const ETextField(label: '昵称', placeholder: '输入昵称', maxLength: 20),
  ),
  EGlassExample(
    'GlassTextArea',
    '多行文本',
    (context) => const GlassTextArea(placeholder: '写下今天的想法'),
  ),
  EGlassExample(
    'GlassPasswordField',
    '密码框',
    (context) => const GlassPasswordField(
      placeholder: '输入密码',
      showPasswordSemanticLabel: '显示密码',
      hidePasswordSemanticLabel: '隐藏密码',
    ),
  ),
  EGlassExample(
    'GlassSearchBar',
    '搜索栏',
    (context) => _ControlDemo(
      '',
      (v, set) => Column(
        spacing: 16,
        children: [
          ESearchField(onChanged: set),
          Text(v.isEmpty ? '请输入关键词' : '搜索 “$v”'),
        ],
      ),
    ),
  ),
  EGlassExample(
    'GlassPicker',
    '选择器',
    (context) => _ControlDemo(
      '每天',
      (v, set) => GlassPicker(
        value: v,
        onTap: () async {
          final result = await GlassPicker.showSheet<String>(
            context: context,
            title: '重复频率',
            items: const ['每天', '每周', '每月'],
            itemBuilder: Text.new,
          );
          if (result != null) set(result);
        },
      ),
    ),
  ),
  EGlassExample(
    'GlassPalettePicker',
    '调色板',
    (context) => _ControlDemo(
      const Color(0xff2976e8),
      (v, set) => GlassPalettePicker<Color>(
        options: _swatches,
        value: v,
        onChanged: set,
        title: '标签颜色',
      ),
    ),
  ),
  EGlassExample(
    'GlassColorWell',
    '颜色按钮',
    (context) => _ControlDemo(
      const Color(0xff2976e8),
      (v, set) => Center(
        child: GlassColorWell(
          color: v,
          semanticLabel: '选择标签颜色',
          popoverBuilder: (ctx, close) => GlassPalettePicker<Color>(
            options: _swatches,
            value: v,
            onChanged: (c) {
              set(c);
              close();
            },
          ),
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassFormField',
    '表单校验',
    (context) => ETextField(
      label: '用户名',
      placeholder: '至少 3 个字符',
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (s) => s!.trim().characters.length < 3 ? '至少输入 3 个字符' : null,
    ),
  ),
  EGlassExample(
    'GlassDatePicker',
    '日期选择',
    (context) => _ControlDemo(
      DateTime.now(),
      (v, set) => Column(
        spacing: 20,
        children: [
          GlassDatePicker.compact(initialDateTime: v, onDateTimeChanged: set),
          GlassDatePicker.graphical(initialDateTime: v, onDateTimeChanged: set),
          GlassDatePicker.wheel(initialDateTime: v, onDateTimeChanged: set),
        ],
      ),
    ),
  ),
  EGlassExample(
    'GlassMultiDatePicker',
    '多选日期',
    (context) => _ControlDemo(
      <DateTime>{},
      (v, set) => Column(
        children: [
          Text('已选 ${v.length} 天'),
          // The seven fixed day cells require more width than a narrow phone provides.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 360,
              child: GlassMultiDatePicker(
                selectedDates: v,
                onDatesChanged: set,
              ),
            ),
          ),
        ],
      ),
    ),
  ),
];
