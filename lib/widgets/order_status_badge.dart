import 'package:flutter/material.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';

/// Kategori visual status pesanan agar status aktif, selesai, ditolak, dan
/// tidak dikenal memiliki pembedaan warna dan ikon yang konsisten.
enum OrderStatusVisualCategory {
  pending,
  inProgress,
  readyOrHandedOver,
  completed,
  rejected,
  unknown,
}

/// Representasi visual status pesanan sesuai PRD 6.3 dan skema database.
class OrderStatusVisual {
  const OrderStatusVisual({
    required this.label,
    required this.category,
    required this.icon,
    required this.foregroundColor,
    required this.backgroundColor,
    this.resolvedStatus,
  });

  final String label;
  final OrderStatusVisualCategory category;
  final IconData icon;
  final Color foregroundColor;
  final Color backgroundColor;
  final OrderStatus? resolvedStatus;
}

/// Mengembalikan urutan tahapan normal status pesanan berdasarkan [deliveryMethod]
/// sesuai PRD 6.3.
///
/// Metode `ambil_sendiri` melewati tahap `Dalam Pengantaran`, sedangkan metode
/// `diantar_petugas` menampilkannya. Status `Ditolak` merupakan status terminal
/// terpisah dan tidak dimasukkan ke daftar tahapan normal.
List<OrderStatus> orderTrackingStepsFor(DeliveryMethod deliveryMethod) {
  return <OrderStatus>[
    OrderStatus.menungguKonfirmasi,
    OrderStatus.dikonfirmasi,
    OrderStatus.menungguDiantarKeLaundry,
    OrderStatus.diterimaLaundry,
    OrderStatus.sedangDiproses,
    OrderStatus.siapDiambilAtauDiantar,
    if (deliveryMethod == DeliveryMethod.diantarPetugas)
      OrderStatus.dalamPengantaran,
    OrderStatus.diserahkan,
    OrderStatus.selesai,
  ];
}

/// Memetakan status database ([status] atau [rawStatus]) serta [deliveryMethod]
/// menjadi label ramah Customer dan gaya visual tanpa mengubah nilai asli DB.
OrderStatusVisual resolveOrderStatusVisual({
  OrderStatus? status,
  String? rawStatus,
  DeliveryMethod? deliveryMethod,
}) {
  final resolved = status ?? OrderStatus.tryParse(rawStatus);

  if (resolved == null) {
    return const OrderStatusVisual(
      label: 'Status Tidak Dikenal',
      category: OrderStatusVisualCategory.unknown,
      icon: Icons.help_outline_rounded,
      foregroundColor: AppTheme.textSecondaryColor,
      backgroundColor: Color(0xFFE2E8F0),
    );
  }

  switch (resolved) {
    case OrderStatus.menungguKonfirmasi:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Menunggu Konfirmasi',
        category: OrderStatusVisualCategory.pending,
        icon: Icons.hourglass_top_rounded,
        foregroundColor: AppTheme.warningColor,
        backgroundColor: AppTheme.warningSurfaceColor,
      );
    case OrderStatus.dikonfirmasi:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Dikonfirmasi',
        category: OrderStatusVisualCategory.inProgress,
        icon: Icons.check_circle_outline_rounded,
        foregroundColor: AppTheme.primaryDarkColor,
        backgroundColor: AppTheme.surfaceTintSubtle,
      );
    case OrderStatus.menungguDiantarKeLaundry:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Menunggu Diantar ke Laundry',
        category: OrderStatusVisualCategory.inProgress,
        icon: Icons.directions_walk_rounded,
        foregroundColor: AppTheme.primaryDarkColor,
        backgroundColor: AppTheme.surfaceTintSubtle,
      );
    case OrderStatus.diterimaLaundry:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Diterima Laundry',
        category: OrderStatusVisualCategory.inProgress,
        icon: Icons.inventory_2_outlined,
        foregroundColor: AppTheme.primaryDarkColor,
        backgroundColor: AppTheme.surfaceTintSubtle,
      );
    case OrderStatus.sedangDiproses:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Sedang Diproses',
        category: OrderStatusVisualCategory.inProgress,
        icon: Icons.local_laundry_service_outlined,
        foregroundColor: AppTheme.primaryDarkColor,
        backgroundColor: AppTheme.surfaceTintSubtle,
      );
    case OrderStatus.siapDiambilAtauDiantar:
      final String label;
      final IconData icon;
      if (deliveryMethod == DeliveryMethod.ambilSendiri) {
        label = 'Siap Diambil';
        icon = Icons.storefront_outlined;
      } else if (deliveryMethod == DeliveryMethod.diantarPetugas) {
        label = 'Siap Diantar';
        icon = Icons.local_shipping_outlined;
      } else {
        label = 'Siap Diambil / Siap Diantar';
        icon = Icons.inventory_outlined;
      }
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: label,
        category: OrderStatusVisualCategory.readyOrHandedOver,
        icon: icon,
        foregroundColor: AppTheme.secondaryColor,
        backgroundColor: const Color(0xFFCCFBF1),
      );
    case OrderStatus.dalamPengantaran:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Dalam Pengantaran',
        category: OrderStatusVisualCategory.inProgress,
        icon: Icons.delivery_dining_outlined,
        foregroundColor: AppTheme.primaryDarkColor,
        backgroundColor: AppTheme.surfaceTintSubtle,
      );
    case OrderStatus.diserahkan:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Diserahkan',
        category: OrderStatusVisualCategory.readyOrHandedOver,
        icon: Icons.handshake_outlined,
        foregroundColor: AppTheme.secondaryColor,
        backgroundColor: const Color(0xFFCCFBF1),
      );
    case OrderStatus.selesai:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Selesai',
        category: OrderStatusVisualCategory.completed,
        icon: Icons.verified_rounded,
        foregroundColor: AppTheme.successColor,
        backgroundColor: const Color(0xFFDCFCE7),
      );
    case OrderStatus.ditolak:
      return OrderStatusVisual(
        resolvedStatus: resolved,
        label: 'Ditolak',
        category: OrderStatusVisualCategory.rejected,
        icon: Icons.cancel_outlined,
        foregroundColor: AppTheme.errorColor,
        backgroundColor: AppTheme.errorSurfaceColor,
      );
  }
}

/// Alias Global Design System untuk [OrderStatusBadge].
typedef LaundryStatusBadge = OrderStatusBadge;

/// Badge visual status pesanan yang mendukung 10 status resmi PRD 6.3,
/// penyesuaian label `Siap Diambil` / `Siap Diantar`, transisi status halus,
/// dan fallback aman untuk nilai status yang tidak dikenal.
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({
    super.key,
    this.status,
    this.rawStatus,
    this.deliveryMethod,
    this.compact = false,
  });

  final OrderStatus? status;
  final String? rawStatus;
  final DeliveryMethod? deliveryMethod;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = prefersReducedMotion(context);
    final visual = resolveOrderStatusVisual(
      status: status,
      rawStatus: rawStatus,
      deliveryMethod: deliveryMethod,
    );

    return AnimatedContainer(
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: visual.backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: visual.foregroundColor.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            visual.icon,
            size: compact ? 14 : 16,
            color: visual.foregroundColor,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: AnimatedSwitcher(
              duration: reducedMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              child: Text(
                visual.label,
                key: ValueKey<String>(visual.label),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: visual.foregroundColor,
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
