import 'package:flutter/material.dart';

class AkadSummaryModel {
  final int totalPinjamanAktif;
  final int totalTaksiranAktif;
  final int totalUjrahAktif;
  final int countAll;
  final int countAktif;
  final int countSelesai;

  const AkadSummaryModel({
    this.totalPinjamanAktif = 0,
    this.totalTaksiranAktif = 0,
    this.totalUjrahAktif = 0,
    this.countAll = 0,
    this.countAktif = 0,
    this.countSelesai = 0,
  });

  factory AkadSummaryModel.fromJson(Map<String, dynamic> json) {
    return AkadSummaryModel(
      totalPinjamanAktif: _parseInt(json['total_pinjaman_aktif']),
      totalTaksiranAktif: _parseInt(json['total_taksiran_aktif']),
      totalUjrahAktif: _parseInt(json['total_ujrah_aktif']),
      countAll: _parseInt(json['count_all']),
      countAktif: _parseInt(json['count_aktif']),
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
  final String tglAkadLabel;
  final String jatuhTempoLabel;
  final String lokasiPenyimpanan;
  final String status;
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
    required this.tglAkadLabel,
    required this.jatuhTempoLabel,
    required this.lokasiPenyimpanan,
    required this.status,
    required this.statusLabel,
    this.keterangan,
  });

  bool get isAktif => status.toLowerCase() == 'aktif';

  IconData get iconData {
    final kat = kategoriBarang.toLowerCase();
    if (kat.contains('emas') || kat.contains('logam') || kat.contains('perhiasan')) {
      return Icons.diamond_outlined;
    }
    if (kat.contains('kendaraan') || kat.contains('bpkb') || kat.contains('motor') || kat.contains('mobil')) {
      return Icons.two_wheeler_outlined;
    }
    if (kat.contains('elektronik') || kat.contains('laptop') || kat.contains('gadget') || kat.contains('hp')) {
      return Icons.laptop_mac_outlined;
    }
    return Icons.verified_user_outlined;
  }

  Color get colorTheme {
    if (!isAktif) return const Color(0xFF64748B);
    final kat = kategoriBarang.toLowerCase();
    if (kat.contains('emas') || kat.contains('logam')) {
      return const Color(0xFFD97706);
    }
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
      tglAkadLabel: (json['tgl_akad_label'] ?? json['tgl_akad'] ?? '-').toString(),
      jatuhTempoLabel: (json['jatuh_tempo_label'] ?? json['tgl_jatuh_tempo'] ?? '-').toString(),
      lokasiPenyimpanan: (json['lokasi_penyimpanan'] ?? '-').toString(),
      status: rawStatus,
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
