import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const GhareluHisabApp());
}

class GhareluHisabApp extends StatelessWidget {
  const GhareluHisabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'گھریلو حساب',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00695C)),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const HisabHomePage(),
    );
  }
}

class HisabEntry {
  final String id;
  final String title;
  final double amount;
  final bool isIncome;
  final String mainCategory;
  final String subCategory;
  final String dateText;

  HisabEntry({
    required this.id,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.mainCategory,
    required this.subCategory,
    required this.dateText,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'isIncome': isIncome,
        'mainCategory': mainCategory,
        'subCategory': subCategory,
        'dateText': dateText,
      };

  factory HisabEntry.fromJson(Map<String, dynamic> json) => HisabEntry(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        amount: double.tryParse((json['amount'] ?? 0).toString()) ?? 0.0,
        isIncome: json['isIncome'] == true,
        mainCategory: (json['mainCategory'] ?? 'متفرق').toString(),
        subCategory: (json['subCategory'] ?? 'عام').toString(),
        dateText: (json['dateText'] ?? '').toString(),
      );
}

class HisabHomePage extends StatefulWidget {
  const HisabHomePage({super.key});

  @override
  State<HisabHomePage> createState() => _HisabHomePageState();
}

class _HisabHomePageState extends State<HisabHomePage> {
  Map<String, List<String>> _expenseCats = {
    'راشن و کچن': ['آٹا / چاول', 'دودھ / دہی', 'سبزی / پھل', 'گوشت / مرغی', 'چائے / مصالحہ'],
    'گھر اور بلز': ['بجلی بل', 'گیس بل', 'پانی / مینٹیننس', 'انٹرنیٹ / لوڈ'],
    'سفر اور بائیک': ['پیٹرول', 'بائیک مرمت / آئل', 'رکشہ / سواری'],
    'بچے اور تعلیم': ['اسکول فیس', 'کتابیں / کاپیاں', 'بچوں کا خرچ'],
    'صحت اور علاج': ['ڈاکٹر فیس', 'ادویات', 'ٹیسٹ'],
    'ادھار / متفرق': ['ادھار دیا', 'قرض واپسی', 'دیگر'],
  };

  Map<String, List<String>> _incomeCats = {
    'تنخواہ اور تدریس': ['ماہانہ تنخواہ', 'آن لائن کلاسز', 'اکیڈمی فیس'],
    'کاروبار اور کتب': ['کتابوں کی فروخت', 'کورسز / سروس'],
    'دیگر آمدنی': ['ادھار واپسی', 'متفرق آمدنی'],
  };

  final _noteCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  bool _isIncome = false;
  String _mainCat = 'راشن و کچن';
  String _subCat = 'آٹا / چاول';
  DateTime _entryDate = DateTime.now();

  String _filterType = 'all'; // all, expense, income
  String _filterMain = 'سب کیٹیگریز';
  String _filterSub = 'سب ذیلی مدات';
  String _period = 'all'; // all, today, week, this_month, other_month, specific_day
  DateTime _otherMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _specificDay = DateTime.now();

  List<HisabEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _syncDefaultCat();
    _loadAll();
  }

