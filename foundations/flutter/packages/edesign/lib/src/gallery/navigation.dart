part of '../../playground.dart';

final List<EGlassExample> _navigationExamples = [
  EGlassExample(
    'GlassScaffold',
    '页面骨架',
    (context) => EButton(
      label: '打开带工具栏的页面',
      onPressed: () => EApp.push<void>(context, (_) => const _ReadingPage()),
    ),
  ),
  EGlassExample(
    'GlassPage',
    '页面背景',
    (_) => const SizedBox(
      height: 240,
      child: GlassPage(
        background: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xff124471), Color(0xff157d78)],
            ),
          ),
        ),
        child: Center(
          child: Text(
            '海边的清晨',
            style: TextStyle(color: Color(0xffffffff), fontSize: 24),
          ),
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassPageRoute',
    '玻璃页面路由',
    (context) => EButton(
      label: '推入阅读页',
      onPressed: () => Navigator.of(
        context,
      ).push<void>(GlassPageRoute<void>(builder: (_) => const _ReadingPage())),
    ),
  ),
  EGlassExample(
    'GlassPageTransitionsBuilder',
    '圆角转场',
    (context) => EButton(
      label: '预览圆角过渡',
      onPressed: () {
        late final PageRouteBuilder<void> route;
        route = PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const _ReadingPage(),
          transitionsBuilder: (context, animation, secondary, child) =>
              const GlassPageTransitionsBuilder(
                transitionCornerRadius: 42,
              ).buildTransitions(route, context, animation, secondary, child),
        );
        return Navigator.of(context).push<void>(route);
      },
    ),
  ),
  EGlassExample('GlassAppBar', '导航栏', (_) => const _FavoriteBar()),
  EGlassExample(
    'GlassBarItem',
    '导航栏操作',
    (_) => const _FavoriteBar(pinned: true),
  ),
  EGlassExample(
    'GlassLargeTitle',
    '可折叠大标题',
    (context) => EButton(
      label: '打开后上滑收起标题',
      onPressed: () => EApp.push<void>(context, (_) => const _LargeTitlePage()),
    ),
  ),
  EGlassExample('GlassTabBar', '标签栏', (_) => const _TabPreview()),
  EGlassExample(
    'GlassTabBarExtraButton',
    '标签栏附加操作',
    (_) => const _TabPreview(extra: true),
  ),
  EGlassExample(
    'GlassTabBarTrailingButton',
    '标签栏尾部按钮',
    (_) => const _TabPreview(trailing: true),
  ),
  EGlassExample('GlassToolbar', '工具栏', (_) => const _ReadingTools()),
  EGlassExample(
    'GlassNavigationShell',
    '固定导航栏',
    (_) => const SafeArea(child: _HistoryPreview()),
    fullPage: true,
  ),
  EGlassExample(
    'GlassNavigationHistoryObserver',
    '导航历史',
    (_) => const SafeArea(child: _HistoryPreview(showHistory: true)),
    fullPage: true,
  ),
  EGlassExample(
    'GlassNavigationStack',
    '独立导航栈',
    (_) => const SafeArea(child: GlassNavigationStack(root: _FolderPage())),
    fullPage: true,
  ),
  EGlassExample(
    'GlassNavigationLink',
    '导航链接',
    (_) => GlassNavigationLink<void>(
      title: const Text('阅读收藏'),
      subtitle: const Text('打开阅读页面'),
      destination: (_) => const _ReadingPage(),
    ),
  ),
  EGlassExample(
    'GlassPinnedBarChrome',
    '自定义固定栏',
    (_) => const _FavoriteBar(chrome: true),
  ),
  EGlassExample(
    'GlassVerticalBar',
    '垂直标签栏',
    (_) => const _TabPreview(vertical: true),
  ),
  EGlassExample(
    'GlassScrollEdgeEffect',
    '滚动边缘渐隐',
    (_) => SizedBox(
      height: 320,
      child: GlassScrollEdgeEffect(
        child: ListView.builder(
          primary: false,
          itemCount: 32,
          itemBuilder: _chapter,
        ),
      ),
    ),
  ),
];

