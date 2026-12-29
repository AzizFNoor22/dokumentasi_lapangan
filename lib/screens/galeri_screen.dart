import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';
import '../widgets/empty_state.dart';
import '../widgets/foto_card.dart';
import 'daftar_berkas_screen.dart';
import 'detail_foto_screen.dart';
import 'kamera_preview_screen.dart';

/// Pilihan pengurutan daftar foto pada galeri.
enum UrutanFoto {
  terbaru('Terbaru'),
  terlama('Terlama'),
  judulAZ('Judul A–Z'),
  judulZA('Judul Z–A');

  const UrutanFoto(this.label);
  final String label;
}

/// Layar utama: galeri foto dokumentasi lapangan.
class GaleriScreen extends StatefulWidget {
  const GaleriScreen({super.key});

  @override
  State<GaleriScreen> createState() => _GaleriScreenState();
}

class _GaleriScreenState extends State<GaleriScreen> {
  final Set<String> _idTerpilih = {};
  final TextEditingController _pencarianController = TextEditingController();
  String _kataKunci = '';
  UrutanFoto _urutan = UrutanFoto.terbaru;

  bool get _modeSeleksi => _idTerpilih.isNotEmpty;

  @override
  void dispose() {
    _pencarianController.dispose();
    super.dispose();
  }

  List<FotoDokumentasi> _filterDanUrutkan(List<FotoDokumentasi> daftarAsli) {
    final kataKunciKecil = _kataKunci.trim().toLowerCase();
    final salinan = daftarAsli.where((foto) {
      if (kataKunciKecil.isEmpty) return true;
      return foto.judul.toLowerCase().contains(kataKunciKecil);
    }).toList();

    salinan.sort((a, b) {
      switch (_urutan) {
        case UrutanFoto.terbaru:
          return b.waktuAmbil.compareTo(a.waktuAmbil);
        case UrutanFoto.terlama:
          return a.waktuAmbil.compareTo(b.waktuAmbil);
        case UrutanFoto.judulAZ:
          return a.judul.toLowerCase().compareTo(b.judul.toLowerCase());
        case UrutanFoto.judulZA:
          return b.judul.toLowerCase().compareTo(a.judul.toLowerCase());
      }
    });

    return salinan;
  }

  void _alihSeleksi(String id) {
    setState(() {
      if (_idTerpilih.contains(id)) {
        _idTerpilih.remove(id);
      } else {
        _idTerpilih.add(id);
      }
    });
  }

