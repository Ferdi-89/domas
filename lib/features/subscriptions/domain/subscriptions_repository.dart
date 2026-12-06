import 'subscription.dart';

/// Kontrak repository untuk modul Langganan Berkala (`UC-28` - `UC-34`).
abstract class SubscriptionsRepository {
  Future<List<Subscription>> fetchSubscriptions();

  Future<Subscription> createSubscription({
    required String serviceName,
    required int categoryId,
    int? accountId,
    required double amount,
    required BillingCycle billingCycle,
    required int dueDay,
    required DateTime nextDueDate,
    int reminderDaysBefore = 3,
    bool isActive = true,
  });

  Future<Subscription> updateSubscription({
    required int id,
    required String serviceName,
    required int categoryId,
    int? accountId,
    required double amount,
    required BillingCycle billingCycle,
    required int dueDay,
    required DateTime nextDueDate,
    int reminderDaysBefore = 3,
    bool isActive = true,
  });

  Future<void> deleteSubscription(int id);

  Future<PaySubscriptionResult> paySubscription({
    required int subscriptionId,
    int? accountId,
    DateTime? paidAt,
  });
}
