// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'phone_db.dart';

// ignore_for_file: type=lint
class $PhoneAssetsTable extends PhoneAssets
    with TableInfo<$PhoneAssetsTable, PhoneAsset> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PhoneAssetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modifiedAtMeta = const VerificationMeta(
    'modifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> modifiedAt = GeneratedColumn<DateTime>(
    'modified_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isVideoMeta = const VerificationMeta(
    'isVideo',
  );
  @override
  late final GeneratedColumn<bool> isVideo = GeneratedColumn<bool>(
    'is_video',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_video" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _checksumMeta = const VerificationMeta(
    'checksum',
  );
  @override
  late final GeneratedColumn<String> checksum = GeneratedColumn<String>(
    'checksum',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<BackupState, int> state =
      GeneratedColumn<int>(
        'state',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<BackupState>($PhoneAssetsTable.$converterstate);
  static const VerificationMeta _remoteIdMeta = const VerificationMeta(
    'remoteId',
  );
  @override
  late final GeneratedColumn<String> remoteId = GeneratedColumn<String>(
    'remote_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _triesMeta = const VerificationMeta('tries');
  @override
  late final GeneratedColumn<int> tries = GeneratedColumn<int>(
    'tries',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _doneAtMeta = const VerificationMeta('doneAt');
  @override
  late final GeneratedColumn<DateTime> doneAt = GeneratedColumn<DateTime>(
    'done_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    folderId,
    name,
    createdAt,
    modifiedAt,
    isVideo,
    durationMs,
    sizeBytes,
    checksum,
    state,
    remoteId,
    error,
    tries,
    doneAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'phone_assets';
  @override
  VerificationContext validateIntegrity(
    Insertable<PhoneAsset> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('modified_at')) {
      context.handle(
        _modifiedAtMeta,
        modifiedAt.isAcceptableOrUnknown(data['modified_at']!, _modifiedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_modifiedAtMeta);
    }
    if (data.containsKey('is_video')) {
      context.handle(
        _isVideoMeta,
        isVideo.isAcceptableOrUnknown(data['is_video']!, _isVideoMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    }
    if (data.containsKey('checksum')) {
      context.handle(
        _checksumMeta,
        checksum.isAcceptableOrUnknown(data['checksum']!, _checksumMeta),
      );
    }
    if (data.containsKey('remote_id')) {
      context.handle(
        _remoteIdMeta,
        remoteId.isAcceptableOrUnknown(data['remote_id']!, _remoteIdMeta),
      );
    }
    if (data.containsKey('error')) {
      context.handle(
        _errorMeta,
        error.isAcceptableOrUnknown(data['error']!, _errorMeta),
      );
    }
    if (data.containsKey('tries')) {
      context.handle(
        _triesMeta,
        tries.isAcceptableOrUnknown(data['tries']!, _triesMeta),
      );
    }
    if (data.containsKey('done_at')) {
      context.handle(
        _doneAtMeta,
        doneAt.isAcceptableOrUnknown(data['done_at']!, _doneAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PhoneAsset map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PhoneAsset(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      modifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}modified_at'],
      )!,
      isVideo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_video'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      ),
      checksum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checksum'],
      ),
      state: $PhoneAssetsTable.$converterstate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}state'],
        )!,
      ),
      remoteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_id'],
      ),
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      ),
      tries: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tries'],
      )!,
      doneAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}done_at'],
      ),
    );
  }

  @override
  $PhoneAssetsTable createAlias(String alias) {
    return $PhoneAssetsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<BackupState, int, int> $converterstate =
      const EnumIndexConverter<BackupState>(BackupState.values);
}

class PhoneAsset extends DataClass implements Insertable<PhoneAsset> {
  /// Android's id for it (MediaStore).
  final String id;
  final String folderId;
  final String name;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final bool isVideo;
  final int durationMs;
  final int? sizeBytes;

  /// SHA-1 of the file, as hex. What Immich uses to spot duplicates.
  final String? checksum;
  final BackupState state;
  final String? remoteId;
  final String? error;
  final int tries;
  final DateTime? doneAt;
  const PhoneAsset({
    required this.id,
    required this.folderId,
    required this.name,
    required this.createdAt,
    required this.modifiedAt,
    required this.isVideo,
    required this.durationMs,
    this.sizeBytes,
    this.checksum,
    required this.state,
    this.remoteId,
    this.error,
    required this.tries,
    this.doneAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['folder_id'] = Variable<String>(folderId);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['modified_at'] = Variable<DateTime>(modifiedAt);
    map['is_video'] = Variable<bool>(isVideo);
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || sizeBytes != null) {
      map['size_bytes'] = Variable<int>(sizeBytes);
    }
    if (!nullToAbsent || checksum != null) {
      map['checksum'] = Variable<String>(checksum);
    }
    {
      map['state'] = Variable<int>(
        $PhoneAssetsTable.$converterstate.toSql(state),
      );
    }
    if (!nullToAbsent || remoteId != null) {
      map['remote_id'] = Variable<String>(remoteId);
    }
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    map['tries'] = Variable<int>(tries);
    if (!nullToAbsent || doneAt != null) {
      map['done_at'] = Variable<DateTime>(doneAt);
    }
    return map;
  }

