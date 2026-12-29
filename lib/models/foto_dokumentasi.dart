/// Model data untuk satu foto dokumentasi lapangan.
///
/// [pathFoto] menyimpan path asal dari kamera/galeri (cache), sedangkan
/// [pathPermanen] menyimpan path hasil salinan di direktori dokumen aplikasi.
class FotoDokumentasi {
  final String id;
  final String pathFoto;
  final String? pathPermanen;
  final String judul;
  final String keterangan;
  final DateTime waktuAmbil;
  final int? ukuranAsli;
  final int? ukuranTersimpan;

  const FotoDokumentasi({
    required this.id,
    required this.pathFoto,
    this.pathPermanen,
    required this.judul,
    this.keterangan = '',
    required this.waktuAmbil,
    this.ukuranAsli,
    this.ukuranTersimpan,
  });

  /// Path yang ditampilkan UI: utamakan berkas permanen.
  String get pathTampil => pathPermanen ?? pathFoto;

  /// Membuat [FotoDokumentasi] baru dari path hasil tangkapan.
  ///
  /// [id] dibuat dari timestamp dan [judul] awal dibuat dari tanggal/waktu saat ini.
  factory FotoDokumentasi.dariPath(
    String pathFoto, {
    String? pathPermanen,
    String keterangan = '',
  }) {
    final sekarang = DateTime.now();
    return FotoDokumentasi(
      id: sekarang.millisecondsSinceEpoch.toString(),
      pathFoto: pathFoto,
      pathPermanen: pathPermanen,
      judul: 'Foto ${_formatTanggal(sekarang)}',
      keterangan: keterangan,
      waktuAmbil: sekarang,
    );
  }

  static String _formatTanggal(DateTime waktu) {
    String dua(int nilai) => nilai.toString().padLeft(2, '0');
    return '${dua(waktu.day)}-${dua(waktu.month)}-${waktu.year} '
        '${dua(waktu.hour)}:${dua(waktu.minute)}';
  }

  FotoDokumentasi copyWith({
    String? pathPermanen,
    String? judul,
    String? keterangan,
    int? ukuranAsli,
    int? ukuranTersimpan,
  }) {
    return FotoDokumentasi(
      id: id,
      pathFoto: pathFoto,
      pathPermanen: pathPermanen ?? this.pathPermanen,
      judul: judul ?? this.judul,
      keterangan: keterangan ?? this.keterangan,
      waktuAmbil: waktuAmbil,
      ukuranAsli: ukuranAsli ?? this.ukuranAsli,
      ukuranTersimpan: ukuranTersimpan ?? this.ukuranTersimpan,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'pathFoto': pathFoto,
    'pathPermanen': pathPermanen,
    'judul': judul,
    'keterangan': keterangan,
    'waktuAmbil': waktuAmbil.toIso8601String(),
    if (ukuranAsli != null) 'ukuranAsli': ukuranAsli,
    if (ukuranTersimpan != null) 'ukuranTersimpan': ukuranTersimpan,
  };

  factory FotoDokumentasi.fromJson(Map<String, dynamic> json) {
    return FotoDokumentasi(
      id: json['id'] as String,
      pathFoto: json['pathFoto'] as String,
      pathPermanen: json['pathPermanen'] as String?,
      judul: json['judul'] as String,
      keterangan: (json['keterangan'] as String?) ?? '',
      waktuAmbil: DateTime.parse(json['waktuAmbil'] as String),
      ukuranAsli: json['ukuranAsli'] as int?,
      ukuranTersimpan: json['ukuranTersimpan'] as int?,
    );
  }
}
