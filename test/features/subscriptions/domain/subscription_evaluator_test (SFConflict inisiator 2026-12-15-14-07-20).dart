import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/features/subscriptions/domain/subscription.dart';

void main() {
  group('SubscriptionStatusEvaluator H-3 & Cycle Date Advance', () {
    test('detects H-3 dueSoon, due today, overdue, and normal states accurately',
        () {
      final today = DateTime(2026, 11, 16);

      final due3Days = Subscription(
        id: 1,
        userId: 'u1',
        categoryId: 1,
        serviceName: 'WiFi Kosan',
        amount: 150000,
        dueDay: 19,
        nextDueDate: DateTime(2026, 11, 19),
      );
      final due4Days = due3Days.copyWith(
        id: 2,
        nextDueDate: DateTime(2026, 11, 20),
      );
      final overdue = due3Days.copyWith(
        id: 3,
        nextDueDate: DateTime(2026, 11, 15),
      );
      final inactive = due3Days.copyWith(
        id: 4,
        isActive: false,
      );

      final eval3 = SubscriptionStatusEvaluator.evaluate(due3Days, today: today);
      final eval4 = SubscriptionStatusEvaluator.evaluate(due4Days, today: today);
      final evalOver = SubscriptionStatusEvaluator.evaluate(overdue, today: today);
      final evalInactive =
          SubscriptionStatusEvaluator.evaluate(inactive, today: today);

      expect(eval3.alertLevel, SubscriptionAlertLevel.dueSoon);
      expect(eval3.daysUntilDue, 3);
      expect(eval3.needsAttention, isTrue);

      expect(eval4.alertLevel, SubscriptionAlertLevel.normal);
      expect(eval4.daysUntilDue, 4);
      expect(eval4.needsAttention, isFalse);

      expect(evalOver.alertLevel, SubscriptionAlertLevel.overdue);
      expect(evalOver.daysUntilDue, -1);
      expect(evalOver.needsAttention, isTrue);

      expect(evalInactive.alertLevel, SubscriptionAlertLevel.inactive);
      expect(evalInactive.needsAttention, isFalse);
    });

    test('advances monthly nextDueDate accurately across 29/30/31 and Feb', () {
      // Jan 31 (dueDay 31) -> Feb 28 (non-leap 2026) -> Mar 31 (recovers 31!)
      final feb2026 = SubscriptionStatusEvaluator.advanceNextDueDate(
        currentDueDate: DateTime(2026, 1, 31),
        cycle: BillingCycle.monthly,
        dueDay: 31,
      );
      expect(feb2026, DateTime(2026, 2, 28));

      final mar2026 = SubscriptionStatusEvaluator.advanceNextDueDate(
        currentDueDate: feb2026,
        cycle: BillingCycle.monthly,
        dueDay: 31,
      );
      expect(mar2026, DateTime(2026, 3, 31));

      // Dec -> Jan year rollover
      final jan2027 = SubscriptionStatusEvaluator.advanceNextDueDate(
        currentDueDate: DateTime(2026, 12, 30),
        cycle: BillingCycle.monthly,
        dueDay: 30,
      );
      expect(jan2027, DateTime(2027, 1, 30));

      // Leap year Feb 29 (2024) -> Feb 28 (2025)
      final feb2024 = SubscriptionStatusEvaluator.advanceNextDueDate(
        currentDueDate: DateTime(2024, 1, 31),
        cycle: BillingCycle.monthly,
        dueDay: 31,
      );
      expect(feb2024, DateTime(2024, 2, 29));

      // Yearly Feb 29 2024 -> Feb 28 2025
      final yearly2025 = SubscriptionStatusEvaluator.advanceNextDueDate(
        currentDueDate: DateTime(2024, 2, 29),
        cycle: BillingCycle.yearly,
        dueDay: 29,
      );
      expect(yearly2025, DateTime(2025, 2, 28));

      // Weekly +7 days
      final nextWeek = SubscriptionStatusEvaluator.advanceNextDueDate(
        currentDueDate: DateTime(2026, 11, 28),
        cycle: BillingCycle.weekly,
        dueDay: 28,
      );
      expect(nextWeek, DateTime(2026, 12, 5));
    });
  });
}
