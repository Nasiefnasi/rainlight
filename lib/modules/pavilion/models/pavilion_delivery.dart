import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../models/domain.dart';

/// English design content and navigation for the Afterlight demo assignment.
class PavilionBook {
  final Map<String, dynamic> screens;
  const PavilionBook(this.screens);

  static PavilionBook? loaded;
  static final Future<PavilionBook> bundled = rootBundle
      .loadString('assets/pavilion/workflow.json')
      .then(
        (value) =>
            loaded = PavilionBook(jsonDecode(value) as Map<String, dynamic>),
      );

  Map<String, dynamic> screen(String key) =>
      screens[key] as Map<String, dynamic>;
}

enum DeliveryPhase {
  assigned,
  pdfAttached,
  teamReview,
  brandingReview,
  clientPdfReview,
  pdfRevision,
  pdfApproved,
  cadAttached,
  clientCadReview,
  cadRevision,
  complete,
}

/// The checkpoint names match the bundled Figma states. The two revision
/// numbers travel with the approval so a decision cannot apply to a newer file.
class DeliveryCheckpoint {
  final String key;
  final DeliveryPhase phase;
  final int pdf, cad;
  const DeliveryCheckpoint._(this.key, this.phase, this.pdf, this.cad);
  static const assigned = DeliveryCheckpoint._(
    'brief',
    DeliveryPhase.assigned,
    1,
    1,
  );

  static DeliveryCheckpoint? parse(String? key) {
    if (key == null) return null;
    if (key == 'brief') return assigned;
    if (const {'teamChanges', 'brandChanges', 'pdfChanges'}.contains(key)) {
      return DeliveryCheckpoint._(key, DeliveryPhase.pdfRevision, 1, 1);
    }
    final match =
        RegExp(
          r'^(pdfReady|teamWait|brandWait|pdfWait|pdfOK)([12])$',
        ).firstMatch(key) ??
        RegExp(
          r'^(cadFile|cadWait|cadChanges|done)([12])([12])$',
        ).firstMatch(key);
    if (match == null) return null;
    final phase = const {
      'pdfReady': DeliveryPhase.pdfAttached,
      'teamWait': DeliveryPhase.teamReview,
      'brandWait': DeliveryPhase.brandingReview,
      'pdfWait': DeliveryPhase.clientPdfReview,
      'pdfOK': DeliveryPhase.pdfApproved,
      'cadFile': DeliveryPhase.cadAttached,
      'cadWait': DeliveryPhase.clientCadReview,
      'cadChanges': DeliveryPhase.cadRevision,
      'done': DeliveryPhase.complete,
    }[match[1]]!;
    return DeliveryCheckpoint._(
      key,
      phase,
      int.parse(match[2]!),
      match.groupCount == 3 ? int.parse(match[3]!) : 1,
    );
  }

  int get percent => switch (phase) {
    DeliveryPhase.assigned || DeliveryPhase.pdfRevision => 0,
    DeliveryPhase.pdfAttached || DeliveryPhase.teamReview => 20,
    DeliveryPhase.brandingReview => 40,
    DeliveryPhase.clientPdfReview => 60,
    DeliveryPhase.complete => 100,
    _ => 80,
  };

  Role? get actor => switch (phase) {
    DeliveryPhase.teamReview => Role.teamLeader,
    DeliveryPhase.brandingReview => Role.graphicDesigner,
    DeliveryPhase.clientPdfReview ||
    DeliveryPhase.clientCadReview => Role.client,
    DeliveryPhase.complete => null,
    _ => Role.designer3d,
  };

  String entry(Role? viewer) {
    if (phase == DeliveryPhase.complete) return key;
    if (viewer == null) return key;
    if (viewer == actor) {
      return switch (phase) {
        DeliveryPhase.teamReview => 'teamReview$pdf',
        DeliveryPhase.brandingReview => 'brandReview$pdf',
        DeliveryPhase.clientPdfReview => 'inbox_pdf$pdf',
        DeliveryPhase.clientCadReview => 'inbox_cad$pdf$cad',
        DeliveryPhase.pdfApproved => 'cadPrep$pdf',
        _ => key,
      };
    }
    if (viewer == Role.designer3d) return 'status_$key';
    return 'waiting';
  }

  /// Only the current owner can advance a submitted revision. Preview mode
  /// passes a null viewer to demonstrate the same role handoffs on one device.
  bool permits(String from, String to, Role? viewer) {
    if (viewer != null && viewer != actor) return false;
    return switch (phase) {
      DeliveryPhase.assigned => from == 'pdfPick1' && to == 'pdfReady1',
      DeliveryPhase.pdfRevision => from == 'pdfPick2' && to == 'pdfReady2',
      DeliveryPhase.pdfAttached => from == key && to == 'teamWait$pdf',
      DeliveryPhase.teamReview =>
        from == 'teamReview$pdf' &&
            (to == 'brandWait$pdf' || (pdf == 1 && to == 'teamChanges')),
      DeliveryPhase.brandingReview =>
        from == 'brandReview$pdf' &&
            (to == 'pdfWait$pdf' || (pdf == 1 && to == 'brandChanges')),
      DeliveryPhase.clientPdfReview =>
        from == 'clientPdf$pdf' &&
            (to == 'pdfOK$pdf' || (pdf == 1 && to == 'pdfChanges')),
      DeliveryPhase.pdfApproved =>
        from == 'cadPick${pdf}1' && to == 'cadFile${pdf}1',
      DeliveryPhase.cadRevision =>
        from == 'cadPick${pdf}2' && to == 'cadFile${pdf}2',
      DeliveryPhase.cadAttached => from == key && to == 'cadWait$pdf$cad',
      DeliveryPhase.clientCadReview =>
        from == 'clientCad$pdf$cad' &&
            (to == 'done$pdf$cad' || (cad == 1 && to == 'cadChanges${pdf}1')),
      DeliveryPhase.complete => false,
    };
  }
}
