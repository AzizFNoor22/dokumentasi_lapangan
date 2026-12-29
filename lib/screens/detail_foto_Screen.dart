import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/format_ukuran.dart';
import '../utils/izin_perangkat.dart';

/// Layar detail satu foto dokumentasi.
class DetailFotoScreen extends StatefulWidget {
  const DetailFotoScreen({
    super.key,
    required this.foto,
    required this.pathFoto,
  });
  final FotoDokumentasi foto;
  final String pathFoto;
  @override
  State<DetailFotoScreen> createState() => _DetailFotoScreenState();
}

class _DetailFotoScreenState extends State<DetailFotoScreen> {
  final TransformationController _controller = TransformationController();
  bool _sudahDiperbesar = false;
  bool _tampilkanWatermark = true;
  bool _sedangEkspor = false;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _alihZoom() {
    setState(() {
      _sudahDiperbesar = !_sudahDiperbesar;
      _controller.value = _sudahDiperbesar
          ? Matrix4.identity().scaled(2.5)
          : Matrix4.identity();
    });
  }

  void _alihWatermark() {
    setState(() {
      _tampilkanWatermark = !_tampilkanWatermark;
    });
  }

  Future<void> _eksporKeGaleri(FotoDokumentasi foto) async {
    if (_sedangEkspor) return;
    setState(() => _sedangEkspor = true);
    try {
      final status = await mintaIzinGaleri();
      if (!mounted) return;
      if (status == StatusIzin.ditolak) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Izin foto ditolak. Berikan izin media untuk mengekspor foto.',
            ),
          ),
        );
        return;
      }
      if (status == StatusIzin.ditolakPermanen) {
        final buka = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Izin Diperlukan'),
            content: const Text(
              'Izin media/foto ditolak permanen. Aktifkan izin melalui '
              'Pengaturan aplikasi untuk mengekspor foto ke galeri publik.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Nanti'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Buka Pengaturan'),
              ),
            ],
          ),
        );
        if (buka ?? false) await bukaPengaturanAplikasi();
        return;
      }

      final provider = context.read<DokumentasiProvider>();
      final berhasil = await provider.eksporFotoKeGaleri(foto);
      if (!mounted) return;
      final pesan = berhasil
          ? 'Foto berhasil diekspor ke galeri publik.'
          : (provider.pesanError ?? 'Gagal mengekspor foto ke galeri.');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(pesan)));
    } finally {
      if (mounted) {
        setState(() => _sedangEkspor = false);
      }
    }
  }

  String _formatWaktu(DateTime waktu) {
    String dua(int nilai) => nilai.toString().padLeft(2, '0');
    return '${dua(waktu.day)}-${dua(waktu.month)}-${waktu.year} '
        '${dua(waktu.hour)}:${dua(waktu.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final daftarFoto = context.watch<DokumentasiProvider>().daftarFoto;
    final foto = daftarFoto.firstWhere(
      (item) => item.id == widget.foto.id,
      orElse: () => widget.foto,
    );
    final pathFoto = widget.pathFoto;
    return Scaffold(
      appBar: AppBar(
        title: Text(foto.judul),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _sedangEkspor ? null : () => _eksporKeGaleri(foto),
            tooltip: 'Ekspor ke Galeri Publik',
            icon: _sedangEkspor
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_alt),
          ),
          IconButton(
            onPressed: _alihWatermark,
            tooltip: _tampilkanWatermark
                ? 'Sembunyikan watermark'
                : 'Tampilkan watermark',
            icon: Icon(
              _tampilkanWatermark
                  ? Icons.branding_watermark
                  : Icons.branding_watermark_outlined,
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onDoubleTap: _alihZoom,
                  child: InteractiveViewer(
                    transformationController: _controller,
                    minScale: 1,
                    maxScale: 4,
                    child: Image.file(
                      File(pathFoto),
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Text('Berkas foto tidak ditemukan di penyimpanan.'),
                        );
                      },
                    ),
                  ),
                ),
                if (_tampilkanWatermark)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        color: Colors.black54,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              foto.judul,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatWaktu(foto.waktuAmbil),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (foto.keterangan.isNotEmpty) ...[
                  Text(foto.keterangan),
                  const SizedBox(height: 4),
                ],
                Text(
                  foto.judul,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text('Diambil: ${formatTanggal(foto.waktuAmbil)}'),
                if (foto.ukuranAsli != null &&
                    foto.ukuranTersimpan != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Ukuran: ${formatUkuran(foto.ukuranTersimpan!)} '
                    '(sebelum kompres: ${formatUkuran(foto.ukuranAsli!)})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Path: $pathFoto',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
