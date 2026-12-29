import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/foto_dokumentasi.dart';
import '../services/kamera_service.dart';
import '../services/penyimpanan_service.dart';

class DokumentasiProvider extends ChangeNotifier {
  DokumentasiProvider({
    KameraService? kameraService,
    PenyimpananService? penyimpananService,
  }) : _kameraService = kameraService ?? KameraService(),
       _penyimpananService = penyimpananService ?? PenyimpananService();

  final KameraService _kameraService;
  final PenyimpananService _penyimpananService;

  final List<FotoDokumentasi> _daftarFoto = [];
  bool _isLoading = false;
  String? _pesanError;

  List<FotoDokumentasi> get daftarFoto => List.unmodifiable(_daftarFoto);
  bool get isLoading => _isLoading;
  bool get sedangMemuat => _isLoading;
  bool get kosong => _daftarFoto.isEmpty;
  String? get pesanError => _pesanError;

  void bersihkanError() {
    _pesanError = null;
    notifyListeners();
  }

  /// Mengambil foto (kamera/galeri) lalu menyimpannya permanen.
  Future<bool> ambilDanSimpanFoto({
    required bool dariKamera,
    String judul = '',
    String keterangan = '',
  }) async {
    final pathCache = dariKamera
        ? await _kameraService.ambilDariKamera()
        : await _kameraService.pilihDariGaleri();
    if (pathCache == null) return false; // pengguna membatalkan
    return tambahFotoDariCache(
      pathCache,
      judul: judul,
      keterangan: keterangan,
    );
  }

  /// Kompatibilitas dengan layar galeri Pertemuan 10.
  Future<bool> tambahDariKamera() => ambilDanSimpanFoto(dariKamera: true);

  /// Kompatibilitas dengan layar galeri Pertemuan 10.
  Future<bool> tambahDariGaleri() => ambilDanSimpanFoto(dariKamera: false);

