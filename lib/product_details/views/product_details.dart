import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorstep/app_theme.dart';
import 'package:doorstep/home/models/service_item.dart';
import 'package:doorstep/home/viewmodels/home_view_model.dart';

class ProductDetailsScreen extends StatelessWidget {
  const ProductDetailsScreen({super.key});

  static const String _hardcodedTransactionId = 'TXN_5001';

  static const List<String> _steps = [
    'Click on Apply',
    'Pay for the service',
    'Fill the details',
    'Application completed',
  ];

  @override
  Widget build(BuildContext context) {
    final service = ModalRoute.of(context)!.settings.arguments as ServiceItem;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Details'),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: () => _showApplyDialog(context, service),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.seedColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: const Text(
              'Apply',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: service.colors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    service.description,
                    style: const TextStyle(
                      color: Color(0xFFE8F7FC),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Description',
              style: TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${service.title} service lets the user review the details and continue with the application process.',
              style: const TextStyle(
                color: AppTheme.secondaryTextColor,
                fontSize: 15,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Document Required',
              style: TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: AppTheme.cardShadowColor,
                    blurRadius: 18,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: const [
                  _DocumentTile(title: 'Addhar Card'),
                  _DocumentTile(title: 'Pan Card'),
                  _DocumentTile(title: 'Passport Size Photo'),
                  _DocumentTile(title: 'Signature', isLast: true),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Process Steps',
              style: TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: AppTheme.cardShadowColor,
                    blurRadius: 18,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: List.generate(
                  _steps.length,
                  (index) => _StepTile(
                    title: _steps[index],
                    stepNumber: index + 1,
                    isLast: index == _steps.length - 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showApplyDialog(BuildContext context, ServiceItem service) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        bool isLoading = false;
        bool isPaid = false;
        String? errorMessage;

        return StatefulBuilder(
          builder: (dialogContext, setState) {
            Future<void> handlePayment() async {
              setState(() {
                isLoading = true;
                errorMessage = null;
              });

              try {
                final userId = Supabase.instance.client.auth.currentUser?.id;
                if (userId == null || userId.isEmpty) {
                  throw Exception('User not signed in.');
                }

                await Supabase.instance.client.from('orders').insert({
                  'user_id': userId,
                  'product_name': service.title,
                  'status': 'in_progress',
                  'transaction_id': _hardcodedTransactionId,
                  'message': 'Payment received. Your application is being processed.',
                });

                setState(() {
                  isPaid = true;
                });
              } on PostgrestException catch (error) {
                setState(() {
                  errorMessage = error.message;
                });
              } catch (_) {
                setState(() {
                  errorMessage = 'Unable to create the order right now.';
                });
              } finally {
                setState(() {
                  isLoading = false;
                });
              }
            }

            void goToOrders() {
              context.read<HomeViewModel>().updateCurrentIndex(
                    HomeViewModel.ordersTabIndex,
                  );
              Navigator.of(dialogContext).pop();
              Navigator.of(context).pop();
            }

            return Dialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: isPaid
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  Color(0xFF239D55),
                                  Color(0xFF53C87B),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Payment Successful',
                            style: TextStyle(
                              color: AppTheme.primaryTextColor,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Your order has been created successfully.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: goToOrders,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.seedColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text(
                                'Go to Orders',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Application Progress',
                            style: TextStyle(
                              color: AppTheme.primaryTextColor,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Your application has started. Follow the remaining steps to complete it.',
                            style: TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ...List.generate(
                            _steps.length,
                            (index) => _StepTile(
                              title: _steps[index],
                              stepNumber: index + 1,
                              isLast: index == _steps.length - 1,
                              isCompleted: index == 0,
                            ),
                          ),
                          if (errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              errorMessage!,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : handlePayment,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.seedColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                          Colors.white,
                                        ),
                                      ),
                                    )
                                  : const Text(
                                      'Pay for the service',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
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
      },
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.title,
    this.isLast = false,
  });

  final String title;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      margin: EdgeInsets.only(bottom: isLast ? 0 : 14),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(
                  color: Color(0xFFE3EEF3),
                ),
              ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.description_outlined,
            color: AppTheme.seedColor,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.title,
    required this.stepNumber,
    required this.isLast,
    this.isCompleted = false,
  });

  final String title;
  final int stepNumber;
  final bool isLast;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final stepColor =
        isCompleted ? const Color(0xFF2EAD62) : AppTheme.seedColor;
    final connectorColor =
        isCompleted ? const Color(0xFFBEE7CC) : const Color(0xFFD6EAF1);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: isCompleted
                        ? const [Color(0xFF239D55), Color(0xFF53C87B)]
                        : const [AppTheme.seedColor, AppTheme.splashLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                alignment: Alignment.center,
                child: isCompleted
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : Text(
                        '$stepNumber',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    color: connectorColor,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18, top: 6),
              child: Text(
                title,
                style: TextStyle(
                  color: isCompleted ? stepColor : AppTheme.primaryTextColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
