import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../ui/flags.dart';
import '../../../ui/widgets.dart';
import '../domain/character_class.dart';
import 'pixel_art.dart';

const _countries = [
  'Bosnia and Herzegovina',
  'Croatia',
  'Serbia',
  'Montenegro',
  'Slovenia',
  'North Macedonia',
  'Austria',
  'Germany',
  'Other',
];

class CharacterSelectScreen extends ConsumerStatefulWidget {
  const CharacterSelectScreen({super.key});

  @override
  ConsumerState<CharacterSelectScreen> createState() =>
      _CharacterSelectScreenState();
}

class _CharacterSelectScreenState extends ConsumerState<CharacterSelectScreen> {
  final _name = TextEditingController();
  CharacterClass _class = CharacterClass.warrior;
  String _country = _countries.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _create() {
    if (_name.text.trim().length < 3) {
      setState(() => _error = 'Hero name must be at least 3 characters.');
      return;
    }
    ref
        .read(rosterProvider.notifier)
        .create(
          PlayerCharacter(
            name: _name.text.trim(),
            characterClass: _class,
            country: _country,
          ),
        );
    context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final sk = context.skin;
    return ApeironPage(
      title: 'Create Your Hero',
      subtitle: 'Choose class & details',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 3,
            child: ListView(
              padding: const EdgeInsets.only(right: 10),
              children: [
                for (final c in CharacterClass.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _ClassCard(
                      c: c,
                      selected: _class == c,
                      onTap: () => setState(() => _class = c),
                    ),
                  ),
              ],
            ),
          ),
          Container(width: 2, color: sk.frameDark.withValues(alpha: .6)),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ListView(
              children: [
                Center(
                  child: PortraitFrame(
                    width: 86,
                    height: 92,
                    child: PixelSprite(classSprite(_class), height: 56),
                  ),
                ),
                const SizedBox(height: 8),
                InsetField(
                  controller: _name,
                  hint: 'Hero name',
                  icon: UiIcon.helmet,
                  height: 40,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    CountryFlag(_country, height: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InsetDropdown<String>(
                        value: _country,
                        items: _countries,
                        label: (c) => c,
                        height: 40,
                        onChanged: (v) => setState(() => _country = v),
                      ),
                    ),
                  ],
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _error!,
                      style: UiText.body(
                        sk,
                        size: 12,
                      ).copyWith(color: const Color(0xFFFF8A70)),
                    ),
                  ),
                const SizedBox(height: 10),
                PlankButton(
                  label: 'Create Hero',
                  primary: true,
                  height: 44,
                  onPressed: _create,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({
    required this.c,
    required this.selected,
    required this.onTap,
  });
  final CharacterClass c;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return PlankButton(
      label: '',
      selected: selected,
      height: 54,
      onPressed: onTap,
      child: Row(
        children: [
          UiIconView(classIcon(c), size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.displayName, style: UiText.gold(s, size: 16)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'HP ${c.hp}   MP ${c.mp}   ATK ${c.attack}   '
                    'DEF ${c.defense}   •   ${c.abilityName}',
                    style: UiText.body(s, size: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
