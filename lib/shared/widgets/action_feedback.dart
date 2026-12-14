import 'package:flutter/material.dart';

void showAppMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Future<bool?> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  String cancel = 'Cancel',
  bool filled = true,
}) => showDialog<bool>(
  context: context,
  builder: (context) {
    void accept() => Navigator.pop(context, true);
    return AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancel),
        ),
        if (filled)
          FilledButton(onPressed: accept, child: Text(confirm))
        else
          TextButton(onPressed: accept, child: Text(confirm)),
      ],
    );
  },
);
