import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_controller.dart';
import '../../../app_theme.dart';
import '../../../core/api/api_exception.dart';
import '../models/driver_models.dart';
import '../services/location_tracker.dart';
import 'driver_app.dart';

class TripDetailsScreen extends StatefulWidget {
  const TripDetailsScreen({
    required this.controller,
    required this.tripId,
    super.key,
  });

  final DriverAppController controller;
  final int tripId;

  @override
  State<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends State<TripDetailsScreen> {
  late Future<DeliveryTrip> _tripFuture;

  @override
  void initState() {
    super.initState();
    _tripFuture = widget.controller.loadTrip(widget.tripId);
  }

  Future<void> _refresh() async {
    setState(() {
      _tripFuture = widget.controller.loadTrip(widget.tripId);
    });
    await _tripFuture;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DeliveryTrip>(
      future: _tripFuture,
      builder: (context, snapshot) {
        final trip = snapshot.data;
        final nextStop = trip?.nextStop;
        final delivery = nextStop?.delivery;
        return Scaffold(
          backgroundColor: AppColors.surfaceLow,
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('رحلة #${widget.tripId}'),
                if (trip != null)
                  Text(
                    '${trip.activeStops.length} محطات • ${_tripStatusLabel(trip.status)}',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: AppColors.onSurfaceVariant),
                  ),
              ],
            ),
            actions: [
              if (trip != null && nextStop != null && delivery != null)
                IconButton(
                  tooltip: 'المسار',
                  onPressed: () => _pushRoute(context, trip, delivery),
                  icon: const Icon(Icons.map_outlined),
                ),
            ],
          ),
          body: _buildBody(snapshot),
          bottomNavigationBar: _buildNextStopAction(context, trip),
        );
      },
    );
  }

  Widget? _buildNextStopAction(BuildContext context, DeliveryTrip? trip) {
    if (trip == null) {
      return null;
    }

    final nextStop = trip.nextStop;
    if (nextStop == null) {
      return null;
    }

    final delivery = nextStop.delivery;
    if (delivery == null) {
      return null;
    }

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.outlineVariant)),
        ),
        child: SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: () => _pushDelivery(
              context,
              widget.controller,
              delivery,
              tripId: trip.id,
              stopId: nextStop.id,
            ),
            icon: const Icon(Icons.local_shipping_outlined),
            label: Text('متابعة المحطة ${nextStop.sequence}'),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(AsyncSnapshot<DeliveryTrip> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (snapshot.hasError) {
      return _LoadError(error: snapshot.error!, onRetry: _refresh);
    }

    final trip = snapshot.data!;
    final stops = trip.activeStops;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: [
          if (trip.status == 'PLANNED')
            const _NoticeCard(
              icon: Icons.schedule,
              message: 'الرحلة بانتظار بدء المشرف. لا يمكن بدء الرحلة من حساب المندوب.',
              background: AppColors.warningContainer,
              foreground: AppColors.onWarningContainer,
            ),
          if (trip.status == 'IN_PROGRESS' && trip.nextStop == null)
            const _NoticeCard(
              icon: Icons.task_alt,
              message:
                  'اكتملت جميع المحطات. بانتظار إغلاق الرحلة من مشرف الفرع.',
              background: AppColors.successContainer,
              foreground: AppColors.onSuccessContainer,
            ),
          if (stops.isEmpty)
            const _EmptyPanel(
              icon: Icons.route_outlined,
              title: 'لا توجد محطات في الرحلة',
              detail: 'لم تُرجع واجهة الخادم أي محطات نشطة لهذه الرحلة.',
            )
          else
            ...stops.map(
              (stop) => _TimelineStop(
                stop: stop,
                isCurrent: stop.id == trip.nextStop?.id,
                onTap: stop.delivery == null
                    ? null
                    : () => _pushDelivery(
                        context,
                        widget.controller,
                        stop.delivery!,
                        tripId: trip.id,
                        stopId: stop.id,
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TimelineStop extends StatelessWidget {
  const _TimelineStop({
    required this.stop,
    required this.isCurrent,
    required this.onTap,
  });

  final TripStop stop;
  final bool isCurrent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final delivery = stop.delivery;
    final isDone = stop.isCompleted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 42,
            height: 48,
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDone
                      ? AppColors.success
                      : isCurrent
                      ? AppColors.primary
                      : AppColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDone || isCurrent
                        ? Colors.transparent
                        : AppColors.outlineVariant,
                    width: 2,
                  ),
                  boxShadow: isCurrent
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: .14),
                            blurRadius: 0,
                            spreadRadius: 5,
                          ),
                        ]
                      : null,
                ),
                child: isDone
                    ? const Icon(Icons.check, color: Colors.white, size: 20)
                    : Text(
                        '${stop.sequence}',
                        style: TextStyle(
                          color: isCurrent
                              ? Colors.white
                              : AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: isCurrent
                          ? AppColors.primary
                          : AppColors.outlineVariant,
                      width: isCurrent ? 1.5 : 1,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isCurrent
                                  ? 'المحطة الحالية • #${_orderNumber(delivery)}'
                                  : 'محطة ${stop.sequence} • #${_orderNumber(delivery)}',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: isCurrent
                                        ? AppColors.primary
                                        : AppColors.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          _StatusBadge(
                            label: isDone
                                ? 'مكتملة'
                                : _deliveryStatusLabel(delivery?.status ?? ''),
                            status: isDone
                                ? 'DELIVERED'
                                : delivery?.status ?? '',
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      if (delivery != null) ...[
                        Text(
                          delivery.customerName,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          delivery.address.isEmpty
                              ? 'العنوان غير متوفر'
                              : delivery.address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.onSurfaceVariant),
                        ),
                      ] else
                        Text(
                          'بيانات التوصيل غير متاحة لهذه المحطة.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.onSurfaceVariant),
                        ),
                      if (isCurrent && delivery != null) ...[
                        const SizedBox(height: 12),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            'تفاصيل الطلب',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RouteScreen extends StatelessWidget {
  const RouteScreen({required this.trip, required this.delivery, super.key});

  final DeliveryTrip trip;
  final DriverDelivery delivery;

  Future<void> _openMaps(BuildContext context) async {
    final address = delivery.address.trim();
    if (address.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('عنوان العميل غير متوفر.')));
      return;
    }

    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': address,
    });
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذر فتح تطبيق الخرائط.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final stop = trip.nextStop;
    return Scaffold(
      backgroundColor: AppColors.surfaceContainer,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  const Positioned.fill(child: _MapUnavailableCanvas()),
                  PositionedDirectional(
                    top: 14,
                    start: 16,
                    end: 16,
                    child: Row(
                      children: [
                        _RoundIconButton(
                          icon: Icons.arrow_forward,
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x16000000),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: Text(
                              'رحلة #${trip.id} • محطة ${stop?.sequence ?? '—'} / ${trip.activeStops.length}',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const _RoundIconButton(
                          icon: Icons.my_location,
                          onTap: null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(
                  top: BorderSide(color: AppColors.outlineVariant),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _StatusPill(
                    label: 'الوجهة الحالية • طلب #${_orderNumber(delivery)}',
                    color: AppColors.primaryContainer,
                    textColor: AppColors.onPrimaryContainer,
                  ),
                  const SizedBox(height: 9),
                  Text(
                    delivery.address.isEmpty
                        ? 'عنوان الوجهة غير متوفر'
                        : delivery.address,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    delivery.customerName,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  const _NoticeCard(
                    icon: Icons.info_outline,
                    message: 'بيانات الطلب لا تتضمن إحداثيات أو مساراً أو وقت وصول. سيتم فتح بحث العنوان في تطبيق الخرائط.',
                    background: AppColors.surfaceContainer,
                    foreground: AppColors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: () => _openMaps(context),
                      icon: const Icon(Icons.directions),
                      label: const Text('فتح العنوان في الخرائط'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapUnavailableCanvas extends StatelessWidget {
  const _MapUnavailableCanvas();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _MapGridPainter(),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(18),
          margin: const EdgeInsets.symmetric(horizontal: 34),
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: .94),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_searching,
                size: 34,
                color: AppColors.primary,
              ),
              const SizedBox(height: 9),
              Text(
                'لا تتوفر إحداثيات للمحطة',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'الخريطة التفاعلية تحتاج موقعاً جغرافياً للعنوان من الخادم.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = AppColors.surfaceContainer;
    canvas.drawRect(Offset.zero & size, background);

    final roadPaint = Paint()
      ..color = AppColors.surface
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    for (var index = 1; index < 6; index++) {
      final y = size.height * index / 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), roadPaint);
    }
    for (var index = 1; index < 5; index++) {
      final x = size.width * index / 5;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), roadPaint);
    }

    final parkPaint = Paint()..color = AppColors.successContainer;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * .1, size.height * .18, 68, 46),
        const Radius.circular(8),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * .62, size.height * .54, 74, 52),
        const Radius.circular(8),
      ),
      parkPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MapGridPainter oldDelegate) => false;
}

class DeliveryDetailsScreen extends StatefulWidget {
  const DeliveryDetailsScreen({
    required this.controller,
    required this.deliveryId,
    this.tripId,
    this.stopId,
    super.key,
  });

  final DriverAppController controller;
  final int deliveryId;
  final int? tripId;
  final int? stopId;

  @override
  State<DeliveryDetailsScreen> createState() => _DeliveryDetailsScreenState();
}

class _DeliveryDetailsScreenState extends State<DeliveryDetailsScreen> {
  late Future<DriverDelivery> _deliveryFuture;

  @override
  void initState() {
    super.initState();
    _deliveryFuture = widget.controller.loadDelivery(widget.deliveryId);
  }

  Future<void> _reload() async {
    setState(() {
      _deliveryFuture = widget.controller.loadDelivery(widget.deliveryId);
    });
    await _deliveryFuture;
  }

  Future<void> _changeStatus(
    DriverDelivery delivery,
    String status, {
    String? reason,
  }) async {
    final confirmation = _statusConfirmation(status, delivery);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.fact_check_outlined, color: AppColors.primary),
        title: Text(confirmation.$1),
        content: Text(confirmation.$2),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    try {
      await widget.controller.updateDeliveryStatus(
        deliveryId: delivery.id,
        status: status,
        reason: reason,
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث حالة الطلب من الخادم.')),
      );
      await _reload();
    } on ApiException catch (error) {
      if (mounted) {
        showAppError(context, error);
      }
    }
  }

  Future<void> _reportFailure(DriverDelivery delivery) async {
    const reasons = [
      'العميل لا يرد على الهاتف',
      'العنوان غير دقيق أو غير مكتمل',
      'العميل رفض استلام الطلب',
    ];
    var reason = reasons.first;
    final selectedReason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'سبب تعذر التسليم',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                ...reasons.map(
                  (item) => ListTile(
                    selected: reason == item,
                    onTap: () => setModalState(() => reason = item),
                    leading: Icon(
                      reason == item
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: AppColors.primary,
                    ),
                    title: Text(item),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => Navigator.pop(context, reason),
                  child: const Text('إرسال البلاغ'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('تراجع'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (selectedReason != null) {
      await _changeStatus(delivery, 'FAILED', reason: selectedReason);
    }
  }

  Future<void> _completeFailedStop() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إنهاء معالجة المحطة'),
        content: const Text(
          'سيتم تسجيل المحطة كمُعالجة، مع بقاء الطلب بحالة تعذر التسليم.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (confirmed != true || widget.tripId == null || widget.stopId == null) {
      return;
    }
    try {
      await widget.controller.completeTripStop(
        tripId: widget.tripId!,
        stopId: widget.stopId!,
      );
      await _reload();
    } on ApiException catch (error) {
      if (mounted) {
        showAppError(context, error);
      }
    }
  }

  Future<void> _openMaps(DriverDelivery delivery) async {
    if (delivery.address.trim().isEmpty) {
      showAppError(context, 'عنوان العميل غير متوفر.');
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': delivery.address,
    });
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      showAppError(context, 'تعذر فتح تطبيق الخرائط.');
    }
  }

  Future<void> _callCustomer(String? phone) async {
    if (phone == null || phone.trim().isEmpty) {
      showAppError(context, 'رقم هاتف العميل غير متوفر.');
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    final opened = await launchUrl(uri);
    if (!opened && mounted) {
      showAppError(context, 'تعذر بدء الاتصال.');
    }
  }

  Future<void> _copyAddress(String address) async {
    if (address.trim().isEmpty) {
      showAppError(context, 'العنوان غير متوفر للنسخ.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: address));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم نسخ العنوان.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DriverDelivery>(
      future: _deliveryFuture,
      builder: (context, snapshot) {
        final delivery = snapshot.data;
        return Scaffold(
          backgroundColor: AppColors.surfaceLow,
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'طلب #${delivery == null ? widget.deliveryId : _orderNumber(delivery)}',
                ),
                if (widget.tripId != null)
                  Text(
                    'المحطة • رحلة #${widget.tripId}',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: AppColors.onSurfaceVariant),
                  ),
              ],
            ),
            actions: [
              if (delivery != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: Center(
                    child: _StatusBadge(
                      label: _deliveryStatusLabel(delivery.status),
                      status: delivery.status,
                    ),
                  ),
                ),
            ],
          ),
          body: _buildDetails(snapshot),
          bottomNavigationBar: delivery == null
              ? null
              : SafeArea(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        top: BorderSide(color: AppColors.outlineVariant),
                      ),
                    ),
                    child: _buildAction(delivery),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildDetails(AsyncSnapshot<DriverDelivery> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (snapshot.hasError) {
      return _LoadError(error: snapshot.error!, onRetry: _reload);
    }

    final delivery = snapshot.data!;
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'العميل',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                          Text(
                            delivery.customerName.isEmpty
                                ? 'اسم العميل غير متوفر'
                                : delivery.customerName,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (delivery.customerPhone?.isNotEmpty == true)
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                delivery.customerPhone!,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton.filled(
                      tooltip: 'اتصال بالعميل',
                      onPressed: () => _callCustomer(delivery.customerPhone),
                      icon: const Icon(Icons.call),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        delivery.address.isEmpty
                            ? 'عنوان التوصيل غير متوفر'
                            : delivery.address,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
                if (delivery.notes?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  _NoticeCard(
                    icon: Icons.sticky_note_2_outlined,
                    message: delivery.notes!,
                    background: AppColors.warningContainer,
                    foreground: AppColors.onWarningContainer,
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openMaps(delivery),
                        icon: const Icon(Icons.directions_outlined),
                        label: const Text('الملاحة'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _copyAddress(delivery.address),
                        icon: const Icon(Icons.content_copy),
                        label: const Text('نسخ العنوان'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'محتويات الطلب (${delivery.items.length} أصناف)',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (delivery.items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'تفاصيل الأصناف غير متاحة لهذا الطلب.',
                      style: TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  )
                else
                  ...delivery.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${item.quantity}×  ${item.name}',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w500),
                          ),
                          if (item.modifiers.isNotEmpty)
                            Text(
                              item.modifiers,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: AppColors.onSurfaceVariant),
                            ),
                          const Divider(height: 16),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!_isTerminal(delivery.status)) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: widget.controller.isWorking
                  ? null
                  : () => _reportFailure(delivery),
              icon: const Icon(Icons.report_problem_outlined),
              label: const Text('الإبلاغ عن تعذر التسليم'),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAction(DriverDelivery delivery) {
    if (widget.controller.isWorking) {
      return const SizedBox(
        height: 48,
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    final nextStatus = switch (delivery.status) {
      'ASSIGNED' => 'PICKED_UP',
      'PICKED_UP' => 'ON_THE_WAY',
      'ON_THE_WAY' => 'DELIVERED',
      _ => null,
    };

    if (delivery.status == 'FAILED' &&
        widget.tripId != null &&
        widget.stopId != null) {
      return SizedBox(
        height: 48,
        child: FilledButton.icon(
          onPressed: _completeFailedStop,
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('إنهاء معالجة المحطة'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.deepEvergreen,
          ),
        ),
      );
    }
    if (nextStatus == null) {
      return _NoticeCard(
        icon: Icons.check_circle_outline,
        message: delivery.status == 'DELIVERED'
            ? 'تم تأكيد التسليم من الخادم.'
            : 'لا يتوفر إجراء للمندوب في حالة الطلب الحالية.',
        background: delivery.status == 'DELIVERED'
            ? AppColors.successContainer
            : AppColors.surfaceContainer,
        foreground: delivery.status == 'DELIVERED'
            ? AppColors.onSuccessContainer
            : AppColors.onSurfaceVariant,
      );
    }

    return SizedBox(
      height: 48,
      child: FilledButton.icon(
        onPressed: () => _changeStatus(delivery, nextStatus),
        icon: Icon(
          nextStatus == 'DELIVERED'
              ? Icons.where_to_vote_outlined
              : Icons.local_shipping_outlined,
        ),
        label: Text(_nextStatusAction(nextStatus)),
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({required this.controller, super.key});

  final DriverAppController controller;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _unreadOnly = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await widget.controller.loadNotifications(unreadOnly: _unreadOnly);
    } on ApiException catch (error) {
      if (mounted) {
        showAppError(context, error);
      }
    }
  }

  Future<void> _markAllRead() async {
    try {
      await widget.controller.markAllNotificationsRead();
    } on ApiException catch (error) {
      if (mounted) {
        showAppError(context, error);
      }
    }
  }

  Future<void> _openNotification(DriverNotification notification) async {
    try {
      if (!notification.isRead) {
        await widget.controller.markNotificationRead(notification.id);
      }
      if (mounted) {
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(notification.displayTitle),
            content: Text(notification.displayMessage),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifications = widget.controller.notifications
        .where((item) => !_unreadOnly || !item.isRead)
        .toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.outlineVariant)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primaryContainer,
                foregroundColor: AppColors.onPrimaryContainer,
                child: const Icon(Icons.notifications_active_outlined),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الإشعارات',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.controller.unreadNotificationCount == 0
                          ? 'أنت مطّلع على كل التنبيهات'
                          : 'لديك ${widget.controller.unreadNotificationCount} إشعار غير مقروء',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'تحديد الكل كمقروء',
                onPressed: widget.controller.unreadNotificationCount == 0
                    ? null
                    : _markAllRead,
                icon: const Icon(Icons.mark_email_read_outlined),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: widget.controller.isReverbConnected
                        ? AppColors.successContainer
                        : AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.controller.isReverbConnected
                            ? Icons.wifi
                            : Icons.wifi_off_outlined,
                        color: widget.controller.isReverbConnected
                            ? AppColors.success
                            : AppColors.outline,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.controller.isReverbConnected
                              ? 'التنبيهات الفورية متصلة'
                              : 'التنبيهات الفورية غير متصلة',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: widget.controller.isReverbConnected
                                    ? AppColors.onSuccessContainer
                                    : AppColors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            children: [
              _FilterPill(
                label: 'كل الإشعارات',
                selected: !_unreadOnly,
                onTap: () => _changeUnreadFilter(false),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                label:
                    'غير مقروء (${widget.controller.unreadNotificationCount})',
                selected: _unreadOnly,
                onTap: () => _changeUnreadFilter(true),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: notifications.isEmpty
                  ? 1
                  : notifications.length +
                        (widget.controller.isLoadingNotifications ||
                                widget.controller.hasMoreNotifications
                            ? 1
                            : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (widget.controller.isLoadingNotifications &&
                    notifications.isEmpty) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }
                if (notifications.isEmpty) {
                  return const _EmptyPanel(
                    icon: Icons.notifications_none,
                    title: 'لا توجد إشعارات',
                    detail:
                        'ستظهر هنا إشعارات الطلبات المسندة وتحديثات رحلاتك.',
                  );
                }

                if (index >= notifications.length) {
                  if (widget.controller.isLoadingNotifications) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    );
                  }
                  return Center(
                    child: TextButton.icon(
                      onPressed: () async {
                        try {
                          await widget.controller.loadMoreNotifications();
                        } on ApiException catch (error) {
                          if (context.mounted) {
                            showAppError(context, error);
                          }
                        }
                      },
                      icon: const Icon(Icons.expand_more),
                      label: const Text('تحميل إشعارات أقدم'),
                    ),
                  );
                }

                final notification = notifications[index];
                return _NotificationTile(
                  notification: notification,
                  onTap: () => _openNotification(notification),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  void _changeUnreadFilter(bool unreadOnly) {
    if (_unreadOnly == unreadOnly) {
      return;
    }

    setState(() => _unreadOnly = unreadOnly);
    unawaited(_load());
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({required this.controller, super.key});

  final DriverAppController controller;

  Future<void> _changePassword(BuildContext context) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => _ChangePasswordDialog(controller: controller),
    );
    if (changed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تغيير كلمة المرور. سجّل الدخول مجدداً.'),
        ),
      );
    }
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل تريد إنهاء جلسة التطبيق؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    try {
      await controller.logout();
    } on ApiException catch (error) {
      if (context.mounted) {
        showAppError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final driver = controller.driver;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          color: AppColors.surface,
          child: Text(
            'حسابي',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SurfaceCard(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.deepEvergreen,
                      foregroundColor: AppColors.onDeepEvergreen,
                      child: Text(_profileInitial(driver?.name)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            driver?.name ?? 'المندوب',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            _driverType(driver?.type),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.secondary),
                          ),
                          if (driver?.phone?.isNotEmpty == true)
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                driver!.phone!,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                              ),
                            ),
                          Text(
                            '${driver?.branchName ?? 'فرع غير محدد'} • ${driver?.email ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    'التحصيل والتسويات',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _openSettlements(context),
                    child: const Text('عرض التفاصيل'),
                  ),
                ],
              ),
              _SurfaceCard(
                child: Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'بيانات الرصيد وسجل التسويات غير متاحة لحساب المندوب عبر API الحالي.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_left, color: AppColors.outline),
                  ],
                ),
                onTap: () => _openSettlements(context),
              ),
              const SizedBox(height: 16),
              _SurfaceCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SettingsRow(
                      icon: Icons.location_on_outlined,
                      title: 'إذن الموقع (GPS)',
                      trailing: _locationLabel(controller.locationAccess),
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.notifications_active_outlined,
                      title: 'إشعارات التطبيق',
                      trailing: controller.isReverbConnected
                          ? 'متصل'
                          : 'غير متصل',
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.lock_reset,
                      title: 'تغيير كلمة المرور',
                      onTap: () => _changePassword(context),
                      showArrow: true,
                    ),
                    const Divider(height: 1),
                    _SettingsRow(
                      icon: Icons.support_agent,
                      title: 'الدعم والمساعدة',
                      onTap: () => _openSupport(context),
                      showArrow: true,
                    ),
                    const Divider(height: 1),
                    const _SettingsRow(
                      icon: Icons.info_outline,
                      title: 'إصدار التطبيق',
                      trailing: 'v2.4.0',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('تسجيل الخروج'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    backgroundColor: AppColors.errorContainer,
                    side: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openSettlements(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => const SettlementsUnavailableScreen(),
      ),
    );
  }

  void _openSupport(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (context) => const SupportScreen()),
    );
  }
}

class SettlementsUnavailableScreen extends StatelessWidget {
  const SettlementsUnavailableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التحصيل والتسويات')),
      body: const Padding(
        padding: EdgeInsets.all(20),
        child: _EmptyPanel(
          icon: Icons.account_balance_wallet_outlined,
          title: 'سجل التسويات غير متاح',
          detail: 'الواجهة الحالية تسمح للإدارة بعرض التسويات، لكنها لا توفر للمندوب API لقراءة عهدته أو سجل توريداته. تواصل مع مشرف الفرع.',
        ),
      ),
    );
  }
}

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الدعم والمساعدة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.support_agent, size: 36, color: AppColors.primary),
                SizedBox(height: 12),
                Text(
                  'الدعم عبر مشرف الفرع',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                ),
                SizedBox(height: 8),
                Text(
                  'لا تتوفر بيانات اتصال مشرف التوصيل في API المندوب. استخدم قنوات التواصل المعتمدة لدى فرعك.',
                  style: TextStyle(
                    color: AppColors.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
          _SurfaceCard(
            child: Text(
              'إرشادات التعامل الميداني\n\n'
              '• لا تؤكد أي تحديث إلا بعد تنفيذه فعلياً.\n'
              '• استخدم أزرار الحالة داخل الطلب لتسجيل تقدم التوصيل.\n'
              '• عند تعذر التسليم، سجّل سبباً واضحاً وأبلغ المشرف.\n'
              '• يعمل تتبع الموقع أثناء الرحلة النشطة فقط.',
              style: TextStyle(color: AppColors.onSurfaceVariant, height: 1.8),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.controller});

  final DriverAppController controller;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_currentController.text.isEmpty ||
        _newController.text.isEmpty ||
        _newController.text != _confirmController.text) {
      showAppError(context, 'تحقق من كلمات المرور المدخلة.');
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.controller.updatePassword(
        currentPassword: _currentController.text,
        newPassword: _newController.text,
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppError(context, error);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تغيير كلمة المرور'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _currentController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة المرور الحالية',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _newController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة المرور الجديدة',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _confirmController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'تأكيد كلمة المرور الجديدة',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text('حفظ'),
        ),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.trailing,
    this.onTap,
    this.showArrow = false,
  });

  final IconData icon;
  final String title;
  final String? trailing;
  final VoidCallback? onTap;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.onSurfaceVariant),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (trailing != null)
              Text(
                trailing!,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: AppColors.onSurfaceVariant),
              ),
            if (showArrow)
              const Icon(Icons.chevron_left, color: AppColors.outline),
          ],
        ),
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.outlineVariant),
            borderRadius: BorderRadius.circular(10),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.message,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String message;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: foreground, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final message = error is ApiException
        ? (error as ApiException).userMessage
        : 'تعذر تحميل البيانات.';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 36,
              color: AppColors.error,
            ),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => onRetry(),
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.outline, size: 32),
          const SizedBox(height: 11),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 7),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceVariant, height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.textColor,
  });

  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: textColor, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.status});

  final String label;
  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      'PICKED_UP' ||
      'ON_THE_WAY' ||
      'ASSIGNED' => (AppColors.primaryContainer, AppColors.onPrimaryContainer),
      'DELIVERED' => (AppColors.successContainer, AppColors.onSuccessContainer),
      'FAILED' ||
      'CANCELLED' => (AppColors.errorContainer, AppColors.onErrorContainer),
      _ => (AppColors.surfaceContainer, AppColors.onSurfaceVariant),
    };

    return _StatusPill(label: label, color: background, textColor: foreground);
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.deepEvergreen : AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected
                ? AppColors.deepEvergreen
                : AppColors.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: selected ? Colors.white : AppColors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: AppColors.onSurface),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final DriverNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (notification.type) {
      'DELIVERY_ASSIGNED' ||
      'DELIVERY_REASSIGNED' ||
      'DELIVERY_PICKED_UP' ||
      'DELIVERY_ON_THE_WAY' ||
      'DELIVERY_DELIVERED' ||
      'DELIVERY_FAILED' ||
      'DELIVERY_CANCELLED' => Icons.local_shipping_outlined,
      'TRIP_ASSIGNED' ||
      'TRIP_REASSIGNED' ||
      'TRIP_UPDATED' ||
      'TRIP_CANCELLED' => Icons.route_outlined,
      'KITCHEN_QUEUED' ||
      'KITCHEN_PREPARATION_STARTED' ||
      'KITCHEN_READY' ||
      'KITCHEN_CANCELLED' => Icons.restaurant_outlined,
      'NEW_ORDER' ||
      'ORDER_CONFIRMED' ||
      'ORDER_CANCELLED' => Icons.receipt_long_outlined,
      _ => Icons.notifications_outlined,
    };

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: notification.isRead
                ? AppColors.surface
                : AppColors.primaryContainer.withValues(alpha: .42),
            border: Border.all(
              color: notification.isRead
                  ? AppColors.outlineVariant
                  : AppColors.primary.withValues(alpha: .38),
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: notification.isRead
                    ? AppColors.surfaceContainer
                    : AppColors.primaryContainer,
                foregroundColor: AppColors.primary,
                child: Icon(icon, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.displayTitle,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: notification.isRead
                            ? FontWeight.w600
                            : FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      notification.displayMessage,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_outlined,
                          size: 14,
                          color: AppColors.outline,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _notificationTimeLabel(notification.createdAt),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: AppColors.outline),
                        ),
                        if (!notification.isRead) ...[
                          const SizedBox(width: 10),
                          const _StatusPill(
                            label: 'جديد',
                            color: AppColors.primaryContainer,
                            textColor: AppColors.onPrimaryContainer,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_left, color: AppColors.outline),
            ],
          ),
        ),
      ),
    );
  }
}

