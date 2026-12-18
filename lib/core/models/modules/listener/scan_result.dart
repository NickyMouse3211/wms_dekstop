class ScanResult {
  const ScanResult(this.status, this.message, {this.path, this.paper});

  final int status;
  final String message;
  final String? path;
  final String? paper;

  bool get ok => status == 200;

  Map<String, Object?> toJson() => {
    'ok': ok,
    'message': message,
    if (paper != null) 'paper': paper,
    if (path != null) 'path': path,
  };
}