  PhoneAssetsCompanion toCompanion(bool nullToAbsent) {
    return PhoneAssetsCompanion(
      id: Value(id),
      folderId: Value(folderId),
      name: Value(name),
      createdAt: Value(createdAt),
      modifiedAt: Value(modifiedAt),
      isVideo: Value(isVideo),
      durationMs: Value(durationMs),
      sizeBytes: sizeBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(sizeBytes),
      checksum: checksum == null && nullToAbsent
          ? const Value.absent()
          : Value(checksum),
      state: Value(state),
      remoteId: remoteId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteId),
      error: error == null && nullToAbsent
          ? const Value.absent()
          : Value(error),
      tries: Value(tries),
      doneAt: doneAt == null && nullToAbsent
          ? const Value.absent()
          : Value(doneAt),
    );
  }

  factory PhoneAsset.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PhoneAsset(
      id: serializer.fromJson<String>(json['id']),
      folderId: serializer.fromJson<String>(json['folderId']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      modifiedAt: serializer.fromJson<DateTime>(json['modifiedAt']),
      isVideo: serializer.fromJson<bool>(json['isVideo']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      sizeBytes: serializer.fromJson<int?>(json['sizeBytes']),
      checksum: serializer.fromJson<String?>(json['checksum']),
      state: $PhoneAssetsTable.$converterstate.fromJson(
        serializer.fromJson<int>(json['state']),
      ),
      remoteId: serializer.fromJson<String?>(json['remoteId']),
      error: serializer.fromJson<String?>(json['error']),
      tries: serializer.fromJson<int>(json['tries']),
      doneAt: serializer.fromJson<DateTime?>(json['doneAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'folderId': serializer.toJson<String>(folderId),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'modifiedAt': serializer.toJson<DateTime>(modifiedAt),
      'isVideo': serializer.toJson<bool>(isVideo),
      'durationMs': serializer.toJson<int>(durationMs),
      'sizeBytes': serializer.toJson<int?>(sizeBytes),
      'checksum': serializer.toJson<String?>(checksum),
      'state': serializer.toJson<int>(
        $PhoneAssetsTable.$converterstate.toJson(state),
      ),
      'remoteId': serializer.toJson<String?>(remoteId),
      'error': serializer.toJson<String?>(error),
      'tries': serializer.toJson<int>(tries),
      'doneAt': serializer.toJson<DateTime?>(doneAt),
    };
  }

  PhoneAsset copyWith({
    String? id,
    String? folderId,
    String? name,
    DateTime? createdAt,
    DateTime? modifiedAt,
    bool? isVideo,
    int? durationMs,
    Value<int?> sizeBytes = const Value.absent(),
    Value<String?> checksum = const Value.absent(),
    BackupState? state,
    Value<String?> remoteId = const Value.absent(),
    Value<String?> error = const Value.absent(),
    int? tries,
    Value<DateTime?> doneAt = const Value.absent(),
  }) => PhoneAsset(
    id: id ?? this.id,
    folderId: folderId ?? this.folderId,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    modifiedAt: modifiedAt ?? this.modifiedAt,
    isVideo: isVideo ?? this.isVideo,
    durationMs: durationMs ?? this.durationMs,
    sizeBytes: sizeBytes.present ? sizeBytes.value : this.sizeBytes,
    checksum: checksum.present ? checksum.value : this.checksum,
    state: state ?? this.state,
    remoteId: remoteId.present ? remoteId.value : this.remoteId,
    error: error.present ? error.value : this.error,
    tries: tries ?? this.tries,
    doneAt: doneAt.present ? doneAt.value : this.doneAt,
  );
  PhoneAsset copyWithCompanion(PhoneAssetsCompanion data) {
    return PhoneAsset(
      id: data.id.present ? data.id.value : this.id,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      modifiedAt: data.modifiedAt.present
          ? data.modifiedAt.value
          : this.modifiedAt,
      isVideo: data.isVideo.present ? data.isVideo.value : this.isVideo,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      checksum: data.checksum.present ? data.checksum.value : this.checksum,
      state: data.state.present ? data.state.value : this.state,
      remoteId: data.remoteId.present ? data.remoteId.value : this.remoteId,
      error: data.error.present ? data.error.value : this.error,
      tries: data.tries.present ? data.tries.value : this.tries,
      doneAt: data.doneAt.present ? data.doneAt.value : this.doneAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PhoneAsset(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt, ')
          ..write('isVideo: $isVideo, ')
          ..write('durationMs: $durationMs, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('checksum: $checksum, ')
          ..write('state: $state, ')
          ..write('remoteId: $remoteId, ')
          ..write('error: $error, ')
          ..write('tries: $tries, ')
          ..write('doneAt: $doneAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    folderId,
    name,
    createdAt,
    modifiedAt,
    isVideo,
    durationMs,
    sizeBytes,
    checksum,
    state,
    remoteId,
    error,
    tries,
    doneAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PhoneAsset &&
          other.id == this.id &&
          other.folderId == this.folderId &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.modifiedAt == this.modifiedAt &&
          other.isVideo == this.isVideo &&
          other.durationMs == this.durationMs &&
          other.sizeBytes == this.sizeBytes &&
          other.checksum == this.checksum &&
          other.state == this.state &&
          other.remoteId == this.remoteId &&
          other.error == this.error &&
          other.tries == this.tries &&
          other.doneAt == this.doneAt);
}

class PhoneAssetsCompanion extends UpdateCompanion<PhoneAsset> {
  final Value<String> id;
  final Value<String> folderId;
  final Value<String> name;
  final Value<DateTime> createdAt;
  final Value<DateTime> modifiedAt;
  final Value<bool> isVideo;
  final Value<int> durationMs;
  final Value<int?> sizeBytes;
  final Value<String?> checksum;
  final Value<BackupState> state;
  final Value<String?> remoteId;
  final Value<String?> error;
  final Value<int> tries;
  final Value<DateTime?> doneAt;
  final Value<int> rowid;
  const PhoneAssetsCompanion({
    this.id = const Value.absent(),
    this.folderId = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.modifiedAt = const Value.absent(),
    this.isVideo = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.checksum = const Value.absent(),
    this.state = const Value.absent(),
    this.remoteId = const Value.absent(),
    this.error = const Value.absent(),
    this.tries = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PhoneAssetsCompanion.insert({
    required String id,
    required String folderId,
    required String name,
    required DateTime createdAt,
    required DateTime modifiedAt,
    this.isVideo = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.checksum = const Value.absent(),
    required BackupState state,
    this.remoteId = const Value.absent(),
    this.error = const Value.absent(),
    this.tries = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       folderId = Value(folderId),
       name = Value(name),
       createdAt = Value(createdAt),
       modifiedAt = Value(modifiedAt),
       state = Value(state);
  static Insertable<PhoneAsset> custom({
    Expression<String>? id,
    Expression<String>? folderId,
    Expression<String>? name,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? modifiedAt,
    Expression<bool>? isVideo,
    Expression<int>? durationMs,
    Expression<int>? sizeBytes,
    Expression<String>? checksum,
    Expression<int>? state,
    Expression<String>? remoteId,
    Expression<String>? error,
    Expression<int>? tries,
    Expression<DateTime>? doneAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (folderId != null) 'folder_id': folderId,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (modifiedAt != null) 'modified_at': modifiedAt,
      if (isVideo != null) 'is_video': isVideo,
      if (durationMs != null) 'duration_ms': durationMs,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (checksum != null) 'checksum': checksum,
      if (state != null) 'state': state,
      if (remoteId != null) 'remote_id': remoteId,
      if (error != null) 'error': error,
      if (tries != null) 'tries': tries,
      if (doneAt != null) 'done_at': doneAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PhoneAssetsCompanion copyWith({
    Value<String>? id,
    Value<String>? folderId,
    Value<String>? name,
    Value<DateTime>? createdAt,
    Value<DateTime>? modifiedAt,
    Value<bool>? isVideo,
    Value<int>? durationMs,
    Value<int?>? sizeBytes,
    Value<String?>? checksum,
    Value<BackupState>? state,
    Value<String?>? remoteId,
    Value<String?>? error,
    Value<int>? tries,
    Value<DateTime?>? doneAt,
    Value<int>? rowid,
  }) {
    return PhoneAssetsCompanion(
      id: id ?? this.id,
      folderId: folderId ?? this.folderId,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      isVideo: isVideo ?? this.isVideo,
      durationMs: durationMs ?? this.durationMs,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      checksum: checksum ?? this.checksum,
      state: state ?? this.state,
      remoteId: remoteId ?? this.remoteId,
      error: error ?? this.error,
      tries: tries ?? this.tries,
      doneAt: doneAt ?? this.doneAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (modifiedAt.present) {
      map['modified_at'] = Variable<DateTime>(modifiedAt.value);
    }
    if (isVideo.present) {
      map['is_video'] = Variable<bool>(isVideo.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (checksum.present) {
      map['checksum'] = Variable<String>(checksum.value);
    }
    if (state.present) {
      map['state'] = Variable<int>(
        $PhoneAssetsTable.$converterstate.toSql(state.value),
      );
    }
    if (remoteId.present) {
      map['remote_id'] = Variable<String>(remoteId.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (tries.present) {
      map['tries'] = Variable<int>(tries.value);
    }
    if (doneAt.present) {
      map['done_at'] = Variable<DateTime>(doneAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PhoneAssetsCompanion(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt, ')
          ..write('isVideo: $isVideo, ')
          ..write('durationMs: $durationMs, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('checksum: $checksum, ')
          ..write('state: $state, ')
          ..write('remoteId: $remoteId, ')
          ..write('error: $error, ')
          ..write('tries: $tries, ')
          ..write('doneAt: $doneAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RemoteAssetsTable extends RemoteAssets
    with TableInfo<$RemoteAssetsTable, RemoteAsset> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RemoteAssetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _checksumMeta = const VerificationMeta(
    'checksum',
  );
  @override
  late final GeneratedColumn<String> checksum = GeneratedColumn<String>(
    'checksum',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _takenAtMeta = const VerificationMeta(
    'takenAt',
  );
  @override
  late final GeneratedColumn<DateTime> takenAt = GeneratedColumn<DateTime>(
    'taken_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isVideoMeta = const VerificationMeta(
    'isVideo',
  );
  @override
  late final GeneratedColumn<bool> isVideo = GeneratedColumn<bool>(
    'is_video',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_video" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isFavoriteMeta = const VerificationMeta(
    'isFavorite',
  );
  @override
  late final GeneratedColumn<bool> isFavorite = GeneratedColumn<bool>(
    'is_favorite',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_favorite" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _visibilityMeta = const VerificationMeta(
    'visibility',
  );
  @override
  late final GeneratedColumn<String> visibility = GeneratedColumn<String>(
    'visibility',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('timeline'),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mineMeta = const VerificationMeta('mine');
  @override
  late final GeneratedColumn<bool> mine = GeneratedColumn<bool>(
    'mine',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("mine" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    checksum,
    name,
    takenAt,
    width,
    height,
    isVideo,
    durationMs,
    isFavorite,
    visibility,
    deletedAt,
    mine,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'remote_assets';
  @override
  VerificationContext validateIntegrity(
    Insertable<RemoteAsset> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('checksum')) {
      context.handle(
        _checksumMeta,
        checksum.isAcceptableOrUnknown(data['checksum']!, _checksumMeta),
      );
    } else if (isInserting) {
      context.missing(_checksumMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('taken_at')) {
      context.handle(
        _takenAtMeta,
        takenAt.isAcceptableOrUnknown(data['taken_at']!, _takenAtMeta),
      );
    } else if (isInserting) {
      context.missing(_takenAtMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    }
    if (data.containsKey('is_video')) {
      context.handle(
        _isVideoMeta,
        isVideo.isAcceptableOrUnknown(data['is_video']!, _isVideoMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('is_favorite')) {
      context.handle(
        _isFavoriteMeta,
        isFavorite.isAcceptableOrUnknown(data['is_favorite']!, _isFavoriteMeta),
      );
    }
    if (data.containsKey('visibility')) {
      context.handle(
        _visibilityMeta,
        visibility.isAcceptableOrUnknown(data['visibility']!, _visibilityMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('mine')) {
      context.handle(
        _mineMeta,
        mine.isAcceptableOrUnknown(data['mine']!, _mineMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RemoteAsset map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RemoteAsset(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      checksum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checksum'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      takenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}taken_at'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      ),
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      ),
      isVideo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_video'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      isFavorite: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_favorite'],
      )!,
      visibility: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}visibility'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      mine: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}mine'],
      )!,
    );
  }

  @override
  $RemoteAssetsTable createAlias(String alias) {
    return $RemoteAssetsTable(attachedDatabase, alias);
  }
}

class RemoteAsset extends DataClass implements Insertable<RemoteAsset> {
  final String id;

  /// SHA-1 as hex, like [PhoneAssets.checksum], so the two can be matched.
  final String checksum;
  final String name;

  /// When it was taken, in the time zone it was taken in.
  final DateTime takenAt;
  final int? width;
  final int? height;
  final bool isVideo;
  final int durationMs;
  final bool isFavorite;

  /// timeline, archive, hidden or locked.
  final String visibility;

  /// Set while it's in the trash.
  final DateTime? deletedAt;

  /// Yours; false for someone else's photo in an album shared with you
  /// (shown in that album only).
  final bool mine;
  const RemoteAsset({
    required this.id,
    required this.checksum,
    required this.name,
    required this.takenAt,
    this.width,
    this.height,
    required this.isVideo,
    required this.durationMs,
    required this.isFavorite,
    required this.visibility,
    this.deletedAt,
    required this.mine,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['checksum'] = Variable<String>(checksum);
    map['name'] = Variable<String>(name);
    map['taken_at'] = Variable<DateTime>(takenAt);
    if (!nullToAbsent || width != null) {
      map['width'] = Variable<int>(width);
    }
    if (!nullToAbsent || height != null) {
      map['height'] = Variable<int>(height);
    }
    map['is_video'] = Variable<bool>(isVideo);
    map['duration_ms'] = Variable<int>(durationMs);
    map['is_favorite'] = Variable<bool>(isFavorite);
    map['visibility'] = Variable<String>(visibility);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['mine'] = Variable<bool>(mine);
    return map;
  }

  RemoteAssetsCompanion toCompanion(bool nullToAbsent) {
    return RemoteAssetsCompanion(
      id: Value(id),
      checksum: Value(checksum),
      name: Value(name),
      takenAt: Value(takenAt),
      width: width == null && nullToAbsent
          ? const Value.absent()
          : Value(width),
      height: height == null && nullToAbsent
          ? const Value.absent()
          : Value(height),
      isVideo: Value(isVideo),
      durationMs: Value(durationMs),
      isFavorite: Value(isFavorite),
      visibility: Value(visibility),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      mine: Value(mine),
    );
  }

  factory RemoteAsset.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RemoteAsset(
      id: serializer.fromJson<String>(json['id']),
      checksum: serializer.fromJson<String>(json['checksum']),
      name: serializer.fromJson<String>(json['name']),
      takenAt: serializer.fromJson<DateTime>(json['takenAt']),
      width: serializer.fromJson<int?>(json['width']),
      height: serializer.fromJson<int?>(json['height']),
      isVideo: serializer.fromJson<bool>(json['isVideo']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      isFavorite: serializer.fromJson<bool>(json['isFavorite']),
      visibility: serializer.fromJson<String>(json['visibility']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      mine: serializer.fromJson<bool>(json['mine']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'checksum': serializer.toJson<String>(checksum),
      'name': serializer.toJson<String>(name),
      'takenAt': serializer.toJson<DateTime>(takenAt),
      'width': serializer.toJson<int?>(width),
      'height': serializer.toJson<int?>(height),
      'isVideo': serializer.toJson<bool>(isVideo),
      'durationMs': serializer.toJson<int>(durationMs),
      'isFavorite': serializer.toJson<bool>(isFavorite),
      'visibility': serializer.toJson<String>(visibility),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'mine': serializer.toJson<bool>(mine),
    };
  }

  RemoteAsset copyWith({
    String? id,
    String? checksum,
    String? name,
    DateTime? takenAt,
    Value<int?> width = const Value.absent(),
    Value<int?> height = const Value.absent(),
    bool? isVideo,
    int? durationMs,
    bool? isFavorite,
    String? visibility,
    Value<DateTime?> deletedAt = const Value.absent(),
    bool? mine,
  }) => RemoteAsset(
    id: id ?? this.id,
    checksum: checksum ?? this.checksum,
    name: name ?? this.name,
    takenAt: takenAt ?? this.takenAt,
    width: width.present ? width.value : this.width,
    height: height.present ? height.value : this.height,
    isVideo: isVideo ?? this.isVideo,
    durationMs: durationMs ?? this.durationMs,
    isFavorite: isFavorite ?? this.isFavorite,
    visibility: visibility ?? this.visibility,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    mine: mine ?? this.mine,
  );
  RemoteAsset copyWithCompanion(RemoteAssetsCompanion data) {
    return RemoteAsset(
      id: data.id.present ? data.id.value : this.id,
      checksum: data.checksum.present ? data.checksum.value : this.checksum,
      name: data.name.present ? data.name.value : this.name,
      takenAt: data.takenAt.present ? data.takenAt.value : this.takenAt,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      isVideo: data.isVideo.present ? data.isVideo.value : this.isVideo,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      isFavorite: data.isFavorite.present
          ? data.isFavorite.value
          : this.isFavorite,
      visibility: data.visibility.present
          ? data.visibility.value
          : this.visibility,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      mine: data.mine.present ? data.mine.value : this.mine,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RemoteAsset(')
          ..write('id: $id, ')
          ..write('checksum: $checksum, ')
          ..write('name: $name, ')
          ..write('takenAt: $takenAt, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('isVideo: $isVideo, ')
          ..write('durationMs: $durationMs, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('visibility: $visibility, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('mine: $mine')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    checksum,
    name,
    takenAt,
    width,
    height,
    isVideo,
    durationMs,
    isFavorite,
    visibility,
    deletedAt,
    mine,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RemoteAsset &&
          other.id == this.id &&
          other.checksum == this.checksum &&
          other.name == this.name &&
          other.takenAt == this.takenAt &&
          other.width == this.width &&
          other.height == this.height &&
          other.isVideo == this.isVideo &&
          other.durationMs == this.durationMs &&
          other.isFavorite == this.isFavorite &&
          other.visibility == this.visibility &&
          other.deletedAt == this.deletedAt &&
          other.mine == this.mine);
}

class RemoteAssetsCompanion extends UpdateCompanion<RemoteAsset> {
  final Value<String> id;
  final Value<String> checksum;
  final Value<String> name;
  final Value<DateTime> takenAt;
  final Value<int?> width;
  final Value<int?> height;
  final Value<bool> isVideo;
  final Value<int> durationMs;
  final Value<bool> isFavorite;
  final Value<String> visibility;
  final Value<DateTime?> deletedAt;
  final Value<bool> mine;
  final Value<int> rowid;
  const RemoteAssetsCompanion({
    this.id = const Value.absent(),
    this.checksum = const Value.absent(),
    this.name = const Value.absent(),
    this.takenAt = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.isVideo = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.visibility = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.mine = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RemoteAssetsCompanion.insert({
    required String id,
    required String checksum,
    required String name,
    required DateTime takenAt,
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.isVideo = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.visibility = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.mine = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       checksum = Value(checksum),
       name = Value(name),
       takenAt = Value(takenAt);
  static Insertable<RemoteAsset> custom({
    Expression<String>? id,
    Expression<String>? checksum,
    Expression<String>? name,
    Expression<DateTime>? takenAt,
    Expression<int>? width,
    Expression<int>? height,
    Expression<bool>? isVideo,
    Expression<int>? durationMs,
    Expression<bool>? isFavorite,
    Expression<String>? visibility,
    Expression<DateTime>? deletedAt,
    Expression<bool>? mine,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (checksum != null) 'checksum': checksum,
      if (name != null) 'name': name,
      if (takenAt != null) 'taken_at': takenAt,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (isVideo != null) 'is_video': isVideo,
      if (durationMs != null) 'duration_ms': durationMs,
      if (isFavorite != null) 'is_favorite': isFavorite,
      if (visibility != null) 'visibility': visibility,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (mine != null) 'mine': mine,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RemoteAssetsCompanion copyWith({
    Value<String>? id,
    Value<String>? checksum,
    Value<String>? name,
    Value<DateTime>? takenAt,
    Value<int?>? width,
    Value<int?>? height,
    Value<bool>? isVideo,
    Value<int>? durationMs,
    Value<bool>? isFavorite,
    Value<String>? visibility,
    Value<DateTime?>? deletedAt,
    Value<bool>? mine,
    Value<int>? rowid,
  }) {
    return RemoteAssetsCompanion(
      id: id ?? this.id,
      checksum: checksum ?? this.checksum,
      name: name ?? this.name,
      takenAt: takenAt ?? this.takenAt,
      width: width ?? this.width,
      height: height ?? this.height,
      isVideo: isVideo ?? this.isVideo,
      durationMs: durationMs ?? this.durationMs,
      isFavorite: isFavorite ?? this.isFavorite,
      visibility: visibility ?? this.visibility,
      deletedAt: deletedAt ?? this.deletedAt,
      mine: mine ?? this.mine,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (checksum.present) {
      map['checksum'] = Variable<String>(checksum.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (takenAt.present) {
      map['taken_at'] = Variable<DateTime>(takenAt.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (isVideo.present) {
      map['is_video'] = Variable<bool>(isVideo.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (isFavorite.present) {
      map['is_favorite'] = Variable<bool>(isFavorite.value);
    }
    if (visibility.present) {
      map['visibility'] = Variable<String>(visibility.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (mine.present) {
      map['mine'] = Variable<bool>(mine.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RemoteAssetsCompanion(')
          ..write('id: $id, ')
          ..write('checksum: $checksum, ')
          ..write('name: $name, ')
          ..write('takenAt: $takenAt, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('isVideo: $isVideo, ')
          ..write('durationMs: $durationMs, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('visibility: $visibility, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('mine: $mine, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RemoteExifsTable extends RemoteExifs
    with TableInfo<$RemoteExifsTable, RemoteExif> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RemoteExifsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _assetIdMeta = const VerificationMeta(
    'assetId',
  );
  @override
  late final GeneratedColumn<String> assetId = GeneratedColumn<String>(
    'asset_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _makeMeta = const VerificationMeta('make');
  @override
  late final GeneratedColumn<String> make = GeneratedColumn<String>(
    'make',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fNumberMeta = const VerificationMeta(
    'fNumber',
  );
  @override
  late final GeneratedColumn<double> fNumber = GeneratedColumn<double>(
    'f_number',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exposureMeta = const VerificationMeta(
    'exposure',
  );
  @override
  late final GeneratedColumn<String> exposure = GeneratedColumn<String>(
    'exposure',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isoMeta = const VerificationMeta('iso');
  @override
  late final GeneratedColumn<int> iso = GeneratedColumn<int>(
    'iso',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cityMeta = const VerificationMeta('city');
  @override
  late final GeneratedColumn<String> city = GeneratedColumn<String>(
    'city',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _countryMeta = const VerificationMeta(
    'country',
  );
  @override
  late final GeneratedColumn<String> country = GeneratedColumn<String>(
    'country',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    assetId,
    make,
    model,
    fNumber,
    exposure,
    iso,
    sizeBytes,
    latitude,
    longitude,
    city,
    country,
    description,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'remote_exifs';
  @override
  VerificationContext validateIntegrity(
    Insertable<RemoteExif> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('asset_id')) {
      context.handle(
        _assetIdMeta,
        assetId.isAcceptableOrUnknown(data['asset_id']!, _assetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_assetIdMeta);
    }
    if (data.containsKey('make')) {
      context.handle(
        _makeMeta,
        make.isAcceptableOrUnknown(data['make']!, _makeMeta),
      );
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    }
    if (data.containsKey('f_number')) {
      context.handle(
        _fNumberMeta,
        fNumber.isAcceptableOrUnknown(data['f_number']!, _fNumberMeta),
      );
    }
    if (data.containsKey('exposure')) {
      context.handle(
        _exposureMeta,
        exposure.isAcceptableOrUnknown(data['exposure']!, _exposureMeta),
      );
    }
    if (data.containsKey('iso')) {
      context.handle(
        _isoMeta,
        iso.isAcceptableOrUnknown(data['iso']!, _isoMeta),
      );
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    }
    if (data.containsKey('city')) {
      context.handle(
        _cityMeta,
        city.isAcceptableOrUnknown(data['city']!, _cityMeta),
      );
    }
    if (data.containsKey('country')) {
      context.handle(
        _countryMeta,
        country.isAcceptableOrUnknown(data['country']!, _countryMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {assetId};
  @override
  RemoteExif map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RemoteExif(
      assetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}asset_id'],
      )!,
      make: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}make'],
      ),
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      ),
      fNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}f_number'],
      ),
      exposure: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exposure'],
      ),
      iso: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}iso'],
      ),
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      ),
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      ),
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      ),
      city: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}city'],
      ),
      country: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}country'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
    );
  }

  @override
  $RemoteExifsTable createAlias(String alias) {
    return $RemoteExifsTable(attachedDatabase, alias);
  }
}

class RemoteExif extends DataClass implements Insertable<RemoteExif> {
  final String assetId;
  final String? make;
  final String? model;
  final double? fNumber;
  final String? exposure;
  final int? iso;
  final int? sizeBytes;
  final double? latitude;
  final double? longitude;
  final String? city;
  final String? country;
  final String? description;
  const RemoteExif({
    required this.assetId,
    this.make,
    this.model,
    this.fNumber,
    this.exposure,
    this.iso,
    this.sizeBytes,
    this.latitude,
    this.longitude,
    this.city,
    this.country,
    this.description,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['asset_id'] = Variable<String>(assetId);
    if (!nullToAbsent || make != null) {
      map['make'] = Variable<String>(make);
    }
    if (!nullToAbsent || model != null) {
      map['model'] = Variable<String>(model);
    }
    if (!nullToAbsent || fNumber != null) {
      map['f_number'] = Variable<double>(fNumber);
    }
    if (!nullToAbsent || exposure != null) {
      map['exposure'] = Variable<String>(exposure);
    }
    if (!nullToAbsent || iso != null) {
      map['iso'] = Variable<int>(iso);
    }
    if (!nullToAbsent || sizeBytes != null) {
      map['size_bytes'] = Variable<int>(sizeBytes);
    }
    if (!nullToAbsent || latitude != null) {
      map['latitude'] = Variable<double>(latitude);
    }
    if (!nullToAbsent || longitude != null) {
      map['longitude'] = Variable<double>(longitude);
    }
    if (!nullToAbsent || city != null) {
      map['city'] = Variable<String>(city);
    }
    if (!nullToAbsent || country != null) {
      map['country'] = Variable<String>(country);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    return map;
  }

  RemoteExifsCompanion toCompanion(bool nullToAbsent) {
    return RemoteExifsCompanion(
      assetId: Value(assetId),
      make: make == null && nullToAbsent ? const Value.absent() : Value(make),
      model: model == null && nullToAbsent
          ? const Value.absent()
          : Value(model),
      fNumber: fNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(fNumber),
      exposure: exposure == null && nullToAbsent
          ? const Value.absent()
          : Value(exposure),
      iso: iso == null && nullToAbsent ? const Value.absent() : Value(iso),
      sizeBytes: sizeBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(sizeBytes),
      latitude: latitude == null && nullToAbsent
          ? const Value.absent()
          : Value(latitude),
      longitude: longitude == null && nullToAbsent
          ? const Value.absent()
          : Value(longitude),
      city: city == null && nullToAbsent ? const Value.absent() : Value(city),
      country: country == null && nullToAbsent
          ? const Value.absent()
          : Value(country),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
    );
  }

  factory RemoteExif.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RemoteExif(
      assetId: serializer.fromJson<String>(json['assetId']),
      make: serializer.fromJson<String?>(json['make']),
      model: serializer.fromJson<String?>(json['model']),
      fNumber: serializer.fromJson<double?>(json['fNumber']),
      exposure: serializer.fromJson<String?>(json['exposure']),
      iso: serializer.fromJson<int?>(json['iso']),
      sizeBytes: serializer.fromJson<int?>(json['sizeBytes']),
      latitude: serializer.fromJson<double?>(json['latitude']),
      longitude: serializer.fromJson<double?>(json['longitude']),
      city: serializer.fromJson<String?>(json['city']),
      country: serializer.fromJson<String?>(json['country']),
      description: serializer.fromJson<String?>(json['description']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'assetId': serializer.toJson<String>(assetId),
      'make': serializer.toJson<String?>(make),
      'model': serializer.toJson<String?>(model),
      'fNumber': serializer.toJson<double?>(fNumber),
      'exposure': serializer.toJson<String?>(exposure),
      'iso': serializer.toJson<int?>(iso),
      'sizeBytes': serializer.toJson<int?>(sizeBytes),
      'latitude': serializer.toJson<double?>(latitude),
      'longitude': serializer.toJson<double?>(longitude),
      'city': serializer.toJson<String?>(city),
      'country': serializer.toJson<String?>(country),
      'description': serializer.toJson<String?>(description),
    };
  }

  RemoteExif copyWith({
    String? assetId,
    Value<String?> make = const Value.absent(),
    Value<String?> model = const Value.absent(),
    Value<double?> fNumber = const Value.absent(),
    Value<String?> exposure = const Value.absent(),
    Value<int?> iso = const Value.absent(),
    Value<int?> sizeBytes = const Value.absent(),
    Value<double?> latitude = const Value.absent(),
    Value<double?> longitude = const Value.absent(),
    Value<String?> city = const Value.absent(),
    Value<String?> country = const Value.absent(),
    Value<String?> description = const Value.absent(),
  }) => RemoteExif(
    assetId: assetId ?? this.assetId,
    make: make.present ? make.value : this.make,
    model: model.present ? model.value : this.model,
    fNumber: fNumber.present ? fNumber.value : this.fNumber,
    exposure: exposure.present ? exposure.value : this.exposure,
    iso: iso.present ? iso.value : this.iso,
    sizeBytes: sizeBytes.present ? sizeBytes.value : this.sizeBytes,
    latitude: latitude.present ? latitude.value : this.latitude,
    longitude: longitude.present ? longitude.value : this.longitude,
    city: city.present ? city.value : this.city,
    country: country.present ? country.value : this.country,
    description: description.present ? description.value : this.description,
  );
  RemoteExif copyWithCompanion(RemoteExifsCompanion data) {
    return RemoteExif(
      assetId: data.assetId.present ? data.assetId.value : this.assetId,
      make: data.make.present ? data.make.value : this.make,
      model: data.model.present ? data.model.value : this.model,
      fNumber: data.fNumber.present ? data.fNumber.value : this.fNumber,
      exposure: data.exposure.present ? data.exposure.value : this.exposure,
      iso: data.iso.present ? data.iso.value : this.iso,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      city: data.city.present ? data.city.value : this.city,
      country: data.country.present ? data.country.value : this.country,
      description: data.description.present
          ? data.description.value
          : this.description,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RemoteExif(')
          ..write('assetId: $assetId, ')
          ..write('make: $make, ')
          ..write('model: $model, ')
          ..write('fNumber: $fNumber, ')
          ..write('exposure: $exposure, ')
          ..write('iso: $iso, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('city: $city, ')
          ..write('country: $country, ')
          ..write('description: $description')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    assetId,
    make,
    model,
    fNumber,
    exposure,
    iso,
    sizeBytes,
    latitude,
    longitude,
    city,
    country,
    description,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RemoteExif &&
          other.assetId == this.assetId &&
          other.make == this.make &&
          other.model == this.model &&
          other.fNumber == this.fNumber &&
          other.exposure == this.exposure &&
          other.iso == this.iso &&
          other.sizeBytes == this.sizeBytes &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.city == this.city &&
          other.country == this.country &&
          other.description == this.description);
}

class RemoteExifsCompanion extends UpdateCompanion<RemoteExif> {
  final Value<String> assetId;
  final Value<String?> make;
  final Value<String?> model;
  final Value<double?> fNumber;
  final Value<String?> exposure;
  final Value<int?> iso;
  final Value<int?> sizeBytes;
  final Value<double?> latitude;
  final Value<double?> longitude;
  final Value<String?> city;
  final Value<String?> country;
  final Value<String?> description;
  final Value<int> rowid;
  const RemoteExifsCompanion({
    this.assetId = const Value.absent(),
    this.make = const Value.absent(),
    this.model = const Value.absent(),
    this.fNumber = const Value.absent(),
    this.exposure = const Value.absent(),
    this.iso = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.city = const Value.absent(),
    this.country = const Value.absent(),
    this.description = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RemoteExifsCompanion.insert({
    required String assetId,
    this.make = const Value.absent(),
    this.model = const Value.absent(),
    this.fNumber = const Value.absent(),
    this.exposure = const Value.absent(),
    this.iso = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.city = const Value.absent(),
    this.country = const Value.absent(),
    this.description = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : assetId = Value(assetId);
  static Insertable<RemoteExif> custom({
    Expression<String>? assetId,
    Expression<String>? make,
    Expression<String>? model,
    Expression<double>? fNumber,
    Expression<String>? exposure,
    Expression<int>? iso,
    Expression<int>? sizeBytes,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<String>? city,
    Expression<String>? country,
    Expression<String>? description,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (assetId != null) 'asset_id': assetId,
      if (make != null) 'make': make,
      if (model != null) 'model': model,
      if (fNumber != null) 'f_number': fNumber,
      if (exposure != null) 'exposure': exposure,
      if (iso != null) 'iso': iso,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (city != null) 'city': city,
      if (country != null) 'country': country,
      if (description != null) 'description': description,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RemoteExifsCompanion copyWith({
    Value<String>? assetId,
    Value<String?>? make,
    Value<String?>? model,
    Value<double?>? fNumber,
    Value<String?>? exposure,
    Value<int?>? iso,
    Value<int?>? sizeBytes,
    Value<double?>? latitude,
    Value<double?>? longitude,
    Value<String?>? city,
    Value<String?>? country,
    Value<String?>? description,
    Value<int>? rowid,
  }) {
    return RemoteExifsCompanion(
      assetId: assetId ?? this.assetId,
      make: make ?? this.make,
      model: model ?? this.model,
      fNumber: fNumber ?? this.fNumber,
      exposure: exposure ?? this.exposure,
      iso: iso ?? this.iso,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      city: city ?? this.city,
      country: country ?? this.country,
      description: description ?? this.description,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (assetId.present) {
      map['asset_id'] = Variable<String>(assetId.value);
    }
    if (make.present) {
      map['make'] = Variable<String>(make.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (fNumber.present) {
      map['f_number'] = Variable<double>(fNumber.value);
    }
    if (exposure.present) {
      map['exposure'] = Variable<String>(exposure.value);
    }
    if (iso.present) {
      map['iso'] = Variable<int>(iso.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (city.present) {
      map['city'] = Variable<String>(city.value);
    }
    if (country.present) {
      map['country'] = Variable<String>(country.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RemoteExifsCompanion(')
          ..write('assetId: $assetId, ')
          ..write('make: $make, ')
          ..write('model: $model, ')
          ..write('fNumber: $fNumber, ')
          ..write('exposure: $exposure, ')
          ..write('iso: $iso, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('city: $city, ')
          ..write('country: $country, ')
          ..write('description: $description, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RemoteAlbumsTable extends RemoteAlbums
    with TableInfo<$RemoteAlbumsTable, RemoteAlbum> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RemoteAlbumsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverIdMeta = const VerificationMeta(
    'coverId',
  );
  @override
  late final GeneratedColumn<String> coverId = GeneratedColumn<String>(
    'cover_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, coverId, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'remote_albums';
  @override
  VerificationContext validateIntegrity(
    Insertable<RemoteAlbum> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('cover_id')) {
      context.handle(
        _coverIdMeta,
        coverId.isAcceptableOrUnknown(data['cover_id']!, _coverIdMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RemoteAlbum map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RemoteAlbum(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      coverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_id'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      ),
    );
  }

  @override
  $RemoteAlbumsTable createAlias(String alias) {
    return $RemoteAlbumsTable(attachedDatabase, alias);
  }
}

class RemoteAlbum extends DataClass implements Insertable<RemoteAlbum> {
  final String id;
  final String name;
  final String? coverId;
  final DateTime? updatedAt;
  const RemoteAlbum({
    required this.id,
    required this.name,
    this.coverId,
    this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || coverId != null) {
      map['cover_id'] = Variable<String>(coverId);
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<DateTime>(updatedAt);
    }
    return map;
  }

  RemoteAlbumsCompanion toCompanion(bool nullToAbsent) {
    return RemoteAlbumsCompanion(
      id: Value(id),
      name: Value(name),
      coverId: coverId == null && nullToAbsent
          ? const Value.absent()
          : Value(coverId),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
    );
  }

  factory RemoteAlbum.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RemoteAlbum(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      coverId: serializer.fromJson<String?>(json['coverId']),
      updatedAt: serializer.fromJson<DateTime?>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'coverId': serializer.toJson<String?>(coverId),
      'updatedAt': serializer.toJson<DateTime?>(updatedAt),
    };
  }

  RemoteAlbum copyWith({
    String? id,
    String? name,
    Value<String?> coverId = const Value.absent(),
    Value<DateTime?> updatedAt = const Value.absent(),
  }) => RemoteAlbum(
    id: id ?? this.id,
    name: name ?? this.name,
    coverId: coverId.present ? coverId.value : this.coverId,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
  );
  RemoteAlbum copyWithCompanion(RemoteAlbumsCompanion data) {
    return RemoteAlbum(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      coverId: data.coverId.present ? data.coverId.value : this.coverId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RemoteAlbum(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('coverId: $coverId, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, coverId, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RemoteAlbum &&
          other.id == this.id &&
          other.name == this.name &&
          other.coverId == this.coverId &&
          other.updatedAt == this.updatedAt);
}

class RemoteAlbumsCompanion extends UpdateCompanion<RemoteAlbum> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> coverId;
  final Value<DateTime?> updatedAt;
  final Value<int> rowid;
  const RemoteAlbumsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.coverId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RemoteAlbumsCompanion.insert({
    required String id,
    required String name,
    this.coverId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<RemoteAlbum> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? coverId,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (coverId != null) 'cover_id': coverId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RemoteAlbumsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? coverId,
    Value<DateTime?>? updatedAt,
    Value<int>? rowid,
  }) {
    return RemoteAlbumsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      coverId: coverId ?? this.coverId,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (coverId.present) {
      map['cover_id'] = Variable<String>(coverId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RemoteAlbumsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('coverId: $coverId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AlbumItemsTable extends AlbumItems
    with TableInfo<$AlbumItemsTable, AlbumItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlbumItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assetIdMeta = const VerificationMeta(
    'assetId',
  );
  @override
  late final GeneratedColumn<String> assetId = GeneratedColumn<String>(
    'asset_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [albumId, assetId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'album_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<AlbumItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    } else if (isInserting) {
      context.missing(_albumIdMeta);
    }
    if (data.containsKey('asset_id')) {
      context.handle(
        _assetIdMeta,
        assetId.isAcceptableOrUnknown(data['asset_id']!, _assetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_assetIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {albumId, assetId};
  @override
  AlbumItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AlbumItem(
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      )!,
      assetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}asset_id'],
      )!,
    );
  }

  @override
  $AlbumItemsTable createAlias(String alias) {
    return $AlbumItemsTable(attachedDatabase, alias);
  }
}

class AlbumItem extends DataClass implements Insertable<AlbumItem> {
  final String albumId;
  final String assetId;
  const AlbumItem({required this.albumId, required this.assetId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['album_id'] = Variable<String>(albumId);
    map['asset_id'] = Variable<String>(assetId);
    return map;
  }

  AlbumItemsCompanion toCompanion(bool nullToAbsent) {
    return AlbumItemsCompanion(
      albumId: Value(albumId),
      assetId: Value(assetId),
    );
  }

  factory AlbumItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AlbumItem(
      albumId: serializer.fromJson<String>(json['albumId']),
      assetId: serializer.fromJson<String>(json['assetId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'albumId': serializer.toJson<String>(albumId),
      'assetId': serializer.toJson<String>(assetId),
    };
  }

  AlbumItem copyWith({String? albumId, String? assetId}) => AlbumItem(
    albumId: albumId ?? this.albumId,
    assetId: assetId ?? this.assetId,
  );
  AlbumItem copyWithCompanion(AlbumItemsCompanion data) {
    return AlbumItem(
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      assetId: data.assetId.present ? data.assetId.value : this.assetId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AlbumItem(')
          ..write('albumId: $albumId, ')
          ..write('assetId: $assetId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(albumId, assetId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AlbumItem &&
          other.albumId == this.albumId &&
          other.assetId == this.assetId);
}

class AlbumItemsCompanion extends UpdateCompanion<AlbumItem> {
  final Value<String> albumId;
  final Value<String> assetId;
  final Value<int> rowid;
  const AlbumItemsCompanion({
    this.albumId = const Value.absent(),
    this.assetId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AlbumItemsCompanion.insert({
    required String albumId,
    required String assetId,
    this.rowid = const Value.absent(),
  }) : albumId = Value(albumId),
       assetId = Value(assetId);
  static Insertable<AlbumItem> custom({
    Expression<String>? albumId,
    Expression<String>? assetId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (albumId != null) 'album_id': albumId,
      if (assetId != null) 'asset_id': assetId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AlbumItemsCompanion copyWith({
    Value<String>? albumId,
    Value<String>? assetId,
    Value<int>? rowid,
  }) {
    return AlbumItemsCompanion(
      albumId: albumId ?? this.albumId,
      assetId: assetId ?? this.assetId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (assetId.present) {
      map['asset_id'] = Variable<String>(assetId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlbumItemsCompanion(')
          ..write('albumId: $albumId, ')
          ..write('assetId: $assetId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$PhoneDb extends GeneratedDatabase {
  _$PhoneDb(QueryExecutor e) : super(e);
  $PhoneDbManager get managers => $PhoneDbManager(this);
  late final $PhoneAssetsTable phoneAssets = $PhoneAssetsTable(this);
  late final $RemoteAssetsTable remoteAssets = $RemoteAssetsTable(this);
  late final $RemoteExifsTable remoteExifs = $RemoteExifsTable(this);
  late final $RemoteAlbumsTable remoteAlbums = $RemoteAlbumsTable(this);
  late final $AlbumItemsTable albumItems = $AlbumItemsTable(this);
  late final Index remoteChecksum = Index(
    'remote_checksum',
    'CREATE INDEX remote_checksum ON remote_assets (checksum)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    phoneAssets,
    remoteAssets,
    remoteExifs,
    remoteAlbums,
    albumItems,
    remoteChecksum,
  ];
}

typedef $$PhoneAssetsTableCreateCompanionBuilder =
    PhoneAssetsCompanion Function({
      required String id,
      required String folderId,
      required String name,
      required DateTime createdAt,
      required DateTime modifiedAt,
      Value<bool> isVideo,
      Value<int> durationMs,
      Value<int?> sizeBytes,
      Value<String?> checksum,
      required BackupState state,
      Value<String?> remoteId,
      Value<String?> error,
      Value<int> tries,
      Value<DateTime?> doneAt,
      Value<int> rowid,
    });
typedef $$PhoneAssetsTableUpdateCompanionBuilder =
    PhoneAssetsCompanion Function({
      Value<String> id,
      Value<String> folderId,
      Value<String> name,
      Value<DateTime> createdAt,
      Value<DateTime> modifiedAt,
      Value<bool> isVideo,
      Value<int> durationMs,
      Value<int?> sizeBytes,
      Value<String?> checksum,
      Value<BackupState> state,
      Value<String?> remoteId,
      Value<String?> error,
      Value<int> tries,
      Value<DateTime?> doneAt,
      Value<int> rowid,
    });

class $$PhoneAssetsTableFilterComposer
    extends Composer<_$PhoneDb, $PhoneAssetsTable> {
  $$PhoneAssetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isVideo => $composableBuilder(
    column: $table.isVideo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<BackupState, BackupState, int> get state =>
      $composableBuilder(
        column: $table.state,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get remoteId => $composableBuilder(
    column: $table.remoteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tries => $composableBuilder(
    column: $table.tries,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PhoneAssetsTableOrderingComposer
    extends Composer<_$PhoneDb, $PhoneAssetsTable> {
  $$PhoneAssetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isVideo => $composableBuilder(
    column: $table.isVideo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteId => $composableBuilder(
    column: $table.remoteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tries => $composableBuilder(
    column: $table.tries,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PhoneAssetsTableAnnotationComposer
    extends Composer<_$PhoneDb, $PhoneAssetsTable> {
  $$PhoneAssetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isVideo =>
      $composableBuilder(column: $table.isVideo, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get checksum =>
      $composableBuilder(column: $table.checksum, builder: (column) => column);

  GeneratedColumnWithTypeConverter<BackupState, int> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get remoteId =>
      $composableBuilder(column: $table.remoteId, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get tries =>
      $composableBuilder(column: $table.tries, builder: (column) => column);

  GeneratedColumn<DateTime> get doneAt =>
      $composableBuilder(column: $table.doneAt, builder: (column) => column);
}

class $$PhoneAssetsTableTableManager
    extends
        RootTableManager<
          _$PhoneDb,
          $PhoneAssetsTable,
          PhoneAsset,
          $$PhoneAssetsTableFilterComposer,
          $$PhoneAssetsTableOrderingComposer,
          $$PhoneAssetsTableAnnotationComposer,
          $$PhoneAssetsTableCreateCompanionBuilder,
          $$PhoneAssetsTableUpdateCompanionBuilder,
          (
            PhoneAsset,
            BaseReferences<_$PhoneDb, $PhoneAssetsTable, PhoneAsset>,
          ),
          PhoneAsset,
          PrefetchHooks Function()
        > {
  $$PhoneAssetsTableTableManager(_$PhoneDb db, $PhoneAssetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PhoneAssetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PhoneAssetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PhoneAssetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> folderId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> modifiedAt = const Value.absent(),
                Value<bool> isVideo = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int?> sizeBytes = const Value.absent(),
                Value<String?> checksum = const Value.absent(),
                Value<BackupState> state = const Value.absent(),
                Value<String?> remoteId = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> tries = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PhoneAssetsCompanion(
                id: id,
                folderId: folderId,
                name: name,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                isVideo: isVideo,
                durationMs: durationMs,
                sizeBytes: sizeBytes,
                checksum: checksum,
                state: state,
                remoteId: remoteId,
                error: error,
                tries: tries,
                doneAt: doneAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String folderId,
                required String name,
                required DateTime createdAt,
                required DateTime modifiedAt,
                Value<bool> isVideo = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int?> sizeBytes = const Value.absent(),
                Value<String?> checksum = const Value.absent(),
                required BackupState state,
                Value<String?> remoteId = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> tries = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PhoneAssetsCompanion.insert(
                id: id,
                folderId: folderId,
                name: name,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                isVideo: isVideo,
                durationMs: durationMs,
                sizeBytes: sizeBytes,
                checksum: checksum,
                state: state,
                remoteId: remoteId,
                error: error,
                tries: tries,
                doneAt: doneAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PhoneAssetsTable, PhoneAsset>(table),
                  BaseReferences<_$PhoneDb, $PhoneAssetsTable, PhoneAsset>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PhoneAssetsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDb,
      $PhoneAssetsTable,
      PhoneAsset,
      $$PhoneAssetsTableFilterComposer,
      $$PhoneAssetsTableOrderingComposer,
      $$PhoneAssetsTableAnnotationComposer,
      $$PhoneAssetsTableCreateCompanionBuilder,
      $$PhoneAssetsTableUpdateCompanionBuilder,
      (PhoneAsset, BaseReferences<_$PhoneDb, $PhoneAssetsTable, PhoneAsset>),
      PhoneAsset,
      PrefetchHooks Function()
    >;
typedef $$RemoteAssetsTableCreateCompanionBuilder =
    RemoteAssetsCompanion Function({
      required String id,
      required String checksum,
      required String name,
      required DateTime takenAt,
      Value<int?> width,
      Value<int?> height,
      Value<bool> isVideo,
      Value<int> durationMs,
      Value<bool> isFavorite,
      Value<String> visibility,
      Value<DateTime?> deletedAt,
      Value<bool> mine,
      Value<int> rowid,
    });
typedef $$RemoteAssetsTableUpdateCompanionBuilder =
    RemoteAssetsCompanion Function({
      Value<String> id,
      Value<String> checksum,
      Value<String> name,
      Value<DateTime> takenAt,
      Value<int?> width,
      Value<int?> height,
      Value<bool> isVideo,
      Value<int> durationMs,
      Value<bool> isFavorite,
      Value<String> visibility,
      Value<DateTime?> deletedAt,
      Value<bool> mine,
      Value<int> rowid,
    });

class $$RemoteAssetsTableFilterComposer
    extends Composer<_$PhoneDb, $RemoteAssetsTable> {
  $$RemoteAssetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get takenAt => $composableBuilder(
    column: $table.takenAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isVideo => $composableBuilder(
    column: $table.isVideo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get visibility => $composableBuilder(
    column: $table.visibility,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get mine => $composableBuilder(
    column: $table.mine,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RemoteAssetsTableOrderingComposer
    extends Composer<_$PhoneDb, $RemoteAssetsTable> {
  $$RemoteAssetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get takenAt => $composableBuilder(
    column: $table.takenAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isVideo => $composableBuilder(
    column: $table.isVideo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get visibility => $composableBuilder(
    column: $table.visibility,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get mine => $composableBuilder(
    column: $table.mine,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RemoteAssetsTableAnnotationComposer
    extends Composer<_$PhoneDb, $RemoteAssetsTable> {
  $$RemoteAssetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get checksum =>
      $composableBuilder(column: $table.checksum, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get takenAt =>
      $composableBuilder(column: $table.takenAt, builder: (column) => column);

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<bool> get isVideo =>
      $composableBuilder(column: $table.isVideo, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => column,
  );

  GeneratedColumn<String> get visibility => $composableBuilder(
    column: $table.visibility,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<bool> get mine =>
      $composableBuilder(column: $table.mine, builder: (column) => column);
}

class $$RemoteAssetsTableTableManager
    extends
        RootTableManager<
          _$PhoneDb,
          $RemoteAssetsTable,
          RemoteAsset,
          $$RemoteAssetsTableFilterComposer,
          $$RemoteAssetsTableOrderingComposer,
          $$RemoteAssetsTableAnnotationComposer,
          $$RemoteAssetsTableCreateCompanionBuilder,
          $$RemoteAssetsTableUpdateCompanionBuilder,
          (
            RemoteAsset,
            BaseReferences<_$PhoneDb, $RemoteAssetsTable, RemoteAsset>,
          ),
          RemoteAsset,
          PrefetchHooks Function()
        > {
  $$RemoteAssetsTableTableManager(_$PhoneDb db, $RemoteAssetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RemoteAssetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RemoteAssetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RemoteAssetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> checksum = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> takenAt = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<bool> isVideo = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<String> visibility = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<bool> mine = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemoteAssetsCompanion(
                id: id,
                checksum: checksum,
                name: name,
                takenAt: takenAt,
                width: width,
                height: height,
                isVideo: isVideo,
                durationMs: durationMs,
                isFavorite: isFavorite,
                visibility: visibility,
                deletedAt: deletedAt,
                mine: mine,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String checksum,
                required String name,
                required DateTime takenAt,
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<bool> isVideo = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<String> visibility = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<bool> mine = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemoteAssetsCompanion.insert(
                id: id,
                checksum: checksum,
                name: name,
                takenAt: takenAt,
                width: width,
                height: height,
                isVideo: isVideo,
                durationMs: durationMs,
                isFavorite: isFavorite,
                visibility: visibility,
                deletedAt: deletedAt,
                mine: mine,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RemoteAssetsTable, RemoteAsset>(table),
                  BaseReferences<_$PhoneDb, $RemoteAssetsTable, RemoteAsset>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RemoteAssetsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDb,
      $RemoteAssetsTable,
      RemoteAsset,
      $$RemoteAssetsTableFilterComposer,
      $$RemoteAssetsTableOrderingComposer,
      $$RemoteAssetsTableAnnotationComposer,
      $$RemoteAssetsTableCreateCompanionBuilder,
      $$RemoteAssetsTableUpdateCompanionBuilder,
      (RemoteAsset, BaseReferences<_$PhoneDb, $RemoteAssetsTable, RemoteAsset>),
      RemoteAsset,
      PrefetchHooks Function()
    >;
typedef $$RemoteExifsTableCreateCompanionBuilder =
    RemoteExifsCompanion Function({
      required String assetId,
      Value<String?> make,
      Value<String?> model,
      Value<double?> fNumber,
      Value<String?> exposure,
      Value<int?> iso,
      Value<int?> sizeBytes,
      Value<double?> latitude,
      Value<double?> longitude,
      Value<String?> city,
      Value<String?> country,
      Value<String?> description,
      Value<int> rowid,
    });
typedef $$RemoteExifsTableUpdateCompanionBuilder =
    RemoteExifsCompanion Function({
      Value<String> assetId,
      Value<String?> make,
      Value<String?> model,
      Value<double?> fNumber,
      Value<String?> exposure,
      Value<int?> iso,
      Value<int?> sizeBytes,
      Value<double?> latitude,
      Value<double?> longitude,
      Value<String?> city,
      Value<String?> country,
      Value<String?> description,
      Value<int> rowid,
    });

class $$RemoteExifsTableFilterComposer
    extends Composer<_$PhoneDb, $RemoteExifsTable> {
  $$RemoteExifsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get assetId => $composableBuilder(
    column: $table.assetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get make => $composableBuilder(
    column: $table.make,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fNumber => $composableBuilder(
    column: $table.fNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exposure => $composableBuilder(
    column: $table.exposure,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get iso => $composableBuilder(
    column: $table.iso,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get city => $composableBuilder(
    column: $table.city,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get country => $composableBuilder(
    column: $table.country,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RemoteExifsTableOrderingComposer
    extends Composer<_$PhoneDb, $RemoteExifsTable> {
  $$RemoteExifsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get assetId => $composableBuilder(
    column: $table.assetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get make => $composableBuilder(
    column: $table.make,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fNumber => $composableBuilder(
    column: $table.fNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exposure => $composableBuilder(
    column: $table.exposure,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get iso => $composableBuilder(
    column: $table.iso,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get city => $composableBuilder(
    column: $table.city,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get country => $composableBuilder(
    column: $table.country,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RemoteExifsTableAnnotationComposer
    extends Composer<_$PhoneDb, $RemoteExifsTable> {
  $$RemoteExifsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get assetId =>
      $composableBuilder(column: $table.assetId, builder: (column) => column);

  GeneratedColumn<String> get make =>
      $composableBuilder(column: $table.make, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<double> get fNumber =>
      $composableBuilder(column: $table.fNumber, builder: (column) => column);

  GeneratedColumn<String> get exposure =>
      $composableBuilder(column: $table.exposure, builder: (column) => column);

  GeneratedColumn<int> get iso =>
      $composableBuilder(column: $table.iso, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<String> get city =>
      $composableBuilder(column: $table.city, builder: (column) => column);

  GeneratedColumn<String> get country =>
      $composableBuilder(column: $table.country, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );
}

class $$RemoteExifsTableTableManager
    extends
        RootTableManager<
          _$PhoneDb,
          $RemoteExifsTable,
          RemoteExif,
          $$RemoteExifsTableFilterComposer,
          $$RemoteExifsTableOrderingComposer,
          $$RemoteExifsTableAnnotationComposer,
          $$RemoteExifsTableCreateCompanionBuilder,
          $$RemoteExifsTableUpdateCompanionBuilder,
          (
            RemoteExif,
            BaseReferences<_$PhoneDb, $RemoteExifsTable, RemoteExif>,
          ),
          RemoteExif,
          PrefetchHooks Function()
        > {
  $$RemoteExifsTableTableManager(_$PhoneDb db, $RemoteExifsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RemoteExifsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RemoteExifsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RemoteExifsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> assetId = const Value.absent(),
                Value<String?> make = const Value.absent(),
                Value<String?> model = const Value.absent(),
                Value<double?> fNumber = const Value.absent(),
                Value<String?> exposure = const Value.absent(),
                Value<int?> iso = const Value.absent(),
                Value<int?> sizeBytes = const Value.absent(),
                Value<double?> latitude = const Value.absent(),
                Value<double?> longitude = const Value.absent(),
                Value<String?> city = const Value.absent(),
                Value<String?> country = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemoteExifsCompanion(
                assetId: assetId,
                make: make,
                model: model,
                fNumber: fNumber,
                exposure: exposure,
                iso: iso,
                sizeBytes: sizeBytes,
                latitude: latitude,
                longitude: longitude,
                city: city,
                country: country,
                description: description,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String assetId,
                Value<String?> make = const Value.absent(),
                Value<String?> model = const Value.absent(),
                Value<double?> fNumber = const Value.absent(),
                Value<String?> exposure = const Value.absent(),
                Value<int?> iso = const Value.absent(),
                Value<int?> sizeBytes = const Value.absent(),
                Value<double?> latitude = const Value.absent(),
                Value<double?> longitude = const Value.absent(),
                Value<String?> city = const Value.absent(),
                Value<String?> country = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemoteExifsCompanion.insert(
                assetId: assetId,
                make: make,
                model: model,
                fNumber: fNumber,
                exposure: exposure,
                iso: iso,
                sizeBytes: sizeBytes,
                latitude: latitude,
                longitude: longitude,
                city: city,
                country: country,
                description: description,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RemoteExifsTable, RemoteExif>(table),
                  BaseReferences<_$PhoneDb, $RemoteExifsTable, RemoteExif>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RemoteExifsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDb,
      $RemoteExifsTable,
      RemoteExif,
      $$RemoteExifsTableFilterComposer,
      $$RemoteExifsTableOrderingComposer,
      $$RemoteExifsTableAnnotationComposer,
      $$RemoteExifsTableCreateCompanionBuilder,
      $$RemoteExifsTableUpdateCompanionBuilder,
      (RemoteExif, BaseReferences<_$PhoneDb, $RemoteExifsTable, RemoteExif>),
      RemoteExif,
      PrefetchHooks Function()
    >;
typedef $$RemoteAlbumsTableCreateCompanionBuilder =
    RemoteAlbumsCompanion Function({
      required String id,
      required String name,
      Value<String?> coverId,
      Value<DateTime?> updatedAt,
      Value<int> rowid,
    });
typedef $$RemoteAlbumsTableUpdateCompanionBuilder =
    RemoteAlbumsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> coverId,
      Value<DateTime?> updatedAt,
      Value<int> rowid,
    });

class $$RemoteAlbumsTableFilterComposer
    extends Composer<_$PhoneDb, $RemoteAlbumsTable> {
  $$RemoteAlbumsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverId => $composableBuilder(
    column: $table.coverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RemoteAlbumsTableOrderingComposer
    extends Composer<_$PhoneDb, $RemoteAlbumsTable> {
  $$RemoteAlbumsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverId => $composableBuilder(
    column: $table.coverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RemoteAlbumsTableAnnotationComposer
    extends Composer<_$PhoneDb, $RemoteAlbumsTable> {
  $$RemoteAlbumsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get coverId =>
      $composableBuilder(column: $table.coverId, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$RemoteAlbumsTableTableManager
    extends
        RootTableManager<
          _$PhoneDb,
          $RemoteAlbumsTable,
          RemoteAlbum,
          $$RemoteAlbumsTableFilterComposer,
          $$RemoteAlbumsTableOrderingComposer,
          $$RemoteAlbumsTableAnnotationComposer,
          $$RemoteAlbumsTableCreateCompanionBuilder,
          $$RemoteAlbumsTableUpdateCompanionBuilder,
          (
            RemoteAlbum,
            BaseReferences<_$PhoneDb, $RemoteAlbumsTable, RemoteAlbum>,
          ),
          RemoteAlbum,
          PrefetchHooks Function()
        > {
  $$RemoteAlbumsTableTableManager(_$PhoneDb db, $RemoteAlbumsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RemoteAlbumsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RemoteAlbumsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RemoteAlbumsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> coverId = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemoteAlbumsCompanion(
                id: id,
                name: name,
                coverId: coverId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> coverId = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemoteAlbumsCompanion.insert(
                id: id,
                name: name,
                coverId: coverId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RemoteAlbumsTable, RemoteAlbum>(table),
                  BaseReferences<_$PhoneDb, $RemoteAlbumsTable, RemoteAlbum>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RemoteAlbumsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDb,
      $RemoteAlbumsTable,
      RemoteAlbum,
      $$RemoteAlbumsTableFilterComposer,
      $$RemoteAlbumsTableOrderingComposer,
      $$RemoteAlbumsTableAnnotationComposer,
      $$RemoteAlbumsTableCreateCompanionBuilder,
      $$RemoteAlbumsTableUpdateCompanionBuilder,
      (RemoteAlbum, BaseReferences<_$PhoneDb, $RemoteAlbumsTable, RemoteAlbum>),
      RemoteAlbum,
      PrefetchHooks Function()
    >;
typedef $$AlbumItemsTableCreateCompanionBuilder =
    AlbumItemsCompanion Function({
      required String albumId,
      required String assetId,
      Value<int> rowid,
    });
typedef $$AlbumItemsTableUpdateCompanionBuilder =
    AlbumItemsCompanion Function({
      Value<String> albumId,
      Value<String> assetId,
      Value<int> rowid,
    });

class $$AlbumItemsTableFilterComposer
    extends Composer<_$PhoneDb, $AlbumItemsTable> {
  $$AlbumItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assetId => $composableBuilder(
    column: $table.assetId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AlbumItemsTableOrderingComposer
    extends Composer<_$PhoneDb, $AlbumItemsTable> {
  $$AlbumItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assetId => $composableBuilder(
    column: $table.assetId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AlbumItemsTableAnnotationComposer
    extends Composer<_$PhoneDb, $AlbumItemsTable> {
  $$AlbumItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get assetId =>
      $composableBuilder(column: $table.assetId, builder: (column) => column);
}

class $$AlbumItemsTableTableManager
    extends
        RootTableManager<
          _$PhoneDb,
          $AlbumItemsTable,
          AlbumItem,
          $$AlbumItemsTableFilterComposer,
          $$AlbumItemsTableOrderingComposer,
          $$AlbumItemsTableAnnotationComposer,
          $$AlbumItemsTableCreateCompanionBuilder,
          $$AlbumItemsTableUpdateCompanionBuilder,
          (AlbumItem, BaseReferences<_$PhoneDb, $AlbumItemsTable, AlbumItem>),
          AlbumItem,
          PrefetchHooks Function()
        > {
  $$AlbumItemsTableTableManager(_$PhoneDb db, $AlbumItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AlbumItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AlbumItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AlbumItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> albumId = const Value.absent(),
                Value<String> assetId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumItemsCompanion(
                albumId: albumId,
                assetId: assetId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String albumId,
                required String assetId,
                Value<int> rowid = const Value.absent(),
              }) => AlbumItemsCompanion.insert(
                albumId: albumId,
                assetId: assetId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AlbumItemsTable, AlbumItem>(table),
                  BaseReferences<_$PhoneDb, $AlbumItemsTable, AlbumItem>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AlbumItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDb,
      $AlbumItemsTable,
      AlbumItem,
      $$AlbumItemsTableFilterComposer,
      $$AlbumItemsTableOrderingComposer,
      $$AlbumItemsTableAnnotationComposer,
      $$AlbumItemsTableCreateCompanionBuilder,
      $$AlbumItemsTableUpdateCompanionBuilder,
      (AlbumItem, BaseReferences<_$PhoneDb, $AlbumItemsTable, AlbumItem>),
      AlbumItem,
      PrefetchHooks Function()
    >;

class $PhoneDbManager {
  final _$PhoneDb _db;
  $PhoneDbManager(this._db);
  $$PhoneAssetsTableTableManager get phoneAssets =>
      $$PhoneAssetsTableTableManager(_db, _db.phoneAssets);
  $$RemoteAssetsTableTableManager get remoteAssets =>
      $$RemoteAssetsTableTableManager(_db, _db.remoteAssets);
  $$RemoteExifsTableTableManager get remoteExifs =>
      $$RemoteExifsTableTableManager(_db, _db.remoteExifs);
  $$RemoteAlbumsTableTableManager get remoteAlbums =>
      $$RemoteAlbumsTableTableManager(_db, _db.remoteAlbums);
  $$AlbumItemsTableTableManager get albumItems =>
      $$AlbumItemsTableTableManager(_db, _db.albumItems);
}
