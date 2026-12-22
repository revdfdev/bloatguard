import 'package:get/get.dart';

class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
        'en_US': {
          'app_title': 'BloatGuard',
          'tab_system': 'System & OEM',
          'tab_user': 'User Apps',
          'tab_recover': 'Recover',
          'safety_recommended': 'Low Risk (UAD)',
          'safety_safe': 'Optional',
          'safety_caution': 'Caution',
          'safety_unsafe': 'Unsafe',
          'confidence_verified': 'Verified',
          'confidence_conditional': 'Conditional',
          'confidence_unverified': 'Unverified',
          'all_flags': 'All Flags',
          'all_vendors': 'All Vendors',
          'search_hint': 'Search apps or alternatives',
          'refresh': 'Refresh',
          'setup_guide': 'Setup Guide',
          'grant_shizuku': 'Allow in Shizuku',
          'open_shizuku': 'Open Shizuku',
          'retry': 'Check Again',
          'no_device_title': 'Connection Required',
          'no_device_desktop':
              'Connect a phone with USB Debugging enabled and adb in PATH.',
          'no_device_android':
              'Start Shizuku and allow BloatGuard to manage packages.',
          'empty_list': 'No matching apps.',
          'empty_recover': 'No disabled or removed apps.',
          'action_disable': 'Disable',
          'action_uninstall': 'Uninstall',
          'action_restore': 'Recover',
          'mode_disable': 'Disable',
          'mode_uninstall': 'Uninstall',
          'confirm_title': 'Confirm',
          'confirm_cancel': 'Cancel',
          'confirm_proceed': 'Apply',
          'unsafe_blocked': 'Protected system package.',
          'selected_count': '@count selected',
          'clear_selection': 'Clear',
          'alternative_prefix': 'Alternative: ',
          'onb_skip': 'Skip',
          'onb_next': 'Next',
          'onb_back': 'Back',
          'onb_start': 'Start',
          'onb_step1_title': 'Clean Your Phone Safely',
          'onb_step1_body':
              'Disable or remove Google, OEM, and user bloat without root. Restore any system app in Recover.',
          'onb_step2_title_android': 'Connect Shizuku',
          'onb_step2_title_desktop': 'Connect ADB',
          'onb_step3_title': 'Safety Flags',
        },
      };
}
