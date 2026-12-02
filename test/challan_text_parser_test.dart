import 'package:flutter_test/flutter_test.dart';
import 'package:om_khatabook/models/party.dart';
import 'package:om_khatabook/utils/challan_text_parser.dart';

void main() {
  final sampleParties = [
    Party(id: 'p1', name: 'KULDEVI KRUPA CREATION', createdAt: DateTime(2026, 1, 1)),
    Party(id: 'p2', name: 'KHUSHI FASHION', createdAt: DateTime(2026, 1, 1)),
    Party(id: 'p3', name: 'JAY KHODIYAR CREATION (PANKAJBHAI THESIYA)', createdAt: DateTime(2026, 1, 1)),
    Party(id: 'p4', name: 'BHAGWATI JARI', createdAt: DateTime(2026, 1, 1)),
  ];

  group('ChallanTextParser pure-coding OCR parsing', () {
    test('parses Swetayan Enterprise Tax Invoice format', () {
      const ocrText = '''
Tax Invoice
SWETAYAN ENTERPRISE
GSTIN : 24ACOVPM2409C1Z0
Invoice No : 17510
Invoice Date : 16-11-2026
Details of Receiver (Billed to)
Name : KULDEVI KRUPA CREATION
1 S. Silk Emb. 12 Cones 54026200 10.00 BOX 5% 366.00 0.00 3660.00
Gross Amt 3660.00
CGST 91.50
SGST 91.50
Total Amt 3843.00
''';

      final parsed = ChallanTextParser.parse(ocrText, parties: sampleParties);

      expect(parsed.date, DateTime(2026, 11, 16));
      expect(parsed.challanNo, '17510');
      expect(parsed.gstBillNo, '17510');
      expect(parsed.hasGst, isTrue);
      expect(parsed.matchedParty?.id, 'p1');
      expect(parsed.partyName, 'KULDEVI KRUPA CREATION');
      expect(parsed.challanAmount, 3660.0);
      expect(parsed.gstAmount, 183.0);
      expect(parsed.gstPercentage, 5.0);
    });

    test('parses Khushi Fashion Sales Challan format', () {
      const ocrText = '''
KHUSHI FASHION
SALES CHALLAN
M/s. : Om Mavtar Ceation
Challan No. : 1508
Date : 05/11/2026
1 L L CHIKKU cd 180.00 5.00 60.00 82.80 4968.00
.NO DYING GURANTEE. ₹ 8748.00
''';

      final parsed = ChallanTextParser.parse(ocrText, parties: sampleParties);

      expect(parsed.date, DateTime(2026, 11, 5));
      expect(parsed.challanNo, '1508');
      expect(parsed.hasGst, isFalse);
      expect(parsed.matchedParty?.id, 'p2');
      expect(parsed.challanAmount, 8748.0);
    });

    test('parses Triva Beads Sales Challan with Due Days & Net Wt', () {
      const ocrText = '''
TRIVA BEADS
SALES CHALLAN
M/s : JAY KHODIYAR CREATION(PANKAJBHAI THESIYA)
Ch. No. 3719
Date 25/11/2026
Due Days : 0
Total 5 110.000 59500.00
''';

      final parsed = ChallanTextParser.parse(ocrText, parties: sampleParties);

      expect(parsed.date, DateTime(2026, 11, 25));
      expect(parsed.challanNo, '3719');
      expect(parsed.matchedParty?.id, 'p3');
      expect(parsed.challanAmount, 59500.0);
    });

    test('parses Bhagwati Jari Challan without mistaking 3-decimal Qty total for amount', () {
      const ocrText = '''
BHAGWATI JARI
Challan
M/s. : OM MAVTAR SANYA
Ch. No. : 4060
Date : 01/11/2026
1 joli polistar 60.000
Total 1203.190
''';

      final parsed = ChallanTextParser.parse(ocrText, parties: sampleParties);

      expect(parsed.date, DateTime(2026, 11, 1));
      expect(parsed.challanNo, '4060');
      expect(parsed.matchedParty?.id, 'p4');
      expect(parsed.challanAmount, isNull);
    });
  });
}

