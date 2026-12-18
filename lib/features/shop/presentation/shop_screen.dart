import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../ui/paint.dart';
import '../../../ui/widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../data/payment_gateway.dart';
import '../data/shop_controller.dart';
import '../domain/cosmetics.dart';

enum _Tab {
  colours('Colours', UiIcon.dye),
  skins('Menu Skins', UiIcon.palette),
  aperon('Buy Aperon', UiIcon.aperonPile),
  history('Payment history', UiIcon.ledger);

  const _Tab(this.label, this.icon);
  final String label;
  final UiIcon icon;
}

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key, this.initialTab});

  /// `skins` opens the Menu Skins tab.
  final String? initialTab;

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  late _Tab _tab = widget.initialTab == 'skins' ? _Tab.skins : _Tab.colours;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final hero = ref.watch(characterProvider);
    return ApeironPage(
      title: 'Shop',
      subtitle: switch (_tab) {
        _Tab.colours => 'Hero colours',
        _Tab.skins => 'Menu skins & customization',
        _Tab.aperon => 'Aperon for ${hero?.name ?? 'your hero'}',
        _Tab.history => 'Your receipts',
      },
      boardPadding: const EdgeInsets.fromLTRB(12, 30, 12, 8),
      actions: [
        CurrencyChip(amount: hero?.aperon ?? 0, label: 'Aperon', height: 32),
      ],
      footer: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in _Tab.values)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: PlankButton(
                  label: t.label,
                  icon: t.icon,
                  height: 38,
                  selected: t == _tab,
                  onPressed: () => setState(() => _tab = t),
                ),
              ),
          ],
        ),
      ),
      child: hero == null
          ? Center(
              child: Text(
                'Create a hero first.',
                style: UiText.body(s, size: 16),
              ),
            )
          : switch (_tab) {
              _Tab.colours => const _ColoursTab(),
              _Tab.skins => const _SkinsTab(),
              _Tab.aperon => const _ProductsTab(),
              _Tab.history => const _HistoryTab(),
            },
    );
  }
}

/// A horizontal shelf of item cards.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.only(bottom: 10),
    itemCount: children.length,
    separatorBuilder: (_, _) => const SizedBox(width: 10),
    itemBuilder: (_, i) => children[i],
  );
}

/// Shop card: name, rarity, a big picture and the buy / equip button.
class _ShopCard extends StatelessWidget {
  const _ShopCard({
    required this.name,
    required this.subtitle,
    required this.picture,
    required this.action,
    this.rarity,
    this.selected = false,
  });
  final String name;
  final String subtitle;
  final Widget picture;
  final Widget action;
  final Rarity? rarity;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return SizedBox(
      width: 158,
      child: CustomPaint(
        painter: _CardPainter(s, selected, rarity?.color),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UiText.gold(s, size: 14),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UiText.dim(s, size: 10),
                    ),
                  ),
                  if (rarity != null) Tag.rarity(rarity!),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(child: Center(child: picture)),
              const SizedBox(height: 4),
              Center(child: action),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardPainter extends CustomPainter {
  _CardPainter(this.skin, this.selected, this.glow);
  final UiSkin skin;
  final bool selected;
  final Color? glow;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    if (selected) {
      canvas.drawRRect(
        r.inflate(2),
        Paint()
          ..color = skin.trim.withValues(alpha: .8)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    UiPaint.surface(canvas, r.outerRect.deflate(6), skin, seed: 31, plank: 400);
    final light = r.outerRect.deflate(6);
    canvas.drawRect(
      light,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, .1),
          radius: .7,
          colors: [
            (glow ?? skin.glow).withValues(alpha: .28),
            Colors.transparent,
          ],
        ).createShader(light),
    );
    UiPaint.frame(canvas, r, skin, thickness: 7, gems: false);
  }

  @override
  bool shouldRepaint(_CardPainter old) =>
      old.skin.id != skin.id || old.selected != selected || old.glow != glow;
}

/// "Buy 25 [crystal]" on an amber button.
Widget _buyButton(int price, VoidCallback? onPressed, {String verb = 'Buy'}) =>
    PlankButton(
      label: '$verb $price',
      primary: true,
      height: 34,
      trailing: const Padding(
        padding: EdgeInsets.only(left: 4),
        child: UiIconView(UiIcon.aperon, size: 20),
      ),
      onPressed: onPressed,
    );

Widget _owned({required bool active, required VoidCallback onEquip}) => active
    ? const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Tag('EQUIPPED', Color(0xFF9AD88A), size: 11),
      )
    : PlankButton(label: 'Equip', height: 34, onPressed: onEquip);

