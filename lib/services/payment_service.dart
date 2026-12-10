import 'package:supabase_flutter/supabase_flutter.dart';

class PaymentService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ==========================================
  // CREATE PAYMENT RECORD
  // ==========================================
  Future<Map<String, dynamic>> createPayment({
    required String tripId,
    required String driverId,
    required double amount,
    required String paymentMethod,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    final response = await _supabase.from('payments').insert({
      'trip_id': tripId,
      'student_id': user.id,
      'driver_id': driverId,
      'amount': amount,
      'payment_method': paymentMethod,
      'status': 'pending',
    }).select().single();

    return response;
  }

  // ==========================================
  // MARK AS PAID
  // ==========================================
  Future<void> markAsPaid(String paymentId, {String? referenceNumber}) async {
    await _supabase.from('payments').update({
      'status': 'paid',
      'reference_number': referenceNumber,
      'paid_at': DateTime.now().toIso8601String(),
    }).eq('id', paymentId);

    // Update trip status to completed
    final payment = await _supabase.from('payments').select().eq('id', paymentId).single();
    if (payment['trip_id'] != null) {
      await _supabase.from('trips').update({'status': 'completed'}).eq('id', payment['trip_id']);
    }
  }

  // ==========================================
  // GET STUDENT PAYMENTS
  // ==========================================
  Future<List<Map<String, dynamic>>> getStudentPayments() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];

    final response = await _supabase
        .from('payments')
        .select('*, trip:trips(pickup_address, destination_address)')
        .eq('student_id', user.id)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET DRIVER EARNINGS (All Paid Payments)
  // ==========================================
  Future<List<Map<String, dynamic>>> getDriverEarnings() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];

    final response = await _supabase
        .from('payments')
        .select('*, trip:trips(pickup_address, destination_address)')
        .eq('driver_id', user.id)
        .eq('status', 'paid')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET TOTAL EARNINGS (All-Time)
  // ==========================================
  Future<double> getTotalEarnings() async {
    final payments = await getDriverEarnings();
    return payments.fold<double>(0, (sum, p) => sum + (p['amount'] as num).toDouble());
  }

  // ==========================================
  // GET TODAY'S EARNINGS
  // ==========================================
  Future<double> getTodayEarnings() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return 0;

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).toIso8601String();

    final response = await _supabase
        .from('payments')
        .select('amount')
        .eq('driver_id', user.id)
        .eq('status', 'paid')
        .gte('paid_at', startOfDay);
    
    return (response as List).fold<double>(0, (sum, p) => sum + (p['amount'] as num).toDouble());
  }

  // ==========================================
  // GET THIS WEEK'S EARNINGS
  // ==========================================
  Future<double> getWeekEarnings() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return 0;

    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final startOfWeekStr = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day).toIso8601String();

    final response = await _supabase
        .from('payments')
        .select('amount')
        .eq('driver_id', user.id)
        .eq('status', 'paid')
        .gte('paid_at', startOfWeekStr);
    
    return (response as List).fold<double>(0, (sum, p) => sum + (p['amount'] as num).toDouble());
  }

  // ==========================================
  // GET THIS MONTH'S EARNINGS
  // ==========================================
  Future<double> getMonthEarnings() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return 0;

    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1).toIso8601String();

    final response = await _supabase
        .from('payments')
        .select('amount')
        .eq('driver_id', user.id)
        .eq('status', 'paid')
        .gte('paid_at', startOfMonth);
    
    return (response as List).fold<double>(0, (sum, p) => sum + (p['amount'] as num).toDouble());
  }

  // ==========================================
  // GET RECENT PAYMENTS (Para sa Earnings Screen)
  // ==========================================
  Future<List<Map<String, dynamic>>> getRecentPayments({int limit = 10}) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];

    final response = await _supabase
        .from('payments')
        .select('*, trip:trips(pickup_address, destination_address)')
        .eq('driver_id', user.id)
        .eq('status', 'paid')
        .order('paid_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET PAYMENT BY TRIP ID
  // ==========================================
  Future<Map<String, dynamic>?> getPaymentByTrip(String tripId) async {
    final response = await _supabase
        .from('payments')
        .select()
        .eq('trip_id', tripId)
        .maybeSingle();
    return response;
  }

  // ==========================================
  // CHECK IF TRIP IS PAID
  // ==========================================
  Future<bool> isTripPaid(String tripId) async {
    final payment = await getPaymentByTrip(tripId);
    return payment != null && payment['status'] == 'paid';
  }

  // ==========================================
  // REQUEST PAYOUT
  // ==========================================
  Future<void> requestPayout(double amount) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    if (amount < 100) {
      throw Exception('Minimum payout is ₱100.00');
    }

    // Check kung sapat yung balance
    final total = await getTotalEarnings();
    if (amount > total) {
      throw Exception('Insufficient balance');
    }

    await _supabase.from('payouts').insert({
      'driver_id': user.id,
      'amount': amount,
      'status': 'pending',
    });
  }

  // ==========================================
  // GET DRIVER PAYOUTS
  // ==========================================
  Future<List<Map<String, dynamic>>> getDriverPayouts() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];

    final response = await _supabase
        .from('payouts')
        .select()
        .eq('driver_id', user.id)
        .order('requested_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // GET PAYOUT ELIGIBLE AMOUNT
  // (Total earnings - pending/processing payouts)
  // ==========================================
  Future<double> getEligiblePayoutAmount() async {
    final total = await getTotalEarnings();
    final payouts = await getDriverPayouts();
    
    final pendingPayouts = payouts
        .where((p) => p['status'] == 'pending' || p['status'] == 'processing')
        .fold<double>(0, (sum, p) => sum + (p['amount'] as num).toDouble());

    return total - pendingPayouts;
  }
}