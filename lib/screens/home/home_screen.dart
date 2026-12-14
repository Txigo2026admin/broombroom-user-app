import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widgets/booking_card.dart';
import 'widgets/banners_section.dart';
import 'widgets/expert_section.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/pet_cab_banner.dart';
import 'widgets/airport_booking_card.dart';
import 'widgets/local_booking_card.dart';
import 'widgets/experience_review_card.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../account/account_screen.dart';

class HomeScreen extends StatefulWidget {
  final String phoneNumber;
  final int initialNavIndex;
  const HomeScreen({
    super.key,
    this.phoneNumber = '919243424225',
    this.initialNavIndex = 0,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  late int _selectedNavIndex;
  bool _isOneWay = true;
  String? _prefilledFrom;
  String? _prefilledTo;
  double? _prefilledFromLat;
  double? _prefilledFromLng;
  double? _prefilledToLat;
  double? _prefilledToLng;
  String? _prefilledStartDate;
  String? _prefilledStartTime;
  String? _prefilledEndDate;
  String? _prefilledEndTime;
  WalletData _walletData = WalletData.empty();
  bool _hasUnreadWalletNotif = false;
  List<AppNotification> _unseenAdminNotifs = [];

  bool get _hasAnyUnreadNotif =>
      _hasUnreadWalletNotif || _unseenAdminNotifs.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _selectedNavIndex = widget.initialNavIndex;
    if (_selectedNavIndex == 1) {
      _isOneWay = false;
    }
    _loadNotifications();
    // Show experience review popup if eligible
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndShowReviewPopup();
    });
  }

  Future<void> _loadNotifications() async {
    await Future.wait([
      _loadWalletNotifications(),
      _loadAdminNotifications(),
    ]);
  }

  Future<List<AppNotification>> _loadAdminNotifications() async {
    try {
      final fetched = await NotificationService.getNotifications(
        phone: widget.phoneNumber,
      );
      final prefs = await SharedPreferences.getInstance();
      final seenIds =
          (prefs.getStringList('seen_admin_notification_ids') ?? []).toSet();
      final unseen =
          fetched.where((n) => n.id.isEmpty || !seenIds.contains(n.id)).toList();
      if (!mounted) return unseen;
      setState(() {
        _unseenAdminNotifs = unseen;
      });
      return unseen;
    } catch (_) {
      return [];
    }
  }

  Future<void> _markAdminNotificationsSeen(List<AppNotification> list) async {
    if (list.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final seenIds =
          (prefs.getStringList('seen_admin_notification_ids') ?? []).toSet();
      for (final n in list) {
        if (n.id.isNotEmpty) seenIds.add(n.id);
      }
      await prefs.setStringList(
        'seen_admin_notification_ids',
        seenIds.toList(),
      );
      if (mounted) {
        setState(() => _unseenAdminNotifs = []);
      }
    } catch (_) {}
  }

  Future<bool> _loadWalletNotifications() async {
    try {
      final wallet = await WalletService.getWallet(phone: widget.phoneNumber);
      final prefs = await SharedPreferences.getInstance();
      final lastSeenId = prefs.getString('last_seen_wallet_txn_id') ?? '';
      final latestId =
          wallet.transactions.isNotEmpty ? wallet.transactions.first.id : '';
      final bool hasCreditTxn =
          wallet.transactions.isNotEmpty && wallet.transactions.first.isCredit;
      final bool hasNew =
          (latestId.isNotEmpty && latestId != lastSeenId && hasCreditTxn) ||
          (wallet.transactions.isEmpty &&
              wallet.balance > 0 &&
              lastSeenId != 'bal_${wallet.balance.toStringAsFixed(0)}');
      if (!mounted) return hasNew;
      setState(() {
        _walletData = wallet;
        _hasUnreadWalletNotif = hasNew;
      });
      return hasNew;
    } catch (_) {
      return false;
    }
  }

  Future<void> _markWalletNotificationsSeen(WalletData wallet) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (wallet.transactions.isNotEmpty) {
        await prefs.setString(
          'last_seen_wallet_txn_id',
          wallet.transactions.first.id,
        );
      } else if (wallet.balance > 0) {
        await prefs.setString(
          'last_seen_wallet_txn_id',
          'bal_${wallet.balance.toStringAsFixed(0)}',
        );
      }
      if (mounted && _hasUnreadWalletNotif) {
        setState(() => _hasUnreadWalletNotif = false);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onPackageSelected({
    required String fromCity,
    required String toCity,
    required String startDate,
    required String startTime,
    String? endDate,
    String? endTime,
    double? fromLat,
    double? fromLng,
  }) {
    setState(() {
      _selectedNavIndex = 1; // Round Trip Outstation
      _isOneWay = false;
      _prefilledFrom = fromCity.isNotEmpty ? fromCity : _prefilledFrom;
      _prefilledTo = toCity;
      _prefilledFromLat = fromLat ?? _prefilledFromLat;
      _prefilledFromLng = fromLng ?? _prefilledFromLng;
      _prefilledStartDate = startDate;
      _prefilledStartTime = startTime;
      _prefilledEndDate = endDate;
      _prefilledEndTime = endTime;
    });

    // Smoothly scroll to the Search Bar at top of the page
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _checkAndShowReviewPopup() {
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      ExperienceReviewCard.checkAndShowPopup(context);
    });
  }

  String _getAppBarTitle() {
    switch (_selectedNavIndex) {
      case 2:
        return 'Local Rentals';
      case 3:
        return 'Airport Cabs';
      default:
        return 'BroomBoom Cabs';
    }
  }

  String _getAppBarSubtitle() {
    switch (_selectedNavIndex) {
      case 2:
        return 'Hourly packages for your city';
      case 3:
        return 'On-time airport transfers';
      default:
        return 'Ride anywhere, anytime';
    }
  }

  IconData _getAppBarIcon() {
    switch (_selectedNavIndex) {
      case 2:
        return Icons.location_city_rounded;
      case 3:
        return Icons.flight_takeoff_rounded;
      default:
        return Icons.local_taxi_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBgMid,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(78),
        child: _buildAppBar(context),
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 24),
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            _buildBookingCard(),
            PetCabBanner(phoneNumber: widget.phoneNumber),
            const SizedBox(height: 4),
            BannersSection(onPackageSelected: _onPackageSelected),
            const SizedBox(height: 4),
            const ExpertSection(),
          ],
        ),
      ),
      bottomNavigationBar: HomeBottomNav(
        selectedIndex: _selectedNavIndex,
        onTap: (index) {
          setState(() {
            _selectedNavIndex = index;
            if (index == 0) {
              _isOneWay = true;
            } else if (index == 1) {
              _isOneWay = false;
            }
          });
        },
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────
  //  Beautiful branded AppBar
  // ───────────────────────────────────────────────────────────────────
  Widget _buildAppBar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFFFFBF2)],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
        border: Border(
          bottom: BorderSide(
            color: kInputBorder.withValues(alpha: 0.55),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: kAmber.withValues(alpha: 0.14),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: Row(
            children: [
              // ── Brand Logo Tile ──────────────────────────────────
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: kAmber.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Image.asset(
                    'assets/images/logo.png',
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder:
                        (context, error, stackTrace) => Container(
                          decoration: BoxDecoration(
                            gradient: kPrimaryGradient,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(_getAppBarIcon(), color: kInk, size: 22),
                        ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // ── Title + dynamic subtitle ──────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder:
                          (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.3),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                      child: Text(
                        _getAppBarTitle(),
                        key: ValueKey<String>(_getAppBarTitle()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: kInk,
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                          letterSpacing: -0.4,
                          height: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: Text(
                        _getAppBarSubtitle(),
                        key: ValueKey<String>(_getAppBarSubtitle()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: kInkSoft,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // ── Notification bell with amber dot ──────────────
              _CircleIconButton(
                icon: Icons.notifications_none_rounded,
                onTap: () => _showTopNotifications(context),
                showDot: _hasAnyUnreadNotif,
              ),
              const SizedBox(width: 8),

              // ── Profile avatar with gradient ring ─────────────
              _ProfileAvatar(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) =>
                              AccountScreen(phoneNumber: widget.phoneNumber),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showTopNotifications(BuildContext context) async {
    final results = await Future.wait([
      _loadWalletNotifications(),
      _loadAdminNotifications(),
    ]);
    if (!context.mounted) return;

    final bool hasNewWallet = results[0] as bool;
    final List<AppNotification> adminNotifs =
        results[1] as List<AppNotification>;
    final bool showWalletAdded = hasNewWallet || _hasUnreadWalletNotif;
    final bool hasAny = showWalletAdded || adminNotifs.isNotEmpty;

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Notifications',
      barrierColor: Colors.black.withValues(alpha: 0.25),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 70, 16, 0),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(
                    maxWidth: 360,
                    maxHeight: 340,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFFFFFF), Color(0xFFFFFBF2)],
                    ),
                    border: Border.all(
                      color: kInputBorder.withValues(alpha: 0.8),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: kAmber.withValues(alpha: 0.16),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!hasAny)
                        _buildTopNotifRow(
                          icon: Icons.notifications_off_outlined,
                          title: 'No new notifications',
                          isHighlight: false,
                          onClose: () => Navigator.pop(dialogCtx),
                        )
                      else
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (showWalletAdded)
                                  _buildTopNotifRow(
                                    icon: Icons.account_balance_wallet_rounded,
                                    title: 'Wallet coupon added',
                                    isHighlight: true,
                                    onClose: () => Navigator.pop(dialogCtx),
                                  ),
                                for (int i = 0; i < adminNotifs.length; i++) ...[
                                  if (showWalletAdded || i > 0)
                                    Divider(
                                      height: 14,
                                      color: kInputBorder.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                  _buildTopNotifRow(
                                    icon: Icons.notifications_active_rounded,
                                    title: adminNotifs[i].title,
                                    subtitle: adminNotifs[i].message,
                                    isHighlight: false,
                                    isAmber: true,
                                    onClose:
                                        (!showWalletAdded && i == 0)
                                            ? () => Navigator.pop(dialogCtx)
                                            : null,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, secAnim, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.25),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: FadeTransition(opacity: anim, child: child),
        );
      },
    );

    if (showWalletAdded) {
      await _markWalletNotificationsSeen(_walletData);
    }
    if (adminNotifs.isNotEmpty) {
      await _markAdminNotificationsSeen(adminNotifs);
    }
  }

  Widget _buildTopNotifRow({
    required IconData icon,
    required String title,
    String subtitle = '',
    required bool isHighlight,
    bool isAmber = false,
    VoidCallback? onClose,
  }) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient:
                isHighlight
                    ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF66BB6A), Color(0xFF2E7D32)],
                    )
                    : (isAmber ? kPrimaryGradient : null),
            color: (isHighlight || isAmber) ? null : kAmberSoft,
            border:
                (isHighlight || isAmber)
                    ? null
                    : Border.all(color: kInputBorder),
          ),
          child: Icon(
            icon,
            color:
                isHighlight
                    ? Colors.white
                    : (isAmber ? kInk : kInkSoft),
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  color: kInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.1,
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: kInkSoft,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onClose != null) ...[
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onClose,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: kCardBg,
                shape: BoxShape.circle,
                border: Border.all(color: kInputBorder),
              ),
              child: const Icon(
                Icons.close_rounded,
                color: kInkSoft,
                size: 14,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBookingCard() {
    switch (_selectedNavIndex) {
      case 2:
        return LocalBookingCard(phoneNumber: widget.phoneNumber);
      case 3:
        return AirportBookingCard(phoneNumber: widget.phoneNumber);
      default:
        return BookingCard(
          key: ValueKey(
            'booking_card_$_selectedNavIndex$_isOneWay$_prefilledFrom$_prefilledTo$_prefilledStartDate',
          ),
          isOneWay: _isOneWay,
          onToggle: (val) => setState(() => _isOneWay = val),
          phoneNumber: widget.phoneNumber,
          initialFrom: _prefilledFrom,
          initialTo: _prefilledTo,
          initialFromLat: _prefilledFromLat,
          initialFromLng: _prefilledFromLng,
          initialToLat: _prefilledToLat,
          initialToLng: _prefilledToLng,
          initialStartDate: _prefilledStartDate,
          initialStartTime: _prefilledStartTime,
          initialEndDate: _prefilledEndDate,
          initialEndTime: _prefilledEndTime,
        );
    }
  }
}

// ─────────────────────────────────────────────────────────────────────
//  Reusable AppBar action widgets
// ─────────────────────────────────────────────────────────────────────

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.showDot = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: kCardBg,
              shape: BoxShape.circle,
              border: Border.all(color: kInputBorder, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: kAmber.withValues(alpha: 0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: kInk, size: 22),
          ),
          if (showDot)
            Positioned(
              top: 8,
              right: 9,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: kAmberDeep,
                  shape: BoxShape.circle,
                  border: Border.all(color: kCardBg, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: kPrimaryGradient,
          boxShadow: [
            BoxShadow(
              color: kAmber.withValues(alpha: 0.4),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: kAmberSoft,
            shape: BoxShape.circle,
            border: Border.all(color: kCardBg, width: 2),
          ),
          child: const Icon(Icons.person_rounded, color: kAmberDeep, size: 22),
        ),
      ),
    );
  }
}