  void _syncDefaultCat() {
    final map = _isIncome ? _incomeCats : _expenseCats;
    _mainCat = map.keys.first;
    _subCat = map[_mainCat]!.first;
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  DateTime? _parseDate(String s) {
    final p = s.split('-');
    if (p.length != 3) return null;
    final y = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    final d = int.tryParse(p[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  String _fmtNum(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);

  Future<void> _loadAll() async {
    final prefs = await SharedPreferences.getInstance();

    final expStr = prefs.getString('gh_exp_cats_v4');
    if (expStr != null) {
      try {
        final raw = jsonDecode(expStr) as Map<String, dynamic>;
        _expenseCats = raw.map((k, v) => MapEntry(k, List<String>.from(v as List)));
      } catch (_) {}
    }

    final incStr = prefs.getString('gh_inc_cats_v4');
    if (incStr != null) {
      try {
        final raw = jsonDecode(incStr) as Map<String, dynamic>;
        _incomeCats = raw.map((k, v) => MapEntry(k, List<String>.from(v as List)));
      } catch (_) {}
    }

    final list = prefs.getStringList('gh_entries_v4') ??
        prefs.getStringList('gharelu_hisab_entries_v1') ??
        [];
    final parsed = <HisabEntry>[];
    for (final item in list) {
      try {
        final obj = jsonDecode(item);
        if (obj is Map<String, dynamic>) {
          parsed.add(HisabEntry.fromJson(obj));
        }
      } catch (_) {}
    }

    setState(() {
      _entries = parsed;
      _syncDefaultCat();
      _loading = false;
    });
  }

  Future<void> _saveEntries() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'gh_entries_v4',
      _entries.map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  Future<void> _saveCats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gh_exp_cats_v4', jsonEncode(_expenseCats));
    await prefs.setString('gh_inc_cats_v4', jsonEncode(_incomeCats));
  }

  double get _totalIncome =>
      _entries.where((e) => e.isIncome).fold(0.0, (s, e) => s + e.amount);

  double get _totalExpense =>
      _entries.where((e) => !e.isIncome).fold(0.0, (s, e) => s + e.amount);

  double get _balance => _totalIncome - _totalExpense;

  List<HisabEntry> get _filtered {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekAgo = today.subtract(const Duration(days: 6));

    return _entries.where((e) {
      if (_filterType == 'income' && !e.isIncome) return false;
      if (_filterType == 'expense' && e.isIncome) return false;
      if (_filterMain != 'سب کیٹیگریز' && e.mainCategory != _filterMain) {
        return false;
      }
      if (_filterSub != 'سب ذیلی مدات' && e.subCategory != _filterSub) {
        return false;
      }

      final dt = _parseDate(e.dateText);
      if (dt == null) return _period == 'all';

      if (_period == 'today') {
        return dt.year == today.year && dt.month == today.month && dt.day == today.day;
      }
      if (_period == 'week') {
        return !dt.isBefore(weekAgo) && !dt.isAfter(today);
      }
      if (_period == 'this_month') {
        return dt.year == today.year && dt.month == today.month;
      }
      if (_period == 'other_month') {
        return dt.year == _otherMonth.year && dt.month == _otherMonth.month;
      }
      if (_period == 'specific_day') {
        return dt.year == _specificDay.year &&
            dt.month == _specificDay.month &&
            dt.day == _specificDay.day;
      }
      return true;
    }).toList();
  }

  Future<void> _addEntry() async {
    final amt = double.tryParse(_amountCtrl.text.trim());
    if (amt == null || amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('درست رقم لکھیں')),
      );
      return;
    }

    final note = _noteCtrl.text.trim();
    final entry = HisabEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: note.isEmpty ? _subCat : note,
      amount: amt,
      isIncome: _isIncome,
      mainCategory: _mainCat,
      subCategory: _subCat,
      dateText: _fmtDate(_entryDate),
    );

    setState(() => _entries.insert(0, entry));
    await _saveEntries();
    _noteCtrl.clear();
    _amountCtrl.clear();
  }

  Future<void> _deleteEntry(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _saveEntries();
  }

