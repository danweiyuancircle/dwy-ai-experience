part of '../../playground.dart';

const _shape = LiquidRoundedSuperellipse(borderRadius: 26);
const _wallpaper = DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF175D88),
        Color(0xFF4A9BAA),
        Color(0xFFFFD293),
        Color(0xFFC77369),
      ],
      stops: [0, .46, .47, 1],
    ),
  ),
);

Widget _scene(Widget child, {Widget background = _wallpaper}) => ClipRRect(
  borderRadius: BorderRadius.circular(22),
  child: SizedBox(
    height: 200,
    child: Stack(
      fit: StackFit.expand,
      children: [
        background,
        Center(child: child),
      ],
    ),
  ),
);

Widget _segments({bool lens = true, bool jelly = true}) => _ControlDemo(
  0,
  (index, select) => GlassSegmentedControl(
    segments: const [
      GlassSegment(label: '日'),
      GlassSegment(label: '周'),
      GlassSegment(label: '月'),
    ],
    selectedIndex: index,
    onSegmentSelected: select,
    indicatorLens: IndicatorLensOptics(enabled: lens),
    indicatorJelly: IndicatorJellyPhysics(enabled: jelly),
  ),
);

Widget _glassPair() => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    for (final icon in [CupertinoIcons.sun_max, CupertinoIcons.moon])
      AdaptiveGlass.grouped(
        shape: _shape,
        quality: GlassQuality.premium,
        child: SizedBox.square(dimension: 72, child: Icon(icon, size: 30)),
      ),
  ],
);

Widget _option(String title, Widget Function(bool) sample) => _ControlDemo(
  true,
  (enabled, change) => Column(
    spacing: 18,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ESettingsTile(
        title: title,
        trailing: ESwitch(
          value: enabled,
          onChanged: change,
          semanticLabel: title,
        ),
      ),
      sample(enabled),
    ],
  ),
);

Widget _sampleBar() => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 24),
  child: _segments(),
);

