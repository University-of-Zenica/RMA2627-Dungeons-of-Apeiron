import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../data/payment_gateway.dart';
import '../data/shop_controller.dart';
import '../domain/cosmetics.dart';

class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Shop  -  ${hero?.aperon ?? 0} Aperon'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Colours'),
              Tab(text: 'Buy Aperon'),
              Tab(text: 'Payment history'),
            ],
          ),
        ),
        body: hero == null
            ? const Center(child: Text('Create a hero first.'))
            : const TabBarView(
                children: [_CosmeticsTab(), _ProductsTab(), _HistoryTab()],
              ),
      ),
    );
  }
}

void _toast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(
  SnackBar(content: Text(m), duration: const Duration(seconds: 2)),
);

class _CosmeticsTab extends ConsumerWidget {
  const _CosmeticsTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider)!;
    final actions = ref.read(shopActionsProvider);
    return ListView(
      children: [
        for (final c in kCosmetics)
          ListTile(
            leading: CircleAvatar(backgroundColor: c.color, radius: 12),
            title: Text(c.name),
            subtitle: Text(
              c.price > 0 ? '${c.price} Aperon' : 'Premium / default',
            ),
            trailing: hero.ownedTints.contains(c.id)
                ? (hero.tint == c.id
                      ? const Text(
                          'Equipped',
                          style: TextStyle(color: AppColors.gold),
                        )
                      : OutlinedButton(
                          onPressed: () => actions.selectTint(c.id),
                          child: const Text('Equip'),
                        ))
                : (c.price > 0
                      ? FilledButton(
                          onPressed: () {
                            final err = actions.buyTint(c);
                            if (err != null) _toast(context, err);
                          },
                          child: Text('Buy ${c.price}'),
                        )
                      : const Text('Card only')),
          ),
      ],
    );
  }
}

class _ProductsTab extends ConsumerWidget {
  const _ProductsTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider)!;
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Aperon goes to the selected hero, ${hero.name}. '
            'Sandbox payments: no real money is charged. '
            'Test cards: 4242 4242 4242 4242 (Visa), 5555 5555 5555 4444 '
            '(Mastercard), 4000 0000 0000 0002 (declined), '
            '4000 0000 0000 9995 (no funds). Any future expiry, any 3-digit CVC.',
            style: const TextStyle(color: AppColors.parchment, fontSize: 12),
          ),
        ),
        for (final p in kProducts)
          ListTile(
            title: Text(p.name),
            trailing: p.tintId != null && hero.ownedTints.contains(p.tintId)
                ? const Text('Owned')
                : FilledButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => _CheckoutDialog(product: p),
                    ),
                    child: Text(p.price),
                  ),
          ),
      ],
    );
  }
}

class _CheckoutDialog extends ConsumerStatefulWidget {
  const _CheckoutDialog({required this.product});
  final Product product;
  @override
  ConsumerState<_CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends ConsumerState<_CheckoutDialog> {
  final _number = TextEditingController(text: '4242 4242 4242 4242');
  final _expiry = TextEditingController(text: '12/30');
  final _cvc = TextEditingController(text: '123');
  String? _error;
  PaymentRecord? _result;
  bool _busy = false;

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rec = await ref
          .read(shopActionsProvider)
          .purchase(
            widget.product,
            CardDetails(_number.text, _expiry.text, _cvc.text),
          );
      if (mounted) setState(() => _result = rec);
    } on PaymentException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    if (r != null) {
      final ok = r.status == PaymentStatus.succeeded;
      return AlertDialog(
        title: Text(ok ? 'Purchase confirmed' : 'Payment failed'),
        content: Text(
          ok
              ? '${widget.product.name} - ${widget.product.price}\n'
                    '${r.brand} ending ${r.last4}\nReceipt: ${r.id}'
              : '${r.failureReason}\nYou were not charged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: Text('${widget.product.name}  -  ${widget.product.price}'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Sandbox - no real charge',
              style: TextStyle(color: AppColors.gold, fontSize: 12),
            ),
            TextField(
              controller: _number,
              decoration: const InputDecoration(labelText: 'Card number'),
              keyboardType: TextInputType.number,
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _expiry,
                    decoration: const InputDecoration(labelText: 'MM/YY'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _cvc,
                    decoration: const InputDecoration(labelText: 'CVC'),
                    keyboardType: TextInputType.number,
                    obscureText: true,
                  ),
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _pay,
          child: Text('Pay ${widget.product.price}'),
        ),
      ],
    );
  }
}

class _HistoryTab extends ConsumerStatefulWidget {
  const _HistoryTab();
  @override
  ConsumerState<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends ConsumerState<_HistoryTab> {
  late Future<List<PaymentRecord>> _future = _load();

  Future<List<PaymentRecord>> _load() => ref
      .read(paymentGatewayProvider)
      .history(ref.read(authControllerProvider)?.uid ?? 'local');

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PaymentRecord>>(
      future: _future,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data!;
        if (list.isEmpty) return const Center(child: Text('No payments yet.'));
        return ListView(
          children: [
            for (final r in list)
              ListTile(
                dense: true,
                title: Text(
                  '${productById(r.productId).name}  '
                  '\$${(r.amountCents / 100).toStringAsFixed(2)}',
                ),
                subtitle: Text(
                  '${r.brand} ${r.last4}  -  ${r.status.name}'
                  '${r.failureReason != null ? ' (${r.failureReason})' : ''}'
                  '\n${r.time.toLocal().toString().substring(0, 16)}',
                ),
                isThreeLine: true,
                trailing: r.status == PaymentStatus.succeeded
                    ? TextButton(
                        onPressed: () async {
                          final error = await ref
                              .read(shopActionsProvider)
                              .refund(r);
                          if (!context.mounted) return;
                          setState(() => _future = _load());
                          _toast(context, error ?? 'Refund simulated.');
                        },
                        child: const Text('Refund'),
                      )
                    : null,
              ),
          ],
        );
      },
    );
  }
}
