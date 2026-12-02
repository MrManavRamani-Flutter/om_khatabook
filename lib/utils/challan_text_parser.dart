import '../models/party.dart';

/// Structured result extracted purely with deterministic Dart rules (no AI)
/// from raw OCR text of a challan or tax invoice image.
class ParsedChallanData {
  final DateTime? date;
  final String? challanNo;
  final Party? matchedParty;
  final String? partyName;
  final double? challanAmount;
  final String? gstBillNo;
  final double? gstAmount;
  final double? gstPercentage;
  final bool hasGst;
  final String? designNo;
  final String rawText;

  const ParsedChallanData({
    this.date,
    this.challanNo,
    this.matchedParty,
    this.partyName,
    this.challanAmount,
    this.gstBillNo,
    this.gstAmount,
    this.gstPercentage,
    this.hasGst = false,
    this.designNo,
    required this.rawText,
  });

  bool get hasAnyField =>
      date != null ||
      (challanNo != null && challanNo!.isNotEmpty) ||
      (partyName != null && partyName!.isNotEmpty) ||
      challanAmount != null ||
      (gstBillNo != null && gstBillNo!.isNotEmpty) ||
      (designNo != null && designNo!.isNotEmpty);
}

/// Pure-coding (Regex + Rule + Fuzzy Party Matching) parser for Challan & Tax Invoice OCR text.
class ChallanTextParser {
  ChallanTextParser._();

  static ParsedChallanData parse(
    String rawText, {
    required List<Party> parties,
  }) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final date = _extractDate(lines, rawText);
    final challanNo = _extractChallanNo(lines, rawText);
    final invoiceNo = _extractInvoiceNo(lines, rawText);
    final hasGst = _detectGst(rawText, invoiceNo);
    final amounts = _extractAmounts(lines, rawText, hasGst: hasGst);
    final designNo = _extractDesignNo(lines);
    final partyResult = _extractParty(lines, rawText, parties);

    final resolvedChallanNo = (challanNo != null && challanNo.isNotEmpty)
        ? challanNo
        : invoiceNo;

