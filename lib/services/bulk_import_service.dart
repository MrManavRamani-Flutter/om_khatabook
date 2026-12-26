import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:uuid/uuid.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../models/payment_receive_entry.dart';
import '../utils/formatters.dart';

enum BulkImportType { challan, paymentReceive }

class ChallanImportPreview {
  final List<ChallanEntry> validEntries;
  final List<String> missingParties;
  final int duplicateSkipped;
  final List<String> errors;

  const ChallanImportPreview({
    required this.validEntries,
    required this.missingParties,
    required this.duplicateSkipped,
    required this.errors,
  });
}

class PaymentReceiveImportPreview {
  final List<PaymentReceiveEntry> validEntries;
  final int duplicateSkipped;
  final List<String> errors;

  const PaymentReceiveImportPreview({
    required this.validEntries,
    required this.duplicateSkipped,
    required this.errors,
  });
}

class BulkImportService {
  static const _uuid = Uuid();

  static String sampleChallanCsv() =>
      'Date,Challan No,Party Name,Design No,Description,Qty,Rate,Amount,GST Bill No,Notes\n'
      '26/12/2026,1001,AAYUSH FABRICS RRTM,16014,Embroidery Work,100,150,15000,OM-101,Sample challan\n';

  static String samplePaymentReceiveCsv() =>
      'Received Date,Mode,Received Chq No,Received Bank,Received Chq Amt,Party Name,GST Bill No,Bill Amt,Dis %,TDS %,Deposit Date,Deposit Chq No,Deposit Bank,Firm,Notes\n'
      '26/12/2026,Cheque,458120,HDFC BANK,10000,AAYUSH FABRICS RRTM,OM-101,10000,5,1,27/12/2026,458120,HDFC BANK,OM,Sample receive\n';