String _notificationTimeLabel(DateTime? createdAt) {
  if (createdAt == null) {
    return 'وقت غير محدد';
  }

  final difference = DateTime.now().difference(createdAt.toLocal());
  if (difference.isNegative || difference.inMinutes == 0) {
    return 'الآن';
  }
  if (difference.inMinutes < 60) {
    return 'منذ ${difference.inMinutes} دقيقة';
  }
  if (difference.inHours < 24) {
    return 'منذ ${difference.inHours} ساعة';
  }
  if (difference.inDays < 7) {
    return 'منذ ${difference.inDays} يوم';
  }

  final localDate = createdAt.toLocal();
  return '${localDate.day}/${localDate.month}/${localDate.year}';
}

String _profileInitial(String? name) {
  final trimmedName = name?.trim();
  return trimmedName == null || trimmedName.isEmpty
      ? '?'
      : trimmedName.substring(0, 1).toUpperCase();
}

Future<void> _pushDelivery(
  BuildContext context,
  DriverAppController controller,
  DriverDelivery delivery, {
  int? tripId,
  int? stopId,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => DeliveryDetailsScreen(
        controller: controller,
        deliveryId: delivery.id,
        tripId: tripId,
        stopId: stopId,
      ),
    ),
  );
}

Future<void> _pushRoute(
  BuildContext context,
  DeliveryTrip trip,
  DriverDelivery delivery,
) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => RouteScreen(trip: trip, delivery: delivery),
    ),
  );
}

