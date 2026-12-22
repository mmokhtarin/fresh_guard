import '../models/cold_room.dart';
import '../models/diagnostic_report.dart';
import '../models/telemetry_reading.dart';

/// Offline rule-based diagnostic engine executing in <200ms.
/// Associated Requirements: FR-AI-03, NFR-SUS-04
class LocalHeuristicEngine {
  const LocalHeuristicEngine();

  DiagnosticReport evaluateOffline(TelemetryReading reading, ColdRoom room) {
    final temp = reading.temperatureCelsius;
    final humidity = reading.humidityRh;
    final ethylene = reading.ethylenePpm;
    final ammonia = reading.ammoniaPpm;
    final dutyCycle = reading.compressorDutyCyclePct;

    // 1. Ammonia breach (Highest safety priority: refrigerant leak / protein decay)
    if (ammonia != null && ammonia > room.maxAmmoniaPpm) {
      return DiagnosticReport(
        rootCause:
            'Elevated ammonia (${ammonia.toStringAsFixed(1)} ppm > '
            '${room.maxAmmoniaPpm.toStringAsFixed(1)} ppm) indicates a potential '
            'refrigerant leak or advanced protein decay in ${room.targetStorageType}.',
        spoilageRiskLevel: 'Critical',
        correctiveSteps: const [
          'Evacuate personnel and activate emergency exhaust ventilation immediately.',
          'Inspect evaporator coils and refrigerant valves for mechanical leaks.',
          'Quarantine exposed batches pending food safety and QA inspection.',
        ],
        fefoRecommendation:
            'Suspend dispatch for exposed batches until QA clearance is confirmed.',
        isFromFallback: true,
      );
    }

    // 2. Ethylene breach (Accelerated climacteric ripening)
    if (ethylene != null && ethylene > room.maxEthylenePpm) {
      return DiagnosticReport(
        rootCause:
            'Trapped ethylene gas (${ethylene.toStringAsFixed(1)} ppm > '
            '${room.maxEthylenePpm.toStringAsFixed(1)} ppm) is accelerating '
            'ripening and decay in ${room.targetStorageType}.',
        spoilageRiskLevel: 'Critical',
        correctiveSteps: const [
          'Run the catalytic ethylene scrubber at 100% capacity.',
          'Purge room air via controlled ventilation cycle.',
          'Segregate high ethylene-emitting produce from sensitive stock.',
        ],
        fefoRecommendation:
            'Apply stress penalty and promote affected batches to Priority #1 dispatch.',
        isFromFallback: true,
      );
    }

    // 3. Temperature excursion (Chiller stall or door seal breach)
    if (temp != null &&
        (temp > room.maxTempCelsius || temp < room.minTempCelsius)) {
      final isOverTemp = temp > room.maxTempCelsius;
      final compressorNote =
          dutyCycle != null && dutyCycle > room.expectedDutyCyclePct
              ? ' Compressor duty cycle is elevated (${dutyCycle.toStringAsFixed(0)}%).'
              : '';

      return DiagnosticReport(
        rootCause: isOverTemp
            ? 'Temperature excursion (${temp.toStringAsFixed(1)}°C > '
                '${room.maxTempCelsius.toStringAsFixed(1)}°C) suggests a chiller '
                'stall, evaporator frost build-up, or door seal breach.$compressorNote'
            : 'Under-temperature excursion (${temp.toStringAsFixed(1)}°C < '
                '${room.minTempCelsius.toStringAsFixed(1)}°C) risks chilling injury '
                'to ${room.targetStorageType}.$compressorNote',
        spoilageRiskLevel: (temp - room.maxTempCelsius).abs() >= 3.0
            ? 'Critical'
            : 'Moderate',
        correctiveSteps: const [
          'Check cold room door gaskets and confirm doors are fully sealed.',
          'Verify evaporator fan motor operation and check for coil icing.',
          'Engage backup cooling circuit if temperature does not stabilize in 15 minutes.',
        ],
        fefoRecommendation:
            'Expedite dispatch of near-expiry batches to minimize thermal stress loss.',
        isFromFallback: true,
      );
    }

    // 4. Humidity excursion
    if (humidity != null &&
        (humidity > room.maxHumidityRh || humidity < room.minHumidityRh)) {
      return DiagnosticReport(
        rootCause:
            'Relative humidity (${humidity.toStringAsFixed(1)}%RH) is outside '
            'safe range (${room.minHumidityRh.toStringAsFixed(0)}–'
            '${room.maxHumidityRh.toStringAsFixed(0)}%RH) for ${room.targetStorageType}.',
        spoilageRiskLevel: 'Moderate',
        correctiveSteps: const [
          'Inspect humidifier/dehumidifier controller setpoints.',
          'Check condensate drain lines for blockages or standing water.',
          'Inspect packaging integrity for moisture condensation or wilting.',
        ],
        fefoRecommendation:
            'Prioritize moisture-sensitive batches in the next FEFO dispatch window.',
        isFromFallback: true,
      );
    }

    // 5. Nominal / Minor fluctuation fallback
    return DiagnosticReport(
      rootCause:
          'Sensors are within configured safety thresholds for ${room.targetStorageType}; '
          'minor environmental fluctuation detected.',
      spoilageRiskLevel: 'Low',
      correctiveSteps: const [
        'Confirm chiller fan speed and thermostat calibration.',
        'Verify no unscheduled door openings occurred recently.',
        'Continue routine telemetry monitoring.',
      ],
      fefoRecommendation: 'Maintain nominal FEFO dispatch order.',
      isFromFallback: true,
    );
  }
}
