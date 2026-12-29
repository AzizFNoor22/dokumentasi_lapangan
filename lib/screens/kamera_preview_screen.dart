import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';

/// Halaman pratinjau kamera langsung menggunakan package `camera`.
class KameraPreviewScreen extends StatefulWidget {
  const KameraPreviewScreen({super.key});

  @override
  State<KameraPreviewScreen> createState() => _KameraPreviewScreenState();
}

class _KameraPreviewScreenState extends State<KameraPreviewScreen> {
  CameraController? _controller;
  bool _sedangMemuat = true;
  bool _sedangMemotret = false;
  bool _izinDitolakPermanen = false;
  String? _pesanError;

  @override
  void initState() {
    super.initState();
    _inisialisasiKamera();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _inisialisasiKamera() async {
    setState(() {
      _sedangMemuat = true;
      _izinDitolakPermanen = false;
      _pesanError = null;
    });

    final statusIzin = await mintaIzinKamera();
    if (!mounted) return;

    if (statusIzin == StatusIzin.ditolak) {
      setState(() {
        _sedangMemuat = false;
        _pesanError =
            'Izin kamera ditolak. Berikan izin kamera agar pratinjau langsung dapat digunakan.';
      });
      return;
    }

    if (statusIzin == StatusIzin.ditolakPermanen) {
      setState(() {
        _sedangMemuat = false;
        _izinDitolakPermanen = true;
        _pesanError =
            'Izin kamera ditolak permanen. Aktifkan izin kamera melalui Pengaturan aplikasi.';
      });
      return;
    }

    try {
      final daftarKamera = await availableCameras();
      if (!mounted) return;

      if (daftarKamera.isEmpty) {
        setState(() {
          _sedangMemuat = false;
          _pesanError = 'Tidak ada kamera yang tersedia pada perangkat ini.';
        });
        return;
      }

      final kameraBelakang = daftarKamera.firstWhere(
        (kamera) => kamera.lensDirection == CameraLensDirection.back,
        orElse: () => daftarKamera.first,
      );

      final controllerBaru = CameraController(
        kameraBelakang,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await controllerBaru.initialize();
      if (!mounted) {
        await controllerBaru.dispose();
        return;
      }

      await _controller?.dispose();
      setState(() {
        _controller = controllerBaru;
        _sedangMemuat = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      final adalahErrorIzin = e.code.toLowerCase().contains('accessdenied');
      setState(() {
        _sedangMemuat = false;
        _izinDitolakPermanen = adalahErrorIzin;
        _pesanError = adalahErrorIzin
            ? 'Akses kamera ditolak. Aktifkan izin kamera melalui Pengaturan aplikasi.'
            : 'Gagal membuka kamera: ${e.description ?? e.code}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sedangMemuat = false;
        _pesanError = 'Terjadi kesalahan saat memuat kamera: $e';
      });
    }
  }

  Future<void> _ambilFoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _sedangMemotret) {
      return;
    }

    setState(() => _sedangMemotret = true);
    try {
      final XFile hasil = await controller.takePicture();
      if (!mounted) return;
      final provider = context.read<DokumentasiProvider>();
      final berhasil = await provider.tambahFotoDariCache(hasil.path);
      if (!mounted) return;
      final pesan = berhasil
          ? 'Foto tersimpan permanen.'
          : (provider.pesanError ?? 'Gagal menyimpan foto.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
      if (berhasil) Navigator.of(context).pop();
    } on CameraException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: ${e.description ?? e.code}'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sedangMemotret = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pratinjau Kamera'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      backgroundColor: Colors.black,
      body: _bangunKonten(),
    );
  }

  Widget _bangunKonten() {
    if (_sedangMemuat) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text(
              'Menyiapkan kamera...',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
      );
    }

    if (_pesanError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                size: 72,
                color: Colors.white70,
              ),
              const SizedBox(height: 16),
              Text(
                _pesanError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              const SizedBox(height: 24),
              if (_izinDitolakPermanen)
                ElevatedButton.icon(
                  onPressed: bukaPengaturanAplikasi,
                  icon: const Icon(Icons.settings),
                  label: const Text('Buka Pengaturan'),
                )
              else
                ElevatedButton.icon(
                  onPressed: _inisialisasiKamera,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba Lagi'),
                ),
            ],
          ),
        ),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: Text(
          'Kamera tidak siap digunakan.',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Center(child: CameraPreview(controller)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 32,
          child: Center(
            child: FloatingActionButton.large(
              onPressed: _sedangMemotret ? null : _ambilFoto,
              tooltip: 'Ambil foto',
              backgroundColor: Colors.white,
              foregroundColor: Colors.deepPurple,
              child: _sedangMemotret
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.camera_alt, size: 36),
            ),
          ),
        ),
      ],
    );
  }
}
