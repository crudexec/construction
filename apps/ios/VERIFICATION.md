# Verification — 8 November 2026

Validated on this Intel Mac with Xcode 15.2, Swift 5.9.2 and the iOS 17.2 simulator SDK.

- Debug simulator build: passed.
- Five API client unit tests: passed (pagination/authentication, expired sessions, validation/file origin, multipart/size limit, isolated demo mutations).
- Three simulator UI flows: passed (report issue, filter/create asset, request available asset). The filter test's switch selector was corrected after its initial failure and the flow rerun successfully.
- Native iOS integration against the real Next.js API and a disposable local PostgreSQL database: passed. Covered sign-in, asset search/create/edit/delete, issues, meter history, requests, attachment upload/detail/delete. The script removed its temporary company and records afterward.
- No production records were used or changed.
- Independent native design review: **ship**. Final iPhone light, dark with large Dynamic Type, asset detail, and portrait iPad captures were reviewed. The adaptive sidebar follows native iPad behavior. Screenshots are retained locally in `.impeccable/review/` and excluded from Git.

Physical-device signing, TestFlight distribution and a Release archive have not been verified. The Debug simulator icon workaround is described in README.md; device and Release configurations retain the regular asset catalog.

## Vendors and production sign-in update

- Corrected the production origin to `https://buildfloapp.com`. A credential-free empty login request from the iOS simulator returned the expected HTTP 400 validation error; the former `buildflowapp.com` host returned a Vercel 404. Actual customer passwords were not used.
- Eight unit tests passed, including login decoding/error messages, vendor edit preservation/demo isolation, and calendar-date formatting across device time zones.
- Five UI flows passed across focused runs: asset issue reporting, asset filter/create, asset requests, vendor creation, and vendor contact/comment creation. A multiline comment interaction was corrected with native TextEditor focus. A competing app interrupted an asset test on the shared simulator; that test passed on the dedicated BuildFlo simulator.
- Real API roundtrip passed against a disposable local PostgreSQL database: vendor create/list/edit/delete, contract-date preservation, contacts, comments, and the existing asset workflows. Temporary test data was cleaned up.
- Signed physical-device build passed with the documented local PNG-icon workaround. No backend changes or database migrations are required.

The updated signed app was installed and launched on the connected iPad Pro after these changes.

Independent Vendors visual review: **ship**, with no material fixes. Reviewed phone directory in light and dark/large text, phone detail and sign-in, and the final tablet detail showing corrected calendar dates. Existing native design tokens were preserved.


## Project Management update

- Debug simulator build and signed iPad build passed with the existing local PNG-icon workaround.
- Nine unit tests passed. New project coverage checks schedule/budget validation, preservation of task assignment/category/milestone fields, demo isolation, comment replies, completion counts and deletion.
- New UI flows passed: project + milestone creation, and task creation + comment + completion. Asset issue reporting and vendor creation also passed as regressions. Task editor and completed-task screenshots were retained from XCTest.
- The iOS client completed a real API roundtrip against disposable local PostgreSQL: project create/detail/edit, milestone create/status update, task create/assignment/completion/delete, and comments/replies, followed by existing vendor and asset checks. All XCTest cases passed. The cleanup wrapper initially encountered a restrictive activity/user foreign key; it now deletes test projects before the company. That cleanup was applied to the same fixture and verified to leave zero synthetic test users.
- No production records were created, edited or deleted during verification. No backend changes or migrations are needed.
- The signed app was installed and launched on the connected iPad Pro (12.9-inch, 4th generation).

Independent Projects visual review: **ship**, with no material fixes. Reviewed phone directory and overview, dark Accessibility Large, keyboard-active task editor, completed task/comments and portrait iPad overview. All six captures were valid. Portrait iPad shows native sidebar collapse/toggle; simultaneous columns, VoiceOver and motion are not established by still captures. The existing design tokens were preserved and DESIGN.md/sidecar were synchronized.
