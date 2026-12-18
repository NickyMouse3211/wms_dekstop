enum PrinterAvailability {
  checking,
  ready,
  submitted,
  queueAvailable,
  offline,
  notConfigured,
  unknown,
}

class PrinterConnectionStatus {
  const PrinterConnectionStatus(this.availability, this.message);
  final PrinterAvailability availability;
  final String message;
  bool get canSubmit =>
      ready || availability == PrinterAvailability.queueAvailable;
  bool get ready =>
      availability == PrinterAvailability.ready ||
      availability == PrinterAvailability.submitted;
}
