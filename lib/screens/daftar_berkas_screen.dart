import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/format_ukuran.dart';
import 'detail_foto_screen.dart';

/// Pilihan pengurutan daftar berkas (Latihan 3).
enum UrutanBerkas {
  terbaru('Tanggal Terbaru'),
  terlama('Tanggal Terlama'),
  terbesar('Ukuran Terbesar'),
  terkecil('Ukuran Terkecil');

  const UrutanBerkas(this.label);
  final String label;
}

class DaftarBerkasScreen extends StatefulWidget {
  const DaftarBerkasScreen({super.key});

  @override
  State<DaftarBerkasScreen> createState() => _DaftarBerkasScreenState();
}

class _DaftarBerkasScreenState extends State<DaftarBerkasScreen> {
  final TextEditingController _pencarianController = TextEditingController();
  late Future<List<(File, int, DateTime)>> _berkasFuture;
  String _kataKunci = '';
  UrutanBerkas _urutan = UrutanBerkas.terbaru;

  @override
  void initState() {
    super.initState();
    _berkasFuture = _muatBerkas();
  }

  @override
  void dispose() {
    _pencarianController.dispose();
    super.dispose();
  }

  Future<List<(File, int, DateTime)>> _muatBerkas() async {
    final provider = context.read<DokumentasiProvider>();
    final berkas = await provider.daftarBerkas();
    final hasil = <(File, int, DateTime)>[];
    for (final b in berkas) {
      final stat = await b.stat();
      hasil.add((b, stat.size, stat.modified));
    }
    return hasil;
  }

  List<(File, int, DateTime)> _saringDanUrutkan(
    List<(File, int, DateTime)> sumber,
  ) {
    final kunci = _kataKunci.trim().toLowerCase();
    final salinan = sumber.where((item) {
      if (kunci.isEmpty) return true;
      return namaBerkas(item.$1.path).toLowerCase().contains(kunci);
    }).toList();

    salinan.sort((a, b) {
      switch (_urutan) {
        case UrutanBerkas.terbaru:
          return b.$3.compareTo(a.$3);
        case UrutanBerkas.terlama:
          return a.$3.compareTo(b.$3);
        case UrutanBerkas.terbesar:
          return b.$2.compareTo(a.$2);
        case UrutanBerkas.terkecil:
          return a.$2.compareTo(b.$2);
      }
    });
    return salinan;
  }

  void _segarkan() {
    setState(() {
      _berkasFuture = _muatBerkas();
    });
  }

  bool _berkasGambar(String path) {
    final p = path.toLowerCase();
    return p.endsWith('.jpg') || p.endsWith('.jpeg') || p.endsWith('.png');
  }

  FotoDokumentasi? _cariMetadata(
    DokumentasiProvider provider,
    String pathBerkas,
  ) {
    final normalTarget = pathBerkas.replaceAll('\\', '/');
    for (final item in provider.daftarFoto) {
      if (item.pathTampil.replaceAll('\\', '/') == normalTarget) {
        return item;
      }
    }
    return null;
  }

  String _teksSubtitle(int ukuran, DateTime diubah, FotoDokumentasi? meta) {
    final ukuranAsli = meta?.ukuranAsli;
    if (ukuranAsli != null && ukuranAsli > 0 && ukuranAsli != ukuran) {
      final selisih = (((ukuranAsli - ukuran) / ukuranAsli) * 100)
          .toStringAsFixed(0);
      return '${formatUkuran(ukuran)} (dari ${formatUkuran(ukuranAsli)}, '
          '-$selisih%) • ${formatTanggal(diubah)}';
    }
    return '${formatUkuran(ukuran)} • ${formatTanggal(diubah)}';
  }

