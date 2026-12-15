import 'package:cloud_firestore/cloud_firestore.dart';

/// Something sold for real (sandbox) money.
class Product {
  const Product(
    this.id,
    this.name,
    this.priceCents, {
    this.aperon = 0,
    this.tintId,
  });
  final String id;
  final String name;
  final int priceCents;
  final int aperon;
  final String? tintId;

  String get price => '\$${(priceCents / 100).toStringAsFixed(2)}';
}

const kProducts = [
  Product('aperon_50', '50 Aperon', 99, aperon: 50),
  Product('aperon_160', '160 Aperon', 249, aperon: 160),
  Product('aperon_400', '400 Aperon', 499, aperon: 400),
  Product('tint_royal', 'Premium tint: Royal Gold', 199, tintId: 'royal'),
  Product('tint_shadow', 'Premium tint: Shadow Black', 199, tintId: 'shadow'),
];

/// Old receipts may name products that are no longer sold.
Product productById(String id) => kProducts.firstWhere(
  (p) => p.id == id,
  orElse: () => Product(id, 'Retired product', 0),
);

enum PaymentStatus { succeeded, failed, refunded }

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.productId,
    required this.amountCents,
    required this.status,
    required this.brand,
    required this.last4,
    required this.time,
    this.failureReason,
    this.heroId,
  });
  final String id;
  final String productId;
  final int amountCents;
  final PaymentStatus status;
  final String brand;
  final String last4;
  final DateTime time;
  final String? failureReason;

  /// The hero that received the goods.
  final String? heroId;

  PaymentRecord copyWith({PaymentStatus? status}) => PaymentRecord(
    id: id,
    productId: productId,
    amountCents: amountCents,
    status: status ?? this.status,
    brand: brand,
    last4: last4,
    time: time,
    failureReason: failureReason,
    heroId: heroId,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'productId': productId,
    'amountCents': amountCents,
    'status': status.name,
    'brand': brand,
    'last4': last4,
    'time': time.millisecondsSinceEpoch,
    'failureReason': failureReason,
    'heroId': heroId,
  };

  static PaymentRecord fromMap(Map<String, dynamic> m) => PaymentRecord(
    id: m['id'] as String,
    productId: m['productId'] as String,
    amountCents: (m['amountCents'] as num).toInt(),
    status: PaymentStatus.values.firstWhere((s) => s.name == m['status']),
    brand: m['brand'] as String,
    last4: m['last4'] as String,
    time: DateTime.fromMillisecondsSinceEpoch((m['time'] as num).toInt()),
    failureReason: m['failureReason'] as String?,
    heroId: m['heroId'] as String?,
  );
}

class CardDetails {
  const CardDetails(this.number, this.expiry, this.cvc);
  final String number; // digits, spaces allowed
  final String expiry; // MM/YY
  final String cvc;
}

