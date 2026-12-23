import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app_controller.dart';
import '../../../app_theme.dart';
import '../../../core/api/api_exception.dart';
import '../models/driver_models.dart';
import '../services/location_tracker.dart';
import 'operational_screens.dart';

class DriverApp extends StatefulWidget {
  const DriverApp({required this.controller, super.key});

  final DriverAppController controller;

  @override
  State<DriverApp> createState() => _DriverAppState();
}

class _DriverAppState extends State<DriverApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(widget.controller.initialize());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.controller.onAppResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        if (widget.controller.isInitializing) {
          return const SplashScreen();
        }
        if (!widget.controller.isAuthenticated) {
          return LoginScreen(controller: widget.controller);
        }
        if (widget.controller.onboardingPending) {
          return PermissionOnboarding(controller: widget.controller);
        }
        return DriverHomeShell(controller: widget.controller);
      },
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepEvergreen,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _BrandMark(size: 80),
                const SizedBox(height: 22),
                Text(
                  'منظومة التوصيل الموحدة',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'مطبخ دارنا',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: AppColors.onDeepEvergreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 26),
                const CircularProgressIndicator(
                  color: AppColors.primary,
                  strokeWidth: 2,
                ),
                const SizedBox(height: 14),
                Text(
                  'جارٍ التحقق من الجلسة والاتصال...',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.outlineVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({required this.controller, super.key});

  final DriverAppController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    await widget.controller.login(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 34, 24, 20),
              children: [
                Row(
                  children: [
                    _BrandMark(size: 48),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تطبيق المناديب',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        Text(
                          'مطبخ دارنا',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 34),
                Text(
                  'تسجيل الدخول',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'أدخل البريد الإلكتروني المسجل لدى الفرع لبدء وردية التوصيل.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
                if (controller.errorMessage != null) ...[
                  const SizedBox(height: 20),
                  _InlineNotice(
                    message: controller.errorMessage!,
                    icon: Icons.error_outline,
                    background: AppColors.errorContainer,
                    foreground: AppColors.onErrorContainer,
                  ),
                ],
                const SizedBox(height: 22),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'البريد الإلكتروني',
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.left,
                        autofillHints: const [AutofillHints.username],
                        decoration: const InputDecoration(
                          hintText: 'name@example.com',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (value) {
                          final email = value?.trim() ?? '';
                          if (!email.contains('@') ||
                              email.indexOf('@') == 0 ||
                              email.endsWith('@')) {
                            return 'أدخل بريداً إلكترونياً صالحاً.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 17),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'كلمة المرور',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 40),
                            ),
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (context) => const SupportResetDialog(),
                            ),
                            child: const Text('نسيت كلمة المرور؟'),
                          ),
                        ],
                      ),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: !_isPasswordVisible,
                        autofillHints: const [AutofillHints.password],
                        decoration: InputDecoration(
                          hintText: '••••••••',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _isPasswordVisible
                                ? 'إخفاء كلمة المرور'
                                : 'إظهار كلمة المرور',
                            onPressed: () => setState(
                              () => _isPasswordVisible = !_isPasswordVisible,
                            ),
                            icon: Icon(
                              _isPasswordVisible
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'أدخل كلمة المرور.';
                          }
                          return null;
                        },
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: controller.isWorking ? null : _submit,
                          icon: controller.isWorking
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onPrimary,
                                  ),
                                )
                              : const Icon(Icons.arrow_back),
                          label: Text(
                            controller.isWorking ? 'جارٍ الدخول...' : 'دخول',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 34),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'حسابات المناديب تدار بواسطة الفرع',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: AppColors.outline),
                      ),
                    ),
                    Text(
                      'v2.4.0',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.outline),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PermissionOnboarding extends StatefulWidget {
  const PermissionOnboarding({required this.controller, super.key});

  final DriverAppController controller;

  @override
  State<PermissionOnboarding> createState() => _PermissionOnboardingState();
}

class _PermissionOnboardingState extends State<PermissionOnboarding> {
  int _step = 0;
  bool _requestingLocation = false;

