BEGIN;
ALTER TABLE "WorkOrderIssue" ADD COLUMN "position" INTEGER NOT NULL DEFAULT 0;
WITH ranked AS (
  SELECT id, ROW_NUMBER() OVER (PARTITION BY "workOrderId" ORDER BY "createdAt", id) - 1 AS rank
  FROM "WorkOrderIssue"
)
UPDATE "WorkOrderIssue" AS link SET position = ranked.rank FROM ranked WHERE ranked.id = link.id;

CREATE TABLE "AssetIssuePart" (
  id TEXT PRIMARY KEY,
  "issueId" TEXT NOT NULL REFERENCES "AssetIssue"(id) ON DELETE CASCADE ON UPDATE CASCADE,
  name TEXT NOT NULL,
  checked BOOLEAN NOT NULL DEFAULT false,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "AssetIssuePart_issueId_idx" ON "AssetIssuePart"("issueId");
COMMIT;