  Future<void> _pickMonth() async {
    int y = _otherMonth.year;
    int m = _otherMonth.month;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('مہینہ منتخب کریں'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: m,
                decoration: const InputDecoration(labelText: 'مہینہ', border: OutlineInputBorder()),
                items: List.generate(
                  12,
                  (i) => DropdownMenuItem(value: i + 1, child: Text('مہینہ ${i + 1}')),
                ),
                onChanged: (v) {
                  if (v != null) setD(() => m = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                value: y,
                decoration: const InputDecoration(labelText: 'سال', border: OutlineInputBorder()),
                items: List.generate(
                  8,
                  (i) => DropdownMenuItem(value: 2023 + i, child: Text('${2023 + i}')),
                ),
                onChanged: (v) {
                  if (v != null) setD(() => y = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بند')),
            FilledButton(
              onPressed: () {
                setState(() {
                  _otherMonth = DateTime(y, m);
                  _period = 'other_month';
                });
                Navigator.pop(ctx);
              },
              child: const Text('دیکھیں'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _specificDay,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (d != null) {
      setState(() {
        _specificDay = d;
        _period = 'specific_day';
      });
    }
  }

  Future<void> _addCategoryDialog() async {
    final mainCtrl = TextEditingController();
    final subCtrl = TextEditingController();
    bool isInc = _isIncome;
    String? pickMain;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final map = isInc ? _incomeCats : _expenseCats;
          return AlertDialog(
            title: const Text('نئی کیٹیگری / ذیلی مد'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('خرچ'),
                          selected: !isInc,
                          onSelected: (_) => setD(() {
                            isInc = false;
                            pickMain = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('آمدنی'),
                          selected: isInc,
                          onSelected: (_) => setD(() {
                            isInc = true;
                            pickMain = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: pickMain,
                    decoration: const InputDecoration(
                      labelText: 'موجودہ مین کیٹیگری',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String>(value: null, child: Text('نئی مین کیٹیگری')),
                      ...map.keys.map((k) => DropdownMenuItem(value: k, child: Text(k))),
                    ],
                    onChanged: (v) => setD(() => pickMain = v),
                  ),
                  if (pickMain == null) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: mainCtrl,
                      decoration: const InputDecoration(
                        labelText: 'نئی مین کیٹیگری کا نام',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: subCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ذیلی کیٹیگری کا نام',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بند')),
              FilledButton(
                onPressed: () async {
                  final mName = (pickMain ?? mainCtrl.text).trim();
                  final sName = subCtrl.text.trim();
                  if (mName.isEmpty || sName.isEmpty) return;
                  setState(() {
                    final target = isInc ? _incomeCats : _expenseCats;
                    target.putIfAbsent(mName, () => []);
                    if (!target[mName]!.contains(sName)) {
                      target[mName]!.add(sName);
                    }
                    if (isInc == _isIncome) {
                      _mainCat = mName;
                      _subCat = sName;
                    }
                  });
                  await _saveCats();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('محفوظ'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final map = _isIncome ? _incomeCats : _expenseCats;
    final subs = map[_mainCat] ?? ['عام'];
    if (!subs.contains(_subCat)) _subCat = subs.first;

    final filterMains = <String>[
      'سب کیٹیگریز',
      ...{
        if (_filterType != 'income') ..._expenseCats.keys,
        if (_filterType != 'expense') ..._incomeCats.keys,
      }
    ];
    if (!filterMains.contains(_filterMain)) _filterMain = 'سب کیٹیگریز';

    final filterSubs = <String>[
      'سب ذیلی مدات',
      if (_filterMain != 'سب کیٹیگریز') ...{
        ...?_expenseCats[_filterMain],
        ...?_incomeCats[_filterMain],
      }
    ];
    if (!filterSubs.contains(_filterSub)) _filterSub = 'سب ذیلی مدات';

    final list = _filtered;
    final fInc = list.where((e) => e.isIncome).fold(0.0, (s, e) => s + e.amount);
    final fExp = list.where((e) => !e.isIncome).fold(0.0, (s, e) => s + e.amount);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F5F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFF00695C),
        foregroundColor: Colors.white,
        title: const Text('گھریلو حساب', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'نئی کیٹیگری',
            onPressed: _addCategoryDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                // رنگین کارڈز: آمدنی | خرچ | باقی
                Row(
                  children: [
                    Expanded(
                      child: _ColorCard(
                        title: 'آمدنی',
                        value: _fmtNum(_totalIncome),
                        colors: const [Color(0xFF1B5E20), Color(0xFF43A047)],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ColorCard(
                        title: 'خرچ',
                        value: _fmtNum(_totalExpense),
                        colors: const [Color(0xFFB71C1C), Color(0xFFE53935)],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ColorCard(
                        title: 'باقی',
                        value: _fmtNum(_balance),
                        colors: _balance >= 0
                            ? const [Color(0xFF0D47A1), Color(0xFF1E88E5)]
                            : const [Color(0xFFE65100), Color(0xFFFB8C00)],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // اندراج فارم
                Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(child: Text('خرچ')),
                                selected: !_isIncome,
                                onSelected: (_) => setState(() {
                                  _isIncome = false;
                                  _syncDefaultCat();
                                }),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(child: Text('آمدنی')),
                                selected: _isIncome,
                                onSelected: (_) => setState(() {
                                  _isIncome = true;
                                  _syncDefaultCat();
                                }),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          value: _mainCat,
                          decoration: const InputDecoration(
                            labelText: 'مین کیٹیگری',
                            border: OutlineInputBorder(),
                          ),
                          items: map.keys
                              .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _mainCat = v;
                                _subCat = map[v]!.first;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          value: _subCat,
                          decoration: const InputDecoration(
                            labelText: 'ذیلی کیٹیگری',
                            border: OutlineInputBorder(),
                          ),
                          items: subs
                              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _subCat = v);
                          },
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _amountCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'رقم',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: OutlinedButton(
                                onPressed: () async {
                                  final d = await showDatePicker(
                                    context: context,
                                    initialDate: _entryDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (d != null) setState(() => _entryDate = d);
                                },
                                child: Text(_fmtDate(_entryDate)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _noteCtrl,
                          decoration: const InputDecoration(
                            labelText: 'نوٹ / تفصیل (اختیاری)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _addEntry,
                            child: const Text('محفوظ کریں'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // فلٹر پینل
                Card(
                  color: const Color(0xFFE0F2F1),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'کیٹیگری اور تاریخ کے مطابق چیک کریں',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: [
                            ChoiceChip(
                              label: const Text('سب'),
                              selected: _filterType == 'all',
                              onSelected: (_) => setState(() => _filterType = 'all'),
                            ),
                            ChoiceChip(
                              label: const Text('خرچ'),
                              selected: _filterType == 'expense',
                              onSelected: (_) => setState(() => _filterType = 'expense'),
                            ),
                            ChoiceChip(
                              label: const Text('آمدنی'),
                              selected: _filterType == 'income',
                              onSelected: (_) => setState(() => _filterType = 'income'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _filterMain,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  filled: true,
                                  fillColor: Colors.white,
                                  labelText: 'مین کیٹیگری',
                                  border: OutlineInputBorder(),
                                ),
                                items: filterMains
                                    .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      _filterMain = v;
                                      _filterSub = 'سب ذیلی مدات';
                                    });
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _filterSub,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  filled: true,
                                  fillColor: Colors.white,
                                  labelText: 'ذیلی مد',
                                  border: OutlineInputBorder(),
                                ),
                                items: filterSubs
                                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _filterSub = v);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            FilterChip(
                              label: const Text('سب دن'),
                              selected: _period == 'all',
                              onSelected: (_) => setState(() => _period = 'all'),
                            ),
                            FilterChip(
                              label: const Text('آج'),
                              selected: _period == 'today',
                              onSelected: (_) => setState(() => _period = 'today'),
                            ),
                            FilterChip(
                              label: const Text('اس ہفتے'),
                              selected: _period == 'week',
                              onSelected: (_) => setState(() => _period = 'week'),
                            ),
                            FilterChip(
                              label: const Text('اس ماہ'),
                              selected: _period == 'this_month',
                              onSelected: (_) => setState(() => _period = 'this_month'),
                            ),
                            ActionChip(
                              label: Text(_period == 'other_month'
                                  ? 'ماہ: ${_otherMonth.year}-${_otherMonth.month}'
                                  : 'کسی اور ماہ'),
                              onPressed: _pickMonth,
                            ),
                            ActionChip(
                              label: Text(_period == 'specific_day'
                                  ? 'دن: ${_fmtDate(_specificDay)}'
                                  : 'کسی خاص دن'),
                              onPressed: _pickDay,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Text('آمدنی: ${_fmtNum(fInc)}',
                                  style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                              Text('خرچ: ${_fmtNum(fExp)}',
                                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                              Text('تعداد: ${list.length}',
                                  style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // اندراجات کی فہرست
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: Text('کوئی اندراج نہیں ملا')),
                  )
                else
                  ...list.map(
                    (e) => Card(
                      child: ListTile(
                        leading: Icon(
                          e.isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                          color: e.isIncome ? Colors.green : Colors.red,
                        ),
                        title: Text(e.title),
                        subtitle: Text('${e.mainCategory} • ${e.subCategory} • ${e.dateText}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _fmtNum(e.amount),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: e.isIncome ? Colors.green : Colors.red,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteEntry(e.id),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _ColorCard extends StatelessWidget {
  final String title;
  final String value;
  final List<Color> colors;

  const _ColorCard({
    required this.title,
    required this.value,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
