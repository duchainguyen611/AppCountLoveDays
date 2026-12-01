// Cloud Functions entry point. Intentionally empty in Phase 0/1.
//
// Phase 2 (callable, all verify auth + membership + input; never trust senderId/recipientId from the client):
//   createInvite, previewInvite/requestPair, approvePair, cancelInvite, unlinkCouple
// Phase 4: sendInteraction (idempotent by clientRequestId, rate-limited) → FCM → APNs,
//          registerDevice / unregisterDevice
// Phase 5: requestDataExport, deleteAccount
//
// SDK versions (firebase-functions, firebase-admin) are chosen at implementation time
// after checking compatibility (spec §10). No secrets or service accounts in this repo.
export {};
