import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../theme/app_theme.dart';

/// Ishod prikaza forme za karticu. Ovo je samo ono sto kaze SDK - da je placanje stvarno uspjelo potvrduje tek server
/// (webhook), pa [CardPaymentCompleted] znaci "SDK je predao placanje", ne "novac je naplacen".
sealed class CardPaymentResult {
  const CardPaymentResult();
}

class CardPaymentCompleted extends CardPaymentResult {
  const CardPaymentCompleted();
}

class CardPaymentCanceled extends CardPaymentResult {
  const CardPaymentCanceled();
}

class CardPaymentFailed extends CardPaymentResult {
  const CardPaymentFailed(this.message);

  final String message;
}

/// Kartica kroz Stripe, iza interfejsa da se tok placanja moze testirati bez SDK-a.
abstract class CardPaymentGateway {
  /// Publishable key je podesen (`--dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_...`); bez njega se kartica ne nudi.
  bool get isConfigured;

  Future<CardPaymentResult> pay({required String clientSecret});
}

class StripeCardGateway implements CardPaymentGateway {
  StripeCardGateway({this.publishableKey = const String.fromEnvironment('STRIPE_PUBLISHABLE_KEY')});

  /// Javni kljuc; nikad u kodu - dolazi iz `--dart-define`. Tajni kljuc postoji samo na serveru.
  final String publishableKey;

  @override
  bool get isConfigured => publishableKey.isNotEmpty;

  /// Postavlja kljuc u SDK; poziva se jednom pri pokretanju aplikacije.
  Future<void> init() async {
    if (!isConfigured) return;
    Stripe.publishableKey = publishableKey;
    await Stripe.instance.applySettings();
  }

  @override
  Future<CardPaymentResult> pay({required String clientSecret}) async {
    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: 'Sofra',
          style: ThemeMode.light,
          appearance: const PaymentSheetAppearance(colors: PaymentSheetAppearanceColors(primary: AppColors.primary)),
        ),
      );
      await Stripe.instance.presentPaymentSheet();
      return const CardPaymentCompleted();
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) return const CardPaymentCanceled();
      return CardPaymentFailed(e.error.localizedMessage ?? 'Plaćanje karticom nije uspjelo.');
    }
  }
}
