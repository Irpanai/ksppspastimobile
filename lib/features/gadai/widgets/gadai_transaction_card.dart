import 'package:flutter/material.dart';

class GadaiTransactionCard extends StatelessWidget {
  final String noAkad;
  final String itemName;
  final String category;
  final String taksiran;
  final String loanAmount;
  final String ujrah;
  final String dueDate;
  final String status;
  final IconData iconData;
  final Color colorTheme;
  final VoidCallback? onTapDetail;
  final VoidCallback? onTapPay;

  const GadaiTransactionCard({
    required this.itemName,
    required this.loanAmount,
    required this.dueDate,
    required this.status,
    required this.iconData,
    this.noAkad = 'RHN/2026/08/014',
    this.category = 'Barang Jaminan',
    this.taksiran = 'Rp 6.000.000',
    this.ujrah = 'Rp 45.000 / bln',
    this.colorTheme = const Color(0xFF10B981),
    this.onTapDetail,
    this.onTapPay,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final String lowerStatus = status.toLowerCase();
    final bool isLelang = lowerStatus == 'lelang';
    final bool isFixLelang = lowerStatus == 'fix lelang';
    final bool isActive = lowerStatus == 'aktif' || isLelang;

    final Color pillBg = isFixLelang
        ? const Color(0xFFFFF1F2)
        : (isLelang
            ? const Color(0xFFFFFBEB)
            : (isActive ? const Color(0xFFECFDF5) : const Color(0xFFE2E8F0)));
    final Color pillBorder = isFixLelang
        ? const Color(0xFFFECDD3)
        : (isLelang
            ? const Color(0xFFFDE68A)
            : (isActive ? const Color(0xFFA7F3D0) : const Color(0xFFCBD5E1)));
    final Color pillDot = isFixLelang
        ? const Color(0xFFE11D48)
        : (isLelang
            ? const Color(0xFFD97706)
            : (isActive ? const Color(0xFF10B981) : const Color(0xFF64748B)));
    final Color pillText = isFixLelang
        ? const Color(0xFF9F1239)
        : (isLelang
            ? const Color(0xFF92400E)
            : (isActive ? const Color(0xFF065F46) : const Color(0xFF475569)));

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isFixLelang ? const Color(0xFFFECDD3) : const Color(0xFFCBD5E1),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Header: No. Akad & Status Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isFixLelang
                  ? const Color(0xFFFFF8F9)
                  : (isLelang ? const Color(0xFFFFFCF0) : const Color(0xFFF8FAFC)),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(19),
                topRight: Radius.circular(19),
              ),
              border: const Border(
                bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.tag_rounded, size: 14, color: Colors.grey.shade600),
                    const SizedBox(width: 4),
                    Text(
                      noAkad,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: pillBorder,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: pillDot,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: pillText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Main Item Row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Item Icon Container
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorTheme.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(iconData, size: 28, color: colorTheme),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        itemName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E293B),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        category,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Value Breakdown Matrix
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Uang Pinjaman',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                  ),
                  Text(
                    loanAmount,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: isActive ? Theme.of(context).colorScheme.primary : const Color(0xFF1E293B),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFF1F5F9), thickness: 1),

          // Bottom Action / Due Date Area
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: isActive
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.alarm_rounded, size: 16, color: Color(0xFFD97706)),
                          const SizedBox(width: 5),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Jatuh Tempo',
                                style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
                              ),
                              Text(
                                dueDate,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFD97706),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      OutlinedButton(
                        onPressed: onTapDetail,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF334155),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          minimumSize: const Size(0, 34),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Detail', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: isFixLelang ? const Color(0xFFE11D48) : const Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(isFixLelang ? Icons.gavel_rounded : Icons.check, size: 12, color: Colors.white),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isFixLelang ? 'Masuk Raja Second' : 'Telah Ditebus & Selesai',
                            style: TextStyle(
                              fontSize: 12,
                              color: isFixLelang ? const Color(0xFF9F1239) : const Color(0xFF059669),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      OutlinedButton(
                        onPressed: onTapDetail,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF334155),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          minimumSize: const Size(0, 34),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Bukti Akad', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}