import 'package:drift/drift.dart';

import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/cycle_settings_model.dart';
import '../models/pocket_item_model.dart';
import '../models/pocket_model.dart';
import '../models/receivable_participant_model.dart';
import '../models/transaction_model.dart';
import 'app_database.dart';

extension AccountMapper on Account {
  AccountModel toModel() {
    return AccountModel(
      id: id,
      name: name,
      type: type,
      balance: balance,
      isDefaultPayment: isDefaultPayment,
    );
  }
}

extension AccountModelMapper on AccountModel {
  AccountsCompanion toCompanion() {
    return AccountsCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      balance: Value(balance),
      isDefaultPayment: Value(isDefaultPayment),
    );
  }
}

extension PocketMapper on Pocket {
  PocketModel toModel() {
    return PocketModel(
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
    );
  }
}

extension PocketModelMapper on PocketModel {
  PocketsCompanion toCompanion() {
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
}

extension CategoryMapper on Category {
  CategoryModel toModel() {
    return CategoryModel(
      id: id,
      name: name,
      type: type,
      icon: icon,
    );
  }
}

extension CategoryModelMapper on CategoryModel {
  CategoriesCompanion toCompanion() {
    return CategoriesCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      icon: Value(icon),
    );
  }
}

extension TransactionMapper on Transaction {
  TransactionModel toModel() {
    return TransactionModel(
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
    );
  }
}

extension TransactionModelMapper on TransactionModel {
  TransactionsCompanion toCompanion() {
    return TransactionsCompanion(
      id: Value(id),
      type: Value(type),
      amount: Value(amount),
      accountId: Value(accountId),
      destinationAccountId: Value(destinationAccountId),
      pocketId: Value(pocketId),
      categoryId: Value(categoryId),
      merchantOrNote: Value(merchantOrNote),
      note: Value(note),
      location: Value(location),
      isPrimaryIncome: Value(isPrimaryIncome),
      timestamp: Value(timestamp),
    );
  }
}

extension CycleSettingMapper on CycleSetting {
  CycleSettingsModel toModel() {
    return CycleSettingsModel(
      id: id,
      cycleDurationDays: cycleDurationDays,
      triggerMode: triggerMode,
      fixedDayOfMonth: fixedDayOfMonth,
      activeCycleStart: activeCycleStart,
      activeCycleEnd: activeCycleEnd,
    );
  }
}

extension CycleSettingsModelMapper on CycleSettingsModel {
  CycleSettingsCompanion toCompanion() {
    return CycleSettingsCompanion(
      id: Value(id),
      cycleDurationDays: Value(cycleDurationDays),
      triggerMode: Value(triggerMode),
      fixedDayOfMonth: Value(fixedDayOfMonth),
      activeCycleStart: Value(activeCycleStart),
      activeCycleEnd: Value(activeCycleEnd),
    );
  }
}

extension ReceivableParticipantMapper on ReceivableParticipant {
  ReceivableParticipantModel toModel() {
    return ReceivableParticipantModel(
      id: id,
      pocketId: pocketId,
      name: name,
      shareAmount: shareAmount,
      paidAmount: paidAmount,
      isMe: isMe,
      itemSummary: itemSummary,
      createdAt: createdAt,
    );
  }
}

extension ReceivableParticipantModelMapper on ReceivableParticipantModel {
  ReceivableParticipantsCompanion toCompanion() {
    return ReceivableParticipantsCompanion(
      id: Value(id),
      pocketId: Value(pocketId),
      name: Value(name),
      shareAmount: Value(shareAmount),
      paidAmount: Value(paidAmount),
      isMe: Value(isMe),
      itemSummary: Value(itemSummary),
      createdAt: Value(createdAt),
    );
  }
}

extension PocketItemMapper on PocketItem {
  PocketItemModel toModel() {
    return PocketItemModel(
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
    );
  }
}

extension PocketItemModelMapper on PocketItemModel {
  PocketItemsCompanion toCompanion() {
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
}
