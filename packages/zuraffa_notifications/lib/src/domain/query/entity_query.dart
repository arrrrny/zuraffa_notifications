// Re-exports the canonical `EntityQuery` from `zuraffa_core` (issue #598).
//
// The duplicate definition previously in this file is removed so that
// importing both `zuraffa_notifications` and `zuraffa_permissions` resolves
// to a single `EntityQuery` and no `ambiguous_import` arises.
export 'package:zuraffa_core/zuraffa_core.dart' show EntityQuery;
