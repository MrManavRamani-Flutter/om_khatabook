part of 'challan_provider.dart';

extension ChallanProviderRepeatedDesignsExt on ChallanProvider {
  List<RepeatedDesign> repeatedDesignsForParty({
    String? partyId,
    String? partyName,
  }) {
    final pid = (partyId ?? '').trim();
    final pname = (partyName ?? '').trim().toLowerCase();
    if (pid.isEmpty && pname.isEmpty) return const [];

    return repeatedDesigns.where((d) {
      if (pid.isNotEmpty && d.partyId == pid) return true;
      if (pname.isNotEmpty && d.partyName.trim().toLowerCase() == pname) {
        return true;
      }
      return false;
    }).toList()
      ..sort((a, b) => a.designNo.toLowerCase().compareTo(b.designNo.toLowerCase()));
  }

  Future<RepeatedDesign?> addRepeatedDesign({
    required String partyId,
    required String partyName,
    required String designNo,
    String size = '',
    required String description,
    required double fixedRate,
  }) async {
    final now = DateTime.now();
    final entry = RepeatedDesign(
      id: _uuid.v4(),
      partyId: partyId.trim(),
      partyName: partyName.trim(),
      designNo: designNo.trim(),
      size: size.trim(),
      description: description.trim(),
      fixedRate: fixedRate,
      createdAt: now,
      updatedAt: now,
    );

    final isDup = _repeatedDesigns.any(
      (d) => !d.isDeleted && d.identityKey == entry.identityKey,
    );
    if (isDup) return null;

    _repeatedDesigns.add(entry);
    await _storage.saveRepeatedDesigns(_repeatedDesigns);
    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: entry.id,
      entityTitle: 'REPEATED DESIGN: ${entry.designNo} (${entry.partyName})',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Added Repeated Design ${entry.designNo} (${entry.size.isEmpty ? '-' : entry.size}) @ ₹${entry.fixedRate} for ${entry.partyName}',
    );
    notifyListeners();
    return entry;
  }

  Future<bool> updateRepeatedDesign(RepeatedDesign updated) async {
    final idx = _repeatedDesigns.indexWhere((d) => d.id == updated.id);
    if (idx == -1) return false;
    final clean = updated.copyWith(
      partyName: updated.partyName.trim(),
      designNo: updated.designNo.trim(),
      size: updated.size.trim(),
      description: updated.description.trim(),
      updatedAt: DateTime.now(),
    );
    final isDup = _repeatedDesigns.any(
      (d) =>
          !d.isDeleted &&
          d.id != clean.id &&
          d.identityKey == clean.identityKey,
    );
    if (isDup) return false;

    _repeatedDesigns[idx] = clean;
    await _storage.saveRepeatedDesigns(_repeatedDesigns);
    await logAction(
      action: AuditAction.update,
      entityType: AuditEntityType.challan,
      entityId: clean.id,
      entityTitle: 'REPEATED DESIGN UPDATED: ${clean.designNo}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Updated Repeated Design ${clean.designNo} (${clean.partyName}) @ ₹${clean.fixedRate}',
    );
    notifyListeners();
    return true;
  }

  Future<void> deleteRepeatedDesign(String id) async {
    final idx = _repeatedDesigns.indexWhere((d) => d.id == id);
    if (idx == -1) return;
    final target = _repeatedDesigns[idx];
    if (target.isDeleted) return;
    _repeatedDesigns[idx] = target.copyWith(
      isDeleted: true,
      deletedAt: DateTime.now(),
    );
    await _storage.saveRepeatedDesigns(_repeatedDesigns);
    await logAction(
      action: AuditAction.softDelete,
      entityType: AuditEntityType.challan,
      entityId: target.id,
      entityTitle: 'REPEATED DESIGN TRASHED: ${target.designNo}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Moved Repeated Design ${target.designNo} (${target.partyName}) to Recycle Bin',
    );
    notifyListeners();
  }

  Future<void> deleteMultipleRepeatedDesigns(List<String> ids) async {
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    final now = DateTime.now();
    int count = 0;
    for (int i = 0; i < _repeatedDesigns.length; i++) {
      final d = _repeatedDesigns[i];
      if (idSet.contains(d.id) && !d.isDeleted) {
        _repeatedDesigns[i] = d.copyWith(isDeleted: true, deletedAt: now);
        count++;
      }
    }
    if (count == 0) return;
    await _storage.saveRepeatedDesigns(_repeatedDesigns);
    await logAction(
      action: AuditAction.softDelete,
      entityType: AuditEntityType.challan,
      entityId: 'bulk_rd_$count',
      entityTitle: 'BULK REPEATED DESIGNS TRASHED ($count)',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Moved $count Repeated Designs to Recycle Bin',
    );
    notifyListeners();
  }

  Future<void> restoreRepeatedDesign(String id) async {
    final idx = _repeatedDesigns.indexWhere((d) => d.id == id);
    if (idx == -1) return;
    final target = _repeatedDesigns[idx];
    if (!target.isDeleted) return;
    _repeatedDesigns[idx] = target.copyWith(
      isDeleted: false,
      clearDeletedAt: true,
    );
    await _storage.saveRepeatedDesigns(_repeatedDesigns);
    await logAction(
      action: AuditAction.restore,
      entityType: AuditEntityType.challan,
      entityId: target.id,
      entityTitle: 'REPEATED DESIGN RESTORED: ${target.designNo}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Restored Repeated Design ${target.designNo} (${target.partyName})',
    );
    notifyListeners();
  }

  Future<void> permanentlyDeleteRepeatedDesign(String id) async {
    final idx = _repeatedDesigns.indexWhere((d) => d.id == id);
    if (idx == -1) return;
    final removed = _repeatedDesigns.removeAt(idx);
    await _storage.saveRepeatedDesigns(_repeatedDesigns);
    await logAction(
      action: AuditAction.permanentDelete,
      entityType: AuditEntityType.challan,
      entityId: removed.id,
      entityTitle: 'REPEATED DESIGN PERMANENTLY DELETED: ${removed.designNo}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description:
          'Permanently deleted Repeated Design ${removed.designNo} (${removed.partyName})',
    );
    notifyListeners();
  }
}

