import 'package:psc/calculator.dart';

class FakeCalculatorEngine implements CalculatorEngine {
  FakeCalculatorEngine({required this.reply});

  final CalculatorReply reply;
  final List<CalculatorRequest> requests = [];
  int _callCount = 0;

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) async {
    _callCount += 1;
    requests.add(request);
    return reply;
  }

  int get callCount => _callCount;
}
