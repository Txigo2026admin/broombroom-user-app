import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'widgets/booking_card.dart';
import 'widgets/banners_section.dart';
import 'widgets/expert_section.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/pet_cab_banner.dart';
import 'widgets/airport_booking_card.dart';
import 'widgets/local_booking_card.dart';
import 'widgets/experience_review_card.dart';
import '../../theme/app_theme.dart';
import '../account/account_screen.dart';

class HomeScreen extends StatefulWidget {
  final String phoneNumber;
  final int initialNavIndex;
  final bool showReviewOnInit;
  const HomeScreen({
    super.key,
    this.phoneNumber = '919243424225',
    this.initialNavIndex = 0,
    this.showReviewOnInit = false,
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

  @override
  void initState() {
    super.initState();
    _selectedNavIndex = widget.initialNavIndex;
    if (_selectedNavIndex == 1) {
      _isOneWay = false;
    }
    // Show experience review popup only when returning from a booking page
    if (widget.showReviewOnInit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkAndShowReviewPopup();
      });
    }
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
            const SizedBox(height: 8),
            PetCabBanner(phoneNumber: widget.phoneNumber),
            const SizedBox(height: 8),
            BannersSection(onPackageSelected: _onPackageSelected),
            const SizedBox(height: 8),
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
                onTap: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (sheetContext) => Container(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.65,
                      ),
                      decoration: const BoxDecoration(
                        color: kCardBg,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 10),
                            Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: kInputBorder,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Notifications',
                                      style: GoogleFonts.outfit(
                                        color: kInk,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Close notifications',
                                    onPressed: () => Navigator.pop(sheetContext),
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                                ],
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(20, 24, 20, 32),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.notifications_off_outlined,
                                    color: kInkSoft,
                                    size: 44,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'You have no notifications',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: kInkSoft,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
                showDot: true,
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
