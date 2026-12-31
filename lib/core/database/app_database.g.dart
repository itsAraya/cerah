// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $CycleSettingsTable extends CycleSettings
    with TableInfo<$CycleSettingsTable, CycleSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CycleSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cycleDurationDaysMeta = const VerificationMeta(
    'cycleDurationDays',
  );
  @override
  late final GeneratedColumn<int> cycleDurationDays = GeneratedColumn<int>(
    'cycle_duration_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(14),
  );
  static const VerificationMeta _triggerModeMeta = const VerificationMeta(
    'triggerMode',
  );
  @override
  late final GeneratedColumn<String> triggerMode = GeneratedColumn<String>(
    'trigger_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('EVENT_DRIVEN'),
  );
  static const VerificationMeta _fixedDayOfMonthMeta = const VerificationMeta(
    'fixedDayOfMonth',
  );
  @override
  late final GeneratedColumn<int> fixedDayOfMonth = GeneratedColumn<int>(
    'fixed_day_of_month',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeCycleStartMeta = const VerificationMeta(
    'activeCycleStart',
  );
  @override
  late final GeneratedColumn<int> activeCycleStart = GeneratedColumn<int>(
    'active_cycle_start',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activeCycleEndMeta = const VerificationMeta(
    'activeCycleEnd',
  );
  @override
  late final GeneratedColumn<int> activeCycleEnd = GeneratedColumn<int>(
    'active_cycle_end',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    cycleDurationDays,
    triggerMode,
    fixedDayOfMonth,
    activeCycleStart,
    activeCycleEnd,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cycle_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<CycleSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('cycle_duration_days')) {
      context.handle(
        _cycleDurationDaysMeta,
        cycleDurationDays.isAcceptableOrUnknown(
          data['cycle_duration_days']!,
          _cycleDurationDaysMeta,
        ),
      );
    }
    if (data.containsKey('trigger_mode')) {
      context.handle(
        _triggerModeMeta,
        triggerMode.isAcceptableOrUnknown(
          data['trigger_mode']!,
          _triggerModeMeta,
        ),
      );
    }
    if (data.containsKey('fixed_day_of_month')) {
      context.handle(
        _fixedDayOfMonthMeta,
        fixedDayOfMonth.isAcceptableOrUnknown(
          data['fixed_day_of_month']!,
          _fixedDayOfMonthMeta,
        ),
      );
    }
    if (data.containsKey('active_cycle_start')) {
      context.handle(
        _activeCycleStartMeta,
        activeCycleStart.isAcceptableOrUnknown(
          data['active_cycle_start']!,
          _activeCycleStartMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_activeCycleStartMeta);
    }
    if (data.containsKey('active_cycle_end')) {
      context.handle(
        _activeCycleEndMeta,
        activeCycleEnd.isAcceptableOrUnknown(
          data['active_cycle_end']!,
          _activeCycleEndMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_activeCycleEndMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CycleSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CycleSetting(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      cycleDurationDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cycle_duration_days'],
      )!,
      triggerMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trigger_mode'],
      )!,
      fixedDayOfMonth: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fixed_day_of_month'],
      ),
      activeCycleStart: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_cycle_start'],
      )!,
      activeCycleEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_cycle_end'],
      )!,
    );
  }

  @override
  $CycleSettingsTable createAlias(String alias) {
    return $CycleSettingsTable(attachedDatabase, alias);
  }
}

class CycleSetting extends DataClass implements Insertable<CycleSetting> {
  final int id;
  final int cycleDurationDays;
  final String triggerMode;
  final int? fixedDayOfMonth;
  final int activeCycleStart;
  final int activeCycleEnd;
  const CycleSetting({
    required this.id,
    required this.cycleDurationDays,
    required this.triggerMode,
    this.fixedDayOfMonth,
    required this.activeCycleStart,
    required this.activeCycleEnd,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['cycle_duration_days'] = Variable<int>(cycleDurationDays);
    map['trigger_mode'] = Variable<String>(triggerMode);
    if (!nullToAbsent || fixedDayOfMonth != null) {
      map['fixed_day_of_month'] = Variable<int>(fixedDayOfMonth);
    }
    map['active_cycle_start'] = Variable<int>(activeCycleStart);
    map['active_cycle_end'] = Variable<int>(activeCycleEnd);
    return map;
  }

  CycleSettingsCompanion toCompanion(bool nullToAbsent) {
    return CycleSettingsCompanion(
      id: Value(id),
      cycleDurationDays: Value(cycleDurationDays),
      triggerMode: Value(triggerMode),
      fixedDayOfMonth: fixedDayOfMonth == null && nullToAbsent
          ? const Value.absent()
          : Value(fixedDayOfMonth),
      activeCycleStart: Value(activeCycleStart),
      activeCycleEnd: Value(activeCycleEnd),
    );
  }

  factory CycleSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CycleSetting(
      id: serializer.fromJson<int>(json['id']),
      cycleDurationDays: serializer.fromJson<int>(json['cycleDurationDays']),
      triggerMode: serializer.fromJson<String>(json['triggerMode']),
      fixedDayOfMonth: serializer.fromJson<int?>(json['fixedDayOfMonth']),
      activeCycleStart: serializer.fromJson<int>(json['activeCycleStart']),
      activeCycleEnd: serializer.fromJson<int>(json['activeCycleEnd']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'cycleDurationDays': serializer.toJson<int>(cycleDurationDays),
      'triggerMode': serializer.toJson<String>(triggerMode),
      'fixedDayOfMonth': serializer.toJson<int?>(fixedDayOfMonth),
      'activeCycleStart': serializer.toJson<int>(activeCycleStart),
      'activeCycleEnd': serializer.toJson<int>(activeCycleEnd),
    };
  }

  CycleSetting copyWith({
    int? id,
    int? cycleDurationDays,
    String? triggerMode,
    Value<int?> fixedDayOfMonth = const Value.absent(),
    int? activeCycleStart,
    int? activeCycleEnd,
  }) => CycleSetting(
    id: id ?? this.id,
    cycleDurationDays: cycleDurationDays ?? this.cycleDurationDays,
    triggerMode: triggerMode ?? this.triggerMode,
    fixedDayOfMonth: fixedDayOfMonth.present
        ? fixedDayOfMonth.value
        : this.fixedDayOfMonth,
    activeCycleStart: activeCycleStart ?? this.activeCycleStart,
    activeCycleEnd: activeCycleEnd ?? this.activeCycleEnd,
  );
  CycleSetting copyWithCompanion(CycleSettingsCompanion data) {
    return CycleSetting(
      id: data.id.present ? data.id.value : this.id,
      cycleDurationDays: data.cycleDurationDays.present
          ? data.cycleDurationDays.value
          : this.cycleDurationDays,
      triggerMode: data.triggerMode.present
          ? data.triggerMode.value
          : this.triggerMode,
      fixedDayOfMonth: data.fixedDayOfMonth.present
          ? data.fixedDayOfMonth.value
          : this.fixedDayOfMonth,
      activeCycleStart: data.activeCycleStart.present
          ? data.activeCycleStart.value
          : this.activeCycleStart,
      activeCycleEnd: data.activeCycleEnd.present
          ? data.activeCycleEnd.value
          : this.activeCycleEnd,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CycleSetting(')
          ..write('id: $id, ')
          ..write('cycleDurationDays: $cycleDurationDays, ')
          ..write('triggerMode: $triggerMode, ')
          ..write('fixedDayOfMonth: $fixedDayOfMonth, ')
          ..write('activeCycleStart: $activeCycleStart, ')
          ..write('activeCycleEnd: $activeCycleEnd')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    cycleDurationDays,
    triggerMode,
    fixedDayOfMonth,
    activeCycleStart,
    activeCycleEnd,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CycleSetting &&
          other.id == this.id &&
          other.cycleDurationDays == this.cycleDurationDays &&
          other.triggerMode == this.triggerMode &&
          other.fixedDayOfMonth == this.fixedDayOfMonth &&
          other.activeCycleStart == this.activeCycleStart &&
          other.activeCycleEnd == this.activeCycleEnd);
}

class CycleSettingsCompanion extends UpdateCompanion<CycleSetting> {
  final Value<int> id;
  final Value<int> cycleDurationDays;
  final Value<String> triggerMode;
  final Value<int?> fixedDayOfMonth;
  final Value<int> activeCycleStart;
  final Value<int> activeCycleEnd;
  const CycleSettingsCompanion({
    this.id = const Value.absent(),
    this.cycleDurationDays = const Value.absent(),
    this.triggerMode = const Value.absent(),
    this.fixedDayOfMonth = const Value.absent(),
    this.activeCycleStart = const Value.absent(),
    this.activeCycleEnd = const Value.absent(),
  });
  CycleSettingsCompanion.insert({
    this.id = const Value.absent(),
    this.cycleDurationDays = const Value.absent(),
    this.triggerMode = const Value.absent(),
    this.fixedDayOfMonth = const Value.absent(),
    required int activeCycleStart,
    required int activeCycleEnd,
  }) : activeCycleStart = Value(activeCycleStart),
       activeCycleEnd = Value(activeCycleEnd);
  static Insertable<CycleSetting> custom({
    Expression<int>? id,
    Expression<int>? cycleDurationDays,
    Expression<String>? triggerMode,
    Expression<int>? fixedDayOfMonth,
    Expression<int>? activeCycleStart,
    Expression<int>? activeCycleEnd,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (cycleDurationDays != null) 'cycle_duration_days': cycleDurationDays,
      if (triggerMode != null) 'trigger_mode': triggerMode,
      if (fixedDayOfMonth != null) 'fixed_day_of_month': fixedDayOfMonth,
      if (activeCycleStart != null) 'active_cycle_start': activeCycleStart,
      if (activeCycleEnd != null) 'active_cycle_end': activeCycleEnd,
    });
  }

  CycleSettingsCompanion copyWith({
    Value<int>? id,
    Value<int>? cycleDurationDays,
    Value<String>? triggerMode,
    Value<int?>? fixedDayOfMonth,
    Value<int>? activeCycleStart,
    Value<int>? activeCycleEnd,
  }) {
    return CycleSettingsCompanion(
      id: id ?? this.id,
      cycleDurationDays: cycleDurationDays ?? this.cycleDurationDays,
      triggerMode: triggerMode ?? this.triggerMode,
      fixedDayOfMonth: fixedDayOfMonth ?? this.fixedDayOfMonth,
      activeCycleStart: activeCycleStart ?? this.activeCycleStart,
      activeCycleEnd: activeCycleEnd ?? this.activeCycleEnd,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (cycleDurationDays.present) {
      map['cycle_duration_days'] = Variable<int>(cycleDurationDays.value);
    }
    if (triggerMode.present) {
      map['trigger_mode'] = Variable<String>(triggerMode.value);
    }
    if (fixedDayOfMonth.present) {
      map['fixed_day_of_month'] = Variable<int>(fixedDayOfMonth.value);
    }
    if (activeCycleStart.present) {
      map['active_cycle_start'] = Variable<int>(activeCycleStart.value);
    }
    if (activeCycleEnd.present) {
      map['active_cycle_end'] = Variable<int>(activeCycleEnd.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CycleSettingsCompanion(')
          ..write('id: $id, ')
          ..write('cycleDurationDays: $cycleDurationDays, ')
          ..write('triggerMode: $triggerMode, ')
          ..write('fixedDayOfMonth: $fixedDayOfMonth, ')
          ..write('activeCycleStart: $activeCycleStart, ')
          ..write('activeCycleEnd: $activeCycleEnd')
          ..write(')'))
        .toString();
  }
}

class $AccountsTable extends Accounts with TableInfo<$AccountsTable, Account> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _balanceMeta = const VerificationMeta(
    'balance',
  );
  @override
  late final GeneratedColumn<int> balance = GeneratedColumn<int>(
    'balance',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDefaultPaymentMeta = const VerificationMeta(
    'isDefaultPayment',
  );
  @override
  late final GeneratedColumn<bool> isDefaultPayment = GeneratedColumn<bool>(
    'is_default_payment',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default_payment" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    type,
    balance,
    isDefaultPayment,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<Account> instance, {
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
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('balance')) {
      context.handle(
        _balanceMeta,
        balance.isAcceptableOrUnknown(data['balance']!, _balanceMeta),
      );
    }
    if (data.containsKey('is_default_payment')) {
      context.handle(
        _isDefaultPaymentMeta,
        isDefaultPayment.isAcceptableOrUnknown(
          data['is_default_payment']!,
          _isDefaultPaymentMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Account map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Account(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      balance: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}balance'],
      )!,
      isDefaultPayment: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default_payment'],
      )!,
    );
  }

  @override
  $AccountsTable createAlias(String alias) {
    return $AccountsTable(attachedDatabase, alias);
  }
}

class Account extends DataClass implements Insertable<Account> {
  final String id;
  final String name;
  final String type;
  final int balance;
  final bool isDefaultPayment;
  const Account({
    required this.id,
    required this.name,
    required this.type,
    required this.balance,
    required this.isDefaultPayment,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    map['balance'] = Variable<int>(balance);
    map['is_default_payment'] = Variable<bool>(isDefaultPayment);
    return map;
  }

  AccountsCompanion toCompanion(bool nullToAbsent) {
    return AccountsCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      balance: Value(balance),
      isDefaultPayment: Value(isDefaultPayment),
    );
  }

  factory Account.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Account(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
      balance: serializer.fromJson<int>(json['balance']),
      isDefaultPayment: serializer.fromJson<bool>(json['isDefaultPayment']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
      'balance': serializer.toJson<int>(balance),
      'isDefaultPayment': serializer.toJson<bool>(isDefaultPayment),
    };
  }

  Account copyWith({
    String? id,
    String? name,
    String? type,
    int? balance,
    bool? isDefaultPayment,
  }) => Account(
    id: id ?? this.id,
    name: name ?? this.name,
    type: type ?? this.type,
    balance: balance ?? this.balance,
    isDefaultPayment: isDefaultPayment ?? this.isDefaultPayment,
  );
  Account copyWithCompanion(AccountsCompanion data) {
    return Account(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      balance: data.balance.present ? data.balance.value : this.balance,
      isDefaultPayment: data.isDefaultPayment.present
          ? data.isDefaultPayment.value
          : this.isDefaultPayment,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Account(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('balance: $balance, ')
          ..write('isDefaultPayment: $isDefaultPayment')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, type, balance, isDefaultPayment);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Account &&
          other.id == this.id &&
          other.name == this.name &&
          other.type == this.type &&
          other.balance == this.balance &&
          other.isDefaultPayment == this.isDefaultPayment);
}

class AccountsCompanion extends UpdateCompanion<Account> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> type;
  final Value<int> balance;
  final Value<bool> isDefaultPayment;
  final Value<int> rowid;
  const AccountsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.balance = const Value.absent(),
    this.isDefaultPayment = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountsCompanion.insert({
    required String id,
    required String name,
    required String type,
    this.balance = const Value.absent(),
    this.isDefaultPayment = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       type = Value(type);
  static Insertable<Account> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? type,
    Expression<int>? balance,
    Expression<bool>? isDefaultPayment,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (balance != null) 'balance': balance,
      if (isDefaultPayment != null) 'is_default_payment': isDefaultPayment,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? type,
    Value<int>? balance,
    Value<bool>? isDefaultPayment,
    Value<int>? rowid,
  }) {
    return AccountsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      balance: balance ?? this.balance,
      isDefaultPayment: isDefaultPayment ?? this.isDefaultPayment,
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
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (balance.present) {
      map['balance'] = Variable<int>(balance.value);
    }
    if (isDefaultPayment.present) {
      map['is_default_payment'] = Variable<bool>(isDefaultPayment.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('balance: $balance, ')
          ..write('isDefaultPayment: $isDefaultPayment, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PocketsTable extends Pockets with TableInfo<$PocketsTable, Pocket> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PocketsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _behaviorTypeMeta = const VerificationMeta(
    'behaviorType',
  );
  @override
  late final GeneratedColumn<String> behaviorType = GeneratedColumn<String>(
    'behavior_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetAmountMeta = const VerificationMeta(
    'targetAmount',
  );
  @override
  late final GeneratedColumn<int> targetAmount = GeneratedColumn<int>(
    'target_amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _allocatedAmountMeta = const VerificationMeta(
    'allocatedAmount',
  );
  @override
  late final GeneratedColumn<int> allocatedAmount = GeneratedColumn<int>(
    'allocated_amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _allocationRuleMeta = const VerificationMeta(
    'allocationRule',
  );
  @override
  late final GeneratedColumn<String> allocationRule = GeneratedColumn<String>(
    'allocation_rule',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('AUTO_BY_CYCLE'),
  );
  static const VerificationMeta _customSplitValueMeta = const VerificationMeta(
    'customSplitValue',
  );
  @override
  late final GeneratedColumn<int> customSplitValue = GeneratedColumn<int>(
    'custom_split_value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isActiveMeta = const VerificationMeta(
    'isActive',
  );
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
    'is_active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_active" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _billingPeriodValueMeta =
      const VerificationMeta('billingPeriodValue');
  @override
  late final GeneratedColumn<int> billingPeriodValue = GeneratedColumn<int>(
    'billing_period_value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _billingPeriodUnitMeta = const VerificationMeta(
    'billingPeriodUnit',
  );
  @override
  late final GeneratedColumn<String> billingPeriodUnit =
      GeneratedColumn<String>(
        'billing_period_unit',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('MONTH'),
      );
  static const VerificationMeta _isRecurringMeta = const VerificationMeta(
    'isRecurring',
  );
  @override
  late final GeneratedColumn<bool> isRecurring = GeneratedColumn<bool>(
    'is_recurring',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_recurring" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _isHiddenMeta = const VerificationMeta(
    'isHidden',
  );
  @override
  late final GeneratedColumn<bool> isHidden = GeneratedColumn<bool>(
    'is_hidden',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_hidden" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isCompletedMeta = const VerificationMeta(
    'isCompleted',
  );
  @override
  late final GeneratedColumn<bool> isCompleted = GeneratedColumn<bool>(
    'is_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    icon,
    behaviorType,
    targetAmount,
    allocatedAmount,
    allocationRule,
    customSplitValue,
    isActive,
    billingPeriodValue,
    billingPeriodUnit,
    isRecurring,
    isHidden,
    isCompleted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pockets';
  @override
  VerificationContext validateIntegrity(
    Insertable<Pocket> instance, {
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
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    } else if (isInserting) {
      context.missing(_iconMeta);
    }
    if (data.containsKey('behavior_type')) {
      context.handle(
        _behaviorTypeMeta,
        behaviorType.isAcceptableOrUnknown(
          data['behavior_type']!,
          _behaviorTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_behaviorTypeMeta);
    }
    if (data.containsKey('target_amount')) {
      context.handle(
        _targetAmountMeta,
        targetAmount.isAcceptableOrUnknown(
          data['target_amount']!,
          _targetAmountMeta,
        ),
      );
    }
    if (data.containsKey('allocated_amount')) {
      context.handle(
        _allocatedAmountMeta,
        allocatedAmount.isAcceptableOrUnknown(
          data['allocated_amount']!,
          _allocatedAmountMeta,
        ),
      );
    }
    if (data.containsKey('allocation_rule')) {
      context.handle(
        _allocationRuleMeta,
        allocationRule.isAcceptableOrUnknown(
          data['allocation_rule']!,
          _allocationRuleMeta,
        ),
      );
    }
    if (data.containsKey('custom_split_value')) {
      context.handle(
        _customSplitValueMeta,
        customSplitValue.isAcceptableOrUnknown(
          data['custom_split_value']!,
          _customSplitValueMeta,
        ),
      );
    }
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    if (data.containsKey('billing_period_value')) {
      context.handle(
        _billingPeriodValueMeta,
        billingPeriodValue.isAcceptableOrUnknown(
          data['billing_period_value']!,
          _billingPeriodValueMeta,
        ),
      );
    }
    if (data.containsKey('billing_period_unit')) {
      context.handle(
        _billingPeriodUnitMeta,
        billingPeriodUnit.isAcceptableOrUnknown(
          data['billing_period_unit']!,
          _billingPeriodUnitMeta,
        ),
      );
    }
    if (data.containsKey('is_recurring')) {
      context.handle(
        _isRecurringMeta,
        isRecurring.isAcceptableOrUnknown(
          data['is_recurring']!,
          _isRecurringMeta,
        ),
      );
    }
    if (data.containsKey('is_hidden')) {
      context.handle(
        _isHiddenMeta,
        isHidden.isAcceptableOrUnknown(data['is_hidden']!, _isHiddenMeta),
      );
    }
    if (data.containsKey('is_completed')) {
      context.handle(
        _isCompletedMeta,
        isCompleted.isAcceptableOrUnknown(
          data['is_completed']!,
          _isCompletedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Pocket map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Pocket(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      behaviorType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}behavior_type'],
      )!,
      targetAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_amount'],
      )!,
      allocatedAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}allocated_amount'],
      )!,
      allocationRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}allocation_rule'],
      )!,
      customSplitValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_split_value'],
      )!,
      isActive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_active'],
      )!,
      billingPeriodValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}billing_period_value'],
      )!,
      billingPeriodUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}billing_period_unit'],
      )!,
      isRecurring: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_recurring'],
      )!,
      isHidden: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_hidden'],
      )!,
      isCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_completed'],
      )!,
    );
  }

  @override
  $PocketsTable createAlias(String alias) {
    return $PocketsTable(attachedDatabase, alias);
  }
}