    return ParsedChallanData(
      date: date,
      challanNo: resolvedChallanNo,
      matchedParty: partyResult.$1,
      partyName: partyResult.$2,
      challanAmount: amounts.challanAmount,
      gstBillNo: invoiceNo,
      gstAmount: amounts.gstAmount,
      gstPercentage: amounts.gstPercentage,
      hasGst: hasGst || (amounts.gstAmount != null && amounts.gstAmount! > 0),
      designNo: designNo,
      rawText: rawText,
    );
  }

  static DateTime? _extractDate(List<String> lines, String rawText) {
    // 1. Prefer explicitly labeled Invoice Date / Challan Date / Date (skip Due Date)
    final labeledRegex = RegExp(
      r'(?:Invoice\s*Date|Challan\s*Date|Bill\s*Date|\bDate)\s*[:\-]?\s*(\d{1,2}[\/\-\.]\d{1,2}[\/\-\.]\d{2,4})',
      caseSensitive: false,
    );
    for (final line in lines) {
      if (line.toLowerCase().contains('due')) continue;
      final m = labeledRegex.firstMatch(line);
      if (m != null) {
        final parsed = _parseDateToken(m.group(1)!);
        if (parsed != null) return parsed;
      }
    }

    // 2. Fallback: any dd/MM/yyyy or dd-MM-yyyy in non-due lines
    final anyDateRegex = RegExp(r'\b(\d{1,2}[\/\-\.]\d{1,2}[\/\-\.]\d{2,4})\b');
    for (final line in lines) {
      if (line.toLowerCase().contains('due')) continue;
      final m = anyDateRegex.firstMatch(line);
      if (m != null) {
        final parsed = _parseDateToken(m.group(1)!);
        if (parsed != null) return parsed;
      }
    }

    // 3. Last resort across full text
    final m = anyDateRegex.firstMatch(rawText);
    if (m != null) {
      return _parseDateToken(m.group(1)!);
    }
    return null;
  }

  static DateTime? _parseDateToken(String token) {
    final parts = token.split(RegExp(r'[\/\-\.]'));
    if (parts.length != 3) return null;
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    var year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;
    if (year < 100) year += 2000;
    if (month < 1 || month > 12 || day < 1 || day > 31 || year < 2000 || year > 2100) {
      return null;
    }
    try {
      return DateTime(year, month, day);
    } catch (_) {
      return null;
    }
  }

  static String? _extractChallanNo(List<String> lines, String rawText) {
    final regex = RegExp(
      r'(?:Challan\s*No\.?|Ch\.?\s*No\.?|Challan\s*#)\s*[:\-]?\s*([A-Za-z0-9][A-Za-z0-9\-\/]*)',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = regex.firstMatch(line);
      if (m != null) {
        final val = m.group(1)!.trim();
        if (val.isNotEmpty && !_isLabelNoise(val)) return val;
      }
    }
    final m = regex.firstMatch(rawText);
    if (m != null) {
      final val = m.group(1)!.trim();
      if (val.isNotEmpty && !_isLabelNoise(val)) return val;
    }
    return null;
  }

  static String? _extractInvoiceNo(List<String> lines, String rawText) {
    final regex = RegExp(
      r'(?:Invoice\s*No\.?|Inv\.?\s*No\.?|Bill\s*No\.?)\s*[:\-]?\s*([A-Za-z0-9][A-Za-z0-9\-\/]*)',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = regex.firstMatch(line);
      if (m != null) {
        final val = m.group(1)!.trim();
        if (val.isNotEmpty && !_isLabelNoise(val)) return val;
      }
    }
    final m = regex.firstMatch(rawText);
    if (m != null) {
      final val = m.group(1)!.trim();
      if (val.isNotEmpty && !_isLabelNoise(val)) return val;
    }
    return null;
  }

  static bool _detectGst(String rawText, String? invoiceNo) {
    if (invoiceNo != null && invoiceNo.isNotEmpty) return true;
    final lower = rawText.toLowerCase();
    return lower.contains('tax invoice') ||
        lower.contains('cgst') ||
        lower.contains('sgst') ||
        lower.contains('igst') ||
        RegExp(r'\b\d{2}[A-Z]{5}\d{4}[A-Z][A-Z\d]Z[A-Z\d]\b').hasMatch(rawText);
  }

  static _ExtractedAmounts _extractAmounts(
    List<String> lines,
    String rawText, {
    required bool hasGst,
  }) {
    double? grossAmt;
    double? totalAmt;
    double? cgst;
    double? sgst;
    double? igst;
    double? gstPct;

    // 1. Tax Invoice explicit fields (Gross Amt, CGST, SGST, IGST, Total Amt)
    final grossRegex = RegExp(
      r'Gross\s*Amt\.?\s*[:\-]?\s*(?:₹|Rs\.?)?\s*([\d,]+\.\d{2}|\d[\d,]*)',
      caseSensitive: false,
    );
    final totalAmtRegex = RegExp(
      r'Total\s*Amt\.?\s*[:\-]?\s*(?:₹|Rs\.?)?\s*([\d,]+\.\d{2}|\d[\d,]*)',
      caseSensitive: false,
    );
    final cgstRegex = RegExp(r'CGST\s*[:\-]?\s*([\d,]+\.\d{2})', caseSensitive: false);
    final sgstRegex = RegExp(r'SGST\s*[:\-]?\s*([\d,]+\.\d{2})', caseSensitive: false);
    final igstRegex = RegExp(r'IGST\s*[:\-]?\s*([\d,]+\.\d{2})', caseSensitive: false);
    final gstPctRegex = RegExp(r'\b(5|12|18|28)\s*%');

    for (final line in lines) {
      grossAmt ??= _parseMoney(grossRegex.firstMatch(line)?.group(1));
      totalAmt ??= _parseMoney(totalAmtRegex.firstMatch(line)?.group(1));
      cgst ??= _parseMoney(cgstRegex.firstMatch(line)?.group(1));
      sgst ??= _parseMoney(sgstRegex.firstMatch(line)?.group(1));
      igst ??= _parseMoney(igstRegex.firstMatch(line)?.group(1));
      if (gstPct == null) {
        final pm = gstPctRegex.firstMatch(line);
        if (pm != null) gstPct = double.tryParse(pm.group(1)!);
      }
    }

    double? gstAmount;
    if ((cgst ?? 0) > 0 || (sgst ?? 0) > 0 || (igst ?? 0) > 0) {
      gstAmount = (cgst ?? 0) + (sgst ?? 0) + (igst ?? 0);
    }

    if (grossAmt != null && grossAmt > 0) {
      return _ExtractedAmounts(
        challanAmount: grossAmt,
        gstAmount: gstAmount,
        gstPercentage: gstPct,
      );
    }

    if (totalAmt != null && totalAmt > 0) {
      final base = (gstAmount != null && totalAmt > gstAmount)
          ? (totalAmt - gstAmount)
          : totalAmt;
      return _ExtractedAmounts(
        challanAmount: base,
        gstAmount: gstAmount,
        gstPercentage: gstPct,
      );
    }

    // 2. Sales Challan total (e.g. "₹ 8748.00", "Total 5 110.000 59500.00")
    // Guard: ignore 3-decimal numbers like "1203.190" / "334.000" (Qty totals in Bhagwati Jari).
    final currencyTwoDecimal = RegExp(r'(?:₹|Rs\.?)\s*([\d,]+\.\d{2})\b', caseSensitive: false);
    for (var i = lines.length - 1; i >= 0; i--) {
      final line = lines[i];
      final m = currencyTwoDecimal.firstMatch(line);
      if (m != null) {
        final amt = _parseMoney(m.group(1));
        if (amt != null && amt > 0) {
          return _ExtractedAmounts(challanAmount: amt);
        }
      }
    }

    // 3. Line containing "Total" with a 2-decimal number (pick the last 2-decimal number on that line)
    final twoDecimal = RegExp(r'\b([\d,]+\.\d{2})\b');
    for (var i = lines.length - 1; i >= 0; i--) {
      final line = lines[i];
      if (!line.toLowerCase().contains('total')) continue;
      // Make sure it's not a 3-decimal Qty total like 1203.190
      final matches = twoDecimal.allMatches(line).where((m) {
        final end = m.end;
        // Ensure not followed by another digit (which would be 3+ decimals)
        return end >= line.length || !RegExp(r'\d').hasMatch(line[end]);
      }).toList();
      if (matches.isNotEmpty) {
        final amt = _parseMoney(matches.last.group(1));
        if (amt != null && amt > 0) {
          return _ExtractedAmounts(challanAmount: amt);
        }
      }
    }

    return const _ExtractedAmounts();
  }

  static double? _parseMoney(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.replaceAll(',', '').trim();
    return double.tryParse(cleaned);
  }

  static String? _extractDesignNo(List<String> lines) {
    final regex = RegExp(
      r'(?:Design\s*No\.?|D\.?\s*No\.?|Shade\s*No\.?)\s*[:\-]?\s*([A-Za-z0-9][A-Za-z0-9\-\/]*)',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = regex.firstMatch(line);
      if (m != null) {
        final val = m.group(1)!.trim();
        if (val.isNotEmpty && !_isLabelNoise(val)) return val;
      }
    }
    return null;
  }

  static (Party?, String?) _extractParty(
    List<String> lines,
    String rawText,
    List<Party> parties,
  ) {
    final normText = _normalize(rawText);

    // 1. Match against user's registered parties (longest/best match wins).
    Party? bestParty;
    int bestScore = 0;

    for (final party in parties) {
      if (party.isDeleted) continue;
      final normParty = _normalize(party.name);
      if (normParty.length < 3) continue;

      if (normText.contains(normParty)) {
        final score = normParty.length * 10;
        if (score > bestScore) {
          bestScore = score;
          bestParty = party;
        }
        continue;
      }

      // Token overlap check (handles slight OCR typos or parenthetical suffixes)
      final tokens = normParty
          .split(' ')
          .where((t) => t.length >= 3)
          .toList();
      if (tokens.length >= 2) {
        final matchedTokens = tokens.where((t) => normText.contains(t)).length;
        if (matchedTokens == tokens.length ||
            (tokens.length >= 3 && matchedTokens >= tokens.length - 1)) {
          final score = matchedTokens * 12;
          if (score > bestScore) {
            bestScore = score;
            bestParty = party;
          }
        }
      }
    }

    if (bestParty != null) {
      return (bestParty, bestParty.name);
    }

    // 2. Fallback: extract "M/s : ..." or "Name : ..." (skipping own company "OM MAVTAR...")
    final msRegex = RegExp(
      r'(?:M\/s\.?|Details\s*of\s*Receiver.*?Name)\s*[:\-]?\s*([A-Za-z][A-Za-z0-9\s&\.\(\)\-]{2,})',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = msRegex.firstMatch(line);
      if (m != null) {
        final candidate = m.group(1)!.trim();
        if (!_isOwnCompany(candidate) && !_isLabelNoise(candidate)) {
          return (null, candidate);
        }
      }
    }

    // 3. Fallback: top header company name (e.g. KHUSHI FASHION, TRIVA BEADS, BHAGWATI JARI)
    for (final line in lines.take(6)) {
      final upper = line.toUpperCase();
      if (upper.contains('TAX INVOICE') ||
          upper.contains('SALES CHALLAN') ||
          upper.contains('GANESHAY') ||
          upper.length < 4 ||
          RegExp(r'^\d').hasMatch(upper)) {
        continue;
      }
      if (!_isOwnCompany(line)) {
        return (null, line);
      }
    }

    return (null, null);
  }

  static bool _isOwnCompany(String name) {
    final norm = _normalize(name);
    return norm.contains('OM MAVTAR') || norm.contains('OMMAVTAR');
  }

  static bool _isLabelNoise(String val) {
    final lower = val.toLowerCase();
    return const {
      'date',
      'time',
      'qty',
      'rate',
      'amount',
      'amt',
      'no',
      'original',
      'challan',
    }.contains(lower);
  }

  static String _normalize(String input) {
    return input
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

class _ExtractedAmounts {
  final double? challanAmount;
  final double? gstAmount;
  final double? gstPercentage;

  const _ExtractedAmounts({
    this.challanAmount,
    this.gstAmount,
    this.gstPercentage,
  });
}