Widget _chapter(BuildContext context, int index) => Padding(
  padding: const EdgeInsets.all(16),
  child: Text('第 ${index + 1} 章  ·  ${_topics[index % _topics.length]}'),
);
const _topics = ['潮汐与月亮', '海岸线', '灯塔之夜', '归航'];

class _ReadingPage extends StatelessWidget {
  const _ReadingPage();
  @override
  Widget build(BuildContext context) => const EScaffold(
    title: '阅读收藏',
    body: SafeArea(child: _ReadingTools()),
  );
}

class _ReadingTools extends StatefulWidget {
  const _ReadingTools();
  @override
  State<_ReadingTools> createState() => _ReadingToolsState();
}

class _ReadingToolsState extends State<_ReadingTools> {
  int index = 0;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text('第 ${index + 1} 章  ·  ${_topics[index]}'),
      ),
      EToolbar(
        children: [
          EBarAction(
            icon: CupertinoIcons.chevron_left,
            label: '上一章',
            onPressed: () =>
                setState(() => index = (index - 1) % _topics.length),
          ),
          EBarAction(
            icon: CupertinoIcons.chevron_right,
            label: '下一章',
            onPressed: () =>
                setState(() => index = (index + 1) % _topics.length),
          ),
        ],
      ),
    ],
  );
}

class _FavoriteBar extends StatefulWidget {
  const _FavoriteBar({this.pinned = false, this.chrome = false});
  final bool pinned, chrome;
  @override
  State<_FavoriteBar> createState() => _FavoriteBarState();
}

class _FavoriteBarState extends State<_FavoriteBar> {
  bool saved = false;
  @override
  Widget build(BuildContext context) {
    final icon = saved ? CupertinoIcons.star_fill : CupertinoIcons.star;
    final title = Text(saved ? '已收藏' : '海岸线');
    final label = saved ? '取消收藏' : '加入收藏';
    void toggle() => setState(() => saved = !saved);
    final items = [
      GlassBarItem.icon(icon: Icon(icon), label: label, onTap: toggle),
    ];
    if (widget.chrome)
      return GlassPinnedBarChrome(
        backButton: false,
        actions: items,
        builder: (context, chrome) => GlassAppBar(
          title: title,
          leading: chrome.leading,
          actions: chrome.actions,
        ),
      );
    if (widget.pinned)
      return GlassAppBar.pinned(
        backButton: false,
        title: title,
        actions: items,
      );
    return GlassAppBar(
      title: title,
      actions: [EBarAction(icon: icon, label: label, onPressed: toggle)],
    );
  }
}

class _LargeTitlePage extends StatefulWidget {
  const _LargeTitlePage();
  @override
  State<_LargeTitlePage> createState() => _LargeTitlePageState();
}

class _LargeTitlePageState extends State<_LargeTitlePage> {
  final controller = GlassLargeTitleController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassScaffold(
    appBar: GlassAppBar(
      title: const Text('阅读收藏'),
      largeTitleController: controller,
      leading: EBarAction(
        icon: CupertinoIcons.back,
        label: '返回',
        onPressed: () => Navigator.pop(context),
      ),
    ),
    body: CustomScrollView(
      controller: controller.scrollController,
      slivers: [
        SliverToBoxAdapter(
          child: SizedBox(height: MediaQuery.paddingOf(context).top + 60),
        ),
        GlassLargeTitle(text: '阅读收藏', controller: controller),
        SliverList.builder(itemBuilder: _chapter, itemCount: 32),
      ],
    ),
  );
}

class _TabPreview extends StatefulWidget {
  const _TabPreview({
    this.extra = false,
    this.trailing = false,
    this.vertical = false,
  });
  final bool extra, trailing, vertical;
  @override
  State<_TabPreview> createState() => _TabPreviewState();
}

