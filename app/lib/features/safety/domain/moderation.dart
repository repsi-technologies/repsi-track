enum ReportReason {
  harassment('Harassment or threats'),
  name('Offensive name'),
  stalking('Following or tracking me'),
  danger('Dangerous riding'),
  other('Something else');

  const ReportReason(this.label);
  final String label;
}

class BlockedRider {
  const BlockedRider(this.userId, this.name);
  final String userId;
  final String name;
}
