import 'package:flutter/material.dart';
import '../../data/repositories/notification_repository.dart';
import '../theme/app_tokens.dart';
import '../widgets/art.dart';
import '../../l10n/generated/app_localizations.dart';

class PermissionScreen extends StatefulWidget {
  // BUG FIX: was VoidCallback - the button had no way to know whether the
  // recheck actually found the permission enabled, so tapping "I have
  // enabled it" before Android had registered the change (or before the
  // user had actually toggled it) did nothing visible at all.
  final Future<bool> Function() onPermissionGranted;

  const PermissionScreen({super.key, required this.onPermissionGranted});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> {
  final NotificationRepository _repo = NotificationRepository();
  final PageController _pageController = PageController();
  int _currentPage = 0;
  static const double _pictureSize = 208;
  // BUG FIX: tracks whether a recheck is in flight, so the button can show
  // a "Checking..." state and, if it still comes back false, tell the user
  // clearly instead of appearing to do nothing.
  bool _isCheckingPermission = false;

  // New feature: pages are now built from AppLocalizations at runtime
  // instead of a static const list, since translated strings aren't
  // compile-time constants.
  List<_OnboardingPage> _pages(AppLocalizations l10n) => [
    _OnboardingPage(
      picture: const ArtPicture(Art.mail, size: _pictureSize),
      title: l10n.onboardTitle1,
      description: l10n.onboardDesc1,
    ),
    _OnboardingPage(
      picture: const ArtPicture(Art.archive, size: _pictureSize),
      title: l10n.onboardTitle2,
      description: l10n.onboardDesc2,
    ),
    _OnboardingPage(
      picture: const LockArt(size: _pictureSize),
      title: l10n.onboardTitle3,
      description: l10n.onboardDesc3,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// BUG FIX: previously this button called widget.onPermissionGranted
  /// directly with no way to know if the recheck actually found the
  /// permission enabled - if the user tapped it before Android had
  /// registered the change (or before actually toggling it), absolutely
  /// nothing visible happened, which read as "the app doesn't open".
  Future<void> _handleCheckPermission(AppLocalizations l10n) async {
    setState(() => _isCheckingPermission = true);

    final enabled = await widget.onPermissionGranted();

    if (!mounted) return;
    setState(() => _isCheckingPermission = false);

    if (!enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.permissionStillNotEnabled)),
      );
    }
    // If enabled is true, MainScreen's own build() will already switch away
    // from this screen on the next frame (its state was updated inside
    // widget.onPermissionGranted) - nothing further to do here.
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pages = _pages(l10n);

    return Scaffold(
      body: Container(
        color: context.colors.surface,
        child: SafeArea(
          child: Column(
            children: [
              // ─── Pages ───
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: pages.length,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (context, index) {
                    return _buildPage(pages[index]);
                  },
                ),
              ),

              // ─── Page Indicator ───
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(pages.length, (index) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentPage == index ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: _currentPage == index
                          ? context.colors.primary
                          : (context.colors.outlineVariant),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 32),

              // ─── Actions ───
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    if (_currentPage == pages.length - 1) ...[
                      // Last page: show permission button
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: () async {
                            await _repo.openNotificationSettings();
                          },
                          icon: const Icon(Icons.settings_rounded),
                          label: Text(l10n.openSettingsAction),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _isCheckingPermission ? null : () => _handleCheckPermission(l10n),
                        child: Text(
                          _isCheckingPermission ? l10n.checkingPermission : l10n.iHaveEnabledIt,
                          style: TextStyle(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ] else ...[
                      // Other pages: Next
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: () {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Text(l10n.nextAction),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () {
                          _pageController.animateToPage(
                            pages.length - 1,
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeInOut,
                          );
                        },
                        child: Text(
                          l10n.skipAction,
                          style: TextStyle(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(_OnboardingPage page) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Arrives once, then stands still.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 600),
              curve: Curves.easeOutBack,
              builder: (context, value, child) {
                return Transform.scale(
                  scale: value,
                  child: child,
                );
              },
              child: page.picture,
            ),
            const SizedBox(height: 24),
            Text(
              page.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 16),
            Text(
              page.description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? context.colors.onSurfaceVariant
                        : context.colors.onSurfaceVariant,
                    height: 1.5,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage {
  final Widget picture;
  final String title;
  final String description;

  const _OnboardingPage({
    required this.picture,
    required this.title,
    required this.description,
  });
}
