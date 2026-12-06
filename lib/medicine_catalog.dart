import 'dart:convert';

import 'package:flutter/services.dart';

class MedicineCatalogEntry {
  const MedicineCatalogEntry({
    required this.name,
    required this.aliases,
    required this.specialties,
    required this.strengths,
    this.brands = const [],
  });

  final String name;
  final List<String> aliases;
  final List<String> specialties;
  final List<String> strengths;
  final List<String> brands;

  List<String> get suggestionNames {
    final suggestions = strengths.isEmpty
        ? <String>[name]
        : strengths.map((strength) => '$name $strength').toList();
    suggestions.addAll(brands.map((brand) => '$brand — $name'));
    return suggestions;
  }

  factory MedicineCatalogEntry.fromJson(Map<String, dynamic> json) {
    final specialties = (json['specialties'] as List? ?? const [])
        .map((value) => _normalizeCatalogSpecialty('$value'))
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
    final sourceStrengths =
        json['strength_examples'] ?? json['strengths'] ?? const [];
    return MedicineCatalogEntry(
      name: '${json['generic_name'] ?? json['name'] ?? ''}'.trim(),
      aliases: (json['aliases'] as List? ?? const [])
          .map((value) => '$value'.trim())
          .where((value) => value.isNotEmpty)
          .toList(),
      brands: (json['brand_names'] as List? ?? const [])
          .map((value) => '$value'.trim())
          .where((value) => value.isNotEmpty)
          .toList(),
      specialties: specialties,
      strengths: (sourceStrengths as List)
          .map((value) => '$value'.trim())
          .where((value) => value.isNotEmpty && value != 'product-specific')
          .toList(),
    );
  }

  bool matchesPrefix(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    return name.toLowerCase().startsWith(normalized) ||
        aliases.any((alias) => alias.toLowerCase().startsWith(normalized)) ||
        brands.any((brand) => brand.toLowerCase().startsWith(normalized));
  }

  List<String> suggestionsForPrefix(String query) {
    final prefix = query.trim().toLowerCase();
    final result = <String>{
      ...suggestionNames.where((value) => value.toLowerCase().startsWith(prefix)),
    };
    if (name.toLowerCase().startsWith(prefix) ||
        aliases.any((alias) => alias.toLowerCase().startsWith(prefix))) {
      result.addAll(suggestionNames.where((value) => value.startsWith('$name ')));
      if (result.isEmpty) result.add(name);
    }
    for (final brand in brands) {
      if (brand.toLowerCase().startsWith(prefix)) result.add('$brand — $name');
    }
    return result.toList();
  }
}

String _normalizeCatalogSpecialty(String value) {
  final key = value.trim().toLowerCase().replaceAll(' ', '_');
  const aliases = {
    'general_medicine': 'general_physician',
    'emergency_medicine': 'general_physician',
    'hospital_medicine': 'general_physician',
    'dentistry': 'dentist',
    'paediatrics': 'paediatrician',
    'pediatrics': 'paediatrician',
    'cardiology': 'cardiologist',
    'dermatology': 'dermatologist',
    'gynaecology': 'gynaecologist',
    'obstetrics': 'gynaecologist',
    'orthopaedics': 'orthopaedic',
    'neurology': 'neurologist',
    'ophthalmology': 'ophthalmologist',
    'psychiatry': 'psychiatrist',
    'urology': 'urologist',
    'gastroenterology': 'gastroenterologist',
    'respiratory': 'pulmonologist',
    'ent': 'ent_specialist',
    'endocrinology': 'endocrinologist',
    'diabetology': 'endocrinologist',
  };
  return aliases[key] ?? key;
}

class MedicineCatalog {
  MedicineCatalog._();

  static const _profileSpecialties = {
    'general_physician',
    'cardiologist',
    'dermatologist',
    'gynaecologist',
    'paediatrician',
    'orthopaedic',
    'neurologist',
    'ent_specialist',
    'ophthalmologist',
    'dentist',
    'psychiatrist',
    'urologist',
    'gastroenterologist',
    'pulmonologist',
    'endocrinologist',
  };

  static Future<List<MedicineCatalogEntry>> load() async {
    final imported = jsonDecode(
      await rootBundle.loadString('assets/data/clinic_medicines_200_plus.json'),
    );
    final original = jsonDecode(
      await rootBundle.loadString('assets/data/medicine_catalog.json'),
    );
    final importedRecords = imported is Map
        ? (imported['medicines'] as List? ?? const [])
        : const [];
    final originalRecords = original is List ? original : const [];
    return [...importedRecords, ...originalRecords]
        .whereType<Map>()
        .map((entry) => MedicineCatalogEntry.fromJson(
              Map<String, dynamic>.from(entry),
            ))
        .where((entry) => entry.name.isNotEmpty)
        .toList();
  }

  static String? specialtyKey(String label) {
    final value = label.toLowerCase();
    if (value.contains('dermat')) return 'dermatologist';
    if (value.contains('cardio')) return 'cardiologist';
    if (value.contains('gynaec') || value.contains('gyneac')) {
      return 'gynaecologist';
    }
    if (value.contains('paediatric') || value.contains('pediatric')) {
      return 'paediatrician';
    }
    if (value.contains('orthop')) return 'orthopaedic';
    if (value.contains('neurolog')) return 'neurologist';
    if (value.contains('ophthalm') || value.contains('eye specialist')) {
      return 'ophthalmologist';
    }
    if (value.contains('dent')) return 'dentist';
    if (value.contains('ent')) return 'ent_specialist';
    if (value.contains('psychiatr')) return 'psychiatrist';
    if (value.contains('urolog')) return 'urologist';
    if (value.contains('gastro')) return 'gastroenterologist';
    if (value.contains('pulmon')) return 'pulmonologist';
    if (value.contains('endocrin')) return 'endocrinologist';
    if (value.contains('general') || value.contains('family')) {
      return 'general_physician';
    }
    return null;
  }

  static List<String> suggestions({
    required String query,
    required String? specialty,
    required Iterable<MedicineCatalogEntry> catalog,
    required Iterable<String> doctorHistory,
  }) {
    final prefix = query.trim().toLowerCase();
    if (prefix.isEmpty) return const [];
    final result = <String>{};
    for (final savedName in doctorHistory) {
      if (savedName.toLowerCase().startsWith(prefix)) result.add(savedName);
    }
    for (final entry in catalog) {
      if (!_isRelevantForSpecialty(entry, specialty)) continue;
      if (!entry.matchesPrefix(prefix)) continue;
      result.addAll(entry.suggestionsForPrefix(prefix));
    }
    return result.toList();
  }

  static bool _isRelevantForSpecialty(
    MedicineCatalogEntry entry,
    String? specialty,
  ) {
    if (specialty == null || !_profileSpecialties.contains(specialty)) {
      return false;
    }
    if (entry.specialties.contains(specialty)) return true;
    if (specialty != 'dentist') return false;

    // Common medicines used in dental care may be tagged general-medicine in
    // source catalogs, so keep these available to dentists as well.
    const dentalSharedMedicines = {
      'paracetamol',
      'ibuprofen',
      'amoxicillin',
      'metronidazole',
      'diclofenac',
      'azithromycin',
      'chlorhexidine',
      'lidocaine',
    };
    final ingredients = entry.name.toLowerCase().split('+');
    return ingredients.any((ingredient) => dentalSharedMedicines.any(
          (medicine) => ingredient.trim().contains(medicine),
        ));
  }
}