  void _batalSeleksi() {
    setState(() {
      _idTerpilih.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DokumentasiProvider>();
    final sedangMemuat = provider.sedangMemuat;

    // Bersihkan ID terpilih yang mungkin sudah dihapus dari provider.
    final idAktif = provider.daftarFoto.map((foto) => foto.id).toSet();
    _idTerpilih.removeWhere((id) => !idAktif.contains(id));

    return Scaffold(
      appBar: _modeSeleksi
          ? _bangunAppBarSeleksi(provider)
          : AppBar(
              title: const Text('Dokumentasi Lapangan'),
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  icon: const Icon(Icons.folder_open),
                  tooltip: 'Daftar Berkas',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const DaftarBerkasScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
      body: Consumer<DokumentasiProvider>(
        builder: (context, provider, child) {
          if (provider.kosong) return const EmptyState();

          final daftarTampil = _filterDanUrutkan(provider.daftarFoto);
          return Column(
            children: [
              _bangunBarPencarianDanUrutan(),
              Expanded(
                child: daftarTampil.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Tidak ada foto dengan judul "$_kataKunci"',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 0.85,
                            ),
                        itemCount: daftarTampil.length,
                        itemBuilder: (context, indeks) {
                          final foto = daftarTampil[indeks];
                          return _itemGaleri(context, provider, foto);
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: _modeSeleksi
          ? null
          : FloatingActionButton(
              onPressed: sedangMemuat
                  ? null
                  : () => _tampilkanPilihanSumber(context),
              tooltip: 'Tambah foto',
              child: sedangMemuat
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.add_a_photo),
            ),
    );
  }

  PreferredSizeWidget _bangunAppBarSeleksi(DokumentasiProvider provider) {
    final fotoTunggal = _idTerpilih.length == 1
        ? provider.daftarFoto
              .where((foto) => foto.id == _idTerpilih.first)
              .firstOrNull
        : null;

    return AppBar(
      leading: IconButton(
        onPressed: _batalSeleksi,
        tooltip: 'Batal pilih',
        icon: const Icon(Icons.close),
      ),
      title: Text('${_idTerpilih.length} terpilih'),
      backgroundColor: Colors.deepPurple,
      foregroundColor: Colors.white,
      actions: [
        if (fotoTunggal != null)
          IconButton(
            onPressed: () => _dialogUbahJudul(context, fotoTunggal),
            tooltip: 'Ubah Judul',
            icon: const Icon(Icons.edit),
          ),
        IconButton(
          onPressed: () => _konfirmasiHapusBanyak(context, provider),
          tooltip: 'Hapus terpilih',
          icon: const Icon(Icons.delete),
        ),
      ],
    );
  }

  Widget _bangunBarPencarianDanUrutan() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _pencarianController,
              decoration: InputDecoration(
                hintText: 'Cari judul foto...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _kataKunci.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _pencarianController.clear();
                          setState(() => _kataKunci = '');
                        },
                        tooltip: 'Hapus pencarian',
                        icon: const Icon(Icons.clear),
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
          const SizedBox(width: 4),
          PopupMenuButton<UrutanFoto>(
            tooltip: 'Urutkan foto',
            icon: const Icon(Icons.sort),
            initialValue: _urutan,
            onSelected: (pilihan) {
              setState(() => _urutan = pilihan);
            },
            itemBuilder: (context) => UrutanFoto.values.map((urutan) {
              return PopupMenuItem<UrutanFoto>(
                value: urutan,
                child: Row(
                  children: [
                    Icon(
                      _urutan == urutan
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: Colors.deepPurple,
                    ),
                    const SizedBox(width: 8),
                    Text(urutan.label),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _itemGaleri(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    final terpilih = _idTerpilih.contains(foto.id);
    final kartu = FotoCard(
      foto: foto,
      terpilih: terpilih,
      modeSeleksi: _modeSeleksi,
      onTap: () {
        if (_modeSeleksi) {
          _alihSeleksi(foto.id);
        } else {
          _bukaDetail(context, foto);
        }
      },
      onLongPress: () {
        if (_modeSeleksi) {
          _alihSeleksi(foto.id);
        } else {
          setState(() => _idTerpilih.add(foto.id));
          _tampilkanOpsi(context, provider, foto);
        }
      },
    );

    if (_modeSeleksi) {
      return kartu;
    }

    return Dismissible(
      key: ValueKey(foto.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) => _konfirmasiHapus(context, foto),
      onDismissed: (_) {
        provider.hapusFoto(foto.id);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Foto "${foto.judul}" dihapus')));
      },
      child: kartu,
    );
  }

  void _bukaDetail(BuildContext context, FotoDokumentasi foto) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailFotoScreen(foto: foto, pathFoto: foto.pathTampil),
      ),
    );
  }

  Future<void> _dialogUbahJudul(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final controller = TextEditingController(text: foto.judul);
    String? pesanError;

    final judulBaru = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Ubah Judul Foto'),
              content: TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Judul foto',
                  hintText: 'Masukkan judul baru',
                  errorText: pesanError,
                ),
                onChanged: (_) {
                  if (pesanError != null) {
                    setDialogState(() => pesanError = null);
                  }
                },
                onSubmitted: (_) {
                  final hasil = controller.text.trim();
                  if (hasil.isEmpty) {
                    setDialogState(() => pesanError = 'Judul tidak boleh kosong');
                    return;
                  }
                  Navigator.of(dialogContext).pop(hasil);
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Batal'),
                ),
                TextButton(
                  onPressed: () {
                    final hasil = controller.text.trim();
                    if (hasil.isEmpty) {
                      setDialogState(
                        () => pesanError = 'Judul tidak boleh kosong',
                      );
                      return;
                    }
                    Navigator.of(dialogContext).pop(hasil);
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (judulBaru != null && context.mounted) {
      context.read<DokumentasiProvider>().ubahJudul(foto.id, judulBaru);
      _batalSeleksi();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Judul diubah ke "$judulBaru"')));
    }
  }

  Future<bool> _konfirmasiHapus(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto'),
        content: Text('Hapus foto "${foto.judul}" dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return hasil ?? false;
  }

  Future<void> _konfirmasiHapusBanyak(
    BuildContext context,
    DokumentasiProvider provider,
  ) async {
    final jumlah = _idTerpilih.length;
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto Terpilih'),
        content: Text('Hapus $jumlah foto terpilih dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if ((yakin ?? false) && mounted) {
      final ids = Set<String>.from(_idTerpilih);
      provider.hapusBanyak(ids);
      _batalSeleksi();
      ScaffoldMessenger.of(
        this.context,
      ).showSnackBar(SnackBar(content: Text('$jumlah foto dihapus')));
    }
  }

  void _tampilkanOpsi(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Ubah Judul'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _dialogUbahJudul(context, foto);
              },
            ),
            ListTile(
              leading: const Icon(Icons.visibility),
              title: const Text('Lihat Detail'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _batalSeleksi();
                _bukaDetail(context, foto);
              },
            ),
            ListTile(
              leading: const Icon(Icons.check_box_outlined),
              title: const Text('Pilih Foto Lain'),
              onTap: () {
                Navigator.of(sheetContext).pop();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Hapus Foto'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final yakin = await _konfirmasiHapus(context, foto);
                if (yakin) {
                  provider.hapusFoto(foto.id);
                  _batalSeleksi();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _tampilkanPilihanSumber(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera),
              title: const Text('Pratinjau Kamera Langsung'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const KameraPreviewScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _tambahFoto(
    BuildContext context, {
    required bool dariKamera,
  }) async {
    final status = dariKamera
        ? await mintaIzinKamera()
        : await mintaIzinGaleri();
    if (!context.mounted) return;
    if (status == StatusIzin.ditolak) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Izin ditolak. Aktifkan izin untuk melanjutkan.'),
        ),
      );
      return;
    }
    if (status == StatusIzin.ditolakPermanen) {
      await _tampilkanDialogPengaturan(context);
      return;
    }
    final provider = context.read<DokumentasiProvider>();
    final berhasil = await provider.ambilDanSimpanFoto(dariKamera: dariKamera);
    if (!context.mounted) return;
    final pesan = berhasil
        ? 'Foto tersimpan permanen.'
        : (provider.pesanError ?? 'Pengambilan foto dibatalkan.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Future<void> _tampilkanDialogPengaturan(BuildContext context) async {
    final buka = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Izin Diperlukan'),
        content: const Text(
          'Izin kamera/galeri ditolak permanen. '
          'Aktifkan izin melalui Pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
    if (buka ?? false) await bukaPengaturanAplikasi();
  }
}
