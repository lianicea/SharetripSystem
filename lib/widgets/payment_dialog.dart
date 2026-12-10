import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../services/payment_service.dart';

class PaymentDialog extends StatefulWidget {
  final String tripId;
  final String driverId;
  final double amount;

  const PaymentDialog({
    super.key,
    required this.tripId,
    required this.driverId,
    required this.amount,
  });

  @override
  State<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<PaymentDialog> {
  String _selectedMethod = 'cash';
  bool _isProcessing = false;
  final PaymentService _paymentService = PaymentService();

  final List<Map<String, dynamic>> _methods = [
    {'id': 'cash', 'name': 'Cash', 'icon': Icons.money},
    {'id': 'gcash', 'name': 'GCash', 'icon': Icons.account_balance_wallet},
    {'id': 'maya', 'name': 'Maya', 'icon': Icons.credit_card},
    {'id': 'card', 'name': 'Card', 'icon': Icons.credit_card_outlined},
  ];

  Future<void> _processPayment() async {
    setState(() => _isProcessing = true);

    try {
      final payment = await _paymentService.createPayment(
        tripId: widget.tripId,
        driverId: widget.driverId,
        amount: widget.amount,
        paymentMethod: _selectedMethod,
      );

      // Simulate payment processing
      await Future.delayed(const Duration(seconds: 2));

      // Mark as paid (in real app, this would be after payment gateway confirmation)
      await _paymentService.markAsPaid(payment['id']);

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment successful!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment failed: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64, height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F1FF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.payment, color: AppColors.primaryPurple, size: 32),
            ),
            const SizedBox(height: 16),
            const Text(
              'Complete Payment',
              style: TextStyle(color: AppColors.textDark, fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '₱${widget.amount.toStringAsFixed(2)}',
              style: const TextStyle(color: AppColors.primaryPurple, fontSize: 32, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 24),
            const Text(
              'Select Payment Method',
              style: TextStyle(color: AppColors.textGrey, fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            // Payment Methods
            Column(
              children: _methods.map((method) {
                final isSelected = _selectedMethod == method['id'];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedMethod = method['id']),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFFF0F1FF) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? AppColors.primaryPurple : AppColors.inputBorder,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(method['icon'], color: isSelected ? AppColors.primaryPurple : AppColors.textGrey, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              method['name'],
                              style: TextStyle(
                                color: isSelected ? AppColors.primaryPurple : AppColors.textDark,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (isSelected)
                            const Icon(Icons.check_circle, color: AppColors.primaryPurple, size: 20),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            // Buttons
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _isProcessing ? null : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textGrey,
                        side: const BorderSide(color: AppColors.inputBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Cancel', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isProcessing ? null : _processPayment,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isProcessing
                          ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Text('Pay Now', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}