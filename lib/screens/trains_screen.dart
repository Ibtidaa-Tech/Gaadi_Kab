import 'package:flutter/material.dart';

import '../kit/widgets.dart';
import '../l10n/strings.dart';
import 'common.dart';

/// Long-distance trains stay with the railways: their sites have the live
/// answers, and GaadiTime does not copy them.
class TrainsScreen extends StatelessWidget {
  const TrainsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    Widget link(IconData i, String title, String sub, String url) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () => openUrl(url),
        child: Row(
          children: <Widget>[
            Icon(i),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Note(sub),
                ],
              ),
            ),
            const Icon(Icons.north_east, size: 18),
          ],
        ),
      ),
    );
    return ToolPage(
      title: tr(
        'Long-distance trains',
        'लंबी दूरी की ट्रेनें',
        'لمبی دوری کی ٹرینیں',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Note(
            tr(
              'These open the official websites of Indian Railways. GaadiTime is not part of Indian Railways or IRCTC and sells no tickets.',
              'ये भारतीय रेल की सरकारी वेबसाइटें खोलते हैं। GaadiTime भारतीय रेल या IRCTC का हिस्सा नहीं है और टिकट नहीं बेचता।',
              'یہ بھارتی ریل کی سرکاری ویب سائٹیں کھولتے ہیں۔ GaadiTime بھارتی ریل یا IRCTC کا حصہ نہیں ہے اور ٹکٹ نہیں بیچتا۔',
            ),
          ),
          const SizedBox(height: 14),
          link(
            Icons.access_time,
            tr('Where is my train', 'मेरी ट्रेन कहाँ है', 'میری ٹرین کہاں ہے'),
            tr(
              'Live running, trains between stations, station boards',
              'लाइव स्थिति, स्टेशनों के बीच ट्रेनें, स्टेशन बोर्ड',
              'لائیو صورتِ حال، اسٹیشنوں کے بیچ ٹرینیں، اسٹیشن بورڈ',
            ),
            'https://enquiry.indianrail.gov.in/mntes/',
          ),
          link(
            Icons.confirmation_number_outlined,
            tr('PNR status', 'PNR स्थिति', 'PNR کی حالت'),
            tr(
              'Is my ticket confirmed?',
              'मेरा टिकट कन्फ़र्म हुआ?',
              'کیا میرا ٹکٹ کنفرم ہوا؟',
            ),
            'https://www.indianrail.gov.in/enquiry/PNR/PnrEnquiry.html',
          ),
          link(
            Icons.event_seat_outlined,
            tr('Book a ticket', 'टिकट बुक करें', 'ٹکٹ بک کریں'),
            tr('IRCTC', 'IRCTC', 'IRCTC'),
            'https://www.irctc.co.in/nget/train-search',
          ),
          link(
            Icons.call_outlined,
            tr(
              'Railway helpline 139',
              'रेलवे हेल्पलाइन 139',
              'ریلوے ہیلپ لائن 139',
            ),
            tr(
              'Enquiry, safety and complaints, day and night',
              'पूछताछ, सुरक्षा और शिकायत, दिन-रात',
              'پوچھ گچھ، حفاظت اور شکایت، دن رات',
            ),
            'tel:139',
          ),
        ],
      ),
    );
  }
}
