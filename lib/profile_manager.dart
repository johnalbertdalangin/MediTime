import 'package:flutter/material.dart';
import 'components.dart';
import 'models.dart';
import 'store.dart';
import 'scope.dart';
import 'theme.dart';
import 'flows.dart';

class ProfileManagerPage extends StatefulWidget {
  const ProfileManagerPage({super.key});
  @override State<ProfileManagerPage> createState() => _ProfileManagerState();
}

class _ProfileManagerState extends State<ProfileManagerPage> {
  final selected = <String>{};
  String search = '';

  Future<void> _deleteSelected() async {
    if (selected.isEmpty) return;
    final s = StoreScope.of(context);
    final count = selected.length;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Delete $count profile${count == 1 ? '' : 's'}?'),
      content: const Text('Their medication schedules, dose history and saved photos will also be permanently deleted. This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete permanently', style: TextStyle(color: Colors.red))),
      ],
    ));
    if (confirmed != true || !mounted) return;
    s.deleteProfiles(Set<String>.from(selected));
    setState(selected.clear);
    if (s.profiles.isEmpty) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final profiles = s.profiles.where((p) => p.name.toLowerCase().contains(search.toLowerCase())).toList();
    return Scaffold(backgroundColor: MT.bg,
      appBar: AppBar(title: const Text('Manage care circle'), backgroundColor: MT.bg),
      body: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 8), child: TextField(
          onChanged: (value) => setState(() => search = value),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search profiles to select'),
        )),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(children: [
          Text('${selected.length} selected', style: const TextStyle(color: MT.forest, fontWeight: FontWeight.bold)),
          const Spacer(),
          TextButton(onPressed: profiles.isEmpty ? null : () => setState(() {
            if (profiles.every((p) => selected.contains(p.id))) {
              selected.removeAll(profiles.map((p) => p.id));
            } else { selected.addAll(profiles.map((p) => p.id)); }
          }), child: const Text('Select / clear all')),
        ])),
        Expanded(child: ListView.builder(
          itemCount: profiles.length,
          itemBuilder: (context, index) {
            final p = profiles[index];
            return CheckboxListTile(value: selected.contains(p.id),
              secondary: AvatarBadge(profile: p),
              title: Text(p.name), subtitle: Text(p.kind == ProfileKind.pet ? 'Pet' : 'Person'),
              onChanged: (v) => setState(() {
                if (v == true) { selected.add(p.id); } else { selected.remove(p.id); }
              }),
            );
          },
        )),
        if (MediaQuery.viewInsetsOf(context).bottom == 0)
          Padding(padding: const EdgeInsets.fromLTRB(20, 9, 20, 18), child: Column(children: [
          GreenButton('Delete selected (${selected.length})',
            onPressed: selected.isEmpty ? null : _deleteSelected),
          const SizedBox(height: 9),
          GreenButton('Add a person', light: true,
            onPressed: () => openScreen(context, const PersonFormPage())),
          const SizedBox(height: 9),
          GreenButton('Add a pet', light: true,
            onPressed: () => openScreen(context, const PetFormPage())),
        ])),
      ])),
    );
  }
}

