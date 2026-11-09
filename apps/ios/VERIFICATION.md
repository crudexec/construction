# Verification — 8 November 2026

Validated on this Intel Mac with Xcode 15.2, Swift 5.9.2 and the iOS 17.2 simulator SDK.

- Debug simulator build: passed.
- Five API client unit tests: passed (pagination/authentication, expired sessions, validation/file origin, multipart/size limit, isolated demo mutations).
- Three simulator UI flows: passed (report issue, filter/create asset, request available asset). The filter test's switch selector was corrected after its initial failure and the flow rerun successfully.
- Native iOS integration against the real Next.js API and a disposable local PostgreSQL database: passed. Covered sign-in, asset search/create/edit/delete, issues, meter history, requests, attachment upload/detail/delete. The script removed its temporary company and records afterward.
- No production records were used or changed.
- Independent native design review: **ship**. Final iPhone light, dark with large Dynamic Type, asset detail, and portrait iPad captures were reviewed. The adaptive sidebar follows native iPad behavior. Screenshots are retained locally in `.impeccable/review/` and excluded from Git.

Physical-device signing, TestFlight distribution and a Release archive have not been verified. The Debug simulator icon workaround is described in README.md; device and Release configurations retain the regular asset catalog.
