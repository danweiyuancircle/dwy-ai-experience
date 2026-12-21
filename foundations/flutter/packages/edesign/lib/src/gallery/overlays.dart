part of '../../playground.dart';

final List<EGlassExample> _overlayExamples = [
  EGlassExample(
    'GlassModalSheet',
    '底部面板',
    (context) => EButton(
      label: '打开面板',
      onPressed: () => ESheet.show<void>(
        context,
        title: '最近浏览',
        builder: (_) => const Text('上拉展开，下滑关闭。'),
      ),
    ),
  ),
  EGlassExample(
    'GlassModalSheetScaffold',
    '常驻拖动面板',
    (_) => GlassModalSheetScaffold(
      dismissible: false,
      body: const Center(child: Icon(CupertinoIcons.map, size: 88)),
      sheet: const Padding(
        padding: EdgeInsets.all(24),
        child: Text('附近地点 · 上下拖动面板切换高度'),
      ),
    ),
    fullPage: true,
  ),
  EGlassExample(
    'GlassMorphTrigger',
    '从按钮展开面板',
    (_) => GlassMorphTrigger(
      builder: (context, anchor) => EButton(
        label: '查看行程',
        onPressed: () => GlassModalSheet.show<void>(
          context: context,
          morphFrom: anchor,
          detents: const {GlassSheetDetent.fitted},
          builder: (sheet) => Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                const Text('周六 · 海滨步道'),
                EButton(label: '收起', onPressed: () => Navigator.pop(sheet)),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassDialog',
    '对话框',
    (context) => EButton(
      label: '显示确认框',
      onPressed: () async {
        final ok = await EDialog.confirm(
          context,
          title: '结束预览？',
          message: '关闭对话框后将显示你的选择。',
        );
        if (context.mounted) EToast.show(context, ok ? '已确认' : '已取消');
      },
    ),
  ),
  EGlassExample(
    'showGlassConfirmationDialog',
    '操作确认',
    (context) => EButton(
      label: '选择草稿操作',
      onPressed: () => showGlassConfirmationDialog<void>(
        context: context,
        title: '离开编辑页前',
        cancelLabel: '取消',
        actions: [
          for (final action in ['保存草稿', '放弃修改'])
            GlassConfirmationDialogAction(
              label: action,
              isDestructive: action == '放弃修改',
              onPressed: () => EToast.show(context, '选择了「$action」'),
            ),
        ],
      ),
    ),
  ),
  EGlassExample(
    'GlassMenu',
    '快捷菜单',
    (context) => Center(
      child: EMenu(
        icon: CupertinoIcons.ellipsis_circle,
        label: '排序方式',
        items: const {0: '按名称', 1: '按日期'},
        onSelected: (value) => EToast.show(context, value == 0 ? '按名称' : '按日期'),
      ),
    ),
  ),
  EGlassExample(
    'GlassPopover',
    '气泡面板',
    (_) => Center(
      child: GlassPopover(
        showArrow: true,
        arrowEdge: GlassPopoverArrowEdge.top,
        triggerBuilder: (_, toggle) =>
            EButton(label: '查看说明', onPressed: toggle),
        contentBuilder: (_, close) => Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            const Text('气泡面板锚定在触发按钮旁。'),
            EButton(label: '知道了', onPressed: close),
          ],
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassTip',
    '内联提示',
    (_) => const GlassTip.inline(
      title: '试试长按',
      message: '长按列表项可以查看快捷操作。',
      icon: Icon(CupertinoIcons.lightbulb),
      closeSemanticLabel: '关闭提示',
    ),
  ),
  EGlassExample(
    'GlassContextMenu',
    '长按菜单',
    (context) => GlassContextMenu(
      actions: [
        for (final action in ['收藏', '分享'])
          GlassContextMenuAction(
            onPressed: () => EToast.show(context, '选择了「$action」'),
            child: Text(action),
          ),
      ],
      child: const GlassListTile(
        title: Text('长按这条笔记'),
        leading: Icon(CupertinoIcons.doc_text),
      ),
    ),
  ),
  EGlassExample(
    'GlassEditMenu',
    '文本编辑菜单',
    (_) => const _OverlayEditor(magnify: false),
  ),
  EGlassExample(
    'GlassTextMagnifier',
    '文本放大镜',
    (_) => const _OverlayEditor(magnify: true),
  ),
  EGlassExample(
    'GlassFullScreenCover',
    '全屏面板',
    (context) => EButton(
      label: '全屏预览',
      onPressed: () => showGlassFullScreenCover<void>(
        context: context,
        builder: (_) => const GlassFullScreenCover(
          title: Text('全屏预览'),
          closeButtonLabel: '关闭',
          child: Center(child: Text('向下拖动即可返回')),
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassProgressIndicator',
    '进度指示',
    (_) => const Column(
      spacing: 18,
      children: [
        GlassProgressIndicator.circular(value: 0.65),
        GlassProgressIndicator.linear(value: 0.65),
        Text('65%'),
      ],
    ),
  ),
  EGlassExample(
    'GlassToast',
    '轻提示',
    (context) => EButton(
      label: '显示提示',
      onPressed: () => EToast.show(context, '这条提示会自动消失'),
    ),
  ),
  EGlassExample(
    'GlassMaterialize',
    '浮现与消失',
    (_) => const _OverlayReveal(transition: false),
  ),
  EGlassExample(
    'GlassMaterializeTransition',
    '切换动效',
    (_) => const _OverlayReveal(transition: true),
  ),
  EGlassExample(
    'ProgressiveBlur',
    '渐进模糊',
    (_) => Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            for (final name in ['山间小径', '林荫大道', '湖畔车站', '沿河公园', '日落广场'])
              GlassListTile(
                title: Text(name),
                leading: const Icon(CupertinoIcons.location),
              ),
          ],
        ),
        const Positioned.fill(child: IgnorePointer(child: ProgressiveBlur())),
      ],
    ),
  ),
  EGlassExample(
    'GlassGlow',
    '跟随触点高光',
    (_) => const GlassGlow(
      child: ColoredBox(
        color: Color(0xff254971),
        child: SizedBox(
          height: 160,
          child: Center(
            child: Text('按住并滑动', style: TextStyle(color: Color(0xffffffff))),
          ),
        ),
      ),
    ),
  ),
];

class _OverlayEditor extends StatefulWidget {
  const _OverlayEditor({required this.magnify});
  final bool magnify;
  @override
  State<_OverlayEditor> createState() => _OverlayEditorState();
}

class _OverlayEditorState extends State<_OverlayEditor> {
  final controller = TextEditingController(text: '玻璃浮层与文字编辑');
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      Text(widget.magnify ? '长按文字并拖动光标，观察放大镜。' : '长按或选择文字，打开编辑菜单。'),
      GlassTextField(
        controller: controller,
        contextMenuBuilder: (_, state) =>
            GlassEditMenu.editableText(editableTextState: state),
        magnifierConfiguration: GlassTextMagnifier.configuration(
          mobileOnly: !widget.magnify,
        ),
      ),
    ],
  );
}

class _OverlayReveal extends StatefulWidget {
  const _OverlayReveal({required this.transition});
  final bool transition;
  @override
  State<_OverlayReveal> createState() => _OverlayRevealState();
}

class _OverlayRevealState extends State<_OverlayReveal> {
  bool first = true;
  @override
  Widget build(BuildContext context) => Column(
    spacing: 24,
    children: [
      EButton(
        label: widget.transition
            ? '切换图标'
            : first
            ? '隐藏'
            : '显示',
        onPressed: () => setState(() => first = !first),
      ),
      if (widget.transition)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          transitionBuilder: (child, animation) =>
              GlassMaterializeTransition(animation: animation, child: child),
          child: Icon(
            first ? CupertinoIcons.sun_max : CupertinoIcons.moon,
            key: ValueKey(first),
            size: 64,
          ),
        )
      else
        GlassMaterialize(
          visible: first,
          child: const Icon(CupertinoIcons.star_fill, size: 64),
        ),
    ],
  );
}