final List<EGlassExample> _scopeExamples = [
  EGlassExample(
    'GlassTheme',
    '局部玻璃主题',
    (_) => _option(
      '使用 iOS 27 风格',
      (on) => GlassTheme(
        data: on ? const GlassThemeData.ios27() : const GlassThemeData.ios26(),
        child: _scene(_sampleBar()),
      ),
    ),
  ),
  EGlassExample(
    'GlassBackdropGroup',
    '共享背景采样',
    (_) => _option(
      '共享背景层',
      (on) => _scene(
        GlassBackdropGroup(
          enabled: on,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              for (final label in ['一月', '二月'])
                Builder(
                  builder: (ctx) => EButton(
                    label: label,
                    onPressed: () => EToast.show(ctx, label),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  ),
  EGlassExample(
    'AdaptiveGlass',
    '自适应玻璃表面',
    (_) => _option(
      '优先使用高画质',
      (on) => _scene(
        AdaptiveGlass(
          quality: on ? GlassQuality.premium : GlassQuality.minimal,
          shape: _shape,
          settings: const LiquidGlassSettings(),
          child: const SizedBox(
            width: 172,
            height: 86,
            child: Center(child: Text('自适应表面')),
          ),
        ),
      ),
    ),
  ),
  EGlassExample(
    'AdaptiveLiquidGlassLayer',
    '自适应共享图层',
    (_) => _option(
      '高画质',
      (on) => _scene(
        AdaptiveLiquidGlassLayer(
          quality: on ? GlassQuality.premium : GlassQuality.standard,
          child: _glassPair(),
        ),
      ),
    ),
  ),
  EGlassExample(
    'LiquidGlassLayer',
    '折射图层',
    (_) => _scene(LiquidGlassLayer(child: _glassPair())),
  ),
  EGlassExample(
    'LiquidGlassBlendGroup',
    '玻璃融合',
    (_) => _ControlDemo(
      18.0,
      (blend, update) => Column(
        spacing: 14,
        children: [
          _scene(
            LiquidGlassLayer(
              child: LiquidGlassBlendGroup(blend: blend, child: _glassPair()),
            ),
          ),
          Text('融合距离 ${blend.round()}'),
          ESlider(min: 1, max: 40, value: blend, onChanged: update),
          const Text('完整融合效果需要支持折射的渲染后端。'),
        ],
      ),
    ),
  ),
  EGlassExample(
    'LiquidGlassScope',
    '背景采样范围',
    (_) => LiquidGlassScope(
      child: _scene(
        _sampleBar(),
        background: const GlassBackgroundSource(child: _wallpaper),
      ),
    ),
  ),
  EGlassExample(
    'GlassBackgroundSource',
    '指定背景来源',
    (_) => _option(
      '允许采样背景',
      (on) => LiquidGlassScope(
        child: _scene(
          _sampleBar(),
          background: GlassBackgroundSource(enabled: on, child: _wallpaper),
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassContentAwareScope',
    '背景亮度适配',
    (_) => _option(
      '浅色背景',
      (light) => GlassContentAwareScope(
        child: _scene(
          GlassContentAwareBrightness(
            builder: (_, brightness, amount) => Text(
              '自动适配的前景',
              style: TextStyle(
                color: Color.lerp(
                  const Color(0xff000000),
                  const Color(0xffffffff),
                  amount,
                ),
              ),
            ),
          ),
          background: GlassContentAwareContent(
            child: ColoredBox(
              color: light ? const Color(0xffeeeeee) : const Color(0xff182336),
            ),
          ),
        ),
      ),
    ),
  ),
  EGlassExample(
    'GlassIsolationScope',
    '独立渲染范围',
    (_) => _option(
      '独立渲染',
      (on) => _scene(GlassIsolationScope(isolated: on, child: _sampleBar())),
    ),
  ),
  EGlassExample(
    'GlassAccessibilityScope',
    '减少透明度',
    (_) => _option(
      '减少透明度',
      (on) => GlassAccessibilityScope(
        reduceTransparency: on,
        child: _scene(_sampleBar()),
      ),
    ),
  ),
  EGlassExample(
    'GlassAdaptiveScope',
    '动态画质',
    (_) => GlassAdaptiveScope(
      child: Builder(
        builder: (context) {
          final state = GlassAdaptiveScopeData.of(context);
          return Column(
            spacing: 16,
            children: [
              Text('当前画质 · ${state.effectiveQuality.name}'),
              _scene(_sampleBar()),
            ],
          );
        },
      ),
    ),
  ),
  EGlassExample(
    'GlassMotionScope',
    '光源方向',
    (_) => _ControlDemo(
      .25,
      (angle, change) => Column(
        spacing: 16,
        children: [
          GlassMotionScope(
            lightAngle: Stream.value(angle * 6.283185307179586),
            child: _scene(_sampleBar()),
          ),
          Text('入射角 ${(angle * 360).round()}°'),
          ESlider(value: angle, onChanged: change),
        ],
      ),
    ),
  ),
  EGlassExample(
    'GlassInteractionSilence',
    '交互通知',
    (_) => _ControlDemo(
      0,
      (count, update) => NotificationListener<InteractionNotification>(
        onNotification: (_) {
          update(count + 1);
          return true;
        },
        child: Column(
          spacing: 16,
          children: [
            Text('收到 $count 次触摸通知'),
            const GlassInteractionSilence(
              child: SizedBox(height: 100, child: Center(child: Text('轻触这里'))),
            ),
          ],
        ),
      ),
    ),
  ),
  EGlassExample(
    'IndicatorLensOptics',
    '指示器透镜',
    (_) => _option(
      '启用透镜',
      (on) => _scene(
        Padding(
          padding: const EdgeInsets.all(16),
          child: _segments(lens: on),
        ),
      ),
    ),
  ),
  EGlassExample(
    'IndicatorJellyPhysics',
    '指示器弹性',
    (_) => _option('启用弹性形变', (on) => _segments(jelly: on)),
  ),
];
