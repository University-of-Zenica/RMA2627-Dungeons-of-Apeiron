import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../domain/character_class.dart';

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
  int _avatar = 0;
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
        .read(characterProvider.notifier)
        .create(
          PlayerCharacter(
            name: _name.text.trim(),
            characterClass: _class,
            avatarIndex: _avatar,
            country: _country,
          ),
        );
    context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Your Hero')),
      body: Row(
        children: [
          Expanded(
            flex: 3,
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final c in CharacterClass.values)
                  Card(
                    shape: _class == c
                        ? const RoundedRectangleBorder(
                            side: BorderSide(color: AppColors.gold, width: 2),
                          )
                        : null,
                    child: ListTile(
                      onTap: () => setState(() => _class = c),
                      title: Text(
                        c.displayName,
                        style: const TextStyle(color: AppColors.gold),
                      ),
                      subtitle: Text(
                        'HP ${c.hp}  MP ${c.mp}  ATK ${c.attack}  DEF ${c.defense}  •  Skill: ${c.abilityName}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Hero name'),
                ),
                const SizedBox(height: 12),
                const Text('Avatar'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < avatarIcons.length; i++)
                      ChoiceChip(
                        label: Text(
                          avatarIcons[i],
                          style: const TextStyle(fontSize: 22),
                        ),
                        selected: _avatar == i,
                        onSelected: (_) => setState(() => _avatar = i),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _country,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Country'),
                  items: [
                    for (final c in _countries)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _country = v ?? _country),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _create,
                  child: const Text('Create Hero'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
