import '../calculator/calculator_contract.dart';
import 'planner_state.dart';

abstract interface class PlannerPreviewReview {
  RevisionId get targetRevisionId;
  PlannerRevision get candidateRevision;
  CalculatorRequest get baselineRequest;
  CalculatorRequest get candidateRequest;
  Object get planInstanceToken;
  bool get isVerifiedReview;
}
