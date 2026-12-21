import 'package:foundations/flutter/widgets.dart';
import 'package:dwy_design/dwy_design.dart';

typedef _Trip = ({String name, DateTime date, String note});

String _date(DateTime date) => '${date.year} 年 ${date.month} 月 ${date.day} 日';

/// Local itinerary for exercising search, editing, cancellation and deletion.
class ETrips extends StatefulWidget {
  const ETrips({super.key});
  @override
  State<ETrips> createState() => _ETripsState();
}

class _ETripsState extends State<ETrips> {
  final _trips = [
    (name: '京都', date: DateTime(2027, 3, 22), note: '沿哲学之道看樱花'),
    (name: '镰仓', date: DateTime(2027, 6, 10), note: '乘江之电去海边'),
    (name: '富士山', date: DateTime(2027, 9, 5), note: '在河口湖等日出'),
    (name: '札幌', date: DateTime(2027, 12, 16), note: '大通公园的第一场雪'),
  ];
  String _query = '';
  Future<void> _edit([int? index]) async {
    final trip = await EApp.push<_Trip>(
      context,
      (_) => _EEditor(trip: index == null ? null : _trips[index]),
    );
    if (!mounted || trip == null) return;
    setState(() {
      if (index == null) {
        _trips.add(trip);
      } else {
        _trips[index] = trip;
      }
    });
  }

  Future<void> _remove(int i) async {
    final ok = await EDialog.confirm(
      context,
      title: '删除「${_trips[i].name}」？',
      message: '此行程将从示例清单中移除。',
      confirmLabel: '删除',
      destructive: true,
    );
    if (ok && mounted) setState(() => _trips.removeAt(i));
  }

  @override
  Widget build(BuildContext context) {
    final matches = [
      for (int i = 0; i < _trips.length; i++)
        if (_trips[i].name.contains(_query) || _trips[i].note.contains(_query))
          i,
    ];
    return EScaffold(
      maxContentWidth: 680,
      title: '旅行清单',
      actions: [
        EBarAction(icon: CupertinoIcons.plus, label: '新增行程', onPressed: _edit),
      ],
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: _EPostcard(count: _trips.length, onAdd: _edit),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ESearchField(
              placeholder: '搜索目的地或笔记',
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
          ),
          if (matches.isEmpty)
            EStatusView(message: _query.isEmpty ? '添加你的第一段行程' : '没有匹配的行程')
          else
            ESettingsGroup(
              title: '计划前往',
              children: [
                for (final i in matches)
                  ESwipeActions(
                    key: ObjectKey(_trips[i]),
                    actions: [
                      ESwipeAction(
                        label: '删除',
                        icon: CupertinoIcons.trash,
                        destructive: true,
                        onPressed: () => _remove(i),
                      ),
                    ],
                    child: ESettingsTile(
                      title: _trips[i].name,
                      subtitle: _date(_trips[i].date),
                      leading: Icon(
                        CupertinoIcons.placemark,
                        color: ETheme.accentOf(context),
                      ),
                      trailing: const Icon(
                        CupertinoIcons.chevron_right,
                        size: 16,
                      ),
                      onTap: () => _edit(i),
                    ),
                  ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              '轻点编辑，左滑删除。示例数据仅在本次运行中保留。',
              style: ETheme.captionOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _EEditor extends StatefulWidget {
  const _EEditor({required this.trip});
  final _Trip? trip;
  @override
  State<_EEditor> createState() => _EEditorState();
}

class _EEditorState extends State<_EEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.trip?.name);
  late final _note = TextEditingController(text: widget.trip?.note);
  late DateTime _day = widget.trip?.date ?? DateTime.now();
  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    FocusScope.of(context).unfocus();
    final date = await EDatePicker.show(
      context,
      title: '出发日期',
      initialDate: _day,
    );
    if (mounted && date != null) setState(() => _day = date);
  }

  @override
  Widget build(BuildContext context) => EScaffold(
    maxContentWidth: 680,
    title: widget.trip == null ? '新增行程' : '编辑行程',
    body: Form(
      key: _form,
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: ETextField(
              controller: _name,
              label: '目的地',
              placeholder: '城市或地点',
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? '请填写目的地' : null,
            ),
          ),
          ESettingsGroup(
            children: [
              ESettingsTile(
                title: '出发日期',
                subtitle: _date(_day),
                trailing: const Icon(CupertinoIcons.calendar),
                onTap: _pick,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: ETextField(
              label: '旅行笔记',
              placeholder: '有什么想做的事？',
              controller: _note,
              maxLines: 3,
            ),
          ),
          Center(
            child: EButton(
              label: '保存',
              icon: CupertinoIcons.check_mark,
              onPressed: () {
                if (_form.currentState!.validate())
                  Navigator.pop(context, (
                    name: _name.text.trim(),
                    date: _day,
                    note: _note.text.trim(),
                  ));
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _EPostcard extends StatelessWidget {
  const _EPostcard({required this.count, required this.onAdd});
  final int count;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: CustomPaint(
      painter: const _ECoast(),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TRAVEL   /   JOURNAL',
              style: TextStyle(
                color: Color(0xFFFFFFFF),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '$count 个目的地',
              style: ETheme.titleOf(context)
                  .copyWith(color: const Color(0xFFFFFFFF)),
            ),
            const SizedBox(height: 40),
            Align(
              alignment: Alignment.bottomRight,
              child: EButton(
                label: '添加行程',
                icon: CupertinoIcons.plus,
                onPressed: onAdd,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// Decorative scenery behind a real glass control, so scrolling reveals refraction.
class _ECoast extends CustomPainter {
  const _ECoast();
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final bounds = Offset.zero & s;
    c.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff203d71), Color(0xff689cbe), Color(0xfffad0a4)],
        ).createShader(bounds),
    );
    c.drawCircle(
      Offset(w * .81, h * .29),
      h * .135,
      Paint()..color = const Color(0xffffe8b5),
    );
    for (final (i, color) in const [
      Color(0xff799bae),
      Color(0xff497e93),
      Color(0xff22566e),
      Color(0xff123d53),
    ].indexed) {
      final y = h * (.47 + .125 * i);
      final path = Path()
        ..moveTo(0, y)
        ..cubicTo(w * .23, y - h * .22, w * .37, y + h * .31, w * .64, y)
        ..quadraticBezierTo(w * .85, y - h * .24, w, y - h * .09)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      c.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_ECoast oldDelegate) => false;
}
