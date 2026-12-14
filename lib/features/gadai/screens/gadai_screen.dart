import 'package:flutter/material.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/premium_header.dart';
import '../models/akad_model.dart';
import '../services/akad_service.dart';
import '../widgets/gadai_transaction_card.dart';

class GadaiScreen extends StatefulWidget {
  final bool? showBackButton;

  const GadaiScreen({
    super.key,
    this.showBackButton,
  });

  @override
  State<GadaiScreen> createState() => _GadaiScreenState();
}

class _GadaiScreenState extends State<GadaiScreen> {
  final AkadService _akadService = AkadService();
  int _selectedFilterIndex = 0; // 0: Semua, 1: Aktif, 2: Selesai

  bool _isLoading = true;
  String? _errorMessage;
  AkadSummaryModel _summary = const AkadSummaryModel();
  List<AkadModel> _allAkads = [];

  @override
  void initState() {
    super.initState();
    _loadAkads();
  }

  Future<void> _loadAkads({bool refresh = false}) async {
    if (!refresh) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final result = await _akadService.getAkads(refresh: refresh);
      if (!mounted) return;
      setState(() {
        _summary = result.summary;
        _allAkads = result.items;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  List<AkadModel> get _filteredTransactions {
    if (_selectedFilterIndex == 1) {
      return _allAkads.where((t) => t.isAktif).toList();
    } else if (_selectedFilterIndex == 2) {
      return _allAkads.where((t) => !t.isAktif).toList();
    }
    return _allAkads;
  }

  void _showAkadInfoModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.verified_user_rounded, color: Color(0xFF047857), size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prinsip Gadai Syariah (Rahn)',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                      // Text(
                      //   'Sesuai Fatwa DSN-MUI No. 25/DSN-MUI/III/2002',
                      //   style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      // ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
                  // '1. Akad Qardh\nPinjaman yang diberikan kepada anggota berdasarkan prinsip tolong-menolong. Anggota berkewajiban mengembalikan dana pinjaman sebesar pokok yang diterima sesuai jangka waktu dan kesepakatan bersama. KSPPS PASTI tidak mengenakan bunga maupun tambahan yang disyaratkan atas pinjaman.',
              '1.  Akad Qardh\nPinjaman yang diberikan kepada anggota berdasarkan prinsip tolong-menolong. Anggota berkewajiban mengembalikan dana pinjaman sebesar pokok yang diterima sesuai jangka waktu dan kesepakatan bersama. KSPPS PASTI tidak mengenakan bunga maupun tambahan yang disyaratkan atas pinjaman.\n\n2. Akad Ijarah (Biaya Pemeliharaan)\nKSPPS PASTI tidak mengenakan bunga. Biaya yang timbul hanyalah biaya jasa penyimpanan, keamanan, dan asuransi pemeliharaan barang berdasarkan taksiran barang, bukan berdasar jumlah pinjaman.',
              // '1. Akad Rahn (Jaminan)\nBarang yang Anda jaminkan (Marhun) tetap menjadi milik sah nasabah. Koperasi memegang fisik barang semata-mata sebagai jaminan atas pinjaman (Marhun Bih).\n\n2. Akad Ijarah (Biaya Pemeliharaan)\nKSPPS PASTI tidak mengenakan bunga (bebas riba). Biaya yang timbul hanyalah biaya jasa penyimpanan, keamanan, dan asuransi pemeliharaan barang berdasarkan taksiran barang, bukan berdasar jumlah pinjaman.\n\n3. Perlindungan & Asuransi Marhun\nBarang jaminan Anda disimpan di ruang khazanah brankas tahan api serta dilindungi asuransi syariah penuh.',
              style: TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: const Text('Saya Mengerti', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetailModal(AkadModel item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: item.colorTheme.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(item.iconData, size: 28, color: item.colorTheme),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.namaBarang,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                      Text(
                        'No. Akad: ${item.noAkad}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  _buildDetailRow('Kategori Barang', item.kategoriBarang),
                  _buildDetailDivider(),
                  _buildDetailRow('Tanggal Akad', item.tglAkadLabel),
                  _buildDetailDivider(),
                  _buildDetailRow('Uang Pinjaman', AppCurrency.format(item.uangPinjaman), isHighlight: true),
                  _buildDetailDivider(),
                  _buildDetailRow('Jatuh Tempo', item.jatuhTempoLabel),
                  _buildDetailDivider(),
                  _buildDetailRow('Lokasi Penyimpanan', item.lokasiPenyimpanan),
                ],
              ),
            ),
            if (item.isAktif) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estimasi Pembayaran',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                    ),
                    const SizedBox(height: 8),
                    _buildDetailRow('Perpanjangan', AppCurrency.format(item.biayaPerpanjangan)),
                    const Divider(height: 8, thickness: 0.8, color: Color(0xFFDCFCE7)),
                    _buildDetailRow('Pelunasan', AppCurrency.format(item.nominalPelunasan), isHighlight: true),
                    const SizedBox(height: 8),
                    const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.store_mall_directory_outlined, size: 14, color: Color(0xFF15803D)),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Pembayaran perpanjangan & pelunasan dilakukan langsung di kantor cabang.',
                            style: TextStyle(fontSize: 11, color: Color(0xFF15803D), height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showBayarModal(AkadModel item, {required bool isPelunasan}) {
    final loanFormatted = AppCurrency.format(item.uangPinjaman);
    final ujrahFormatted = '${AppCurrency.format(item.ujrahBulanan)} / bln';
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              isPelunasan ? 'Konfirmasi Tebus & Pelunasan' : 'Konfirmasi Bayar Ujrah',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
            const SizedBox(height: 8),
            Text(
              isPelunasan
                  ? 'Anda akan melunasi pokok pinjaman $loanFormatted untuk mengambil kembali ${item.namaBarang}.'
                  : 'Pembayaran biaya pemeliharaan & penyimpanan ($ujrahFormatted) untuk memperpanjang masa gadai selama 30 hari.',
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF047857), size: 22),
                  const SizedBox(width: 10),
                  const Text('Metode Pembayaran: ', style: TextStyle(fontSize: 12.5, color: Color(0xFF065F46))),
                  const Spacer(),
                  const Text('Saldo Simpanan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  AppDialog.showSuccess(
                    context,
                    title: isPelunasan ? 'Pengajuan Tebus Diproses' : 'Pembayaran Ujrah Berhasil',
                    message: isPelunasan
                        ? 'Pengajuan tebus ${item.namaBarang} berhasil diproses!'
                        : 'Pembayaran ujrah ${item.namaBarang} berhasil!',
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: Text(
                  isPelunasan ? 'Proses Pelunasan' : 'Bayar Sekarang',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAjukanRahnModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Ajukan Rahn / Gadai Syariah',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              const SizedBox(height: 6),
              const Text(
                'Dapatkan dana cepat dan berkah dengan menitipkan barang jaminan berharga Anda.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 20),
              _buildCategorySelect(),
              const SizedBox(height: 16),
              const Text(
                'Nama & Deskripsi Barang Jaminan',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 6),
              TextField(
                decoration: InputDecoration(
                  hintText: 'Contoh: Iphone 16',
                  hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Perkiraan Nilai / Kebutuhan Dana (Rp)',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 6),
              TextField(
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: 'Rp 5.000.000',
                  hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    AppDialog.showSuccess(
                      context,
                      title: 'Pengajuan Gadai Diterima',
                      message: 'Pengajuan Gadai Rahn diterima! Petugas penaksir kami akan segera menghubungi Anda.',
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text('Kirim Pengajuan Gadai', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySelect() {
    return Row(
      children: [
        // _buildCatItem(Icons.diamond_outlined, 'Emas / Logam', true),
        // const SizedBox(width: 8),
        _buildCatItem(Icons.two_wheeler_outlined, 'BPKB Kendaraan', false),
        const SizedBox(width: 8),
        _buildCatItem(Icons.laptop_mac_outlined, 'Elektronik', false),
      ],
    );
  }

  Widget _buildCatItem(IconData icon, String label, bool isSelected) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFECFDF5) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 22, color: isSelected ? const Color(0xFF047857) : const Color(0xFF64748B)),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? const Color(0xFF047857) : const Color(0xFF475569),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isHighlight ? FontWeight.bold : FontWeight.w600,
                color: isHighlight ? const Color(0xFF047857) : const Color(0xFF1E293B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailDivider() {
    return const Divider(height: 8, thickness: 0.8, color: Color(0xFFF1F5F9));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // Premium Header with syariah branding & info icon
          PremiumHeader(
            title: 'Gadai Syariah (Rahn)',
            showBackButton: widget.showBackButton,
            actions: [
              IconButton(
                icon: const Icon(Icons.info_outline_rounded, color: Colors.white, size: 22),
                tooltip: 'Informasi Akad Syariah',
                onPressed: _showAkadInfoModal,
              ),
            ],
          ),

          // Main Scrollable Area
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadAkads(refresh: true),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 110),
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),

                  // 1. Hero Portfolio Card (Lush Gradient & Syariah Badges)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            primaryColor,
                            theme.colorScheme.secondary,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: primaryColor.withValues(alpha: 0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Background Watermark Icon
                          Positioned(
                            right: -10,
                            bottom: -15,
                            child: Icon(
                              Icons.handshake_rounded,
                              size: 130,
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top Tag: Syariah Compliance
                              // Row(
                              //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              //   children: [
                              //     // Container(
                              //     //   padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              //     //   decoration: BoxDecoration(
                              //     //     color: Colors.white.withValues(alpha: 0.2),
                              //     //     borderRadius: BorderRadius.circular(20),
                              //     //   ),
                              //     //   child: const Row(
                              //     //     mainAxisSize: MainAxisSize.min,
                              //     //     children: [
                              //     //       Icon(Icons.verified_rounded, size: 14, color: Colors.white),
                              //     //       SizedBox(width: 5),
                              //     //       Text(
                              //     //         'Fatwa DSN-MUI Bebas Riba',
                              //     //         style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              //     //       ),
                              //     //     ],
                              //     //   ),
                              //     // ),
                              //     // Container(
                              //     //   padding: const EdgeInsets.all(8),
                              //     //   decoration: BoxDecoration(
                              //     //     color: Colors.white.withValues(alpha: 0.15),
                              //     //     shape: BoxShape.circle,
                              //     //   ),
                              //     //   child: const Icon(Icons.shield_outlined, color: Colors.white, size: 18),
                              //     // ),
                              //   ],
                              // ),
                              const SizedBox(height: 18),

                              // Title & Big Value
                              const Text(
                                'Total Pinjaman Rahn Aktif (Marhun Bih)',
                                style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppCurrency.format(_summary.totalPinjamanAktif),
                                style: const TextStyle(
                                  fontSize: 27,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 18),

                              // Secondary Metrics in Pill (3 Status: Aktif, Lelang, Fix Lelang)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Akad Aktif',
                                            style: TextStyle(color: Colors.white70, fontSize: 11),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${_summary.countAktif} Barang',
                                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(width: 1, height: 26, color: Colors.white24),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          const Text(
                                            'Lelang',
                                            style: TextStyle(color: Colors.white70, fontSize: 11),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${_summary.countLelang} Barang',
                                            style: const TextStyle(color: Color(0xFFFDE047), fontSize: 13, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(width: 1, height: 26, color: Colors.white24),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          const Text(
                                            'Fix Lelang',
                                            style: TextStyle(color: Colors.white70, fontSize: 11),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${_summary.countFixLelang} Barang',
                                            style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 13, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 2. Quick Action Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        _buildQuickActionBtn(
                          icon: Icons.add_circle_outline_rounded,
                          label: 'Ajukan Rahn',
                          color: primaryColor,
                          onTap: _showAjukanRahnModal,
                        ),
                        const SizedBox(width: 10),
                        _buildQuickActionBtn(
                          icon: Icons.calculate_outlined,
                          label: 'Simulasi Nilai',
                          color: const Color(0xFFD97706),
                          onTap: () {
                            _showAjukanRahnModal();
                          },
                        ),
                        const SizedBox(width: 10),
                        _buildQuickActionBtn(
                          icon: Icons.menu_book_rounded,
                          label: 'Fatwa Akad',
                          color: const Color(0xFF0284C7),
                          onTap: _showAkadInfoModal,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 3. Filter Segmented Tabs
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDF2F7),
                        borderRadius: BorderRadius.circular(21),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          _buildFilterTab(0, 'Semua (${_summary.countAll})'),
                          _buildFilterTab(1, 'Aktif (${_summary.countAktif + _summary.countLelang})'),
                          _buildFilterTab(2, 'Selesai (${_summary.countSelesai})'),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 4. List of Transactions
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _selectedFilterIndex == 0
                                  ? 'Semua Transaksi Rahn'
                                  : (_selectedFilterIndex == 1 ? 'Daftar Rahn Aktif' : 'Riwayat Telah Ditebus'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              '${_filteredTransactions.length} Barang',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_isLoading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 36),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_errorMessage != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFFECDD3)),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.cloud_off_rounded, size: 36, color: Color(0xFFE11D48)),
                                const SizedBox(height: 10),
                                Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  onPressed: () => _loadAkads(),
                                  icon: const Icon(Icons.refresh_rounded, size: 18),
                                  label: const Text('Coba Lagi'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_filteredTransactions.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.receipt_long_outlined, size: 40, color: Colors.grey.shade400),
                                const SizedBox(height: 10),
                                const Text(
                                  'Belum ada data akad',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Data akad Rahn Anda dari sistem utama akan tampil di sini setelah tersinkronisasi.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          )
                        else
                          ..._filteredTransactions.map((trx) {
                            return GadaiTransactionCard(
                              noAkad: trx.noAkad,
                              itemName: trx.namaBarang,
                              category: trx.kategoriBarang,
                              taksiran: AppCurrency.format(trx.nilaiTaksiran),
                              loanAmount: AppCurrency.format(trx.uangPinjaman),
                              ujrah: '${AppCurrency.format(trx.ujrahBulanan)} / bln',
                              dueDate: trx.jatuhTempoLabel,
                              status: trx.statusLabel,
                              iconData: trx.iconData,
                              colorTheme: trx.colorTheme,
                              onTapDetail: () => _showDetailModal(trx),
                              onTapPay: () => _showBayarModal(trx, isPelunasan: false),
                            );
                          }),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 5. Syariah Security Guarantee Card
                  // Padding(
                  //   padding: const EdgeInsets.symmetric(horizontal: 20),
                  //   child: Container(
                  //     padding: const EdgeInsets.all(16),
                  //     decoration: BoxDecoration(
                  //       color: Colors.white,
                  //       borderRadius: BorderRadius.circular(16),
                  //       border: Border.all(color: const Color(0xFFE2E8F0)),
                  //       boxShadow: [
                  //         BoxShadow(
                  //           color: Colors.black.withValues(alpha: 0.02),
                  //           blurRadius: 8,
                  //           offset: const Offset(0, 2),
                  //         ),
                  //       ],
                  //     ),
                  //     child: Row(
                  //       children: [
                  //         Container(
                  //           padding: const EdgeInsets.all(10),
                  //           decoration: BoxDecoration(
                  //             color: const Color(0xFFECFDF5),
                  //             borderRadius: BorderRadius.circular(12),
                  //           ),
                  //           child: const Icon(Icons.lock_outline_rounded, color: Color(0xFF047857), size: 22),
                  //         ),
                  //         const SizedBox(width: 14),
                  //         // const Expanded(
                  //         //   child: Column(
                  //         //     crossAxisAlignment: CrossAxisAlignment.start,
                  //         //     children: [
                  //         //       Text(
                  //         //         'Amanah & Terlindungi Asuransi',
                  //         //         style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                  //         //       ),
                  //         //       SizedBox(height: 2),
                  //         //       Text(
                  //         //         'Barang jaminan Anda tersimpan di brankas berstandar perbankan syariah dengan asuransi penuh.',
                  //         //         style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.35),
                  //         //       ),
                  //         //     ],
                  //         //   ),
                  //         // ),
                  //       ],
                  //     ),
                  //   ),
                  // ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTab(int index, String title) {
    final isSelected = _selectedFilterIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilterIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              color: isSelected ? Theme.of(context).colorScheme.primary : const Color(0xFF64748B),
            ),
          ),
        ),
      ),
    );
  }
}