  Future<void> _requestLocation() async {
    setState(() => _requestingLocation = true);
    await widget.controller.requestLocationAccess();
    if (mounted) {
      setState(() {
        _requestingLocation = false;
        _step = 1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final locationStep = _step == 0;
    final access = widget.controller.locationAccess;
    final needsLocationSettings =
        access == LocationAccessState.backgroundPermissionRequired ||
        access == LocationAccessState.permissionPermanentlyDenied;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 34, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _BrandMark(size: 48),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تطبيق المناديب',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: AppColors.primary),
                          ),
                          Text(
                            'مطبخ دارنا',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: locationStep
                          ? AppColors.primaryContainer
                          : AppColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      locationStep
                          ? Icons.location_on_outlined
                          : Icons.notifications_active_outlined,
                      color: locationStep
                          ? AppColors.primary
                          : AppColors.secondary,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    locationStep ? 'الخطوة ١ من ٢' : 'الخطوة ٢ من ٢',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: locationStep
                          ? AppColors.primary
                          : AppColors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    locationStep
                        ? 'تفعيل خدمة الموقع (GPS)'
                        : 'تفعيل الإشعارات الفورية',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    locationStep
                        ? 'نستخدم موقعك أثناء الرحلات النشطة فقط لإرسال تحديثات التتبع إلى الخادم.'
                        : 'تصل تحديثات الرحلات عبر الإشعارات داخل التطبيق عندما يكون اتصال الإنترنت متاحاً.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.onSurfaceVariant,
                      height: 1.7,
                    ),
                  ),
                  if (locationStep &&
                      access != LocationAccessState.unknown &&
                      access != LocationAccessState.enabled) ...[
                    const SizedBox(height: 14),
                    _InlineNotice(
                      message: _locationStateMessage(access),
                      icon: Icons.location_disabled_outlined,
                      background: AppColors.warningContainer,
                      foreground: AppColors.onWarningContainer,
                    ),
                  ],
                  const Spacer(),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _requestingLocation
                          ? null
                          : locationStep
                          ? needsLocationSettings
                                ? widget.controller.openLocationSettings
                                : _requestLocation
                          : widget.controller.finishOnboarding,
                      icon: _requestingLocation
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.onPrimary,
                              ),
                            )
                          : Icon(
                              locationStep
                                  ? needsLocationSettings
                                        ? Icons.settings_outlined
                                        : Icons.my_location
                                  : Icons.check,
                            ),
                      label: Text(
                        locationStep
                            ? needsLocationSettings
                                  ? 'فتح إعدادات الموقع'
                                  : 'السماح بالوصول للموقع'
                            : 'المتابعة للرئيسية',
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      if (locationStep) {
                        setState(() => _step = 1);
                      } else {
                        widget.controller.finishOnboarding();
                      }
                    },
                    child: Text(locationStep ? 'لاحقاً' : 'تخطي الآن'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DriverHomeShell extends StatefulWidget {
  const DriverHomeShell({required this.controller, super.key});

  final DriverAppController controller;

  @override
  State<DriverHomeShell> createState() => _DriverHomeShellState();
}

class _DriverHomeShellState extends State<DriverHomeShell> {
  int _selectedIndex = 0;

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
    if (index == 2) {
      unawaited(widget.controller.loadNotifications());
    }
    if (index == 3) {
      unawaited(widget.controller.refreshProfile());
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        controller: widget.controller,
        onOpenTrips: () => _selectTab(1),
        onOpenNotifications: () => _selectTab(2),
      ),
      TripsScreen(controller: widget.controller),
      NotificationsScreen(controller: widget.controller),
      ProfileScreen(controller: widget.controller),
    ];

    return Scaffold(
      backgroundColor: AppColors.surfaceLow,
      body: SafeArea(child: screens[_selectedIndex]),
      bottomNavigationBar: _DriverNavigationBar(
        currentIndex: _selectedIndex,
        unreadCount: widget.controller.unreadNotificationCount,
        onTap: _selectTab,
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.controller,
    required this.onOpenTrips,
    required this.onOpenNotifications,
    super.key,
  });

  final DriverAppController controller;
  final VoidCallback onOpenTrips;
  final VoidCallback onOpenNotifications;

  void _openStandaloneDelivery(BuildContext context, DriverDelivery delivery) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => DeliveryDetailsScreen(
          controller: controller,
          deliveryId: delivery.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = controller.driver;
    final activeTrip = controller.activeTrip;
    final nextTrip = controller.trips
        .where((trip) => trip.status == 'PLANNED')
        .firstOrNull;
    final latestNotification = controller.notifications.firstOrNull;

    return RefreshIndicator(
      onRefresh: controller.refreshOperationalData,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.deepEvergreen,
                  foregroundColor: AppColors.onDeepEvergreen,
                  child: Text(_initial(profile?.name)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'أهلاً، ${profile?.name ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        profile?.branchName ?? 'فرع غير محدد',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                _StatusPill(
                  label:
                      controller.locationAccess == LocationAccessState.enabled
                      ? 'GPS مفعل'
                      : 'GPS غير مفعل',
                  color:
                      controller.locationAccess == LocationAccessState.enabled
                      ? AppColors.successContainer
                      : AppColors.warningContainer,
                  textColor:
                      controller.locationAccess == LocationAccessState.enabled
                      ? AppColors.onSuccessContainer
                      : AppColors.onWarningContainer,
                  icon: Icons.location_on_outlined,
                ),
              ],
            ),
          ),
          if (controller.errorMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _ErrorBanner(
                message: controller.errorMessage!,
                onRetry: controller.refreshOperationalData,
              ),
            ),
          if (controller.actionMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: _InlineNotice(
                message: controller.actionMessage!,
                icon: Icons.info_outline,
                background: AppColors.warningContainer,
                foreground: AppColors.onWarningContainer,
              ),
            ),
          if (controller.standaloneDeliveries.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Text(
                    'طلبات مسندة خارج رحلة',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 8),
                  _StatusPill(
                    label: '${controller.standaloneDeliveries.length} طلب',
                    color: AppColors.primaryContainer,
                    textColor: AppColors.onPrimaryContainer,
                  ),
                ],
              ),
            ),
            ...controller.standaloneDeliveries.map(
              (delivery) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: _StandaloneDeliveryCard(
                  delivery: delivery,
                  onTap: () => _openStandaloneDelivery(context, delivery),
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: activeTrip == null
                ? _NoActiveTripCard()
                : _ActiveTripCard(
                    trip: activeTrip,
                    onOpen: () => _openTrip(context, controller, activeTrip.id),
                    onMap: activeTrip.nextStop?.delivery == null
                        ? null
                        : () => _openRoute(
                            context,
                            activeTrip,
                            activeTrip.nextStop!.delivery!,
                          ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    label: 'محطات مكتملة',
                    value: activeTrip == null
                        ? '—'
                        : '${activeTrip.completedStopCount}',
                    icon: Icons.task_alt,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricCard(
                    label: 'محطات متبقية',
                    value: activeTrip == null
                        ? '—'
                        : '${activeTrip.activeStops.length - activeTrip.completedStopCount}',
                    icon: Icons.route_outlined,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
            child: Row(
              children: [
                Text(
                  'الرحلة القادمة',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onOpenTrips,
                  child: const Text('كل الرحلات'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: nextTrip == null
                ? const _EmptyCard(
                    icon: Icons.schedule,
                    title: 'لا توجد رحلة مجدولة',
                    detail: 'ستظهر هنا الرحلات التي يسندها الفرع إليك.',
                  )
                : _TripListCard(
                    trip: nextTrip,
                    onTap: () => _openTrip(context, controller, nextTrip.id),
                  ),
          ),
          if (latestNotification != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(
                'آخر تنبيه',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _NotificationCard(
                notification: latestNotification,
                onTap: onOpenNotifications,
              ),
            ),
          ],
          if (controller.isRefreshing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.primary,
              ),
            ),
        ],
      ),
    );
  }
}

class TripsScreen extends StatefulWidget {
  const TripsScreen({required this.controller, super.key});

  final DriverAppController controller;

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  bool _showHistory = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final currentTrips = widget.controller.trips.where((trip) {
      final isActive = trip.status == 'PLANNED' || trip.status == 'IN_PROGRESS';
      final matchesTab = _showHistory ? !isActive : isActive;
      return matchesTab && trip.id.toString().contains(_query);
    }).toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.outlineVariant)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'رحلاتي',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    widget.controller.driver?.branchName ?? '',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: AppColors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  children: [
                    _SegmentButton(
                      label: 'النشطة',
                      selected: !_showHistory,
                      onTap: () => setState(() => _showHistory = false),
                    ),
                    _SegmentButton(
                      label: 'السجل المكتمل',
                      selected: _showHistory,
                      onTap: () => setState(() => _showHistory = true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.controller.refreshOperationalData,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_showHistory) ...[
                  TextField(
                    textDirection: TextDirection.rtl,
                    onChanged: (value) => setState(() => _query = value.trim()),
                    decoration: const InputDecoration(
                      hintText: 'ابحث برقم الرحلة...',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (widget.controller.errorMessage != null)
                  _ErrorBanner(
                    message: widget.controller.errorMessage!,
                    onRetry: widget.controller.refreshOperationalData,
                  ),
                if (currentTrips.isEmpty)
                  _EmptyCard(
                    icon: _showHistory ? Icons.history : Icons.route_outlined,
                    title: _showHistory
                        ? 'لا توجد رحلات في السجل'
                        : 'لا توجد رحلات نشطة حالياً',
                    detail: _showHistory
                        ? 'ستظهر الرحلات بعد تحديث حالتها من الخادم.'
                        : 'ستظهر هنا الرحلات المسندة إلى حسابك.',
                  )
                else
                  ...currentTrips.map(
                    (trip) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _TripListCard(
                        trip: trip,
                        onTap: () =>
                            _openTrip(context, widget.controller, trip.id),
                      ),
                    ),
                  ),
                if (!_showHistory &&
                    widget.controller.standaloneDeliveries.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
                    child: Text(
                      'طلبات مسندة خارج رحلة',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  ...widget.controller.standaloneDeliveries.map(
                    (delivery) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _StandaloneDeliveryCard(
                        delivery: delivery,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) => DeliveryDetailsScreen(
                              controller: widget.controller,
                              deliveryId: delivery.id,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StandaloneDeliveryCard extends StatelessWidget {
  const _StandaloneDeliveryCard({required this.delivery, required this.onTap});

  final DriverDelivery delivery;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final orderLabel = delivery.orderNumber?.isNotEmpty == true
        ? delivery.orderNumber!
        : '${delivery.orderId}';
    final statusLabel = switch (delivery.status) {
      'ASSIGNED' => 'مسند إليك',
      'PICKED_UP' => 'تم الاستلام',
      'ON_THE_WAY' => 'في الطريق',
      _ => delivery.status,
    };

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primaryContainer,
                foregroundColor: AppColors.onPrimaryContainer,
                child: const Icon(Icons.receipt_long_outlined),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'طلب #$orderLabel',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      delivery.customerName.isEmpty
                          ? 'بيانات العميل غير متاحة'
                          : delivery.customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                    if (delivery.address.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        delivery.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: AppColors.outline),
                      ),
                    ],
                    const SizedBox(height: 8),
                    _StatusPill(
                      label: statusLabel,
                      color: AppColors.primaryContainer,
                      textColor: AppColors.onPrimaryContainer,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_left, color: AppColors.outline),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveTripCard extends StatelessWidget {
  const _ActiveTripCard({
    required this.trip,
    required this.onOpen,
    required this.onMap,
  });

  final DeliveryTrip trip;
  final VoidCallback onOpen;
  final VoidCallback? onMap;

  @override
  Widget build(BuildContext context) {
    final stop = trip.nextStop;
    final delivery = stop?.delivery;
    final totalStops = trip.activeStops.length;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.deepEvergreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.circle, size: 10, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                trip.status == 'IN_PROGRESS'
                    ? 'رحلة نشطة'
                    : 'رحلة بانتظار البدء',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.onDeepEvergreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '#${trip.id}',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: AppColors.outlineVariant),
              ),
              const Spacer(),
              Text(
                totalStops == 0
                    ? 'لا توجد محطات'
                    : '${stop?.sequence ?? 0} / $totalStops',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: AppColors.onDeepEvergreen),
              ),
            ],
          ),
          if (totalStops > 0) ...[
            const SizedBox(height: 14),
            Row(
              children: trip.activeStops.map((item) {
                final color = item.isCompleted
                    ? AppColors.success
                    : item.id == stop?.id
                    ? AppColors.primary
                    : Colors.white24;
                return Expanded(
                  child: Container(
                    height: 5,
                    margin: const EdgeInsetsDirectional.only(end: 5),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            delivery == null
                ? 'لا توجد محطة تالية'
                : 'الوجهة الحالية • طلب #${_orderNumber(delivery)}',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.outlineVariant),
          ),
          const SizedBox(height: 5),
          Text(
            delivery?.address.isNotEmpty == true
                ? delivery!.address
                : 'العنوان غير متوفر',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.onDeepEvergreen,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (delivery != null) ...[
            const SizedBox(height: 4),
            Text(
              delivery.customerName,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.outlineVariant),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.route_outlined),
                  label: const Text('تفاصيل الرحلة'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: onMap,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.onDeepEvergreen,
                    side: const BorderSide(color: Colors.white30),
                  ),
                  child: const Text('الملاحة'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TripListCard extends StatelessWidget {
  const _TripListCard({required this.trip, required this.onTap});

  final DeliveryTrip trip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stop = trip.nextStop;
    final status = _tripStatus(trip.status);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            border: Border.all(
              color: trip.status == 'IN_PROGRESS'
                  ? AppColors.primary
                  : AppColors.outlineVariant,
              width: trip.status == 'IN_PROGRESS' ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '#${trip.id}',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 10),
                  _StatusPill(
                    label: status.$1,
                    color: status.$2,
                    textColor: status.$3,
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_left, color: AppColors.outline),
                ],
              ),
              const SizedBox(height: 13),
              Text(
                stop?.delivery?.address.isNotEmpty == true
                    ? stop!.delivery!.address
                    : 'محطات الرحلة: ${trip.activeStops.length}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    '${trip.activeStops.length} محطات • ${trip.completedStopCount} مكتملة',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: AppColors.onSurfaceVariant),
                  ),
                  const Spacer(),
                  Text(
                    trip.startedAt == null
                        ? 'التفاصيل'
                        : _formatTime(trip.startedAt!),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DriverNavigationBar extends StatelessWidget {
  const _DriverNavigationBar({
    required this.currentIndex,
    required this.unreadCount,
    required this.onTap,
  });

  final int currentIndex;
  final int unreadCount;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_outlined, 'الرئيسية'),
    (Icons.route_outlined, 'رحلاتي'),
    (Icons.notifications_none_outlined, 'الإشعارات'),
    (Icons.person_outline, 'حسابي'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 66,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: Row(
        children: List.generate(_items.length, (index) {
          final selected = currentIndex == index;
          final item = _items[index];
          return Expanded(
            child: InkWell(
              onTap: () => onTap(index),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 17,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(
                          item.$1,
                          color: selected
                              ? AppColors.primary
                              : AppColors.onSurfaceVariant,
                          size: 22,
                        ),
                      ),
                      if (index == 2 && unreadCount > 0)
                        PositionedDirectional(
                          top: -5,
                          end: -4,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 16),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            height: 16,
                            decoration: const BoxDecoration(
                              color: AppColors.error,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              unreadCount > 99 ? '99+' : '$unreadCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.$2,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: selected
                          ? AppColors.primary
                          : AppColors.onSurfaceVariant,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: AppColors.onSurfaceVariant),
                ),
              ),
              Icon(icon, size: 19, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: selected
                  ? AppColors.onSurface
                  : AppColors.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.textColor,
    this.icon,
  });

  final String label;
  final Color color;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: textColor, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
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
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: AppColors.outline),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceVariant, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _NoActiveTripCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const _EmptyCard(
      icon: Icons.route_outlined,
      title: 'لا توجد رحلات نشطة حالياً',
      detail: 'ستظهر تفاصيل الرحلة والمحطات بعد إسنادها من الفرع.',
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({
    required this.message,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final String message;
  final IconData icon;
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
                  ?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _InlineNotice(
      message: '$message  •  اسحب للتحديث أو حاول مرة أخرى.',
      icon: Icons.cloud_off_outlined,
      background: AppColors.errorContainer,
      foreground: AppColors.onErrorContainer,
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.two_wheeler,
        size: size * .55,
        color: AppColors.onPrimary,
      ),
    );
  }
}

class SupportResetDialog extends StatelessWidget {
  const SupportResetDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.support_agent, color: AppColors.primary),
      title: const Text('استعادة كلمة المرور'),
      content: const Text(
        'لأسباب أمنية، تتم إعادة تعيين كلمة المرور من خلال مشرف التوصيل في الفرع.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('حسناً'),
        ),
      ],
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final DriverNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.outlineVariant),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              if (!notification.isRead)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsetsDirectional.only(end: 9),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      notification.displayMessage,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (notification.createdAt != null) ...[
                const SizedBox(width: 8),
                Text(
                  _formatTime(notification.createdAt!),
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: AppColors.outline),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _initial(String? name) {
  final normalized = name?.trim() ?? '';
  return normalized.isEmpty ? 'م' : String.fromCharCode(normalized.runes.first);
}

String _locationStateMessage(LocationAccessState state) {
  return switch (state) {
    LocationAccessState.permissionPermanentlyDenied => 'إذن الموقع مرفوض نهائياً. فعّله من إعدادات التطبيق لمشاركة موقعك أثناء الرحلة.',
    LocationAccessState.backgroundPermissionRequired =>
      'يلزم السماح بالموقع طوال الوقت لتتبع الرحلات في الخلفية.',
    LocationAccessState.permissionDenied =>
      'لم يتم السماح بإذن الموقع. يمكنك تفعيله لاحقاً من إعدادات الجهاز.',
    LocationAccessState.servicesDisabled =>
      'خدمة الموقع متوقفة على الجهاز. فعّل GPS للمتابعة.',
    LocationAccessState.unknown => 'حالة إذن الموقع غير معروفة.',
    LocationAccessState.enabled => 'إذن الموقع مفعل.',
  };
}

(String, Color, Color) _tripStatus(String status) {
  return switch (status) {
    'IN_PROGRESS' => (
      'قيد التوصيل',
      AppColors.primaryContainer,
      AppColors.onPrimaryContainer,
    ),
    'PLANNED' => (
      'بانتظار البدء',
      AppColors.warningContainer,
      AppColors.onWarningContainer,
    ),
    'COMPLETED' => (
      'مكتملة',
      AppColors.successContainer,
      AppColors.onSuccessContainer,
    ),
    'CANCELLED' => (
      'ملغاة',
      AppColors.errorContainer,
      AppColors.onErrorContainer,
    ),
    _ => ('غير معروفة', AppColors.surfaceContainer, AppColors.onSurfaceVariant),
  };
}

String _orderNumber(DriverDelivery delivery) {
  final orderNumber = delivery.orderNumber;
  return orderNumber == null || orderNumber.isEmpty
      ? '${delivery.orderId}'
      : orderNumber;
}

String _formatTime(DateTime time) {
  final local = time.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'م' : 'ص';
  return '$hour:$minute $period';
}

Future<void> _openTrip(
  BuildContext context,
  DriverAppController controller,
  int tripId,
) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) =>
          TripDetailsScreen(controller: controller, tripId: tripId),
    ),
  );
}

Future<void> _openRoute(
  BuildContext context,
  DeliveryTrip trip,
  DriverDelivery delivery,
) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => RouteScreen(trip: trip, delivery: delivery),
    ),
  );
}

void showAppError(BuildContext context, Object error) {
  final message = error is ApiException ? error.userMessage : error.toString();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
