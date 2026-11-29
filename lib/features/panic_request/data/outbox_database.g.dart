// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'outbox_database.dart';

// ignore_for_file: type=lint
class $OutboxRequestsTable extends OutboxRequests
    with TableInfo<$OutboxRequestsTable, OutboxRequest> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxRequestsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _ownerIdMeta =
      const VerificationMeta('ownerId');
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
      'owner_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _journeyIdMeta =
      const VerificationMeta('journeyId');
  @override
  late final GeneratedColumn<int> journeyId = GeneratedColumn<int>(
      'journey_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _messageMeta =
      const VerificationMeta('message');
  @override
  late final GeneratedColumn<String> message = GeneratedColumn<String>(
      'message', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _activatedAtMeta =
      const VerificationMeta('activatedAt');
  @override
  late final GeneratedColumn<String> activatedAt = GeneratedColumn<String>(
      'activated_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _photoBytesMeta =
      const VerificationMeta('photoBytes');
  @override
  late final GeneratedColumn<Uint8List> photoBytes = GeneratedColumn<Uint8List>(
      'photo_bytes', aliasedName, false,
      type: DriftSqlType.blob, requiredDuringInsert: true);
  static const VerificationMeta _photoContentTypeMeta =
      const VerificationMeta('photoContentType');
  @override
  late final GeneratedColumn<String> photoContentType = GeneratedColumn<String>(
      'photo_content_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _photoFilenameMeta =
      const VerificationMeta('photoFilename');
  @override
  late final GeneratedColumn<String> photoFilename = GeneratedColumn<String>(
      'photo_filename', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _attemptsMeta =
      const VerificationMeta('attempts');
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
      'attempts', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _rejectionMeta =
      const VerificationMeta('rejection');
  @override
  late final GeneratedColumn<String> rejection = GeneratedColumn<String>(
      'rejection', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        ownerId,
        journeyId,
        message,
        activatedAt,
        photoBytes,
        photoContentType,
        photoFilename,
        attempts,
        rejection
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox_requests';
  @override
  VerificationContext validateIntegrity(Insertable<OutboxRequest> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(_ownerIdMeta,
          ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta));
    }
    if (data.containsKey('journey_id')) {
      context.handle(_journeyIdMeta,
          journeyId.isAcceptableOrUnknown(data['journey_id']!, _journeyIdMeta));
    } else if (isInserting) {
      context.missing(_journeyIdMeta);
    }
    if (data.containsKey('message')) {
      context.handle(_messageMeta,
          message.isAcceptableOrUnknown(data['message']!, _messageMeta));
    } else if (isInserting) {
      context.missing(_messageMeta);
    }
    if (data.containsKey('activated_at')) {
      context.handle(
          _activatedAtMeta,
          activatedAt.isAcceptableOrUnknown(
              data['activated_at']!, _activatedAtMeta));
    } else if (isInserting) {
      context.missing(_activatedAtMeta);
    }
    if (data.containsKey('photo_bytes')) {
      context.handle(
          _photoBytesMeta,
          photoBytes.isAcceptableOrUnknown(
              data['photo_bytes']!, _photoBytesMeta));
    } else if (isInserting) {
      context.missing(_photoBytesMeta);
    }
    if (data.containsKey('photo_content_type')) {
      context.handle(
          _photoContentTypeMeta,
          photoContentType.isAcceptableOrUnknown(
              data['photo_content_type']!, _photoContentTypeMeta));
    } else if (isInserting) {
      context.missing(_photoContentTypeMeta);
    }
    if (data.containsKey('photo_filename')) {
      context.handle(
          _photoFilenameMeta,
          photoFilename.isAcceptableOrUnknown(
              data['photo_filename']!, _photoFilenameMeta));
    } else if (isInserting) {
      context.missing(_photoFilenameMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(_attemptsMeta,
          attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta));
    }
    if (data.containsKey('rejection')) {
      context.handle(_rejectionMeta,
          rejection.isAcceptableOrUnknown(data['rejection']!, _rejectionMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OutboxRequest map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxRequest(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      ownerId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}owner_id']),
      journeyId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}journey_id'])!,
      message: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}message'])!,
      activatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}activated_at'])!,
      photoBytes: attachedDatabase.typeMapping
          .read(DriftSqlType.blob, data['${effectivePrefix}photo_bytes'])!,
      photoContentType: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}photo_content_type'])!,
      photoFilename: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}photo_filename'])!,
      attempts: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}attempts'])!,
      rejection: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}rejection']),
    );
  }

  @override
  $OutboxRequestsTable createAlias(String alias) {
    return $OutboxRequestsTable(attachedDatabase, alias);
  }
}