  /// Mengompres dan menyalin foto dari cache ke permanen serta mencatat metadata.
  Future<bool> tambahFotoDariCache(
    String pathCache, {
    String judul = '',
    String keterangan = '',
  }) async {
    _isLoading = true;
    _pesanError = null;
    notifyListeners();
    try {
      final sekarang = DateTime.now();
      final id = sekarang.millisecondsSinceEpoch.toString();
      final berkasAsli = File(pathCache);
      final ukuranAsli = await berkasAsli.exists()
          ? await berkasAsli.length()
          : null;

      final pathKompres = await _penyimpananService.kompresFoto(pathCache, id);
      final pathPermanen = await _penyimpananService.salinKePermanen(
        pathKompres,
        id,
      );
      final ukuranTersimpan = await File(pathPermanen).length();

      final foto = FotoDokumentasi(
        id: id,
        pathFoto: pathCache,
        pathPermanen: pathPermanen,
        judul: judul.isEmpty ? 'Dokumentasi $id' : judul,
        keterangan: keterangan,
        waktuAmbil: sekarang,
        ukuranAsli: ukuranAsli,
        ukuranTersimpan: ukuranTersimpan,
      );
      _daftarFoto.insert(0, foto);
      await _penyimpananService.simpanCatatanJson(_daftarFoto);
      return true;
    } catch (e) {
      _pesanError = 'Gagal menyimpan foto: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Menambahkan objek [FotoDokumentasi] secara langsung ke galeri.
  void tambahFoto(FotoDokumentasi foto) {
    _daftarFoto.insert(0, foto);
    notifyListeners();
  }

  /// Memuat ulang daftar foto dari catatan JSON penyimpanan.
  Future<void> muatDariPenyimpanan() async {
    _isLoading = true;
    notifyListeners();
    try {
      final tersimpan = await _penyimpananService.bacaCatatanJson();
      _daftarFoto.clear();
      for (final foto in tersimpan) {
        final path = foto.pathPermanen;
        if (path != null && await File(path).exists()) {
          _daftarFoto.add(foto);
        }
      }
      _daftarFoto.sort((a, b) => b.waktuAmbil.compareTo(a.waktuAmbil));
    } catch (e) {
      _pesanError = 'Gagal memuat data tersimpan: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<File>> daftarBerkas() => _penyimpananService.daftarBerkas();

  /// Menghapus foto beserta berkas permanen dan catatan JSON-nya.
  Future<void> hapusFoto(String id) async {
    final indeks = _daftarFoto.indexWhere((f) => f.id == id);
    if (indeks < 0) return;
    final foto = _daftarFoto[indeks];
    try {
      if (foto.pathPermanen != null) {
        await _penyimpananService.hapusBerkas(foto.pathPermanen!);
      }
      _daftarFoto.removeAt(indeks);
      await _penyimpananService.simpanCatatanJson(_daftarFoto);
    } catch (e) {
      _pesanError = 'Gagal menghapus foto: $e';
    }
    notifyListeners();
  }

  /// Menghapus beberapa foto sekaligus beserta berkas dan catatan JSON-nya.
  Future<void> hapusBanyak(Set<String> ids) async {
    if (ids.isEmpty) return;
    try {
      final akanDihapus = _daftarFoto
          .where((foto) => ids.contains(foto.id))
          .toList();
      for (final foto in akanDihapus) {
        if (foto.pathPermanen != null) {
          await _penyimpananService.hapusBerkas(foto.pathPermanen!);
        }
      }
      _daftarFoto.removeWhere((foto) => ids.contains(foto.id));
      await _penyimpananService.simpanCatatanJson(_daftarFoto);
    } catch (e) {
      _pesanError = 'Gagal menghapus foto: $e';
    }
    notifyListeners();
  }

  /// Menghapus berkas dari DaftarBerkasScreen berdasarkan path.
  Future<void> hapusBerkasDariPath(String path) async {
    final cocok = _daftarFoto.where((f) => f.pathPermanen == path);
    if (cocok.isNotEmpty) {
      await hapusFoto(cocok.first.id);
      return;
    }
    await _penyimpananService.hapusBerkas(path);
    notifyListeners();
  }

  Future<void> perbaruiKeterangan(String id, String keterangan) async {
    final indeks = _daftarFoto.indexWhere((f) => f.id == id);
    if (indeks < 0) return;
    _daftarFoto[indeks] = _daftarFoto[indeks].copyWith(keterangan: keterangan);
    await _penyimpananService.simpanCatatanJson(_daftarFoto);
    notifyListeners();
  }

  /// Mengganti judul foto dengan [id] tertentu dan memperbarui catatan JSON.
  Future<void> ubahJudul(String id, String judulBaru) async {
    final indeks = _daftarFoto.indexWhere((foto) => foto.id == id);
    if (indeks == -1) return;
    _daftarFoto[indeks] = _daftarFoto[indeks].copyWith(judul: judulBaru);
    await _penyimpananService.simpanCatatanJson(_daftarFoto);
    notifyListeners();
  }

  /// Mengekspor satu foto permanen ke galeri publik (Latihan 1).
  Future<bool> eksporFotoKeGaleri(FotoDokumentasi foto) async {
    final pathPermanen = foto.pathPermanen;
    if (pathPermanen == null) {
      _pesanError = 'Foto belum tersimpan di penyimpanan permanen.';
      notifyListeners();
      return false;
    }
    try {
      _pesanError = null;
      await _penyimpananService.eksporKeGaleri(pathPermanen);
      return true;
    } catch (e) {
      _pesanError = 'Gagal mengekspor foto ke galeri: $e';
      notifyListeners();
      return false;
    }
  }

  /// Membuat backup catatan JSON bertanggal (L 5).
  Future<File?> backupCatatanJson() async {
    try {
      _pesanError = null;
      return await _penyimpananService.backupCatatanJson();
    } catch (e) {
      _pesanError = 'Gagal membuat backup: $e';
      notifyListeners();
      return null;
    }
  }

  /// Mendaftar berkas backup catatan JSON yang tersedia (L 5).
  Future<List<File>> daftarBackupCatatan() =>
      _penyimpananService.daftarBackupCatatan();

  /// Memulihkan catatan JSON dari berkas backup lalu memuat ulang data (L 5).
  Future<bool> pulihkanCatatanJson(String pathBackup) async {
    try {
      _pesanError = null;
      await _penyimpananService.pulihkanCatatanJson(pathBackup);
      await muatDariPenyimpanan();
      return true;
    } catch (e) {
      _pesanError = 'Gagal memulihkan catatan: $e';
      notifyListeners();
      return false;
    }
  }
}