class _ColoursTab extends ConsumerWidget {
  const _ColoursTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider)!;
    final actions = ref.read(shopActionsProvider);
    return _Shelf(
      children: [
        for (final c in kCosmetics)
          _ShopCard(
            name: c.name,
            subtitle: c.price > 0 ? 'Hero colour' : 'Premium colour',
            rarity: c.price == 0 && c.id != 'crimson'
                ? Rarity.legendary
                : Rarity.ofAperon(c.price * 2),
            selected: hero.tint == c.id,
            picture: Stack(
              alignment: Alignment.center,
              children: [
                HeroPortrait(hero.copyWith(tint: c.id), size: 70),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: UiIconView(UiIcon.dye, size: 30, tint: c.color),
                ),
              ],
            ),
            action: hero.ownedTints.contains(c.id)
                ? _owned(
                    active: hero.tint == c.id,
                    onEquip: () => actions.selectTint(c.id),
                  )
                : c.price > 0
                ? _buyButton(
                    c.price,
                    hero.aperon < c.price
                        ? null
                        : () {
                            final err = actions.buyTint(c);
                            if (err != null) toastApeiron(context, err);
                          },
                  )
                : const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Tag('CARD ONLY', Color(0xFFE8B040), size: 10),
                  ),
          ),
      ],
    );
  }
}

class _SkinsTab extends ConsumerWidget {
  const _SkinsTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider)!;
    final actions = ref.read(shopActionsProvider);
    return _Shelf(
      children: [
        for (final skin in kUiSkins)
          _ShopCard(
            name: skin.name,
            subtitle: skin.price == 0 ? 'Starting skin' : 'Menu & HUD skin',
            rarity: Rarity.ofAperon(skin.price),
            selected: hero.uiSkin == skin.id,
            picture: Tooltip(
              message: skin.blurb,
              child: SkinPreview(skin, width: 132, height: 92),
            ),
            action: skin.price == 0 || hero.ownedSkins.contains(skin.id)
                ? _owned(
                    active: hero.uiSkin == skin.id,
                    onEquip: () => actions.selectSkin(skin.id),
                  )
                : _buyButton(
                    skin.price,
                    hero.aperon < skin.price
                        ? null
                        : () {
                            final err = actions.buySkin(skin);
                            toastApeiron(
                              context,
                              err ?? '${skin.name} unlocked!',
                              icon: err == null ? UiIcon.palette : null,
                            );
                          },
                  ),
          ),
      ],
    );
  }
}

/// A miniature of a skin: its backdrop, a framed board and a button.
class SkinPreview extends StatelessWidget {
  const SkinPreview(this.skin, {super.key, this.width = 130, this.height = 90});
  final UiSkin skin;
  final double width, height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _SkinPreviewPainter(skin)),
    ),
  );
}

class _SkinPreviewPainter extends CustomPainter {
  _SkinPreviewPainter(this.skin);
  final UiSkin skin;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn at twice the size and scaled down, so details stay in proportion.
    canvas.save();
    canvas.scale(.5);
    final r = Offset.zero & (size * 2);
    UiPaint.backdrop(canvas, r, skin);
    final board = RRect.fromRectAndRadius(
      Rect.fromLTWH(r.width * .1, r.height * .3, r.width * .8, r.height * .62),
      const Radius.circular(8),
    );
    UiPaint.surface(canvas, board.outerRect.deflate(8), skin, plank: 30);
    UiPaint.frame(canvas, board, skin, thickness: 10, gems: false);
    UiPaint.decor(canvas, board.outerRect, skin, scale: .7);
    UiPaint.banner(
      canvas,
      Rect.fromLTWH(r.width * .2, r.height * .06, r.width * .6, r.height * .3),
      skin,
    );
    UiPaint.button(
      canvas,
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(r.center.dx, board.center.dy + 6),
          width: r.width * .42,
          height: 30,
        ),
        const Radius.circular(6),
      ),
      skin,
      primary: true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkinPreviewPainter old) => old.skin.id != skin.id;
}

