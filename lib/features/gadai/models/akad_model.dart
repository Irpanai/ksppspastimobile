import 'package:flutter/material.dart';

class AkadSummaryModel {
  final int totalPinjamanAktif;
  final int totalTaksiranAktif;
  final int totalUjrahAktif;
  final int countAll;
  final int countAktif;
  final int countLelang;
  final int countFixLelang;
  final int countSelesai;

  const AkadSummaryModel({
    this.totalPinjamanAktif = 0,
    this.totalTaksiranAktif = 0,
    this.totalUjrahAktif = 0,
    this.countAll = 0,
    this.countAktif = 0,
    this.countLelang = 0,
    this.countFixLelang = 0,
    this.countSelesai = 0,
  });

  factory AkadSummaryModel.fromJson(Map<String, dynamic> json) {
    return AkadSummaryModel(
      totalPinjamanAktif: _parseInt(json['total_pinjaman_aktif']),
      totalTaksiranAktif: _parseInt(json['total_taksiran_aktif']),
      totalUjrahAktif: _parseInt(json['total_ujrah_aktif']),
      countAll: _parseInt(json['count_all']),
      countAktif: _parseInt(json['count_aktif']),
      countLelang: _parseInt(json['count_lelang']),
      countFixLelang: _parseInt(json['count_fix_lelang']),
      countSelesai: _parseInt(json['count_selesai']),
    );
  }

  static int _parseInt(dynamic val) {
    if (val == null) return 0;
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val.toString()) ?? 0;
  }
}

class AkadModel {
  final int id;
  final String? externalId;
  final String noAkad;
  final String jenisAkad;
  final String namaBarang;
  final String kategoriBarang;
  final int nilaiTaksiran;
  final int uangPinjaman;
  final int ujrahBulanan;
  final int biayaPerpanjangan;
  final int nominalPelunasan;
  final String tglAkadLabel;
  final DateTime? tglJatuhTempo;
  final String jatuhTempoLabel;
  final String lokasiPenyimpanan;
  final String status;
  final String statusKategori;
  final String statusLabel;
  final String? keterangan;

  const AkadModel({
    required this.id,
    this.externalId,
    required this.noAkad,
    required this.jenisAkad,
    required this.namaBarang,
    required this.kategoriBarang,
    required this.nilaiTaksiran,
    required this.uangPinjaman,
    required this.ujrahBulanan,
    this.biayaPerpanjangan = 0,
    this.nominalPelunasan = 0,
    required this.tglAkadLabel,
    this.tglJatuhTempo,
    required this.jatuhTempoLabel,
    required this.lokasiPenyimpanan,
    required this.status,
    this.statusKategori = 'aktif',
    required this.statusLabel,
    this.keterangan,
  });

  bool get isAktif => statusKategori == 'aktif' || statusKategori == 'lelang';

  IconData get iconData {
    final kat = kategoriBarang.toLowerCase();
    if (kat.contains('android') ||
        kat.contains('hp') ||
        kat.contains('tablet') ||
        kat.contains('iphone')) {
      return Icons.smartphone_outlined;
    }
    if (kat.contains('laptop')) {
      return Icons.laptop_mac_outlined;
    }
    if (kat.contains('kamera')) {
      return Icons.camera_alt_outlined;
    }
    if (kat.contains('mobil')) {
      return Icons.directions_car_outlined;
    }
    if (kat.contains('sepeda listrik')) {
      return Icons.electric_bike_outlined;
    }
    if (kat.contains('kendaraan') || kat.contains('motor') || kat.contains('bpkb')) {
      return Icons.two_wheeler_outlined;
    }
    if (kat.contains('projector') || kat.contains('proyektor')) {
      return Icons.videocam_outlined;
    }
    if (RegExp(r'\bps\b').hasMatch(kat) || kat.contains('playstation')) {
      return Icons.sports_esports_outlined;
    }
    if (kat.contains('smartwatch')) {
      return Icons.watch_outlined;
    }
    if (kat.contains('speaker')) {
      return Icons.speaker_outlined;
    }
    if (RegExp(r'\btv\b').hasMatch(kat) || kat.contains('televisi')) {
      return Icons.tv_outlined;
    }
    return Icons.category_outlined;
  }

  Color get colorTheme {
    if (!isAktif) return const Color(0xFF64748B);
    return const Color(0xFF047857);
  }

  factory AkadModel.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'aktif').toString().toLowerCase();
    return AkadModel(
      id: AkadSummaryModel._parseInt(json['id']),
      externalId: json['external_id']?.toString(),
      noAkad: (json['no_akad'] ?? '-').toString(),
      jenisAkad: (json['jenis_akad'] ?? 'Rahn').toString(),
      namaBarang: (json['nama_barang'] ?? 'Barang Jaminan').toString(),
      kategoriBarang: (json['kategori_barang'] ?? 'Barang Jaminan').toString(),
      nilaiTaksiran: AkadSummaryModel._parseInt(json['nilai_taksiran']),
      uangPinjaman: AkadSummaryModel._parseInt(json['uang_pinjaman']),
      ujrahBulanan: AkadSummaryModel._parseInt(json['ujrah_bulanan']),
      biayaPerpanjangan: json['biaya_perpanjangan'] != null
          ? AkadSummaryModel._parseInt(json['biaya_perpanjangan'])
          : AkadSummaryModel._parseInt(json['ujrah_bulanan']),
      nominalPelunasan: json['nominal_pelunasan'] != null
          ? AkadSummaryModel._parseInt(json['nominal_pelunasan'])
          : AkadSummaryModel._parseInt(json['uang_pinjaman']),
      tglAkadLabel: (json['tgl_akad_label'] ?? json['tgl_akad'] ?? '-').toString(),
      tglJatuhTempo: json['tgl_jatuh_tempo'] != null
          ? DateTime.tryParse(json['tgl_jatuh_tempo'].toString())
          : null,
      jatuhTempoLabel: (json['jatuh_tempo_label'] ?? json['tgl_jatuh_tempo'] ?? '-').toString(),
      lokasiPenyimpanan: (json['lokasi_penyimpanan'] ?? '-').toString(),
      status: rawStatus,
      statusKategori: (json['status_kategori'] ?? (rawStatus == 'aktif' ? 'aktif' : 'selesai')).toString().toLowerCase(),
      statusLabel: (json['status_label'] ?? (rawStatus == 'aktif' ? 'Aktif' : 'Selesai')).toString(),
      keterangan: json['keterangan']?.toString(),
    );
  }
}

class AkadListResponse {
  final AkadSummaryModel summary;
  final List<AkadModel> items;
  final bool syncConfigured;

  const AkadListResponse({
    required this.summary,
    required this.items,
    this.syncConfigured = false,
  });

  factory AkadListResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>?) ?? [];
    return AkadListResponse(
      summary: json['summary'] is Map<String, dynamic>
          ? AkadSummaryModel.fromJson(json['summary'] as Map<String, dynamic>)
          : const AkadSummaryModel(),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(AkadModel.fromJson)
          .toList(),
      syncConfigured: json['sync_configured'] == true,
    );
  }
}
