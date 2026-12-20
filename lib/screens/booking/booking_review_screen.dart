import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/services/booking_service.dart';
import '../../data/services/payment_service.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/addon_service.dart';
import '../../data/models/booking.dart';
import '../../theme/app_theme.dart';
import '../../widgets/booking_steps_bar.dart';
import 'thank_you_screen.dart';
import 'payment_pending_screen.dart';
import 'widgets/instant_discount_dialog.dart';

class BookingReviewScreen extends StatefulWidget {
  final String from;
  final String to;
  final double? fromLat;
  final double? fromLng;
  final double? toLat;
  final double? toLng;
  final String date;
  final String time;
  final String? returnDate;
  final String? returnTime;
  final bool isOneWay;
  final String carName;
  final String price;
  final String phoneNumber;
  final String? petType;
  final bool isRental;
  final String? rentalPackage;
  final bool isAirport;
  final String? airportDirection;
  final String? airportTerminal;
  final Map<String, dynamic>? pricingDetails;
  final double? originalPrice;
  final double? distance;
  final String? duration;

  const BookingReviewScreen({
    super.key,
    required this.from,
    required this.to,
    this.fromLat,
    this.fromLng,
    this.toLat,
    this.toLng,
    required this.date,
    required this.time,
    this.returnDate,
    this.returnTime,
    required this.isOneWay,
    required this.carName,
    required this.price,
    required this.phoneNumber,
    this.petType,
    this.isRental = false,
    this.rentalPackage,
    this.isAirport = false,
    this.airportDirection,
    this.airportTerminal,
    this.pricingDetails,
    this.originalPrice,
    this.distance,
    this.duration,
  });

  @override
  State<BookingReviewScreen> createState() => _BookingReviewScreenState();
}

class _BookingReviewScreenState extends State<BookingReviewScreen> {
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _pickupLocationController;
  late TextEditingController _dropLocationController;
  late TextEditingController _stateController;
  late TextEditingController _pincodeController;
  late TextEditingController _phoneController;
  final TextEditingController _alternateEmailController =
      TextEditingController();
  final TextEditingController _gstCompanyController = TextEditingController();
  final TextEditingController _gstPinController = TextEditingController();
  bool _showAlternateEmail = false;
  bool _showGstFields = false;
  String _displayDialCode = '+91';

  // Dynamic Add-on States (loaded from Admin /api/addons)
  List<AddonItem> _addons = List<AddonItem>.from(AddonService.defaultAddons);
  final Map<String, bool> _selectedAddons = {};
  bool _isLoadingAddons = true;
  bool _includePet = false;
  int _petCount = 1;

  double get _petAddonPrice {
    for (final a in _addons) {
      if (a.isPetAddon) return a.price;
    }
    return 1001.0;
  }

  // Coupon & Price State
  late double _basePrice;
  int _instantSavedAmount = 0;
  double _discount = 0;
  String _appliedCoupon = '';
  final TextEditingController _couponController = TextEditingController();

  int get _totalSavedAmount => _instantSavedAmount + _discount.toInt();

  String? get _resolvedDistance {
    if (widget.distance != null && widget.distance! > 0) {
      return widget.distance!.toStringAsFixed(1);
    }
    final d =
        widget.pricingDetails?['distance'] ??
        widget.pricingDetails?['includedKms'] ??
        widget.pricingDetails?['billableKms'];
    return d?.toString();
  }

  String? get _resolvedDuration {
    if (widget.duration != null && widget.duration!.isNotEmpty) {
      return widget.duration;
    }
    final dur =
        widget.pricingDetails?['duration'] ??
        widget.pricingDetails?['totalHours'];
    if (dur != null) return '$dur hrs';
    return null;
  }