  Future<void> _konfirmasiHapus(File berkas) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Berkas'),
        content: Text('Hapus ${namaBerkas(berkas.path)} dari penyimpanan?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (setuju != true || !mounted) return;
    await context.read<DokumentasiProvider>().hapusBerkasDariPath(berkas.path);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Berkas dihapus dari penyimpanan.')),
    );
    _segarkan();
  }

  Future<void> _buatBackupJson() async {
    final provider = context.read<DokumentasiProvider>();
    final backup = await provider.backupCatatanJson();
    if (!mounted) return;
    if (backup == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.pesanError ?? 'Gagal membuat backup JSON.'),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Backup dibuat: ${namaBerkas(backup.path)}')),
    );
    _segarkan();
  }

  Future<void> _tampilkanDialogRestore() async {
    final provider = context.read<DokumentasiProvider>();
    final daftarBackup = await provider.daftarBackupCatatan();
    if (!mounted) return;
    if (daftarBackup.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada berkas backup JSON.')),
      );
      return;
    }

    final terpilih = await showDialog<File>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pilih Backup untuk Dipulihkan'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: daftarBackup.length,
            itemBuilder: (context, index) {
              final backup = daftarBackup[index];
              return ListTile(
                leading: const Icon(Icons.restore),
                title: Text(namaBerkas(backup.path)),
                onTap: () => Navigator.pop(dialogContext, backup),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
        ],
      ),
    );

    if (terpilih == null || !mounted) return;
    final berhasil = await provider.pulihkanCatatanJson(terpilih.path);
    if (!mounted) return;
    final pesan = berhasil
        ? 'Catatan JSON dipulihkan dari ${namaBerkas(terpilih.path)}.'
        : (provider.pesanError ?? 'Gagal memulihkan catatan JSON.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
    _segarkan();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DokumentasiProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Berkas'),
        actions: [
          PopupMenuButton<UrutanBerkas>(
            tooltip: 'Urutkan berkas',
            icon: const Icon(Icons.sort),
            initialValue: _urutan,
            onSelected: (pilihan) {
              setState(() => _urutan = pilihan);
            },
            itemBuilder: (context) => UrutanBerkas.values.map((urutan) {
              return PopupMenuItem<UrutanBerkas>(
                value: urutan,
                child: Row(
                  children: [
                    Icon(
                      _urutan == urutan
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(urutan.label),
                  ],
                ),
              );
            }).toList(),
          ),
          PopupMenuButton<String>(
            tooltip: 'Backup & Restore JSON',
            icon: const Icon(Icons.backup),
            onSelected: (aksi) {
              if (aksi == 'backup') {
                _buatBackupJson();
              } else if (aksi == 'restore') {
                _tampilkanDialogRestore();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'backup',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.save),
                  title: Text('Backup Catatan JSON'),
                ),
              ),
              PopupMenuItem<String>(
                value: 'restore',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.restore),
                  title: Text('Pulihkan dari Backup'),
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Segarkan',
            onPressed: _segarkan,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: TextField(
              controller: _pencarianController,
              decoration: InputDecoration(
                hintText: 'Cari nama berkas...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _kataKunci.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _pencarianController.clear();
                          setState(() => _kataKunci = '');
                        },
                      )
                    : null,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (nilai) {
                setState(() => _kataKunci = nilai);
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<List<(File, int, DateTime)>>(
              future: _berkasFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Gagal membaca berkas: ${snapshot.error}'),
                  );
                }
                final semua = snapshot.data ?? [];
                if (semua.isEmpty) {
                  return const Center(
                    child: Text('Belum ada berkas di penyimpanan permanen.'),
                  );
                }
                final daftar = _saringDanUrutkan(semua);
                if (daftar.isEmpty) {
                  return Center(
                    child: Text(
                      'Tidak ada berkas yang cocok dengan "$_kataKunci".',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: daftar.length,
                  itemBuilder: (context, indeks) {
                    final (berkas, ukuran, diubah) = daftar[indeks];
                    final gambar = _berkasGambar(berkas.path);
                    final meta = gambar
                        ? _cariMetadata(provider, berkas.path)
                        : null;
                    return ListTile(
                      leading: gambar
                          ? Image.file(
                              berkas,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            )
                          : const Icon(Icons.description, size: 40),
                      title: Text(namaBerkas(berkas.path)),
                      subtitle: Text(_teksSubtitle(ukuran, diubah, meta)),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        tooltip: 'Hapus berkas',
                        onPressed: () => _konfirmasiHapus(berkas),
                      ),
                      onTap: gambar
                          ? () {
                              final foto = _cariMetadata(provider, berkas.path);
                              if (foto == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Metadata foto tidak ditemukan.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => DetailFotoScreen(
                                    foto: foto,
                                    pathFoto: foto.pathTampil,
                                  ),
                                ),
                              );
                            }
                          : null,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