class Pocket extends DataClass implements Insertable<Pocket> {
  final String id;
  final String name;
  final String icon;
  final String behaviorType;
  final int targetAmount;
  final int allocatedAmount;
  final String allocationRule;
  final int customSplitValue;
  final bool isActive;
  final int billingPeriodValue;
  final String billingPeriodUnit;
  final bool isRecurring;
  final bool isHidden;
  final bool isCompleted;
  const Pocket({
    required this.id,
    required this.name,
    required this.icon,
    required this.behaviorType,
    required this.targetAmount,
    required this.allocatedAmount,
    required this.allocationRule,
    required this.customSplitValue,
    required this.isActive,
    required this.billingPeriodValue,
    required this.billingPeriodUnit,
    required this.isRecurring,
    required this.isHidden,
    required this.isCompleted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['icon'] = Variable<String>(icon);
    map['behavior_type'] = Variable<String>(behaviorType);
    map['target_amount'] = Variable<int>(targetAmount);
    map['allocated_amount'] = Variable<int>(allocatedAmount);
    map['allocation_rule'] = Variable<String>(allocationRule);
    map['custom_split_value'] = Variable<int>(customSplitValue);
    map['is_active'] = Variable<bool>(isActive);
    map['billing_period_value'] = Variable<int>(billingPeriodValue);
    map['billing_period_unit'] = Variable<String>(billingPeriodUnit);
    map['is_recurring'] = Variable<bool>(isRecurring);
    map['is_hidden'] = Variable<bool>(isHidden);
    map['is_completed'] = Variable<bool>(isCompleted);
    return map;
  }

  PocketsCompanion toCompanion(bool nullToAbsent) {
    return PocketsCompanion(
      id: Value(id),
      name: Value(name),
      icon: Value(icon),
      behaviorType: Value(behaviorType),
      targetAmount: Value(targetAmount),
      allocatedAmount: Value(allocatedAmount),
      allocationRule: Value(allocationRule),
      customSplitValue: Value(customSplitValue),
      isActive: Value(isActive),
      billingPeriodValue: Value(billingPeriodValue),
      billingPeriodUnit: Value(billingPeriodUnit),
      isRecurring: Value(isRecurring),
      isHidden: Value(isHidden),
      isCompleted: Value(isCompleted),
    );
  }

  factory Pocket.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Pocket(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      icon: serializer.fromJson<String>(json['icon']),
      behaviorType: serializer.fromJson<String>(json['behaviorType']),
      targetAmount: serializer.fromJson<int>(json['targetAmount']),
      allocatedAmount: serializer.fromJson<int>(json['allocatedAmount']),
      allocationRule: serializer.fromJson<String>(json['allocationRule']),
      customSplitValue: serializer.fromJson<int>(json['customSplitValue']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      billingPeriodValue: serializer.fromJson<int>(json['billingPeriodValue']),
      billingPeriodUnit: serializer.fromJson<String>(json['billingPeriodUnit']),
      isRecurring: serializer.fromJson<bool>(json['isRecurring']),
      isHidden: serializer.fromJson<bool>(json['isHidden']),
      isCompleted: serializer.fromJson<bool>(json['isCompleted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'icon': serializer.toJson<String>(icon),
      'behaviorType': serializer.toJson<String>(behaviorType),
      'targetAmount': serializer.toJson<int>(targetAmount),
      'allocatedAmount': serializer.toJson<int>(allocatedAmount),
      'allocationRule': serializer.toJson<String>(allocationRule),
      'customSplitValue': serializer.toJson<int>(customSplitValue),
      'isActive': serializer.toJson<bool>(isActive),
      'billingPeriodValue': serializer.toJson<int>(billingPeriodValue),
      'billingPeriodUnit': serializer.toJson<String>(billingPeriodUnit),
      'isRecurring': serializer.toJson<bool>(isRecurring),
      'isHidden': serializer.toJson<bool>(isHidden),
      'isCompleted': serializer.toJson<bool>(isCompleted),
    };
  }

  Pocket copyWith({
    String? id,
    String? name,
    String? icon,
    String? behaviorType,
    int? targetAmount,
    int? allocatedAmount,
    String? allocationRule,
    int? customSplitValue,
    bool? isActive,
    int? billingPeriodValue,
    String? billingPeriodUnit,
    bool? isRecurring,
    bool? isHidden,
    bool? isCompleted,
  }) => Pocket(
    id: id ?? this.id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    behaviorType: behaviorType ?? this.behaviorType,
    targetAmount: targetAmount ?? this.targetAmount,
    allocatedAmount: allocatedAmount ?? this.allocatedAmount,
    allocationRule: allocationRule ?? this.allocationRule,
    customSplitValue: customSplitValue ?? this.customSplitValue,
    isActive: isActive ?? this.isActive,
    billingPeriodValue: billingPeriodValue ?? this.billingPeriodValue,
    billingPeriodUnit: billingPeriodUnit ?? this.billingPeriodUnit,
    isRecurring: isRecurring ?? this.isRecurring,
    isHidden: isHidden ?? this.isHidden,
    isCompleted: isCompleted ?? this.isCompleted,
  );
  Pocket copyWithCompanion(PocketsCompanion data) {
    return Pocket(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      icon: data.icon.present ? data.icon.value : this.icon,
      behaviorType: data.behaviorType.present
          ? data.behaviorType.value
          : this.behaviorType,
      targetAmount: data.targetAmount.present
          ? data.targetAmount.value
          : this.targetAmount,
      allocatedAmount: data.allocatedAmount.present
          ? data.allocatedAmount.value
          : this.allocatedAmount,
      allocationRule: data.allocationRule.present
          ? data.allocationRule.value
          : this.allocationRule,
      customSplitValue: data.customSplitValue.present
          ? data.customSplitValue.value
          : this.customSplitValue,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      billingPeriodValue: data.billingPeriodValue.present
          ? data.billingPeriodValue.value
          : this.billingPeriodValue,
      billingPeriodUnit: data.billingPeriodUnit.present
          ? data.billingPeriodUnit.value
          : this.billingPeriodUnit,
      isRecurring: data.isRecurring.present
          ? data.isRecurring.value
          : this.isRecurring,
      isHidden: data.isHidden.present ? data.isHidden.value : this.isHidden,
      isCompleted: data.isCompleted.present
          ? data.isCompleted.value
          : this.isCompleted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Pocket(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('behaviorType: $behaviorType, ')
          ..write('targetAmount: $targetAmount, ')
          ..write('allocatedAmount: $allocatedAmount, ')
          ..write('allocationRule: $allocationRule, ')
          ..write('customSplitValue: $customSplitValue, ')
          ..write('isActive: $isActive, ')
          ..write('billingPeriodValue: $billingPeriodValue, ')
          ..write('billingPeriodUnit: $billingPeriodUnit, ')
          ..write('isRecurring: $isRecurring, ')
          ..write('isHidden: $isHidden, ')
          ..write('isCompleted: $isCompleted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    icon,
    behaviorType,
    targetAmount,
    allocatedAmount,
    allocationRule,
    customSplitValue,
    isActive,
    billingPeriodValue,
    billingPeriodUnit,
    isRecurring,
    isHidden,
    isCompleted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Pocket &&
          other.id == this.id &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.behaviorType == this.behaviorType &&
          other.targetAmount == this.targetAmount &&
          other.allocatedAmount == this.allocatedAmount &&
          other.allocationRule == this.allocationRule &&
          other.customSplitValue == this.customSplitValue &&
          other.isActive == this.isActive &&
          other.billingPeriodValue == this.billingPeriodValue &&
          other.billingPeriodUnit == this.billingPeriodUnit &&
          other.isRecurring == this.isRecurring &&
          other.isHidden == this.isHidden &&
          other.isCompleted == this.isCompleted);
}

class PocketsCompanion extends UpdateCompanion<Pocket> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> icon;
  final Value<String> behaviorType;
  final Value<int> targetAmount;
  final Value<int> allocatedAmount;
  final Value<String> allocationRule;
  final Value<int> customSplitValue;
  final Value<bool> isActive;
  final Value<int> billingPeriodValue;
  final Value<String> billingPeriodUnit;
  final Value<bool> isRecurring;
  final Value<bool> isHidden;
  final Value<bool> isCompleted;
  final Value<int> rowid;
  const PocketsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.behaviorType = const Value.absent(),
    this.targetAmount = const Value.absent(),
    this.allocatedAmount = const Value.absent(),
    this.allocationRule = const Value.absent(),
    this.customSplitValue = const Value.absent(),
    this.isActive = const Value.absent(),
    this.billingPeriodValue = const Value.absent(),
    this.billingPeriodUnit = const Value.absent(),
    this.isRecurring = const Value.absent(),
    this.isHidden = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PocketsCompanion.insert({
    required String id,
    required String name,
    required String icon,
    required String behaviorType,
    this.targetAmount = const Value.absent(),
    this.allocatedAmount = const Value.absent(),
    this.allocationRule = const Value.absent(),
    this.customSplitValue = const Value.absent(),
    this.isActive = const Value.absent(),
    this.billingPeriodValue = const Value.absent(),
    this.billingPeriodUnit = const Value.absent(),
    this.isRecurring = const Value.absent(),
    this.isHidden = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       icon = Value(icon),
       behaviorType = Value(behaviorType);
  static Insertable<Pocket> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<String>? behaviorType,
    Expression<int>? targetAmount,
    Expression<int>? allocatedAmount,
    Expression<String>? allocationRule,
    Expression<int>? customSplitValue,
    Expression<bool>? isActive,
    Expression<int>? billingPeriodValue,
    Expression<String>? billingPeriodUnit,
    Expression<bool>? isRecurring,
    Expression<bool>? isHidden,
    Expression<bool>? isCompleted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (behaviorType != null) 'behavior_type': behaviorType,
      if (targetAmount != null) 'target_amount': targetAmount,
      if (allocatedAmount != null) 'allocated_amount': allocatedAmount,
      if (allocationRule != null) 'allocation_rule': allocationRule,
      if (customSplitValue != null) 'custom_split_value': customSplitValue,
      if (isActive != null) 'is_active': isActive,
      if (billingPeriodValue != null)
        'billing_period_value': billingPeriodValue,
      if (billingPeriodUnit != null) 'billing_period_unit': billingPeriodUnit,
      if (isRecurring != null) 'is_recurring': isRecurring,
      if (isHidden != null) 'is_hidden': isHidden,
      if (isCompleted != null) 'is_completed': isCompleted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PocketsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? icon,
    Value<String>? behaviorType,
    Value<int>? targetAmount,
    Value<int>? allocatedAmount,
    Value<String>? allocationRule,
    Value<int>? customSplitValue,
    Value<bool>? isActive,
    Value<int>? billingPeriodValue,
    Value<String>? billingPeriodUnit,
    Value<bool>? isRecurring,
    Value<bool>? isHidden,
    Value<bool>? isCompleted,
    Value<int>? rowid,
  }) {
    return PocketsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      behaviorType: behaviorType ?? this.behaviorType,
      targetAmount: targetAmount ?? this.targetAmount,
      allocatedAmount: allocatedAmount ?? this.allocatedAmount,
      allocationRule: allocationRule ?? this.allocationRule,
      customSplitValue: customSplitValue ?? this.customSplitValue,
      isActive: isActive ?? this.isActive,
      billingPeriodValue: billingPeriodValue ?? this.billingPeriodValue,
      billingPeriodUnit: billingPeriodUnit ?? this.billingPeriodUnit,
      isRecurring: isRecurring ?? this.isRecurring,
      isHidden: isHidden ?? this.isHidden,
      isCompleted: isCompleted ?? this.isCompleted,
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
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (behaviorType.present) {
      map['behavior_type'] = Variable<String>(behaviorType.value);
    }
    if (targetAmount.present) {
      map['target_amount'] = Variable<int>(targetAmount.value);
    }
    if (allocatedAmount.present) {
      map['allocated_amount'] = Variable<int>(allocatedAmount.value);
    }
    if (allocationRule.present) {
      map['allocation_rule'] = Variable<String>(allocationRule.value);
    }
    if (customSplitValue.present) {
      map['custom_split_value'] = Variable<int>(customSplitValue.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (billingPeriodValue.present) {
      map['billing_period_value'] = Variable<int>(billingPeriodValue.value);
    }
    if (billingPeriodUnit.present) {
      map['billing_period_unit'] = Variable<String>(billingPeriodUnit.value);
    }
    if (isRecurring.present) {
      map['is_recurring'] = Variable<bool>(isRecurring.value);
    }
    if (isHidden.present) {
      map['is_hidden'] = Variable<bool>(isHidden.value);
    }
    if (isCompleted.present) {
      map['is_completed'] = Variable<bool>(isCompleted.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PocketsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('behaviorType: $behaviorType, ')
          ..write('targetAmount: $targetAmount, ')
          ..write('allocatedAmount: $allocatedAmount, ')
          ..write('allocationRule: $allocationRule, ')
          ..write('customSplitValue: $customSplitValue, ')
          ..write('isActive: $isActive, ')
          ..write('billingPeriodValue: $billingPeriodValue, ')
          ..write('billingPeriodUnit: $billingPeriodUnit, ')
          ..write('isRecurring: $isRecurring, ')
          ..write('isHidden: $isHidden, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, Category> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, type, icon];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<Category> instance, {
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
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    } else if (isInserting) {
      context.missing(_iconMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Category map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Category(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }
}

class Category extends DataClass implements Insertable<Category> {
  final String id;
  final String name;
  final String type;
  final String icon;
  const Category({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    map['icon'] = Variable<String>(icon);
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      icon: Value(icon),
    );
  }

  factory Category.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Category(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
      icon: serializer.fromJson<String>(json['icon']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
      'icon': serializer.toJson<String>(icon),
    };
  }

  Category copyWith({String? id, String? name, String? type, String? icon}) =>
      Category(
        id: id ?? this.id,
        name: name ?? this.name,
        type: type ?? this.type,
        icon: icon ?? this.icon,
      );
  Category copyWithCompanion(CategoriesCompanion data) {
    return Category(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      icon: data.icon.present ? data.icon.value : this.icon,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Category(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('icon: $icon')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, type, icon);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Category &&
          other.id == this.id &&
          other.name == this.name &&
          other.type == this.type &&
          other.icon == this.icon);
}

class CategoriesCompanion extends UpdateCompanion<Category> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> type;
  final Value<String> icon;
  final Value<int> rowid;
  const CategoriesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.icon = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesCompanion.insert({
    required String id,
    required String name,
    required String type,
    required String icon,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       type = Value(type),
       icon = Value(icon);
  static Insertable<Category> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? icon,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (icon != null) 'icon': icon,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? type,
    Value<String>? icon,
    Value<int>? rowid,
  }) {
    return CategoriesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      icon: icon ?? this.icon,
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
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('icon: $icon, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTable extends Transactions
    with TableInfo<$TransactionsTable, Transaction> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<int> amount = GeneratedColumn<int>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES accounts (id)',
    ),
  );
  static const VerificationMeta _destinationAccountIdMeta =
      const VerificationMeta('destinationAccountId');
  @override
  late final GeneratedColumn<String> destinationAccountId =
      GeneratedColumn<String>(
        'destination_account_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES accounts (id)',
        ),
      );
  static const VerificationMeta _pocketIdMeta = const VerificationMeta(
    'pocketId',
  );
  @override
  late final GeneratedColumn<String> pocketId = GeneratedColumn<String>(
    'pocket_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pockets (id)',
    ),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id)',
    ),
  );
  static const VerificationMeta _merchantOrNoteMeta = const VerificationMeta(
    'merchantOrNote',
  );
  @override
  late final GeneratedColumn<String> merchantOrNote = GeneratedColumn<String>(
    'merchant_or_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isPrimaryIncomeMeta = const VerificationMeta(
    'isPrimaryIncome',
  );
  @override
  late final GeneratedColumn<bool> isPrimaryIncome = GeneratedColumn<bool>(
    'is_primary_income',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_primary_income" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    type,
    amount,
    accountId,
    destinationAccountId,
    pocketId,
    categoryId,
    merchantOrNote,
    note,
    location,
    isPrimaryIncome,
    timestamp,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Transaction> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('destination_account_id')) {
      context.handle(
        _destinationAccountIdMeta,
        destinationAccountId.isAcceptableOrUnknown(
          data['destination_account_id']!,
          _destinationAccountIdMeta,
        ),
      );
    }
    if (data.containsKey('pocket_id')) {
      context.handle(
        _pocketIdMeta,
        pocketId.isAcceptableOrUnknown(data['pocket_id']!, _pocketIdMeta),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('merchant_or_note')) {
      context.handle(
        _merchantOrNoteMeta,
        merchantOrNote.isAcceptableOrUnknown(
          data['merchant_or_note']!,
          _merchantOrNoteMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    }
    if (data.containsKey('is_primary_income')) {
      context.handle(
        _isPrimaryIncomeMeta,
        isPrimaryIncome.isAcceptableOrUnknown(
          data['is_primary_income']!,
          _isPrimaryIncomeMeta,
        ),
      );
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Transaction map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Transaction(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      destinationAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}destination_account_id'],
      ),
      pocketId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pocket_id'],
      ),
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      merchantOrNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}merchant_or_note'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      ),
      isPrimaryIncome: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_primary_income'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
    );
  }

  @override
  $TransactionsTable createAlias(String alias) {
    return $TransactionsTable(attachedDatabase, alias);
  }
}

class Transaction extends DataClass implements Insertable<Transaction> {
  final String id;
  final String type;
  final int amount;
  final String accountId;
  final String? destinationAccountId;
  final String? pocketId;
  final String categoryId;
  final String? merchantOrNote;
  final String? note;
  final String? location;
  final bool isPrimaryIncome;
  final int timestamp;
  const Transaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    this.destinationAccountId,
    this.pocketId,
    required this.categoryId,
    this.merchantOrNote,
    this.note,
    this.location,
    required this.isPrimaryIncome,
    required this.timestamp,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['type'] = Variable<String>(type);
    map['amount'] = Variable<int>(amount);
    map['account_id'] = Variable<String>(accountId);
    if (!nullToAbsent || destinationAccountId != null) {
      map['destination_account_id'] = Variable<String>(destinationAccountId);
    }
    if (!nullToAbsent || pocketId != null) {
      map['pocket_id'] = Variable<String>(pocketId);
    }
    map['category_id'] = Variable<String>(categoryId);
    if (!nullToAbsent || merchantOrNote != null) {
      map['merchant_or_note'] = Variable<String>(merchantOrNote);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || location != null) {
      map['location'] = Variable<String>(location);
    }
    map['is_primary_income'] = Variable<bool>(isPrimaryIncome);
    map['timestamp'] = Variable<int>(timestamp);
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      id: Value(id),
      type: Value(type),
      amount: Value(amount),
      accountId: Value(accountId),
      destinationAccountId: destinationAccountId == null && nullToAbsent
          ? const Value.absent()
          : Value(destinationAccountId),
      pocketId: pocketId == null && nullToAbsent
          ? const Value.absent()
          : Value(pocketId),
      categoryId: Value(categoryId),
      merchantOrNote: merchantOrNote == null && nullToAbsent
          ? const Value.absent()
          : Value(merchantOrNote),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      location: location == null && nullToAbsent
          ? const Value.absent()
          : Value(location),
      isPrimaryIncome: Value(isPrimaryIncome),
      timestamp: Value(timestamp),
    );
  }

  factory Transaction.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Transaction(
      id: serializer.fromJson<String>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      amount: serializer.fromJson<int>(json['amount']),
      accountId: serializer.fromJson<String>(json['accountId']),
      destinationAccountId: serializer.fromJson<String?>(
        json['destinationAccountId'],
      ),
      pocketId: serializer.fromJson<String?>(json['pocketId']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      merchantOrNote: serializer.fromJson<String?>(json['merchantOrNote']),
      note: serializer.fromJson<String?>(json['note']),
      location: serializer.fromJson<String?>(json['location']),
      isPrimaryIncome: serializer.fromJson<bool>(json['isPrimaryIncome']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'type': serializer.toJson<String>(type),
      'amount': serializer.toJson<int>(amount),
      'accountId': serializer.toJson<String>(accountId),
      'destinationAccountId': serializer.toJson<String?>(destinationAccountId),
      'pocketId': serializer.toJson<String?>(pocketId),
      'categoryId': serializer.toJson<String>(categoryId),
      'merchantOrNote': serializer.toJson<String?>(merchantOrNote),
      'note': serializer.toJson<String?>(note),
      'location': serializer.toJson<String?>(location),
      'isPrimaryIncome': serializer.toJson<bool>(isPrimaryIncome),
      'timestamp': serializer.toJson<int>(timestamp),
    };
  }

  Transaction copyWith({
    String? id,
    String? type,
    int? amount,
    String? accountId,
    Value<String?> destinationAccountId = const Value.absent(),
    Value<String?> pocketId = const Value.absent(),
    String? categoryId,
    Value<String?> merchantOrNote = const Value.absent(),
    Value<String?> note = const Value.absent(),
    Value<String?> location = const Value.absent(),
    bool? isPrimaryIncome,
    int? timestamp,
  }) => Transaction(
    id: id ?? this.id,
    type: type ?? this.type,
    amount: amount ?? this.amount,
    accountId: accountId ?? this.accountId,
    destinationAccountId: destinationAccountId.present
        ? destinationAccountId.value
        : this.destinationAccountId,
    pocketId: pocketId.present ? pocketId.value : this.pocketId,
    categoryId: categoryId ?? this.categoryId,
    merchantOrNote: merchantOrNote.present
        ? merchantOrNote.value
        : this.merchantOrNote,
    note: note.present ? note.value : this.note,
    location: location.present ? location.value : this.location,
    isPrimaryIncome: isPrimaryIncome ?? this.isPrimaryIncome,
    timestamp: timestamp ?? this.timestamp,
  );
  Transaction copyWithCompanion(TransactionsCompanion data) {
    return Transaction(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      amount: data.amount.present ? data.amount.value : this.amount,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      destinationAccountId: data.destinationAccountId.present
          ? data.destinationAccountId.value
          : this.destinationAccountId,
      pocketId: data.pocketId.present ? data.pocketId.value : this.pocketId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      merchantOrNote: data.merchantOrNote.present
          ? data.merchantOrNote.value
          : this.merchantOrNote,
      note: data.note.present ? data.note.value : this.note,
      location: data.location.present ? data.location.value : this.location,
      isPrimaryIncome: data.isPrimaryIncome.present
          ? data.isPrimaryIncome.value
          : this.isPrimaryIncome,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Transaction(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('amount: $amount, ')
          ..write('accountId: $accountId, ')
          ..write('destinationAccountId: $destinationAccountId, ')
          ..write('pocketId: $pocketId, ')
          ..write('categoryId: $categoryId, ')
          ..write('merchantOrNote: $merchantOrNote, ')
          ..write('note: $note, ')
          ..write('location: $location, ')
          ..write('isPrimaryIncome: $isPrimaryIncome, ')
          ..write('timestamp: $timestamp')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    type,
    amount,
    accountId,
    destinationAccountId,
    pocketId,
    categoryId,
    merchantOrNote,
    note,
    location,
    isPrimaryIncome,
    timestamp,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Transaction &&
          other.id == this.id &&
          other.type == this.type &&
          other.amount == this.amount &&
          other.accountId == this.accountId &&
          other.destinationAccountId == this.destinationAccountId &&
          other.pocketId == this.pocketId &&
          other.categoryId == this.categoryId &&
          other.merchantOrNote == this.merchantOrNote &&
          other.note == this.note &&
          other.location == this.location &&
          other.isPrimaryIncome == this.isPrimaryIncome &&
          other.timestamp == this.timestamp);
}

class TransactionsCompanion extends UpdateCompanion<Transaction> {
  final Value<String> id;
  final Value<String> type;
  final Value<int> amount;
  final Value<String> accountId;
  final Value<String?> destinationAccountId;
  final Value<String?> pocketId;
  final Value<String> categoryId;
  final Value<String?> merchantOrNote;
  final Value<String?> note;
  final Value<String?> location;
  final Value<bool> isPrimaryIncome;
  final Value<int> timestamp;
  final Value<int> rowid;
  const TransactionsCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.amount = const Value.absent(),
    this.accountId = const Value.absent(),
    this.destinationAccountId = const Value.absent(),
    this.pocketId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.merchantOrNote = const Value.absent(),
    this.note = const Value.absent(),
    this.location = const Value.absent(),
    this.isPrimaryIncome = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsCompanion.insert({
    required String id,
    required String type,
    required int amount,
    required String accountId,
    this.destinationAccountId = const Value.absent(),
    this.pocketId = const Value.absent(),
    required String categoryId,
    this.merchantOrNote = const Value.absent(),
    this.note = const Value.absent(),
    this.location = const Value.absent(),
    this.isPrimaryIncome = const Value.absent(),
    required int timestamp,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       type = Value(type),
       amount = Value(amount),
       accountId = Value(accountId),
       categoryId = Value(categoryId),
       timestamp = Value(timestamp);
  static Insertable<Transaction> custom({
    Expression<String>? id,
    Expression<String>? type,
    Expression<int>? amount,
    Expression<String>? accountId,
    Expression<String>? destinationAccountId,
    Expression<String>? pocketId,
    Expression<String>? categoryId,
    Expression<String>? merchantOrNote,
    Expression<String>? note,
    Expression<String>? location,
    Expression<bool>? isPrimaryIncome,
    Expression<int>? timestamp,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (amount != null) 'amount': amount,
      if (accountId != null) 'account_id': accountId,
      if (destinationAccountId != null)
        'destination_account_id': destinationAccountId,
      if (pocketId != null) 'pocket_id': pocketId,
      if (categoryId != null) 'category_id': categoryId,
      if (merchantOrNote != null) 'merchant_or_note': merchantOrNote,
      if (note != null) 'note': note,
      if (location != null) 'location': location,
      if (isPrimaryIncome != null) 'is_primary_income': isPrimaryIncome,
      if (timestamp != null) 'timestamp': timestamp,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsCompanion copyWith({
    Value<String>? id,
    Value<String>? type,
    Value<int>? amount,
    Value<String>? accountId,
    Value<String?>? destinationAccountId,
    Value<String?>? pocketId,
    Value<String>? categoryId,
    Value<String?>? merchantOrNote,
    Value<String?>? note,
    Value<String?>? location,
    Value<bool>? isPrimaryIncome,
    Value<int>? timestamp,
    Value<int>? rowid,
  }) {
    return TransactionsCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      accountId: accountId ?? this.accountId,
      destinationAccountId: destinationAccountId ?? this.destinationAccountId,
      pocketId: pocketId ?? this.pocketId,
      categoryId: categoryId ?? this.categoryId,
      merchantOrNote: merchantOrNote ?? this.merchantOrNote,
      note: note ?? this.note,
      location: location ?? this.location,
      isPrimaryIncome: isPrimaryIncome ?? this.isPrimaryIncome,
      timestamp: timestamp ?? this.timestamp,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (amount.present) {
      map['amount'] = Variable<int>(amount.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (destinationAccountId.present) {
      map['destination_account_id'] = Variable<String>(
        destinationAccountId.value,
      );
    }
    if (pocketId.present) {
      map['pocket_id'] = Variable<String>(pocketId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (merchantOrNote.present) {
      map['merchant_or_note'] = Variable<String>(merchantOrNote.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (isPrimaryIncome.present) {
      map['is_primary_income'] = Variable<bool>(isPrimaryIncome.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('amount: $amount, ')
          ..write('accountId: $accountId, ')
          ..write('destinationAccountId: $destinationAccountId, ')
          ..write('pocketId: $pocketId, ')
          ..write('categoryId: $categoryId, ')
          ..write('merchantOrNote: $merchantOrNote, ')
          ..write('note: $note, ')
          ..write('location: $location, ')
          ..write('isPrimaryIncome: $isPrimaryIncome, ')
          ..write('timestamp: $timestamp, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReceivableParticipantsTable extends ReceivableParticipants
    with TableInfo<$ReceivableParticipantsTable, ReceivableParticipant> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReceivableParticipantsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pocketIdMeta = const VerificationMeta(
    'pocketId',
  );
  @override
  late final GeneratedColumn<String> pocketId = GeneratedColumn<String>(
    'pocket_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pockets (id)',
    ),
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
  static const VerificationMeta _shareAmountMeta = const VerificationMeta(
    'shareAmount',
  );
  @override
  late final GeneratedColumn<int> shareAmount = GeneratedColumn<int>(
    'share_amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paidAmountMeta = const VerificationMeta(
    'paidAmount',
  );
  @override
  late final GeneratedColumn<int> paidAmount = GeneratedColumn<int>(
    'paid_amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isMeMeta = const VerificationMeta('isMe');
  @override
  late final GeneratedColumn<bool> isMe = GeneratedColumn<bool>(
    'is_me',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_me" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _itemSummaryMeta = const VerificationMeta(
    'itemSummary',
  );
  @override
  late final GeneratedColumn<String> itemSummary = GeneratedColumn<String>(
    'item_summary',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pocketId,
    name,
    shareAmount,
    paidAmount,
    isMe,
    itemSummary,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'receivable_participants';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReceivableParticipant> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('pocket_id')) {
      context.handle(
        _pocketIdMeta,
        pocketId.isAcceptableOrUnknown(data['pocket_id']!, _pocketIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pocketIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('share_amount')) {
      context.handle(
        _shareAmountMeta,
        shareAmount.isAcceptableOrUnknown(
          data['share_amount']!,
          _shareAmountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_shareAmountMeta);
    }
    if (data.containsKey('paid_amount')) {
      context.handle(
        _paidAmountMeta,
        paidAmount.isAcceptableOrUnknown(data['paid_amount']!, _paidAmountMeta),
      );
    }
    if (data.containsKey('is_me')) {
      context.handle(
        _isMeMeta,
        isMe.isAcceptableOrUnknown(data['is_me']!, _isMeMeta),
      );
    }
    if (data.containsKey('item_summary')) {
      context.handle(
        _itemSummaryMeta,
        itemSummary.isAcceptableOrUnknown(
          data['item_summary']!,
          _itemSummaryMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReceivableParticipant map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReceivableParticipant(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      pocketId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pocket_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      shareAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}share_amount'],
      )!,
      paidAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paid_amount'],
      )!,
      isMe: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_me'],
      )!,
      itemSummary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_summary'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ReceivableParticipantsTable createAlias(String alias) {
    return $ReceivableParticipantsTable(attachedDatabase, alias);
  }
}

class ReceivableParticipant extends DataClass
    implements Insertable<ReceivableParticipant> {
  final String id;
  final String pocketId;
  final String name;
  final int shareAmount;
  final int paidAmount;
  final bool isMe;
  final String? itemSummary;
  final int createdAt;
  const ReceivableParticipant({
    required this.id,
    required this.pocketId,
    required this.name,
    required this.shareAmount,
    required this.paidAmount,
    required this.isMe,
    this.itemSummary,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['pocket_id'] = Variable<String>(pocketId);
    map['name'] = Variable<String>(name);
    map['share_amount'] = Variable<int>(shareAmount);
    map['paid_amount'] = Variable<int>(paidAmount);
    map['is_me'] = Variable<bool>(isMe);
    if (!nullToAbsent || itemSummary != null) {
      map['item_summary'] = Variable<String>(itemSummary);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  ReceivableParticipantsCompanion toCompanion(bool nullToAbsent) {
    return ReceivableParticipantsCompanion(
      id: Value(id),
      pocketId: Value(pocketId),
      name: Value(name),
      shareAmount: Value(shareAmount),
      paidAmount: Value(paidAmount),
      isMe: Value(isMe),
      itemSummary: itemSummary == null && nullToAbsent
          ? const Value.absent()
          : Value(itemSummary),
      createdAt: Value(createdAt),
    );
  }

  factory ReceivableParticipant.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReceivableParticipant(
      id: serializer.fromJson<String>(json['id']),
      pocketId: serializer.fromJson<String>(json['pocketId']),
      name: serializer.fromJson<String>(json['name']),
      shareAmount: serializer.fromJson<int>(json['shareAmount']),
      paidAmount: serializer.fromJson<int>(json['paidAmount']),
      isMe: serializer.fromJson<bool>(json['isMe']),
      itemSummary: serializer.fromJson<String?>(json['itemSummary']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'pocketId': serializer.toJson<String>(pocketId),
      'name': serializer.toJson<String>(name),
      'shareAmount': serializer.toJson<int>(shareAmount),
      'paidAmount': serializer.toJson<int>(paidAmount),
      'isMe': serializer.toJson<bool>(isMe),
      'itemSummary': serializer.toJson<String?>(itemSummary),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  ReceivableParticipant copyWith({
    String? id,
    String? pocketId,
    String? name,
    int? shareAmount,
    int? paidAmount,
    bool? isMe,
    Value<String?> itemSummary = const Value.absent(),
    int? createdAt,
  }) => ReceivableParticipant(
    id: id ?? this.id,
    pocketId: pocketId ?? this.pocketId,
    name: name ?? this.name,
    shareAmount: shareAmount ?? this.shareAmount,
    paidAmount: paidAmount ?? this.paidAmount,
    isMe: isMe ?? this.isMe,
    itemSummary: itemSummary.present ? itemSummary.value : this.itemSummary,
    createdAt: createdAt ?? this.createdAt,
  );
  ReceivableParticipant copyWithCompanion(
    ReceivableParticipantsCompanion data,
  ) {
    return ReceivableParticipant(
      id: data.id.present ? data.id.value : this.id,
      pocketId: data.pocketId.present ? data.pocketId.value : this.pocketId,
      name: data.name.present ? data.name.value : this.name,
      shareAmount: data.shareAmount.present
          ? data.shareAmount.value
          : this.shareAmount,
      paidAmount: data.paidAmount.present
          ? data.paidAmount.value
          : this.paidAmount,
      isMe: data.isMe.present ? data.isMe.value : this.isMe,
      itemSummary: data.itemSummary.present
          ? data.itemSummary.value
          : this.itemSummary,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReceivableParticipant(')
          ..write('id: $id, ')
          ..write('pocketId: $pocketId, ')
          ..write('name: $name, ')
          ..write('shareAmount: $shareAmount, ')
          ..write('paidAmount: $paidAmount, ')
          ..write('isMe: $isMe, ')
          ..write('itemSummary: $itemSummary, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    pocketId,
    name,
    shareAmount,
    paidAmount,
    isMe,
    itemSummary,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReceivableParticipant &&
          other.id == this.id &&
          other.pocketId == this.pocketId &&
          other.name == this.name &&
          other.shareAmount == this.shareAmount &&
          other.paidAmount == this.paidAmount &&
          other.isMe == this.isMe &&
          other.itemSummary == this.itemSummary &&
          other.createdAt == this.createdAt);
}

class ReceivableParticipantsCompanion
    extends UpdateCompanion<ReceivableParticipant> {
  final Value<String> id;
  final Value<String> pocketId;
  final Value<String> name;
  final Value<int> shareAmount;
  final Value<int> paidAmount;
  final Value<bool> isMe;
  final Value<String?> itemSummary;
  final Value<int> createdAt;
  final Value<int> rowid;
  const ReceivableParticipantsCompanion({
    this.id = const Value.absent(),
    this.pocketId = const Value.absent(),
    this.name = const Value.absent(),
    this.shareAmount = const Value.absent(),
    this.paidAmount = const Value.absent(),
    this.isMe = const Value.absent(),
    this.itemSummary = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReceivableParticipantsCompanion.insert({
    required String id,
    required String pocketId,
    required String name,
    required int shareAmount,
    this.paidAmount = const Value.absent(),
    this.isMe = const Value.absent(),
    this.itemSummary = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       pocketId = Value(pocketId),
       name = Value(name),
       shareAmount = Value(shareAmount),
       createdAt = Value(createdAt);
  static Insertable<ReceivableParticipant> custom({
    Expression<String>? id,
    Expression<String>? pocketId,
    Expression<String>? name,
    Expression<int>? shareAmount,
    Expression<int>? paidAmount,
    Expression<bool>? isMe,
    Expression<String>? itemSummary,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pocketId != null) 'pocket_id': pocketId,
      if (name != null) 'name': name,
      if (shareAmount != null) 'share_amount': shareAmount,
      if (paidAmount != null) 'paid_amount': paidAmount,
      if (isMe != null) 'is_me': isMe,
      if (itemSummary != null) 'item_summary': itemSummary,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReceivableParticipantsCompanion copyWith({
    Value<String>? id,
    Value<String>? pocketId,
    Value<String>? name,
    Value<int>? shareAmount,
    Value<int>? paidAmount,
    Value<bool>? isMe,
    Value<String?>? itemSummary,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return ReceivableParticipantsCompanion(
      id: id ?? this.id,
      pocketId: pocketId ?? this.pocketId,
      name: name ?? this.name,
      shareAmount: shareAmount ?? this.shareAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      isMe: isMe ?? this.isMe,
      itemSummary: itemSummary ?? this.itemSummary,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (pocketId.present) {
      map['pocket_id'] = Variable<String>(pocketId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (shareAmount.present) {
      map['share_amount'] = Variable<int>(shareAmount.value);
    }
    if (paidAmount.present) {
      map['paid_amount'] = Variable<int>(paidAmount.value);
    }
    if (isMe.present) {
      map['is_me'] = Variable<bool>(isMe.value);
    }
    if (itemSummary.present) {
      map['item_summary'] = Variable<String>(itemSummary.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReceivableParticipantsCompanion(')
          ..write('id: $id, ')
          ..write('pocketId: $pocketId, ')
          ..write('name: $name, ')
          ..write('shareAmount: $shareAmount, ')
          ..write('paidAmount: $paidAmount, ')
          ..write('isMe: $isMe, ')
          ..write('itemSummary: $itemSummary, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PocketItemsTable extends PocketItems
    with TableInfo<$PocketItemsTable, PocketItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PocketItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pocketIdMeta = const VerificationMeta(
    'pocketId',
  );
  @override
  late final GeneratedColumn<String> pocketId = GeneratedColumn<String>(
    'pocket_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pockets (id)',
    ),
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
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<int> amount = GeneratedColumn<int>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lifespanValueMeta = const VerificationMeta(
    'lifespanValue',
  );
  @override
  late final GeneratedColumn<int> lifespanValue = GeneratedColumn<int>(
    'lifespan_value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _lifespanUnitMeta = const VerificationMeta(
    'lifespanUnit',
  );
  @override
  late final GeneratedColumn<String> lifespanUnit = GeneratedColumn<String>(
    'lifespan_unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('MONTH'),
  );
  static const VerificationMeta _lastRestockedAtMeta = const VerificationMeta(
    'lastRestockedAt',
  );
  @override
  late final GeneratedColumn<int> lastRestockedAt = GeneratedColumn<int>(
    'last_restocked_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nextDueAtMeta = const VerificationMeta(
    'nextDueAt',
  );
  @override
  late final GeneratedColumn<int> nextDueAt = GeneratedColumn<int>(
    'next_due_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDueBilledMeta = const VerificationMeta(
    'isDueBilled',
  );
  @override
  late final GeneratedColumn<bool> isDueBilled = GeneratedColumn<bool>(
    'is_due_billed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_due_billed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pocketId,
    name,
    amount,
    lifespanValue,
    lifespanUnit,
    lastRestockedAt,
    nextDueAt,
    isDueBilled,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pocket_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<PocketItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('pocket_id')) {
      context.handle(
        _pocketIdMeta,
        pocketId.isAcceptableOrUnknown(data['pocket_id']!, _pocketIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pocketIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    }
    if (data.containsKey('lifespan_value')) {
      context.handle(
        _lifespanValueMeta,
        lifespanValue.isAcceptableOrUnknown(
          data['lifespan_value']!,
          _lifespanValueMeta,
        ),
      );
    }
    if (data.containsKey('lifespan_unit')) {
      context.handle(
        _lifespanUnitMeta,
        lifespanUnit.isAcceptableOrUnknown(
          data['lifespan_unit']!,
          _lifespanUnitMeta,
        ),
      );
    }
    if (data.containsKey('last_restocked_at')) {
      context.handle(
        _lastRestockedAtMeta,
        lastRestockedAt.isAcceptableOrUnknown(
          data['last_restocked_at']!,
          _lastRestockedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastRestockedAtMeta);
    }
    if (data.containsKey('next_due_at')) {
      context.handle(
        _nextDueAtMeta,
        nextDueAt.isAcceptableOrUnknown(data['next_due_at']!, _nextDueAtMeta),
      );
    } else if (isInserting) {
      context.missing(_nextDueAtMeta);
    }
    if (data.containsKey('is_due_billed')) {
      context.handle(
        _isDueBilledMeta,
        isDueBilled.isAcceptableOrUnknown(
          data['is_due_billed']!,
          _isDueBilledMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PocketItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PocketItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      pocketId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pocket_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount'],
      )!,
      lifespanValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lifespan_value'],
      )!,
      lifespanUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lifespan_unit'],
      )!,
      lastRestockedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_restocked_at'],
      )!,
      nextDueAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_due_at'],
      )!,
      isDueBilled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_due_billed'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PocketItemsTable createAlias(String alias) {
    return $PocketItemsTable(attachedDatabase, alias);
  }
}

class PocketItem extends DataClass implements Insertable<PocketItem> {
  final String id;
  final String pocketId;
  final String name;
  final int amount;
  final int lifespanValue;
  final String lifespanUnit;
  final int lastRestockedAt;
  final int nextDueAt;
  final bool isDueBilled;
  final int createdAt;
  const PocketItem({
    required this.id,
    required this.pocketId,
    required this.name,
    required this.amount,
    required this.lifespanValue,
    required this.lifespanUnit,
    required this.lastRestockedAt,
    required this.nextDueAt,
    required this.isDueBilled,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['pocket_id'] = Variable<String>(pocketId);
    map['name'] = Variable<String>(name);
    map['amount'] = Variable<int>(amount);
    map['lifespan_value'] = Variable<int>(lifespanValue);
    map['lifespan_unit'] = Variable<String>(lifespanUnit);
    map['last_restocked_at'] = Variable<int>(lastRestockedAt);
    map['next_due_at'] = Variable<int>(nextDueAt);
    map['is_due_billed'] = Variable<bool>(isDueBilled);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  PocketItemsCompanion toCompanion(bool nullToAbsent) {
    return PocketItemsCompanion(
      id: Value(id),
      pocketId: Value(pocketId),
      name: Value(name),
      amount: Value(amount),
      lifespanValue: Value(lifespanValue),
      lifespanUnit: Value(lifespanUnit),
      lastRestockedAt: Value(lastRestockedAt),
      nextDueAt: Value(nextDueAt),
      isDueBilled: Value(isDueBilled),
      createdAt: Value(createdAt),
    );
  }

  factory PocketItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PocketItem(
      id: serializer.fromJson<String>(json['id']),
      pocketId: serializer.fromJson<String>(json['pocketId']),
      name: serializer.fromJson<String>(json['name']),
      amount: serializer.fromJson<int>(json['amount']),
      lifespanValue: serializer.fromJson<int>(json['lifespanValue']),
      lifespanUnit: serializer.fromJson<String>(json['lifespanUnit']),
      lastRestockedAt: serializer.fromJson<int>(json['lastRestockedAt']),
      nextDueAt: serializer.fromJson<int>(json['nextDueAt']),
      isDueBilled: serializer.fromJson<bool>(json['isDueBilled']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'pocketId': serializer.toJson<String>(pocketId),
      'name': serializer.toJson<String>(name),
      'amount': serializer.toJson<int>(amount),
      'lifespanValue': serializer.toJson<int>(lifespanValue),
      'lifespanUnit': serializer.toJson<String>(lifespanUnit),
      'lastRestockedAt': serializer.toJson<int>(lastRestockedAt),
      'nextDueAt': serializer.toJson<int>(nextDueAt),
      'isDueBilled': serializer.toJson<bool>(isDueBilled),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  PocketItem copyWith({
    String? id,
    String? pocketId,
    String? name,
    int? amount,
    int? lifespanValue,
    String? lifespanUnit,
    int? lastRestockedAt,
    int? nextDueAt,
    bool? isDueBilled,
    int? createdAt,
  }) => PocketItem(
    id: id ?? this.id,
    pocketId: pocketId ?? this.pocketId,
    name: name ?? this.name,
    amount: amount ?? this.amount,
    lifespanValue: lifespanValue ?? this.lifespanValue,
    lifespanUnit: lifespanUnit ?? this.lifespanUnit,
    lastRestockedAt: lastRestockedAt ?? this.lastRestockedAt,
    nextDueAt: nextDueAt ?? this.nextDueAt,
    isDueBilled: isDueBilled ?? this.isDueBilled,
    createdAt: createdAt ?? this.createdAt,
  );
  PocketItem copyWithCompanion(PocketItemsCompanion data) {
    return PocketItem(
      id: data.id.present ? data.id.value : this.id,
      pocketId: data.pocketId.present ? data.pocketId.value : this.pocketId,
      name: data.name.present ? data.name.value : this.name,
      amount: data.amount.present ? data.amount.value : this.amount,
      lifespanValue: data.lifespanValue.present
          ? data.lifespanValue.value
          : this.lifespanValue,
      lifespanUnit: data.lifespanUnit.present
          ? data.lifespanUnit.value
          : this.lifespanUnit,
      lastRestockedAt: data.lastRestockedAt.present
          ? data.lastRestockedAt.value
          : this.lastRestockedAt,
      nextDueAt: data.nextDueAt.present ? data.nextDueAt.value : this.nextDueAt,
      isDueBilled: data.isDueBilled.present
          ? data.isDueBilled.value
          : this.isDueBilled,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PocketItem(')
          ..write('id: $id, ')
          ..write('pocketId: $pocketId, ')
          ..write('name: $name, ')
          ..write('amount: $amount, ')
          ..write('lifespanValue: $lifespanValue, ')
          ..write('lifespanUnit: $lifespanUnit, ')
          ..write('lastRestockedAt: $lastRestockedAt, ')
          ..write('nextDueAt: $nextDueAt, ')
          ..write('isDueBilled: $isDueBilled, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    pocketId,
    name,
    amount,
    lifespanValue,
    lifespanUnit,
    lastRestockedAt,
    nextDueAt,
    isDueBilled,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PocketItem &&
          other.id == this.id &&
          other.pocketId == this.pocketId &&
          other.name == this.name &&
          other.amount == this.amount &&
          other.lifespanValue == this.lifespanValue &&
          other.lifespanUnit == this.lifespanUnit &&
          other.lastRestockedAt == this.lastRestockedAt &&
          other.nextDueAt == this.nextDueAt &&
          other.isDueBilled == this.isDueBilled &&
          other.createdAt == this.createdAt);
}

class PocketItemsCompanion extends UpdateCompanion<PocketItem> {
  final Value<String> id;
  final Value<String> pocketId;
  final Value<String> name;
  final Value<int> amount;
  final Value<int> lifespanValue;
  final Value<String> lifespanUnit;
  final Value<int> lastRestockedAt;
  final Value<int> nextDueAt;
  final Value<bool> isDueBilled;
  final Value<int> createdAt;
  final Value<int> rowid;
  const PocketItemsCompanion({
    this.id = const Value.absent(),
    this.pocketId = const Value.absent(),
    this.name = const Value.absent(),
    this.amount = const Value.absent(),
    this.lifespanValue = const Value.absent(),
    this.lifespanUnit = const Value.absent(),
    this.lastRestockedAt = const Value.absent(),
    this.nextDueAt = const Value.absent(),
    this.isDueBilled = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PocketItemsCompanion.insert({
    required String id,
    required String pocketId,
    required String name,
    this.amount = const Value.absent(),
    this.lifespanValue = const Value.absent(),
    this.lifespanUnit = const Value.absent(),
    required int lastRestockedAt,
    required int nextDueAt,
    this.isDueBilled = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       pocketId = Value(pocketId),
       name = Value(name),
       lastRestockedAt = Value(lastRestockedAt),
       nextDueAt = Value(nextDueAt),
       createdAt = Value(createdAt);
  static Insertable<PocketItem> custom({
    Expression<String>? id,
    Expression<String>? pocketId,
    Expression<String>? name,
    Expression<int>? amount,
    Expression<int>? lifespanValue,
    Expression<String>? lifespanUnit,
    Expression<int>? lastRestockedAt,
    Expression<int>? nextDueAt,
    Expression<bool>? isDueBilled,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pocketId != null) 'pocket_id': pocketId,
      if (name != null) 'name': name,
      if (amount != null) 'amount': amount,
      if (lifespanValue != null) 'lifespan_value': lifespanValue,
      if (lifespanUnit != null) 'lifespan_unit': lifespanUnit,
      if (lastRestockedAt != null) 'last_restocked_at': lastRestockedAt,
      if (nextDueAt != null) 'next_due_at': nextDueAt,
      if (isDueBilled != null) 'is_due_billed': isDueBilled,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PocketItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? pocketId,
    Value<String>? name,
    Value<int>? amount,
    Value<int>? lifespanValue,
    Value<String>? lifespanUnit,
    Value<int>? lastRestockedAt,
    Value<int>? nextDueAt,
    Value<bool>? isDueBilled,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return PocketItemsCompanion(
      id: id ?? this.id,
      pocketId: pocketId ?? this.pocketId,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      lifespanValue: lifespanValue ?? this.lifespanValue,
      lifespanUnit: lifespanUnit ?? this.lifespanUnit,
      lastRestockedAt: lastRestockedAt ?? this.lastRestockedAt,
      nextDueAt: nextDueAt ?? this.nextDueAt,
      isDueBilled: isDueBilled ?? this.isDueBilled,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (pocketId.present) {
      map['pocket_id'] = Variable<String>(pocketId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (amount.present) {
      map['amount'] = Variable<int>(amount.value);
    }
    if (lifespanValue.present) {
      map['lifespan_value'] = Variable<int>(lifespanValue.value);
    }
    if (lifespanUnit.present) {
      map['lifespan_unit'] = Variable<String>(lifespanUnit.value);
    }
    if (lastRestockedAt.present) {
      map['last_restocked_at'] = Variable<int>(lastRestockedAt.value);
    }
    if (nextDueAt.present) {
      map['next_due_at'] = Variable<int>(nextDueAt.value);
    }
    if (isDueBilled.present) {
      map['is_due_billed'] = Variable<bool>(isDueBilled.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PocketItemsCompanion(')
          ..write('id: $id, ')
          ..write('pocketId: $pocketId, ')
          ..write('name: $name, ')
          ..write('amount: $amount, ')
          ..write('lifespanValue: $lifespanValue, ')
          ..write('lifespanUnit: $lifespanUnit, ')
          ..write('lastRestockedAt: $lastRestockedAt, ')
          ..write('nextDueAt: $nextDueAt, ')
          ..write('isDueBilled: $isDueBilled, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CycleSettingsTable cycleSettings = $CycleSettingsTable(this);
  late final $AccountsTable accounts = $AccountsTable(this);
  late final $PocketsTable pockets = $PocketsTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $TransactionsTable transactions = $TransactionsTable(this);
  late final $ReceivableParticipantsTable receivableParticipants =
      $ReceivableParticipantsTable(this);
  late final $PocketItemsTable pocketItems = $PocketItemsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    cycleSettings,
    accounts,
    pockets,
    categories,
    transactions,
    receivableParticipants,
    pocketItems,
  ];
}

typedef $$CycleSettingsTableCreateCompanionBuilder =
    CycleSettingsCompanion Function({
      Value<int> id,
      Value<int> cycleDurationDays,
      Value<String> triggerMode,
      Value<int?> fixedDayOfMonth,
      required int activeCycleStart,
      required int activeCycleEnd,
    });
typedef $$CycleSettingsTableUpdateCompanionBuilder =
    CycleSettingsCompanion Function({
      Value<int> id,
      Value<int> cycleDurationDays,
      Value<String> triggerMode,
      Value<int?> fixedDayOfMonth,
      Value<int> activeCycleStart,
      Value<int> activeCycleEnd,
    });

class $$CycleSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $CycleSettingsTable> {
  $$CycleSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cycleDurationDays => $composableBuilder(
    column: $table.cycleDurationDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get triggerMode => $composableBuilder(
    column: $table.triggerMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fixedDayOfMonth => $composableBuilder(
    column: $table.fixedDayOfMonth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeCycleStart => $composableBuilder(
    column: $table.activeCycleStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeCycleEnd => $composableBuilder(
    column: $table.activeCycleEnd,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CycleSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $CycleSettingsTable> {
  $$CycleSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cycleDurationDays => $composableBuilder(
    column: $table.cycleDurationDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get triggerMode => $composableBuilder(
    column: $table.triggerMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fixedDayOfMonth => $composableBuilder(
    column: $table.fixedDayOfMonth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeCycleStart => $composableBuilder(
    column: $table.activeCycleStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeCycleEnd => $composableBuilder(
    column: $table.activeCycleEnd,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CycleSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CycleSettingsTable> {
  $$CycleSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get cycleDurationDays => $composableBuilder(
    column: $table.cycleDurationDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get triggerMode => $composableBuilder(
    column: $table.triggerMode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fixedDayOfMonth => $composableBuilder(
    column: $table.fixedDayOfMonth,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeCycleStart => $composableBuilder(
    column: $table.activeCycleStart,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeCycleEnd => $composableBuilder(
    column: $table.activeCycleEnd,
    builder: (column) => column,
  );
}

class $$CycleSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CycleSettingsTable,
          CycleSetting,
          $$CycleSettingsTableFilterComposer,
          $$CycleSettingsTableOrderingComposer,
          $$CycleSettingsTableAnnotationComposer,
          $$CycleSettingsTableCreateCompanionBuilder,
          $$CycleSettingsTableUpdateCompanionBuilder,
          (
            CycleSetting,
            BaseReferences<_$AppDatabase, $CycleSettingsTable, CycleSetting>,
          ),
          CycleSetting,
          PrefetchHooks Function()
        > {
  $$CycleSettingsTableTableManager(_$AppDatabase db, $CycleSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CycleSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CycleSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CycleSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> cycleDurationDays = const Value.absent(),
                Value<String> triggerMode = const Value.absent(),
                Value<int?> fixedDayOfMonth = const Value.absent(),
                Value<int> activeCycleStart = const Value.absent(),
                Value<int> activeCycleEnd = const Value.absent(),
              }) => CycleSettingsCompanion(
                id: id,
                cycleDurationDays: cycleDurationDays,
                triggerMode: triggerMode,
                fixedDayOfMonth: fixedDayOfMonth,
                activeCycleStart: activeCycleStart,
                activeCycleEnd: activeCycleEnd,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> cycleDurationDays = const Value.absent(),
                Value<String> triggerMode = const Value.absent(),
                Value<int?> fixedDayOfMonth = const Value.absent(),
                required int activeCycleStart,
                required int activeCycleEnd,
              }) => CycleSettingsCompanion.insert(
                id: id,
                cycleDurationDays: cycleDurationDays,
                triggerMode: triggerMode,
                fixedDayOfMonth: fixedDayOfMonth,
                activeCycleStart: activeCycleStart,
                activeCycleEnd: activeCycleEnd,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CycleSettingsTable, CycleSetting>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CycleSettingsTable,
                    CycleSetting
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CycleSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CycleSettingsTable,
      CycleSetting,
      $$CycleSettingsTableFilterComposer,
      $$CycleSettingsTableOrderingComposer,
      $$CycleSettingsTableAnnotationComposer,
      $$CycleSettingsTableCreateCompanionBuilder,
      $$CycleSettingsTableUpdateCompanionBuilder,
      (
        CycleSetting,
        BaseReferences<_$AppDatabase, $CycleSettingsTable, CycleSetting>,
      ),
      CycleSetting,
      PrefetchHooks Function()
    >;
typedef $$AccountsTableCreateCompanionBuilder = AccountsCompanion Function({
  required String id,
  required String name,
  required String type,
  Value<int> balance,
  Value<bool> isDefaultPayment,
  Value<int> rowid,
});
typedef $$AccountsTableUpdateCompanionBuilder = AccountsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> type,
  Value<int> balance,
  Value<bool> isDefaultPayment,
  Value<int> rowid,
});

class $$AccountsTableFilterComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableFilterComposer({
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

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get balance => $composableBuilder(
    column: $table.balance,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefaultPayment => $composableBuilder(
    column: $table.isDefaultPayment,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AccountsTableOrderingComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableOrderingComposer({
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

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get balance => $composableBuilder(
    column: $table.balance,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefaultPayment => $composableBuilder(
    column: $table.isDefaultPayment,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AccountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableAnnotationComposer({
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

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get balance =>
      $composableBuilder(column: $table.balance, builder: (column) => column);

  GeneratedColumn<bool> get isDefaultPayment => $composableBuilder(
    column: $table.isDefaultPayment,
    builder: (column) => column,
  );
}

class $$AccountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AccountsTable,
          Account,
          $$AccountsTableFilterComposer,
          $$AccountsTableOrderingComposer,
          $$AccountsTableAnnotationComposer,
          $$AccountsTableCreateCompanionBuilder,
          $$AccountsTableUpdateCompanionBuilder,
          (Account, BaseReferences<_$AppDatabase, $AccountsTable, Account>),
          Account,
          PrefetchHooks Function()
        > {
  $$AccountsTableTableManager(_$AppDatabase db, $AccountsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<int> balance = const Value.absent(),
                Value<bool> isDefaultPayment = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsCompanion(
                id: id,
                name: name,
                type: type,
                balance: balance,
                isDefaultPayment: isDefaultPayment,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String type,
                Value<int> balance = const Value.absent(),
                Value<bool> isDefaultPayment = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsCompanion.insert(
                id: id,
                name: name,
                type: type,
                balance: balance,
                isDefaultPayment: isDefaultPayment,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AccountsTable, Account>(table),
                  BaseReferences<_$AppDatabase, $AccountsTable, Account>(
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

typedef $$AccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AccountsTable,
      Account,
      $$AccountsTableFilterComposer,
      $$AccountsTableOrderingComposer,
      $$AccountsTableAnnotationComposer,
      $$AccountsTableCreateCompanionBuilder,
      $$AccountsTableUpdateCompanionBuilder,
      (Account, BaseReferences<_$AppDatabase, $AccountsTable, Account>),
      Account,
      PrefetchHooks Function()
    >;
typedef $$PocketsTableCreateCompanionBuilder = PocketsCompanion Function({
  required String id,
  required String name,
  required String icon,
  required String behaviorType,
  Value<int> targetAmount,
  Value<int> allocatedAmount,
  Value<String> allocationRule,
  Value<int> customSplitValue,
  Value<bool> isActive,
  Value<int> billingPeriodValue,
  Value<String> billingPeriodUnit,
  Value<bool> isRecurring,
  Value<bool> isHidden,
  Value<bool> isCompleted,
  Value<int> rowid,
});
typedef $$PocketsTableUpdateCompanionBuilder = PocketsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> icon,
  Value<String> behaviorType,
  Value<int> targetAmount,
  Value<int> allocatedAmount,
  Value<String> allocationRule,
  Value<int> customSplitValue,
  Value<bool> isActive,
  Value<int> billingPeriodValue,
  Value<String> billingPeriodUnit,
  Value<bool> isRecurring,
  Value<bool> isHidden,
  Value<bool> isCompleted,
  Value<int> rowid,
});

final class $$PocketsTableReferences
    extends BaseReferences<_$AppDatabase, $PocketsTable, Pocket> {
  $$PocketsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TransactionsTable, List<Transaction>>
  _transactionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transactions,
    aliasName: 'pockets__id__transactions__pocket_id',
  );

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.pocketId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $ReceivableParticipantsTable,
    List<ReceivableParticipant>
  >
  _receivableParticipantsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.receivableParticipants,
        aliasName: 'pockets__id__receivable_participants__pocket_id',
      );

  $$ReceivableParticipantsTableProcessedTableManager
  get receivableParticipantsRefs {
    final manager = $$ReceivableParticipantsTableTableManager(
      $_db,
      $_db.receivableParticipants,
    ).filter((f) => f.pocketId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _receivableParticipantsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PocketItemsTable, List<PocketItem>>
  _pocketItemsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pocketItems,
    aliasName: 'pockets__id__pocket_items__pocket_id',
  );

  $$PocketItemsTableProcessedTableManager get pocketItemsRefs {
    final manager = $$PocketItemsTableTableManager(
      $_db,
      $_db.pocketItems,
    ).filter((f) => f.pocketId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pocketItemsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PocketsTableFilterComposer
    extends Composer<_$AppDatabase, $PocketsTable> {
  $$PocketsTableFilterComposer({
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

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get behaviorType => $composableBuilder(
    column: $table.behaviorType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetAmount => $composableBuilder(
    column: $table.targetAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get allocatedAmount => $composableBuilder(
    column: $table.allocatedAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get allocationRule => $composableBuilder(
    column: $table.allocationRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customSplitValue => $composableBuilder(
    column: $table.customSplitValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get billingPeriodValue => $composableBuilder(
    column: $table.billingPeriodValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get billingPeriodUnit => $composableBuilder(
    column: $table.billingPeriodUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRecurring => $composableBuilder(
    column: $table.isRecurring,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isHidden => $composableBuilder(
    column: $table.isHidden,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> transactionsRefs(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.pocketId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> receivableParticipantsRefs(
    Expression<bool> Function($$ReceivableParticipantsTableFilterComposer f) f,
  ) {
    final $$ReceivableParticipantsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.receivableParticipants,
          getReferencedColumn: (t) => t.pocketId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReceivableParticipantsTableFilterComposer(
                $db: $db,
                $table: $db.receivableParticipants,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> pocketItemsRefs(
    Expression<bool> Function($$PocketItemsTableFilterComposer f) f,
  ) {
    final $$PocketItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pocketItems,
      getReferencedColumn: (t) => t.pocketId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketItemsTableFilterComposer(
            $db: $db,
            $table: $db.pocketItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PocketsTableOrderingComposer
    extends Composer<_$AppDatabase, $PocketsTable> {
  $$PocketsTableOrderingComposer({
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

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get behaviorType => $composableBuilder(
    column: $table.behaviorType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetAmount => $composableBuilder(
    column: $table.targetAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get allocatedAmount => $composableBuilder(
    column: $table.allocatedAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get allocationRule => $composableBuilder(
    column: $table.allocationRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customSplitValue => $composableBuilder(
    column: $table.customSplitValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get billingPeriodValue => $composableBuilder(
    column: $table.billingPeriodValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get billingPeriodUnit => $composableBuilder(
    column: $table.billingPeriodUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRecurring => $composableBuilder(
    column: $table.isRecurring,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isHidden => $composableBuilder(
    column: $table.isHidden,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PocketsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PocketsTable> {
  $$PocketsTableAnnotationComposer({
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

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get behaviorType => $composableBuilder(
    column: $table.behaviorType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetAmount => $composableBuilder(
    column: $table.targetAmount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get allocatedAmount => $composableBuilder(
    column: $table.allocatedAmount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get allocationRule => $composableBuilder(
    column: $table.allocationRule,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customSplitValue => $composableBuilder(
    column: $table.customSplitValue,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<int> get billingPeriodValue => $composableBuilder(
    column: $table.billingPeriodValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get billingPeriodUnit => $composableBuilder(
    column: $table.billingPeriodUnit,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isRecurring => $composableBuilder(
    column: $table.isRecurring,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isHidden =>
      $composableBuilder(column: $table.isHidden, builder: (column) => column);

  GeneratedColumn<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => column,
  );

  Expression<T> transactionsRefs<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.pocketId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> receivableParticipantsRefs<T extends Object>(
    Expression<T> Function($$ReceivableParticipantsTableAnnotationComposer a) f,
  ) {
    final $$ReceivableParticipantsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.receivableParticipants,
          getReferencedColumn: (t) => t.pocketId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReceivableParticipantsTableAnnotationComposer(
                $db: $db,
                $table: $db.receivableParticipants,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> pocketItemsRefs<T extends Object>(
    Expression<T> Function($$PocketItemsTableAnnotationComposer a) f,
  ) {
    final $$PocketItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pocketItems,
      getReferencedColumn: (t) => t.pocketId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.pocketItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PocketsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PocketsTable,
          Pocket,
          $$PocketsTableFilterComposer,
          $$PocketsTableOrderingComposer,
          $$PocketsTableAnnotationComposer,
          $$PocketsTableCreateCompanionBuilder,
          $$PocketsTableUpdateCompanionBuilder,
          (Pocket, $$PocketsTableReferences),
          Pocket,
          PrefetchHooks Function({
            bool transactionsRefs,
            bool receivableParticipantsRefs,
            bool pocketItemsRefs,
          })
        > {
  $$PocketsTableTableManager(_$AppDatabase db, $PocketsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PocketsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PocketsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PocketsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<String> behaviorType = const Value.absent(),
                Value<int> targetAmount = const Value.absent(),
                Value<int> allocatedAmount = const Value.absent(),
                Value<String> allocationRule = const Value.absent(),
                Value<int> customSplitValue = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<int> billingPeriodValue = const Value.absent(),
                Value<String> billingPeriodUnit = const Value.absent(),
                Value<bool> isRecurring = const Value.absent(),
                Value<bool> isHidden = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PocketsCompanion(
                id: id,
                name: name,
                icon: icon,
                behaviorType: behaviorType,
                targetAmount: targetAmount,
                allocatedAmount: allocatedAmount,
                allocationRule: allocationRule,
                customSplitValue: customSplitValue,
                isActive: isActive,
                billingPeriodValue: billingPeriodValue,
                billingPeriodUnit: billingPeriodUnit,
                isRecurring: isRecurring,
                isHidden: isHidden,
                isCompleted: isCompleted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String icon,
                required String behaviorType,
                Value<int> targetAmount = const Value.absent(),
                Value<int> allocatedAmount = const Value.absent(),
                Value<String> allocationRule = const Value.absent(),
                Value<int> customSplitValue = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<int> billingPeriodValue = const Value.absent(),
                Value<String> billingPeriodUnit = const Value.absent(),
                Value<bool> isRecurring = const Value.absent(),
                Value<bool> isHidden = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PocketsCompanion.insert(
                id: id,
                name: name,
                icon: icon,
                behaviorType: behaviorType,
                targetAmount: targetAmount,
                allocatedAmount: allocatedAmount,
                allocationRule: allocationRule,
                customSplitValue: customSplitValue,
                isActive: isActive,
                billingPeriodValue: billingPeriodValue,
                billingPeriodUnit: billingPeriodUnit,
                isRecurring: isRecurring,
                isHidden: isHidden,
                isCompleted: isCompleted,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PocketsTable, Pocket>(table),
                  $$PocketsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                transactionsRefs = false,
                receivableParticipantsRefs = false,
                pocketItemsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (transactionsRefs) db.transactions,
                    if (receivableParticipantsRefs) db.receivableParticipants,
                    if (pocketItemsRefs) db.pocketItems,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (transactionsRefs)
                        await $_getPrefetchedDataByColumns<
                          Pocket,
                          $PocketsTable,
                          Transaction,
                          $TransactionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$PocketsTableReferences
                              ._transactionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PocketsTableReferences(
                                db,
                                table,
                                p0,
                              ).transactionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'pocket_id',
                          typedResults: items,
                        ),
                      if (receivableParticipantsRefs)
                        await $_getPrefetchedDataByColumns<
                          Pocket,
                          $PocketsTable,
                          ReceivableParticipant,
                          $ReceivableParticipantsTable
                        >(
                          currentTable: table,
                          referencedTable: $$PocketsTableReferences
                              ._receivableParticipantsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PocketsTableReferences(
                                db,
                                table,
                                p0,
                              ).receivableParticipantsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'pocket_id',
                          typedResults: items,
                        ),
                      if (pocketItemsRefs)
                        await $_getPrefetchedDataByColumns<
                          Pocket,
                          $PocketsTable,
                          PocketItem,
                          $PocketItemsTable
                        >(
                          currentTable: table,
                          referencedTable: $$PocketsTableReferences
                              ._pocketItemsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PocketsTableReferences(
                                db,
                                table,
                                p0,
                              ).pocketItemsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'pocket_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PocketsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PocketsTable,
      Pocket,
      $$PocketsTableFilterComposer,
      $$PocketsTableOrderingComposer,
      $$PocketsTableAnnotationComposer,
      $$PocketsTableCreateCompanionBuilder,
      $$PocketsTableUpdateCompanionBuilder,
      (Pocket, $$PocketsTableReferences),
      Pocket,
      PrefetchHooks Function({
        bool transactionsRefs,
        bool receivableParticipantsRefs,
        bool pocketItemsRefs,
      })
    >;
typedef $$CategoriesTableCreateCompanionBuilder = CategoriesCompanion Function({
  required String id,
  required String name,
  required String type,
  required String icon,
  Value<int> rowid,
});
typedef $$CategoriesTableUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> type,
  Value<String> icon,
  Value<int> rowid,
});

final class $$CategoriesTableReferences
    extends BaseReferences<_$AppDatabase, $CategoriesTable, Category> {
  $$CategoriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TransactionsTable, List<Transaction>>
  _transactionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transactions,
    aliasName: 'categories__id__transactions__category_id',
  );

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableFilterComposer({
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

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> transactionsRefs(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableOrderingComposer({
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

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableAnnotationComposer({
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

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  Expression<T> transactionsRefs<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoriesTable,
          Category,
          $$CategoriesTableFilterComposer,
          $$CategoriesTableOrderingComposer,
          $$CategoriesTableAnnotationComposer,
          $$CategoriesTableCreateCompanionBuilder,
          $$CategoriesTableUpdateCompanionBuilder,
          (Category, $$CategoriesTableReferences),
          Category,
          PrefetchHooks Function({bool transactionsRefs})
        > {
  $$CategoriesTableTableManager(_$AppDatabase db, $CategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion(
                id: id,
                name: name,
                type: type,
                icon: icon,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String type,
                required String icon,
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion.insert(
                id: id,
                name: name,
                type: type,
                icon: icon,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTable, Category>(table),
                  $$CategoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({transactionsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (transactionsRefs) db.transactions],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (transactionsRefs)
                    await $_getPrefetchedDataByColumns<
                      Category,
                      $CategoriesTable,
                      Transaction,
                      $TransactionsTable
                    >(
                      currentTable: table,
                      referencedTable: $$CategoriesTableReferences
                          ._transactionsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$CategoriesTableReferences(
                            db,
                            table,
                            p0,
                          ).transactionsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'category_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoriesTable,
      Category,
      $$CategoriesTableFilterComposer,
      $$CategoriesTableOrderingComposer,
      $$CategoriesTableAnnotationComposer,
      $$CategoriesTableCreateCompanionBuilder,
      $$CategoriesTableUpdateCompanionBuilder,
      (Category, $$CategoriesTableReferences),
      Category,
      PrefetchHooks Function({bool transactionsRefs})
    >;
typedef $$TransactionsTableCreateCompanionBuilder =
    TransactionsCompanion Function({
      required String id,
      required String type,
      required int amount,
      required String accountId,
      Value<String?> destinationAccountId,
      Value<String?> pocketId,
      required String categoryId,
      Value<String?> merchantOrNote,
      Value<String?> note,
      Value<String?> location,
      Value<bool> isPrimaryIncome,
      required int timestamp,
      Value<int> rowid,
    });
typedef $$TransactionsTableUpdateCompanionBuilder =
    TransactionsCompanion Function({
      Value<String> id,
      Value<String> type,
      Value<int> amount,
      Value<String> accountId,
      Value<String?> destinationAccountId,
      Value<String?> pocketId,
      Value<String> categoryId,
      Value<String?> merchantOrNote,
      Value<String?> note,
      Value<String?> location,
      Value<bool> isPrimaryIncome,
      Value<int> timestamp,
      Value<int> rowid,
    });

final class $$TransactionsTableReferences
    extends BaseReferences<_$AppDatabase, $TransactionsTable, Transaction> {
  $$TransactionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $AccountsTable _accountIdTable(_$AppDatabase db) =>
      db.accounts.createAlias('transactions__account_id__accounts__id');

  $$AccountsTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$AccountsTableTableManager(
      $_db,
      $_db.accounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountsTable _destinationAccountIdTable(_$AppDatabase db) => db
      .accounts
      .createAlias('transactions__destination_account_id__accounts__id');

  $$AccountsTableProcessedTableManager? get destinationAccountId {
    final $_column = $_itemColumn<String>('destination_account_id');
    if ($_column == null) return null;
    final manager = $$AccountsTableTableManager(
      $_db,
      $_db.accounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(
      _destinationAccountIdTable($_db),
    );
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PocketsTable _pocketIdTable(_$AppDatabase db) =>
      db.pockets.createAlias('transactions__pocket_id__pockets__id');

  $$PocketsTableProcessedTableManager? get pocketId {
    final $_column = $_itemColumn<String>('pocket_id');
    if ($_column == null) return null;
    final manager = $$PocketsTableTableManager(
      $_db,
      $_db.pockets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pocketIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoriesTable _categoryIdTable(_$AppDatabase db) =>
      db.categories.createAlias('transactions__category_id__categories__id');

  $$CategoriesTableProcessedTableManager get categoryId {
    final $_column = $_itemColumn<String>('category_id')!;

    final manager = $$CategoriesTableTableManager(
      $_db,
      $_db.categories,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TransactionsTableFilterComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableFilterComposer({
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

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get merchantOrNote => $composableBuilder(
    column: $table.merchantOrNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPrimaryIncome => $composableBuilder(
    column: $table.isPrimaryIncome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  $$AccountsTableFilterComposer get accountId {
    final $$AccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableFilterComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableFilterComposer get destinationAccountId {
    final $$AccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.destinationAccountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableFilterComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PocketsTableFilterComposer get pocketId {
    final $$PocketsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableFilterComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableFilterComposer get categoryId {
    final $$CategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableFilterComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableOrderingComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableOrderingComposer({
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

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get merchantOrNote => $composableBuilder(
    column: $table.merchantOrNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPrimaryIncome => $composableBuilder(
    column: $table.isPrimaryIncome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  $$AccountsTableOrderingComposer get accountId {
    final $$AccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableOrderingComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableOrderingComposer get destinationAccountId {
    final $$AccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.destinationAccountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableOrderingComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PocketsTableOrderingComposer get pocketId {
    final $$PocketsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableOrderingComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableOrderingComposer get categoryId {
    final $$CategoriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableOrderingComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get merchantOrNote => $composableBuilder(
    column: $table.merchantOrNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<bool> get isPrimaryIncome => $composableBuilder(
    column: $table.isPrimaryIncome,
    builder: (column) => column,
  );

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  $$AccountsTableAnnotationComposer get accountId {
    final $$AccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableAnnotationComposer get destinationAccountId {
    final $$AccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.destinationAccountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PocketsTableAnnotationComposer get pocketId {
    final $$PocketsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableAnnotationComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableAnnotationComposer get categoryId {
    final $$CategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TransactionsTable,
          Transaction,
          $$TransactionsTableFilterComposer,
          $$TransactionsTableOrderingComposer,
          $$TransactionsTableAnnotationComposer,
          $$TransactionsTableCreateCompanionBuilder,
          $$TransactionsTableUpdateCompanionBuilder,
          (Transaction, $$TransactionsTableReferences),
          Transaction,
          PrefetchHooks Function({
            bool accountId,
            bool destinationAccountId,
            bool pocketId,
            bool categoryId,
          })
        > {
  $$TransactionsTableTableManager(_$AppDatabase db, $TransactionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<int> amount = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<String?> destinationAccountId = const Value.absent(),
                Value<String?> pocketId = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String?> merchantOrNote = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String?> location = const Value.absent(),
                Value<bool> isPrimaryIncome = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion(
                id: id,
                type: type,
                amount: amount,
                accountId: accountId,
                destinationAccountId: destinationAccountId,
                pocketId: pocketId,
                categoryId: categoryId,
                merchantOrNote: merchantOrNote,
                note: note,
                location: location,
                isPrimaryIncome: isPrimaryIncome,
                timestamp: timestamp,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String type,
                required int amount,
                required String accountId,
                Value<String?> destinationAccountId = const Value.absent(),
                Value<String?> pocketId = const Value.absent(),
                required String categoryId,
                Value<String?> merchantOrNote = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String?> location = const Value.absent(),
                Value<bool> isPrimaryIncome = const Value.absent(),
                required int timestamp,
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion.insert(
                id: id,
                type: type,
                amount: amount,
                accountId: accountId,
                destinationAccountId: destinationAccountId,
                pocketId: pocketId,
                categoryId: categoryId,
                merchantOrNote: merchantOrNote,
                note: note,
                location: location,
                isPrimaryIncome: isPrimaryIncome,
                timestamp: timestamp,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransactionsTable, Transaction>(table),
                  $$TransactionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                accountId = false,
                destinationAccountId = false,
                pocketId = false,
                categoryId = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (accountId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.accountId,
                            referencedTable: $$TransactionsTableReferences
                                ._accountIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._accountIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (destinationAccountId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.destinationAccountId,
                            referencedTable: $$TransactionsTableReferences
                                ._destinationAccountIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._destinationAccountIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (pocketId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.pocketId,
                            referencedTable: $$TransactionsTableReferences
                                ._pocketIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._pocketIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (categoryId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.categoryId,
                            referencedTable: $$TransactionsTableReferences
                                ._categoryIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._categoryIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$TransactionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TransactionsTable,
      Transaction,
      $$TransactionsTableFilterComposer,
      $$TransactionsTableOrderingComposer,
      $$TransactionsTableAnnotationComposer,
      $$TransactionsTableCreateCompanionBuilder,
      $$TransactionsTableUpdateCompanionBuilder,
      (Transaction, $$TransactionsTableReferences),
      Transaction,
      PrefetchHooks Function({
        bool accountId,
        bool destinationAccountId,
        bool pocketId,
        bool categoryId,
      })
    >;
typedef $$ReceivableParticipantsTableCreateCompanionBuilder =
    ReceivableParticipantsCompanion Function({
      required String id,
      required String pocketId,
      required String name,
      required int shareAmount,
      Value<int> paidAmount,
      Value<bool> isMe,
      Value<String?> itemSummary,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$ReceivableParticipantsTableUpdateCompanionBuilder =
    ReceivableParticipantsCompanion Function({
      Value<String> id,
      Value<String> pocketId,
      Value<String> name,
      Value<int> shareAmount,
      Value<int> paidAmount,
      Value<bool> isMe,
      Value<String?> itemSummary,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$ReceivableParticipantsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ReceivableParticipantsTable,
          ReceivableParticipant
        > {
  $$ReceivableParticipantsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PocketsTable _pocketIdTable(_$AppDatabase db) =>
      db.pockets.createAlias('receivable_participants__pocket_id__pockets__id');

  $$PocketsTableProcessedTableManager get pocketId {
    final $_column = $_itemColumn<String>('pocket_id')!;

    final manager = $$PocketsTableTableManager(
      $_db,
      $_db.pockets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pocketIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ReceivableParticipantsTableFilterComposer
    extends Composer<_$AppDatabase, $ReceivableParticipantsTable> {
  $$ReceivableParticipantsTableFilterComposer({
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

  ColumnFilters<int> get shareAmount => $composableBuilder(
    column: $table.shareAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paidAmount => $composableBuilder(
    column: $table.paidAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isMe => $composableBuilder(
    column: $table.isMe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemSummary => $composableBuilder(
    column: $table.itemSummary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PocketsTableFilterComposer get pocketId {
    final $$PocketsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableFilterComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReceivableParticipantsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReceivableParticipantsTable> {
  $$ReceivableParticipantsTableOrderingComposer({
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

  ColumnOrderings<int> get shareAmount => $composableBuilder(
    column: $table.shareAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paidAmount => $composableBuilder(
    column: $table.paidAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isMe => $composableBuilder(
    column: $table.isMe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemSummary => $composableBuilder(
    column: $table.itemSummary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PocketsTableOrderingComposer get pocketId {
    final $$PocketsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableOrderingComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReceivableParticipantsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReceivableParticipantsTable> {
  $$ReceivableParticipantsTableAnnotationComposer({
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

  GeneratedColumn<int> get shareAmount => $composableBuilder(
    column: $table.shareAmount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get paidAmount => $composableBuilder(
    column: $table.paidAmount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isMe =>
      $composableBuilder(column: $table.isMe, builder: (column) => column);

  GeneratedColumn<String> get itemSummary => $composableBuilder(
    column: $table.itemSummary,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$PocketsTableAnnotationComposer get pocketId {
    final $$PocketsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableAnnotationComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReceivableParticipantsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReceivableParticipantsTable,
          ReceivableParticipant,
          $$ReceivableParticipantsTableFilterComposer,
          $$ReceivableParticipantsTableOrderingComposer,
          $$ReceivableParticipantsTableAnnotationComposer,
          $$ReceivableParticipantsTableCreateCompanionBuilder,
          $$ReceivableParticipantsTableUpdateCompanionBuilder,
          (ReceivableParticipant, $$ReceivableParticipantsTableReferences),
          ReceivableParticipant,
          PrefetchHooks Function({bool pocketId})
        > {
  $$ReceivableParticipantsTableTableManager(
    _$AppDatabase db,
    $ReceivableParticipantsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReceivableParticipantsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ReceivableParticipantsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ReceivableParticipantsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> pocketId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> shareAmount = const Value.absent(),
                Value<int> paidAmount = const Value.absent(),
                Value<bool> isMe = const Value.absent(),
                Value<String?> itemSummary = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReceivableParticipantsCompanion(
                id: id,
                pocketId: pocketId,
                name: name,
                shareAmount: shareAmount,
                paidAmount: paidAmount,
                isMe: isMe,
                itemSummary: itemSummary,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String pocketId,
                required String name,
                required int shareAmount,
                Value<int> paidAmount = const Value.absent(),
                Value<bool> isMe = const Value.absent(),
                Value<String?> itemSummary = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ReceivableParticipantsCompanion.insert(
                id: id,
                pocketId: pocketId,
                name: name,
                shareAmount: shareAmount,
                paidAmount: paidAmount,
                isMe: isMe,
                itemSummary: itemSummary,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $ReceivableParticipantsTable,
                    ReceivableParticipant
                  >(table),
                  $$ReceivableParticipantsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pocketId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (pocketId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.pocketId,
                        referencedTable: $$ReceivableParticipantsTableReferences
                            ._pocketIdTable(db),
                        referencedColumn:
                            $$ReceivableParticipantsTableReferences
                                ._pocketIdTable(db)
                                .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ReceivableParticipantsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReceivableParticipantsTable,
      ReceivableParticipant,
      $$ReceivableParticipantsTableFilterComposer,
      $$ReceivableParticipantsTableOrderingComposer,
      $$ReceivableParticipantsTableAnnotationComposer,
      $$ReceivableParticipantsTableCreateCompanionBuilder,
      $$ReceivableParticipantsTableUpdateCompanionBuilder,
      (ReceivableParticipant, $$ReceivableParticipantsTableReferences),
      ReceivableParticipant,
      PrefetchHooks Function({bool pocketId})
    >;
typedef $$PocketItemsTableCreateCompanionBuilder =
    PocketItemsCompanion Function({
      required String id,
      required String pocketId,
      required String name,
      Value<int> amount,
      Value<int> lifespanValue,
      Value<String> lifespanUnit,
      required int lastRestockedAt,
      required int nextDueAt,
      Value<bool> isDueBilled,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$PocketItemsTableUpdateCompanionBuilder =
    PocketItemsCompanion Function({
      Value<String> id,
      Value<String> pocketId,
      Value<String> name,
      Value<int> amount,
      Value<int> lifespanValue,
      Value<String> lifespanUnit,
      Value<int> lastRestockedAt,
      Value<int> nextDueAt,
      Value<bool> isDueBilled,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$PocketItemsTableReferences
    extends BaseReferences<_$AppDatabase, $PocketItemsTable, PocketItem> {
  $$PocketItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PocketsTable _pocketIdTable(_$AppDatabase db) =>
      db.pockets.createAlias('pocket_items__pocket_id__pockets__id');

  $$PocketsTableProcessedTableManager get pocketId {
    final $_column = $_itemColumn<String>('pocket_id')!;

    final manager = $$PocketsTableTableManager(
      $_db,
      $_db.pockets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pocketIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PocketItemsTableFilterComposer
    extends Composer<_$AppDatabase, $PocketItemsTable> {
  $$PocketItemsTableFilterComposer({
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

  ColumnFilters<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lifespanValue => $composableBuilder(
    column: $table.lifespanValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lifespanUnit => $composableBuilder(
    column: $table.lifespanUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastRestockedAt => $composableBuilder(
    column: $table.lastRestockedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextDueAt => $composableBuilder(
    column: $table.nextDueAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDueBilled => $composableBuilder(
    column: $table.isDueBilled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PocketsTableFilterComposer get pocketId {
    final $$PocketsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableFilterComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PocketItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $PocketItemsTable> {
  $$PocketItemsTableOrderingComposer({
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

  ColumnOrderings<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lifespanValue => $composableBuilder(
    column: $table.lifespanValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lifespanUnit => $composableBuilder(
    column: $table.lifespanUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastRestockedAt => $composableBuilder(
    column: $table.lastRestockedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextDueAt => $composableBuilder(
    column: $table.nextDueAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDueBilled => $composableBuilder(
    column: $table.isDueBilled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PocketsTableOrderingComposer get pocketId {
    final $$PocketsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableOrderingComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PocketItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PocketItemsTable> {
  $$PocketItemsTableAnnotationComposer({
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

  GeneratedColumn<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<int> get lifespanValue => $composableBuilder(
    column: $table.lifespanValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lifespanUnit => $composableBuilder(
    column: $table.lifespanUnit,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastRestockedAt => $composableBuilder(
    column: $table.lastRestockedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get nextDueAt =>
      $composableBuilder(column: $table.nextDueAt, builder: (column) => column);

  GeneratedColumn<bool> get isDueBilled => $composableBuilder(
    column: $table.isDueBilled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$PocketsTableAnnotationComposer get pocketId {
    final $$PocketsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pocketId,
      referencedTable: $db.pockets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PocketsTableAnnotationComposer(
            $db: $db,
            $table: $db.pockets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PocketItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PocketItemsTable,
          PocketItem,
          $$PocketItemsTableFilterComposer,
          $$PocketItemsTableOrderingComposer,
          $$PocketItemsTableAnnotationComposer,
          $$PocketItemsTableCreateCompanionBuilder,
          $$PocketItemsTableUpdateCompanionBuilder,
          (PocketItem, $$PocketItemsTableReferences),
          PocketItem,
          PrefetchHooks Function({bool pocketId})
        > {
  $$PocketItemsTableTableManager(_$AppDatabase db, $PocketItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PocketItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PocketItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PocketItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> pocketId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> amount = const Value.absent(),
                Value<int> lifespanValue = const Value.absent(),
                Value<String> lifespanUnit = const Value.absent(),
                Value<int> lastRestockedAt = const Value.absent(),
                Value<int> nextDueAt = const Value.absent(),
                Value<bool> isDueBilled = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PocketItemsCompanion(
                id: id,
                pocketId: pocketId,
                name: name,
                amount: amount,
                lifespanValue: lifespanValue,
                lifespanUnit: lifespanUnit,
                lastRestockedAt: lastRestockedAt,
                nextDueAt: nextDueAt,
                isDueBilled: isDueBilled,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String pocketId,
                required String name,
                Value<int> amount = const Value.absent(),
                Value<int> lifespanValue = const Value.absent(),
                Value<String> lifespanUnit = const Value.absent(),
                required int lastRestockedAt,
                required int nextDueAt,
                Value<bool> isDueBilled = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PocketItemsCompanion.insert(
                id: id,
                pocketId: pocketId,
                name: name,
                amount: amount,
                lifespanValue: lifespanValue,
                lifespanUnit: lifespanUnit,
                lastRestockedAt: lastRestockedAt,
                nextDueAt: nextDueAt,
                isDueBilled: isDueBilled,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PocketItemsTable, PocketItem>(table),
                  $$PocketItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pocketId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (pocketId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.pocketId,
                        referencedTable: $$PocketItemsTableReferences
                            ._pocketIdTable(db),
                        referencedColumn: $$PocketItemsTableReferences
                            ._pocketIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PocketItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PocketItemsTable,
      PocketItem,
      $$PocketItemsTableFilterComposer,
      $$PocketItemsTableOrderingComposer,
      $$PocketItemsTableAnnotationComposer,
      $$PocketItemsTableCreateCompanionBuilder,
      $$PocketItemsTableUpdateCompanionBuilder,
      (PocketItem, $$PocketItemsTableReferences),
      PocketItem,
      PrefetchHooks Function({bool pocketId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CycleSettingsTableTableManager get cycleSettings =>
      $$CycleSettingsTableTableManager(_db, _db.cycleSettings);
  $$AccountsTableTableManager get accounts =>
      $$AccountsTableTableManager(_db, _db.accounts);
  $$PocketsTableTableManager get pockets =>
      $$PocketsTableTableManager(_db, _db.pockets);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$TransactionsTableTableManager get transactions =>
      $$TransactionsTableTableManager(_db, _db.transactions);
  $$ReceivableParticipantsTableTableManager get receivableParticipants =>
      $$ReceivableParticipantsTableTableManager(
        _db,
        _db.receivableParticipants,
      );
  $$PocketItemsTableTableManager get pocketItems =>
      $$PocketItemsTableTableManager(_db, _db.pocketItems);
}