class _TabPreviewState extends State<_TabPreview> {
  int index = 0, count = 0;
  bool minimized = false;
  static const tabs = [
    GlassTab(icon: Icon(CupertinoIcons.book), label: '书架'),
    GlassTab(icon: Icon(CupertinoIcons.star), label: '收藏'),
  ];
  void select(int i) => setState(() => index = i);
  @override
  Widget build(BuildContext context) {
    final heading = Text(
      '${index == 0 ? '书架' : '收藏'}${widget.extra ? ' · 新增 $count 本' : ''}',
    );
    if (widget.vertical)
      return SizedBox(
        height: 320,
        child: Row(
          children: [
            SizedBox(
              width: 80,
              child: GlassVerticalBar(
                data: const GlassVerticalBarData(
                  edge: GlassVerticalBarEdge.leading,
                  width: 80,
                  top: 8,
                  systemInset: false,
                ),
                child: GlassTabBar.bottom(
                  tabs: tabs,
                  selectedIndex: index,
                  onTabSelected: select,
                ),
              ),
            ),
            Expanded(child: Center(child: heading)),
          ],
        ),
      );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(padding: const EdgeInsets.only(bottom: 16), child: heading),
        if (widget.extra)
          GlassTabBar.bottom(
            horizontalPadding: 0,
            tabs: tabs,
            selectedIndex: index,
            onTabSelected: select,
            extraButton: GlassTabBarExtraButton(
              icon: const Icon(CupertinoIcons.add),
              label: '添加一本',
              onTap: () => setState(() => count++),
            ),
          )
        else if (widget.trailing)
          GlassTabBar.minimizable(
            horizontalPadding: 0,
            tabs: tabs,
            selectedIndex: index,
            onTabSelected: select,
            minimized: minimized,
            onMinimizedTabTap: () => setState(() => minimized = false),
            trailingButton: GlassTabBarTrailingButton(
              icon: Icon(
                minimized
                    ? CupertinoIcons.chevron_up
                    : CupertinoIcons.chevron_down,
              ),
              label: minimized ? '展开' : '收起',
              onTap: () => setState(() => minimized = !minimized),
            ),
          )
        else
          GlassTabBar.inline(
            tabs: tabs,
            selectedIndex: index,
            onTabSelected: select,
          ),
      ],
    );
  }
}

class _HistoryPreview extends StatefulWidget {
  const _HistoryPreview({this.showHistory = false});
  final bool showHistory;
  @override
  State<_HistoryPreview> createState() => _HistoryPreviewState();
}

class _HistoryPreviewState extends State<_HistoryPreview> {
  final history = GlassNavigationHistoryObserver();
  @override
  Widget build(BuildContext context) => GlassNavigationShell(
    historyObserver: history,
    child: Navigator(
      observers: [history],
      onGenerateRoute: (_) => GlassPageRoute<void>(
        builder: (_) =>
            _FolderPage(history: widget.showHistory ? history : null),
      ),
    ),
  );
}

class _FolderPage extends StatelessWidget {
  const _FolderPage({this.depth = 0, this.history});
  final int depth;
  final GlassNavigationHistoryObserver? history;
  static const levels = ['书架', '海边随笔', '潮汐与月亮'];
  @override
  Widget build(BuildContext context) {
    final name = levels[depth];
    final titles = history?.ancestorsOf(ModalRoute.of(context)!) ?? [];
    return GlassScaffold(
      appBar: GlassAppBar.pinned(
        title: Text(name),
        routeTitle: name,
        backButton: depth > 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 84, 16, 16),
        children: [
          if (history != null) Text('可返回 ${titles.length} 层 · 长按内层返回按钮查看历史'),
          if (depth + 1 < levels.length)
            GlassNavigationLink<void>(
              title: Text(levels[depth + 1]),
              destination: (_) =>
                  _FolderPage(depth: depth + 1, history: history),
            )
          else
            EButton(
              label: '返回书架',
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
            ),
        ],
      ),
    );
  }
}
