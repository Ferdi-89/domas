import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/features/accounts/domain/cash_account.dart';

void main() {
  group('AccountLedgerCalculator', () {
    final sampleAccounts = <CashAccount>[
      const CashAccount(
        id: 1,
        userId: 'u1',
        name: 'BCA Xpresi',
        type: AccountType.bank,
        balance: 6200000,
        minimumThreshold: 1000000,
      ),
      const CashAccount(
        id: 2,
        userId: 'u1',
        name: 'GoPay',
        type: AccountType.eWallet,
        balance: 150000,
        minimumThreshold: 300000,
      ),
      const CashAccount(
        id: 3,
        userId: 'u1',
        name: 'Tunai Kos',
        type: AccountType.cash,
        balance: 750000,
      ),
      const CashAccount(
        id: 4,
        userId: 'u1',
        name: 'Bibit RDPU',
        type: AccountType.investment,
        balance: 2000000,
      ),
      const CashAccount(
        id: 5,
        userId: 'u1',
        name: 'Dompet Lama',
        type: AccountType.eWallet,
        balance: 999999,
        isActive: false,
      ),
    ];

    test('summarizes active accounts liquidity, counts, and low balances', () {
      final summary = AccountLedgerCalculator.summarize(sampleAccounts);

      expect(summary.totalLiquidity, 9100000);
      expect(summary.bankTotal, 6200000);
      expect(summary.eWalletTotal, 150000);
      expect(summary.cashTotal, 750000);
      expect(summary.investmentTotal, 2000000);
      expect(summary.cashAndInvestmentTotal, 2750000);
      expect(summary.activeCount, 4);
      expect(summary.bankCount, 1);
      expect(summary.eWalletCount, 1);
      expect(summary.cashAndInvestmentCount, 2);
      expect(summary.lowBalanceAccounts.map((a) => a.id), [2]);
    });

    test('validates internal transfers accurately', () {
      final bca = sampleAccounts[0];
      final gopay = sampleAccounts[1];
      final inactive = sampleAccounts[4];

      expect(
        AccountLedgerCalculator.validateTransfer(
          fromAccount: bca,
          toAccount: bca,
          amount: 100000,
        ),
        isNotNull,
      );
      expect(
        AccountLedgerCalculator.validateTransfer(
          fromAccount: bca,
          toAccount: inactive,
          amount: 100000,
        ),
        isNotNull,
      );
      expect(
        AccountLedgerCalculator.validateTransfer(
          fromAccount: bca,
          toAccount: gopay,
          amount: 0,
        ),
        isNotNull,
      );
      expect(
        AccountLedgerCalculator.validateTransfer(
          fromAccount: gopay,
          toAccount: bca,
          amount: 500000,
        ),
        isNotNull,
      );
      expect(
        AccountLedgerCalculator.validateTransfer(
          fromAccount: bca,
          toAccount: gopay,
          amount: 300000,
        ),
        isNull,
      );
    });
  });
}
