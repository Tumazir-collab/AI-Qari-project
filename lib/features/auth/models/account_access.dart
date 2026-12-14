class AccountAccess {
  const AccountAccess({this.isDeveloper = false});

  final bool isDeveloper;

  factory AccountAccess.fromJson(Map<String, dynamic> json) =>
      AccountAccess(isDeveloper: json['account_type'] == 'developer');
}
