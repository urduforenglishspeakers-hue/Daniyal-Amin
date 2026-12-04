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
  final String dateText; // YYYY-MM-DD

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
        id: (json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString())
            .toString(),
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
  // Default Main & Sub Categories for Income and Expense
  Map<String, List<String>> _expenseCategories = {
    'راشن و کچن': ['آٹا / چاول / دالیں', 'دودھ / دہی', 'سبزی / پھل', 'گوشت / مرغی', 'چائے / چینی / مصالحہ', 'بیکری و ناشتہ'],
    'گھر اور بلز': ['بجلی کا بل', 'گیس کا بل', 'پانی / مینٹیننس', 'انٹرنیٹ / موبائل لوڈ', 'گھر کا کرایہ / مرمت'],
    'سفر اور بائیک': ['پیٹرول', 'بائیک مرمت / آئل', 'رکشہ / ٹیکسی / بس'],
    'بچے اور تعلیم': ['اسکول فیس', 'کتابیں / کاپیاں / اسٹیشنری', 'بچوں کا جیب خرچ / کھلونے'],
    'صحت اور علاج': ['ڈاکٹر فیس', 'ادویات', 'ٹیسٹ / لیبارٹری'],
    'کپڑے اور ذاتی': ['کپڑے / جوتے', 'حجام / ذاتی صفائی', 'تحائف / دعوت'],
    'ادھار / قرض واپسی': ['ادھار دیا', 'قرض واپس کیا', 'کمیٹی'],
    'متفرق اخراجات': ['صدقہ / خیرات', 'ہنگامی خرچ', 'دیگر'],
  };

  Map<String, List<String>> _incomeCategories = {
    'تنخواہ اور تدریس': ['ماہانہ تنخواہ', 'آن لائن ٹیوشن / کلاسز', 'اکیڈمی فیس', 'بونس / اضافی کلاس'],
    'کاروبار اور کتابیں': ['کتابوں کی فروخت', 'ڈیجیٹل کورسز', 'دیگر کاروباری آمدنی'],
    'ادھار / واپسی': ['ادھار واپس ملا', 'کمیٹی نکلی'],
    'دیگر آمدنی': ['تحفہ / انعام', 'متفرق آمدنی'],
  };

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  bool _isIncome = false;
  late String _selectedMainCat;
  late String _selectedSubCat;
  DateTime _entryDate = DateTime.now();

  // Filter states for checking any category & timeframe
  String _filterType = 'all'; // 'all', 'expense', 'income'
  String _filterMainCat = 'تمام کیٹیگریز';
  String _filterSubCat = 'تمام ذیلی مدات';
  String _periodFilter = 'all'; // 'all', 'today', 'week', 'this_month', 'other_month', 'specific_day'
  DateTime _selectedOtherMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedSpecificDay = DateTime.now();

  List<HisabEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _resetCategorySelection();
    _loadData();
  }

  void _resetCategorySelection() {
    final map = _isIncome ? _incomeCategories : _expenseCategories;
    _selectedMainCat = map.keys.first;
    _selectedSubCat = map[_selectedMainCat]!.first;
  }

  String _dateToStr(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  DateTime? _parseDate(String s) {
    final parts = s.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();

    final expJson = prefs.getString('gh_expense_cats_v3');
    if (expJson != null) {
      try {
        final decoded = jsonDecode(expJson) as Map<String, dynamic>;
        _expenseCategories = decoded.map(
          (k, v) => MapEntry(k, List<String>.from(v as List)),
        );
      } catch (_) {}
    }

    final incJson = prefs.getString('gh_income_cats_v3');
    if (incJson != null) {
      try {
        final decoded = jsonDecode(incJson) as Map<String, dynamic>;
        _incomeCategories = decoded.map(
          (k, v) => MapEntry(k, List<String>.from(v as List)),
        );
      } catch (_) {}
    }

    final rawList = prefs.getStringList('gharelu_hisab_entries_v3') ??
        prefs.getStringList('gharelu_hisab_entries_v1') ??
        [];
    final loaded = <HisabEntry>[];
    for (final item in rawList) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map<String, dynamic>) {
          loaded.add(HisabEntry.fromJson(decoded));
        }
      } catch (_) {}
    }

    setState(() {
      _entries = loaded;
      _resetCategorySelection();
      _loading = false;
    });
  }

  Future<void> _saveEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = _entries.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList('gharelu_hisab_entries_v3', encoded);
  }

  Future<void> _saveCategories() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gh_expense_cats_v3', jsonEncode(_expenseCategories));
    await prefs.setString('gh_income_cats_v3', jsonEncode(_incomeCategories));
  }

  String _formatNum(double value) {
    if (value % 1 == 0) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  // Overall totals (unfiltered)
  double get _overallIncome => _entries
      .where((e) => e.isIncome)
      .fold(0.0, (sum, item) => sum + item.amount);

  double get _overallExpense => _entries
      .where((e) => !e.isIncome)
      .fold(0.0, (sum, item) => sum + item.amount);

  double get _overallBalance => _overallIncome - _overallExpense;

  // Filtered entries based on Category + Subcategory + Period
  List<HisabEntry> get _filteredEntries {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(const Duration(days: 6));

    return _entries.where((e) {
      if (_filterType == 'income' && !e.isIncome) return false;
      if (_filterType == 'expense' && e.isIncome) return false;

      if (_filterMainCat != 'تمام کیٹیگریز' &&
          e.mainCategory != _filterMainCat) {
        return false;
      }

      if (_filterSubCat != 'تمام ذیلی مدات' &&
          e.subCategory != _filterSubCat) {
        return false;
      }

      final entryDt = _parseDate(e.dateText);
      if (entryDt == null) return _periodFilter == 'all';

      switch (_periodFilter) {
        case 'today':
          return entryDt.year == today.year &&
              entryDt.month == today.month &&
              entryDt.day == today.day;
        case 'week':
          return !entryDt.isBefore(weekStart) && !entryDt.isAfter(today);
        case 'this_month':
          return entryDt.year == today.year && entryDt.month == today.month;
        case 'other_month':
          return entryDt.year == _selectedOtherMonth.year &&
              entryDt.month == _selectedOtherMonth.month;
        case 'specific_day':
          return entryDt.year == _selectedSpecificDay.year &&
              entryDt.month == _selectedSpecificDay.month &&
              entryDt.day == _selectedSpecificDay.day;
        default:
          return true;
      }
    }).toList();
  }

  double get _filteredIncome => _filteredEntries
      .where((e) => e.isIncome)
      .fold(0.0, (sum, item) => sum + item.amount);

  double get _filteredExpense => _filteredEntries
      .where((e) => !e.isIncome)
      .fold(0.0, (sum, item) => sum + item.amount);

  Future<void> _addEntry() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('براہِ کرم درست رقم درج کریں')),
      );
      return;
    }

    final note = _titleController.text.trim();
    final displayTitle = note.isEmpty ? _selectedSubCat : note;

    final newEntry = HisabEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: displayTitle,
      amount: amount,
      isIncome: _isIncome,
      mainCategory: _selectedMainCat,
      subCategory: _selectedSubCat,
      dateText: _dateToStr(_entryDate),
    );

    setState(() {
      _entries.insert(0, newEntry);
    });
    await _saveEntries();

    _titleController.clear();
    _amountController.clear();
  }

  Future<void> _deleteEntryById(String id) async {
    setState(() {
      _entries.removeWhere((e) => e.id == id);
    });
    await _saveEntries();
  }

  Future<void> _pickEntryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _entryDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _entryDate = picked);
    }
  }

  Future<void> _pickSpecificDayFilter() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedSpecificDay,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _selectedSpecificDay = picked;
        _periodFilter = 'specific_day';
      });
    }
  }

  Future<void> _pickOtherMonthDialog() async {
    int tempYear = _selectedOtherMonth.year;
    int tempMonth = _selectedOtherMonth.month;
    const monthsUrdu = [
      'جنوری',
      'فروری',
      'مارچ',
      'اپریل',
      'مئی',
      'جون',
      'جولائی',
      'اگست',
      'ستمبر',
      'اکتوبر',
      'نومبر',
      'دسمبر'
    ];

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: const Text('مہینہ اور سال منتخب کریں'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<int>(
                      value: tempMonth,
                      decoration: const InputDecoration(
                        labelText: 'مہینہ',
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(12, (i) {
                        return DropdownMenuItem(
                          value: i + 1,
                          child: Text('${monthsUrdu[i]} (${i + 1})'),
                        );
                      }),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => tempMonth = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      value: tempYear,
                      decoration: const InputDecoration(
                        labelText: 'سال',
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(10, (i) {
                        final yr = 2022 + i;
                        return DropdownMenuItem(
                          value: yr,
                          child: Text(yr.toString()),
                        );
                      }),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => tempYear = v);
                      },
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('منسوخ'),
                  ),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        _selectedOtherMonth = DateTime(tempYear, tempMonth);
                        _periodFilter = 'other_month';
                      });
                      Navigator.pop(ctx);
                    },
                    child: const Text('دیکھیں'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showAddCategoryDialog() async {
    final mainCtrl = TextEditingController();
    final subCtrl = TextEditingController();
    bool forIncome = _isIncome;
    String? existingMain;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final targetMap =
                forIncome ? _incomeCategories : _expenseCategories;
            final keys = targetMap.keys.toList();

            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: const Text('نئی کیٹیگری / ذیلی مد شامل کریں'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Text('خرچ کی مد'),
                              selected: !forIncome,
                              onSelected: (_) => setDialogState(() {
                                forIncome = false;
                                existingMain = null;
                              }),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Text('آمدنی کی مد'),
                              selected: forIncome,
                              onSelected: (_) => setDialogState(() {
                                forIncome = true;
                                existingMain = null;
                              }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: existingMain,
                        decoration: const InputDecoration(
                          labelText: 'موجودہ مین کیٹیگری چنیں (یا خالی چھوڑیں)',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('-- نئی مین کیٹیگری بنائیں --'),
                          ),
                          ...keys.map((k) => DropdownMenuItem(
                                value: k,
                                child: Text(k),
                              )),
                        ],
                        onChanged: (v) {
                          setDialogState(() {
                            existingMain = v;
                            if (v != null) mainCtrl.text = v;
                          });
                        },
                      ),
                      if (existingMain == null) ...[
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
                          labelText: 'ذیلی کیٹیگری (Sub-category) کا نام',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('بند کریں'),
                  ),
                  FilledButton(
                    onPressed: () async {
                      final mName = (existingMain ?? mainCtrl.text).trim();
                      final sName = subCtrl.text.trim();
                      if (mName.isEmpty || sName.isEmpty) return;

                      setState(() {
                        final map =
                            forIncome ? _incomeCategories : _expenseCategories;
                        map.putIfAbsent(mName, () => []);
                        if (!map[mName]!.contains(sName)) {
                          map[mName]!.add(sName);
                        }
                        if (forIncome == _isIncome) {
                          _selectedMainCat = mName;
                          _selectedSubCat = sName;
                        }
                      });
                      await _saveCategories();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('شامل کریں'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<String> get _allFilterMainCategories {
    if (_filterType == 'income') {
      return ['تمام کیٹیگریز', ..._incomeCategories.keys];
    } else if (_filterType == 'expense') {
      return ['تمام کیٹیگریز', ..._expenseCategories.keys];
    }
    return [
      'تمام کیٹیگریز',
      ...{..._expenseCategories.keys, ..._incomeCategories.keys}
    ];
  }

  List<String> get _allFilterSubCategories {
    if (_filterMainCat == 'تمام کیٹیگریز') {
      return ['تمام ذیلی مدات'];
    }
    final subs = <String>{
      ...?_expenseCategories[_filterMainCat],
      ...?_incomeCategories[_filterMainCat],
    };
    return ['تمام ذیلی مدات', ...subs];
  }

  String _periodLabel() {
    switch (_periodFilter) {
      case 'today':
        return 'آج کا حساب';
      case 'week':
        return 'اس ہفتے (گزشتہ 7 دن)';
      case 'this_month':
        return 'اس ماہ کا حساب';
      case 'other_month':
        return 'منتخب ماہ: ${_selectedOtherMonth.year}-${_selectedOtherMonth.month.toString().padLeft(2, '0')}';
      case 'specific_day':
        return 'منتخب دن: ${_dateToStr(_selectedSpecificDay)}';
      default:
        return 'مکمل ریکارڈ';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentCatMap = _isIncome ? _incomeCategories : _expenseCategories;
    final subCatList = currentCatMap[_selectedMainCat] ?? ['عام'];
    if (!subCatList.contains(_selectedSubCat)) {
      _selectedSubCat = subCatList.first;
    }

    final filtered = _filteredEntries;
    final isFilterActive = _filterType != 'all' ||
        _filterMainCat != 'تمام کیٹیگریز' ||
        _filterSubCat != 'تمام ذیلی مدات' ||
        _periodFilter != 'all';

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFF00695C),
        foregroundColor: Colors.white,
        title: const Text(
          'گھریلو حساب',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'نئی کیٹیگری شامل کریں',
            icon: const Icon(Icons.category_outlined),
            onPressed: _showAddCategoryDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. RTL Colorful Summary Cards: آمدنی | خرچ | باقی
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryColorBox(
                          title: 'آمدنی',
                          amount: _formatNum(_overallIncome),
                          icon: Icons.arrow_downward_rounded,
                          gradientColors: const [
                            Color(0xFF1B5E20),
                            Color(0xFF43A047),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SummaryColorBox(
                          title: 'خرچ',
                          amount: _formatNum(_overallExpense),
                          icon: Icons.arrow_upward_rounded,
                          gradientColors: const [
                            Color(0xFFB71C1C),
                            Color(0xFFE53935),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SummaryColorBox(
                          title: 'باقی',
                          amount: _formatNum(_overallBalance),
                          icon: Icons.account_balance_wallet_rounded,
                          gradientColors: _overallBalance >= 0
                              ? const [Color(0xFF0D47A1), Color(0xFF1E88E5)]
                              : const [Color(0xFFE65100), Color(0xFFFB8C00)],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // 2. Entry Form with Main & Sub Categories
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  label: const Center(
                                    child: Text(
                                      'خرچ',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  selectedColor: const Color(0xFFFFCDD2),
                                  selected: !_isIncome,
                                  onSelected: (_) {
                                    setState(() {
                                      _isIncome = false;
                                      _resetCategorySelection();
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ChoiceChip(
                                  label: const Center(
                                    child: Text(
                                      'آمدنی',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  selectedColor: const Color(0xFFC8E6C9),
                                  selected: _isIncome,
                                  onSelected: (_) {
                                    setState(() {
                                      _isIncome = true;
                                      _resetCategorySelection();
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Main Category Dropdown
                          DropdownButtonFormField<String>(
                            value: _selectedMainCat,
                            decoration: const InputDecoration(
                              labelText: 'مین کیٹیگری',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                            ),
                            items: currentCatMap.keys
                                .map((cat) => DropdownMenuItem(
                                      value: cat,
                                      child: Text(cat),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedMainCat = val;
                                  _selectedSubCat =
                                      currentCatMap[val]!.first;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 10),

                          // Sub-Category Dropdown
                          DropdownButtonFormField<String>(
                            value: _selectedSubCat,
                            decoration: const InputDecoration(
                              labelText: 'ذیلی کیٹیگری (مد)',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                            ),
                            items: subCatList
                                .map((sub) => DropdownMenuItem(
                                      value: sub,
                                      child: Text(sub),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedSubCat = val);
                              }
                            },
                          ),
                          const SizedBox(height: 10),

                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: _amountController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'رقم',
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: OutlinedButton.icon(
                                  onPressed: _pickEntryDate,
                                  icon: const Icon(Icons.calendar_today,
                                      size: 16),
                                  label: Text(
                                    _dateToStr(_entryDate),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14, horizontal: 8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          TextField(
                            controller: _titleController,
                            decoration: const InputDecoration(
                              labelText: 'مزید تفصیل / نوٹ (اختیاری)',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                            ),
                          ),
                          const SizedBox(height: 10),

                          FilledButton.icon(
                            onPressed: _addEntry,
                            style: FilledButton.styleFrom(
                              backgroundColor: _isIncome
                                  ? const Color(0xFF2E7D32)
                                  : const Color(0xFFC62828),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.add_circle_outline),
                            label: Text(
                              _isIncome ? 'آمدنی محفوظ کریں' : 'خرچ محفوظ کریں',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 3. Category & Date Check Panel (آج، اس ہفتے، اس ماہ، کسی اور ماہ، کسی خاص دن)
                  Card(
                    elevation: 2,
                    color: const Color(0xFFE0F2F1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.filter_alt_rounded,
                                      color: Color(0xFF00695C)),
                                  SizedBox(width: 6),
                                  Text(
                                    'مد اور تاریخ کے لحاظ سے حساب چیک کریں',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF004D40),
                                    ),
                                  ),
                                ],
                              ),
                              if (isFilterActive)
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _filterType = 'all';
                                      _filterMainCat = 'تمام کیٹیگریز';
                                      _filterSubCat = 'تمام ذیلی مدات';
                                      _periodFilter = 'all';
                                    });
                                  },
                                  child: const Text('صاف کریں'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Type filter chips
                          Wrap(
                            spacing: 6,
                            children: [
                              ChoiceChip(
                                label: const Text('سب'),
                                selected: _filterType == 'all',
                                onSelected: (_) => setState(() {
                                  _filterType = 'all';
                                  _filterMainCat = 'تمام کیٹیگریز';
                                  _filterSubCat = 'تمام ذیلی مدات';
                                }),
                              ),
                              ChoiceChip(
                                label: const Text('صرف خرچ'),
                                selected: _filterType == 'expense',
                                onSelected: (_) => setState(() {
                                  _filterType = 'expense';
                                  _filterMainCat = 'تمام کیٹیگریز';
                                  _filterSubCat = 'تمام ذیلی مدات';
                                }),
                              ),
                              ChoiceChip(
                                label: const Text('صرف آمدنی'),
                                selected: _filterType == 'income',
                                onSelected: (_) => setState(() {
                                  _filterType = 'income';
                                  _filterMainCat = 'تمام کیٹیگریز';
                                  _filterSubCat = 'تمام ذیلی مدات';
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Main & Sub Category Filter Dropdowns
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _allFilterMainCategories
                                          .contains(_filterMainCat)
                                      ? _filterMainCat
                                      : 'تمام کیٹیگریز',
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    filled: true,
                                    fillColor: Colors.white,
                                    labelText: 'مین کیٹیگری',
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                  ),
                                  items: _allFilterMainCategories
                                      .map((c) => DropdownMenuItem(
                                            value: c,
                                            child: Text(c,
                                                overflow:
                                                    TextOverflow.ellipsis),
                                          ))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() {
                                        _filterMainCat = v;
                                        _filterSubCat = 'تمام ذیلی مدات';
                                      });
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _allFilterSubCategories
                                          .contains(_filterSubCat)
                                      ? _filterSubCat
                                      : 'تمام ذیلی مدات',
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    filled: true,
                                    fillColor: Colors.white,
                                    labelText: 'ذیلی مد',
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                  ),
                                  items: _allFilterSubCategories
                                      .map((s) => DropdownMenuItem(
                                            value: s,
                                            child: Text(s,
                                                overflow:
                                                    TextOverflow.ellipsis),
                                          ))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _filterSubCat = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Period Filter Buttons: آج، اس ہفتے، اس ماہ، کسی اور ماہ، کسی خاص دن
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              FilterChip(
                                label: const Text('سب دن'),
                                selected: _periodFilter == 'all',
                                onSelected: (_) =>
                                    setState(() => _periodFilter = 'all'),
                              ),
                              FilterChip(
                                label: const Text('آج'),
                                selected: _periodFilter == 'today',
                                onSelected: (_) =>
                                    setState(() => _periodFilter = 'today'),
                              ),
                              FilterChip(
                                label: const Text('اس ہفتے'),
                                selected: _periodFilter == 'week',
                                onSelected: (_) =>
                                    setState(() => _periodFilter = 'week'),
                              ),
                              FilterChip(
                                label: const Text('اس ماہ'),
                                selected: _periodFilter == 'this_month',
                                onSelected: (_) => setState(
                                    () => _periodFilter = 'this_month'),
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.date_range, size: 16),
                                backgroundColor: _periodFilter == 'other_month'
                                    ? const Color(0xFF80CBC4)
                                    : Colors.white,
                                label: Text(_periodFilter == 'other_month'
                                    ? 'ماہ: ${_selectedOtherMonth.year}-${_selectedOtherMonth.month.toString().padLeft(2, '0')}'
                                    : 'کسی اور ماہ'),
                                onPressed: _pickOtherMonthDialog,
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.event, size: 16),
                                backgroundColor: _periodFilter == 'specific_day'
                                    ? const Color(0xFF80CBC4)
                                    : Colors.white,
                                label: Text(_periodFilter == 'specific_day'
                                    ? 'دن: ${_dateToStr(_selectedSpecificDay)}'
                                    : 'کسی خاص دن'),
                                onPressed: _pickSpecificDayFilter,
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          // Filtered Result Summary Bar
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: const Color(0xFF80CBC4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'نتیجہ (${_periodLabel()} — $_filterMainCat${_filterSubCat != 'تمام ذیلی مدات' ? ' > $_filterSubCat' : ''}):',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF004D40),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    Text(
                                      'آمدنی: ${_formatNum(_filteredIncome)}',
                                      style: const TextStyle(
                                        color: Color(0xFF2E7D32),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'خرچ: ${_formatNum(_filteredExpense)}',
                                      style: const TextStyle(
                                        color: Color(0xFFC62828),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'تعداد: ${filtered.length}',
                                      style: const TextStyle(
                                        color: Color(0xFF1565C0),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 4. Entries List
                  if (filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Text(
                          'اس انتخاب کے مطابق کوئی اندراج نہیں ملا',
                          style: TextStyle(color: Colors.black54, fontSize: 15),
                        ),
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: item.isIncome
                                  ? const Color(0xFFE8F5E9)
                                  : const Color(0xFFFFEBEE),
                              child: Icon(
                                item.isIncome
                                    ? Icons.arrow_downward_rounded
                                    : Icons.arrow_upward_rounded,
                                color: item.isIncome
                                    ? const Color(0xFF2E7D32)
                                    : const Color(0xFFC62828),
                              ),
                            ),
                            title: Text(
                              item.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '${item.mainCategory}  •  ${item.subCategory}
${item.dateText}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            isThreeLine: true,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _formatNum(item.amount),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: item.isIncome
                                        ? const Color(0xFF2E7D32)
                                        : const Color(0xFFC62828),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.grey),
                                  onPressed: () => _deleteEntryById(item.id),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }
}

class _SummaryColorBox extends StatelessWidget {
  final String title;
  final String amount;
  final IconData icon;
  final List<Color> gradientColors;

  const _SummaryColorBox({
    required this.title,
    required this.amount,
    required this.icon,
    required this.gradientColors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withOpacity(0.28),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 16),
              const SizedBox(width: 4),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              amount,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