class OutboxRequest extends DataClass implements Insertable<OutboxRequest> {
  final String id;

  /// Id estable de la cuenta (claim `sub` del JWT). Nulo en filas de la
  /// versión 1: no se listan ni se envían.
  final String? ownerId;
  final int journeyId;
  final String message;

  /// ISO-8601 en UTC con milisegundos: se guarda como texto para que cada
  /// reintento envíe exactamente el mismo valor.
  final String activatedAt;
  final Uint8List photoBytes;
  final String photoContentType;
  final String photoFilename;
  final int attempts;
  final String? rejection;
  const OutboxRequest(
      {required this.id,
      this.ownerId,
      required this.journeyId,
      required this.message,
      required this.activatedAt,
      required this.photoBytes,
      required this.photoContentType,
      required this.photoFilename,
      required this.attempts,
      this.rejection});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    map['journey_id'] = Variable<int>(journeyId);
    map['message'] = Variable<String>(message);
    map['activated_at'] = Variable<String>(activatedAt);
    map['photo_bytes'] = Variable<Uint8List>(photoBytes);
    map['photo_content_type'] = Variable<String>(photoContentType);
    map['photo_filename'] = Variable<String>(photoFilename);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || rejection != null) {
      map['rejection'] = Variable<String>(rejection);
    }
    return map;
  }

  OutboxRequestsCompanion toCompanion(bool nullToAbsent) {
    return OutboxRequestsCompanion(
      id: Value(id),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
      journeyId: Value(journeyId),
      message: Value(message),
      activatedAt: Value(activatedAt),
      photoBytes: Value(photoBytes),
      photoContentType: Value(photoContentType),
      photoFilename: Value(photoFilename),
      attempts: Value(attempts),
      rejection: rejection == null && nullToAbsent
          ? const Value.absent()
          : Value(rejection),
    );
  }

  factory OutboxRequest.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxRequest(
      id: serializer.fromJson<String>(json['id']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
      journeyId: serializer.fromJson<int>(json['journeyId']),
      message: serializer.fromJson<String>(json['message']),
      activatedAt: serializer.fromJson<String>(json['activatedAt']),
      photoBytes: serializer.fromJson<Uint8List>(json['photoBytes']),
      photoContentType: serializer.fromJson<String>(json['photoContentType']),
      photoFilename: serializer.fromJson<String>(json['photoFilename']),
      attempts: serializer.fromJson<int>(json['attempts']),
      rejection: serializer.fromJson<String?>(json['rejection']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'ownerId': serializer.toJson<String?>(ownerId),
      'journeyId': serializer.toJson<int>(journeyId),
      'message': serializer.toJson<String>(message),
      'activatedAt': serializer.toJson<String>(activatedAt),
      'photoBytes': serializer.toJson<Uint8List>(photoBytes),
      'photoContentType': serializer.toJson<String>(photoContentType),
      'photoFilename': serializer.toJson<String>(photoFilename),
      'attempts': serializer.toJson<int>(attempts),
      'rejection': serializer.toJson<String?>(rejection),
    };
  }

  OutboxRequest copyWith(
          {String? id,
          Value<String?> ownerId = const Value.absent(),
          int? journeyId,
          String? message,
          String? activatedAt,
          Uint8List? photoBytes,
          String? photoContentType,
          String? photoFilename,
          int? attempts,
          Value<String?> rejection = const Value.absent()}) =>
      OutboxRequest(
        id: id ?? this.id,
        ownerId: ownerId.present ? ownerId.value : this.ownerId,
        journeyId: journeyId ?? this.journeyId,
        message: message ?? this.message,
        activatedAt: activatedAt ?? this.activatedAt,
        photoBytes: photoBytes ?? this.photoBytes,
        photoContentType: photoContentType ?? this.photoContentType,
        photoFilename: photoFilename ?? this.photoFilename,
        attempts: attempts ?? this.attempts,
        rejection: rejection.present ? rejection.value : this.rejection,
      );
  OutboxRequest copyWithCompanion(OutboxRequestsCompanion data) {
    return OutboxRequest(
      id: data.id.present ? data.id.value : this.id,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      journeyId: data.journeyId.present ? data.journeyId.value : this.journeyId,
      message: data.message.present ? data.message.value : this.message,
      activatedAt:
          data.activatedAt.present ? data.activatedAt.value : this.activatedAt,
      photoBytes:
          data.photoBytes.present ? data.photoBytes.value : this.photoBytes,
      photoContentType: data.photoContentType.present
          ? data.photoContentType.value
          : this.photoContentType,
      photoFilename: data.photoFilename.present
          ? data.photoFilename.value
          : this.photoFilename,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      rejection: data.rejection.present ? data.rejection.value : this.rejection,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxRequest(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('journeyId: $journeyId, ')
          ..write('message: $message, ')
          ..write('activatedAt: $activatedAt, ')
          ..write('photoBytes: $photoBytes, ')
          ..write('photoContentType: $photoContentType, ')
          ..write('photoFilename: $photoFilename, ')
          ..write('attempts: $attempts, ')
          ..write('rejection: $rejection')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      ownerId,
      journeyId,
      message,
      activatedAt,
      $driftBlobEquality.hash(photoBytes),
      photoContentType,
      photoFilename,
      attempts,
      rejection);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxRequest &&
          other.id == this.id &&
          other.ownerId == this.ownerId &&
          other.journeyId == this.journeyId &&
          other.message == this.message &&
          other.activatedAt == this.activatedAt &&
          $driftBlobEquality.equals(other.photoBytes, this.photoBytes) &&
          other.photoContentType == this.photoContentType &&
          other.photoFilename == this.photoFilename &&
          other.attempts == this.attempts &&
          other.rejection == this.rejection);
}

class OutboxRequestsCompanion extends UpdateCompanion<OutboxRequest> {
  final Value<String> id;
  final Value<String?> ownerId;
  final Value<int> journeyId;
  final Value<String> message;
  final Value<String> activatedAt;
  final Value<Uint8List> photoBytes;
  final Value<String> photoContentType;
  final Value<String> photoFilename;
  final Value<int> attempts;
  final Value<String?> rejection;
  final Value<int> rowid;
  const OutboxRequestsCompanion({
    this.id = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.journeyId = const Value.absent(),
    this.message = const Value.absent(),
    this.activatedAt = const Value.absent(),
    this.photoBytes = const Value.absent(),
    this.photoContentType = const Value.absent(),
    this.photoFilename = const Value.absent(),
    this.attempts = const Value.absent(),
    this.rejection = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OutboxRequestsCompanion.insert({
    required String id,
    this.ownerId = const Value.absent(),
    required int journeyId,
    required String message,
    required String activatedAt,
    required Uint8List photoBytes,
    required String photoContentType,
    required String photoFilename,
    this.attempts = const Value.absent(),
    this.rejection = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        journeyId = Value(journeyId),
        message = Value(message),
        activatedAt = Value(activatedAt),
        photoBytes = Value(photoBytes),
        photoContentType = Value(photoContentType),
        photoFilename = Value(photoFilename);
  static Insertable<OutboxRequest> custom({
    Expression<String>? id,
    Expression<String>? ownerId,
    Expression<int>? journeyId,
    Expression<String>? message,
    Expression<String>? activatedAt,
    Expression<Uint8List>? photoBytes,
    Expression<String>? photoContentType,
    Expression<String>? photoFilename,
    Expression<int>? attempts,
    Expression<String>? rejection,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerId != null) 'owner_id': ownerId,
      if (journeyId != null) 'journey_id': journeyId,
      if (message != null) 'message': message,
      if (activatedAt != null) 'activated_at': activatedAt,
      if (photoBytes != null) 'photo_bytes': photoBytes,
      if (photoContentType != null) 'photo_content_type': photoContentType,
      if (photoFilename != null) 'photo_filename': photoFilename,
      if (attempts != null) 'attempts': attempts,
      if (rejection != null) 'rejection': rejection,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OutboxRequestsCompanion copyWith(
      {Value<String>? id,
      Value<String?>? ownerId,
      Value<int>? journeyId,
      Value<String>? message,
      Value<String>? activatedAt,
      Value<Uint8List>? photoBytes,
      Value<String>? photoContentType,
      Value<String>? photoFilename,
      Value<int>? attempts,
      Value<String?>? rejection,
      Value<int>? rowid}) {
    return OutboxRequestsCompanion(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      journeyId: journeyId ?? this.journeyId,
      message: message ?? this.message,
      activatedAt: activatedAt ?? this.activatedAt,
      photoBytes: photoBytes ?? this.photoBytes,
      photoContentType: photoContentType ?? this.photoContentType,
      photoFilename: photoFilename ?? this.photoFilename,
      attempts: attempts ?? this.attempts,
      rejection: rejection ?? this.rejection,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (journeyId.present) {
      map['journey_id'] = Variable<int>(journeyId.value);
    }
    if (message.present) {
      map['message'] = Variable<String>(message.value);
    }
    if (activatedAt.present) {
      map['activated_at'] = Variable<String>(activatedAt.value);
    }
    if (photoBytes.present) {
      map['photo_bytes'] = Variable<Uint8List>(photoBytes.value);
    }
    if (photoContentType.present) {
      map['photo_content_type'] = Variable<String>(photoContentType.value);
    }
    if (photoFilename.present) {
      map['photo_filename'] = Variable<String>(photoFilename.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (rejection.present) {
      map['rejection'] = Variable<String>(rejection.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxRequestsCompanion(')
          ..write('id: $id, ')
          ..write('ownerId: $ownerId, ')
          ..write('journeyId: $journeyId, ')
          ..write('message: $message, ')
          ..write('activatedAt: $activatedAt, ')
          ..write('photoBytes: $photoBytes, ')
          ..write('photoContentType: $photoContentType, ')
          ..write('photoFilename: $photoFilename, ')
          ..write('attempts: $attempts, ')
          ..write('rejection: $rejection, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$OutboxDatabase extends GeneratedDatabase {
  _$OutboxDatabase(QueryExecutor e) : super(e);
  $OutboxDatabaseManager get managers => $OutboxDatabaseManager(this);
  late final $OutboxRequestsTable outboxRequests = $OutboxRequestsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [outboxRequests];
}

typedef $$OutboxRequestsTableCreateCompanionBuilder = OutboxRequestsCompanion
    Function({
  required String id,
  Value<String?> ownerId,
  required int journeyId,
  required String message,
  required String activatedAt,
  required Uint8List photoBytes,
  required String photoContentType,
  required String photoFilename,
  Value<int> attempts,
  Value<String?> rejection,
  Value<int> rowid,
});
typedef $$OutboxRequestsTableUpdateCompanionBuilder = OutboxRequestsCompanion
    Function({
  Value<String> id,
  Value<String?> ownerId,
  Value<int> journeyId,
  Value<String> message,
  Value<String> activatedAt,
  Value<Uint8List> photoBytes,
  Value<String> photoContentType,
  Value<String> photoFilename,
  Value<int> attempts,
  Value<String?> rejection,
  Value<int> rowid,
});

class $$OutboxRequestsTableFilterComposer
    extends Composer<_$OutboxDatabase, $OutboxRequestsTable> {
  $$OutboxRequestsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ownerId => $composableBuilder(
      column: $table.ownerId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get journeyId => $composableBuilder(
      column: $table.journeyId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get message => $composableBuilder(
      column: $table.message, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get activatedAt => $composableBuilder(
      column: $table.activatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get photoBytes => $composableBuilder(
      column: $table.photoBytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get photoContentType => $composableBuilder(
      column: $table.photoContentType,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get photoFilename => $composableBuilder(
      column: $table.photoFilename, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get attempts => $composableBuilder(
      column: $table.attempts, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rejection => $composableBuilder(
      column: $table.rejection, builder: (column) => ColumnFilters(column));
}

class $$OutboxRequestsTableOrderingComposer
    extends Composer<_$OutboxDatabase, $OutboxRequestsTable> {
  $$OutboxRequestsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ownerId => $composableBuilder(
      column: $table.ownerId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get journeyId => $composableBuilder(
      column: $table.journeyId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get message => $composableBuilder(
      column: $table.message, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get activatedAt => $composableBuilder(
      column: $table.activatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get photoBytes => $composableBuilder(
      column: $table.photoBytes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get photoContentType => $composableBuilder(
      column: $table.photoContentType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get photoFilename => $composableBuilder(
      column: $table.photoFilename,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get attempts => $composableBuilder(
      column: $table.attempts, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rejection => $composableBuilder(
      column: $table.rejection, builder: (column) => ColumnOrderings(column));
}

class $$OutboxRequestsTableAnnotationComposer
    extends Composer<_$OutboxDatabase, $OutboxRequestsTable> {
  $$OutboxRequestsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<int> get journeyId =>
      $composableBuilder(column: $table.journeyId, builder: (column) => column);

  GeneratedColumn<String> get message =>
      $composableBuilder(column: $table.message, builder: (column) => column);

  GeneratedColumn<String> get activatedAt => $composableBuilder(
      column: $table.activatedAt, builder: (column) => column);

  GeneratedColumn<Uint8List> get photoBytes => $composableBuilder(
      column: $table.photoBytes, builder: (column) => column);

  GeneratedColumn<String> get photoContentType => $composableBuilder(
      column: $table.photoContentType, builder: (column) => column);

  GeneratedColumn<String> get photoFilename => $composableBuilder(
      column: $table.photoFilename, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<String> get rejection =>
      $composableBuilder(column: $table.rejection, builder: (column) => column);
}

class $$OutboxRequestsTableTableManager extends RootTableManager<
    _$OutboxDatabase,
    $OutboxRequestsTable,
    OutboxRequest,
    $$OutboxRequestsTableFilterComposer,
    $$OutboxRequestsTableOrderingComposer,
    $$OutboxRequestsTableAnnotationComposer,
    $$OutboxRequestsTableCreateCompanionBuilder,
    $$OutboxRequestsTableUpdateCompanionBuilder,
    (
      OutboxRequest,
      BaseReferences<_$OutboxDatabase, $OutboxRequestsTable, OutboxRequest>
    ),
    OutboxRequest,
    PrefetchHooks Function()> {
  $$OutboxRequestsTableTableManager(
      _$OutboxDatabase db, $OutboxRequestsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxRequestsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxRequestsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxRequestsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> ownerId = const Value.absent(),
            Value<int> journeyId = const Value.absent(),
            Value<String> message = const Value.absent(),
            Value<String> activatedAt = const Value.absent(),
            Value<Uint8List> photoBytes = const Value.absent(),
            Value<String> photoContentType = const Value.absent(),
            Value<String> photoFilename = const Value.absent(),
            Value<int> attempts = const Value.absent(),
            Value<String?> rejection = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              OutboxRequestsCompanion(
            id: id,
            ownerId: ownerId,
            journeyId: journeyId,
            message: message,
            activatedAt: activatedAt,
            photoBytes: photoBytes,
            photoContentType: photoContentType,
            photoFilename: photoFilename,
            attempts: attempts,
            rejection: rejection,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> ownerId = const Value.absent(),
            required int journeyId,
            required String message,
            required String activatedAt,
            required Uint8List photoBytes,
            required String photoContentType,
            required String photoFilename,
            Value<int> attempts = const Value.absent(),
            Value<String?> rejection = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              OutboxRequestsCompanion.insert(
            id: id,
            ownerId: ownerId,
            journeyId: journeyId,
            message: message,
            activatedAt: activatedAt,
            photoBytes: photoBytes,
            photoContentType: photoContentType,
            photoFilename: photoFilename,
            attempts: attempts,
            rejection: rejection,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$OutboxRequestsTable, OutboxRequest>(table),
                    BaseReferences<_$OutboxDatabase, $OutboxRequestsTable,
                        OutboxRequest>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$OutboxRequestsTableProcessedTableManager = ProcessedTableManager<
    _$OutboxDatabase,
    $OutboxRequestsTable,
    OutboxRequest,
    $$OutboxRequestsTableFilterComposer,
    $$OutboxRequestsTableOrderingComposer,
    $$OutboxRequestsTableAnnotationComposer,
    $$OutboxRequestsTableCreateCompanionBuilder,
    $$OutboxRequestsTableUpdateCompanionBuilder,
    (
      OutboxRequest,
      BaseReferences<_$OutboxDatabase, $OutboxRequestsTable, OutboxRequest>
    ),
    OutboxRequest,
    PrefetchHooks Function()>;

class $OutboxDatabaseManager {
  final _$OutboxDatabase _db;
  $OutboxDatabaseManager(this._db);
  $$OutboxRequestsTableTableManager get outboxRequests =>
      $$OutboxRequestsTableTableManager(_db, _db.outboxRequests);
}
