import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
// import 'package_booking_dialog.dart';
import '../../../data/services/booking_service.dart';
import '../../../theme/app_theme.dart';

class BannersSection extends StatelessWidget {
  final void Function({
    required String fromCity,
    required String toCity,
    required String startDate,
    required String startTime,
    String? endDate,
    String? endTime,
    double? fromLat,
    double? fromLng,
  })? onPackageSelected;

  const BannersSection({super.key, this.onPackageSelected});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _buildBannerItem(
            context,
            'CHARDHAM CAB PACKAGES',
            'assets/images/chardham_banner.png',
          ),
          const SizedBox(width: 14),
          _buildBannerItem(
            context,
            'EXPLORE THE BEACHES',
            'assets/images/beach_banner.png',
          ),
        ],
      ),
    );
  }

  static DateTime _getInitialStartTime() {
    final now = DateTime.now();
    // Outstation package tour: 1 hour after current time, rounded to next 15 mins
    final minTime = now.add(const Duration(hours: 1));
    final int remainder = minTime.minute % 15;
    final int minutesToAdd = remainder == 0 ? 0 : (15 - remainder);
    final rounded = minTime.add(Duration(minutes: minutesToAdd));
    return DateTime(
      rounded.year,
      rounded.month,
      rounded.day,
      rounded.hour,
      rounded.minute,
    );
  }

  Widget _buildBannerItem(BuildContext context, String title, String imageUrl) {
    return GestureDetector(
      onTap: () {
        // Commented out PackageBookingDialog card for now; redirect directly to main search bar
        /*
        showDialog(
          context: context,
          builder:
              (context) => PackageBookingDialog(
                packageName: title,
                onExplore: onPackageSelected,
              ),
        );
        */
        final isChardham =
            title.toLowerCase().contains('chardham') ||
            title.toLowerCase().contains('dham');
        final startDt = _getInitialStartTime();
        final endDt = startDt.add(Duration(days: isChardham ? 3 : 4));
        final fromCity = isChardham ? 'Haridwar' : 'Kolkata';
        final toCity = isChardham ? 'Yamunotri (1 DHAM)' : 'Goa Beach Circuit';
        final sDate = DateFormat('dd-MM-yyyy').format(startDt);
        final sTime = DateFormat('hh:mm a').format(startDt);
        final eDate = DateFormat('dd-MM-yyyy').format(endDt);
        final eTime = DateFormat('hh:mm a').format(endDt);

        BookingService.recordSearchLead(
          pickupAddress: fromCity,
          dropAddress: toCity,
          fromCity: fromCity,
          toCity: toCity,
          serviceType: 'outstation-roundtrip',
          wayType: 'Round Way',
          pickupDate: sDate,
          pickupTime: sTime,
          returnDate: eDate,
          returnTime: eTime,
          rentalPackage: title,
          source: 'BroomBoom App (Package Banner - $title)',
        );

        onPackageSelected?.call(
          fromCity: fromCity,
          toCity: toCity,
          startDate: sDate,
          startTime: sTime,
          endDate: eDate,
          endTime: eTime,
        );
      },
      child: Container(
        width: 290,
        height: 154,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFF2C3E50), Color(0xFF1A1A24)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: kInputBorder.withValues(alpha: 0.8)),
          boxShadow: [
            BoxShadow(
              color: kAmber.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
          image: DecorationImage(
            image: AssetImage(imageUrl),
            fit: BoxFit.cover,
            onError: (exception, stackTrace) {},
            colorFilter: ColorFilter.mode(
              Colors.black.withValues(alpha: 0.35),
              BlendMode.darken,
            ),
          ),
        ),
        padding: const EdgeInsets.all(18),
        alignment: Alignment.bottomLeft,
        child: Text(
          title,
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
            letterSpacing: 0.3,
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
