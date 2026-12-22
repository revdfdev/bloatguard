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
          'safety_recommended_short': 'Low Risk',
          'safety_safe_short': 'Optional',
          'safety_caution_short': 'Caution',
          'safety_unsafe_short': 'Unsafe',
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
          'confirm_desc_disable':
              'Disable keeps app data and can be reversed from Recover.',
          'confirm_desc_uninstall_system':
              'System apps are removed for user 0 via pm uninstall -k --user 0 (data kept; restorable from Recover).',
          'confirm_desc_uninstall_user':
              'User apps are permanently uninstalled with their data.',
          'confirm_desc_restore':
              'Restore re-installs missing system apps and re-enables disabled ones.',
          'confirm_bulk_uninstall_ack':
              'I reviewed this list and understand uninstalling is different from disabling.',
          'unsafe_blocked': 'Protected system package.',
          'scan_partial_readonly':
              'Incomplete scan (read-only). Actions are disabled until all queries succeed.',
          'scan_readonly_button': 'Read-only (incomplete scan)',
          'scan_failed_title': 'Package scan failed. Retry to read device state.',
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
