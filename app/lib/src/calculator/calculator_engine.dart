import 'calculator_contract.dart';

abstract interface class CalculatorEngine {
  Future<CalculatorReply> evaluate(CalculatorRequest request);
}
