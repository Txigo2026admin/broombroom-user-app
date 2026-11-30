import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/services/booking_service.dart';
import '../../data/models/booking.dart';
import '../../theme/app_theme.dart';
import '../booking/booking_support_screen.dart';

class BookingsScreen extends StatefulWidget {
  final String? phoneNumber;
  const BookingsScreen({super.key, this.phoneNumber});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  int _selectedTab = 0;
  List<Booking> _allBookings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchBookings();
  }

  Future<void> _fetchBookings() async {
    try {
      final bookings = await BookingService.getMyBookings(
        mobile: widget.phoneNumber,
      );
      if (!mounted) return;
      setState(() {
        _allBookings = bookings;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<Booking> get _filteredBookings {
    return _allBookings.where((b) {
      final s = (b.status ?? '').trim().toLowerCase();
      if (_selectedTab == 0) {
        // Upcoming: pending, confirmed, assigned, scheduled, etc.
        return s == 'pending' ||
            s == 'confirmed' ||
            s == 'assigned' ||
            s == 'scheduled' ||
            s == 'upcoming' ||
            (s != 'completed' &&
                s != 'cancelled' &&
                s != 'canceled' &&
                s != 'ongoing');
      } else if (_selectedTab == 1) {
        // Current: ongoing, in-progress, active, arrived, started, or confirmed
        return s == 'ongoing' ||
            s == 'in-progress' ||
            s == 'inprogress' ||
            s == 'started' ||
            s == 'active' ||
            s == 'arrived' ||
            s == 'confirmed';
      } else {
        // History: completed, cancelled, canceled, failed, rejected
        return s == 'completed' ||
            s == 'cancelled' ||
            s == 'canceled' ||
            s == 'failed' ||
            s == 'rejected';
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBgMid,
      appBar: AppBar(
        backgroundColor: kCardBg,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: kInk),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'My Bookings',
          style: GoogleFonts.outfit(
            color: kInk,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: kInk),
            tooltip: 'Refresh bookings',
            onPressed: () {
              setState(() => _isLoading = true);
              _fetchBookings();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // Background Decorative Footer
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Image.asset(
              'assets/images/mandala_footer.png',
              fit: BoxFit.cover,
              color: kAmber.withValues(alpha: 0.06),
              colorBlendMode: BlendMode.dstIn,
            ),
          ),
          // Content
          Positioned.fill(
            child: Column(
              children: [
                const SizedBox(height: 16),
                // Custom Tab Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: kInputBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kInputBorder),
                    ),
                    child: Row(
                      children: [
                        _buildTab(0, 'Upcoming'),
                        _buildTab(1, 'Current'),
                        _buildTab(2, 'History'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child:
                      _isLoading
                          ? const Center(
                            child: CircularProgressIndicator(color: kAmberDeep),
                          )
                          : _filteredBookings.isEmpty
                          ? _buildEmptyState()
                          : _buildBookingsList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingsList() {
    return RefreshIndicator(
      color: kAmberDeep,
      onRefresh: _fetchBookings,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _filteredBookings.length,
        itemBuilder: (context, index) {
          final booking = _filteredBookings[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _buildBookingCard(booking),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      color: kAmberDeep,
      onRefresh: _fetchBookings,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/empty_bookings.png',
                      height: 240,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "No active bookings found",
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Pull down to refresh",
                      style: GoogleFonts.outfit(fontSize: 13, color: kInkSoft),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBookingCard(Booking booking) {
    final String crn =
        (booking.bookingId != null && booking.bookingId!.isNotEmpty)
            ? booking.bookingId!
            : (booking.id ?? 'BB000000');
    final String from = booking.pickupAddress;
    final String to =
        booking.dropAddress.isNotEmpty
            ? booking.dropAddress
            : (booking.rentalPackage ?? booking.serviceType);
    final String date = booking.pickupDate;
    final String time = booking.pickupTime;
    final String status =
        (booking.status != null && booking.status!.isNotEmpty)
            ? booking.status!
            : 'Pending';
    final String cabType = booking.vehicleCategory;
    final String price = '₹${booking.fare.toInt()}';
    final String? driverName = booking.driverName;
    final String? driverNumber = booking.driverNumber;
    final String? carNo = booking.carNo;
    return Container(
      decoration: BoxDecoration(
        color: kCardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kInputBorder),
        boxShadow: kCardShadow(),
      ),
      child: Column(
        children: [
          // CRN and Status
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: kInputBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
              border: Border(
                bottom: BorderSide(color: kInputBorder.withValues(alpha: 0.6)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  crn,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    color: kAmberDeep,
                    fontSize: 14,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: kAmberSoft,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: kInputBorder),
                  ),
                  child: Text(
                    status,
                    style: GoogleFonts.outfit(
                      color: kInk,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Route Details
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Column(
                      children: [
                        const Icon(Icons.circle, size: 10, color: kAmber),
                        Container(height: 32, width: 2, color: kInputBorder),
                        const Icon(
                          Icons.location_on_rounded,
                          size: 16,
                          color: kAmberDeep,
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            from,
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: kInk,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            to,
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: kInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          date,
                          style: GoogleFonts.outfit(
                            color: kInkSoft,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          time,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: kInk,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Divider(color: kInputBorder.withValues(alpha: 0.6)),
                ),
                // Cab and Price
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.directions_car_filled_rounded,
                          color: kAmberDeep,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          cabType,
                          style: GoogleFonts.outfit(
                            color: kInk,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      price,
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: kAmberDeep,
                      ),
                    ),
                  ],
                ),
                if (driverName != null && driverName.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: kInputBorder.withValues(alpha: 0.6)),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: kAmberSoft,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: kInputBorder),
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          color: kAmberDeep,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              driverName,
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: kInk,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${driverNumber ?? ''} • ${carNo ?? ''}',
                              style: GoogleFonts.outfit(
                                color: kInkSoft,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: kAmberSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kInputBorder),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _showBookingDetails(booking),
                            borderRadius: BorderRadius.circular(14),
                            child: Center(
                              child: Text(
                                'View Details',
                                style: GoogleFonts.outfit(
                                  color: kInk,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => BookingSupportScreen(
                                    booking: booking,
                                    bookingId: crn,
                                    pickupAddress: from,
                                    dropAddress: to,
                                    date: date,
                                    time: time,
                                    status: status,
                                    vehicleCategory: cabType,
                                  ),
                            ),
                          );
                        },
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: kPrimaryGradient,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: kAmber.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              'Support',
                              style: GoogleFonts.outfit(
                                color: kInk,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(int index, String label) {
    bool isSelected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            gradient:
                isSelected
                    ? const LinearGradient(colors: [Color(0xFFFFD54F), kAmber])
                    : null,
            color: isSelected ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow:
                isSelected
                    ? [
                      BoxShadow(
                        color: kAmber.withValues(alpha: 0.25),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                    : [],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.outfit(
              color: isSelected ? kInk : kInkSoft,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  void _showBookingDetails(Booking booking) {
    final String bookingId =
        (booking.bookingId != null && booking.bookingId!.isNotEmpty)
            ? booking.bookingId!
            : (booking.id ?? 'N/A');
    final String status =
        (booking.status != null && booking.status!.isNotEmpty)
            ? booking.status!
            : 'Pending';
    final List<String> selectedAddons = [];
    if (booking.addons != null) {
      booking.addons!.forEach((key, val) {
        if (key == 'petCount') return;
        if (val == true || val == 'true') {
          if (key == 'petAllowance') {
            selectedAddons.add(
              'Pet Allowance (${booking.petCount > 0 ? booking.petCount : 1})',
            );
          } else {
            selectedAddons.add(key);
          }
        }
      });
    } else if (booking.petFriendly) {
      selectedAddons.add(
        'Pet Allowance (${booking.petCount > 0 ? booking.petCount : 1})',
      );
    }

    final double paid =
        booking.paidAmount > 0 ? booking.paidAmount : booking.advance;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: kCardBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: kInputBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Booking Details',
                                style: GoogleFonts.outfit(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: kInk,
                                ),
                              ),
                              Text(
                                bookingId,
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: kAmberDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: kAmberSoft,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: kInputBorder),
                          ),
                          child: Text(
                            status,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: kInk,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: kInkSoft,
                          ),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    color: kInputBorder.withValues(alpha: 0.7),
                    height: 1,
                  ),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(18),
                      children: [
                        _buildDetailSection('Trip & Route', [
                          _buildDetailRow('Service', booking.serviceType),
                          if (booking.wayType != null &&
                              booking.wayType!.isNotEmpty)
                            _buildDetailRow('Trip Type', booking.wayType!),
                          if (booking.rentalPackage != null &&
                              booking.rentalPackage!.isNotEmpty)
                            _buildDetailRow('Package', booking.rentalPackage!),
                          if (booking.airportTerminal != null &&
                              booking.airportTerminal!.isNotEmpty)
                            _buildDetailRow(
                              'Terminal',
                              booking.airportTerminal!,
                            ),
                          _buildDetailRow('Pickup', booking.pickupAddress),
                          if (booking.dropAddress.isNotEmpty)
                            _buildDetailRow('Drop', booking.dropAddress),
                          if (booking.state.isNotEmpty &&
                              booking.state != 'null')
                            _buildDetailRow('State', booking.state),
                          if (booking.pincode != null &&
                              booking.pincode!.isNotEmpty)
                            _buildDetailRow('Pin Code', booking.pincode!),
                          _buildDetailRow(
                            'Pickup Time',
                            '${booking.pickupDate} | ${booking.pickupTime}',
                          ),
                          if (booking.returnDate != null &&
                              booking.returnDate!.isNotEmpty)
                            _buildDetailRow(
                              'Return Time',
                              '${booking.returnDate} ${booking.returnTime ?? ''}'
                                  .trim(),
                            ),
                          if (booking.distance != null &&
                              booking.distance!.isNotEmpty)
                            _buildDetailRow(
                              'Distance',
                              '${booking.distance} km',
                            ),
                        ]),
                        const SizedBox(height: 12),
                        _buildDetailSection('Vehicle & Customer', [
                          _buildDetailRow(
                            'Cab Category',
                            booking.vehicleCategory,
                          ),
                          if (booking.seater > 0)
                            _buildDetailRow(
                              'Capacity',
                              '${booking.seater} Seater',
                            ),
                          _buildDetailRow('Customer', booking.customerName),
                        ]),
                        if (booking.driverName != null &&
                            booking.driverName!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _buildDetailSection('Driver & Cab', [
                            _buildDetailRow('Driver Name', booking.driverName!),
                            if (booking.driverNumber != null &&
                                booking.driverNumber!.isNotEmpty)
                              _buildDetailRow(
                                'Driver Phone',
                                booking.driverNumber!,
                              ),
                            if (booking.carNo != null &&
                                booking.carNo!.isNotEmpty)
                              _buildDetailRow('Vehicle No.', booking.carNo!),
                          ]),
                        ],
                        if (selectedAddons.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _buildDetailSection('Add-on Services', [
                            _buildDetailRow(
                              'Selected',
                              selectedAddons.join(', '),
                            ),
                          ]),
                        ],
                        const SizedBox(height: 12),
                        _buildDetailSection('Fare & Payment', [
                          _buildDetailRow(
                            'Total Fare',
                            '₹${booking.fare.toStringAsFixed(0)}',
                            highlight: true,
                          ),
                          if (booking.addonAmount > 0)
                            _buildDetailRow(
                              'Add-ons',
                              '₹${booking.addonAmount.toStringAsFixed(0)}',
                            ),
                          _buildDetailRow(
                            'Paid / Advance',
                            '₹${paid.toStringAsFixed(0)}',
                          ),
                          _buildDetailRow(
                            'Due to Driver',
                            '₹${booking.dueFare.toStringAsFixed(0)}',
                          ),
                          if (booking.paymentStatus != null &&
                              booking.paymentStatus!.isNotEmpty)
                            _buildDetailRow(
                              'Payment Status',
                              booking.paymentStatus!,
                            ),
                          if (booking.paymentMethod != null &&
                              booking.paymentMethod!.isNotEmpty)
                            _buildDetailRow(
                              'Payment Method',
                              booking.paymentMethod!,
                            ),
                        ]),
                        if (booking.timeline.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _buildDetailSection(
                            'Status Timeline',
                            booking.timeline
                                .map(
                                  (t) => _buildDetailRow(
                                    t.status.isNotEmpty ? t.status : 'Update',
                                    t.message,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: kAmber,
                              foregroundColor: kInk,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => BookingSupportScreen(
                                        booking: booking,
                                        bookingId: bookingId,
                                        pickupAddress: booking.pickupAddress,
                                        dropAddress: booking.dropAddress,
                                        date: booking.pickupDate,
                                        time: booking.pickupTime,
                                        status: status,
                                        vehicleCategory:
                                            booking.vehicleCategory,
                                      ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.support_agent_rounded,
                              size: 18,
                            ),
                            label: Text(
                              'Need Help with This Booking',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDetailSection(String title, List<Widget> rows) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kInputBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kInputBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: kAmberDeep,
            ),
          ),
          const SizedBox(height: 8),
          ...rows,
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                color: kInkSoft,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                color: highlight ? kAmberDeep : kInk,
                fontWeight: highlight ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
