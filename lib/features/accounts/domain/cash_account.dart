/// Jenis sumber dana/akun kas sesuai field `type` pada koleksi Firestore `accounts`.
enum AccountType {
  bank('bank', 'Rekening Bank', 'REKENING BANK'),
  eWallet('e_wallet', 'E-Wallet', 'DOMPET DIGITAL'),
  cash('cash', 'Kas Tunai', 'KAS FISIK'),
  investment('investment', 'Cadangan / Investasi', 'INSTRUMEN CADANGAN');

  const AccountType(this.dbValue, this.label, this.shortTag);

  final String dbValue;
  final String label;
  final String shortTag;

  static AccountType fromDb(String raw) {
    return AccountType.values.firstWhere(
      (value) => value.dbValue == raw,
      orElse: () => AccountType.cash,
    );
  }
}

/// Entitas sumber dana/kantong saldo (dokumen koleksi Firestore `accounts`).
class CashAccount {
  const CashAccount({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    this.accountNumber,
    required this.balance,
    this.minimumThreshold = 0,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String userId;
  final String name;
  final AccountType type;
  final String? accountNumber;
  final double balance;
  final double minimumThreshold;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isBelowThreshold =>
      isActive && minimumThreshold > 0 && balance < minimumThreshold;

  factory CashAccount.fromMap(Map<String, dynamic> map) {
    return CashAccount(
      id: (map['id'] as num).toInt(),
      userId: (map['user_id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      type: AccountType.fromDb((map['type'] ?? 'cash').toString()),
      accountNumber: map['account_number']?.toString(),
      balance: _parseDouble(map['balance']),
      minimumThreshold: _parseDouble(map['minimum_threshold']),
      isActive: map['is_active'] as bool? ?? true,
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((map['updated_at'] ?? '').toString()),
    );
  }

  CashAccount copyWith({
    int? id,
    String? userId,
    String? name,
    AccountType? type,
    String? accountNumber,
    bool clearAccountNumber = false,
    double? balance,
    double? minimumThreshold,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CashAccount(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      type: type ?? this.type,
      accountNumber:
          clearAccountNumber ? null : (accountNumber ?? this.accountNumber),
      balance: balance ?? this.balance,
      minimumThreshold: minimumThreshold ?? this.minimumThreshold,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static double _parseDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }
}

/// Entitas log pindah saldo antar akun (dokumen koleksi Firestore `account_transfers`).
class AccountTransfer {
  const AccountTransfer({
    required this.id,
    required this.userId,
    required this.fromAccountId,
    required this.toAccountId,
    required this.amount,
    this.note,
    required this.transferredAt,
    this.createdAt,
  });

  final int id;
  final String userId;
  final int fromAccountId;
  final int toAccountId;
  final double amount;
  final String? note;
  final DateTime transferredAt;
  final DateTime? createdAt;

  factory AccountTransfer.fromMap(Map<String, dynamic> map) {
    return AccountTransfer(
      id: (map['id'] as num).toInt(),
      userId: (map['user_id'] ?? '').toString(),
      fromAccountId: (map['from_account_id'] as num).toInt(),
      toAccountId: (map['to_account_id'] as num).toInt(),
      amount: CashAccount._parseDouble(map['amount']),
      note: map['note']?.toString(),
      transferredAt:
          DateTime.tryParse((map['transferred_at'] ?? '').toString()) ??
              DateTime.now(),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
    );
  }
}

/// Hasil kalkulasi ringkasan likuiditas & alokasi kas.
class AccountLiquiditySummary {
  const AccountLiquiditySummary({
    required this.totalLiquidity,
    required this.bankTotal,
    required this.eWalletTotal,
    required this.cashAndInvestmentTotal,
    required this.cashTotal,
    required this.investmentTotal,
    required this.activeCount,
    required this.bankCount,
    required this.eWalletCount,
    required this.cashAndInvestmentCount,
    required this.lowBalanceAccounts,
  });

  final double totalLiquidity;
  final double bankTotal;
  final double eWalletTotal;
  final double cashAndInvestmentTotal;
  final double cashTotal;
  final double investmentTotal;
  final int activeCount;
  final int bankCount;
  final int eWalletCount;
  final int cashAndInvestmentCount;
  final List<CashAccount> lowBalanceAccounts;

  double ratioFor(double part) {
    if (totalLiquidity <= 0) return 0.0;
    return (part / totalLiquidity).clamp(0.0, 1.0);
  }
}

/// Layanan kalkulasi murni untuk likuiditas kas, alokasi, dan validasi transfer internal.
class AccountLedgerCalculator {
  const AccountLedgerCalculator._();

  static AccountLiquiditySummary summarize(List<CashAccount> accounts) {
    final active = accounts.where((a) => a.isActive).toList(growable: false);

    double total = 0;
    double bank = 0;
    double eWallet = 0;
    double cash = 0;
    double investment = 0;

    int bankCount = 0;
    int eWalletCount = 0;
    int cashInvCount = 0;
    final lowBalance = <CashAccount>[];

    for (final account in active) {
      total += account.balance;
      switch (account.type) {
        case AccountType.bank:
          bank += account.balance;
          bankCount++;
        case AccountType.eWallet:
          eWallet += account.balance;
          eWalletCount++;
        case AccountType.cash:
          cash += account.balance;
          cashInvCount++;
        case AccountType.investment:
          investment += account.balance;
          cashInvCount++;
      }

      if (account.isBelowThreshold) {
        lowBalance.add(account);
      }
    }

    return AccountLiquiditySummary(
      totalLiquidity: total,
      bankTotal: bank,
      eWalletTotal: eWallet,
      cashAndInvestmentTotal: cash + investment,
      cashTotal: cash,
      investmentTotal: investment,
      activeCount: active.length,
      bankCount: bankCount,
      eWalletCount: eWalletCount,
      cashAndInvestmentCount: cashInvCount,
      lowBalanceAccounts: lowBalance,
    );
  }

  /// Memvalidasi parameter transfer antar akun sebelum dikirim ke Firestore.
  /// Mengembalikan pesan error dalam Bahasa Indonesia atau `null` jika valid.
  static String? validateTransfer({
    required CashAccount? fromAccount,
    required CashAccount? toAccount,
    required double amount,
  }) {
    if (fromAccount == null || toAccount == null) {
      return 'Pilih rekening asal dan rekening tujuan terlebih dahulu.';
    }
    if (fromAccount.id == toAccount.id) {
      return 'Akun asal dan akun tujuan tidak boleh sama.';
    }
    if (!fromAccount.isActive || !toAccount.isActive) {
      return 'Kedua akun harus berstatus aktif untuk melakukan transfer.';
    }
    if (amount <= 0) {
      return 'Nominal transfer harus lebih dari Rp 0.';
    }
    if (fromAccount.balance < amount) {
      return 'Saldo pada ${fromAccount.name} tidak mencukupi untuk transfer ini.';
    }
    return null;
  }
}