  /// Parses CSV or Excel (.xlsx/.xls) bytes into a normalized list of rows.
  static List<List<String>> parseTableRows(Uint8List bytes, String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) {
      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isEmpty) return const [];
      final sheet = excel.tables.values.first;
      final rows = <List<String>>[];
      for (final row in sheet.rows) {
        final strRow = row.map((cell) {
          final v = cell?.value;
          if (v == null) return '';
          if (v is DateCellValue) {
            return '${v.day.toString().padLeft(2, '0')}/${v.month.toString().padLeft(2, '0')}/${v.year}';
          }
          if (v is DateTimeCellValue) {
            return '${v.day.toString().padLeft(2, '0')}/${v.month.toString().padLeft(2, '0')}/${v.year}';
          }
          return v.toString().trim();
        }).toList();
        if (strRow.any((s) => s.isNotEmpty)) {
          rows.add(strRow);
        }
      }
      return rows;
    }

    // CSV parsing (RFC-4180 aware for quoted commas)
    final text = utf8.decode(bytes, allowMalformed: true);
    final lines = const LineSplitter().convert(text);
    final rows = <List<String>>[];
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      rows.add(_splitCsvLine(line));
    }
    return rows;
  }

  static List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        result.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    result.add(buf.toString().trim());
    return result;
  }

  static DateTime? _parseDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final slashOrDash = RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{2,4})$').firstMatch(s);
    if (slashOrDash != null) {
      final d = int.parse(slashOrDash.group(1)!);
      final m = int.parse(slashOrDash.group(2)!);
      var y = int.parse(slashOrDash.group(3)!);
      if (y < 100) y += 2000;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }
    return DateTime.tryParse(s);
  }

  static double _parseNum(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9.\-]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }

  static int _findCol(List<String> headers, List<String> aliases) {
    for (int i = 0; i < headers.length; i++) {
      final h = headers[i].toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      for (final a in aliases) {
        if (h == a || h.contains(a)) return i;
      }
    }
    return -1;
  }

  static String _cell(List<String> row, int idx) {
    if (idx < 0 || idx >= row.length) return '';
    return row[idx].trim();
  }

  static ChallanImportPreview parseChallanImport({
    required Uint8List bytes,
    required String fileName,
    required List<ChallanEntry> existingChallans,
    required List<Party> existingParties,
  }) {
    final rows = parseTableRows(bytes, fileName);
    if (rows.length < 2) {
      return const ChallanImportPreview(
        validEntries: [],
        missingParties: [],
        duplicateSkipped: 0,
        errors: ['File has no data rows (needs a header row + at least 1 data row).'],
      );
    }

    final headers = rows.first;
    final dateIdx = _findCol(headers, ['date', 'challandate']);
    final chNoIdx = _findCol(headers, ['challanno', 'chno', 'challan']);
    final partyIdx = _findCol(headers, ['partyname', 'party']);
    final designIdx = _findCol(headers, ['designno', 'design']);
    final descIdx = _findCol(headers, ['description', 'desc', 'item']);
    final qtyIdx = _findCol(headers, ['qty', 'quantity']);
    final rateIdx = _findCol(headers, ['rate', 'price']);
    final amtIdx = _findCol(headers, ['amount', 'challanamt', 'finalamt', 'amt']);
    final gstBillIdx = _findCol(headers, ['gstbillno', 'gstbill', 'billno']);
    final notesIdx = _findCol(headers, ['notes', 'remark', 'remarks']);

    if (partyIdx == -1 || chNoIdx == -1) {
      return const ChallanImportPreview(
        validEntries: [],
        missingParties: [],
        duplicateSkipped: 0,
        errors: ['Required columns missing: need at least "Challan No" and "Party Name".'],
      );
    }

    final partyByLower = <String, Party>{
      for (final p in existingParties) p.name.trim().toLowerCase(): p,
    };
    final existingKeys = <String>{
      for (final c in existingChallans)
        '${Formatters.date(c.date)}|${c.partyName.trim().toLowerCase()}|${c.challanNo.trim().toLowerCase()}',
    };

    final valid = <ChallanEntry>[];
    final missingParties = <String>{};
    final errors = <String>[];
    int dupCount = 0;

    for (int r = 1; r < rows.length; r++) {
      final row = rows[r];
      final partyName = _cell(row, partyIdx);
      final chNo = _cell(row, chNoIdx);
      if (partyName.isEmpty || chNo.isEmpty) {
        errors.add('Row ${r + 1}: Missing Party Name or Challan No.');
        continue;
      }

      final date = _parseDate(_cell(row, dateIdx)) ?? DateTime.now();
      final key = '${Formatters.date(date)}|${partyName.toLowerCase()}|${chNo.toLowerCase()}';
      if (!existingKeys.add(key)) {
        dupCount++;
        continue;
      }

      final qty = _parseNum(_cell(row, qtyIdx));
      final rate = _parseNum(_cell(row, rateIdx));
      var amt = _parseNum(_cell(row, amtIdx));
      if (amt <= 0 && qty > 0 && rate > 0) {
        amt = double.parse((qty * rate).toStringAsFixed(2));
      }

      final design = _cell(row, designIdx);
      final desc = _cell(row, descIdx);
      final gstBill = _cell(row, gstBillIdx);
      final notes = _cell(row, notesIdx);

      final matchedParty = partyByLower[partyName.toLowerCase()];
      if (matchedParty == null) {
        missingParties.add(partyName);
      }

      final item = ChallanLineItem(
        designNo: design,
        description: desc,
        qty: qty,
        rate: rate,
        amount: amt,
      );

      valid.add(
        ChallanEntry(
          id: _uuid.v4(),
          date: date,
          challanNo: chNo,
          partyId: matchedParty?.id ?? 'pending_${partyName.toLowerCase()}',
          partyName: matchedParty?.name ?? partyName,
          designNo: design,
          description: desc,
          qty: qty,
          rate: rate,
          items: [item],
          challanAmount: amt,
          finalAmount: amt,
          gstBillNo: gstBill,
          paymentOption: PaymentOption.cash,
          notes: notes,
          createdAt: DateTime.now(),
        ),
      );
    }

    return ChallanImportPreview(
      validEntries: valid,
      missingParties: missingParties.toList(),
      duplicateSkipped: dupCount,
      errors: errors,
    );
  }

  static PaymentReceiveImportPreview parsePaymentReceiveImport({
    required Uint8List bytes,
    required String fileName,
    required List<PaymentReceiveEntry> existingEntries,
  }) {
    final rows = parseTableRows(bytes, fileName);
    if (rows.length < 2) {
      return const PaymentReceiveImportPreview(
        validEntries: [],
        duplicateSkipped: 0,
        errors: ['File has no data rows (needs a header row + at least 1 data row).'],
      );
    }

    final headers = rows.first;
    final dateIdx = _findCol(headers, ['receiveddate', 'aaveldate', 'date']);
    final modeIdx = _findCol(headers, ['mode', 'paymentmode']);
    final aavelChqIdx = _findCol(headers, ['receivedchqno', 'aavelchqno', 'chqno', 'chequeno']);
    final aavelBankIdx = _findCol(headers, ['receivedbank', 'aavelbank', 'bankname', 'bank']);
    final aavelChqAmtIdx = _findCol(headers, ['receivedchqamt', 'aavelchqamt', 'chqamt', 'chequeamount']);
    final partyIdx = _findCol(headers, ['partyname', 'party']);
    final gstBillIdx = _findCol(headers, ['gstbillno', 'gstbill', 'billno']);
    final billAmtIdx = _findCol(headers, ['billamt', 'billamount', 'amount', 'amt']);
    final disPctIdx = _findCol(headers, ['dis', 'discount']);
    final tdsIdx = _findCol(headers, ['tds', 'tdspct', 'tdsamt']);
    final gaiDateIdx = _findCol(headers, ['depositdate', 'gaidate']);
    final gaiChqIdx = _findCol(headers, ['depositchqno', 'gaichqno', 'gaichq']);
    final gaiBankIdx = _findCol(headers, ['depositbank', 'gaibank']);
    final firmIdx = _findCol(headers, ['firm', 'firmname']);
    final notesIdx = _findCol(headers, ['notes', 'remark', 'remarks']);

    if (partyIdx == -1 || billAmtIdx == -1) {
      return const PaymentReceiveImportPreview(
        validEntries: [],
        duplicateSkipped: 0,
        errors: ['Required columns missing: need at least "Party Name" and "Bill Amt".'],
      );
    }

    final existingKeys = <String>{
      for (final e in existingEntries)
        '${Formatters.date(e.aavelDate)}|${e.partyName.trim().toLowerCase()}|${e.billAmount.toStringAsFixed(2)}',
    };

    final valid = <PaymentReceiveEntry>[];
    final errors = <String>[];
    int dupCount = 0;

    for (int r = 1; r < rows.length; r++) {
      final row = rows[r];
      final partyName = _cell(row, partyIdx);
      final billAmt = _parseNum(_cell(row, billAmtIdx));
      if (partyName.isEmpty || billAmt <= 0) {
        errors.add('Row ${r + 1}: Missing Party Name or invalid Bill Amt.');
        continue;
      }

      final aavelDate = _parseDate(_cell(row, dateIdx)) ?? DateTime.now();
      final key = '${Formatters.date(aavelDate)}|${partyName.toLowerCase()}|${billAmt.toStringAsFixed(2)}';
      if (!existingKeys.add(key)) {
        dupCount++;
        continue;
      }

      final modeRaw = _cell(row, modeIdx).toLowerCase();
      final isCash = modeRaw == 'cash';
      final disPctRaw = _parseNum(_cell(row, disPctIdx));
      final disPct = disPctIdx == -1 ? 5.0 : disPctRaw;
      final disAmt = double.parse((billAmt * (disPct / 100)).toStringAsFixed(2));
      final disNet = double.parse((billAmt - disAmt).toStringAsFixed(2));
      final gst5 = double.parse((disNet * 0.05).toStringAsFixed(2));
      final gstTotal = double.parse((disNet + gst5).toStringAsFixed(2));
      final tdsRaw = _parseNum(_cell(row, tdsIdx));
      final tdsApplied = tdsIdx != -1 && tdsRaw > 0;
      final tdsAmt = tdsApplied
          ? double.parse((disNet * (tdsRaw <= 10 ? tdsRaw / 100.0 : 0.01)).toStringAsFixed(2))
          : 0.0;
      final finalNet = double.parse((gstTotal - tdsAmt).clamp(0.0, double.infinity).toStringAsFixed(2));
      final firm = _cell(row, firmIdx).isEmpty ? 'OM' : _cell(row, firmIdx).toUpperCase();

      valid.add(
        PaymentReceiveEntry(
          id: _uuid.v4(),
          paymentMode: isCash ? 'cash' : 'cheque',
          aavelDate: aavelDate,
          aavelChqNo: isCash ? '' : _cell(row, aavelChqIdx),
          aavelBankName: isCash ? '' : _cell(row, aavelBankIdx),
          aavelChqAmount: isCash ? 0.0 : _parseNum(_cell(row, aavelChqAmtIdx)),
          partyName: partyName,
          gstBillNo: _cell(row, gstBillIdx),
          billAmount: billAmt,
          discountPct: disPct,
          discountAmount: disAmt,
          gaiDate: isCash ? null : _parseDate(_cell(row, gaiDateIdx)),
          gaiChqNo: isCash ? '' : _cell(row, gaiChqIdx),
          gaiBankName: isCash ? '' : _cell(row, gaiBankIdx),
          gstFivePctAmount: gst5,
          gstTotalAmount: gstTotal,
          tdsApplied: tdsApplied,
          tdsAmount: tdsAmt,
          finalNetAmount: finalNet,
          firmName: firm,
          notes: _cell(row, notesIdx),
          createdAt: DateTime.now(),
        ),
      );
    }

    return PaymentReceiveImportPreview(
      validEntries: valid,
      duplicateSkipped: dupCount,
      errors: errors,
    );
  }
}
