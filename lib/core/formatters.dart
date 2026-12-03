String formatCurrency(double amount) {
  final isWhole = amount == amount.roundToDouble();
  final fixed = isWhole ? amount.toInt().toString() : amount.toStringAsFixed(2);
  final parts = fixed.split('.');
  final intPart = parts[0];
  final buffer = StringBuffer();
  int count = 0;
  for (int i = intPart.length - 1; i >= 0; i--) {
    buffer.write(intPart[i]);
    count++;
    if (count % 3 == 0 && i != 0 && intPart[i - 1] != '-') {
      buffer.write(',');
    }
  }
  final formattedInt = buffer.toString().split('').reversed.join();
  final numeric = parts.length > 1 ? '$formattedInt.${parts[1]}' : formattedInt;
  return 'Rs. $numeric';
}

String formatDateTime(DateTime dt) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final day = dt.day.toString().padLeft(2, '0');
  final month = months[dt.month - 1];
  final hour24 = dt.hour;
  final period = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  return '$day $month ${dt.year}, $hour12:$minute $period';
}