String _tripStatusLabel(String status) {
  return switch (status) {
    'PLANNED' => 'بانتظار البدء',
    'IN_PROGRESS' => 'قيد التوصيل',
    'COMPLETED' => 'مكتملة',
    'CANCELLED' => 'ملغاة',
    _ => status,
  };
}

String _deliveryStatusLabel(String status) {
  return switch (status) {
    'PENDING' => 'بانتظار الإسناد',
    'ASSIGNED' => 'تم الإسناد',
    'PICKED_UP' => 'تم الاستلام',
    'ON_THE_WAY' => 'في الطريق',
    'DELIVERED' => 'تم التسليم',
    'FAILED' => 'تعذر التسليم',
    'CANCELLED' => 'ملغى',
    _ => 'غير معروف',
  };
}

String _nextStatusAction(String status) {
  return switch (status) {
    'PICKED_UP' => 'تأكيد استلام الطلب',
    'ON_THE_WAY' => 'بدء التوصيل',
    'DELIVERED' => 'تأكيد التسليم',
    _ => 'تحديث الحالة',
  };
}

(String, String) _statusConfirmation(String status, DriverDelivery delivery) {
  return switch (status) {
    'PICKED_UP' => (
      'تأكيد استلام الطلب',
      'هل استلمت الطلب #${_orderNumber(delivery)} من الفرع؟',
    ),
    'ON_THE_WAY' => (
      'بدء التوصيل',
      'سيتم تحديث حالة الطلب #${_orderNumber(delivery)} إلى "في الطريق".',
    ),
    'DELIVERED' => (
      'تأكيد التسليم',
      'هل تم تسليم الطلب #${_orderNumber(delivery)} للعميل؟',
    ),
    _ => ('تأكيد الحالة', 'تأكيد تحديث حالة الطلب؟'),
  };
}

String _orderNumber(DriverDelivery? delivery) {
  if (delivery == null) {
    return '—';
  }
  final number = delivery.orderNumber;
  return number == null || number.isEmpty ? '${delivery.orderId}' : number;
}

String _driverType(String? type) {
  return switch (type) {
    'INTERNAL' => 'مندوب داخلي',
    'EXTERNAL' => 'مندوب خارجي',
    null || '' => 'مندوب',
    _ => type,
  };
}

String _locationLabel(LocationAccessState state) {
  return switch (state) {
    LocationAccessState.enabled => 'مفعل',
    LocationAccessState.permissionDenied => 'مرفوض',
    LocationAccessState.permissionPermanentlyDenied => 'من إعدادات الجهاز',
    LocationAccessState.backgroundPermissionRequired => 'يلزم الموقع دائماً',
    LocationAccessState.servicesDisabled => 'GPS متوقف',
    LocationAccessState.unknown => 'غير معروف',
  };
}

bool _isTerminal(String status) =>
    status == 'DELIVERED' || status == 'CANCELLED';