class PaymentException implements Exception {
  PaymentException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class PaymentGateway {
  /// Charges the card. Declines are returned as a `failed` record;
  /// malformed input throws [PaymentException].
  Future<PaymentRecord> charge(
    String uid,
    Product product,
    CardDetails card, {
    String? heroId,
  });
  Future<PaymentRecord> refund(String uid, String paymentId);
  Future<List<PaymentRecord>> history(String uid);
}

/// Stores the payment history per user.
abstract class PaymentLog {
  Future<List<PaymentRecord>> load(String uid);
  Future<void> save(String uid, List<PaymentRecord> records);
}

class InMemoryPaymentLog implements PaymentLog {
  final Map<String, List<PaymentRecord>> _data = {};
  @override
  Future<List<PaymentRecord>> load(String uid) async => _data[uid] ?? [];
  @override
  Future<void> save(String uid, List<PaymentRecord> records) async =>
      _data[uid] = List.of(records);
}

class FirestorePaymentLog implements PaymentLog {
  FirestorePaymentLog([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  @override
  Future<List<PaymentRecord>> load(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    final list = snap.data()?['payments'];
    if (list is! List) return [];
    return [
      for (final m in list)
        PaymentRecord.fromMap(Map<String, dynamic>.from(m as Map)),
    ];
  }

  @override
  Future<void> save(String uid, List<PaymentRecord> records) =>
      _db.collection('users').doc(uid).set({
        'payments': [for (final r in records) r.toMap()],
      }, SetOptions(merge: true));
}

/// SANDBOX / LOCAL DEVELOPMENT MODE: simulates a card processor. No real
/// money moves. Test cards: 4242 4242 4242 4242 (Visa) and
/// 5555 5555 5555 4444 (Mastercard) succeed; 4000 0000 0000 0002 is
/// declined; 4000 0000 0000 9995 has insufficient funds.
class MockPaymentGateway implements PaymentGateway {
  MockPaymentGateway({PaymentLog? log, DateTime Function()? clock})
    : _log = log ?? InMemoryPaymentLog(),
      _clock = clock ?? DateTime.now;

  final PaymentLog _log;
  final DateTime Function() _clock;
  int _seq = 0;

  static const declined = '4000000000000002';
  static const noFunds = '4000000000009995';

  static String? brandOf(String digits) {
    if (digits.startsWith('4')) return 'Visa';
    final two = digits.length >= 2
        ? int.tryParse(digits.substring(0, 2))
        : null;
    final four = digits.length >= 4
        ? int.tryParse(digits.substring(0, 4))
        : null;
    if ((two != null && two >= 51 && two <= 55) ||
        (four != null && four >= 2221 && four <= 2720)) {
      return 'Mastercard';
    }
    return null;
  }

  static bool luhn(String digits) {
    var sum = 0;
    var alt = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var d = int.parse(digits[i]);
      if (alt) {
        d *= 2;
        if (d > 9) d -= 9;
      }
      sum += d;
      alt = !alt;
    }
    return sum % 10 == 0;
  }

  @override
  Future<PaymentRecord> charge(
    String uid,
    Product product,
    CardDetails card, {
    String? heroId,
  }) async {
    final digits = card.number.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\d{16}$').hasMatch(digits) || !luhn(digits)) {
      throw PaymentException('Invalid card number.');
    }
    final brand = brandOf(digits);
    if (brand == null) {
      throw PaymentException('Only Visa and Mastercard are accepted.');
    }
    final m = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(card.expiry.trim());
    final now = _clock();
    if (m == null) throw PaymentException('Expiry must be MM/YY.');
    final month = int.parse(m.group(1)!);
    final year = 2000 + int.parse(m.group(2)!);
    if (month < 1 || month > 12) {
      throw PaymentException('Invalid expiry month.');
    }
    if (DateTime(year, month + 1).isBefore(now)) {
      throw PaymentException('Card has expired.');
    }
    if (!RegExp(r'^\d{3}$').hasMatch(card.cvc)) {
      throw PaymentException('CVC must be 3 digits.');
    }

    String? failure;
    if (digits == declined) failure = 'Card declined by issuer.';
    if (digits == noFunds) failure = 'Insufficient funds.';
    final record = PaymentRecord(
      id: 'pay_${now.millisecondsSinceEpoch}_${_seq++}',
      productId: product.id,
      amountCents: product.priceCents,
      status: failure == null ? PaymentStatus.succeeded : PaymentStatus.failed,
      brand: brand,
      last4: digits.substring(12),
      time: now,
      failureReason: failure,
      heroId: heroId,
    );
    final all = [record, ...await _log.load(uid)];
    await _log.save(uid, all);
    return record;
  }

  @override
  Future<PaymentRecord> refund(String uid, String paymentId) async {
    final all = await _log.load(uid);
    final i = all.indexWhere((r) => r.id == paymentId);
    if (i < 0) throw PaymentException('Payment not found.');
    if (all[i].status != PaymentStatus.succeeded) {
      throw PaymentException('Only successful payments can be refunded.');
    }
    all[i] = all[i].copyWith(status: PaymentStatus.refunded);
    await _log.save(uid, all);
    return all[i];
  }

  @override
  Future<List<PaymentRecord>> history(String uid) => _log.load(uid);
}
