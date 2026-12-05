// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'note_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NoteEntryDto _$NoteEntryDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('NoteEntryDto', json, ($checkedConvert) {
      $checkKeys(json, allowedKeys: const ['id', 'textKey']);
      final val = NoteEntryDto(
        id: $checkedConvert('id', (v) => v as String),
        textKey: $checkedConvert('textKey', (v) => v as String),
      );
      return val;
    });

NoteDto _$NoteDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('NoteDto', json, ($checkedConvert) {
      $checkKeys(
        json,
        allowedKeys: const [
          'id',
          'category',
          'titleKey',
          'bodyKey',
          'pages',
          'imageAsset',
          'entries',
        ],
      );
      final val = NoteDto(
        id: $checkedConvert('id', (v) => v as String),
        category: $checkedConvert(
          'category',
          (v) => $enumDecode(_$NoteCategoryEnumMap, v),
        ),
        titleKey: $checkedConvert('titleKey', (v) => v as String),
        bodyKey: $checkedConvert('bodyKey', (v) => v as String?),
        pages: $checkedConvert(
          'pages',
          (v) => (v as List<dynamic>?)?.map((e) => e as String).toList(),
        ),
        imageAsset: $checkedConvert('imageAsset', (v) => v as String?),
        entries: $checkedConvert(
          'entries',
          (v) =>
              (v as List<dynamic>?)
                  ?.map((e) => NoteEntryDto.fromJson(e as Map<String, dynamic>))
                  .toList() ??
              const [],
        ),
      );
      return val;
    });

const _$NoteCategoryEnumMap = {
  NoteCategory.document: 'document',
  NoteCategory.observation: 'observation',
  NoteCategory.person: 'person',
};

NoteExtensionDto _$NoteExtensionDtoFromJson(Map<String, dynamic> json) =>
    $checkedCreate('NoteExtensionDto', json, ($checkedConvert) {
      $checkKeys(json, allowedKeys: const ['note', 'entries']);
      final val = NoteExtensionDto(
        note: $checkedConvert('note', (v) => v as String),
        entries: $checkedConvert(
          'entries',
          (v) => (v as List<dynamic>)
              .map((e) => NoteEntryDto.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
      );
      return val;
    });

NotesFileDto _$NotesFileDtoFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('NotesFileDto', json, ($checkedConvert) {
  $checkKeys(
    json,
    allowedKeys: const ['formatVersion', 'notes', 'noteExtensions'],
  );
  final val = NotesFileDto(
    formatVersion: $checkedConvert('formatVersion', (v) => (v as num).toInt()),
    notes: $checkedConvert(
      'notes',
      (v) =>
          (v as List<dynamic>?)
              ?.map((e) => NoteDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    ),
    noteExtensions: $checkedConvert(
      'noteExtensions',
      (v) =>
          (v as List<dynamic>?)
              ?.map((e) => NoteExtensionDto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    ),
  );
  return val;
});
