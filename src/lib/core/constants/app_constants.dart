/// Application-wide business rule limits, defaults and sustainability budgets.
class AppConstants {
  AppConstants._();

  // BR-02: Default safe cold-chain limits when room thresholds are unconfigured
  static const double defaultMinTemp = 0.0;
  static const double defaultMaxTemp = 4.0;
  static const double defaultMinHumidity = 85.0;
  static const double defaultMaxHumidity = 95.0;
  static const double defaultMaxEthylenePpm = 5.0;
  static const double defaultMaxAmmoniaPpm = 5.0;
  static const double warningBandRatio = 0.10;

  // NFR-SUS-01 (SDG 7.3): Compressor duty-cycle anomaly thresholds
  static const double defaultExpectedDutyCyclePct = 65.0;
  static const double dutyCycleAnomalyExcessPct = 15.0;
  static const int dutyCycleAnomalyMinMinutes = 10;

  // BR-03: FEFO storage-stress penalty (-6 hours per 15 minutes critical breach)
  static const int breachPenaltyIntervalMinutes = 15;
  static const int breachPenaltyHours = 6;

  // BR-05 & NFR-AI-02/03: AI caching, rate limiting and timeout rules
  static const int aiCacheDurationMinutes = 5;
  static const int aiRateLimitMaxRequests = 5;
  static const int aiRateLimitWindowMinutes = 10;
  static const int aiTimeoutSeconds = 5;
  static const int offlineFallbackBudgetMs = 200;

  // NFR-AI-05: Mandatory safety disclaimer shown on all AI diagnostic cards
  static const String aiSafetyDisclaimer =
      'AI-generated advisory. Verify equipment and stock physically before disposal.';

  // Cloudflare Worker proxy URL (updated once deployed)
  static const String aiProxyUrl =
      'https://freshguard-ai-proxy.byte67-freshguard.workers.dev/diagnose';
}
