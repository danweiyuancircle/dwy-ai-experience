// Keep the SDK refresh primitive in sync with the upstream scroll physics.
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'controls.dart';

/// The renderer supplies the current typography, brightness and accent.
abstract final class ETheme {
  static Brightness brightnessOf(BuildContext context) =>
      GlassTheme.brightnessOf(context);
  static Color accentOf(BuildContext context) =>
      CupertinoTheme.of(context).primaryColor;
  static TextStyle titleOf(BuildContext context) =>
      CupertinoTheme.of(context).textTheme.navLargeTitleTextStyle;
  static TextStyle captionOf(BuildContext context) =>
      CupertinoTheme.of(context).textTheme.textStyle.copyWith(
        color: CupertinoDynamicColor.resolve(
          CupertinoColors.secondaryLabel,
          context,
        ),
        fontSize: 14,
      );
}

/// Reusable empty, loading and failure content. Business messages stay with the caller.
class EStatusView extends StatelessWidget {
  const EStatusView({
    super.key,
    required this.message,
    this.loading = false,
    this.onRetry,
    this.retryLabel = '重试',
  });
  final String message;
  final bool loading;
  final VoidCallback? onRetry;
  final String retryLabel;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          if (loading)
            const GlassProgressIndicator.circular()
          else
            Icon(
              onRetry == null
                  ? CupertinoIcons.tray
                  : CupertinoIcons.exclamationmark_circle,
            ),
          Text(message, textAlign: TextAlign.center),
          if (!loading && onRetry != null)
            EButton(label: retryLabel, onPressed: onRetry),
        ],
      ),
    ),
  );
}

/// Pull to refresh and explicitly load more. Pages start at 1; change the key
/// when replacing the query. Throw an Exception for a retryable request failure.
class EPagedList<T> extends StatefulWidget {
  const EPagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    this.emptyLabel = '暂无内容',
    this.errorLabel = '加载失败',
    this.moreLabel = '加载更多',
    this.retryLabel = '重试',
    this.loadingLabel = '正在加载',
  });
  final Future<({List<T> items, bool hasMore})> Function(int page) load;
  final Widget Function(BuildContext, T) itemBuilder;
  final String emptyLabel, errorLabel, moreLabel, retryLabel, loadingLabel;
  @override
  State<EPagedList<T>> createState() => _EPagedListState<T>();
}

class _EPagedListState<T> extends State<EPagedList<T>> {
  final List<T> _items = [];
  int _next = 1;
  int? _failed;
  bool _busy = false, _more = true;
  @override
  void initState() {
    super.initState();
    _request(1);
  }

  Future<void> _request(int page) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = null;
    });
    try {
      final batch = await widget.load(page);
      if (!mounted) return;
      if (page == 1) _items.clear();
      _items.addAll(batch.items);
      _more = batch.hasMore;
      _next = page + 1;
    } on Exception {
      _failed = page;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        // 独立占位 sliver 会消耗下拉时的负 overlap，刷新控件必须先收到它。
        SliverPadding(
          padding: EdgeInsets.only(top: padding.top),
          sliver: CupertinoSliverRefreshControl(onRefresh: () => _request(1)),
        ),
        if (_items.isNotEmpty)
          SliverList.builder(
            itemCount: _items.length,
            itemBuilder: (context, i) => widget.itemBuilder(context, _items[i]),
          ),
        if (_failed != null || _items.isEmpty || _busy)
          SliverToBoxAdapter(
            child: EStatusView(
              loading: _busy,
              message: _busy
                  ? widget.loadingLabel
                  : _failed != null
                  ? widget.errorLabel
                  : widget.emptyLabel,
              retryLabel: widget.retryLabel,
              onRetry: _failed == null ? null : () => _request(_failed!),
            ),
          ),
        if (_more && !_busy && _failed == null)
          SliverToBoxAdapter(
            child: Center(
              child: EButton(
                label: widget.moreLabel,
                onPressed: () => _request(_next),
              ),
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: padding.bottom + 16)),
      ],
    );
  }
}