class _ProductsTab extends ConsumerWidget {
  const _ProductsTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin;
    final hero = ref.watch(characterProvider)!;
    return Column(
      children: [
        Text(
          'Sandbox payments: no real money is charged. Test cards: '
          '4242 4242 4242 4242 (Visa), 5555 5555 5555 4444 (Mastercard), '
          '4000 0000 0000 0002 (declined), 4000 0000 0000 9995 (no funds).',
          textAlign: TextAlign.center,
          style: UiText.dim(s, size: 10),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _Shelf(
            children: [
              for (final p in kProducts)
                _ShopCard(
                  name: p.name.replaceFirst('Premium tint: ', ''),
                  subtitle: p.tintId != null ? 'Premium colour' : 'Aperon pack',
                  rarity: p.tintId != null
                      ? Rarity.legendary
                      : Rarity.ofAperon(p.aperon),
                  picture: p.tintId != null
                      ? Stack(
                          alignment: Alignment.center,
                          children: [
                            HeroPortrait(
                              hero.copyWith(tint: p.tintId),
                              size: 64,
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: UiIconView(
                                UiIcon.dye,
                                size: 32,
                                tint: tintById(p.tintId!).color,
                              ),
                            ),
                          ],
                        )
                      : UiIconView(
                          p.aperon >= 400
                              ? UiIcon.chest
                              : p.aperon >= 160
                              ? UiIcon.aperonPile
                              : UiIcon.aperon,
                          size: p.aperon >= 400 ? 84 : 72,
                        ),
                  action: p.tintId != null && hero.ownedTints.contains(p.tintId)
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Tag('OWNED', Color(0xFF9AD88A), size: 11),
                        )
                      : PlankButton(
                          label: p.price,
                          primary: true,
                          height: 34,
                          icon: UiIcon.card,
                          onPressed: () => showDialog<void>(
                            context: context,
                            barrierColor: Colors.black.withValues(alpha: .6),
                            builder: (_) => _CheckoutDialog(product: p),
                          ),
                        ),
                ),
            ],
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

  @override
  void dispose() {
    _number.dispose();
    _expiry.dispose();
    _cvc.dispose();
    super.dispose();
  }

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
    final s = context.skin;
    final r = _result;
    if (r != null) {
      final ok = r.status == PaymentStatus.succeeded;
      return ApeironDialog(
        title: ok ? 'Purchase confirmed' : 'Payment failed',
        actions: [
          PlankButton(
            label: 'OK',
            primary: true,
            height: 40,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UiIconView(ok ? UiIcon.check : UiIcon.close, size: 44),
            const SizedBox(height: 6),
            Text(
              ok
                  ? '${widget.product.name} - ${widget.product.price}\n'
                        '${r.brand} ending ${r.last4}\nReceipt: ${r.id}'
                  : '${r.failureReason}\nYou were not charged.',
              textAlign: TextAlign.center,
              style: UiText.body(s, size: 14),
            ),
          ],
        ),
      );
    }
    return ApeironDialog(
      title: 'Checkout',
      onClose: _busy ? null : () => Navigator.of(context).pop(),
      actions: [
        PlankButton(
          label: 'Cancel',
          height: 40,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        PlankButton(
          label: _busy ? 'Paying...' : 'Pay ${widget.product.price}',
          primary: true,
          height: 40,
          onPressed: _busy ? null : _pay,
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${widget.product.name}  -  ${widget.product.price}',
              style: UiText.gold(s, size: 15),
            ),
            Text('Sandbox - no real charge', style: UiText.dim(s, size: 11)),
            const SizedBox(height: 8),
            InsetField(
              controller: _number,
              hint: 'Card number',
              icon: UiIcon.card,
              height: 40,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: InsetField(
                    controller: _expiry,
                    hint: 'MM/YY',
                    icon: UiIcon.hourglass,
                    height: 40,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InsetField(
                    controller: _cvc,
                    hint: 'CVC',
                    icon: UiIcon.padlock,
                    height: 40,
                    obscure: true,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: UiText.body(
                    s,
                    size: 13,
                  ).copyWith(color: const Color(0xFFFF8A70)),
                ),
              ),
          ],
        ),
      ),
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
    final s = context.skin;
    return FutureBuilder<List<PaymentRecord>>(
      future: _future,
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: ApeironLoader());
        final list = snap.data!;
        if (list.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const UiIconView(UiIcon.ledger, size: 56),
                const SizedBox(height: 6),
                Text('No payments yet.', style: UiText.body(s, size: 15)),
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.only(right: 10),
          children: [
            for (final r in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InsetBox(
                  padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                  child: Row(
                    children: [
                      UiIconView(
                        productById(r.productId).tintId != null
                            ? UiIcon.dye
                            : UiIcon.aperonPile,
                        size: 34,
                        tint: switch (productById(r.productId).tintId) {
                          final t? => tintById(t).color,
                          null => null,
                        },
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${productById(r.productId).name}  '
                              '\$${(r.amountCents / 100).toStringAsFixed(2)}',
                              style: UiText.gold(s, size: 14),
                            ),
                            Text(
                              '${r.brand} ${r.last4}  -  ${r.status.name}'
                              '${r.failureReason != null ? ' (${r.failureReason})' : ''}'
                              '   ${r.time.toLocal().toString().substring(0, 16)}',
                              style: UiText.dim(s, size: 11),
                            ),
                          ],
                        ),
                      ),
                      if (r.status == PaymentStatus.succeeded)
                        PlankButton(
                          label: 'Refund',
                          height: 32,
                          onPressed: () async {
                            final error = await ref
                                .read(shopActionsProvider)
                                .refund(r);
                            if (!context.mounted) return;
                            setState(() => _future = _load());
                            toastApeiron(context, error ?? 'Refund simulated.');
                          },
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
