import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/branding_dialogs.dart';
import '../widgets/common/app_ui.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _fillDefaultCredentials() {
    final auth = context.read<AuthProvider>();
    setState(() {
      _usernameController.text = 'OMMAVTAR36';
      _passwordController.text = auth.masterPassword;
      _errorMessage = null;
    });
  }

  Future<void> _handleLogin() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = AppStrings.loginMissingCreds;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = context.read<AuthProvider>();
    final success = await auth.login(username, password);

    if (!mounted) return;

    if (!success) {
      setState(() {
        _isLoading = false;
        _errorMessage = AppStrings.loginInvalidCreds;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    AppColors.darkGradientTop,
                    AppColors.darkGradientMid,
                    AppColors.darkGradientBottom,
                  ]
                : const [
                    AppColors.lightGradientTop,
                    AppColors.lightBorder,
                    AppColors.lightScaffold,
                  ],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 16 : 24,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                elevation: isDark ? 4 : 8,
                shadowColor: AppColors.black.withValues(alpha: isDark ? 0.4 : 0.12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: AppColors.dividerLine(context, alpha: isDark ? 0.25 : 0.15),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.all(isMobile ? 24 : 36),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Column(
                          children: [
                            const AppLogoWidget(
                              size: 72,
                              borderRadius: 18,
                              showEditBadge: false,
                            ),
                            const SizedBox(height: 18),
                            Text(
                              provider.companyName.isNotEmpty
                                  ? provider.companyName
                                  : AppStrings.defaultCompanyNameUpper,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.4,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              provider.companyTagline.isNotEmpty
                                  ? provider.companyTagline
                                  : AppStrings.defaultTagline,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.mutedBodyText(context, alpha: 0.75),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      if (_errorMessage != null) ...[
                        AppAlertBanner(
                          icon: Icons.error_outline,
                          title: _errorMessage!,
                          color: AppColors.warningText,
                          backgroundColor:
                              AppColors.warningBgDark.withValues(alpha: 0.15),
                          borderColor:
                              AppColors.warningBorder.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 18),
                      ],
                      TextField(
                        controller: _usernameController,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: AppStrings.usernameLabel,
                          hintText: AppStrings.usernameHint,
                          prefixIcon: const Icon(Icons.person_outline, size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: isDark
                              ? AppColors.white.withValues(alpha: 0.03)
                              : AppColors.lightScaffold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _handleLogin(),
                        decoration: InputDecoration(
                          labelText: AppStrings.passwordLabel,
                          hintText: AppStrings.passwordHint,
                          prefixIcon: const Icon(Icons.lock_outline, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 20,
                            ),
                            tooltip: _obscurePassword
                                ? AppStrings.showPasswordTooltip
                                : AppStrings.hidePasswordTooltip,
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: isDark
                              ? AppColors.white.withValues(alpha: 0.03)
                              : AppColors.lightScaffold,
                        ),
                      ),
                      const SizedBox(height: 24),
                      AppPrimaryButton(
                        label: AppStrings.signInButton,
                        isLoading: _isLoading,
                        fontSize: 15,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        onPressed: _isLoading ? null : _handleLogin,
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(
                            alpha: isDark ? 0.12 : 0.06,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.defaultCredsLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  AppStrings.defaultCredsValue,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              icon: const Icon(Icons.flash_on, size: 16),
                              label: const Text(
                                AppStrings.autoFillBtn,
                                style: TextStyle(fontSize: 12),
                              ),
                              onPressed: _fillDefaultCredentials,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
