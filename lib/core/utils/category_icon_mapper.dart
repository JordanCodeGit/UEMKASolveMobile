import 'package:flutter/material.dart';

class CategoryIconItem {
  final String fileName;
  final IconData icon;

  const CategoryIconItem({
    required this.fileName,
    required this.icon,
  });
}

class CategoryIconCatalog {
  static const icons = <CategoryIconItem>[
    CategoryIconItem(fileName: 'Button.png', icon: Icons.shopping_cart_outlined),
    CategoryIconItem(fileName: 'Button-1.png', icon: Icons.hub_outlined),
    CategoryIconItem(fileName: 'Button-2.png', icon: Icons.shopping_bag_outlined),
    CategoryIconItem(fileName: 'Button-3.png', icon: Icons.home_outlined),
    CategoryIconItem(fileName: 'Button-4.png', icon: Icons.receipt_long_outlined),
    CategoryIconItem(fileName: 'Button-5.png', icon: Icons.account_balance_wallet_outlined),
    CategoryIconItem(fileName: 'Button-6.png', icon: Icons.directions_car_outlined),
    CategoryIconItem(fileName: 'Button-7.png', icon: Icons.account_balance_outlined),
    CategoryIconItem(fileName: 'Button-8.png', icon: Icons.inventory_2_outlined),
    CategoryIconItem(fileName: 'Button-9.png', icon: Icons.volunteer_activism_outlined),
    CategoryIconItem(fileName: 'Button-10.png', icon: Icons.payments_outlined),
    CategoryIconItem(fileName: 'Button-11.png', icon: Icons.money_outlined),
    CategoryIconItem(fileName: 'Button-12.png', icon: Icons.bolt_outlined),
    CategoryIconItem(fileName: 'Button-13.png', icon: Icons.savings_outlined),
    CategoryIconItem(fileName: 'Button-14.png', icon: Icons.article_outlined),
    CategoryIconItem(fileName: 'Button-15.png', icon: Icons.build_outlined),
    CategoryIconItem(fileName: 'Button-16.png', icon: Icons.fastfood_outlined),
    CategoryIconItem(fileName: 'Button-17.png', icon: Icons.water_drop_outlined),
    CategoryIconItem(fileName: 'Button-18.png', icon: Icons.card_giftcard_outlined),
    CategoryIconItem(fileName: 'Button-19.png', icon: Icons.inventory_outlined),
    CategoryIconItem(fileName: 'Button-20.png', icon: Icons.camera_alt_outlined),
    CategoryIconItem(fileName: 'Button-21.png', icon: Icons.iron_outlined),
    CategoryIconItem(fileName: 'Button-22.png', icon: Icons.headphones_outlined),
    CategoryIconItem(fileName: 'Button-23.png', icon: Icons.room_service_outlined),
    CategoryIconItem(fileName: 'Button-24.png', icon: Icons.local_gas_station_outlined),
    CategoryIconItem(fileName: 'Button-25.png', icon: Icons.delivery_dining_outlined),
    CategoryIconItem(fileName: 'Button-26.png', icon: Icons.local_shipping_outlined),
    CategoryIconItem(fileName: 'Button-27.png', icon: Icons.emoji_transportation_outlined),
    CategoryIconItem(fileName: 'Button-28.png', icon: Icons.public_outlined),
    CategoryIconItem(fileName: 'Button-29.png', icon: Icons.wifi_outlined),
    CategoryIconItem(fileName: 'Button-30.png', icon: Icons.print_outlined),
    CategoryIconItem(fileName: 'Button-31.png', icon: Icons.work_outline),
    CategoryIconItem(fileName: 'Button-32.png', icon: Icons.notifications_none_rounded),
    CategoryIconItem(fileName: 'Button-33.png', icon: Icons.phone_outlined),
    CategoryIconItem(fileName: 'Button-34.png', icon: Icons.hotel_outlined),
    CategoryIconItem(fileName: 'Button-35.png', icon: Icons.arrow_downward_rounded),
    CategoryIconItem(fileName: 'Button-36.png', icon: Icons.arrow_upward_rounded),
    CategoryIconItem(fileName: 'Button-37.png', icon: Icons.pedal_bike_outlined),
    CategoryIconItem(fileName: 'Button-38.png', icon: Icons.calculate_outlined),
    CategoryIconItem(fileName: 'Button-39.png', icon: Icons.apartment_outlined),
    CategoryIconItem(fileName: 'Button-40.png', icon: Icons.storefront_outlined),
    CategoryIconItem(fileName: 'Button-41.png', icon: Icons.calendar_month_outlined),
    CategoryIconItem(fileName: 'Button-42.png', icon: Icons.chat_bubble_outline_rounded),
    CategoryIconItem(fileName: 'Button-43.png', icon: Icons.desktop_windows_outlined),
    CategoryIconItem(fileName: 'Button-44.png', icon: Icons.credit_card_outlined),
    CategoryIconItem(fileName: 'Button-45.png', icon: Icons.phone_android_outlined),
    CategoryIconItem(fileName: 'Button-46.png', icon: Icons.mail_outline_rounded),
    CategoryIconItem(fileName: 'Button-47.png', icon: Icons.groups_2_outlined),
  ];

  static IconData resolveIcon(String? rawIcon, {IconData fallback = Icons.sell_outlined}) {
    final fileName = extractFileName(rawIcon);
    if (fileName == null) return fallback;

    for (final item in icons) {
      if (item.fileName == fileName) {
        return item.icon;
      }
    }

    return fallback;
  }

  static String? extractFileName(String? rawIcon) {
    final raw = rawIcon?.trim();
    if (raw == null || raw.isEmpty || raw.toLowerCase() == 'null') {
      return null;
    }

    final normalized = raw.replaceAll('\\', '/');
    final lastSegment = normalized.split('/').last.trim();
    if (lastSegment.isEmpty) return null;

    if (lastSegment.startsWith('Button') && lastSegment.endsWith('.png')) {
      return lastSegment;
    }

    return null;
  }
}
