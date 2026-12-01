import 'cash_account.dart';

/// Kontrak repositori untuk Sumber Dana (`public.accounts`) & Transfer Internal.
abstract interface class AccountsRepository {
  Future<List<CashAccount>> fetchAccounts();

  Future<CashAccount> createAccount({
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  });

  Future<CashAccount> updateAccount({
    required int id,
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  });

  Future<void> deleteAccount(int id);

  Future<List<AccountTransfer>> fetchTransfers({int limit = 25});

  Future<AccountTransfer> transferBetweenAccounts({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    String? note,
  });
}