  @override
  void initState() {
    super.initState();
    _payFullAmount = false;
    String displayPhone = widget.phoneNumber;
    if (displayPhone.startsWith('+91')) {
      displayPhone = displayPhone.substring(3);
    } else if (displayPhone.startsWith('91') && displayPhone.length > 10) {
      displayPhone = displayPhone.substring(2);
    }
    _phoneController = TextEditingController(text: displayPhone);
    // Auto-populate pickup and drop locations from the booking search
    _pickupLocationController = TextEditingController(text: widget.from);
    _dropLocationController = TextEditingController(text: widget.to);
    _stateController = TextEditingController(text: _inferInitialState());
    _pincodeController = TextEditingController(
      text: _extractPincode(widget.from),
    );
    _nameController = TextEditingController();
    _emailController = TextEditingController();

    final rawPrice =
        double.tryParse(widget.price.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0.0;
    if (widget.petType != null) {
      _includePet = true;
      _petCount = 1;
      _selectedAddons['petAllowance'] = true;
      _basePrice = (rawPrice - _petAddonPrice).clamp(0.0, double.infinity);
    } else {
      _includePet = false;
      _petCount = 1;
      _basePrice = rawPrice;
    }

    _loadUserData();
    _loadAddons();

    final double effectiveOriginal =
        (widget.originalPrice != null && widget.originalPrice! > rawPrice)
            ? widget.originalPrice!
            : (rawPrice * 1.12);
    _instantSavedAmount = (effectiveOriginal.toInt() - rawPrice.toInt()).clamp(
      0,
      999999,
    );
    if (_instantSavedAmount > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 220), () {
          if (!mounted) return;
          InstantDiscountDialog.show(
            context,
            savedAmount: _instantSavedAmount,
            updatedFare: _fullWithCharges,
          );
        });
      });
    }
  }

  String _extractPincode(String address) {
    final match = RegExp(r'\b([1-9][0-9]{5})\b').firstMatch(address);
    return match?.group(1) ?? '';
  }

  String _inferInitialState() {
    final pricingState = widget.pricingDetails?['state']?.toString().trim();
    if (pricingState != null &&
        pricingState.isNotEmpty &&
        pricingState.toLowerCase() != 'null') {
      return pricingState;
    }
    final lowerFrom = widget.from.toLowerCase();
    const stateKeywords = <String, String>{
      'west bengal': 'West Bengal',
      'kolkata': 'West Bengal',
      'howrah': 'West Bengal',
      'siliguri': 'West Bengal',
      'durgapur': 'West Bengal',
      'delhi': 'Delhi',
      'new delhi': 'Delhi',
      'maharashtra': 'Maharashtra',
      'mumbai': 'Maharashtra',
      'pune': 'Maharashtra',
      'karnataka': 'Karnataka',
      'bengaluru': 'Karnataka',
      'bangalore': 'Karnataka',
      'tamil nadu': 'Tamil Nadu',
      'chennai': 'Tamil Nadu',
      'uttar pradesh': 'Uttar Pradesh',
      'lucknow': 'Uttar Pradesh',
      'noida': 'Uttar Pradesh',
      'uttarakhand': 'Uttarakhand',
      'haridwar': 'Uttarakhand',
      'dehradun': 'Uttarakhand',
      'rishikesh': 'Uttarakhand',
      'gujarat': 'Gujarat',
      'ahmedabad': 'Gujarat',
      'rajasthan': 'Rajasthan',
      'jaipur': 'Rajasthan',
      'telangana': 'Telangana',
      'hyderabad': 'Telangana',
      'goa': 'Goa',
      'odisha': 'Odisha',
      'bhubaneswar': 'Odisha',
      'bihar': 'Bihar',
      'patna': 'Bihar',
      'jharkhand': 'Jharkhand',
      'ranchi': 'Jharkhand',
      'assam': 'Assam',
      'guwahati': 'Assam',
    };
    for (final entry in stateKeywords.entries) {
      if (lowerFrom.contains(entry.key)) {
        return entry.value;
      }
    }
    return '';
  }

  Future<void> _loadAddons() async {
    final double previousPetPrice = _petAddonPrice;
    final fetched = await AddonService.getAddons();
    if (!mounted) return;
    setState(() {
      _addons = fetched;
      _isLoadingAddons = false;
      if (_includePet) {
        final double updatedPetPrice = _petAddonPrice;
        if (widget.petType != null &&
            (updatedPetPrice - previousPetPrice).abs() > 0.01) {
          _basePrice = (_basePrice + previousPetPrice - updatedPetPrice).clamp(
            0.0,
            double.infinity,
          );
        }
        for (final a in _addons) {
          if (a.isPetAddon) {
            _selectedAddons[a.key] = true;
          }
        }
      }
    });
  }

  Future<void> _loadUserData() async {
    final name = await AuthService.getUserName();
    final savedPhone = await AuthService.getUserPhone();
    final savedEmail = await AuthService.getUserEmail();
    final savedDialCode = await AuthService.getUserDialCode();
    final prefs = await SharedPreferences.getInstance();
    final savedState = prefs.getString('user_state') ?? '';
    final savedPincode = prefs.getString('user_pincode') ?? '';
    if (mounted) {
      setState(() {
        if (_stateController.text.trim().isEmpty && savedState.isNotEmpty) {
          _stateController.text = savedState;
        }
        if (_pincodeController.text.trim().isEmpty && savedPincode.isNotEmpty) {
          _pincodeController.text = savedPincode;
        }
        if (savedDialCode != null && savedDialCode.trim().isNotEmpty) {
          _displayDialCode = savedDialCode.trim();
        }
        if (name != null &&
            name.isNotEmpty &&
            name != 'New User' &&
            _nameController.text.isEmpty) {
          _nameController.text = name;
        }
        if (savedEmail != null &&
            savedEmail.isNotEmpty &&
            _emailController.text.isEmpty) {
          _emailController.text = savedEmail;
        }
        final sourcePhone =
            _phoneController.text.isEmpty ? savedPhone : _phoneController.text;
        if (sourcePhone != null && sourcePhone.isNotEmpty) {
          String p = sourcePhone.trim();
          if (_displayDialCode != '+91' && p.startsWith(_displayDialCode)) {
            p = p.substring(_displayDialCode.length);
          } else if (p.startsWith('+91')) {
            p = p.substring(3);
          } else if (p.startsWith('91') && p.length > 10) {
            p = p.substring(2);
          }
          _phoneController.text = p;
        }
      });

      // Record this booking review as an active lead in the admin panel
      final rawPrice =
          double.tryParse(widget.price.replaceAll(RegExp(r'[^0-9]'), '')) ??
          0.0;
      BookingService.recordSearchLead(
        pickupAddress: widget.from,
        dropAddress: widget.to,
        fromCity:
            widget.from.contains(',')
                ? widget.from.split(',')[0].trim()
                : widget.from,
        toCity:
            widget.to.contains(',')
                ? widget.to.split(',')[0].trim()
                : widget.to,
        distance: _resolvedDistance,
        duration: _resolvedDuration,
        serviceType:
            widget.isAirport
                ? 'Airport'
                : (widget.isRental
                    ? 'Rental'
                    : (widget.isOneWay
                        ? 'Outstation oneway'
                        : 'Outstation roundtrip')),
        wayType: widget.isOneWay ? 'One Way' : 'Round Way',
        airportDirection: widget.airportDirection,
        airportTerminal: widget.airportTerminal,
        rentalPackage: widget.rentalPackage,
        pickupDate: widget.date,
        pickupTime: widget.time,
        returnDate: widget.returnDate,
        returnTime: widget.returnTime,
        vehicleCategory: widget.carName,
        fare: rawPrice,
        petFriendly: _includePet,
        petCount: _petCount,
        customerName: name ?? 'App User',
        customerMobile:
            _phoneController.text.isNotEmpty
                ? _phoneController.text
                : (savedPhone ?? widget.phoneNumber),
        source:
            widget.petType != null
                ? 'BroomBoom App (Booking Review - Pet Cab)'
                : 'BroomBoom App (Booking Review Page)',
      );
    }
  }

  void _applyCoupon() {
    String code = _couponController.text.toUpperCase().trim();
    setState(() {
      if (code == 'BROOMBOOM10') {
        _discount = _basePrice * 0.10;
        _appliedCoupon = code;
      } else if (code == 'FIRST500') {
        _discount = 500.0;
        _appliedCoupon = code;
      } else {
        _discount = 0;
        _appliedCoupon = '';
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid Coupon Code'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Coupon $code Applied Successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    });
  }

  double get _addonsTotal {
    double total = 0;
    for (final addon in _addons) {
      if (addon.isPetAddon) {
        if (_includePet) {
          total += addon.price * _petCount;
        }
      } else if (_selectedAddons[addon.key] == true) {
        total += addon.price;
      }
    }
    return total;
  }

  double get _finalPrice => (_basePrice + _addonsTotal) - _discount;

  bool get _isFixedAdvance {
    final advType =
        (widget.pricingDetails?['advanceType'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    return advType == 'fixed';
  }

  double get _fixedAdvanceAmount {
    final raw =
        widget.pricingDetails?['advanceAmount'] ??
        widget.pricingDetails?['advance'] ??
        widget.pricingDetails?['advanceValue'];
    if (raw is num && raw > 0) return raw.toDouble();
    final parsed = double.tryParse(raw?.toString() ?? '');
    if (parsed != null && parsed > 0) return parsed;
    return 500.0;
  }

  int get _advancePercentage {
    final advVal =
        widget.pricingDetails?['advanceValue'] ??
        widget.pricingDetails?['advancePercentage'] ??
        widget.pricingDetails?['advancePct'];
    if (advVal is num && advVal > 0) return advVal.toInt();
    final parsed = int.tryParse(advVal?.toString() ?? '');
    if (parsed != null && parsed > 0) return parsed;
    return 20;
  }

  bool _payFullAmount = false;

  double get _advancePayableAmount {
    final double discountedBaseFare = (_basePrice - _discount).clamp(
      0.0,
      double.infinity,
    );
    final double baseFareAdvance =
        _isFixedAdvance
            ? _fixedAdvanceAmount.clamp(0.0, discountedBaseFare)
            : discountedBaseFare * (_advancePercentage / 100.0);
    return baseFareAdvance + _addonsTotal;
  }

  double get _fullTaxAndGatewayCharges => (_finalPrice * 0.08).ceilToDouble();

  int get _advanceWithFullCharges =>
      (_advancePayableAmount +
              ((_advancePayableAmount * 8) / 100).ceilToDouble())
          .ceil();

  int get _fullWithCharges => (_finalPrice + _fullTaxAndGatewayCharges).ceil();

  int get _remainingDuringTrip =>
      (_fullWithCharges - _advanceWithFullCharges).clamp(0, _fullWithCharges);

  // Tracks WHICH pay button is currently processing: 'advance', 'full' or null.
  // Using a single nullable value ensures only the tapped button shows a loader
  // and the other button stays idle (but disabled).
  String? _processingPayment;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _pickupLocationController.dispose();
    _dropLocationController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _phoneController.dispose();
    _alternateEmailController.dispose();
    _gstCompanyController.dispose();
    _gstPinController.dispose();
    _couponController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirmBooking({bool payFull = false}) async {
    // Prevent double taps while a payment flow is already running.
    if (_processingPayment != null) return;

    final String pickup =
        _pickupLocationController.text.trim().isNotEmpty
            ? _pickupLocationController.text.trim()
            : widget.from;
    final String drop =
        _dropLocationController.text.trim().isNotEmpty
            ? _dropLocationController.text.trim()
            : widget.to;
    final String name =
        _nameController.text.trim().isNotEmpty
            ? _nameController.text.trim()
            : 'Customer';
    final String rawPhone =
        _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : widget.phoneNumber;
    final String phone =
        (_displayDialCode != '+91' &&
                rawPhone.isNotEmpty &&
                !rawPhone.startsWith('+'))
            ? '$_displayDialCode$rawPhone'
            : rawPhone;

    if (pickup.isEmpty || drop.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please verify pickup and drop locations'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Auto-save user name, state, and pincode for future bookings
    final prefs = await SharedPreferences.getInstance();
    if (_nameController.text.trim().isNotEmpty) {
      await prefs.setString('user_name', _nameController.text.trim());
    }
    if (_stateController.text.trim().isNotEmpty) {
      await prefs.setString('user_state', _stateController.text.trim());
    }
    if (_pincodeController.text.trim().isNotEmpty) {
      await prefs.setString('user_pincode', _pincodeController.text.trim());
    }

    setState(() {
      _payFullAmount = payFull;
      // Only the tapped button will show a loader
      _processingPayment = payFull ? 'full' : 'advance';
    });

    final double configuredAdvance = _advancePayableAmount;
    final double fullTotalWithCharges = _fullWithCharges.toDouble();
    final double advanceWithFullCharges = _advanceWithFullCharges.toDouble();
    final double bookingFare = fullTotalWithCharges;
    final double bookingAdvance = configuredAdvance;
    final double dueAmount =
        payFull ? 0.0 : _remainingDuringTrip.toDouble();
    final double payableBaseForPending =
        payFull ? _finalPrice : configuredAdvance;
    final double? rideAdvanceOverride =
        payFull
            ? fullTotalWithCharges
            : (configuredAdvance > 0 ? advanceWithFullCharges : null);

    final String chosenCarCategory =
        _includePet
            ? (widget.carName.contains('Pet')
                ? '${widget.carName} (Pet count: $_petCount)'
                : '${widget.carName} (with $_petCount pet${_petCount > 1 ? "s" : ""})')
            : widget.carName;

    final booking = Booking(
      customerName: name,
      customerMobile: phone,
      customerEmail:
          _emailController.text.trim().isEmpty
              ? null
              : _emailController.text.trim(),
      serviceType:
          widget.isAirport
              ? 'Airport'
              : (widget.isRental
                  ? 'Rental'
                  : (widget.isOneWay
                      ? 'Outstation oneway'
                      : 'Outstation roundtrip')),
      wayType: widget.isOneWay ? 'One Way' : 'Round Way',
      airportDirection: widget.airportDirection,
      airportTerminal: widget.airportTerminal,
      rentalPackage: widget.rentalPackage,
      state:
          _stateController.text.trim().isNotEmpty
              ? _stateController.text.trim()
              : 'West Bengal',
      pincode:
          _pincodeController.text.trim().isNotEmpty
              ? _pincodeController.text.trim()
              : null,
      pickupAddress: pickup,
      dropAddress: drop,
      fromCity: pickup.contains(',') ? pickup.split(',')[0].trim() : pickup,
      toCity: drop.contains(',') ? drop.split(',')[0].trim() : drop,
      distance: _resolvedDistance,
      duration: _resolvedDuration,
      petFriendly: _includePet,
      petCount: _petCount,
      source: 'BroomBoom App',
      searchDetails: () {
        final altEmail = _alternateEmailController.text.trim();
        final gstCompany = _gstCompanyController.text.trim();
        final gstPin = _gstPinController.text.trim();
        return {
          'paymentOption': payFull ? 'full' : 'advance',
          'baseFare': (_basePrice - _discount).clamp(0.0, double.infinity),
          'addonsTotal': _addonsTotal,
          'payableNow': payFull ? fullTotalWithCharges : advanceWithFullCharges,
          if (altEmail.isNotEmpty) 'alternateEmail': altEmail,
          if (gstCompany.isNotEmpty) 'gstCompanyName': gstCompany,
          if (gstPin.isNotEmpty) 'gstPin': gstPin,
        };
      }(),
      addons: () {
        final Map<String, dynamic> addonMap = {
          'petAllowance': _includePet,
          'petCount': _petCount,
          'addonsTotal': _addonsTotal,
        };
        final List<Map<String, dynamic>> selectedItems = [];
        for (final addon in _addons) {
          final bool active =
              addon.isPetAddon
                  ? _includePet
                  : (_selectedAddons[addon.key] == true);
          addonMap[addon.key] = active;
          final lk = '${addon.key} ${addon.name}'.toLowerCase();
          if (lk.contains('roof') ||
              lk.contains('carrier') ||
              lk.contains('luggage')) {
            addonMap['roofCarrier'] = active;
            if (active) addonMap['roofCarrierFee'] = addon.price;
          } else if (lk.contains('lang')) {
            addonMap['language'] = active;
            if (active) addonMap['languageFee'] = addon.price;
          } else if (lk.contains('vehicle') ||
              lk.contains('car') ||
              lk.contains('2022') ||
              lk.contains('2023')) {
            addonMap['newVehicle'] = active;
            if (active) addonMap['newVehicleFee'] = addon.price;
          } else if (lk.contains('sight')) {
            addonMap['sightseeing'] = active;
            if (active) addonMap['sightseeingFee'] = addon.price;
          } else if (lk.contains('refund')) {
            addonMap['refundable'] = active;
            addonMap['refundableBooking'] = active;
            if (active) addonMap['refundableFee'] = addon.price;
          } else if (addon.isPetAddon && active) {
            addonMap['petFee'] = addon.price * _petCount;
          }
          if (active) {
            selectedItems.add({
              'key': addon.key,
              'name': addon.name,
              'price':
                  addon.isPetAddon ? (addon.price * _petCount) : addon.price,
            });
          }
        }
        addonMap['selectedAddonItems'] = selectedItems;
        return addonMap;
      }(),
      pickupLat: widget.fromLat?.toString(),
      pickupLng: widget.fromLng?.toString(),
      dropLat: widget.toLat?.toString(),
      dropLng: widget.toLng?.toString(),
      pickupDate: widget.date,
      pickupTime: widget.time,
      returnDate: widget.returnDate,
      returnTime: widget.returnTime,
      vehicleCategory: chosenCarCategory,
      seater: () {
        final c = widget.carName.toLowerCase();
        if (c.contains('24') || c.contains('25')) {
          return 24;
        }
        if (c.contains('17')) {
          return 17;
        }
        if (c.contains('13')) {
          return 13;
        }
        if (c.contains('suv+') || c.contains('crysta')) {
          return 7;
        }
        if (c.contains('suv') || c.contains('ertiga') || c.contains('innova')) {
          return 6;
        }
        return 4;
      }(),
      fare: bookingFare,
      advance: bookingAdvance,
      rideAdvance: rideAdvanceOverride,
      dueFare: dueAmount,
      addonAmount: _addonsTotal,
      status: 'Pending',
    );

    try {
      // 1. POST /api/bookings -> Booking created
      final createdBooking = await BookingService.createBooking(booking);

      if (!mounted) return;

      if (createdBooking == null) {
        setState(() {
          _processingPayment = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to create booking. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // If "Book at ₹0" was chosen:
      if (!payFull && bookingAdvance <= 0) {
        setState(() {
          _processingPayment = null;
        });
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder:
                (context) => ThankYouScreen(
                  booking: createdBooking,
                  paidAmount: 0,
                  paymentMethod: 'Pay on Trip',
                  phoneNumber: widget.phoneNumber,
                ),
          ),
        );
        return;
      }

      // 2. POST /api/payment/create-order -> Cashfree paymentSessionId
      final double orderPayableAmount =
          payFull ? fullTotalWithCharges : advanceWithFullCharges;
      final orderRes = await PaymentService.createPaymentOrder(
        createdBooking.bookingId ?? '',
        paymentOption: payFull ? 'full' : 'advance',
        amount: orderPayableAmount,
      );

      if (!mounted) return;

      if (!orderRes.success || orderRes.paymentSessionId == null) {
        setState(() {
          _processingPayment = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              orderRes.message ??
                  'Cashfree gateway is initializing. You can tap Pay Now below.',
            ),
            backgroundColor: const Color(0xFFE65100),
          ),
        );
        // Failed to create payment order -> route to Payment Pending Screen so user can click PAY NOW
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder:
                (context) => PaymentPendingScreen(
                  booking: createdBooking,
                  phoneNumber: widget.phoneNumber,
                  payableAdvance: payableBaseForPending,
                  chargesBaseAmount: _finalPrice,
                  isFullPayment: payFull,
                ),
          ),
        );
        return;
      }

      // 3. OPEN CASHFREE
      await PaymentService.openCashfreeCheckout(
        orderId: orderRes.orderId ?? createdBooking.bookingId ?? '',
        paymentSessionId: orderRes.paymentSessionId!,
        env: orderRes.environment ?? 'sandbox',
      );

      // 4. Poll payment status from backend after Cashfree closes
      final statusRes = await PaymentService.verifyPaymentWithPolling(
        bookingId: createdBooking.bookingId ?? '',
        maxAttempts: 5,
        interval: const Duration(milliseconds: 1500),
      );

      // Clear any query params that might have been attached
      PaymentService.clearUrlQueryParams();

      if (!mounted) return;

      setState(() {
        _processingPayment = null;
      });

      if (statusRes.paymentStatus == 'SUCCESS') {
        // SUCCESS -> Thank You Page
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder:
                (context) => ThankYouScreen(
                  booking: statusRes.booking ?? createdBooking,
                  paidAmount:
                      statusRes.paidAmount > 0
                          ? statusRes.paidAmount
                          : (payFull
                              ? fullTotalWithCharges
                              : advanceWithFullCharges),
                  paymentMethod: statusRes.paymentMethod ?? 'Cashfree',
                  phoneNumber: widget.phoneNumber,
                ),
          ),
        );
      } else {
        // Cancel/Close or Pending -> Payment Pending Page
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder:
                (context) => PaymentPendingScreen(
                  booking: statusRes.booking ?? createdBooking,
                  phoneNumber: widget.phoneNumber,
                  payableAdvance: payableBaseForPending,
                  chargesBaseAmount: _finalPrice,
                  isFullPayment: payFull,
                ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _processingPayment = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An unexpected error occurred: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
          'Review Your Booking',
          style: GoogleFonts.outfit(
            color: kInk,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kAmberSoft,
                border: Border.all(color: kInputBorder),
              ),
              child: const Icon(
                Icons.person_rounded,
                color: kAmberDeep,
                size: 22,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          BookingStepsBar(
            currentStep: 3,
            onStep2Tap: () => Navigator.pop(context),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryCard(),
                  const SizedBox(height: 10),
                  _buildContactForm(),
                  const SizedBox(height: 10),
                  _buildCouponsSection(),
                  const SizedBox(height: 10),
                  _buildPersonalizeSection(),
                  const SizedBox(height: 10),
                  _buildInclusionsExclusionsSection(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          _buildBottomPaymentBar(),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kInputBorder),
        boxShadow: kCardShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: kAmberSoft,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: kInputBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.route_rounded, size: 13, color: kAmberDeep),
                const SizedBox(width: 5),
                Text(
                  'TRIP SUMMARY',
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: kAmberDeep,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.isAirport
                ? '${widget.from} -> ${widget.to}'
                : (widget.isRental
                    ? '${widget.from} (${widget.rentalPackage ?? "Rental"})'
                    : '${widget.from} -> ${widget.to} (${widget.isOneWay ? "Oneway" : "Roundtrip"})'),
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: kInk,
            ),
          ),
          const SizedBox(height: 6),
          _buildSummaryItem('Car Type:', '${widget.carName} or Equivalent'),
          _buildSummaryItem('Pickup Date:', '${widget.date} ${widget.time}'),
          if (!widget.isOneWay && widget.returnDate != null)
            _buildSummaryItem(
              'Return Date:',
              '${widget.returnDate} ${widget.returnTime ?? ''}',
            ),
          if (widget.airportTerminal != null &&
              widget.airportTerminal!.isNotEmpty)
            _buildSummaryItem('Terminal:', widget.airportTerminal!),
          _buildSummaryItem(
            'Total kms:',
            widget.isRental && widget.rentalPackage != null
                ? widget.rentalPackage!
                : (() {
                  final distance =
                      widget.pricingDetails?['distance'] ??
                      widget.pricingDetails?['billableKms'];

                  if (distance == null) {
                    return 'Calculating distance...';
                  }

                  final km = double.tryParse(distance.toString());

                  if (km == null || km <= 0) {
                    return 'Distance unavailable';
                  }

                  return '${km.toStringAsFixed(2)} kms';
                })(),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 3.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label ',
            style: GoogleFonts.outfit(color: kInkSoft, fontSize: 12),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: kInk,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactForm() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kInputBorder),
        boxShadow: kCardShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: kAmberSoft,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: kInputBorder),
                ),
                child: const Icon(
                  Icons.person_pin_circle_rounded,
                  color: kAmberDeep,
                  size: 15,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                'Contact & Pickup Details',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: kInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(color: kInputBorder.withValues(alpha: 0.6)),
          const SizedBox(height: 8),
          _buildTextField('Full Name', _nameController),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 68,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                decoration: BoxDecoration(
                  color: kInputBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kInputBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _displayDialCode,
                      style: GoogleFonts.outfit(
                        color: kInk,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: kInkSoft,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: kInputBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kInputBorder),
                  ),
                  child: TextField(
                    controller: _phoneController,
                    style: GoogleFonts.outfit(
                      color: kInk,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Mobile No.',
                      hintStyle: GoogleFonts.outfit(
                        color: kInkSoft.withValues(alpha: 0.6),
                        fontSize: 12.5,
                      ),
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildTextField('Email ID', _emailController),
          const SizedBox(height: 8),
          _buildTextField('Pickup Location', _pickupLocationController),
          const SizedBox(height: 8),
          _buildTextField('Drop Location', _dropLocationController),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _buildTextField('State', _stateController),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _buildTextField(
                  'Pin Code',
                  _pincodeController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildFormButton(
                _showAlternateEmail ? Icons.remove_rounded : Icons.add_rounded,
                'Alternate Email',
                isActive: _showAlternateEmail,
                onTap: () {
                  setState(() {
                    _showAlternateEmail = !_showAlternateEmail;
                  });
                },
              ),
              const SizedBox(width: 8),
              _buildFormButton(
                _showGstFields ? Icons.remove_rounded : Icons.add_rounded,
                'Add GST',
                isActive: _showGstFields,
                onTap: () {
                  setState(() {
                    _showGstFields = !_showGstFields;
                  });
                },
              ),
            ],
          ),
          if (_showAlternateEmail) ...[
            const SizedBox(height: 8),
            _buildTextField(
              'Alternate Email ID',
              _alternateEmailController,
              keyboardType: TextInputType.emailAddress,
            ),
          ],
          if (_showGstFields) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: kAmberSoft.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kInputBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GST DETAILS',
                    style: GoogleFonts.outfit(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: kAmberDeep,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildTextField('Company Name', _gstCompanyController),
                  const SizedBox(height: 8),
                  _buildTextField(
                    'GSTIN / GST Pin',
                    _gstPinController,
                    maxLength: 15,
                    textCapitalization: TextCapitalization.characters,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTextField(
    String hint,
    TextEditingController controller, {
    TextInputType? keyboardType,
    int? maxLength,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        color: kInputBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kInputBorder),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLength: maxLength,
        textCapitalization: textCapitalization,
        style: GoogleFonts.outfit(
          color: kInk,
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          counterText: '',
          hintText: hint,
          hintStyle: GoogleFonts.outfit(
            color: kInkSoft.withValues(alpha: 0.6),
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }

  Widget _buildFormButton(
    IconData icon,
    String label, {
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: isActive ? kAmber.withValues(alpha: 0.18) : kAmberSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isActive ? kAmberDeep : kInputBorder),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 15, color: kAmberDeep),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: GoogleFonts.outfit(
                      color: kInk,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCouponsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: kAmberSoft,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: kInputBorder),
              ),
              child: const Icon(
                Icons.local_offer_rounded,
                color: kAmberDeep,
                size: 14,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              'Coupons & Offers',
              style: GoogleFonts.outfit(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: kInk,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: kInputBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        _appliedCoupon.isNotEmpty ? Colors.green : kInputBorder,
                  ),
                ),
                child: TextField(
                  controller: _couponController,
                  style: GoogleFonts.outfit(
                    color: kInk,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'ENTER COUPON (Try BROOMBOOM10)',
                    hintStyle: GoogleFonts.outfit(
                      color: kInkSoft.withValues(alpha: 0.6),
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _applyCoupon,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  gradient: kPrimaryGradient,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: kAmber.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  'APPLY',
                  style: GoogleFonts.outfit(
                    color: kInk,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_appliedCoupon.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6.0, left: 4),
            child: Text(
              'Applied: $_appliedCoupon (-₹${_discount.toStringAsFixed(0)})',
              style: GoogleFonts.outfit(
                color: Colors.green,
                fontWeight: FontWeight.bold,
                fontSize: 11.5,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPersonalizeSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kInputBorder),
        boxShadow: kCardShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.stars_rounded, color: kAmberDeep, size: 18),
              const SizedBox(width: 7),
              Text(
                'Personalize Your Journey',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: kInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Enhance your travel experience with our premium add-ons',
            style: GoogleFonts.outfit(fontSize: 11, color: kInkSoft),
          ),
          const SizedBox(height: 8),
          Divider(color: kInputBorder.withValues(alpha: 0.6)),
          const SizedBox(height: 4),
          if (_isLoadingAddons)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: kAmberDeep,
                  ),
                ),
              ),
            )
          else
            ..._addons.map((addon) {
              if (addon.isPetAddon) {
                return _buildPetAddonItem(addon);
              }
              final isSelected = _selectedAddons[addon.key] == true;
              return _buildAddonItem(
                addon.name,
                '₹ ${addon.price.toInt()}',
                description: addon.description,
                isSelected: isSelected,
                isPopular: addon.isPopular,
                onChanged: (val) {
                  setState(() {
                    _selectedAddons[addon.key] = val ?? false;
                  });
                },
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPetAddonItem(AddonItem petAddon) {
    final String title =
        widget.petType != null && widget.petType!.isNotEmpty
            ? '${petAddon.name} (${widget.petType})'
            : petAddon.name;
    final double unitPrice = petAddon.price;
    final int totalPetPrice = (_petCount * unitPrice).toInt();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _includePet ? kAmberSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: _includePet ? Border.all(color: kInputBorder) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              value: _includePet,
              onChanged: (val) {
                setState(() {
                  _includePet = val ?? false;
                  if (_includePet && _petCount < 1) _petCount = 1;
                });
              },
              activeColor: kAmberDeep,
              checkColor: Colors.white,
              side: const BorderSide(color: kInputBorder, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.pets_rounded, size: 14, color: kAmberDeep),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        title,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (widget.petType != null) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: kAmberDeep,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'PET CAB',
                          style: GoogleFonts.outfit(
                            fontSize: 7.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  _includePet
                      ? '₹ $totalPetPrice (₹ ${unitPrice.toInt()}/pet)'
                      : '₹ ${unitPrice.toInt()} per pet',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: kAmberDeep,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (_includePet)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: kInputBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () {
                      if (_petCount > 1) {
                        setState(() => _petCount--);
                      } else {
                        setState(() => _includePet = false);
                      }
                    },
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(6),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Icon(Icons.remove, size: 13, color: kInk),
                    ),
                  ),
                  Text(
                    '$_petCount',
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: kInk,
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      if (_petCount < 5) {
                        setState(() => _petCount++);
                      }
                    },
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(6),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Icon(Icons.add, size: 13, color: kInk),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAddonItem(
    String title,
    String price, {
    String description = '',
    required bool isSelected,
    bool isPopular = false,
    required ValueChanged<bool?> onChanged,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isSelected ? kAmberSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: isSelected ? Border.all(color: kInputBorder) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              value: isSelected,
              onChanged: onChanged,
              activeColor: kAmberDeep,
              checkColor: Colors.white,
              side: const BorderSide(color: kInputBorder, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: kInk,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isPopular) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: kAmberDeep,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'POPULAR',
                          style: GoogleFonts.outfit(
                            fontSize: 7.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (description.isNotEmpty)
                  Text(
                    description,
                    style: GoogleFonts.outfit(fontSize: 10.5, color: kInkSoft),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text(
                  price,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: kAmberDeep,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  int _resolvePositiveInt(dynamic primary, dynamic secondary, int fallback) {
    final p =
        primary is num
            ? primary.toInt()
            : int.tryParse(primary?.toString() ?? '');
    if (p != null && p > 0) return p;
    final s =
        secondary is num
            ? secondary.toInt()
            : int.tryParse(secondary?.toString() ?? '');
    if (s != null && s > 0) return s;
    return fallback;
  }

  int _defaultNightAllowanceForCar(String carName) {
    final c = carName.toLowerCase();
    if (c.contains('24') || c.contains('25')) return 600;
    if (c.contains('17')) return 500;
    if (c.contains('13') || c.contains('traveller') || c.contains('tempo')) {
      return 450;
    }
    if (c.contains('suv+') || c.contains('crysta')) return 350;
    if (c.contains('suv') || c.contains('ertiga') || c.contains('innova')) {
      return 300;
    }
    return 250;
  }

  Widget _buildInclusionsExclusionsSection() {
    final distance =
        widget.pricingDetails?['includedKms'] ??
        widget.pricingDetails?['billableKms'] ??
        widget.pricingDetails?['distance'];

    String totalKmsStr = '150 kms';
    if (widget.isRental && widget.rentalPackage != null) {
      totalKmsStr = widget.rentalPackage!;
    } else if (distance != null) {
      final km = double.tryParse(distance.toString());
      if (km != null && km > 0) {
        totalKmsStr = '${km.toInt()} kms';
      }
    } else {
      totalKmsStr = widget.isOneWay ? '150 kms' : '300 kms';
    }

    final rawRate =
        widget.pricingDetails?['extraKmRate'] ??
        widget.pricingDetails?['perKmRate'] ??
        widget.pricingDetails?['ratePerKm'] ??
        widget.pricingDetails?['perKm'];
    int perKmVal = 0;
    if (rawRate != null) {
      perKmVal = (double.tryParse(rawRate.toString()) ?? 0).toInt();
    }
    if (perKmVal <= 0) {
      final lowerName = widget.carName.toLowerCase();
      if (lowerName.contains('suv') ||
          lowerName.contains('innova') ||
          lowerName.contains('ertiga')) {
        perKmVal = 18;
      } else if (lowerName.contains('tempo') ||
          lowerName.contains('traveller') ||
          lowerName.contains('urbania')) {
        perKmVal = 26;
      } else {
        perKmVal = 12;
      }
    }

    final int extraHourVal = _resolvePositiveInt(
      widget.pricingDetails?['extraHourRate'],
      widget.pricingDetails?['hourlyRate'],
      0,
    );
    final int waitingFreeMins = _resolvePositiveInt(
      widget.pricingDetails?['waitingFreeMins'],
      null,
      60,
    );
    final int waitingCharge = _resolvePositiveInt(
      widget.pricingDetails?['waitingChargePerHour'],
      widget.pricingDetails?['waitingCharge'],
      150,
    );
    final int nightAllowance = _resolvePositiveInt(
      widget.pricingDetails?['nightAllowanceRate'],
      widget.pricingDetails?['nightAllowance'],
      _defaultNightAllowanceForCar(widget.carName),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kInputBorder),
        boxShadow: kCardShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFA5D6A7)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 13,
                  color: Color(0xFF2E7D32),
                ),
                const SizedBox(width: 5),
                Text(
                  'INCLUSIONS',
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF2E7D32),
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (widget.isAirport) ...[
            _buildInclusionPoint(
              Icons.route_rounded,
              'Total kms: $totalKmsStr included',
              true,
            ),
            _buildInclusionPoint(
              Icons.currency_rupee_rounded,
              'Extra km rate: ₹$perKmVal/km',
              true,
            ),
            _buildInclusionPoint(
              Icons.flight_land_rounded,
              'Driver Allowance & Airport Assistance Included',
              true,
            ),
          ] else ...[
            _buildInclusionPoint(
              Icons.local_gas_station_rounded,
              'Base Fare & Fuel Charges Included',
              true,
            ),
            _buildInclusionPoint(
              Icons.person_rounded,
              'Driver Allowance Included',
              true,
            ),
            _buildInclusionPoint(
              Icons.route_rounded,
              'Total kms: $totalKmsStr included',
              true,
            ),
            _buildInclusionPoint(
              Icons.currency_rupee_rounded,
              'Extra km rate: ₹$perKmVal/km',
              true,
            ),
            if ((widget.isRental || !widget.isOneWay) && extraHourVal > 0)
              _buildInclusionPoint(
                Icons.schedule_rounded,
                'Extra hour rate: ₹$extraHourVal/hr',
                true,
              ),
          ],
          const SizedBox(height: 8),
          Divider(color: kInputBorder.withValues(alpha: 0.6)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFFEBEE),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFFFCDD2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cancel_rounded,
                  size: 13,
                  color: Color(0xFFC62828),
                ),
                const SizedBox(width: 5),
                Text(
                  'EXCLUSIONS',
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFC62828),
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final int toll = _resolvePositiveInt(
                widget.pricingDetails?['toll'],
                null,
                0,
              );
              final int stateTax = _resolvePositiveInt(
                widget.pricingDetails?['stateTax'],
                null,
                0,
              );
              final int permit = _resolvePositiveInt(
                widget.pricingDetails?['permit'],
                null,
                0,
              );
              final int parking = _resolvePositiveInt(
                widget.pricingDetails?['parking'],
                null,
                0,
              );
              final int airportEntry = _resolvePositiveInt(
                widget.pricingDetails?['airportEntry'],
                null,
                0,
              );
              final int otherCharges = _resolvePositiveInt(
                widget.pricingDetails?['otherCharges'],
                null,
                0,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInclusionPoint(
                    Icons.receipt_long_rounded,
                    toll > 0 ? 'Toll: ₹$toll' : 'Toll / State Tax',
                    false,
                  ),
                  if (stateTax > 0)
                    _buildInclusionPoint(
                      Icons.account_balance_rounded,
                      'State Tax: ₹$stateTax',
                      false,
                    ),
                  if (permit > 0)
                    _buildInclusionPoint(
                      Icons.badge_rounded,
                      'Permit Charges: ₹$permit',
                      false,
                    ),
                  _buildInclusionPoint(
                    Icons.account_balance_wallet_rounded,
                    'GST (5%)',
                    false,
                  ),
                  _buildInclusionPoint(
                    Icons.local_parking_rounded,
                    parking > 0
                        ? 'Parking Charges: ₹$parking'
                        : 'Parking Charges (as per actuals)',
                    false,
                  ),
                  if (airportEntry > 0)
                    _buildInclusionPoint(
                      Icons.flight_rounded,
                      'Airport Entry: ₹$airportEntry',
                      false,
                    ),
                  if (otherCharges > 0)
                    _buildInclusionPoint(
                      Icons.add_circle_outline_rounded,
                      'Other Charges: ₹$otherCharges',
                      false,
                    ),
                ],
              );
            },
          ),
          if (widget.isOneWay || widget.isRental || widget.isAirport)
            _buildInclusionPoint(
              Icons.timer_outlined,
              'Waiting charges (after $waitingFreeMins mins of pickup time): ₹$waitingCharge/hour',
              false,
            ),
          _buildInclusionPoint(
            Icons.nightlight_round,
            'Night driving allowances: ₹$nightAllowance/- (Applicable once if ride time falls between 11 pm till 6 am)',
            false,
          ),
        ],
      ),
    );
  }

  Widget _buildInclusionPoint(IconData icon, String text, bool isIncluded) {
    final color =
        isIncluded ? const Color(0xFF2E7D32) : const Color(0xFFC62828);
    final bg = isIncluded ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE);

    return Padding(
      padding: const EdgeInsets.only(bottom: 7.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.all(4.5),
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, size: 13, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: kInk,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomPaymentBar() {
    final bool isProcessing = _processingPayment != null;
    const double notchHeight = 7.5;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: kCardBg,
        border: Border(
          top: BorderSide(color: kInputBorder.withValues(alpha: 0.6)),
        ),
        boxShadow: [
          BoxShadow(
            color: kAmber.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    'Total Fare',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: kInk,
                    ),
                  ),
                  if (_totalSavedAmount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E7C3A),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Colors.white,
                            size: 10,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'SAVE ₹$_totalSavedAmount',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 9.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (_totalSavedAmount > 0)
                    Text(
                      '₹ ${_fullWithCharges + _totalSavedAmount}',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: kInkSoft.withValues(alpha: 0.6),
                        decoration: TextDecoration.lineThrough,
                        decorationColor: const Color(0xFFE53935),
                        decorationThickness: 2.0,
                      ),
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        '₹ $_fullWithCharges',
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: kAmberDeep,
                        ),
                      ),
                      const SizedBox(width: 7),
                      GestureDetector(
                        onTap: _showFareBreakupSheet,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFFFFFFFF),
                                Color(0xFFFFECB3),
                                Color(0xFFFFCA28),
                              ],
                            ),
                            border: Border.all(
                              color: kAmberDeep.withValues(alpha: 0.75),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: kAmberDeep.withValues(alpha: 0.35),
                                blurRadius: 5,
                                offset: const Offset(0, 2.5),
                              ),
                              const BoxShadow(
                                color: Colors.white,
                                blurRadius: 2,
                                offset: Offset(-1, -1),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: kInk,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          // UPDATED: single-line professional speech-bubble banner
          // with a downward pointer triangle pointing to the selected button
          LayoutBuilder(
            builder: (context, constraints) {
              final double fullWidth = constraints.maxWidth;
              return TweenAnimationBuilder<double>(
                tween: Tween<double>(end: _payFullAmount ? 1.0 : 0.0),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) {
                  final double leftCenter = (fullWidth - 8.0) / 4.0;
                  final double rightCenter = fullWidth - leftCenter;
                  final double notchCenterX =
                      leftCenter + (rightCenter - leftCenter) * t;
                  return CustomPaint(
                    painter: _BannerNotchPainter(
                      notchCenterX: notchCenterX,
                      notchHeight: notchHeight,
                      notchWidth: 16.0,
                      radius: 10.0,
                    ),
                    child: child!,
                  );
                },
                child: Padding(
                  padding: EdgeInsets.fromLTRB(10, 7, 10, 7 + notchHeight),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3.5),
                        decoration: const BoxDecoration(
                          color: Color(0xFFD1F2EB),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _payFullAmount
                              ? Icons.verified_rounded
                              : Icons.shield_outlined,
                          size: 13,
                          color: const Color(0xFF00695C),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: FittedBox(
                            key: ValueKey(_payFullAmount),
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _payFullAmount
                                  ? 'Pay the complete booking amount now and travel hassle free'
                                  : 'Pay ₹ $_advanceWithFullCharges now • Remaining ₹ $_remainingDuringTrip during trip',
                              maxLines: 1,
                              softWrap: false,
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF00695C),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              // LEFT → Advance (fixed ₹ or % set by admin)
              Expanded(
                child: _buildPayButton(
                  label: 'Pay Advance',
                  subtitle: '₹ $_advanceWithFullCharges',
                  isPrimary: !_payFullAmount,
                  // Only THIS button shows a loader when the user tapped it
                  isLoading: _processingPayment == 'advance',
                  // Both buttons are disabled while any payment is in progress
                  onTap:
                      isProcessing
                          ? null
                          : () {
                            setState(() => _payFullAmount = false);
                            _handleConfirmBooking(payFull: false);
                          },
                ),
              ),
              const SizedBox(width: 8),
              // RIGHT → Full amount
              Expanded(
                child: _buildPayButton(
                  label: 'Pay Full Amount',
                  subtitle: '₹ $_fullWithCharges',
                  isPrimary: _payFullAmount,
                  // Only THIS button shows a loader when the user tapped it
                  isLoading: _processingPayment == 'full',
                  onTap:
                      isProcessing
                          ? null
                          : () {
                            setState(() => _payFullAmount = true);
                            _handleConfirmBooking(payFull: true);
                          },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showFareBreakupSheet() {
    final formatter = NumberFormat('#,##,##0', 'en_IN');
    String fmt(int v) => '₹${formatter.format(v)}';

    final int addonsAmt = _addonsTotal.round();
    final int discountedRideFare =
        (_basePrice - _discount).clamp(0.0, double.infinity).round();
    final int baseFareBeforeDiscount = discountedRideFare + _totalSavedAmount;
    final int totalCharges = _fullTaxAndGatewayCharges.toInt();
    final int gstAmt = (_finalPrice * 0.05).round();
    final int platformAmt = (totalCharges - gstAmt).clamp(0, totalCharges);

    final rawDist =
        widget.pricingDetails?['includedKms'] ??
        widget.pricingDetails?['billableKms'] ??
        widget.pricingDetails?['distance'] ??
        widget.distance;
    final double? parsedDist =
        rawDist != null ? double.tryParse(rawDist.toString()) : null;
    final String discountedLabel =
        widget.isRental && widget.rentalPackage != null
            ? 'Discounted Fare (${widget.rentalPackage})'
            : (parsedDist != null && parsedDist > 0
                ? 'Discounted Fare (${parsedDist.round()} km)'
                : 'Discounted Fare');

    const Color greenInk = Color(0xFF0E7C3A);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [kBgTop, kBgMid, kCardBg],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border(
              top: BorderSide(color: kInputBorder, width: 1.4),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'FARE BREAKUP',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: kInk,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: kAmberSoft,
                          shape: BoxShape.circle,
                          border: Border.all(color: kInputBorder),
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: kInkSoft,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: kInputBorder.withValues(alpha: 0.75),
                ),
                const SizedBox(height: 14),
                _buildBreakupRow(
                  'Base Fare',
                  fmt(baseFareBeforeDiscount),
                  labelColor: kInkSoft,
                  valueColor: kInk,
                ),
                if (_totalSavedAmount > 0) ...[
                  const SizedBox(height: 10),
                  _buildBreakupRow(
                    'Discount Applied',
                    '-${fmt(_totalSavedAmount)}',
                    labelColor: greenInk,
                    valueColor: greenInk,
                    isLabelBold: true,
                    isValueBold: true,
                  ),
                ],
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  thickness: 1.3,
                  color: kAmberDeep.withValues(alpha: 0.45),
                ),
                const SizedBox(height: 12),
                _buildBreakupRow(
                  discountedLabel,
                  fmt(discountedRideFare),
                  labelColor: kInkSoft,
                  valueColor: kInk,
                ),
                if (addonsAmt > 0) ...[
                  const SizedBox(height: 10),
                  _buildBreakupRow(
                    'Add-on Services',
                    '+${fmt(addonsAmt)}',
                    labelColor: kInkSoft,
                    valueColor: kInk,
                  ),
                ],
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: kInputBorder.withValues(alpha: 0.75),
                ),
                const SizedBox(height: 12),
                _buildBreakupRow(
                  'GST',
                  '+${fmt(gstAmt)}',
                  labelColor: kInkSoft,
                  valueColor: kInk,
                ),
                const SizedBox(height: 10),
                _buildBreakupRow(
                  'Platform Charges',
                  '+${fmt(platformAmt)}',
                  labelColor: kInkSoft,
                  valueColor: kInk,
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: kInputBorder.withValues(alpha: 0.75),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'TOTAL AMOUNT',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: kInk,
                      ),
                    ),
                    Text(
                      fmt(_fullWithCharges),
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: kAmberDeep,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: () => Navigator.pop(ctx),
                  child: Container(
                    width: double.infinity,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: kPrimaryGradient,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kAmberDeep),
                      boxShadow: kButtonShadow(opacity: 0.35),
                    ),
                    child: Center(
                      child: Text(
                        'GOT IT',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: kInk,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBreakupRow(
    String label,
    String value, {
    Color labelColor = kInkSoft,
    Color valueColor = kInk,
    bool isLabelBold = false,
    bool isValueBold = true,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 13.5,
              fontWeight: isLabelBold ? FontWeight.w700 : FontWeight.w500,
              color: labelColor,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: isValueBold ? FontWeight.w700 : FontWeight.w500,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildPayButton({
    required String label,
    required String subtitle,
    required bool isPrimary,
    required bool isLoading,
    required VoidCallback? onTap,
  }) {
    final bool isDisabled = onTap == null;

    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        // Dim only the OTHER (idle) button while one of them is loading
        opacity: isDisabled && !isLoading ? 0.55 : 1.0,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            gradient: isPrimary ? kPrimaryGradient : null,
            color: isPrimary ? null : kInputBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isPrimary ? kAmberDeep : kInputBorder),
            boxShadow: isPrimary ? kButtonShadow() : [],
          ),
          child:
              isLoading
                  ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: kInk,
                        strokeWidth: 2.2,
                      ),
                    ),
                  )
                  : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: kInk,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isPrimary ? kInk : kInkSoft,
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

/// Draws the rounded info banner with a downward speech-bubble triangle
/// pointing directly to the selected Pay button.
class _BannerNotchPainter extends CustomPainter {
  final double notchCenterX;
  final double notchHeight;
  final double notchWidth;
  final double radius;

  _BannerNotchPainter({
    required this.notchCenterX,
    required this.notchHeight,
    required this.notchWidth,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double totalH = size.height;
    final double boxH = totalH - notchHeight;
    final double halfNotch = notchWidth / 2.0;

    final double cx = notchCenterX.clamp(
      radius + halfNotch + 2.0,
      w - radius - halfNotch - 2.0,
    );

    final RRect rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, boxH),
      Radius.circular(radius),
    );
    final Path boxPath = Path()..addRRect(rrect);

    final Path notchPath =
        Path()
          ..moveTo(cx - halfNotch, boxH)
          ..lineTo(cx, boxH + notchHeight)
          ..lineTo(cx + halfNotch, boxH)
          ..close();

    final Path bannerPath = Path.combine(
      PathOperation.union,
      boxPath,
      notchPath,
    );

    final Paint fillPaint =
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFE8F8F5), Color(0xFFF3FCFA)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ).createShader(Rect.fromLTWH(0, 0, w, totalH))
          ..style = PaintingStyle.fill;

    final Paint borderPaint =
        Paint()
          ..color = const Color(0xFFB2DFDB)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0;

    canvas.drawPath(bannerPath, fillPaint);
    canvas.drawPath(bannerPath, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _BannerNotchPainter oldDelegate) {
    return oldDelegate.notchCenterX != notchCenterX ||
        oldDelegate.notchHeight != notchHeight ||
        oldDelegate.notchWidth != notchWidth ||
        oldDelegate.radius != radius;
  }
}