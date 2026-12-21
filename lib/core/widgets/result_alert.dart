import 'package:flutter/material.dart';

Future<void> showResultAlert(
  BuildContext context,
  String message, {
  String title = 'Notice',
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<void> showSavedAlert(BuildContext context, String message) {
  return showResultAlert(context, message, title: 'Saved');
}
