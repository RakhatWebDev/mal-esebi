import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import '../schema/app_database.dart';

// Every column is listed, also a null one, so writing a row replaces it whole.

extension AnimalRow on Animal {
  AnimalsCompanion toRow() => AnimalsCompanion(
    id: Value(id),
    farmId: Value(farmId),
    tag: Value(tag),
    species: Value(species),
    sex: Value(sex),
    breed: Value(breed),
    birthDate: Value(birthDate),
    birthApprox: Value(birthApprox),
    motherTag: Value(motherTag),
    inzh: Value(inzh),
    purchaseDate: Value(purchaseDate),
    saleDate: Value(saleDate),
    breedingStatus: Value(breedingStatus),
    photoId: Value(photoId),
    avatar: Value(avatar),
    notes: Value(notes),
    isExample: Value(isExample),
    tagConflict: Value(tagConflict),
    deletedAt: Value(deletedAt),
    fieldTs: Value(fieldTs),
    updatedAt: Value(updatedAt),
    updatedBy: Value(updatedBy),
  );
}

extension WeighingRow on Weighing {
  WeighingsCompanion toRow() => WeighingsCompanion(
    id: Value(id),
    farmId: Value(farmId),
    animalId: Value(animalId),
    date: Value(date),
    kg: Value(kg),
    kgLow: Value(kgLow),
    kgHigh: Value(kgHigh),
    source: Value(source),
    photoId: Value(photoId),
    measurements: Value(measurements),
    modelVersion: Value(modelVersion),
    deletedAt: Value(deletedAt),
    createdAt: Value(createdAt),
    createdBy: Value(createdBy),
  );
}

extension FarmRow on Farm {
  FarmsCompanion toRow() => FarmsCompanion(
    id: Value(id),
    name: Value(name),
    region: Value(region),
    joinCode: Value(joinCode),
    settings: Value(settings),
    fieldTs: Value(fieldTs),
    createdAt: Value(createdAt),
  );
}

extension HayConfigRow on HayConfig {
  HayConfigsCompanion toRow() => HayConfigsCompanion(
    farmId: Value(farmId),
    daysOnHay: Value(daysOnHay),
    stockT: Value(stockT),
    norms: Value(norms),
    fieldTs: Value(fieldTs),
  );
}
