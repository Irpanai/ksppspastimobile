import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../home/providers/dashboard_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../savings/models/penarikan_model.dart';
import '../../savings/services/savings_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/pin_verification_dialog.dart';
import '../../../../shared/widgets/premium_header.dart';
import '../../main_nav/screens/main_nav_screen.dart';

class TarikSimpananScreen extends StatefulWidget {
  final String? initialSumber;

  const TarikSimpananScreen({
    super.key,
    this.initialSumber,
  });

  @override
  State<TarikSimpananScreen> createState() => _TarikSimpananScreenState();
}

class _TarikSimpananScreenState extends State<TarikSimpananScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _savingsService = SavingsService();

  // Form Controllers
  final _amountController = TextEditingController();
  final _bankNameController = TextEditingController();

  final _accountNoController = TextEditingController();
  final _accountNameController = TextEditingController();
  final _noteController = TextEditingController();

  String get _finalBankName {
    return _bankNameController.text.trim();
  }

  bool get _isBsiBank {
    final lower = _finalBankName.toLowerCase();
    return lower.contains('bsi') || lower.contains('syariah indonesia');
  }

  int get _biayaTransfer => _isBsiBank ? 0 : 2500;
  int get _minWithdrawal => _isBsiBank ? 1000 : 5000;
  int get _netReceivedAmount {
    final amount = _parsedAmount;
    if (amount <= 0) return 0;
    return amount > _biayaTransfer ? amount - _biayaTransfer : 0;
  }

  String _selectedSumber = 'simpanan_sukarela';
  bool _isLoading = false;

  // Riwayat State
  List<PenarikanItemModel> _riwayatList = [];
  Map<String, PenarikanItemModel> _activePendingsByJenis = {};
  String get _currentJenisSimpanan => _selectedSumber == 'saldo_sijaka'
      ? 'bagihasil_sijaka'
      : (_selectedSumber == 'simpanan_karyawan' ? 'karyawan' : 'sukarela');
  String get _currentJenisLabel => _selectedSumber == 'saldo_sijaka'
      ? 'Bagi Hasil Sijaka'
      : (_selectedSumber == 'simpanan_karyawan' ? 'Simpanan Karyawan' : 'Simpanan Sukarela');
  PenarikanItemModel? get _activePendingPengajuan => _activePendingsByJenis[_currentJenisSimpanan];
  bool get _hasActivePending => _activePendingPengajuan != null;
  bool _isLoadingRiwayat = false;
  String? _riwayatError;
  String _filterStatus = 'Semua';
  DateTime? _filterStartDate;
  DateTime? _filterEndDate;

  final List<int> _presetNominals = [
    10000,
    25000,
    50000,
    100000,
    250000,
    500000,
  ];

  final List<String> _bankOptions = [
    'Bank Syariah Indonesia (BSI)',
    'Bank Central Asia (BCA)',
    'Bank Mandiri',
    'Bank Rakyat Indonesia (BRI)',
    'Bank Negara Indonesia (BNI)',
    'Bank Muamalat',
    'Bank Jateng',
    'Bank CIMB Niaga Syariah',
    'Bank Jago Syariah',
    'Permata Bank',
    'Bank Danamon',
  ];



  String _matchBankOption(String raw) {
    if (raw.trim().isEmpty) return 'Bank Syariah Indonesia (BSI)';

    final trimmed = raw.trim();
    final lower = trimmed.toLowerCase();

    for (final opt in _bankOptions) {
      if (opt.toLowerCase() == lower) return opt;
    }

    if (lower.contains('bsi') || lower.contains('syariah indonesia')) {
      return 'Bank Syariah Indonesia (BSI)';
    }
    if (lower.contains('bca') || lower.contains('central asia')) {
      return 'Bank Central Asia (BCA)';
    }
    if (lower.contains('mandiri')) {
      return 'Bank Mandiri';
    }
    if (lower.contains('bri') || lower.contains('rakyat indonesia')) {
      return 'Bank Rakyat Indonesia (BRI)';
    }
    if (lower.contains('bni') || lower.contains('negara indonesia')) {
      return 'Bank Negara Indonesia (BNI)';
    }
    if (lower.contains('muamalat')) {
      return 'Bank Muamalat';
    }
    if (lower.contains('jateng')) {
      return 'Bank Jateng';
    }
    if (lower.contains('cimb') || lower.contains('niaga')) {
      return 'Bank CIMB Niaga Syariah';
    }
    if (lower.contains('jago')) {
      return 'Bank Jago Syariah';
    }
    if (lower.contains('permata')) {
      return 'Permata Bank';
    }
    if (lower.contains('danamon')) {
      return 'Bank Danamon';
    }

    return trimmed;
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialSumber != null && widget.initialSumber!.isNotEmpty) {
      _selectedSumber = widget.initialSumber!;
    }
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {});
      if (_tabController.index == 1 && _riwayatList.isEmpty) {
        _fetchRiwayat();
      }
    });

    // Populate bank info directly from profile and load pending status
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchRiwayat();
      _syncBankInfoFromProfile();
    });
  }

  Future<void> _syncBankInfoFromProfile() async {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    var anggota = profileProvider.profileData?.anggota;
    var user = profileProvider.profileData?.user ?? authProvider.user;

    // Jika data rekening di profileData belum lengkap, fetch dari API profil
    if (anggota == null || anggota.namaBank == null || anggota.namaBank!.trim().isEmpty) {
      try {
        await profileProvider.fetchProfileDetail(refresh: true);
        if (mounted) {
          anggota = profileProvider.profileData?.anggota;
          user = profileProvider.profileData?.user ?? authProvider.user;
        }
      } catch (_) {}
    }

    // Fallback ke AuthProvider jika ada
    anggota ??= authProvider.user?.anggota;

    if (anggota != null && mounted) {
      final rawBank = anggota.namaBank?.trim() ?? '';
      final noRek = anggota.noRekening?.trim() ?? '';
      final atasNama = anggota.atasNamaRekening?.trim() ?? user?.name.trim() ?? '';

      if (rawBank.isNotEmpty) {
        _bankNameController.text = _matchBankOption(rawBank);
      } else if (_bankNameController.text.isEmpty) {
        _bankNameController.text = 'Bank Syariah Indonesia (BSI)';
      }

      if (noRek.isNotEmpty) {
        _accountNoController.text = noRek;
      }
      if (atasNama.isNotEmpty) {
        _accountNameController.text = atasNama;
      }

      setState(() {});
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _amountController.dispose();
    _bankNameController.dispose();
    _accountNoController.dispose();
    _accountNameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _parsedAmount {
    final clean = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(clean) ?? 0;
  }

  Future<void> _fetchRiwayat() async {
    setState(() {
      _isLoadingRiwayat = true;
      _riwayatError = null;
    });

    try {
      final result = await _savingsService.getRiwayatPenarikan();
      if (mounted) {
        setState(() {
          _riwayatList = result.items;
          final Map<String, PenarikanItemModel> pendingsByJenis = Map.from(result.activePendings);
          if (pendingsByJenis.isEmpty) {
            for (final it in _riwayatList) {
              if (it.isPending && !pendingsByJenis.containsKey(it.jenisSimpanan)) {
                pendingsByJenis[it.jenisSimpanan] = it;
              }
            }
            if (result.activePending != null &&
                !pendingsByJenis.containsKey(result.activePending!.jenisSimpanan)) {
              pendingsByJenis[result.activePending!.jenisSimpanan] = result.activePending!;
            }
          }
          _activePendingsByJenis = pendingsByJenis;
          _isLoadingRiwayat = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _riwayatError = e.toString();
          _isLoadingRiwayat = false;
        });
      }
    }
  }

  void _submitTarik() async {
    final amount = _parsedAmount;
    if (amount < _minWithdrawal) {
      AppDialog.showWarning(
        context,
        title: 'Nominal Penarikan',
        message: _isBsiBank
            ? 'Minimal penarikan saldo untuk Bank BSI adalah Rp 1.000.'
            : 'Minimal penarikan saldo untuk bank selain BSI adalah Rp 5.000 (dikenakan potongan transfer Rp 2.500).',
      );
      return;
    }

    // 1. Cek apakah ada pengajuan aktif yang masih pending untuk jenis simpanan terpilih
    if (_hasActivePending) {
      AppDialog.showWarning(
        context,
        title: 'Pengajuan $_currentJenisLabel Masih Berjalan',
        message: 'Anda masih memiliki pengajuan penarikan $_currentJenisLabel sebesar ${_activePendingPengajuan!.nominalFormat} yang sedang Menunggu Transfer. Mohon tunggu proses pencairan selesai sebelum mengajukan penarikan $_currentJenisLabel kembali.',
      );
      return;
    }

    final dashboard = context.read<DashboardProvider>().dashboardData?.ringkasanSaldo;
    final realBalance = _selectedSumber == 'saldo_sijaka'
        ? (dashboard?.saldoBagihasilSijaka ?? 0)
        : (_selectedSumber == 'simpanan_karyawan'
            ? (dashboard?.saldoKaryawan ?? 0)
            : (dashboard?.saldoSukarela ?? 0));

    final currentType = _currentJenisSimpanan;
    final pendingForSelected = _riwayatList
        .where((it) => it.isPending && it.jenisSimpanan == currentType)
        .fold<num>(0, (sum, it) => sum + it.nominal);

    final maxAvailable = realBalance > pendingForSelected ? realBalance - pendingForSelected : 0;

    if (amount > maxAvailable) {
      final String msg = pendingForSelected > 0
          ? 'Saldo tidak mencukupi. Saldo rekening: ${AppCurrency.format(realBalance)}, tertahan menunggu transfer: ${AppCurrency.format(pendingForSelected)}. Sisa bisa ditarik: ${AppCurrency.format(maxAvailable)}'
          : 'Saldo tidak mencukupi. Saldo tersedia: ${AppCurrency.format(realBalance)}';
      AppDialog.showWarning(
        context,
        title: 'Saldo Tidak Mencukupi',
        message: msg,
      );
      return;
    }

    final finalBank = _finalBankName;
    if (finalBank.isEmpty) {
      AppDialog.showWarning(
        context,
        title: 'Data Belum Lengkap',
        message: 'Silakan pilih atau masukkan nama bank tujuan.',
      );
      return;
    }

    if (_accountNoController.text.trim().isEmpty) {
      AppDialog.showWarning(
        context,
        title: 'Data Belum Lengkap',
        message: 'Nomor rekening bank tujuan wajib diisi.',
      );
      return;
    }

    if (_accountNameController.text.trim().isEmpty) {
      AppDialog.showWarning(
        context,
        title: 'Data Belum Lengkap',
        message: 'Nama pemilik rekening bank tujuan sesuai buku tabungan wajib diisi.',
      );
      return;
    }

    // Verifikasi PIN Transaksi 6 Digit
    final verifiedPin = await PinVerificationDialog.showForPin(
      context,
      title: 'Konfirmasi Penarikan',
      subtitle: _isBsiBank
          ? 'Masukkan 6 digit PIN untuk mengajukan penarikan dana ${AppCurrency.format(amount)}'
          : 'Masukkan 6 digit PIN untuk penarikan ${AppCurrency.format(amount)} (Potongan Non-BSI: Rp 2.500, Diterima: ${AppCurrency.format(_netReceivedAmount)})',
    );

    if (verifiedPin == null || verifiedPin.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      await _savingsService.ajukanPenarikan(
        nominal: amount,
        pin: verifiedPin,
        jenisSimpanan: _currentJenisSimpanan,
        namaBank: finalBank,
        noRekening: _accountNoController.text.trim(),
        atasNama: _accountNameController.text.trim(),
        catatanAnggota: _noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null,
      );

      // Refresh data dashboard & riwayat
      if (mounted) {
        context.read<DashboardProvider>().fetchDashboard();
        _fetchRiwayat();
      }

      setState(() => _isLoading = false);
      _showSuccessDialog();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppDialog.showError(
          context,
          title: 'Pengajuan Gagal',
          message: e.message,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppDialog.showError(
          context,
          title: 'Pengajuan Gagal',
          message: 'Terjadi kendala saat mengajukan penarikan: ${e.toString()}',
        );
      }
    }
  }

  void _showSuccessDialog() {
    final infoPotongan = !_isBsiBank 
        ? ' (Dikenakan potongan transfer non-BSI Rp 2.500, estimasi dana diterima ${AppCurrency.format(_netReceivedAmount)})' 
        : ' (Bebas biaya transfer BSI)';
    AppDialog.showSuccess(
      context,
      title: 'Pengajuan Berhasil Dikirim',
      message:
          'Permohonan penarikan dana ${AppCurrency.format(_parsedAmount)}$infoPotongan berhasil diajukan. Dana akan ditransfer ke rekening $_finalBankName (${_accountNoController.text}) Anda.',
      buttonText: 'Selesai',
      secondaryButtonText: 'Lihat Riwayat',
      barrierDismissible: false,
      onSecondaryPressed: () {
        if (!mounted) return;
        _amountController.clear();
        _noteController.clear();
        _tabController.animateTo(1);
        _fetchRiwayat();
      },
      onConfirm: () {
        if (mounted) Navigator.pop(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>().dashboardData?.ringkasanSaldo;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          PremiumHeader(
            title: 'Penarikan Simpanan',
            showBackButton: true,
            onBackPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const MainNavScreen()),
                  (route) => false,
                );
              }
            },
            actions: _tabController.index == 1
                ? [
                    IconButton(
                      icon: Icon(
                        Icons.filter_list_rounded,
                        color: _filterStatus != 'Semua' ? Colors.amber : Colors.white,
                        size: 20,
                      ),
                      onPressed: () => _showFilterModal(context),
                    ),
                  ]
                : null,
          ),

          // Tabs (Segmented Control Style)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2)),
                  ],
                ),
                labelColor: const Color(0xFF0E7955),
                unselectedLabelColor: const Color(0xFF64748B),
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                tabs: const [
                  Tab(text: 'Pengajuan Baru'),
                  Tab(text: 'Riwayat Penarikan'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: Form Pengajuan
                _buildFormTab(dashboard),

                // TAB 2: Riwayat Pengajuan
                _buildRiwayatTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormTab(dynamic dashboard) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_hasActivePending) ...[
                  _buildPendingWarningCard(),
                  const SizedBox(height: 16),
                ],
                _buildBalanceBanner(dashboard),
                const SizedBox(height: 20),

                _buildSumberDanaSelector(),
                const SizedBox(height: 16),

                // Input Nominal
                const Text('Nominal Penarikan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFCBD5E1), width: 1),
                  ),
                  child: Row(
                    children: [
                      const Text('Rp', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _amountController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            CurrencyInputFormatter(),
                            LengthLimitingTextInputFormatter(14),
                          ],
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          decoration: const InputDecoration(
                            hintText: '0',
                            hintStyle: TextStyle(color: Color(0xFF94A3B8)),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      if (_amountController.text.isNotEmpty)
                        InkWell(
                          onTap: () {
                            _amountController.clear();
                            setState(() {});
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle),
                            child: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 16),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _isBsiBank ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded,
                      size: 14,
                      color: _isBsiBank ? const Color(0xFF0E7955) : const Color(0xFFD97706),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _isBsiBank
                            ? 'Bebas biaya transfer untuk Bank BSI (Minimal Rp 1.000)'
                            : 'Dikenakan potongan transfer Rp 2.500 untuk bank selain BSI (Minimal Rp 5.000)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _isBsiBank ? const Color(0xFF0E7955) : const Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Pilihan Cepat
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _presetNominals.map((nom) {
                    final isSelected = _parsedAmount == nom;
                    return InkWell(
                      onTap: () {
                        _amountController.text = AppCurrency.format(nom).replaceAll('Rp ', '');
                        setState(() {});
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0xFF0E7955) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isSelected ? const Color(0xFF0E7955) : const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          AppCurrency.format(nom),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            color: isSelected ? Colors.white : const Color(0xFF334155),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                if (_parsedAmount > 0) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Nominal Ditarik', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            Text(AppCurrency.format(_parsedAmount), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _isBsiBank ? 'Biaya Transfer Bank (BSI)' : 'Potongan Transfer (Non-BSI)',
                              style: TextStyle(fontSize: 12, color: _isBsiBank ? const Color(0xFF0E7955) : const Color(0xFFD97706)),
                            ),
                            Text(
                              _isBsiBank ? 'Gratis (Rp 0)' : '-Rp 2.500',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _isBsiBank ? const Color(0xFF0E7955) : const Color(0xFFD97706),
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Estimasi Dana Diterima', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                            Text(
                              AppCurrency.format(_netReceivedAmount),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF0E7955)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),

                // Metode Transfer Bank
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('REKENING TUJUAN PENCAIRAN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.sync_rounded, size: 12, color: Color(0xFF0E7955)),
                          SizedBox(width: 4),
                          Text('Tersinkron Anggota', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF0E7955))),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 3)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(color: Color(0xFFECFDF5), shape: BoxShape.circle),
                            child: const Icon(Icons.account_balance_rounded, color: Color(0xFF0E7955), size: 20),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Transfer Bank', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E293B))),
                                Text('Data rekening diambil dari data keanggotaan Anda', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 14),

                      // Bank Dropdown / Text
                      const Text('Nama Bank Tujuan *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                      const SizedBox(height: 6),
                      DropdownMenu<String>(
                        controller: _bankNameController,
                        enableSearch: true,
                        enableFilter: true,
                        expandedInsets: EdgeInsets.zero,
                        hintText: 'Ketik atau pilih bank...',
                        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        inputDecorationTheme: InputDecorationTheme(
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF0E7955), width: 1.5)),
                        ),
                        menuStyle: MenuStyle(
                          backgroundColor: WidgetStateProperty.all(Colors.white),
                          elevation: WidgetStateProperty.all(4),
                          shape: WidgetStateProperty.all(
                            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        dropdownMenuEntries: _bankOptions.map((bank) {
                          return DropdownMenuEntry<String>(
                            value: bank,
                            label: bank,
                            style: MenuItemButton.styleFrom(
                              textStyle: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            ),
                          );
                        }).toList(),
                        onSelected: (val) {
                          if (val != null) {
                            setState(() {
                              _bankNameController.text = val;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),

                      // No Rekening
                      const Text('Nomor Rekening Tujuan *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _accountNoController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                        decoration: InputDecoration(
                          hintText: 'Contoh: 1234567890',
                          hintStyle: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 13,
                            fontWeight: FontWeight.normal,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary)),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Nama Pemilik
                      const Text('Nama Pemilik Rekening (Atas Nama) *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _accountNameController,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                        decoration: InputDecoration(
                          hintText: 'Nama lengkap sesuai buku tabungan',
                          hintStyle: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 13,
                            fontWeight: FontWeight.normal,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary)),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Catatan
                      const Text('Catatan Tambahan (Opsional)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _noteController,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                        decoration: InputDecoration(
                          hintText: 'Catatan tambahan (opsional)',
                          hintStyle: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 13,
                            fontWeight: FontWeight.normal,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),

        // Bottom Bar
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -4)),
              ],
            ),
            child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Total Penarikan', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    const SizedBox(height: 2),
                    Text(
                      AppCurrency.format(_parsedAmount),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1E293B)),
                    ),
                    if (!_isBsiBank && _parsedAmount > 0)
                      Text(
                        'Diterima: ${AppCurrency.format(_netReceivedAmount)}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFD97706)),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isLoading || _parsedAmount < _minWithdrawal || _hasActivePending ? null : _submitTarik,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _hasActivePending ? const Color(0xFF94A3B8) : const Color(0xFF0E7955),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(
                          _hasActivePending ? 'Menunggu Transfer' : 'Ajukan Sekarang',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
      ],
    );
  }

  void _showFilterModal(BuildContext context) {
    String tempStatus = _filterStatus;
    DateTime? tempStart = _filterStartDate;
    DateTime? tempEnd = _filterEndDate;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(32),
              ),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Filter Riwayat',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                      if (tempStatus != 'Semua' || tempStart != null)
                        TextButton(
                          onPressed: () {
                            setModalState(() {
                              tempStatus = 'Semua';
                              tempStart = null;
                              tempEnd = null;
                            });
                          },
                          child: const Text('Reset', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Pilih Status Pengajuan',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['Semua', 'Menunggu', 'Berhasil', 'Ditolak'].map((status) {
                      final isSelected = tempStatus == status;
                      return FilterChip(
                        label: Text(status),
                        selected: isSelected,
                        onSelected: (_) {
                          setModalState(() => tempStatus = status);
                        },
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected ? Colors.white : const Color(0xFF475569),
                        ),
                        backgroundColor: const Color(0xFFF1F5F9),
                        selectedColor: const Color(0xFF0E7955),
                        checkmarkColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide.none),
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Rentang Tanggal Pengajuan',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                      ),
                      if (tempStart != null || tempEnd != null)
                        InkWell(
                          onTap: () => setModalState(() {
                            tempStart = null;
                            tempEnd = null;
                          }),
                          child: const Text('Hapus', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildQuickDateChip('Hari Ini', () {
                          setModalState(() {
                            final now = DateTime.now();
                            tempStart = now;
                            tempEnd = now;
                          });
                        }),
                        _buildQuickDateChip('7 Hari Terakhir', () {
                          setModalState(() {
                            final now = DateTime.now();
                            tempStart = now.subtract(const Duration(days: 7));
                            tempEnd = now;
                          });
                        }),
                        _buildQuickDateChip('Bulan Ini', () {
                          setModalState(() {
                            final now = DateTime.now();
                            tempStart = DateTime(now.year, now.month, 1);
                            // Set end to the last day of the current month
                            tempEnd = DateTime(now.year, now.month + 1, 0);
                          });
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDatePickerField(
                          context: context,
                          label: 'Dari Tanggal',
                          selectedDate: tempStart,
                          onDateSelected: (date) {
                            setModalState(() {
                              tempStart = date;
                              if (tempEnd != null && tempEnd!.isBefore(date)) {
                                tempEnd = date;
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildDatePickerField(
                          context: context,
                          label: 'Sampai Tanggal',
                          selectedDate: tempEnd,
                          minDate: tempStart,
                          onDateSelected: (date) {
                            setModalState(() => tempEnd = date);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        setState(() {
                          _filterStatus = tempStatus;
                          _filterStartDate = tempStart;
                          _filterEndDate = tempEnd;
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0E7955),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text('Terapkan Filter', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickDateChip(String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
        ),
      ),
    );
  }

  Widget _buildDatePickerField({
    required BuildContext context,
    required String label,
    required DateTime? selectedDate,
    DateTime? minDate,
    required Function(DateTime) onDateSelected,
  }) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: selectedDate ?? minDate ?? DateTime.now(),
          firstDate: minDate ?? DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 365)),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: const ColorScheme.light(
                  primary: Color(0xFF0E7955),
                  onPrimary: Colors.white,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) {
          onDateSelected(picked);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 14, color: Color(0xFF0E7955)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    selectedDate != null ? DateFormat('d MMM yyyy', 'id_ID').format(selectedDate) : 'Pilih',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: selectedDate != null ? const Color(0xFF1E293B) : const Color(0xFF94A3B8),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRiwayatTab() {
    if (_isLoadingRiwayat) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0E7955)),
      );
    }

    if (_riwayatError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
              const SizedBox(height: 12),
              Text(_riwayatError!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontSize: 13)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _fetchRiwayat,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0E7955), foregroundColor: Colors.white),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_riwayatList.isEmpty) {
      return RefreshIndicator(
        onRefresh: _fetchRiwayat,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 48),
              Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              const Text('Belum Ada Pengajuan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E293B))),
              const SizedBox(height: 6),
              const Text(
                'Anda belum pernah membuat pengajuan penarikan dana simpanan.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final filteredList = _riwayatList.where((item) {
      if (_filterStatus != 'Semua') {
        if (_filterStatus == 'Menunggu' && !item.isPending) return false;
        if (_filterStatus == 'Berhasil' && !item.isApproved) return false;
        if (_filterStatus == 'Ditolak' && !item.isRejected) return false;
      }
      if (_filterStartDate != null && _filterEndDate != null) {
        try {
          final dt = DateTime.parse(item.tglPengajuan);
          final dateOnly = DateTime(dt.year, dt.month, dt.day);
          final startOnly = DateTime(_filterStartDate!.year, _filterStartDate!.month, _filterStartDate!.day);
          final endOnly = DateTime(_filterEndDate!.year, _filterEndDate!.month, _filterEndDate!.day);
          if (dateOnly.isBefore(startOnly) || dateOnly.isAfter(endOnly)) {
            return false;
          }
        } catch (_) {}
      }
      return true;
    }).toList();

    final bool hasAnyFilter = _filterStatus != 'Semua' || _filterStartDate != null;

    return RefreshIndicator(
      onRefresh: _fetchRiwayat,
      child: Column(
        children: [
          if (hasAnyFilter)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: Row(
                  children: [
                    const Icon(Icons.filter_alt_outlined, size: 16, color: Color(0xFF64748B)),
                    const SizedBox(width: 8),
                    const Text('Filter Aktif:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                    const SizedBox(width: 12),
                    if (_filterStatus != 'Semua') ...[
                      _buildRemovableChip(
                        label: _filterStatus,
                        onRemove: () => setState(() => _filterStatus = 'Semua'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (_filterStartDate != null && _filterEndDate != null) ...[
                      _buildRemovableChip(
                        label: '${DateFormat('d MMM', 'id_ID').format(_filterStartDate!)} - ${DateFormat('d MMM yyyy', 'id_ID').format(_filterEndDate!)}',
                        onRemove: () => setState(() {
                          _filterStartDate = null;
                          _filterEndDate = null;
                        }),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ),
          Expanded(
            child: filteredList.isEmpty
                ? SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 48),
                        Icon(Icons.search_off_rounded, size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        const Text('Data Tidak Ditemukan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E293B))),
                        const SizedBox(height: 6),
                        const Text('Tidak ada riwayat pengajuan yang sesuai dengan filter.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredList.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = filteredList[index];

                      Color badgeBg = const Color(0xFFFFFBEB);
                      Color badgeText = const Color(0xFFD97706);
                      Color badgeBorder = const Color(0xFFFDE68A);

                      if (item.isApproved) {
                        badgeBg = const Color(0xFFECFDF5);
                        badgeText = const Color(0xFF059669);
                        badgeBorder = const Color(0xFFA7F3D0);
                      } else if (item.isRejected) {
                        badgeBg = const Color(0xFFFEF2F2);
                        badgeText = const Color(0xFFDC2626);
                        badgeBorder = const Color(0xFFFECACA);
                      }

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(item.kodeTransaksi, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: badgeBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: badgeBorder),
                                  ),
                                  child: Text(
                                    item.statusLabel,
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: badgeText),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Simpanan ${item.jenisSimpanan.toUpperCase()}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.nominalFormat,
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                      ),
                                      if (item.biayaAdmin > 0) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'Potongan: -${item.biayaAdminFormat} (Transfer: ${item.nominalTransferFormat})',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFD97706)),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(item.namaBank.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                                    const SizedBox(height: 2),
                                    Text(item.noRekening, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontFamily: 'monospace')),
                                  ],
                                ),
                              ],
                            ),
                            if (item.catatanFinance != null && item.catatanFinance!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: item.isRejected ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Catatan: ${item.catatanFinance}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: item.isRejected ? const Color(0xFF991B1B) : const Color(0xFF166534),
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                            const SizedBox(height: 8),
                            Text(
                              'Diajukan: ${item.tglPengajuan}',
                              style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemovableChip({required String label, required VoidCallback onRemove}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF64748B)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingWarningCard() {
    final pending = _activePendingPengajuan!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD97706).withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: const Color(0xFFD97706).withValues(alpha: 0.1), blurRadius: 4, offset: const Offset(0, 2)),
                  ],
                ),
                child: const Icon(Icons.hourglass_top_rounded, color: Color(0xFFD97706), size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Penarikan $_currentJenisLabel Diproses',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF92400E)),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Menunggu proses transfer',
                      style: TextStyle(fontSize: 11, color: Color(0xFFB45309), fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Anda memiliki permohonan penarikan $_currentJenisLabel aktif sebesar ${pending.nominalFormat} (Kode: ${pending.kodeTransaksi}). Dana sedang dalam antrean transfer. Anda masih dapat mengajukan penarikan untuk jenis simpanan lainnya.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF78350F), height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: () => _tabController.animateTo(1),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Cek Status di Riwayat', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
                  SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, size: 16, color: Color(0xFFB45309)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceBanner(dynamic dashboard) {
    num realBalance = 0;
    String label = 'Saldo Sirela (Sukarela)';
    final String currentType = _currentJenisSimpanan;

    if (_selectedSumber == 'saldo_sijaka') {
      realBalance = dashboard?.saldoBagihasilSijaka ?? 0;
      label = 'Saldo Bagi Hasil (Nisbah)';
    } else if (_selectedSumber == 'simpanan_karyawan') {
      realBalance = dashboard?.saldoKaryawan ?? 0;
      label = 'Saldo Simpanan Karyawan';
    } else {
      realBalance = dashboard?.saldoSukarela ?? 0;
      label = 'Saldo Sirela (Sukarela)';
    }

    final pendingAmount = _riwayatList
        .where((it) => it.isPending && it.jenisSimpanan == currentType)
        .fold<num>(0, (sum, it) => sum + it.nominal);
    final availableBalance = realBalance > pendingAmount ? realBalance - pendingAmount : 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: Color(0xFFECFDF5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF0E7955), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text(
                        AppCurrency.format(realBalance),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: pendingAmount > 0 ? const Color(0xFFFFFBEB) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: pendingAmount > 0 ? const Color(0xFFFDE68A) : Colors.transparent,
                  ),
                ),
                child: Text(
                  pendingAmount > 0 ? 'Ada Tertahan' : 'Bisa Ditarik',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: pendingAmount > 0 ? const Color(0xFFB45309) : const Color(0xFF059669),
                  ),
                ),
              ),
            ],
          ),
          if (pendingAmount > 0) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Tertahan (Menunggu Transfer):', style: TextStyle(fontSize: 11, color: Color(0xFFB45309))),
                Text(
                  '- ${AppCurrency.format(pendingAmount)}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Sisa Tersedia untuk Ditarik:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                Text(
                  AppCurrency.format(availableBalance),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0E7955)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Map<String, dynamic> _getSumberDanaData(String type) {
    if (type == 'saldo_sijaka') {
      return {
        'type': 'saldo_sijaka',
        'title': 'Bagi Hasil Sijaka',
        'subtitle': 'Nisbah bagi hasil deposito berjangka yang siap untuk dicairkan',
        'badgeText': 'Nisbah Sijaka',
        'icon': Icons.monetization_on_outlined,
        'color': const Color(0xFF0E7955),
      };
    }
    if (type == 'simpanan_karyawan') {
      return {
        'type': 'simpanan_karyawan',
        'title': 'Simpanan Karyawan',
        'subtitle': 'Simpanan khusus Anggota Karyawan yang dapat ditarik sesuai saldo tersedia',
        'badgeText': 'Khusus Karyawan',
        'icon': Icons.work_outline_rounded,
        'color': const Color(0xFFD97706),
      };
    }
    return {
      'type': 'simpanan_sukarela',
      'title': 'Sirela (Simpanan Sukarela)',
      'subtitle': 'Simpanan sukarela bebas ditarik sewaktu-waktu sesuai saldo Anda',
      'badgeText': 'Bebas Tarik',
      'icon': Icons.payments_outlined,
      'color': const Color(0xFF0E7955),
    };
  }

  Widget _buildSumberDanaSelector() {
    final activeData = _getSumberDanaData(_selectedSumber);
    const themeColor = Color(0xFF0E7955);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 3.5,
                  height: 14,
                  decoration: BoxDecoration(
                    color: themeColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'PILIH SUMBER DANA',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF475569),
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            InkWell(
              onTap: () => _showSumberDanaSelectorModal(context),
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Pilih Sumber Lain',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: themeColor,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 11,
                      color: themeColor,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Selected Source Card (Compact, Modern, Tap-to-Open Modal)
        InkWell(
          onTap: () => _showSumberDanaSelectorModal(context),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: themeColor,
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: themeColor.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    activeData['icon'] as IconData,
                    color: themeColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            activeData['title'] as String,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: Text(
                              activeData['badgeText'] as String,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF065F46),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        activeData['subtitle'] as String,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Ubah',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: themeColor,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: themeColor,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showSumberDanaSelectorModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final dashData = context.read<DashboardProvider>().dashboardData;
        final showKaryawan = (dashData?.anggota?.isKaryawan ?? false) ||
            ((dashData?.ringkasanSaldo.saldoKaryawan ?? 0) > 0);
        final sources = [
          _getSumberDanaData('simpanan_sukarela'),
          if (showKaryawan) _getSumberDanaData('simpanan_karyawan'),
          _getSumberDanaData('saldo_sijaka'),
        ];

        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top drag bar & Header
                Container(
                  padding: const EdgeInsets.only(top: 12, bottom: 8),
                  alignment: Alignment.center,
                  child: Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Pilih Sumber Dana',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Pilih saldo simpanan yang ingin Anda tarik dananya',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                        onPressed: () => Navigator.pop(ctx),
                        splashRadius: 20,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // Wrap-content list of sources - Ukuran pas sesuai 2 item tanpa space kosong!
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: sources.map((item) {
                      final itemType = item['type'] as String;
                      final isSelected = _selectedSumber == itemType;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildBottomSheetSumberTile(
                          ctx: ctx,
                          type: itemType,
                          title: item['title'] as String,
                          subtitle: item['subtitle'] as String,
                          icon: item['icon'] as IconData,
                          badgeText: item['badgeText'] as String,
                          isSelected: isSelected,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetSumberTile({
    required BuildContext ctx,
    required String type,
    required String title,
    required String subtitle,
    required IconData icon,
    required String badgeText,
    required bool isSelected,
  }) {
    const themeColor = Color(0xFF0E7955);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.pop(ctx);
          setState(() => _selectedSumber = type);
        },
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? themeColor.withValues(alpha: 0.08) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? themeColor : const Color(0xFFE2E8F0),
              width: isSelected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isSelected ? 0.04 : 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isSelected ? themeColor : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: isSelected ? Colors.white : const Color(0xFF64748B), size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? themeColor : const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFFECFDF5) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? const Color(0xFF0E7955) : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? themeColor : const Color(0xFFCBD5E1),
                    width: isSelected ? 6 : 2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
