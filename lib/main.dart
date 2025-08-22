import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Intl.defaultLocale = 'id_ID';
  runApp(const StockValueApp());
}

class StockValueApp extends StatelessWidget {
  const StockValueApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stok Barang',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E88E5)),
        useMaterial3: true,
      ),
      home: const StockValuePage(),
    );
  }
}

class StockItem {
  final String nama;
  final int stokAwal;
  final int stokAkhir;
  final int harga;

  StockItem({
    required this.nama,
    required this.stokAwal,
    required this.stokAkhir,
    required this.harga,
  });

  int get qtyKurang => (stokAwal - stokAkhir).clamp(0, 1 << 31);
  int get qtyLebih => (stokAkhir - stokAwal).clamp(0, 1 << 31);
  int get nilaiKurang => qtyKurang * harga;
  int get nilaiLebih => qtyLebih * harga;

  Map<String, dynamic> toJson() => {
        "nama": nama,
        "stokAwal": stokAwal,
        "stokAkhir": stokAkhir,
        "harga": harga,
      };

  factory StockItem.fromJson(Map<String, dynamic> json) => StockItem(
        nama: json["nama"],
        stokAwal: json["stokAwal"],
        stokAkhir: json["stokAkhir"],
        harga: json["harga"],
      );
}

class StockValuePage extends StatefulWidget {
  const StockValuePage({super.key});

  @override
  State<StockValuePage> createState() => _StockValuePageState();
}

class _StockValuePageState extends State<StockValuePage> {
  final _namaC = TextEditingController();
  final _stokAwalC = TextEditingController(text: '0');
  final _stokAkhirC = TextEditingController(text: '0');
  final _hargaC = TextEditingController(text: '0');
  final _formKey = GlobalKey<FormState>();

  final _items = <StockItem>[];
  final _idr = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  int get _stokAwal => int.tryParse(_stokAwalC.text.replaceAll('.', '')) ?? 0;
  int get _stokAkhir => int.tryParse(_stokAkhirC.text.replaceAll('.', '')) ?? 0;
  int get _harga => int.tryParse(_hargaC.text.replaceAll('.', '')) ?? 0;

  int get totalKurang => _items.fold(0, (sum, i) => sum + i.nilaiKurang);
  int get totalLebih => _items.fold(0, (sum, i) => sum + i.nilaiLebih);

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _namaC.dispose();
    _stokAwalC.dispose();
    _stokAkhirC.dispose();
    _hargaC.dispose();
    super.dispose();
  }

  Future<void> _saveItems() async {
    final prefs = await SharedPreferences.getInstance();
    final listJson = jsonEncode(_items.map((i) => i.toJson()).toList());
    await prefs.setString("items", listJson);
  }

  Future<void> _loadItems() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString("items");
    if (data != null) {
      final list = jsonDecode(data) as List;
      setState(() {
        _items.addAll(list.map((e) => StockItem.fromJson(e)));
      });
    }
  }

  Future<void> _exportCSV() async {
    final rows = <List<dynamic>>[
      ["Nama Barang", "Stok Awal", "Stok Akhir", "Harga", "Kurang (Rp)", "Lebih (Rp)"],
      ..._items.map((i) => [
            i.nama,
            i.stokAwal,
            i.stokAkhir,
            i.harga,
            i.nilaiKurang,
            i.nilaiLebih,
          ])
    ];

    final csv = const ListToCsvConverter().convert(rows);

    final dir = await getExternalStorageDirectory();
    final path = "${dir!.path}/stok_barang.csv";
    final file = File(path);
    await file.writeAsString(csv);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("CSV diekspor ke: $path")),
      );
    }
  }

  void _tambahBarang() {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _items.add(
        StockItem(
          nama: _namaC.text,
          stokAwal: _stokAwal,
          stokAkhir: _stokAkhir,
          harga: _harga,
        ),
      );
      _saveItems();
      _namaC.clear();
      _stokAwalC.text = "0";
      _stokAkhirC.text = "0";
      _hargaC.text = "0";
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Stok Barang"),
        actions: [
          if (_items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.download),
              tooltip: "Ekspor CSV",
              onPressed: _exportCSV,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _namaC,
                    decoration: const InputDecoration(labelText: "Nama Barang"),
                    validator: (v) => v == null || v.isEmpty ? "Nama tidak boleh kosong" : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _stokAwalC,
                    decoration: const InputDecoration(labelText: "Stok Awal"),
                    keyboardType: TextInputType.number,
                    validator: (v) =>
                        (int.tryParse(v ?? '') ?? -1) < 0 ? "Harus ≥ 0" : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _stokAkhirC,
                    decoration: const InputDecoration(labelText: "Stok Akhir"),
                    keyboardType: TextInputType.number,
                    validator: (v) =>
                        (int.tryParse(v ?? '') ?? -1) < 0 ? "Harus ≥ 0" : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _hargaC,
                    decoration: const InputDecoration(labelText: "Harga Barang"),
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    validator: (v) =>
                        (int.tryParse(v!.replaceAll('.', '')) ?? -1) < 0 ? "Harus ≥ 0" : null,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _tambahBarang,
                      icon: const Icon(Icons.add),
                      label: const Text("Tambah"),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // List barang
            if (_items.isNotEmpty) ...[
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _items.length,
                itemBuilder: (context, index) {
                  final i = _items[index];
                  return Card(
                    child: ListTile(
                      title: Text(i.nama),
                      subtitle: Text(
                          "Awal: ${i.stokAwal}, Akhir: ${i.stokAkhir}, Harga: ${_idr.format(i.harga)}"),
                      trailing: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text("Kurang: ${_idr.format(i.nilaiKurang)}",
                              style: const TextStyle(color: Colors.red)),
                          Text("Lebih: ${_idr.format(i.nilaiLebih)}",
                              style: const TextStyle(color: Colors.green)),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              _SummaryCard(
                title: "Total Harga Barang Kurang",
                value: _idr.format(totalKurang),
                color: Colors.red,
              ),
              const SizedBox(height: 10),
              _SummaryCard(
                title: "Total Harga Barang Lebih",
                value: _idr.format(totalLebih),
                color: Colors.green,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 🔹 Formatter otomatis menambahkan titik ribuan
class RupiahInputFormatter extends TextInputFormatter {
  final formatter = NumberFormat.decimalPattern('id');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) return newValue;

    final intValue = int.tryParse(newValue.text.replaceAll('.', ''));
    if (intValue == null) return oldValue;

    final newString = formatter.format(intValue);
    return TextEditingValue(
      text: newString,
      selection: TextSelection.collapsed(offset: newString.length),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}
