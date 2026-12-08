part of '../secure_workflow_screens.dart';

class _PaymentCheckoutScreenState extends State<PaymentCheckoutScreen>
    with WidgetsBindingObserver {
  late Future<Map<String, dynamic>> _catalog;
  String? _provider;
  String? _receivingAccount;
  bool _confirmed = false;
  bool _working = false;
  String? _orderUuid;
  String? _checkoutStatus;
  final TextEditingController _referralController = TextEditingController();
  final _couponController = TextEditingController();
  Timer? _referralDebounce;
  bool _referralChecking = false;
  String? _referralError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _catalog = _loadCatalog();
  }

  @override
  void dispose() {
    _referralDebounce?.cancel();
    _referralController.dispose();
    _couponController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _orderUuid != null) {
      _verifyCheckoutStatus();
    }
  }

  Future<Map<String, dynamic>> _loadCatalog() async {
    final referral = _referralController.text.trim().toUpperCase();
    final couponCode = _couponController.text.trim().toUpperCase();
    final query = Uri(
      queryParameters: {
        if (referral.isNotEmpty) 'referral_code': referral,
        if (couponCode.isNotEmpty) 'coupon_code': couponCode,
      },
    ).query;
    final methodsResponse = await widget.apiClient.getJson(
      '/api/v1/payments/methods${query.isEmpty ? '' : '?$query'}',
    );
    final methodsData = _map(methodsResponse['data']);
    final product = _map(methodsData['product']);
    final coupon = _map(methodsData['coupon']);
    final methods = _listOfMaps(methodsData['methods'])
        .where((method) => method['available'] == true)
        .toList();
    var accounts = <Map<String, dynamic>>[];
    try {
      final accountsResponse = await widget.apiClient.getJson(
        '/api/v1/payments/manual-accounts',
      );
      accounts = _listOfMaps(_map(accountsResponse['data'])['accounts']);
      if (coupon['applied'] == true) {
        for (final method in methods.where(_isManualMethod)) {
          for (final account in _matchingAccounts(
            accounts,
            method['code'].toString(),
          )) {
            account['tender'] = method['amount'];
          }
        }
      } else {
        _addMissingManualMethods(methods, accounts);
        _applyCheckoutPriceToManualOptions(methods, accounts, product);
      }
    } on UserFacingException {
      // Online redirect methods remain usable if no manual account is enabled.
    }
    if (!methods.any((method) => method['code']?.toString() == _provider)) {
      _provider = methods.isEmpty ? null : methods.first['code']?.toString();
    }
    return <String, dynamic>{
      'product': product,
      'coupon': coupon,
      'quoted_coupon': couponCode,
      'quoted_referral': referral,
      'referral': _map(methodsData['referral']),
      'purchase_allowed': methodsData['purchase_allowed'] == true,
      'methods': methods,
      'accounts': accounts,
    };
  }

  void _checkReferral(String value) {
    _referralDebounce?.cancel();
    setState(() => _confirmed = false);
    _referralDebounce = Timer(const Duration(milliseconds: 550), () async {
      if (!mounted) return;
      final code = value.trim().toUpperCase();
      if (code.isEmpty) {
        setState(() {
          _referralError = null;
          _confirmed = false;
          _catalog = _loadCatalog();
        });
        return;
      }
      setState(() {
        _referralChecking = true;
        _referralError = null;
      });
      try {
        final response = await widget.apiClient.postJson(
          '/api/v1/auth/register/referral/validate',
          {'referral_code': code},
        );
        final valid = _map(response['data'])['valid'] == true;
        if (!mounted || _referralController.text.trim().toUpperCase() != code) {
          return;
        }
        if (!valid) {
          setState(
            () => _referralError = 'Invalid or unavailable referral code',
          );
          return;
        }
        setState(() {
          _confirmed = false;
          _catalog = _loadCatalog();
        });
      } on UserFacingException catch (error) {
        if (mounted) setState(() => _referralError = error.message);
      } finally {
        if (mounted) setState(() => _referralChecking = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) => _WorkflowScaffold(
    title: 'Payment Checkout',
    child: BlocFutureBuilder<Map<String, dynamic>>(
      future: _catalog,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: _Busy());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    userFacingErrorMessage(snapshot.error),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _catalog = _loadCatalog();
                      });
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        final data = snapshot.data ?? const <String, dynamic>{};
        final product = _map(data['product']);
        final referral = _map(data['referral']);
        final coupon = _map(data['coupon']);
        final couponApplied = coupon['applied'] == true;
        final couponCode = _couponController.text.trim().toUpperCase();
        final quoteCurrent =
            data['quoted_referral'] ==
                _referralController.text.trim().toUpperCase() &&
            (coupon['visible'] != true ||
                (data['quoted_coupon'] == couponCode &&
                    (couponCode.isEmpty || couponApplied)));
        final referralValid = referral['valid'] == true;
        final referralDiscountEnabled = referral['discount_enabled'] == true;
        final methods = _listOfMaps(data['methods']);
        Map<String, dynamic>? method;
        for (final candidate in methods) {
          if (candidate['code']?.toString() == _provider) method = candidate;
        }
        method ??= methods.isEmpty ? null : methods.first;
        final manual = method != null && _isManualMethod(method);
        final accounts = manual
            ? _matchingAccounts(_listOfMaps(data['accounts']), _provider ?? '')
            : const <Map<String, dynamic>>[];
        if (accounts.isNotEmpty &&
            !accounts.any((item) => item['uuid'] == _receivingAccount)) {
          _receivingAccount = accounts.first['uuid']?.toString();
        }
        final legacyManual =
            manual && accounts.isEmpty && _legacySubmitPath(method).isNotEmpty;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (methods.isEmpty)
              const _SecurityNotice(
                'No payment method is currently available for this account or country.',
              )
            else ...[
              TextFormField(
                controller: _referralController,
                enabled: !_working,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Referral code (optional)',
                  hintText: 'Enter referral code',
                  prefixIcon: const Icon(Icons.card_giftcard_rounded),
                  suffixIcon: _referralChecking
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : referralValid
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.green,
                        )
                      : _referralError != null
                      ? const Icon(
                          Icons.error_outline_rounded,
                          color: Colors.red,
                        )
                      : null,
                  errorText: _referralError,
                  helperText: referralValid
                      ? couponApplied
                            ? 'Valid referral code'
                            : referralDiscountEnabled
                            ? 'Valid referral code • ${_money(product['discount_amount'])} discount applied'
                            : 'Valid referral code • Referral discount is currently disabled'
                      : 'Without a referral code: ${_money(product['base_price'])}',
                ),
                onChanged: _checkReferral,
              ),
              if (coupon['visible'] == true) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _couponController,
                  enabled: !_working,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  maxLength: 30,
                  onChanged: (_) => setState(() => _confirmed = false),
                  decoration: InputDecoration(
                    labelText: 'Coupon code (optional)',
                    prefixIcon: const Icon(Icons.local_offer_outlined),
                    counterText: '',
                    helperText:
                        couponApplied && data['quoted_coupon'] == couponCode
                        ? 'Coupon applied'
                        : null,
                    errorText: data['quoted_coupon'] == couponCode
                        ? coupon['error']?.toString()
                        : null,
                    suffixIcon: TextButton(
                      onPressed:
                          _working ||
                              _referralChecking ||
                              _referralError != null ||
                              (couponCode.isNotEmpty &&
                                  !RegExp(r'^[A-Z0-9_-]{1,30}$')
                                      .hasMatch(couponCode))
                          ? null
                          : () => setState(() {
                              _confirmed = false;
                              _catalog = _loadCatalog();
                            }),
                      child: const Text('Apply'),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14 * TradeXRadii.scale),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        couponApplied
                            ? 'Coupon price'
                            : referralDiscountEnabled
                            ? 'Referral price'
                            : 'Course fee',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        _money(
                          coupon['price'] ??
                              product['checkout_price'] ??
                              product['base_price'],
                        ),
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: TradeXTypography.black,
                              color: referralDiscountEnabled
                                  ? Colors.green.shade700
                                  : null,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: ValueKey(_provider),
                initialValue: _provider,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Available payment method',
                ),
                items: methods
                    .map(
                      (item) => DropdownMenuItem<String>(
                        value: item['code']?.toString(),
                        child: Text(
                          '${item['display_name'] ?? item['code']} • ${_money(item['amount'])}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() {
                  _provider = value;
                  _receivingAccount = null;
                  _confirmed = false;
                }),
              ),
              const SizedBox(height: 12),
              Text(
                'Payment Method',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: TradeXTypography.black),
              ),
              const SizedBox(height: 10),
              _PaymentMethodGrid(
                methods: methods,
                selectedCode: _provider,
                money: _money,
                onSelected: (value) => setState(() {
                  _provider = value;
                  _receivingAccount = null;
                  _confirmed = false;
                }),
              ),
              const SizedBox(height: 12),
              if (manual)
                if (accounts.isNotEmpty)
                  DropdownButtonFormField<String>(
                    key: ValueKey(_receivingAccount),
                    initialValue: _receivingAccount,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Receiving account',
                    ),
                    items: accounts
                        .map(
                          (account) => DropdownMenuItem<String>(
                            value: account['uuid']?.toString(),
                            child: Text(
                              '${account['display_name'] ?? account['type']} • ${_money(account['tender'])}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _receivingAccount = value),
                  ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _confirmed,
                title: const Text(
                  'I reviewed the product, payment method and amount.',
                ),
                onChanged: (value) =>
                    setState(() => _confirmed = value == true),
              ),
              FilledButton.icon(
                onPressed:
                    !_confirmed ||
                        !quoteCurrent ||
                        _referralChecking ||
                        _referralError != null ||
                        (couponApplied && legacyManual) ||
                        _working ||
                        method == null ||
                        (manual && !legacyManual && _receivingAccount == null)
                    ? null
                    : () => _startCheckout(
                        method!,
                        couponApplied ? couponCode : null,
                      ),
                icon: _working
                    ? const _Busy()
                    : Icon(
                        manual
                            ? Icons.receipt_long_rounded
                            : Icons.open_in_new_rounded,
                      ),
                label: Text(
                  _working
                      ? 'Preparing…'
                      : manual
                      ? legacyManual
                            ? 'Continue with manual payment'
                            : 'Prepare payment order'
                      : 'Continue to provider',
                ),
              ),
              if (_orderUuid != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _working ? null : _verifyCheckoutStatus,
                  icon: const Icon(Icons.verified_rounded),
                  label: Text(
                    _checkoutStatus == null
                        ? 'Check verified payment status'
                        : 'Backend status: $_checkoutStatus',
                  ),
                ),
              ],
            ],
          ],
        );
      },
    ),
  );

  Future<void> _startCheckout(
    Map<String, dynamic> method,
    String? couponCode,
  ) async {
    setState(() => _working = true);
    try {
      final code = (method['code']?.toString() ?? '').toLowerCase();
      if (_isManualMethod(method)) {
        final legacyEndpoint = _legacySubmitPath(method);
        if (_receivingAccount == null && legacyEndpoint.isNotEmpty) {
          final type = code.contains('bank') ? 'bank' : 'usdt';
          if (!mounted) return;
          await Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => PaymentProofScreen(
                apiClient: widget.apiClient,
                initialEvidenceType: type,
                preparedOrder: _legacyInstructions(method, type),
                legacySubmitEndpoint: legacyEndpoint,
              ),
            ),
          );
          return;
        }
        final response = await widget.apiClient.postJsonWithHeaders(
          '/api/v1/payments/manual-orders',
          {
            'receiving_account_uuid': _receivingAccount,
            if (_referralController.text.trim().isNotEmpty)
              'referral_code': _referralController.text.trim().toUpperCase(),
            'coupon_code': ?couponCode,
          },
          {'Idempotency-Key': SecureWorkflowPlatformRegistry.current.newUuid()},
        );
        final order = _map(response['data']);
        final uuid = order['uuid']?.toString();
        if (uuid == null || uuid.isEmpty) {
          throw const UserFacingFailure(
            message: 'TradeX did not return a prepared payment order.',
          );
        }
        final provider = order['provider']?.toString().toLowerCase() ?? code;
        final type = provider.contains('bank')
            ? 'bank'
            : provider.contains('usdt')
            ? 'usdt'
            : 'crypto';
        if (!mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentProofScreen(
              apiClient: widget.apiClient,
              initialOrderUuid: uuid,
              initialEvidenceType: type,
              preparedOrder: order,
            ),
          ),
        );
        return;
      }
      final endpoint = switch (code) {
        'stripe' => '/api/v1/payments/stripe/checkout-sessions',
        'nowpayments' => '/api/v1/payments/nowpayments/invoices',
        'paypal' => '/api/v1/payments/paypal/orders',
        _ => throw const UserFacingFailure(
          message: 'This payment method is not supported by the app.',
        ),
      };
      final response = await widget.apiClient.postJsonWithHeaders(
        endpoint,
        {
          if (code == 'paypal' && widget.productUuid?.isNotEmpty == true)
            'product_uuid': widget.productUuid,
          if (_referralController.text.trim().isNotEmpty)
            'referral_code': _referralController.text.trim().toUpperCase(),
          'coupon_code': ?couponCode,
        },
        {'Idempotency-Key': SecureWorkflowPlatformRegistry.current.newUuid()},
      );
      final order = _map(response['data']);
      _orderUuid =
          order['payment_order_uuid']?.toString() ?? order['uuid']?.toString();
      final action = _deepMap(response, 'approval_url');
      final url = action?['approval_url']?.toString();
      if (!mounted) return;
      final platform = SecureWorkflowPlatformRegistry.current;
      final openInApp = code == 'stripe' || code == 'nowpayments';
      final opened =
          url != null &&
          (openInApp
              ? await platform.launchInAppCheckout(url)
              : await platform.launchExternal(url));
      if (!opened) {
        throw UserFacingFailure(
          message: openInApp
              ? 'The payment provider could not be opened in the app.'
              : 'The payment provider could not be opened.',
        );
      }
      _message(
        'Checkout opened. Return to Payment History for verified status.',
      );
    } on UserFacingException catch (error) {
      _message(error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _verifyCheckoutStatus() async {
    if (_orderUuid == null || _working) return;
    setState(() => _working = true);
    try {
      final results = await Future.wait([
        widget.apiClient.getJson('/api/v1/payments/orders/$_orderUuid'),
        widget.apiClient.getJson('/api/v1/payments/activation-status'),
      ]);
      final order = _map(results[0]['data']);
      final activation = _map(results[1]['data']);
      final active = activation['premium_active'] == true;
      if (!mounted) return;
      setState(() {
        _checkoutStatus = active
            ? 'ACTIVE'
            : order['status']?.toString() ?? 'PENDING';
      });
      if (active) {
        _message('Payment confirmed by TradeX. Premium access is active.');
        Navigator.of(context).pop(true);
      } else {
        _message(
          'Payment is not active yet. TradeX will unlock access only after server confirmation.',
        );
      }
    } on UserFacingException catch (error) {
      _message(error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  List<Map<String, dynamic>> _matchingAccounts(
    List<Map<String, dynamic>> accounts,
    String provider,
  ) {
    final code = provider.toLowerCase();
    return accounts.where((account) {
      final type = account['type']?.toString().toLowerCase() ?? '';
      final coin = account['coin']?.toString().toLowerCase() ?? '';
      if (code.contains('bank')) return type.contains('bank');
      if (code.contains('usdt')) {
        return type.contains('crypto') && coin == 'usdt';
      }
      return type.contains('crypto');
    }).toList();
  }

  void _addMissingManualMethods(
    List<Map<String, dynamic>> methods,
    List<Map<String, dynamic>> accounts,
  ) {
    final existingCodes = methods
        .map((method) => method['code']?.toString().toLowerCase() ?? '')
        .toSet();
    var hasBankMethod = existingCodes.any((code) => code.contains('bank'));
    var hasUsdtMethod = existingCodes.any((code) => code.contains('usdt'));

    void addMethod({
      required String code,
      required String displayName,
      required Map<String, dynamic> account,
    }) {
      if (existingCodes.contains(code) ||
          (code.contains('bank') && hasBankMethod) ||
          (code.contains('usdt') && hasUsdtMethod)) {
        return;
      }
      methods.add({
        'code': code,
        'display_name': displayName,
        'mode': 'MANUAL_REVIEW',
        'available': true,
        'amount': account['tender'],
      });
      existingCodes.add(code);
      if (code.contains('bank')) hasBankMethod = true;
      if (code.contains('usdt')) hasUsdtMethod = true;
    }

    for (final account in accounts) {
      final type = account['type']?.toString().toLowerCase() ?? '';
      final coin = account['coin']?.toString().toLowerCase() ?? '';
      if (type.contains('bank')) {
        addMethod(
          code: 'local_bank',
          displayName: 'Local bank deposit',
          account: account,
        );
      } else if (type.contains('crypto') && coin == 'usdt') {
        addMethod(
          code: 'usdt_manual',
          displayName: 'USDT manual deposit',
          account: account,
        );
      }
    }
  }

  void _applyCheckoutPriceToManualOptions(
    List<Map<String, dynamic>> methods,
    List<Map<String, dynamic>> accounts,
    Map<String, dynamic> product,
  ) {
    final base = _moneyAmount(product['base_price']);
    final checkout = _moneyAmount(product['checkout_price']);
    if (base == null || checkout == null || base <= 0 || checkout >= base) {
      return;
    }
    final factor = checkout / base;

    for (final method in methods.where(_isManualMethod)) {
      method['amount'] = _scaledMoney(method['amount'], factor);
    }
    for (final account in accounts) {
      account['tender'] = _scaledMoney(account['tender'], factor);
    }
  }

  double? _moneyAmount(Object? value) {
    final money = _map(value);
    final amount = money['amount'];
    return amount is num ? amount.toDouble() : double.tryParse('$amount');
  }

  Map<String, dynamic> _scaledMoney(Object? value, double factor) {
    final money = _map(value);
    final amount = _moneyAmount(money);
    if (amount == null) return money;
    final currency = money['currency']?.toString().toUpperCase() ?? '';
    final decimals = currency == 'USDT' ? 6 : 2;
    final scaled = (amount * factor).toStringAsFixed(decimals);
    return {
      ...money,
      'amount': scaled,
      'formatted': '$currency $scaled'.trim(),
      'display': '$currency $scaled'.trim(),
    };
  }

  bool _isManualMethod(Map<String, dynamic> method) =>
      method['mode']?.toString().toUpperCase() == 'MANUAL_REVIEW';

  String _legacySubmitPath(Map<String, dynamic> method) {
    final value = method['submit_endpoint']?.toString().trim() ?? '';
    final match = RegExp(
      r'^(?:POST\s+)?(/api/\S+)$',
      caseSensitive: false,
    ).firstMatch(value);
    return match?.group(1) ?? '';
  }

  Map<String, dynamic> _legacyInstructions(
    Map<String, dynamic> method,
    String type,
  ) {
    final instructions = _map(method['instructions']);
    return {
      'manual_payment': {
        'type': type == 'bank' ? 'BANK' : 'CRYPTO',
        'amount': _map(method['amount']),
        ...instructions,
        if (type == 'usdt')
          'coin_symbol': instructions['token']?.toString() ?? 'USDT',
      },
    };
  }

  Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  List<Map<String, dynamic>> _listOfMaps(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
      : <Map<String, dynamic>>[];

  String _money(Object? value) {
    final money = _map(value);
    return (money['formatted'] ??
            money['display'] ??
            '${money['currency'] ?? ''} ${money['amount'] ?? ''}')
        .toString()
        .trim();
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }
}

class _PaymentMethodGrid extends StatelessWidget {
  const _PaymentMethodGrid({
    required this.methods,
    required this.selectedCode,
    required this.money,
    required this.onSelected,
  });

  final List<Map<String, dynamic>> methods;
  final String? selectedCode;
  final String Function(Object?) money;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 3 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: methods
              .map((method) {
                final code = method['code']?.toString() ?? '';
                final selected = code == selectedCode;
                final lower = code.toLowerCase();
                final icon = lower.contains('bank')
                    ? Icons.account_balance_rounded
                    : lower.contains('usdt') || lower.contains('crypto')
                    ? Icons.currency_bitcoin_rounded
                    : lower.contains('wallet')
                    ? Icons.account_balance_wallet_rounded
                    : Icons.credit_card_rounded;
                final label =
                    method['display_name']?.toString() ?? code.toUpperCase();
                return SizedBox(
                  width: width,
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: '$label, ${money(method['amount'])}',
                    child: Material(
                      color: selected
                          ? palette.goldSoft
                          : palette.surfaceRaised,
                      borderRadius: BorderRadius.circular(TradeXRadii.md),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(TradeXRadii.md),
                        onTap: code.isEmpty ? null : () => onSelected(code),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          constraints: const BoxConstraints(minHeight: 112),
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(TradeXRadii.md),
                            border: Border.all(
                              color: selected ? palette.gold : palette.border,
                              width: selected ? 1.6 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(icon, color: palette.goldText, size: 27),
                              const SizedBox(height: 8),
                              RichText(
                                text: TextSpan(
                                  text: label,
                                  style: TextStyle(
                                    color: palette.primaryText,
                                    fontWeight: TradeXTypography.extraBold,
                                  ),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                money(method['amount']),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.secondaryText,
                                  fontSize: TradeXTypography.caption,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              })
              .toList(growable: false),
        );
      },
    );
  }
}
